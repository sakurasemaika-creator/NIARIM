import '../l10n/app_localizations.dart';

/// アプリにあらかじめ同梱しているフリーフォント一覧。
/// pubspec.yamlの`fonts:`へアセットとして直接登録済みのため、ユーザーが
/// フォント管理から追加した場合と異なりFontServiceでの動的登録は不要。
/// ライセンス表記は設定画面「利用規約・ライセンス」を参照。
///
/// 白光明朝のフォールバック（未対応文字の代替）としても使うNotoSerifJPは
/// 常時必要なためここに残し、それ以外のテキストツール用フリーフォントは
/// 初期インストール容量を抑えるため[kDownloadableFonts]（オンデマンド
/// ダウンロード方式）へ移行した。
///
/// 一覧に出す名前は[nameIn]が表示の言語で返す（日本語は「源ノ明朝」、ほかの
/// 言語はフォントの名前「Noto Serif JP」。追加できるフォントの一覧と同じ名前）。
const kBundledFonts = [(family: 'NotoSerifJP', nameIn: _notoSerifJpName)];

String _notoSerifJpName(AppLocalizations l10n) =>
    l10n.textFontBundledNotoSerifJp;
