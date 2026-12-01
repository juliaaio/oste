import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/features/daily_target/daily_target_history_page.dart';
import 'package:oste/features/daily_target/daily_target_page.dart';
import 'package:oste/features/daily_target/models/daily_target_item.dart';
import 'package:oste/features/daily_target/models/daily_target_record.dart';
import 'package:oste/features/daily_target/services/daily_target_service.dart';

void main() {
  setUp(() {
    DailyTargetService().clearLocalCache();
  });

  group('DailyTarget Models Firestore Schema Tests', () {
    test('toHistoryFirestoreMap outputs exact required fields and target keys', () {
      final items = DailyTargetItem.defaultTargets();
      items[0].isCompleted = true; // Berjemur pagi 10–15 menit -> berjemur
      items[2].isCompleted = true; // Jalan kaki minimal 30 menit -> jalanKaki

      final createdAt = DateTime(2026, 11, 28, 7, 0);
      final completedAt = DateTime(2026, 11, 28, 8, 30);

      final record = DailyTargetRecord(
        dateStr: '2026-11-28',
        date: DateTime(2026, 11, 28),
        items: items,
        isCompleted: true,
        createdAt: createdAt,
        completedAt: completedAt,
        streakOnDate: 3,
      );

      final map = record.toHistoryFirestoreMap(includeCreatedAt: true);

      expect(map['date'], equals('2026-11-28'));
      expect(map['targets'], isA<Map<String, bool>>());
      final targets = map['targets'] as Map<String, bool>;
      expect(targets['berjemur'], isTrue);
      expect(targets['minumSusu'], isFalse);
      expect(targets['jalanKaki'], isTrue);
      expect(targets['stretching'], isFalse);
      expect(targets['minumAir'], isFalse);
      expect(targets['sayurHijau'], isFalse);
      expect(targets['buahSegar'], isFalse);
      expect(targets['tidurCukup'], isFalse);

      expect(map['completedTarget'], equals(2));
      expect(map['totalTarget'], equals(8));
      expect(map['percentage'], equals(25));
      expect(map['completed'], isTrue);
      expect(map['createdAt'], isA<Timestamp>());
      expect(map.containsKey('updatedAt'), isTrue);
    });

    test('fromMap restores exact targets, percentage, and completion from Firestore map', () {
      final firestoreDoc = <String, dynamic>{
        'date': '2026-11-28',
        'targets': {
          'berjemur': true,
          'minumSusu': true,
          'jalanKaki': false,
          'stretching': false,
          'minumAir': true,
          'sayurHijau': false,
          'buahSegar': true,
          'tidurCukup': false,
        },
        'completedTarget': 4,
        'totalTarget': 8,
        'percentage': 50,
        'completed': true,
        'streakOnDate': 4,
        'createdAt': Timestamp.fromDate(DateTime(2026, 11, 28, 6, 0)),
        'completedAt': Timestamp.fromDate(DateTime(2026, 11, 28, 9, 0)),
      };

      final parsed = DailyTargetRecord.fromMap(
        firestoreDoc,
        defaultDateStr: '2026-11-28',
      );

      expect(parsed.dateStr, equals('2026-11-28'));
      expect(parsed.isCompleted, isTrue);
      expect(parsed.completedCount, equals(4));
      expect(parsed.totalCount, equals(8));
      expect(parsed.progressPercentage, equals(50));
      expect(parsed.progressRatio, closeTo(0.5, 0.001));
      expect(parsed.streakOnDate, equals(4));
      expect(parsed.createdAt, isNotNull);
      expect(parsed.completedAt, isNotNull);

      expect(parsed.items[0].title, equals('Berjemur pagi 10–15 menit'));
      expect(parsed.items[0].isCompleted, isTrue);
      expect(parsed.items[1].title, equals('Minum susu tinggi kalsium'));
      expect(parsed.items[1].isCompleted, isTrue);
      expect(parsed.items[2].title, equals('Jalan kaki minimal 30 menit'));
      expect(parsed.items[2].isCompleted, isFalse);
      expect(parsed.items[3].title, equals('Stretching minimal 10 menit'));
      expect(parsed.items[3].isCompleted, isFalse);
      expect(parsed.items[4].title, equals('Minum air putih minimal 8 gelas'));
      expect(parsed.items[4].isCompleted, isTrue);
      expect(parsed.items[5].title, equals('Makan sayur hijau'));
      expect(parsed.items[5].isCompleted, isFalse);
      expect(parsed.items[6].title, equals('Makan buah segar'));
      expect(parsed.items[6].isCompleted, isTrue);
      expect(parsed.items[7].title, equals('Tidur cukup (7–9 jam)'));
      expect(parsed.items[7].isCompleted, isFalse);
    });
  });

  group('DailyTargetService Persistence & Session Restore Tests', () {
    test('toggleItem and saveToday update summary and history, survive logout & re-login', () async {
      final service = DailyTargetService();
      final now = DateTime.now();
      final todayKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      // 1. User checks 2 items before pressing Simpan
      await service.toggleItem('sun', true);
      await service.toggleItem('milk', true);

      expect(service.todayRecord.completedCount, equals(2));
      expect(service.todayRecord.progressPercentage, equals(25));
      expect(service.todayRecord.progressRatio, closeTo(0.25, 0.001));
      expect(service.isTodayCompleted, isFalse);
      expect(service.currentStreak, equals(0));

      // Verify summary payload before Simpan still captures partial checklist progress
      final partialSummary = service.buildSummaryPayload(useServerTimestamp: false);
      expect(partialSummary['currentStreak'], equals(0));
      expect(partialSummary['completedTarget'], equals(2));
      expect(partialSummary['totalTarget'], equals(8));
      expect(partialSummary['todayPercentage'], equals(25));
      expect(partialSummary['todayProgress'], closeTo(0.25, 0.001));

      final partialHistory =
          service.todayRecord.toHistoryFirestoreMap(includeCreatedAt: true);

      // Simulate logout before Simpan -> clears local cache only
      service.clearLocalCache();
      expect(service.todayRecord.completedCount, equals(0));

      // Simulate login kembali on the same day -> partial checklist restored
      service.hydrateFromFirestoreData(
        summaryData: partialSummary,
        historyDocs: {todayKey: partialHistory},
        nowOverride: now,
      );

      expect(service.todayRecord.completedCount, equals(2));
      expect(service.todayRecord.progressPercentage, equals(25));
      expect(service.todayRecord.items[0].isCompleted, isTrue);
      expect(service.todayRecord.items[1].isCompleted, isTrue);
      expect(service.isTodayCompleted, isFalse);

      // 2. User presses Simpan
      await service.saveToday();

      expect(service.currentStreak, equals(1));
      expect(service.isTodayCompleted, isTrue);
      expect(service.lastCompletedDate, equals(todayKey));
      expect(service.historyRecords.length, equals(1));

      // User checks one more target on the same day after Simpan -> streak stays 1
      await service.toggleItem('water', true);
      expect(service.currentStreak, equals(1));
      expect(service.todayRecord.completedCount, equals(3));
      expect(service.todayRecord.progressPercentage, equals(38));

      final savedSummary = service.buildSummaryPayload(useServerTimestamp: false);
      final savedHistory =
          service.todayRecord.toHistoryFirestoreMap(includeCreatedAt: true);

      expect(savedSummary['currentStreak'], equals(1));
      expect(savedSummary['completedTarget'], equals(3));
      expect(savedSummary['todayPercentage'], equals(38));
      expect(savedSummary['todayProgress'], closeTo(0.375, 0.001));
      expect(savedSummary['lastCompletedDate'], equals(todayKey));

      // 3. Simulate Logout (clears local state) then Login kembali (hydrates from Firestore)
      service.clearLocalCache();
      expect(service.currentStreak, equals(0));
      expect(service.todayRecord.completedCount, equals(0));
      expect(service.historyRecords, isEmpty);

      service.hydrateFromFirestoreData(
        summaryData: savedSummary,
        historyDocs: {todayKey: savedHistory},
        nowOverride: now,
      );

      expect(service.currentStreak, equals(1));
      expect(service.isTodayCompleted, isTrue);
      expect(service.todayRecord.completedCount, equals(3));
      expect(service.todayRecord.totalCount, equals(8));
      expect(service.todayRecord.progressPercentage, equals(38));
      expect(service.todayRecord.items[0].isCompleted, isTrue);
      expect(service.todayRecord.items[1].isCompleted, isTrue);
      expect(service.todayRecord.items[4].isCompleted, isTrue);
      expect(service.historyRecords.length, equals(1));
      expect(service.historyRecords.first.dateStr, equals(todayKey));
    });

    test('Login on next day preserves currentStreak and previous history while starting today at 0%', () {
      final service = DailyTargetService();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final yesterdayKey =
          '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';

      service.hydrateFromFirestoreData(
        summaryData: {
          'currentStreak': 5,
          'todayProgress': 1.0,
          'todayPercentage': 100,
          'completedTarget': 8,
          'totalTarget': 8,
          'lastCompletedDate': yesterdayKey,
          'date': yesterdayKey,
        },
        historyDocs: {
          yesterdayKey: {
            'date': yesterdayKey,
            'targets': {
              'berjemur': true,
              'minumSusu': true,
              'jalanKaki': true,
              'stretching': true,
              'minumAir': true,
              'sayurHijau': true,
              'buahSegar': true,
              'tidurCukup': true,
            },
            'completedTarget': 8,
            'totalTarget': 8,
            'percentage': 100,
            'completed': true,
            'streakOnDate': 5,
          },
        },
        nowOverride: today,
      );

      expect(service.currentStreak, equals(5));
      expect(service.lastCompletedDate, equals(yesterdayKey));
      expect(service.isTodayCompleted, isFalse);
      expect(service.todayRecord.completedCount, equals(0));
      expect(service.todayRecord.progressPercentage, equals(0));
      expect(service.historyRecords.length, equals(1));
      expect(service.historyRecords.first.dateStr, equals(yesterdayKey));
      expect(service.historyRecords.first.date, equals(yesterday));
      // Slot index 5 = kemarin (true), index 6 = hari ini (false)
      expect(service.last7DaysStatus[5], isTrue);
      expect(service.last7DaysStatus[6], isFalse);
    });
  });

  group('DailyTarget UI Rendering Tests (8 Targets, Descriptions & Simpan Flow)', () {
    testWidgets('DailyTargetPage renders streak, progress, 8 exact targets with descriptions, and history after restore', (tester) async {
      final service = DailyTargetService();
      final now = DateTime.now();
      final todayKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      service.hydrateFromFirestoreData(
        summaryData: {
          'currentStreak': 4,
          'todayProgress': 0.25,
          'todayPercentage': 25,
          'completedTarget': 2,
          'totalTarget': 8,
          'lastCompletedDate': todayKey,
          'date': todayKey,
        },
        historyDocs: {
          todayKey: {
            'date': todayKey,
            'targets': {
              'berjemur': true,
              'minumSusu': true,
              'jalanKaki': false,
              'stretching': false,
              'minumAir': false,
              'sayurHijau': false,
              'buahSegar': false,
              'tidurCukup': false,
            },
            'completedTarget': 2,
            'totalTarget': 8,
            'percentage': 25,
            'completed': true,
            'streakOnDate': 4,
          },
        },
        nowOverride: now,
      );

      tester.view.physicalSize = const Size(800, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const DailyTargetPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Daily Target'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName ==
                  'assets/images/streak_flame_bone.png',
        ),
        findsOneWidget,
      );
      expect(find.text('4'), findsOneWidget);
      expect(find.text('Current Streak'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);
      expect(find.text('2 dari 8 target terselesaikan'), findsOneWidget);

      expect(find.text('Berjemur pagi 10–15 menit'), findsOneWidget);
      expect(find.text('Membantu tubuh memproduksi vitamin D.'), findsOneWidget);
      expect(find.text('Minum susu tinggi kalsium'), findsOneWidget);
      expect(find.text('Membantu memenuhi kebutuhan kalsium harian.'), findsOneWidget);
      expect(find.text('Jalan kaki minimal 30 menit'), findsOneWidget);
      expect(find.text('Latihan weight-bearing yang baik untuk tulang.'), findsOneWidget);
      expect(find.text('Stretching minimal 10 menit'), findsOneWidget);
      expect(find.text('Menjaga fleksibilitas otot dan sendi.'), findsOneWidget);
      expect(find.text('Minum air putih minimal 8 gelas'), findsOneWidget);
      expect(
        find.text('Menjaga hidrasi yang penting untuk fungsi tubuh dan kesehatan sendi.'),
        findsOneWidget,
      );
      expect(find.text('Makan sayur hijau'), findsOneWidget);
      expect(
        find.text('Misalnya bayam, brokoli, sawi, atau kangkung yang kaya vitamin K, magnesium, dan kalsium.'),
        findsOneWidget,
      );
      expect(find.text('Makan buah segar'), findsOneWidget);
      expect(
        find.text('Membantu memenuhi kebutuhan vitamin C yang berperan dalam pembentukan kolagen tulang.'),
        findsOneWidget,
      );
      expect(find.text('Tidur cukup (7–9 jam)'), findsOneWidget);
      expect(
        find.text('Berperan dalam proses regenerasi jaringan dan metabolisme tulang.'),
        findsOneWidget,
      );

      expect(find.text('Riwayat Daily Target'), findsOneWidget);

      // Open DailyTargetHistoryPage
      await tester.ensureVisible(find.text('Riwayat Daily Target'));
      await tester.tap(find.text('Riwayat Daily Target'));
      await tester.pumpAndSettle();

      expect(find.byType(DailyTargetHistoryPage), findsOneWidget);
      expect(find.text('2 dari 8 target terselesaikan'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);
    });

    testWidgets('DailyTargetPage renders cleanly without overflow on narrow phone viewport (360x780)', (tester) async {
      final service = DailyTargetService();
      final now = DateTime.now();
      final todayKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      service.hydrateFromFirestoreData(
        summaryData: {
          'currentStreak': 12,
          'todayProgress': 0.125,
          'todayPercentage': 13,
          'completedTarget': 1,
          'totalTarget': 8,
          'lastCompletedDate': todayKey,
          'date': todayKey,
        },
        historyDocs: {
          todayKey: {
            'date': todayKey,
            'targets': {
              'berjemur': true,
              'minumSusu': false,
              'jalanKaki': false,
              'stretching': false,
              'minumAir': false,
              'sayurHijau': false,
              'buahSegar': false,
              'tidurCukup': false,
            },
            'completedTarget': 1,
            'totalTarget': 8,
            'percentage': 13,
            'completed': true,
            'streakOnDate': 12,
          },
        },
        nowOverride: now,
      );

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const DailyTargetPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('12'), findsOneWidget);
      expect(find.text('Current Streak'), findsOneWidget);
      expect(find.text('Simpan'), findsOneWidget);
      expect(find.text('🎉 Daily Target Selesai'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Habit tracker flow: checking all 8 shows Simpan first without immediate dialog; tapping Simpan saves, updates streak, shows message and Success Card; next day resets cleanly', (tester) async {
      final service = DailyTargetService();
      final now = DateTime.now();
      final todayKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // 1. User menyelesaikan 2 dari 8 target (25%), keluar & buka kembali halaman
      await service.toggleItem('sun', true);
      await service.toggleItem('milk', true);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const DailyTargetPage(),
        ),
      );
      await tester.pumpAndSettle();

      // Checklist masih tampil dan kedua item tetap tercentang, Success Card belum tampil
      expect(find.text('Target Hari Ini'), findsOneWidget);
      expect(find.text('Berjemur pagi 10–15 menit'), findsOneWidget);
      expect(find.text('Minum susu tinggi kalsium'), findsOneWidget);
      expect(find.text('🎉 Daily Target Selesai'), findsNothing);
      expect(service.todayRecord.completedCount, equals(2));

      // 2. Selesaikan sisa 6 target hingga 100%
      const remainingTitles = [
        'Jalan kaki minimal 30 menit',
        'Stretching minimal 10 menit',
        'Minum air putih minimal 8 gelas',
        'Makan sayur hijau',
        'Makan buah segar',
        'Tidur cukup (7–9 jam)',
      ];
      for (final title in remainingTitles) {
        await tester.ensureVisible(find.text(title));
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
      }

      expect(service.todayRecord.progressPercentage, equals(100));

      // Ketika semua checklist selesai, JANGAN langsung tampilkan Success Card / dialog;
      // tombol "Simpan" harus muncul terlebih dahulu dan streak belum bertambah.
      expect(find.text('🎉 Daily Target Selesai'), findsNothing);
      expect(find.text('Berhasil simpan! Streak bertambah 🔥'), findsNothing);
      expect(find.text('Simpan'), findsOneWidget);
      expect(service.currentStreak, equals(0));

      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      // Setelah tombol Simpan ditekan: data disimpan, streak bertambah, snackbar & Success Card tampil
      expect(find.text('Berhasil simpan! Streak bertambah 🔥'), findsOneWidget);
      expect(find.text('🎉 Daily Target Selesai'), findsOneWidget);
      expect(
        find.text('Selamat, Anda telah menyelesaikan misi Daily Target.'),
        findsOneWidget,
      );
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('8 dari 8 target terselesaikan'), findsOneWidget);
      expect(find.text('Target Hari Ini'), findsNothing);
      expect(service.currentStreak, equals(1));
      expect(tester.takeException(), isNull);

      // Pastikan posisi Success Card berada di atas Progress Card (bagian atas setelah Current Streak)
      final successY =
          tester.getTopLeft(find.text('🎉 Daily Target Selesai')).dy;
      final progressY = tester.getTopLeft(find.text('Progress Hari Ini')).dy;
      expect(successY, lessThan(progressY));

      // 3. Simulasi keluar lalu buka kembali halaman di tanggal yang sama (via navigator / widget baru)
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const Scaffold(body: Text('Dashboard')),
        ),
      );
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const DailyTargetPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('🎉 Daily Target Selesai'), findsOneWidget);
      expect(find.text('Target Hari Ini'), findsNothing);
      expect(find.text('Berjemur pagi 10–15 menit'), findsNothing);

      // 4. Simulasi pergantian hari: hari kemarin tersimpan, hari baru mulai dari 0% tanpa Success Card
      service.clearLocalCache();
      final yesterday = DateTime(now.year, now.month, now.day)
          .subtract(const Duration(days: 1));
      final yesterdayKey =
          '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';

      service.hydrateFromFirestoreData(
        summaryData: {
          'currentStreak': 1,
          'todayProgress': 1.0,
          'todayPercentage': 100,
          'completedTarget': 8,
          'totalTarget': 8,
          'lastCompletedDate': yesterdayKey,
          'date': yesterdayKey,
        },
        historyDocs: {
          yesterdayKey: {
            'date': yesterdayKey,
            'targets': {
              'berjemur': true,
              'minumSusu': true,
              'jalanKaki': true,
              'stretching': true,
              'minumAir': true,
              'sayurHijau': true,
              'buahSegar': true,
              'tidurCukup': true,
            },
            'completedTarget': 8,
            'totalTarget': 8,
            'percentage': 100,
            'completed': true,
            'streakOnDate': 1,
          },
        },
        nowOverride: DateTime(now.year, now.month, now.day),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const DailyTargetPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(service.todayRecord.dateStr, equals(todayKey));
      expect(service.todayRecord.completedCount, equals(0));
      expect(service.todayRecord.progressPercentage, equals(0));
      expect(service.currentStreak, equals(1));
      expect(service.historyRecords.length, equals(1));
      expect(find.text('🎉 Daily Target Selesai'), findsNothing);
      expect(find.text('Target Hari Ini'), findsOneWidget);
      expect(find.text('Berjemur pagi 10–15 menit'), findsOneWidget);
      expect(find.text('Simpan'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Typography hierarchy & Simpan flow when partial progress was already saved earlier', (tester) async {
      final service = DailyTargetService();
      final now = DateTime.now();
      final todayKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      service.hydrateFromFirestoreData(
        summaryData: {
          'currentStreak': 2,
          'todayProgress': 0.25,
          'todayPercentage': 25,
          'completedTarget': 2,
          'totalTarget': 8,
          'lastCompletedDate': todayKey,
          'date': todayKey,
        },
        historyDocs: {
          todayKey: {
            'date': todayKey,
            'targets': {
              'berjemur': true,
              'minumSusu': true,
              'jalanKaki': false,
              'stretching': false,
              'minumAir': false,
              'sayurHijau': false,
              'buahSegar': false,
              'tidurCukup': false,
            },
            'completedTarget': 2,
            'totalTarget': 8,
            'percentage': 25,
            'completed': true,
            'streakOnDate': 2,
          },
        },
        nowOverride: now,
      );

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const DailyTargetPage(),
        ),
      );
      await tester.pumpAndSettle();

      // Verifikasi tipografi item: judul bold lebih besar 2 pt dari deskripsi abu-abu non-bold maxLines 2
      final titleWidget =
          tester.widget<Text>(find.text('Berjemur pagi 10–15 menit'));
      final descWidget =
          tester.widget<Text>(find.text('Membantu tubuh memproduksi vitamin D.'));
      expect(titleWidget.style?.fontWeight, equals(FontWeight.w700));
      expect(titleWidget.style?.fontSize, equals(16));
      expect(descWidget.style?.fontSize, equals(14));
      expect(
        titleWidget.style!.fontSize! - descWidget.style!.fontSize!,
        equals(2),
      );
      expect(descWidget.style?.fontWeight, equals(FontWeight.w400));
      expect(descWidget.style?.color, equals(const Color(0xFF64748B)));
      expect(descWidget.maxLines, equals(2));

      // Centang sisa 6 target hingga 100%
      const remainingTitles = [
        'Jalan kaki minimal 30 menit',
        'Stretching minimal 10 menit',
        'Minum air putih minimal 8 gelas',
        'Makan sayur hijau',
        'Makan buah segar',
        'Tidur cukup (7–9 jam)',
      ];
      for (final title in remainingTitles) {
        await tester.ensureVisible(find.text(title));
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
      }

      // Meski sebelumnya sudah completed=true (partial), setelah centang semua TIDAK langsung
      // memunculkan Success Card; tombol Simpan tetap harus ditekan lebih dulu.
      expect(find.text('🎉 Daily Target Selesai'), findsNothing);
      expect(find.text('Simpan'), findsOneWidget);

      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('Berhasil simpan! Streak bertambah 🔥'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.byIcon(Icons.local_fire_department_rounded),
        ),
        findsOneWidget,
      );
      expect(find.text('🎉 Daily Target Selesai'), findsOneWidget);
      expect(
        find.text('Selamat, Anda telah menyelesaikan misi Daily Target.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
