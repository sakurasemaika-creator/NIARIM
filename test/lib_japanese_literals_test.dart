// lib配下の手書きのDartファイルに残る、日本語（かな・漢字・全角の記号）の
// 文字列リテラルの棚卸し（28_継続タスクの「日本語直書きの棚卸しの続き」）。
//
// 画面の文はARB（lib/l10n/app_*.arb）へ足し、7言語に手で訳す決まり。
// ほかの見張り（no_untranslated_action_label_test は`Text('…')`等の形、
// home_no_cjk_literals_test・community_no_hardcoded_text_test・
// l10n_hardcoded_text_guard_test は決まった画面）では、サービスで作る既定の
// 名前（新しいシーンのレイヤー名「レイヤー1」、テキストレイヤーの「テキスト1」、
// 自動塗りのレイヤーの「（自動塗り）」、自作ブラシの既定の名前、最初のパレット
// 「マイパレット」等）や、区切りの「・」が英語の画面にもそのまま出ていた。
//
// ここではlib配下のすべての文字列リテラルを字句で拾い、次のどれでもない
// 日本語のリテラルが増えたら落とす：
// - 例外・ログ・表明の文（`…Exception(`・`…Error(`・`debugPrint(`・
//   `assert(`の引数）。画面には出さない（失敗の文は`fileFailureReason`・
//   `communityErrorText`が表示の言語で書き、例外の文はエラーの記録にだけ
//   残る。failure_messages_localized_test が見張る）。
// - 正規表現（`RegExp(`の引数）とヘルプの項目の内部キー（`HelpButton(`）。
// - 下の[_allowed]に理由とともに書いたもの（保存する名前で、表示の時に
//   訳すもの・訳の表・内部の識別子など）。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// かな・漢字・全角の字と記号（「・」「〜」「（」等を含む）。
final RegExp _japanese = RegExp(r'[　-ヿ㐀-䶿一-鿿＀-￯]');

/// 引数の日本語が画面に出ない呼び出し（呼び出す名前の末尾で見分ける。
/// `ArgumentError.value(`・`NiarimApiException.network(`のような名前つきの
/// コンストラクタも含む）。
final RegExp _exemptCallee = RegExp(
  r'((Exception|Error)(\.\w+)?|debugPrint|print|assert|RegExp|HelpButton)$',
);

/// 許すもの。[literals]（文字列 → 理由）が空なら、そのファイルの日本語の
/// リテラルを[count]個（nullなら何個でも）許す。
class _Allowed {
  const _Allowed.all(this.reason) : count = null, literals = const {};
  const _Allowed.count(this.count, this.reason) : literals = const {};
  const _Allowed.only(this.literals, this.reason) : count = null;

  final String reason;
  final int? count;
  final Map<String, String> literals;
}

const _builtInNames =
    '組み込みのプリセットの保存する名前。画面には表示の言語の名前を出す'
    '（creativePresetLabel・themePresetLabel・filterDisplayName・'
    'customAutomationDisplayName・AutofillPreset.displayName・早替えツールは'
    'ツールの種類から）。7言語の名前があることは preset_inventory_test・'
    'quick_tool_names_follow_language_test が見張る。組み込みを足したら訳を足し、'
    'ここの数を直すこと';

