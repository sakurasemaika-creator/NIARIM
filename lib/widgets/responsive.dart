import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/settings_service.dart';
import 'pc_density.dart';
import '../utils/runtime_platform.dart';

/// 窓の大きさの3段階（Material 3のwindow size class）。幅と高さで別々に
/// 判定する：幅は compact <600 / medium 600–839 / expanded 840以上、
/// 高さは compact <480 / medium 480–899 / expanded 900以上。
/// 画面ごとの「幅が○○以上か」のばらばらの判定は、ここへ寄せる。
enum WindowSizeClass { compact, medium, expanded }

WindowSizeClass widthSizeClass(double width) => width < 600
    ? WindowSizeClass.compact
    : width < 840
    ? WindowSizeClass.medium
    : WindowSizeClass.expanded;

WindowSizeClass heightSizeClass(double height) => height < 480
    ? WindowSizeClass.compact
    : height < 900
    ? WindowSizeClass.medium
    : WindowSizeClass.expanded;

WindowSizeClass windowWidthClass(BuildContext context) =>
    widthSizeClass(MediaQuery.sizeOf(context).width);

WindowSizeClass windowHeightClass(BuildContext context) =>
    heightSizeClass(MediaQuery.sizeOf(context).height);

/// 作業画面（キャンバス・タイムライン）の並び方。
/// - [phone]: スマホの並び（下のツールバー・浮かぶパネル）。
/// - [singleDock]: ドックは片側だけ開く並び（タブレット縦・幅の足りない
///   PC/DeX窓）。もう片側は細い帯にたたみ、キャンバスの幅を守る。
/// - [desktop]: 両側ドックのPCの並び。
enum WorkspaceLayout { phone, singleDock, desktop }

/// 両側ドックが収まる一番狭い窓の幅。これより狭い作業画面は片側ドック。
const double kMinDualDockWidth = 1024;

/// タブレット縦（片側ドック）を自動で使う一番狭い幅・一番低い高さ。
/// 600×960級ではドックを出すと紙が細くなりすぎるのでスマホの並びのまま。
const double kMinTabletPortraitDockWidth = 720;
const double kMinTabletPortraitDockHeight = 900;

/// 作業画面の並び方を決める。ワークスペース設定で手動指定されていれば
/// 画面の向きに関わらずそれを優先する。未指定（自動）の場合は、
/// 横向きかつマウス・スタイラス等のポインティングデバイス接続を検知
/// している（SettingsService.hasNonTouchPointer、app.dartのListenerが
/// ポインターイベントのkindを渡して更新する）ときと、タブレット縦
/// （幅720以上・高さ900以上の縦画面）のときに作業画面とし、それ以外は
/// スマホの並びとする。タブレット縦はタッチだけでも片側ドックを出す
/// （800×1280で下のツールバーだけだと、縦の余りが紙の上下の空白になり、
/// レイヤー・色は浮かぶパネルで紙を覆っていた）。
/// [listen]は既定でtrue（build時の使用を想定し、設定変更時に再ビルド
/// される）。イベントハンドラ（onPressed等）から呼ぶ場合はfalseを渡す
/// こと（build外でwatch()すると例外になる）。
///
/// 窓の幅が[kMinPcWorkspaceWidth]より狭いときは、PCモードを選んでいても
/// スマホの画面にする（狭い窓ではドックの中身がはみ出し使えなかった）。
///
/// Windows版は常にPCの作業画面にする。スマホ版UIへの切り替えはAndroid
/// （スマホ／DeX）のためのもので、Windows版の設定には出さない。そのため
/// 保存済み・取り込んだプリセットのforcePcModeがスマホ固定（false）でも
/// Windowsでは効かせない（切り替えUIが無く、戻せなくなるため）。
/// [windowsDesktop]はテスト用（省略時は実行環境で決める）。
WorkspaceLayout workspaceLayout(
  BuildContext context, {
  bool listen = true,
  bool? windowsDesktop,
}) {
  final settings = listen
      ? context.watch<SettingsService>()
      : context.read<SettingsService>();
  final size = MediaQuery.sizeOf(context);
  if (size.width < kMinPcWorkspaceWidth) return WorkspaceLayout.phone;
  final forced = (windowsDesktop ?? isWindowsDesktop)
      ? true
      : settings.forcePcMode;
  final bool workspace;
  if (forced != null) {
    workspace = forced;
  } else if (size.width <= size.height) {
    // 縦画面：タブレット級の大きさなら片側ドックの作業画面。
    workspace =
        size.width >= kMinTabletPortraitDockWidth &&
        size.height >= kMinTabletPortraitDockHeight;
  } else {
    // 自動判定では、高さ520px未満の低い横画面（横向きスマホ）をPC化しない。
    // マウス等を検知した横向きスマホがPCの作業画面になり、ドックや欄で
    // 描画・プレビューが潰れたため。手動でPC固定した場合は従来どおり許可する。
    workspace = size.height >= 520 && settings.hasNonTouchPointer;
  }
  if (!workspace) return WorkspaceLayout.phone;
  // 縦画面は幅が大きくても片側ドック（両側開くと紙の左右がドックに
  // 挟まれ、縦の余りも活かせない）。
  return size.width >= kMinDualDockWidth && size.width > size.height
      ? WorkspaceLayout.desktop
      : WorkspaceLayout.singleDock;
}

/// PC/DeX・タブレットの作業画面かどうか（片側ドックも含む）。
bool isWideScreen(BuildContext context, {bool listen = true}) =>
    workspaceLayout(context, listen: listen) != WorkspaceLayout.phone;

