import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/models/app_theme_preset.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/screens/community/widgets/community_floating_preview.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/screens/community/widgets/community_youtube_player.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:niarim/widgets/collection_action_controls.dart';
import 'package:niarim/widgets/menu_surface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'community_header_quality_test.dart' as quality;

import 'helpers/icon_button_color.dart';

void main() {
  testWidgets(
    'configured colors reach cards and preview without neutral replacement',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final themes = ThemeService();
      await themes.init();
      final community = CommunityService();
      final preview = CommunityPreviewService();
      addTearDown(themes.dispose);
      addTearDown(community.dispose);
      addTearDown(preview.dispose);
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final work = CommunityWork(
        id: 'abcdefghijk',
        title: 'Preview video',
        authorId: 'preview-author',
        authorName: 'Creator',
        likeCount: 0,
        bookmarkCount: 0,
        postedAt: DateTime.utc(2026),
        durationSeconds: 30,
        thumbnailColorIndex: 0,
      );
      community.applyServerWork(work);
      CommunityYoutubePlayer.debugPlayerBuilder = (_, _, _) =>
          const SizedBox.expand();
      addTearDown(() => CommunityYoutubePlayer.debugPlayerBuilder = null);
      for (final preset in [
        AppThemePreset.defaultLight.copyWith(
          id: ThemeService.customCurrentId,
          textColor: const Color(0xFF16593A),
          menuTextColor: const Color(0xFF17325A),
          buttonTextColor: const Color(0xFFFFE3FC),
          selectionTextColor: const Color(0xFFCAF3ED),
          menuBgColor: const Color(0xFFFFE5B7),
          panelBgColor: const Color(0xFFEAF1D5),
          accentColor: const Color(0xFF9C4AB5),
          accentTextColor: const Color(0xFF7A2E8F),
          selectionColor: const Color(0xFFD65F31),
        ),
        AppThemePreset.defaultDark.copyWith(
          id: ThemeService.customCurrentId,
          textColor: const Color(0xFFF1D596),
          menuTextColor: const Color(0xFFD7E8FE),
          buttonTextColor: const Color(0xFF17325A),
          selectionTextColor: const Color(0xFF271938),
          menuBgColor: const Color(0xFF23354A),
          panelBgColor: const Color(0xFF1C2833),
          accentColor: const Color(0xFF78AFC5),
          accentTextColor: const Color(0xFFBFE3F2),
          selectionColor: const Color(0xFFC681A6),
        ),
      ]) {
        themes.previewCurrent(preset);
        preview.show(work);
        // Wide enough for the words "Details" in the test font (each letter
        // a square) beside a handle in the middle of the window.
        preview.updateScale(2);
        await tester.pumpWidget(
          quality.host(
            themes,
            community,
            preview,
            locale: const Locale('en'),
            scale: 1,
          ),
        );
        await tester.pumpAndSettle();
        final root = find.byType(CommunityFloatingPreview);
        final bar = find.descendant(
          of: root,
          matching: find.byKey(const Key('communityPreviewControls')),
        );
        expect(tester.widget<Container>(bar).color, preset.menuBgColor);
        for (final button in tester.widgetList<IconButton>(
          find.descendant(of: bar, matching: find.byType(IconButton)),
        )) {
          expect(iconButtonColor(button), preset.menuTextColor);
        }
        final details = tester.renderObject<RenderParagraph>(
          find.descendant(of: bar, matching: find.text('Details')),
        );
        expect(details.text.style!.color, preset.menuTextColor);
        // The outline that makes Details read as a button is drawn between
        // the menu text and background colours.
        final detailsButton = tester.widget<OutlinedButton>(
          find.descendant(of: bar, matching: find.byType(OutlinedButton)),
        );
        expect(
          detailsButton.style!.side!.resolve(<WidgetState>{})!.color,
          Color.lerp(preset.menuBgColor, preset.menuTextColor, .55),
        );
        final card = find.byType(CommunityWorkCard).first;
        expect(
          tester
              .widget<Card>(
                find.descendant(of: card, matching: find.byType(Card)),
              )
              .color,
          preset.menuBgColor,
        );
        // Bookmark/recommend in the not-done state: the menu background
        // fills the circle and the configured accent text colour (kept
        // distinct from both the accent and the menu text above) draws
        // the icon and its border. The tile's three-dot menu is neutral:
        // the ordinary action frame (no fill/border of its own, so the
        // card colour shows through) and the count text's menu-surface
        // detail colour for the glyph.
        final circles = find.descendant(
          of: card,
          matching: find.byType(CollectionActionFrame),
        );
        expect(circles, findsNWidgets(3));
        final glyphs = <IconData>{};
        final detailColor = menuSurfaceScheme(
          tester.element(card),
        ).onSurfaceVariant;
        for (var i = 0; i < 3; i++) {
          final circle = circles.at(i);
          final frame = tester.widget<CollectionActionFrame>(circle);
          final icon = tester.widget<Icon>(
            find.descendant(of: circle, matching: find.byType(Icon)),
          );
          glyphs.add(icon.icon!);
          if (icon.icon == Icons.more_vert) {
            expect(frame.fillColor, isNull);
            expect(frame.borderColor, isNull);
            expect(icon.color, detailColor);
          } else {
            expect(frame.fillColor, preset.menuBgColor);
            expect(frame.borderColor, preset.effectiveAccentTextColor);
            expect(icon.color, preset.effectiveAccentTextColor);
          }
        }
        expect(glyphs, {Icons.bookmark_border, Icons.repeat, Icons.more_vert});
        // The floating preview can cover the plaza's expanded search header.
        // Move it by its grip before operating the underlying menu.
        final drag = find.descendant(
          of: root,
          matching: find.byKey(const Key('communityPreviewGrip')),
        );
        await tester.drag(drag, const Offset(600, 250));
        await tester.pumpAndSettle();
        final videoFilter = find.byKey(const Key('communitySortButton'));
        expect(videoFilter.hitTestable(), findsOneWidget);
        await tester.tap(videoFilter);
        await tester.pumpAndSettle();
        final item = find.byWidgetPredicate(
          (w) => w is CheckedPopupMenuItem<String> && w.value == 'newest',
        );
        final menu = find
            .ancestor(of: item, matching: find.byType(Material))
            .first;
        expect(
          tester.widget<Material>(menu).color,
          preset.menuBgColor,
          reason: 'A menu must use the configured menu background',
        );
        await tester.tap(item);
        await tester.pumpAndSettle();
        // Play and pause are the YouTube player's own controls: the bar has
        // no play button of its own.
        expect(
          find.descendant(of: bar, matching: find.byIcon(Icons.pause)),
          findsNothing,
        );
        expect(
          find.descendant(of: bar, matching: find.byIcon(Icons.play_arrow)),
          findsNothing,
        );
        expect(preview.work?.id, work.id);
        expect(themes.current.toJson(), preset.toJson());
      }
      await tester.tap(
        find.ancestor(
          of: find.descendant(
            of: find.byType(CommunityFloatingPreview),
            matching: find.byIcon(Icons.close),
          ),
          matching: find.byType(IconButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(preview.work, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