const Map<String, _Allowed> _allowed = {
  // ── 訳の表・保存する名前を訳すための表 ──
  'lib/l10n/creative_preset_labels.dart': _Allowed.all(
    '組み込みのブラシ・トーン・スタンプの保存する名前（日本語）から7言語の名前を引く表',
  ),
  'lib/l10n/theme_preset_labels.dart': _Allowed.all('組み込みテーマの7言語の名前の表'),
  'lib/l10n/desktop_canvas_menu_labels.dart': _Allowed.all('7言語の表'),
  'lib/services/community_notice.dart': _Allowed.all('7言語の表'),
  'lib/utils/custom_automation_labels.dart': _Allowed.all(
    '公式の自動操作の保存する名前（日本語）から表示の名前を引くキー',
  ),
  'lib/engine/procedural_texture.dart': _Allowed.all(
    '保存したトーン・スタンプの名前から模様を読み取るためのキー（表示しない）',
  ),
  'lib/models/asset_tags.dart': _Allowed.all('以前の版で日本語のまま保存したタグを読み替える表'),
  'lib/utils/line_break.dart': _Allowed.all('日本語の行の折り方の字の表'),
  'lib/widgets/keep_together_text.dart': _Allowed.all('行頭・行末に来てはいけない字の表'),
  'lib/screens/help/help_screen.dart': _Allowed.all(
    'ヘルプの項目の内部キー（HelpButton(topic:)と同じ）。題・本文はARB',
  ),
  'lib/screens/community/widgets/community_plaza_menu.dart': _Allowed.only({
    '作品広場': 'ヘルプの項目の内部キー（/help?topic=。題・本文はARB）',
  }, '内部キー'),
  'lib/screens/settings/settings_screen.dart': _Allowed.all(
    '設定の検索で当てる語（表示しない。題はARBで訳す）',
  ),
  'lib/models/community_work.dart': _Allowed.all(
    '作品広場の表示確認用の見本（kReleaseModeでは作らない）',
  ),
  'lib/screens/canvas/widgets/brush_extension_settings.dart': _Allowed.all(
    'Hair Fold側の範囲（BrushExtensionLabels.japanese()）。この棚卸しでは触らない',
  ),
  // ── 組み込みのプリセットの保存する名前 ──
  'lib/services/tone_service.dart': _Allowed.count(80, _builtInNames),
  'lib/services/stamp_service.dart': _Allowed.count(29, _builtInNames),
  'lib/services/brush_service.dart': _Allowed.count(20, _builtInNames),
  'lib/services/theme_service.dart': _Allowed.count(26, _builtInNames),
  'lib/models/app_theme_preset.dart': _Allowed.count(2, _builtInNames),
  'lib/services/quick_tool_service.dart': _Allowed.count(5, _builtInNames),
  'lib/services/autofill_preset_service.dart': _Allowed.count(
    23,
    _builtInNames,
  ),
  // 組み込み30種の保存する名前（表示はfilterDisplayNameが7言語の名前を出す。
  // バリューそろえはfilterNameValue）＋旧名3つ（バリュー揃え・バリュー・
  // バリューフィルター：旧版で保存した複製を見分けて組み込み名へ戻す比べ）。
  'lib/services/filter_service.dart': _Allowed.count(33, _builtInNames),
  'lib/models/custom_automation_builtin_presets.dart': _Allowed.count(
    20,
    _builtInNames,
  ),
  'lib/models/brush_presets_extension.dart': _Allowed.count(19, _builtInNames),
  'lib/models/brush_presets_paint.dart': _Allowed.count(3, _builtInNames),
  'lib/screens/tips/tip_diagram_data.dart': _Allowed.only({
    '四コマ漫画': '組み込みのブラシの保存する名前（creativePresetLabelで訳す）',
  }, '活用Tipsの図'),
  // ── 保存する名前・内部の識別子 ──
  'lib/services/project_service.dart': _Allowed.only({
    'レイヤー1':
        '新しい作品・シーン・フレームの最初のレイヤーの保存する名前。'
        'localizedStarterNameで表示の言語の「レイヤー1」を出す（editingLayerLabel）',
    r'${top.name} (コピー)': '以前の版のホームの貼り付けが渡した既定の名前と比べるだけ（作る名前ではない）',
  }, '保存する名前'),
  'lib/engine/niapro_serializer.dart': _Allowed.only({
    'レイヤー1': '以前の版の作品で、最初のレイヤーを見分けるための比べ',
  }, '保存の読み込み'),
  'lib/services/palette_service.dart': _Allowed.only({
    'マイパレット':
        '最初のパレットの保存する名前。名前を変えていなければ paletteDisplayName が'
        '表示の言語の名前を出す',
  }, '保存する名前'),
  'lib/models/tone.dart': _Allowed.only({
    'ピクセル': '以前の版の保存したトーンの名前からピクセルモードを決める比べ',
  }, '保存の読み込み'),
  'lib/widgets/stroke_sample_preview.dart': _Allowed.only({
    'ピクセル': '組み込みトーンの保存する名前から縮小の仕方を決める比べ',
  }, '保存する名前'),
  'lib/screens/settings/transfer_screen.dart': _Allowed.only({
    '設定': '引き継ぎの項目の内部キー（表示はARB）',
    '端末保存データ': '引き継ぎの項目の内部キー（表示はARB）',
    '素材': '引き継ぎの項目の内部キー（表示はARB）',
    'ブラシ': '引き継ぎの項目の内部キー（表示はARB）',
    'プリセット': '引き継ぎの項目の内部キー（表示はARB）',
    'UIテーマ': '引き継ぎの項目の内部キー（表示はARB）',
    'パレット': '引き継ぎの項目の内部キー（表示はARB）',
  }, '内部キー'),
  'lib/engine/niatra_serializer.dart': _Allowed.only({
    '設定': '引き継ぎの項目の内部キー',
    '端末保存データ': '引き継ぎの項目の内部キー',
    '素材': '引き継ぎの項目の内部キー',
    'ブラシ': '引き継ぎの項目の内部キー',
    'プリセット': '引き継ぎの項目の内部キー',
    'UIテーマ': '引き継ぎの項目の内部キー',
    'パレット': '引き継ぎの項目の内部キー',
  }, '内部キー'),
  'lib/engine/niatra_asset_bundle.dart': _Allowed.only({
    'ブラシ': '引き継ぎの項目の内部キー',
    '素材': '引き継ぎの項目の内部キー',
    'プリセット': '引き継ぎの項目の内部キー',
  }, '内部キー'),
  'lib/services/premium_service.dart': _Allowed.only({
    'Google Playの購入画面を開けませんでした': '購入の失敗の識別子（premium_screenがARBの文にする）',
    'Microsoft Storeの購入画面を開けませんでした':
        '購入の失敗の識別子（premium_screenがpremiumCheckoutStartFailedMicrosoftにする）',
    '購入にはログインとサーバー検証が必要です': '購入の失敗の識別子（同上）',
    'ストアに接続できません': '購入の失敗の識別子（同上）',
    '商品情報を取得できませんでした': '購入の失敗の識別子（同上）',
    '購入検証サーバーが利用できないため購入を開始できません': '購入の失敗の識別子（同上）',
    '購入をサーバーで検証できません': '購入の失敗の識別子（同上）',
    'Google Playの有効な購入を確認できませんでした': '購入の失敗の識別子（同上）',
    '購入検証に失敗しました。購入を復元して再確認してください': '購入の失敗の識別子（同上）',
    '購入処理に失敗しました': '購入の失敗の識別子（同上）',
    '定期購入の解約に失敗しました': '解約の失敗の識別子（同上）',
  }, '識別子'),
  'lib/screens/timeline/timeline_screen.dart': _Allowed.only({
    'タイムライン': 'ヘルプの項目の内部キー（/help?topic=）',
  }, '内部キー'),
  'lib/screens/export/export_screen.dart': _Allowed.only({
    '特典の期限が切れたら': 'ヘルプの項目の内部キー（/help?topic=）',
  }, '内部キー'),
  'lib/widgets/collection_tile_layout.dart': _Allowed.only({
    'Ag国한': '行の高さを測る見本の字（表示しない）',
    '）': '複製の印の閉じ括弧を見分ける比べ',
  }, '測る・比べるだけ'),
  // ── 例外の文（画面には出さない） ──
  'lib/engine/archive_security.dart': _Allowed.only({
    'ZIPエントリの実展開サイズが上限を超えています':
        'FormatExceptionの文（super(…)）。画面には fileFailureReason の文を出す',
  }, '例外の文'),
  'lib/engine/export_engine.dart': _Allowed.only({
    'ExportCancelledException: 書き出しがキャンセルされました':
        '例外のtoString。書き出しの画面は on ExportCancelledException で受けて'
        'ARBの文を出す（エラーの記録にだけ残る）',
  }, '例外の文'),
  'lib/services/youtube_thumbnail_service.dart': _Allowed.only({
    r'サムネイルを設定できませんでした（HTTP ${response.statusCode}）':
        'YoutubeThumbnailExceptionの文。画面には communityErrorText の文を出す',
  }, '例外の文'),
};