/// 片側ドックの並びかどうか（キャンバスは片側だけドックを開く）。
bool isSingleDockWorkspace(BuildContext context, {bool listen = true}) =>
    workspaceLayout(context, listen: listen) == WorkspaceLayout.singleDock;

/// 作業画面が収まる一番狭い窓の幅。
const double kMinPcWorkspaceWidth = 600;

/// 手のひらツール（画面移動専用）を実際にツールバーへ表示してよいかを
/// 判定する。強制スマホモード（forcePcMode==false）では
/// 常に非表示。PCモード固定（true）または自動判定（null）の場合は、
/// その時点の画面が横向き（幅>高さ）のときのみ表示する。これにより、
/// 普段スマホ（縦画面）で使っているユーザーが、液タブへ接続してDeX
/// モード等で横画面になった際に自動でツールが現れるようにする。
/// [listen]は既定でtrue。isWideScreen同様、イベントハンドラから呼ぶ
/// 場合はfalseを渡すこと。
bool canShowPanTool(
  BuildContext context, {
  bool listen = true,
  bool? windowsDesktop,
}) {
  final settings = listen
      ? context.watch<SettingsService>()
      : context.read<SettingsService>();
  // Windows版はスマホ固定にならない（workspaceLayoutと同じ）。
  final forced = (windowsDesktop ?? isWindowsDesktop)
      ? true
      : settings.forcePcMode;
  if (forced == false) return false;
  final size = MediaQuery.sizeOf(context);
  return size.width > size.height;
}

/// 設定画面等のリスト系コンテンツを、広い画面で中央に配置する。
/// 幅の上限はタッチ操作のタブレットにも適用する。
///
/// 幅の上限は画面の幅で決める。1440px以上の広い画面では 880px まで広げ、
/// それより狭い画面では今までどおり 720px にする（1px単位の改善提案、
/// 2026-12-03：詳細・設定の中央カラムを 1440px以上で 880px に広げる）。
/// [maxWidth]を指定した呼び出し元は、その指定を優先する。
///
/// あわせて、Android標準のジェスチャーナビゲーション/戻るボタン等の
/// システムUIとアプリ内のボタン・テキストが重なる不具合対策として
/// SafeAreaで包む（Scaffoldはbody全体を自動ではセーフエリア化しないため、
/// 画面下端のボタンがシステムナビゲーションバーと重なる場合がある）。
/// この関数を使う画面はここで一括対応される。
/// [desktopCentered] が使う本文の最大幅（1440px以上で880px、それより
/// 狭い画面で720px）。下部バーなど、本文と幅を揃える部品も同じ計算を使う。
double desktopCenteredMaxWidth(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  // 広い窓で720pxカラムのまま左右に大きな空白が残らないよう段階的に
  // 広げる（2026-12-21 Windows監査の軽微）。狭い画面は従来どおり。
  if (width >= 1600) return 960;
  if (width >= 1440) return 880;
  if (width >= 1280) return 840;
  return 720;
}

/// 本文カラム（[desktopCentered]）の左端にAppBarの題名をそろえるための
/// titleSpacing。戻るボタンがある画面は、その幅（48px）を差し引く。
/// スマホ幅では従来の16px。
/// 設定のマスター・ディテールの右ペインに埋め込まれている印。埋め込み
/// では戻るボタンも題名の寄せも出さない（ペインの幅で並ぶため）。
class EmbeddedDetailScope extends InheritedWidget {
  const EmbeddedDetailScope({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EmbeddedDetailScope>() != null;

  @override
  bool updateShouldNotify(EmbeddedDetailScope oldWidget) => false;
}

double desktopCenteredTitleSpacing(
  BuildContext context, {
  bool hasLeading = true,
  double? maxWidth,
}) {
  if (EmbeddedDetailScope.of(context)) return 16;
  final width = MediaQuery.sizeOf(context).width;
  final column = maxWidth ?? desktopCenteredMaxWidth(context);
  if (width <= column) return 16;
  final inset = (width - column) / 2 + 16 - (hasLeading ? 48 : 0);
  return inset < 16 ? 16 : inset;
}

Widget desktopCentered(BuildContext context, Widget child, {double? maxWidth}) {
  final width = MediaQuery.sizeOf(context).width;
  final effectiveMaxWidth = maxWidth ?? desktopCenteredMaxWidth(context);
  // PC幅の画面（設定の子画面・書き出し・投稿など、レールを持たない
  // 画面も含む）はPC密度で描く。スマホ幅は従来のまま。
  final content = isPcDensityWidth(context)
      ? PcDensityScope(child: child)
      : child;
  if (width <= effectiveMaxWidth) {
    return SafeArea(child: content);
  }
  return SafeArea(
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: effectiveMaxWidth),
        child: content,
      ),
    ),
  );
}

/// Align a trailing floating action with the end of [desktopCentered] content.
/// [maxWidth]を指定しないときは [desktopCentered] と同じ幅（1440px以上で
/// 880px、それより狭い画面で 720px）を使う。
Widget desktopCenteredFloatingAction(
  BuildContext context,
  Widget child, {
  double? maxWidth,
}) {
  final width = MediaQuery.sizeOf(context).width;
  final effectiveMaxWidth = maxWidth ?? desktopCenteredMaxWidth(context);
  final availableWidth = width - MediaQuery.paddingOf(context).horizontal;
  final inset = ((availableWidth - effectiveMaxWidth) / 2).clamp(
    0.0,
    double.infinity,
  );
  return Padding(
    padding: EdgeInsetsDirectional.only(end: inset),
    // 本文のdesktopCenteredと違いFABはScaffold直下でPC密度の外に
    // あったため、スマホ寸法のまま出ていた。本文と同じ密度にそろえる。
    child: isPcDensityWidth(context) ? PcDensityScope(child: child) : child,
  );
}
