import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/theme.dart';
import 'package:mobile/widgets/community_photo_grid.dart';
import 'package:mobile/widgets/media/media_gallery_screen.dart';

Map<String, dynamic> _video(String id) => {
  'id': id,
  'type': 'video',
  'url': 'https://cdn.example.com/$id.mp4',
  'thumbnail_url': null,
  'caption': null,
  'created_at': '2026-01-05T10:00:00Z',
};

Map<String, dynamic> _image(String id) => {
  'id': id,
  'type': 'image',
  'url': '',
  'thumbnail_url': null,
  'caption': null,
  'created_at': '2026-01-05T10:00:00Z',
};

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: CluvoTheme.lightTheme,
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: child,
      ),
    ),
  );
}

void main() {
  testWidgets('shows no See all button when media fits in preview', (
    tester,
  ) async {
    final media = [for (var i = 0; i < 6; i++) _image('m$i')];
    await tester.pumpWidget(
      _wrap(
        CommunityPhotoGrid(
          media: media,
          previewLimit: kEventMediaPreviewLimit,
          onSeeAll: () {},
        ),
      ),
    );

    expect(find.byKey(const ValueKey('event-media-tile-m5')), findsOneWidget);
    expect(find.textContaining('See all'), findsNothing);
  });

  testWidgets('preview tile opens the gallery with the complete event list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final media = [for (var i = 0; i < 8; i++) _video('v$i')];

    await tester.pumpWidget(
      _wrap(
        CommunityPhotoGrid(
          media: media,
          previewLimit: kEventMediaPreviewLimit,
          onSeeAll: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('event-media-tile-v5')), findsOneWidget);
    expect(find.byKey(const ValueKey('event-media-tile-v6')), findsNothing);
    expect(find.text('See all 8 photos & videos'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('event-media-tile-v0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.byType(MediaGalleryScreen), findsOneWidget);
    expect(find.text('1 / 8'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