/// コメントと文字列の中身を空白に替えたソース（位置と改行はそのまま）と、
/// 文字列リテラル（行・中身・始まりの位置）。補間`${…}`の中の文字列も拾う。
class _Scan {
  _Scan(this.source) : _code = source.split('') {
    _readCode(closeOnBrace: false);
  }

  final String source;
  final List<String> _code;

  /// [text]は補間`${…}`の中身を含む元の書き方、[own]は補間を除いた
  /// リテラル自身の字。
  final List<({String text, String own, int start})> literals = [];
  int _i = 0;

  static final RegExp _identifierChar = RegExp(r'[A-Za-z0-9_$]');

  String get code => _code.join();

  bool _at(String s) => source.startsWith(s, _i);

  void _blank(int from, int to) {
    for (var k = from; k < to && k < _code.length; k++) {
      if (_code[k] != '\n') _code[k] = ' ';
    }
  }

  late final List<int> _lineStarts = [
    0,
    for (final m in '\n'.allMatches(source)) m.end,
  ];

  /// [offset]のある行（1から）。
  int lineOf(int offset) {
    var low = 0;
    var high = _lineStarts.length - 1;
    while (low < high) {
      final mid = (low + high + 1) >> 1;
      if (_lineStarts[mid] <= offset) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return low + 1;
  }

  void _readCode({required bool closeOnBrace}) {
    var depth = 0;
    while (_i < source.length) {
      final c = source[_i];
      if (_at('//')) {
        final end = source.indexOf('\n', _i);
        final stop = end < 0 ? source.length : end;
        _blank(_i, stop);
        _i = stop;
      } else if (_at('/*')) {
        final from = _i;
        var nest = 0;
        while (_i < source.length) {
          if (_at('/*')) {
            nest++;
            _i += 2;
          } else if (_at('*/')) {
            nest--;
            _i += 2;
            if (nest == 0) break;
          } else {
            _i++;
          }
        }
        _blank(from, _i);
      } else if (c == "'" || c == '"') {
        _readString(raw: false);
      } else if (c == 'r' &&
          _i + 1 < source.length &&
          (source[_i + 1] == "'" || source[_i + 1] == '"') &&
          (_i == 0 || !_identifierChar.hasMatch(source[_i - 1]))) {
        _i++;
        _readString(raw: true);
      } else if (c == '{') {
        depth++;
        _i++;
      } else if (c == '}') {
        if (closeOnBrace && depth == 0) {
          _i++;
          return;
        }
        depth--;
        _i++;
      } else {
        _i++;
      }
    }
  }

  void _readString({required bool raw}) {
    final start = _i;
    final quote = source[_i];
    final close = _at(quote * 3) ? quote * 3 : quote;
    _i += close.length;
    final buffer = StringBuffer();
    final own = StringBuffer();
    var textFrom = _i;
    while (_i < source.length) {
      if (_at(close)) {
        _blank(textFrom, _i);
        _i += close.length;
        break;
      }
      if (!raw && source[_i] == r'\') {
        buffer.write(source.substring(_i, _i + 2));
        own.write(source.substring(_i, _i + 2));
        _i += 2;
      } else if (!raw && _at(r'${')) {
        _blank(textFrom, _i);
        buffer.write(r'${');
        final from = _i + 2;
        _i += 2;
        _readCode(closeOnBrace: true);
        buffer.write(source.substring(from, _i));
        textFrom = _i;
      } else {
        buffer.write(source[_i]);
        own.write(source[_i]);
        _i++;
      }
    }
    literals.add((text: buffer.toString(), own: own.toString(), start: start));
  }
}

/// [start]を囲むいちばん内側の呼び出しの名前（`foo.bar(`なら`foo.bar`）。
/// 囲むのが`[`・`{`か、呼び出しでなければnull。
String? _enclosingCallee(String code, int start) {
  var depth = 0;
  for (var k = start - 1; k >= 0; k--) {
    final c = code[k];
    if (c == ')' || c == ']' || c == '}') {
      depth++;
    } else if (c == '(' || c == '[' || c == '{') {
      if (depth > 0) {
        depth--;
        continue;
      }
      if (c != '(') return null;
      final name = RegExp(
        r'([A-Za-z_$][A-Za-z0-9_$.]*)\s*$',
      ).firstMatch(code.substring(0, k));
      return name?.group(1);
    }
  }
  return null;
}

List<File> _libFiles() =>
    Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (f) =>
              f.path.endsWith('.dart') &&
              !f.uri.pathSegments.last.startsWith('app_localizations'),
        )
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

