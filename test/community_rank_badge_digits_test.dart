// The number of a place stays inside the circle of its badge at every text
// scale. The badge keeps its size in the card (32 on the grid and the narrow
// ranking, 38 on the wide ranking and the large covers), so at text scale 2
// the digits of the first three places used to reach past the bottom of the
// circle. The painted digits (the ink, with the outline of a bare number) of
// the places 1, 3, 10 and 50 must lie inside the circle and sit at its centre,
// at text scale 1, 1.3 and 2, in the faces of Japanese, Chinese and Korean.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/screens/community/widgets/community_ranking_work_list.dart';
import 'package:niarim/services/theme_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/load_app_fonts.dart';

const _pixelRatio = 4.0;

/// The ink of a picture: its bounds and the farthest painted point from the
/// centre of the picture, in logical pixels.
({Rect bounds, double farthest})? _ink(ByteData bytes, int width, int height) {
  var left = width, top = height, right = -1, bottom = -1;
  var farthest = 0.0;
  final centre = Offset(width / 2, height / 2);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (bytes.getUint8((y * width + x) * 4 + 3) <= 24) continue;
      left = math.min(left, x);
      right = math.max(right, x);
      top = math.min(top, y);
      bottom = math.max(bottom, y);
      // The far corner of the pixel from the centre.
      final dx = math.max((x - centre.dx).abs(), (x + 1 - centre.dx).abs());
      final dy = math.max((y - centre.dy).abs(), (y + 1 - centre.dy).abs());
      farthest = math.max(farthest, math.sqrt(dx * dx + dy * dy));
    }
  }
  if (right < 0) return null;
  return (
    bounds: Rect.fromLTRB(
      left / _pixelRatio,
      top / _pixelRatio,
      (right + 1) / _pixelRatio,
      (bottom + 1) / _pixelRatio,
    ),
    farthest: farthest / _pixelRatio,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the number of a place lies inside the circle of its badge', (
    tester,
  ) async {
    await loadAppFonts(tester);
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeService();
    await theme.init();
    addTearDown(theme.dispose);
    final failures = <String>[];
    var checked = 0;

    for (final locale in const [Locale('ja'), Locale('zh'), Locale('ko')]) {
      final base = theme.themeDataFor(locale);
      // Only the digits are painted: the fill and the line of the circle are
      // made clear. A bare number keeps its outline (in the surface colour).
      final digitsOnly = base.copyWith(
        colorScheme: base.colorScheme.copyWith(
          tertiaryContainer: Colors.transparent,
          secondaryContainer: Colors.transparent,
          outline: Colors.transparent,
        ),
      );
      for (final small in const [true, false]) {
        final diameter = small ? 32.0 : 38.0;
        for (final rank in const [1, 3, 10, 50]) {
          double? heightAtOne;
          for (final scale in const [1.0, 1.3, 2.0]) {
            final name =
                '${locale.languageCode} ${small ? 'small' : 'large'} '
                'rank $rank x$scale';
            final boundary = GlobalKey();
            await tester.pumpWidget(
              MaterialApp(
                theme: digitsOnly,
                locale: locale,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                // On a card: the text style of the theme's body, as in the
                // lists.
                home: Material(
                  type: MaterialType.transparency,
                  child: Center(
                    child: RepaintBoundary(
                      key: boundary,
                      child: CommunityRankBadge(rank: rank, small: small),
                    ),
                  ),
                ),
              ),
            );
            await tester.pump();
            final render =
                boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            expect(render.size, Size.square(diameter), reason: name);
            final picture = await tester.runAsync(() async {
              final image = await render.toImage(pixelRatio: _pixelRatio);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              );
              final size = (width: image.width, height: image.height);
              image.dispose();
              return (bytes: bytes!, size: size);
            });
            final ink = _ink(
              picture!.bytes,
              picture.size.width,
              picture.size.height,
            );
            checked++;
            if (ink == null) {
              failures.add('$name: nothing painted');
              continue;
            }
            // Inside the line of the circle (1.6 wide), with or without a
            // drawn circle: a bare number takes the same room.
            final room = diameter / 2 - 1.6;
            if (ink.farthest > room) {
              failures.add(
                '$name: ink reaches ${ink.farthest.toStringAsFixed(2)} from '
                'the centre, past ${room.toStringAsFixed(2)}',
              );
            }
            final off = ink.bounds.center - Offset(diameter / 2, diameter / 2);
            if (off.dx.abs() > 1.0 || off.dy.abs() > 1.0) {
              failures.add(
                '$name: ink centred ${off.dx.toStringAsFixed(2)}, '
                '${off.dy.toStringAsFixed(2)} away from the circle\'s centre '
                '(bounds ${ink.bounds})',
              );
            }
            if (scale == 1.0) {
              heightAtOne = ink.bounds.height;
            } else if (scale == 1.3 && ink.bounds.height < heightAtOne! - 0.5) {
              // A larger text scale never draws smaller digits.
              failures.add(
                '$name: the digits are smaller than at x1 '
                '(${ink.bounds.height} < $heightAtOne)',
              );
            }
          }
        }
      }
    }

    expect(checked, 3 * 2 * 4 * 3);
    expect(failures, isEmpty, reason: failures.join('\n'));
  });
}
