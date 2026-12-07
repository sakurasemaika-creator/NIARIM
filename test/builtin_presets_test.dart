import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:niarim/engine/procedural_texture.dart';
import 'package:niarim/models/asset_tags.dart';
import 'package:niarim/models/brush.dart';
import 'package:niarim/models/tone.dart';
import 'package:niarim/services/brush_service.dart';
import 'package:niarim/services/stamp_service.dart';
import 'package:niarim/services/tone_service.dart';
import 'package:niarim/utils/creative_image_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// alphaが立っている画素の割合（0.0〜1.0）。
double _inkRatio(Uint8List rgba) {
  var n = 0;
  for (int i = 3; i < rgba.length; i += 4) {
    if (rgba[i] != 0) n++;
  }
  return n / (rgba.length / 4);
}

/// alphaが255（インクで埋まった）画素の割合（0.0〜1.0）。
double _solidRatio(Uint8List rgba) {
  var n = 0;
  for (int i = 3; i < rgba.length; i += 4) {
    if (rgba[i] == 255) n++;
  }
  return n / (rgba.length / 4);
}

/// インクの量（alphaの合計を全面ベタの量で割った値、0.0〜1.0）。
double _inkShare(Uint8List rgba) {
  var sum = 0;
  for (int i = 3; i < rgba.length; i += 4) {
    sum += rgba[i];
  }
  return sum / (rgba.length / 4 * 255);
}

