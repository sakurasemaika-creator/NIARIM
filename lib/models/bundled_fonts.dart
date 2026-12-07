import '../l10n/app_localizations.dart';

/// アプリにあらかじめ同梱しているフリーフォント一覧（どれもSIL Open Font
/// License 1.1）。pubspec.yamlの`fonts:`へアセットとして直接登録済みのため、
/// ユーザーがフォント管理から追加した場合と異なりFontServiceでの動的登録は
/// 不要。ライセンス表記は設定画面「利用規約・ライセンス」を参照。
///
/// アプリの画面の文字（白光明朝・くらむぼん）と、その代わりの字を受け持つ
/// 書体（Dela Gothic One）はアプリに入っているので、文字の入力でも
/// ダウンロードせずに選べる。源ノ明朝（Noto Serif JP）は同梱をやめ、
/// オンデマンドダウンロード方式へ移した（2026-12-07。収録文字が白光明朝と
/// 完全に一致するため、以前の作品で源ノ明朝を選んだ文字は白光明朝で描く。
/// 詳しくは lib/engine/text_render.dart の _renderFontFamily を参照）。
/// それ以外のテキストツール用フリーフォントも、初期インストール容量を
/// 抑えるためオンデマンドダウンロード方式（`lib/models/downloadable_font.dart`）。
///
/// 一覧に出す名前は[nameIn]が表示の言語で返す（日本語は「白光明朝」
/// 「くらむぼん」、ほかの言語はフォントの名前。追加できるフォントの
/// 一覧と同じ名前）。
const kBundledFonts = [
  (family: 'HakkouMincho', nameIn: _hakkouMinchoName),
  (family: 'Kuramubon', nameIn: _kuramubonName),
  (family: 'DelaGothicOne', nameIn: _delaGothicOneName),
];

String _hakkouMinchoName(AppLocalizations l10n) =>
    l10n.textFontBundledHakkouMincho;

String _kuramubonName(AppLocalizations l10n) => l10n.textFontBundledKuramubon;

String _delaGothicOneName(AppLocalizations l10n) =>
    l10n.textFontBundledDelaGothicOne;
