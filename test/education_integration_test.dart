import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/features/education/articles/article_detail_page.dart';
import 'package:oste/features/education/education_page.dart';
import 'package:oste/models/exercise_video_model.dart';
import 'package:oste/services/article_repository.dart';
import 'package:oste/services/exercise_video_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ExerciseVideoRepository().resetForTesting();
  });

  group('EducationPage, ArticleRepository & ExerciseVideoRepository Integration Tests', () {
    testWidgets('Renders Hero banner, Artikel Kesehatan, and Olahraga video sections',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: EducationPage(),
        ),
      );
      await tester.pump();

      // Header Osteo Edukasi
      expect(find.text('Edukasi'), findsWidgets);
      expect(find.text('PANDUAN KESEHATAN TULANG'), findsOneWidget);

      // Section 1: Artikel Kesehatan
      expect(find.text('Artikel Kesehatan'), findsOneWidget);
      final publishedArticles = ArticleRepository().publishedArticles;
      expect(publishedArticles.isNotEmpty, isTrue);
      expect(find.text(publishedArticles.first.title), findsOneWidget);

      // Section 2: Olahraga
      expect(find.text('Olahraga'), findsOneWidget);
      final videos = ExerciseVideoRepository().allVideos;
      expect(videos.isNotEmpty, isTrue);
      expect(find.text(videos.first.title), findsOneWidget);
      expect(find.text(videos.first.channel), findsOneWidget);
    });

    testWidgets('Tapping article card navigates to ArticleDetailPage',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: EducationPage(),
        ),
      );
      await tester.pump();

      final firstArticle = ArticleRepository().publishedArticles.first;

      await tester.tap(find.text(firstArticle.title));
      await tester.pumpAndSettle();

      expect(find.byType(ArticleDetailPage), findsOneWidget);
    });

    testWidgets(
        'Admin adding an exercise video immediately appears in EducationPage without manual reload',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: EducationPage(),
        ),
      );
      await tester.pump();

      expect(find.text('Senam Peregangan Pagi Osteo'), findsNothing);

      // Admin adds video via ExerciseVideoRepository
      await ExerciseVideoRepository().addVideo(
        const ExerciseVideoModel(
          id: 'vid_test_add',
          title: 'Senam Peregangan Pagi Osteo',
          youtubeUrl: 'https://youtu.be/test1234567',
          thumbnailUrl: 'https://img.youtube.com/vi/test1234567/hqdefault.jpg',
          duration: '08:30',
          channel: 'Dokter Tulang Indonesia',
        ),
      );

      // Pump to trigger reactive AnimatedBuilder
      await tester.pump();

      // Should immediately appear
      expect(find.text('Senam Peregangan Pagi Osteo'), findsOneWidget);
      expect(find.text('Dokter Tulang Indonesia'), findsOneWidget);
    });

    testWidgets(
        'Admin editing an exercise video immediately reflects changes in EducationPage',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: EducationPage(),
        ),
      );
      await tester.pump();

      final initialFirst = ExerciseVideoRepository().allVideos.first;
      expect(find.text(initialFirst.title), findsOneWidget);

      // Admin updates the video
      await ExerciseVideoRepository().updateVideo(
        initialFirst.copyWith(
          title: 'Latihan Kekuatan Tulang (Versi Terbaru 2026)',
          channel: 'Channel Diperbarui',
        ),
      );

      await tester.pump();

      // Should immediately display the updated title & channel
      expect(find.text('Latihan Kekuatan Tulang (Versi Terbaru 2026)'), findsOneWidget);
      expect(find.text('Channel Diperbarui'), findsOneWidget);
      expect(find.text(initialFirst.title), findsNothing);
    });

    testWidgets(
        'Admin deleting an exercise video immediately removes it from EducationPage',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: EducationPage(),
        ),
      );
      await tester.pump();

      final videoToDelete = ExerciseVideoRepository().allVideos.last;
      expect(find.text(videoToDelete.title), findsOneWidget);

      // Admin deletes the video
      await ExerciseVideoRepository().deleteVideo(videoToDelete.id);

      await tester.pump();

      // Should immediately disappear
      expect(find.text(videoToDelete.title), findsNothing);
    });
  });
}