/// パターンの同一性を比較するためのキー（alphaチャンネルの並び）。縁を
/// 画素の中の覆う割合で描くトーン（網点・ストッキング・タイツ）は、インクの
/// ある画素の並びが同じでも濃さで別の模様になるので、alphaの値そのもので
/// 比べる。
String _alphaSignature(Uint8List rgba) =>
    String.fromCharCodes([for (int i = 3; i < rgba.length; i += 4) rgba[i]]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('every preset uses a bundled PNG with transparent pixels', () async {
    final brushes = BrushService();
    final tones = ToneService();
    final stamps = StampService();
    await brushes.init();
    await tones.init();
    await stamps.init();
    for (final brush in brushes.brushes) {
      expect(brush.resolvedCustomImagePaths, isNotEmpty, reason: brush.name);
    }
    final paths = {
      for (final brush in brushes.brushes) ...brush.resolvedCustomImagePaths,
      for (final tone in tones.tones) tone.texturePath,
      for (final stamp in stamps.stamps) stamp.imagePath,
    };
    for (final path in paths) {
      expect(path, endsWith('.png'));
      final png = await readCreativeImageSource(path!);
      final image = img.decodePng(png!);
      expect(image, isNotNull, reason: path);
      // See-through pixels (an 80 denier tights tone has a little yarn on
      // every pixel, but its mesh holes stay mostly clear).
      expect(image!.any((pixel) => pixel.a < 64), isTrue, reason: path);
      expect(image.any((pixel) => pixel.a > 0), isTrue, reason: path);
    }
    brushes.dispose();
    tones.dispose();
    stamps.dispose();
  });

  group('組み込みトーン', () {
    test('すべて描画され、白紙にも塗りつぶしにもならない', () async {
      final service = ToneService();
      await service.init();
      await Future.wait(service.tones.map(ensureToneTextureLoaded));
      expect(service.tones.length, greaterThanOrEqualTo(62));

      for (final tone in service.tones) {
        final rgba = generateBuiltInToneTexture(tone);
        // 0なら何も描かれておらず、全部の画素が埋まっていれば全面ベタで
        // トーンとして機能しない。どちらも「名前の分岐に失敗して意図した模様が
        // 出ていない」サイン（80デニールのタイツはどの画素にも少し糸がかかるが、
        // 網目の穴は残る）。
        expect(
          _inkRatio(rgba),
          greaterThan(0.0),
          reason: '${tone.name} は何も描画されていない',
        );
        expect(_solidRatio(rgba), lessThan(1.0), reason: '${tone.name} が全面ベタ');
      }
    });

    // アルゴリズムの定義上どうしても一致してしまう組み合わせ。
    //
    // 4×4 Bayer行列のオーダードディザは、閾値がちょうど25%・50%のとき、
    // 定義から次の模様と厳密に一致する：
    //   - 25%：閾値未満になる4マス（値0〜3）は行・列とも偶数位置に来るため、
    //     2px間隔の格子点＝「ピクセル散らし」と同じ配置になる。
    //   - 50%：閾値未満になる8マスは (x+y) が偶数の位置に一致するため、
    //     「ピクセル市松」と同じ配置になる。
    //
    // どちらも実装ミスではなく数学的な必然。利用者から見ると「散らし」
    // 「市松」という形の名前で探す人と、「25%」「50%」という濃さで探す人が
    // いるため、どちらの入口も残す判断をしている。
    // 名前の変更で検証が壊れないよう、組み込み素材のIDで組を比較する。
    String key(Iterable<String> ids) => (ids.toList()..sort()).join('|');
    final knownIdenticalPairs = {
      key(['Tone0009', 'Tone0017']), // 散らしと標準25%
      key(['Tone0007', 'Tone0019']), // 市松と標準50%
    };

    test('素材画像がそれぞれ別の模様になっている', () async {
      final service = ToneService();
      await service.init();
      await Future.wait(service.tones.map(ensureToneTextureLoaded));
      // 「ピクセルディザ」は「ピクセル」を、「ピクセル格子」は「格子」を
      // 含む、といった包含関係があるため、判定順序を間違えると別のトーンが
      // 同じ模様になる。全件の模様を突き合わせ、上記の既知の一致を除いて
      // 重複が無いことを確かめる。
      final groups = <String, List<Tone>>{};
      for (final tone in service.tones) {
        groups
            .putIfAbsent(
              _alphaSignature(generateBuiltInToneTexture(tone)),
              () => [],
            )
            .add(tone);
      }
      final unexpected = groups.values
          .where((g) => g.length > 1)
          .where((g) => !knownIdenticalPairs.contains(key(g.map((t) => t.id))))
          .map((g) => g.map((t) => t.name).join(' == '))
          .toList();
      expect(unexpected, isEmpty, reason: '同じ模様になっているトーンがある');
    });

    test('模様は毎回同じ（砂目系が乱数で変わらない）', () async {
      final service = ToneService();
      await service.init();
      await Future.wait(service.tones.map(ensureToneTextureLoaded));
      for (final tone in service.tones.where((t) => t.name.contains('砂目'))) {
        final a = _alphaSignature(generateBuiltInToneTexture(tone));
        final b = _alphaSignature(generateBuiltInToneTexture(tone));
        expect(a, b, reason: '${tone.name} が生成のたびに変わっている');
      }
    });

    test('網点は指定した割合が濃いほどインクが増える', () async {
      final service = ToneService();
      await service.init();
      await Future.wait(service.tones.map(ensureToneTextureLoaded));
      final dots = service.tones.where((t) => t.name.startsWith('網点')).toList();
      expect(dots.length, greaterThanOrEqualTo(9));
      final ratios = [
        for (final t in dots)
          (
            percent: int.parse(RegExp(r'(\d+)%').firstMatch(t.name)!.group(1)!),
            ink: _inkRatio(generateBuiltInToneTexture(t)),
          ),
      ]..sort((a, b) => a.percent.compareTo(b.percent));
      for (int i = 1; i < ratios.length; i++) {
        expect(
          ratios[i].ink,
          greaterThan(ratios[i - 1].ink),
          reason:
              '網点 ${ratios[i].percent}% が '
              '${ratios[i - 1].percent}% より濃くない',
        );
      }
    });

    test('網点のインクの量は名前の割合（±1ポイント）', () async {
      // 所有者の判断（2026-11-28）「網点の濃さは名前の通りにして」。以前は
      // 50%で約35%、90%で約58%しかインクが無かった。
      final service = ToneService();
      await service.init();
      await Future.wait(service.tones.map(ensureToneTextureLoaded));
      final dots = service.tones.where((t) => t.name.startsWith('網点')).toList();
      expect(dots.length, greaterThanOrEqualTo(9));
      for (final tone in dots) {
        final percent = int.parse(
          RegExp(r'(\d+)%').firstMatch(tone.name)!.group(1)!,
        );
        // The bundled image and the pattern made from the name agree.
        for (final rgba in [
          generateBuiltInToneTexture(tone),
          generateBuiltInToneTexture(Tone(id: tone.id, name: tone.name)),
        ]) {
          expect(
            _inkShare(rgba),
            closeTo(percent / 100, 0.01),
            reason: '${tone.name} のインクが ${_inkShare(rgba)}',
          );
        }
      }
    });

    test('ストッキング・タイツはデニールが上がるほど濃く、網目の間隔は同じ', () async {
      // 「タイツってデニール数が上がるほど濃く黒く見えるはずなのですが現状
      // そうでもありませんよね？」（所有者、2026-11-28）。以前のインクは
      // 10・20・30・40・60・80デニールで56・44・36・56・44・51%だった。
      final service = ToneService();
      await service.init();
      await Future.wait(service.tones.map(ensureToneTextureLoaded));
      final hosiery = [
        for (final tone in service.tones)
          if (RegExp(r'^(ストッキング|タイツ) (\d+)デニール$').firstMatch(tone.name)
              case final m?)
            (denier: int.parse(m.group(2)!), tone: tone),
      ]..sort((a, b) => a.denier.compareTo(b.denier));
      expect([for (final h in hosiery) h.denier], [10, 20, 30, 40, 60, 80]);
      // 日本の呼び方：30デニール未満はストッキング、30以上はタイツ。
      for (final h in hosiery) {
        expect(
          h.tone.name,
          startsWith(h.denier < 30 ? 'ストッキング' : 'タイツ'),
          reason: h.tone.id,
        );
      }
      final inks = [
        for (final h in hosiery) _inkShare(generateBuiltInToneTexture(h.tone)),
      ];
      for (var i = 1; i < inks.length; i++) {
        expect(
          inks[i] - inks[i - 1],
          greaterThan(0.08),
          reason: '${hosiery[i].denier}デニールが${hosiery[i - 1].denier}より濃くない',
        );
      }
      // 20デニールは肌がはっきり透け、80デニールはほとんど透けない。
      expect(inks[1], lessThan(0.3));
      expect(inks.last, greaterThan(0.8));
      // Every denier has the same mesh pitch; only the yarn gets thicker.
      int pitchOf(Tone tone) {
        final size = toneTileSize(tone);
        final rgba = generateBuiltInToneTexture(tone);
        for (var p = 1; p < size; p++) {
          var same = true;
          for (var i = 0; i < size * size && same; i++) {
            final x = i % size, y = i ~/ size;
            same = rgba[i * 4 + 3] == rgba[(y * size + (x + p) % size) * 4 + 3];
          }
          if (same) return p;
        }
        return size;
      }

      expect({for (final h in hosiery) pitchOf(h.tone)}, hasLength(1));
    });

    test('ピクセルディザは指定した割合とインク量がおおむね一致する', () async {
      final service = ToneService();
      await service.init();
      await Future.wait(service.tones.map(ensureToneTextureLoaded));
      for (final tone in service.tones.where(
        (t) => t.name.contains('ピクセルディザ'),
      )) {
        final percent = int.parse(
          RegExp(r'(\d+)%').firstMatch(tone.name)!.group(1)!,
        );
        final ink = _inkRatio(generateBuiltInToneTexture(tone));
        // Bayer行列の段階数の都合で丸め誤差が出るため許容幅を持たせる。
        expect(
          (ink - percent / 100.0).abs(),
          lessThan(0.13),
          reason: '${tone.name} の実測インク量が $ink',
        );
      }
    });
  });

  group('組み込みスタンプ', () {
    test('すべて図形が描画され、別々の形になっている', () async {
      final service = StampService();
      await service.init();
      expect(service.stamps.length, greaterThanOrEqualTo(24));

      final seen = <String, String>{};
      for (final stamp in service.stamps) {
        final rgba = await generateBuiltInStampTexture(stamp);
        final ratio = _inkRatio(rgba);
        expect(ratio, greaterThan(0.0), reason: '${stamp.name} が空');
        expect(ratio, lessThan(1.0), reason: '${stamp.name} が全面ベタ');
        final sig = _alphaSignature(rgba);
        final dup = seen[sig];
        expect(
          dup,
          isNull,
          reason:
              '「${stamp.name}」と「$dup」が同じ形になっている'
              '（_shapePathForNameの判定順序を確認すること）',
        );
        seen[sig] = stamp.name;
      }
    });
  });

  group('組み込みブラシ', () {
    test('IDと名前が重複していない', () async {
      final service = BrushService();
      await service.init();
      expect(service.brushes.length, greaterThanOrEqualTo(15));
      expect(
        service.brushes.map((b) => b.id).toSet(),
        hasLength(service.brushes.length),
      );
      expect(
        service.brushes.map((b) => b.name).toSet(),
        hasLength(service.brushes.length),
      );
    });

    test('名称から期待する描画特性が組み込み設定に存在する', () {
      final brushes = {for (final b in BrushService.builtInBrushes) b.name: b};
      final air = brushes['エアブラシ']!;
      final blur = brushes['ぼかし']!;
      final watercolor = brushes['水彩']!;
      final pencil = brushes['鉛筆']!;
      final chalk = brushes['チョーク']!;
      final marker = brushes['マーカーペン']!;
      final pixel = brushes['ピクセルペン']!;
      final glitter = brushes['グリッターペン']!;

      // A soft tool must not rasterize as a crisp marker.
      expect(air.pixelMode, isFalse);
      expect(air.pressureOn.blur.enabled, isTrue);
      expect(air.pressureOff.blur.value, greaterThan(0));
      // The airbrush is soft at its edge, not see-through: its centre is the
      // chosen colour.
      expect(air.opacity, 100);
      expect(
        blur.pressureOff.blur.value,
        greaterThan(air.pressureOff.blur.value),
      );
      expect(blur.opacity, lessThan(air.opacity));
      // These tools use genuinely distinct engines / tip attributes.
      expect(watercolor.pressureOff.mixing.enabled, isTrue);
      expect(watercolor.pressureOff.mixing.mode, BrushMixingMode.watercolor);
      expect(pencil.pressureOff.edgeJitter.enabled, isTrue);
      expect(chalk.pressureOff.edgeJitter.enabled, isTrue);
      expect(
        chalk.pressureOff.edgeJitter.value,
        greaterThan(pencil.pressureOff.edgeJitter.value),
      );
      expect(marker.calligraphyAngle, isNull);
      expect(marker.resolvedCustomImagePaths, [
        'assets/brushes/marker_tip.png',
      ]);
      expect(pixel.pixelMode, isTrue);
      expect(glitter.tipShape, BrushTipShape.hexagon);
      // The spray is no longer shipped (the owner does not use it).
      expect(brushes['スプレー'], isNull);
    });

    test('設定値がUIの許容範囲に収まっている', () async {
      final service = BrushService();
      await service.init();
      for (final b in service.brushes) {
        expect(b.size, inInclusiveRange(1, 200), reason: b.name);
        expect(b.opacity, inInclusiveRange(1, 100), reason: b.name);
        expect(
          b.spacing,
          inInclusiveRange(1, kBrushSpacingMax),
          reason: b.name,
        );
        for (final range in [
          b.pressureOn.size,
          b.pressureOn.opacity,
          b.pressureOn.blur,
          b.pressureOn.edgeJitter,
        ]) {
          expect(range.weak, inInclusiveRange(0, 100), reason: b.name);
          expect(range.strong, inInclusiveRange(0, 100), reason: b.name);
        }
        expect(
          b.pressureOn.mixing.weakRate,
          inInclusiveRange(0, 100),
          reason: b.name,
        );
        expect(
          b.pressureOn.mixing.strongRate,
          inInclusiveRange(0, 100),
          reason: b.name,
        );
        expect(
          b.pressureOff.blur.value,
          inInclusiveRange(0, 100),
          reason: b.name,
        );
        expect(
          b.pressureOff.edgeJitter.value,
          inInclusiveRange(0, 100),
          reason: b.name,
        );
        expect(
          b.pressureOff.mixing.rate,
          inInclusiveRange(0, 100),
          reason: b.name,
        );
        expect(b.density, inInclusiveRange(0.1, 5.0), reason: b.name);
        expect(b.scatter, inInclusiveRange(0.0, 1.0), reason: b.name);
        final angle = b.calligraphyAngle;
        if (angle != null) {
          expect(angle, inInclusiveRange(0.0, 360.0), reason: b.name);
        }
      }
    });
  });

  group('プリセットの既定タグ', () {
    test('全ての組み込み素材に既定タグが付いている', () async {
      final tone = ToneService();
      final stamp = StampService();
      final brush = BrushService();
      await tone.init();
      await stamp.init();
      await brush.init();
      // 既定タグは**言語非依存のキー**でなければならない。表示用の文字列を
      // そのまま保存すると、英語・韓国語などの利用者にも日本語のタグが
      // 出てしまう（実際に一度そう実装してしまった）。
      void check(String label, String name, List<String> tags) {
        expect(tags, isNotEmpty, reason: '$label「$name」にタグが無い');
        for (final tag in tags) {
          expect(
            AssetTagKeys.all,
            contains(tag),
            reason:
                '$label「$name」のタグ「$tag」が既定タグのキーでない'
                '（表示文言を直接書いていないか確認すること）',
          );
        }
      }

      for (final t in tone.tones) {
        check('トーン', t.name, t.tags);
      }
      for (final e in stamp.stamps) {
        check('スタンプ', e.name, e.tags);
      }
      for (final b in brush.brushes) {
        check('ブラシ', b.name, b.tags);
      }
    });

    test('タグ検索で意図した素材が引ける', () async {
      final tone = ToneService();
      await tone.init();
      // ドット絵向けのトーンだけを「ドット絵」タグで引けること。
      final pixel = tone.tones.where(
        (t) => t.tags.contains(AssetTagKeys.pixelArt),
      );
      expect(pixel, isNotEmpty);
      expect(
        pixel.every((t) => t.name.contains('ピクセル')),
        isTrue,
        reason: 'ドット絵タグに非ピクセルのトーンが混ざっている',
      );
    });
  });

  group('既存ユーザーへの反映', () {
    test('保存済みデータへ後から足した組み込み素材がマージされる', () async {
      // 「古い版で保存された状態」を、組み込み素材が1件だけの保存データで
      // 模擬する。init()が不足分を補ってくれないと、既存ユーザーは新しい
      // プリセットを一生受け取れない。
      Future<void> check(
        Future<int> Function() countAfterInit,
        String label,
      ) async {
        expect(await countAfterInit(), greaterThanOrEqualTo(2), reason: label);
      }

      SharedPreferences.setMockInitialValues({
        'stamps': ['{"id":"Stamp0001","name":"三角形"}'],
      });
      await check(() async {
        final s = StampService();
        await s.init();
        return s.stamps.length;
      }, 'StampService');

      SharedPreferences.setMockInitialValues({
        'tones': ['{"id":"Tone0001","name":"網点 10%"}'],
      });
      await check(() async {
        final s = ToneService();
        await s.init();
        return s.tones.length;
      }, 'ToneService');
    });

    // 3サービスとも同じ処理を持つ必要があるので、まとめて検証する
    // （StampServiceだけ後追い付与を書き忘れていたのを、1サービスしか
    // 見ていないテストが素通りさせた実績があるため）。
    test('タグ未設定の保存済み素材へ既定タグが後から付く（3サービス全て）', () async {
      SharedPreferences.setMockInitialValues({
        'tones': ['{"id":"Tone0001","name":"網点 10%"}'],
        'stamps': ['{"id":"Stamp0001","name":"三角形"}'],
        'brushes': [
          '{"id":"Brush0001","name":"ペン","size":5,"opacity":100,'
              '"spacing":1,"stabilization":true,"stabilizationStrength":50,'
              '"pixelMode":false,"pressureOn":{"size":{"enabled":true,"weak":50,"strong":100},'
              '"opacity":{"enabled":true,"weak":50,"strong":100},'
              '"blur":{"enabled":false,"weak":50,"strong":0},'
              '"edgeJitter":{"enabled":false,"weak":50,"strong":0},'
              '"mixing":{"enabled":false,"mode":"simple","weakRate":50,"strongRate":0}},'
              '"pressureOff":{"blur":{"enabled":false,"value":0},'
              '"edgeJitter":{"enabled":false,"value":0},'
              '"mixing":{"enabled":false,"mode":"simple","rate":0}},'
              '"fadeMode":"off","strokeDecay":false}',
        ],
      });
      final tone = ToneService();
      final stamp = StampService();
      final brush = BrushService();
      await tone.init();
      await stamp.init();
      await brush.init();
      expect(
        tone.tones.firstWhere((t) => t.id == 'Tone0001').tags,
        isNotEmpty,
        reason: 'ToneService',
      );
      expect(
        stamp.stamps.firstWhere((e) => e.id == 'Stamp0001').tags,
        isNotEmpty,
        reason: 'StampService',
      );
      expect(
        brush.brushes.firstWhere((b) => b.id == 'Brush0001').tags,
        isNotEmpty,
        reason: 'BrushService',
      );
    });

    test('利用者が付けたタグは既定タグで上書きされない', () async {
      SharedPreferences.setMockInitialValues({
        'tones': ['{"id":"Tone0001","name":"網点 10%","tags":["自分のタグ"]}'],
      });
      final s = ToneService();
      await s.init();
      expect(s.tones.firstWhere((t) => t.id == 'Tone0001').tags, ['自分のタグ']);
    });

    test('日本語リテラルで保存されていた既定タグがキーへ移行される', () async {
      // タグ機能を入れた直後の版は既定タグを日本語のまま保存していた。
      // その版のデータを読んだら言語非依存のキーへ読み替える。
      SharedPreferences.setMockInitialValues({
        'tones': ['{"id":"Tone0001","name":"網点 10%","tags":["網点","影"]}'],
      });
      final s = ToneService();
      await s.init();
      expect(s.tones.firstWhere((t) => t.id == 'Tone0001').tags, [
        AssetTagKeys.halftone,
        AssetTagKeys.shadow,
      ]);
    });
  });
}
