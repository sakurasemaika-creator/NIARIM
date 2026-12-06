import '../l10n/app_localizations.dart';

/// アプリにあらかじめ同梱しているフリーフォント一覧（どれもSIL Open Font
/// License 1.1）。pubspec.yamlの`fonts:`へアセットとして直接登録済みのため、
/// ユーザーがフォント管理から追加した場合と異なりFontServiceでの動的登録は
/// 不要。ライセンス表記は設定画面「利用規約・ライセンス」を参照。
///
/// アプリの画面の文字（白光明朝・くらむぼん）と、その代わりの字を受け持つ
/// 書体（源ノ明朝・Dela Gothic One）はどれもアプリに入っているので、文字の
/// 入力でもダウンロードせずに選べる（アプリの大きさは増えない）。それ以外の
/// テキストツール用フリーフォントは、初期インストール容量を抑えるため
/// オンデマンドダウンロード方式（`lib/models/downloadable_font.dart`）。
///
/// 一覧に出す名前は[nameIn]が表示の言語で返す（日本語は「源ノ明朝」、ほかの
/// 言語はフォントの名前「Noto Serif JP」。追加できるフォントの一覧と同じ名前）。
const kBundledFonts = [
  (family: 'NotoSerifJP', nameIn: _notoSerifJpName),
  (family: 'HakkouMincho', nameIn: _hakkouMinchoName),
  (family: 'Kuramubon', nameIn: _kuramubonName),
  (family: 'DelaGothicOne', nameIn: _delaGothicOneName),
];

String _notoSerifJpName(AppLocalizations l10n) =>
    l10n.textFontBundledNotoSerifJp;

String _hakkouMinchoName(AppLocalizations l10n) =>
    l10n.textFontBundledHakkouMincho;

String _kuramubonName(AppLocalizations l10n) => l10n.textFontBundledKuramubon;

String _delaGothicOneName(AppLocalizations l10n) =>
    l10n.textFontBundledDelaGothicOne;