/// [file]の日本語の文字列リテラルのうち、画面に出ない呼び出しの引数でない
/// もの。
List<({int line, String text})> _japaneseLiterals(File file) {
  final scan = _Scan(file.readAsStringSync());
  final code = scan.code;
  return [
    for (final literal in scan.literals)
      if (_japanese.hasMatch(literal.own) &&
          !_exemptCallee.hasMatch(_enclosingCallee(code, literal.start) ?? ''))
        (line: scan.lineOf(literal.start), text: literal.text),
  ];
}

void main() {
  test('字句解析：コメントを除き、補間の中の文字列と呼び出しの名前を見る', () {
    const source = r'''
// '日本語のコメント'
/* '入れ子 /* 'コメント' */' */
final a = Text('画面');
final b = '外${f('内側')}';
throw FormatException('例外');
debugPrint('記録'
    'の続き');
final c = RegExp(r'[一-龯]');
final d = map['キー'];
assert(ok, '表明');
final e = (x) ?? '既定';
''';
    final file = File(
      '${Directory.systemTemp.createTempSync('lib_japanese').path}/a.dart',
    )..writeAsStringSync(source);
    addTearDown(() => file.parent.deleteSync(recursive: true));
    // 補間の中の文字列は外の文字列より先に読み終える。
    expect(_japaneseLiterals(file).map((e) => e.text).toList(), [
      '画面',
      '内側',
      r"外${f('内側')}",
      'キー',
      '既定',
    ]);
  });

  test('lib配下に、訳さずに画面に出しうる日本語の文字列リテラルが無い', () {
    final offenders = <String>[];
    for (final file in _libFiles()) {
      final path = file.path.replaceAll(r'\', '/');
      final found = _japaneseLiterals(file);
      if (found.isEmpty) continue;
      final allowed = _allowed[path];
      if (allowed == null) {
        for (final literal in found) {
          offenders.add('$path:${literal.line}  ${literal.text}');
        }
        continue;
      }
      if (allowed.literals.isNotEmpty) {
        for (final literal in found) {
          if (!allowed.literals.containsKey(literal.text)) {
            offenders.add('$path:${literal.line}  ${literal.text}');
          }
        }
      } else if (allowed.count != null && found.length != allowed.count) {
        offenders.add(
          '$path: 日本語のリテラルが${found.length}個（許しているのは'
          '${allowed.count}個。理由：${allowed.reason}）',
        );
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          '画面に出る文はARB（lib/l10n/app_*.arb）へ足し、7言語に手で訳して'
          'AppLocalizationsから引いてください（保存する名前なら、作るときに表示の'
          '言語の名前を渡すか、表示の時に訳す）。画面に出ないもの（内部の識別子・'
          '保存した名前との比べ）なら、このテストの許可リストに理由と一緒に'
          '足してください:\n${offenders.join('\n')}',
    );
  });

  test('許可リストのファイルと文字列は実際にソースに残っている', () {
    final stale = <String>[];
    for (final MapEntry(key: path, value: allowed) in _allowed.entries) {
      final file = File(path);
      if (!file.existsSync()) {
        stale.add('$path: ファイルが無い');
        continue;
      }
      final found = {for (final l in _japaneseLiterals(file)) l.text};
      if (found.isEmpty) stale.add('$path: 日本語のリテラルが無い');
      for (final text in allowed.literals.keys) {
        if (!found.contains(text)) stale.add('$path: $text');
      }
    }
    expect(stale, isEmpty, reason: '直したものは許可リストから外してください');
  });
}
