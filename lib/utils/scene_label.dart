import '../l10n/app_localizations.dart';
import '../models/scene.dart';

/// 画面に出すシーンの名前。名前を付けていないシーンは表示の言語の
/// 「シーン1」「Scene 1」（以前はどの言語でも英語の「Scene1」だった）。
String sceneLabel(AppLocalizations l10n, Scene scene) =>
    scene.name ?? l10n.sceneDefaultName(scene.index + 1);
