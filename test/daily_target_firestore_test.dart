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
      items[0].isCompleted = true; // Berjemur 15 menit -> berjemur
      items[2].isCompleted = true; // Jalan kaki 30 menit -> jalanKaki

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
      expect(targets['vitaminD'], isFalse);

      expect(map['completedTarget'], equals(2));
      expect(map['totalTarget'], equals(5));
      expect(map['percentage'], equals(40));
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
          'vitaminD': true,
        },
        'completedTarget': 3,
        'totalTarget': 5,
        'percentage': 60,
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
      expect(parsed.completedCount, equals(3));
      expect(parsed.totalCount, equals(5));
      expect(parsed.progressPercentage, equals(60));
      expect(parsed.progressRatio, closeTo(0.6, 0.001));
      expect(parsed.streakOnDate, equals(4));
      expect(parsed.createdAt, isNotNull);
      expect(parsed.completedAt, isNotNull);

      expect(parsed.items[0].title, equals('Berjemur 15 menit'));
      expect(parsed.items[0].isCompleted, isTrue);
      expect(parsed.items[1].title, equals('Minum susu tinggi kalsium'));
      expect(parsed.items[1].isCompleted, isTrue);
      expect(parsed.items[2].title, equals('Jalan kaki 30 menit'));
      expect(parsed.items[2].isCompleted, isFalse);
      expect(parsed.items[3].title, equals('Stretching 10 menit'));
      expect(parsed.items[3].isCompleted, isFalse);
      expect(parsed.items[4].title, equals('Minum vitamin D'));
      expect(parsed.items[4].isCompleted, isTrue);
    });
  });

  group('DailyTargetService Persistence & Session Restore Tests', () {
    test('toggleItem and saveToday update summary and history, survive logout & re-login', () async {
      final service = DailyTargetService();
      final now = DateTime.now();
      final todayKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      // 1. User checks 2 items before pressing Selesai
      await service.toggleItem('sun', true);
      await service.toggleItem('milk', true);

      expect(service.todayRecord.completedCount, equals(2));
      expect(service.todayRecord.progressPercentage, equals(40));
      expect(service.todayRecord.progressRatio, closeTo(0.4, 0.001));
      expect(service.isTodayCompleted, isFalse);
      expect(service.currentStreak, equals(0));

      // Verify summary payload before Selesai still captures partial checklist progress
      final partialSummary = service.buildSummaryPayload(useServerTimestamp: false);
      expect(partialSummary['currentStreak'], equals(0));
      expect(partialSummary['completedTarget'], equals(2));
      expect(partialSummary['totalTarget'], equals(5));
      expect(partialSummary['todayPercentage'], equals(40));
      expect(partialSummary['todayProgress'], closeTo(0.4, 0.001));

      final partialHistory =
          service.todayRecord.toHistoryFirestoreMap(includeCreatedAt: true);

      // Simulate logout before Selesai -> clears local cache only
      service.clearLocalCache();
      expect(service.todayRecord.completedCount, equals(0));

      // Simulate login kembali on the same day -> partial checklist restored
      service.hydrateFromFirestoreData(
        summaryData: partialSummary,
        historyDocs: {todayKey: partialHistory},
        nowOverride: now,
      );

      expect(service.todayRecord.completedCount, equals(2));
      expect(service.todayRecord.progressPercentage, equals(40));
      expect(service.todayRecord.items[0].isCompleted, isTrue);
      expect(service.todayRecord.items[1].isCompleted, isTrue);
      expect(service.isTodayCompleted, isFalse);

      // 2. User presses Selesai
      await service.saveToday();

      expect(service.currentStreak, equals(1));
      expect(service.isTodayCompleted, isTrue);
      expect(service.lastCompletedDate, equals(todayKey));
      expect(service.historyRecords.length, equals(1));

      // User checks one more target on the same day after Selesai -> streak stays 1
      await service.toggleItem('vitamin_d', true);
      expect(service.currentStreak, equals(1));
      expect(service.todayRecord.completedCount, equals(3));
      expect(service.todayRecord.progressPercentage, equals(60));

      final savedSummary = service.buildSummaryPayload(useServerTimestamp: false);
      final savedHistory =
          service.todayRecord.toHistoryFirestoreMap(includeCreatedAt: true);

      expect(savedSummary['currentStreak'], equals(1));
      expect(savedSummary['completedTarget'], equals(3));
      expect(savedSummary['todayPercentage'], equals(60));
      expect(savedSummary['todayProgress'], closeTo(0.6, 0.001));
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
      expect(service.todayRecord.totalCount, equals(5));
      expect(service.todayRecord.progressPercentage, equals(60));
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
          'completedTarget': 5,
          'totalTarget': 5,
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
              'vitaminD': true,
            },
            'completedTarget': 5,
            'totalTarget': 5,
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

  group('DailyTarget UI Rendering Tests (Unchanged Design & Target Names)', () {
    testWidgets('DailyTargetPage renders streak, progress, 5 exact targets, and history after restore', (tester) async {
      final service = DailyTargetService();
      final now = DateTime.now();
      final todayKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      service.hydrateFromFirestoreData(
        summaryData: {
          'currentStreak': 4,
          'todayProgress': 0.4,
          'todayPercentage': 40,
          'completedTarget': 2,
          'totalTarget': 5,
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
              'vitaminD': false,
            },
            'completedTarget': 2,
            'totalTarget': 5,
            'percentage': 40,
            'completed': true,
            'streakOnDate': 4,
          },
        },
        nowOverride: now,
      );

      tester.view.physicalSize = const Size(800, 1800);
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
      expect(find.text('40%'), findsOneWidget);
      expect(find.text('2 dari 5 target terselesaikan'), findsOneWidget);

      expect(find.text('Berjemur 15 menit'), findsOneWidget);
      expect(find.text('Minum susu tinggi kalsium'), findsOneWidget);
      expect(find.text('Jalan kaki 30 menit'), findsOneWidget);
      expect(find.text('Stretching 10 menit'), findsOneWidget);
      expect(find.text('Minum vitamin D'), findsOneWidget);

      expect(find.text('Riwayat Daily Target'), findsOneWidget);

      // Open DailyTargetHistoryPage
      await tester.tap(find.text('Riwayat Daily Target'));
      await tester.pumpAndSettle();

      expect(find.byType(DailyTargetHistoryPage), findsOneWidget);
      expect(find.text('2 dari 5 target terselesaikan'), findsOneWidget);
      expect(find.text('40%'), findsOneWidget);
    });

    testWidgets('DailyTargetPage renders cleanly without overflow on narrow phone viewport (360x780)', (tester) async {
      final service = DailyTargetService();
      final now = DateTime.now();
      final todayKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      service.hydrateFromFirestoreData(
        summaryData: {
          'currentStreak': 12,
          'todayProgress': 0.2,
          'todayPercentage': 20,
          'completedTarget': 1,
          'totalTarget': 5,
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
              'vitaminD': false,
            },
            'completedTarget': 1,
            'totalTarget': 5,
            'percentage': 20,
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
      expect(find.text('Selesai'), findsOneWidget);
      expect(find.text('🎉 Daily Target Selesai'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Habit tracker flow: <100% keeps checklist editable; 100% shows Success Card & hides checklist; next day resets cleanly', (tester) async {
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

      // 1. User menyelesaikan 2 dari 5 target (40%), keluar & buka kembali halaman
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
      expect(find.text('Berjemur 15 menit'), findsOneWidget);
      expect(find.text('Minum susu tinggi kalsium'), findsOneWidget);
      expect(find.text('🎉 Daily Target Selesai'), findsNothing);
      expect(service.todayRecord.completedCount, equals(2));

      // 2. Selesaikan sisa 3 target hingga 100%, lalu tekan Selesai
      await tester.ensureVisible(find.text('Jalan kaki 30 menit'));
      await tester.tap(find.text('Jalan kaki 30 menit'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Stretching 10 menit'));
      await tester.tap(find.text('Stretching 10 menit'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Minum vitamin D'));
      await tester.tap(find.text('Minum vitamin D'));
      await tester.pumpAndSettle();

      expect(service.todayRecord.progressPercentage, equals(100));

      await tester.ensureVisible(find.text('Selesai'));
      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();

      // Setelah 100% selesai: checklist tersembunyi, Success Card & Progress 100% tampil tanpa overflow
      expect(find.text('🎉 Daily Target Selesai'), findsOneWidget);
      expect(
        find.textContaining('Semua target hari ini berhasil kamu selesaikan'),
        findsOneWidget,
      );
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('5 dari 5 target terselesaikan'), findsOneWidget);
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
      expect(find.text('Berjemur 15 menit'), findsNothing);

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
          'completedTarget': 5,
          'totalTarget': 5,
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
              'vitaminD': true,
            },
            'completedTarget': 5,
            'totalTarget': 5,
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
      expect(find.text('Berjemur 15 menit'), findsOneWidget);
      expect(find.text('Selesai'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
