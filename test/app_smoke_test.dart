import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/canvas_paper.dart';
import 'helpers/first_launch_guide.dart';
import 'helpers/first_use_tooltips.dart';
import 'helpers/project_storage.dart';
import 'helpers/pump_real_async.dart';

import 'package:niarim/app.dart';
import 'package:niarim/l10n/app_localizations.dart';
import 'package:niarim/app_bootstrap.dart';
import 'package:niarim/engine/export_engine.dart';
import 'package:niarim/engine/undo_manager.dart' as engine;
import 'package:niarim/router.dart';
import 'package:niarim/screens/autofill/autofill_preset_screen.dart';
import 'package:niarim/models/community_work.dart';
import 'package:niarim/models/layer.dart';
import 'package:niarim/models/material_asset.dart' as material_asset;
import 'package:niarim/services/material_service.dart';
import 'package:niarim/screens/canvas/canvas_screen.dart' show DrawingTool;
import 'package:niarim/screens/canvas/widgets/canvas_area.dart';
import 'package:niarim/screens/rewards/membership_benefits_screen.dart';
import 'package:niarim/screens/canvas/widgets/toolbar_widget.dart';
import 'package:niarim/screens/community/community_author_works_screen.dart';
import 'package:niarim/screens/community/community_work_detail_screen.dart';
import 'package:niarim/screens/community/widgets/community_shorts_viewer.dart';
import 'package:niarim/screens/community/widgets/community_work_card.dart';
import 'package:niarim/services/community_service.dart';
import 'package:niarim/services/community_preview_service.dart';
import 'package:niarim/services/community_milestone_store.dart';
import 'package:niarim/services/performance_service.dart';
import 'package:niarim/services/premium_service.dart';
import 'package:niarim/services/advertising_service.dart';
import 'package:niarim/services/ad_placement_policy.dart';
import 'package:niarim/widgets/ad_banner_mock_widget.dart';
import 'package:niarim/services/project_service.dart';
import 'package:niarim/services/save_tree_service.dart';
import 'package:niarim/services/settings_service.dart';
import 'package:niarim/screens/project/widgets/canvas_size_choice_label.dart';

/// file_pickerは実機のプラットフォーム実装（PlatformInterfaceの
/// singletonインスタンス）を必要とするプラグインで、flutter test環境には
/// 何も登録されていない。未登録のまま`FilePicker.platform`へアクセスすると
/// LateInitializationErrorになり、しかもそれはボタンのonPressedのような
/// fire-and-forgetな非同期コールバック内で投げられるためtester側の
/// 例外捕捉（takeException）を経由せずテスト全体を落としてしまう
/// （path_providerと同じ「テスト環境側の制約」だが、こちらは
/// 捕捉不能なので事前にモックしておく必要がある）。「ファイルが
/// 選択されなかった（キャンセル）」と同じnullを返すことで、実際の
/// ファイル選択ダイアログを介さずに以降の分岐（何もしない）を検証できる。
///
/// 【Task#128調査メモ】素材追加ボタン（file_picker経由）のonPressedは
/// File selection is cancelled in these navigation tests. Timeline gesture
/// cases prepare persisted clip fixtures through MaterialService instead.
class _FakeFilePicker extends FilePicker {
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    @Deprecated('unused') bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => null;
}

/// アプリを実際に起動し、主要画面を人手を介さず自動で巡回して、
/// 例外が発生しないことを確認するスモークテスト群。
/// `main()`と同じ`buildAppProviders()`でサービス一式を初期化するため、
/// 起動時の配線ミス・providerの取り違え・画面遷移時の実行時エラーを
/// 見た目のチェックなしで検知できる。
///
/// `testWidgets`のテスト本体は既定でFlutterの仮想時計（fake clock）が
/// 支配するゾーンで動く。`buildAppProviders()`内部で使われる本物の
/// Timer/Future.delayed（プラグイン呼び出しの内部実装等）は、
/// `tester.pump()`で仮想時計を明示的に進めるまで発火しないため、
/// pumpWidget前にawaitすると永久にハングする。これを避けるため、
/// `tester.runAsync()`で本物の非同期ゾーンへ逃がしてから実行する。
///
/// 各ステップの後に`tester.takeException()`でFlutter側が捕捉した
/// 例外（レンダリングオーバーフロー・null参照・providerが見つからない
/// 等）が無いことを確認する。UIの見た目の良し悪しではなく、
/// 「クラッシュせずに動くか」を検証するためのテスト。
/// `pumpAndSettle()`は無限に繰り返すアニメーション・タイマーがあると
/// タイムアウトするため使わず、固定時間の`pump()`を都度呼ぶ。
///
/// テストケースごとにアプリを起動し直す（1テスト1起動）ことで、
/// 前のケースの状態が次のケースへ漏れないようにしている。
///
/// 各画面へ到達した後は`probeAllControls`（下記）により、その画面上に
/// 見えている操作可能な要素（ボタン・アイコンボタン・リストタイル・
/// チェックボックス・スイッチ・チップ・カード等のInkWell/GestureDetector）
/// を実際に自動で1つずつ操作し、その都度例外が起きないことまで確認する。
/// 単に画面が描画できるかだけでなく、そこにある操作を実際に一通り試す
/// ところまでを自動化することで、この仕組み自体が本セッション中に実際の
/// 不具合（ダイアログを閉じた直後にTextEditingControllerを破棄する処理が
/// 閉じるアニメーション中の再ビルドと競合してクラッシュする不具合、複数
/// 画面に存在）を発見・修正するきっかけになった。ただし、画面に見えている
/// 操作を1段階分自動で試す仕組みであり、起こりうる操作の組み合わせを
/// すべて網羅する状態空間探索ではない点に留意（詳細は`probeAllControls`の
/// ドキュメントコメントを参照）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTemporaryProjectStorage();

  setUp(() {
    // 初回吹き出しは画面全体に透明バリアを敷き、直後の操作を吸ってしまう。
    // 吹き出し自体は`first_use_tooltip_gesture_test.dart`で検証するので、
    // ここでは全て表示済み（＝2回目以降の利用者）として扱う。
    SharedPreferences.setMockInitialValues({
      firstUseTooltipsSeenKey: kAllFirstUseTooltipKeys,
    });
    // appRouterはモジュールレベルのシングルトンのため、前のテストケースで
    // 遷移した先のルートが残ったままになる。各テストを必ず起動画面から
    // 始められるよう、テストごとに明示的にリセットする。
    appRouter.go('/');
    FilePicker.platform = _FakeFilePicker();
  });

  /// テスト用の描画領域を、既定の800x600（デスクトップブラウザ相当の
  /// 横長サイズ）からスマートフォン相当の縦長サイズへ広げる。既定サイズ
  /// のままだと、画面下部から出るボトムシートの内容が描画領域の外に
  /// はみ出し、tap()がヒットテストに失敗することがあるため。
  void setPhoneViewSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  /// The production ad policy suppresses low-content routes and any ad
  /// request before UMP consent. A missing ad on the empty first-use home
  /// is intentional, not a navigation failure.
  void expectAdSlotFollowsPremium(WidgetTester tester, String reason) {
    final context = tester.element(find.byType(Scaffold).first);
    final isPremium = context.read<PremiumService>().isPremium;
    final advertising = context.read<AdvertisingService>();
    final projects = context.read<ProjectService>();
    final community = context.read<CommunityService>();
    final route = appRouter.routerDelegate.currentConfiguration.uri.path;
    final hasLocalContent = switch (route) {
      '/home' =>
        projects.projects.isNotEmpty ||
            projects.shared.isNotEmpty ||
            projects.trash.isNotEmpty,
      '/shared' => projects.shared.isNotEmpty,
      '/trash' => projects.trash.isNotEmpty,
      '/community' => community.discoverableWorks.isNotEmpty,
      _ when route.startsWith('/community/work/') =>
        community.byId(route.substring('/community/work/'.length)) != null,
      _ => true,
    };
    final eligible =
        !isPremium &&
        (advertising.shouldShowAds || kNiarimAdSnapshotPreview) &&
        isBannerEligibleRoute(route, hasLocalContent: hasLocalContent);
    expect(
      find.byKey(const Key('persistent-horizontal-ad-mock')),
      eligible ? findsWidgets : findsNothing,
      reason: reason,
    );
  }

  /// アプリを起動し、起動画面の「作品をつくる」ボタンでホーム画面へ
  /// 遷移した上で、初回起動時の案内ダイアログが出ていれば閉じる。
  /// 以降の各テストケースの共通の出発点。
  Future<void> bootToHome(WidgetTester tester) async {
    setPhoneViewSize(tester);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: '起動画面の描画で例外');
    expectAdSlotFollowsPremium(tester, '起動画面の最上部の横長広告モック');

    final createButtonFinder = find.byIcon(Icons.brush_outlined);
    expect(createButtonFinder, findsOneWidget);
    await tester.tap(createButtonFinder);
    // 初回案内は遷移アニメーションが終わってから出る。固定時間で
    // 「出ていれば閉じる」と見逃し、あとから開いたモーダルが以降の
    // 操作（ドロワー・追加ボタン・戻る操作）を覆ってしまう。出るまで
    // 待って閉じ、続くログインのお誘いも閉じてから先へ進む。
    await dismissFirstLaunchGuide(tester);
    expect(tester.takeException(), isNull, reason: 'ホーム画面への遷移で例外');
    expect(find.byType(Scaffold), findsWidgets);
    expectAdSlotFollowsPremium(tester, 'ホーム画面の最上部の横長広告モック');
  }

  Future<void> finishInitialSave(WidgetTester tester) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (find.byType(CanvasArea).evaluate().isEmpty) {
      if (DateTime.now().isAfter(deadline)) {
        fail('Initial project save did not finish before opening canvas');
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // ─── 画面内の操作可能な要素を自動で一通り試す汎用プローブ ──────────────
  //
  // 「画面が例外なく描画できるか」だけでなく、「その画面に見えている
  // 操作可能な要素（ボタン・アイコンボタン・リストタイル・チェックボックス・
  // スイッチ・チップ等）を実際に1回ずつ操作しても例外・レンダリング
  // エラーが起きないか」まで自動で確認するためのヘルパー群。
  //
  // 完全な状態空間の網羅（発生しうる全ての操作の組み合わせを試す）を
  // 保証するものではない点に注意：あくまで「今その瞬間に画面上へ見えて
  // いる操作可能要素」を、見つかった順に1段階だけ自動操作する（操作した
  // 結果ダイアログ等が開けば、それも対象に含めて続けて操作する）。
  // スクロールしないと出てこない要素や、テキスト入力・ドラッグ操作を
  // 要するもの（TextField・Slider等）は対象外。

  /// 要素の部分木から最初に見つかったTextウィジェットの文字列を返す
  /// （ボタン・リストタイル等の「見た目のラベル」を汎用的に拾うため）。
  String? firstDescendantText(Element root) {
    String? found;
    void visit(Element e) {
      if (found != null) return;
      final w = e.widget;
      if (w is Text && (w.data?.isNotEmpty ?? false)) {
        found = w.data;
        return;
      }
      e.visitChildren(visit);
    }

    root.visitChildren(visit);
    return found;
  }

  /// テキストラベルが無いアイコンのみのボタン（IconButton等）向けに、
  /// 最初に見つかったIconウィジェットのコードポイントをラベル代わりに使う。
  String? firstDescendantIconLabel(Element root) {
    String? found;
    void visit(Element e) {
      if (found != null) return;
      final w = e.widget;
      if (w is Icon && w.icon != null) {
        found = 'icon${w.icon!.codePoint}';
        return;
      }
      e.visitChildren(visit);
    }

    root.visitChildren(visit);
    return found;
  }

  bool isDisabledControl(Widget w) {
    if (w is ElevatedButton) return w.onPressed == null;
    if (w is OutlinedButton) return w.onPressed == null;
    if (w is TextButton) return w.onPressed == null;
    if (w is IconButton) return w.onPressed == null;
    if (w is FloatingActionButton) return w.onPressed == null;
    if (w is ListTile) return w.onTap == null;
    if (w is CheckboxListTile) return w.onChanged == null;
    if (w is SwitchListTile) return w.onChanged == null;
    // RadioListTile.onChangedはRadioGroupへの移行で非推奨になったが、
    // ここは「そのコントロールが無効化されているか」を読み取るだけで、
    // 読み取り用の代替APIは用意されていない。
    // ignore: deprecated_member_use
    if (w is RadioListTile) return w.onChanged == null;
    if (w is ActionChip) return w.onPressed == null;
    if (w is FilterChip) return w.onSelected == null;
    if (w is ChoiceChip) return w.onSelected == null;
    if (w is InputChip) return w.onPressed == null && w.onSelected == null;
    if (w is Checkbox) return w.onChanged == null;
    if (w is Switch) return w.onChanged == null;
    if (w is InkWell) return w.onTap == null;
    if (w is GestureDetector) return w.onTap == null;
    return false;
  }

  const tapCandidateTypes = <Type>{
    ElevatedButton,
    OutlinedButton,
    TextButton,
    IconButton,
    FloatingActionButton,
    ListTile,
    CheckboxListTile,
    SwitchListTile,
    RadioListTile,
    ActionChip,
    FilterChip,
    ChoiceChip,
    InputChip,
    Checkbox,
    Switch,
    // カード等、独自にInkWell/GestureDetectorでタップ領域を作っている
    // 箇所（プロジェクトカード等）も対象に含める。上記の標準ボタン類は
    // いずれも内部実装にInkWellを持つため、判定時に「候補型の祖先を
    // 持つ要素は除外する」ことで、同じ見た目の操作を二重にタップして
    // しまわないようにしている。
    InkWell,
    GestureDetector,
  };

  // メニュー・ドロップダウンは開いた後に選択肢を選ぶ追加操作が必要で
  // 汎用プローブの単純な「タップ→戻る」だけでは扱えないため対象外とする。
  // 課金・退会・完全削除等の破壊的/プラットフォーム依存操作は、通常時は
  // onPressed:nullで無効化されている設計（例：ストア未接続時の購入ボタン）
  // だが、常時有効なもの（完全削除の確認ボタン等）もラベルで明示的に除外し、
  // テストデータの意図しない破棄や未モックのプラットフォームチャンネル
  // 呼び出しによる誤検知を避ける。
  const defaultSkipLabelSubstrings = <String>{
    '完全削除',
    '完全に削除',
    'ゴミ箱を空',
    '購入',
    'ログアウト',
    '退会',
  };

  /// file_picker等、実機のプラットフォーム実装（PlatformInterfaceの
  /// singletonインスタンス登録）を必要とするプラグインは、flutter test
  /// 環境には登録されていない。呼び出すとMissingPluginExceptionか
  /// （PlatformInterfaceパッケージ経由の実装では）「_instance...has not
  /// been initialized」というLateInitializationErrorになる。いずれも
  /// アプリの不具合ではなくテスト環境側の制約のため区別する。
  bool isPlatformUnavailableInTestEnv(Object? exception) {
    if (exception == null) return false;
    if (exception is MissingPluginException) return true;
    if (exception is Error) {
      final s = exception.toString();
      if (s.contains('LateInitializationError') && s.contains('_instance')) {
        return true;
      }
    }
    return false;
  }

  /// 画面上（ツリー全体）から、まだ試していない操作可能な要素を1つ探して
  /// タップし、例外が起きないことを確認する処理を、新しい要素が見つから
  /// なくなるかmaxStepsに達するまで繰り返す。
  ///
  /// タップの結果ダイアログ・ボトムシート・新しい画面が開いた場合は、
  /// Scaffold数の増加・Dialog/BottomSheetウィジェットの出現を目印に
  /// 自動でNavigator.pop()して元の状態へ戻してから次の要素を試す
  /// （最大5回までしか戻らないため、想定外に深く遷移した場合はそこで
  /// 打ち切り、以降のプローブはスキップする＝以降の巡回テストの安定性を
  /// 優先する）。
  Future<void> probeAllControls(
    WidgetTester tester, {
    int maxSteps = 20,
    Set<String> extraSkipLabelSubstrings = const {},
  }) async {
    final skipLabels = {
      ...defaultSkipLabelSubstrings,
      ...extraSkipLabelSubstrings,
    };
    final tried = <String>{};

    // 現在アクティブな（ModalRoute.isCurrentがtrueの）ルートを取得する。
    // ダイアログ・ボトムシートを開いた直後はそれ自身のルートが返る。
    Route<dynamic>? currentRoute() {
      for (final e in tester.allElements) {
        if (e.widget is Scaffold ||
            e.widget is Dialog ||
            e.widget is BottomSheet) {
          final r = ModalRoute.of(e);
          if (r != null && r.isCurrent) return r;
        }
      }
      return null;
    }

    final baseRoute = currentRoute();
    // ダイアログ等が開いて別ルートへ移った状態かどうかを、Scaffold数の
    // 増減という間接的な指標ではなく「元居たルートが今もisCurrentか」で
    // 直接判定する。前者はダイアログの閉じるアニメーションが完全に収まる
    // 前に判定すると、閉じかけのダイアログをまだ「開いている」と誤認して
    // 余分にpop()してしまい、画面自体まで戻しすぎることがあった。
    bool isElevated() => baseRoute != null && currentRoute() != baseRoute;

    // 候補型の祖先を持つ要素（＝標準ボタン内部のInkWell等）を除外する。
    bool hasCandidateAncestor(Element e) {
      var found = false;
      e.visitAncestorElements((ancestor) {
        if (tapCandidateTypes.contains(ancestor.widget.runtimeType)) {
          found = true;
          return false;
        }
        return true;
      });
      return found;
    }

    // まだ試していない候補を、今アクティブなルート上から1件探す
    // （見つからなければnull）。呼び出し側でスクロール後に再度呼び、
    // スクロールしないと見えない要素も拾えるようにする。
    ({Element element, String label})? scanForCandidate() {
      var index = 0;
      for (final e in tester.allElements) {
        final w = e.widget;
        if (!tapCandidateTypes.contains(w.runtimeType)) continue;
        if (isDisabledControl(w)) continue;
        if (hasCandidateAncestor(e)) continue;
        // GoRouterのpush等で前の画面がツリーに残ったままになっている場合、
        // find.byElementPredicateはその隠れた要素も見つけてしまう。
        // ModalRoute.isCurrentで「今アクティブな画面に属する要素か」を
        // 確認し、そうでなければ対象外にする（隠れた前画面を誤って
        // 操作しないようにするため）。
        final route = ModalRoute.of(e);
        if (route == null || !route.isCurrent) continue;

        final label =
            firstDescendantText(e) ?? firstDescendantIconLabel(e) ?? '';
        final skip = skipLabels.any((s) => s.isNotEmpty && label.contains(s));
        final id = '${w.runtimeType}:${label.isNotEmpty ? label : '#$index'}';
        index++;
        if (!skip && tried.add(id)) {
          return (
            element: e,
            label: label.isNotEmpty ? label : w.runtimeType.toString(),
          );
        }
      }
      return null;
    }

    // 今アクティブなルート上にあるScrollableを下方向へドラッグする。
    // 実際にスクロール位置が動いたかどうかを返す（既に最下部などで
    // 動かなければfalse）。複数のScrollableがある場合、最初に見つかった
    // ものだけを対象にする単純な実装（ネストしたリストの内側だけが動く
    // ケースはあるが、それでも隠れた要素を見つけられる分には有用）。
    Future<bool> tryScrollDown() async {
      for (final e in tester.allElements) {
        if (e.widget is! Scrollable) continue;
        final route = ModalRoute.of(e);
        if (route == null || !route.isCurrent) continue;
        final finder = find.byElementPredicate((el) => el == e);
        ScrollableState state;
        try {
          state = tester.state<ScrollableState>(finder);
        } catch (_) {
          continue;
        }
        final before = state.position.pixels;
        if (before >= state.position.maxScrollExtent) continue;
        try {
          await tester.drag(finder, const Offset(0, -300), warnIfMissed: false);
        } catch (_) {
          continue;
        }
        await tester.pump(const Duration(milliseconds: 200));
        return state.position.pixels != before;
      }
      return false;
    }

    for (var step = 0; step < maxSteps; step++) {
      var candidate = scanForCandidate();
      if (candidate == null) {
        // 見えている範囲に新しい候補が無ければ、スクロールして隠れている
        // 要素が無いか確認する（最大8回。無限スクロールコンテンツ等での
        // 無限ループを避けるため上限を設ける）。
        for (var scrollAttempt = 0; scrollAttempt < 8; scrollAttempt++) {
          final moved = await tryScrollDown();
          if (!moved) break;
          candidate = scanForCandidate();
          if (candidate != null) break;
        }
      }
      if (candidate == null) break;
      final targetElement = candidate.element;
      final targetLabel = candidate.label;

      final finder = find.byElementPredicate((el) => el == targetElement);
      try {
        await tester.tap(finder, warnIfMissed: false);
      } catch (_) {
        // 別要素の裏に隠れている等でヒットテストに失敗した場合は、
        // 「操作不可能だった」として次の候補へ進む（クラッシュ扱いしない）。
        continue;
      }
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      final exception = tester.takeException();
      if (isPlatformUnavailableInTestEnv(exception)) {
        // file_picker等、実機のプラットフォーム実装が必要なプラグインは
        // flutter test環境には登録されておらず、呼び出すと
        // LateInitializationError/MissingPluginExceptionになる
        // （path_providerと同種の、テスト環境側の制約でありアプリの
        // 不具合ではない）。アプリ側の不具合を隠さないよう、既知の
        // シグネチャに一致する場合のみ許容し、それ以外は通常どおり
        // テスト失敗として扱う。
        continue;
      }
      expect(exception, isNull, reason: '"$targetLabel" を操作した際に例外: $exception');

      if (isElevated()) {
        var guard = 0;
        while (isElevated() && guard < 5) {
          NavigatorState navigator;
          try {
            navigator = Navigator.of(
              tester.element(find.byType(Scaffold).first),
            );
          } catch (_) {
            break;
          }
          if (!navigator.canPop()) break;
          navigator.pop();
          await tester.pump(const Duration(milliseconds: 200));
          await tester.pump(const Duration(milliseconds: 200));
          tester.takeException(); // 戻る操作自体の例外はここでは対象外
          guard++;
        }
        if (isElevated()) {
          // 想定した範囲では元の状態へ戻せなかった。それ以上の操作は
          // 予期しない画面遷移を積み重ねるだけになるため打ち切る。
          break;
        }
      }
    }
  }

  /// 指定したルートへ順番に遷移して戻ってくることを繰り返し、途中で
  /// 例外が発生しないかを確認する。プロジェクトIDを必要としない設定・
  /// ヘルプ系の画面など、UIタップより直接遷移の方が経路が安定する
  /// 画面のために使う共通処理（新規プロジェクト作成テストで既に
  /// 使っている「経路の妥当性よりも画面自体の描画確認を優先する」方針を
  /// 複数画面へ拡張したもの）。到達した画面ではprobeAllControlsで
  /// 見えている操作可能要素も一通り試す。
  Future<void> visitRoutesAndPop(
    WidgetTester tester,
    List<String> routes, {
    Duration settleDelay = const Duration(milliseconds: 300),
  }) async {
    for (final route in routes) {
      final routerContext = tester.element(find.byType(Scaffold).first);
      GoRouter.of(routerContext).push(route);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(settleDelay);
      expect(tester.takeException(), isNull, reason: '$route への遷移で例外');
      expect(find.byType(Scaffold), findsWidgets);
      expectAdSlotFollowsPremium(tester, '$route の最上部の横長広告モック');

      await probeAllControls(tester);

      // probeAllControls内の自動リカバリで想定外に遷移してしまっている
      // 可能性があるため、routerContextを使い回さず、その時点で実際に
      // 画面上にあるScaffoldから改めてGoRouterを取得して戻る。想定外の
      // 画面（スタック丸ごと置き換え等）に着地して戻れない場合でも、
      // これ自体はprobeAllControls側で既に例外なしを確認済みのため、
      // 以降のルート巡回を継続できるよう例外を握りつぶす。
      if (find.byType(Scaffold).evaluate().isNotEmpty) {
        try {
          final popContext = tester.element(find.byType(Scaffold).first);
          GoRouter.of(popContext).pop();
          await tester.pump(const Duration(milliseconds: 300));
        } catch (_) {
          // 戻れない状態になっていた場合は、次のルートは改めてホームから
          // 遷移し直す形になる（GoRouter.pushは現在地に関わらず機能する）。
        }
      }
      expect(tester.takeException(), isNull, reason: '$route から戻る際に例外');
    }
  }

  testWidgets('起動→ホーム→設定→ショートカット設定まで例外なく遷移できる', (WidgetTester tester) async {
    await bootToHome(tester);

    // ドロワーを開いて設定画面へ遷移する。
    final scaffoldState = tester.state<ScaffoldState>(
      find.byType(Scaffold).first,
    );
    scaffoldState.openEndDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'ドロワー表示で例外');

    final l10n = AppLocalizations.of(
      tester.element(find.byType(Scaffold).first),
    )!;
    final settingsTileFinder = find.widgetWithText(
      ListTile,
      l10n.homeDrawerSettings,
    );
    await tester.scrollUntilVisible(
      settingsTileFinder,
      95,
      scrollable: find
          .descendant(
            of: find.byType(Drawer),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(settingsTileFinder, findsOneWidget);
    await tester.tap(settingsTileFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '設定画面への遷移で例外');

    // 設定一覧画面自体（各設定項目への入口一覧）も一通り操作してみる。
    await probeAllControls(tester);

    // 設定一覧から、ショートカット設定画面まで開いてみる。
    final shortcutEntryFinder = find.byIcon(Icons.keyboard);
    if (shortcutEntryFinder.evaluate().isNotEmpty) {
      // 直前のprobeAllControlsが設定一覧を一通り操作した後のため、Hero
      // アニメーション等の影響で厳密なヒットテスト判定が不安定になりうる。
      await tester.tap(shortcutEntryFinder.first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: 'ショートカット設定画面への遷移で例外');
      await probeAllControls(tester);
    }
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('作品をつくるホームでAndroid標準の戻る操作をすると起動画面へ戻る', (
    WidgetTester tester,
  ) async {
    await bootToHome(tester);

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.brush_outlined), findsOneWidget);
    expect(find.byIcon(Icons.movie_filter_outlined), findsOneWidget);
    expect(find.text('投稿作品をみる'), findsOneWidget);
    expect(find.textContaining('みんなの作品'), findsNothing);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→ホーム→新規プロジェクト作成→キャンバス→タイムラインまで例外なく遷移できる', (
    WidgetTester tester,
  ) async {
    await bootToHome(tester);

    // 「＋」FAB→「新規プロジェクト」のボトムシート操作は、テスト環境の
    // 描画領域サイズに応じてヒットテストが不安定になりやすいため、
    // 実際に到達する先のルートへ直接遷移する（遷移経路自体の妥当性より、
    // 各画面が例外なく描画できるかの確認を優先する）。
    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '新規プロジェクト画面への遷移で例外');

    // 既定値のまま「作成」を押すとキャンバスモードへ遷移する。
    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモードへの遷移で例外');
    expect(find.byType(Scaffold), findsWidgets);

    // 作成されたプロジェクトのIDでタイムラインモードへ直接遷移する
    // （フレーム帯の切り替えUIはジェスチャーが複雑なため、経路の妥当性
    // より画面自体が例外なく描画できるかの確認を優先する）。
    final projectId = tester
        .element(find.byType(Scaffold).first)
        .read<ProjectService>()
        .projects
        .first
        .id;
    final routerContext = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext).go('/timeline/$projectId');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'タイムラインモードへの遷移で例外');
    expect(find.byType(Scaffold), findsWidgets);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→新規プロジェクト作成→キャンバス→タイムラインの各種パネルを'
      '例外なく操作できる', (WidgetTester tester) async {
    // キャンバス・タイムライン画面本体は、実際の描画入力（onPointerDown等の
    // 生のPointerイベント）を独自Listenerで受けているため、probeAllControls
    // の対象型（ボタン・ListTile・onTapを持つGestureDetector等）には
    // そもそも一致せず、誤って「描画」してしまう心配は無い。ドラッグ専用の
    // ハンドル（定規操作・メッシュ変形・パネル区切り線等）もonTapを
    // 持たないためisDisabledControlで除外される。ただし念のため、この
    // シナリオは既存の主要遷移テストとは独立させ、万一不安定になっても
    // 他のテストへ影響しないようにしている。
    await bootToHome(tester);

    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '新規プロジェクト画面への遷移で例外');

    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモードへの遷移で例外');

    await probeAllControls(tester, maxSteps: 40);

    final projectId = tester
        .element(find.byType(Scaffold).first)
        .read<ProjectService>()
        .projects
        .first
        .id;
    final routerContext = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext).go('/timeline/$projectId');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'タイムラインモードへの遷移で例外');

    await probeAllControls(tester, maxSteps: 40);
  }, timeout: const Timeout(Duration(seconds: 120)));

  // Task#128：キャンバス・タイムラインの独自ジェスチャーを自律テスト化。
  // probeAllControlsは標準的なタップ系ウィジェット（ボタン・ListTile等）
  // しか操作できないため、生のポインターイベント（Listener）やonPanUpdate/
  // onHorizontalDragUpdate等で自前実装された「独自ジェスチャー」は対象外
  // （app_smoke_test.dart冒頭のドキュメントコメント参照）。ここではその
  // うち代表的なもの（ペンストローク描画・2本指ピンチズーム・タイムライン
  // のカメラキーフレームのドラッグ移動）を実際にドラッグ操作で駆動し、
  // 例外が出ないことに加え、操作の結果として実際に状態が変化したこと
  // （Undo履歴に積まれる／変形行列が変わる／キーフレームのフレーム位置が
  // 動く）まで検証する。バケツ塗り・投げ縄塗り・定規ハンドル・メッシュ
  // 変形ハンドル等の残りの独自ジェスチャーは今後の継続拡張課題とする。
  testWidgets('起動→新規プロジェクト作成→キャンバス：ペン・ぼかし・2本指ピンチ'
      'ズームが独自ジェスチャーとして機能する（Task#128）', (WidgetTester tester) async {
    await bootToHome(tester);

    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモードへの遷移で例外');

    final canvasFinder = find.byType(CanvasArea);
    expect(canvasFinder, findsOneWidget);

    // ① ペンストローク：既定ツール（ペン）のまま、キャンバス上を
    // ドラッグして実際にストロークを描く。onPointerDown/Move/Upという
    // 生のポインターイベントで実装されている（canvas_area.dartの
    // Listener）。
    var undoManager = tester.element(canvasFinder).read<engine.UndoManager>();
    expect(undoManager.canUndo, isFalse, reason: '描画前はUndoできる操作が無いはず');
    final canvasCenter = tester.getCenter(canvasFinder);
    await tester.dragFrom(
      canvasCenter - const Offset(60, 60),
      const Offset(120, 120),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: 'ペンストロークの描画で例外');
    undoManager = tester.element(canvasFinder).read<engine.UndoManager>();
    expect(undoManager.canUndo, isTrue, reason: 'ストロークがUndo履歴に積まれるはず');

    // ② ガウスぼかし：指ツールを長押ししてサブツールを選択し、先ほど
    // 描いた線をなぞる。PointerUpで操作が確定し、ペンとは別のUndo履歴が
    // 1件積まれることまで確認する（終了処理の配線漏れに対する回帰テスト）。
    final fingerTool = find.byTooltip('指');
    expect(fingerTool, findsOneWidget);
    tester
        .widget<ToolbarWidget>(find.byType(ToolbarWidget))
        .onFingerLongPress();
    await tester.pumpAndSettle();
    final blurItem = find.text('ガウスぼかし');
    expect(blurItem, findsOneWidget);
    await tester.tap(blurItem);
    await tester.pumpAndSettle();
    final undoCountBeforeBlur = undoManager.undoCount;
    await tester.dragFrom(
      canvasCenter - const Offset(50, 50),
      const Offset(100, 100),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: 'ガウスぼかし操作で例外');
    expect(
      undoManager.undoCount,
      undoCountBeforeBlur + 1,
      reason: 'ぼかし操作がPointerUpで確定し、独立したUndo履歴に積まれるはず',
    );

    // ③ 2本指ピンチズーム：Flutter標準のInteractiveViewerを使わず、
    // 2本指のonPointerDown/Move/Upから独自に拡大率・回転・平行移動を
    // 計算して_transformControllerへ反映している（canvas_area.dartの
    // _applyMultiTouchTransform）。CustomPaintを包むTransformウィジェット
    // の変形行列が実際に変化することを確認する。
    final transformFinder = find
        .descendant(of: canvasFinder, matching: find.byType(Transform))
        .first;
    final beforeStorage = List<double>.from(
      tester.widget<Transform>(transformFinder).transform.storage,
    );
    final gesture1 = await tester.startGesture(
      canvasCenter - const Offset(40, 0),
      kind: PointerDeviceKind.touch,
    );
    final gesture2 = await tester.startGesture(
      canvasCenter + const Offset(40, 0),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 50));
    await gesture1.moveBy(const Offset(-40, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture2.moveBy(const Offset(40, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture1.up();
    await gesture2.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: '2本指ピンチズームで例外');
    final afterStorage = tester
        .widget<Transform>(transformFinder)
        .transform
        .storage;
    final matrixChanged = List.generate(
      beforeStorage.length,
      (i) => (beforeStorage[i] - afterStorage[i]).abs() > 1e-6,
    ).any((changed) => changed);
    expect(matrixChanged, isTrue, reason: '2本指ピンチズームでキャンバスの変形行列が変化するはず');
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→新規プロジェクト作成→キャンバス：バケツ塗りが独自ジェスチャーとして'
      '機能する（Task#128）', (WidgetTester tester) async {
    await bootToHome(tester);

    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // 大きさは1枚の面の選ぶ行（丸い印）。「カスタム」の行を選ぶと幅・高さの
    // 欄が開く。
    final customSize = find.widgetWithText(CanvasSizeOptionRow, 'カスタム');
    await tester.ensureVisible(customSize);
    await tester.tap(customSize);
    await tester.pumpAndSettle();
    final width = find.widgetWithText(TextField, '幅(px)');
    final height = find.widgetWithText(TextField, '高さ(px)');
    await tester.ensureVisible(width);
    await tester.enterText(width, '128');
    await tester.enterText(height, '128');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモードへの遷移で例外');

    // バケツツールへ切り替える（バケツ塗りはonPointerDown/Up内の
    // _handleBucketDown/_handleBucketUpという独自実装で、
    // _flattenVisibleLayers()等の非同期処理を挟むため、down直後に
    // すぐupを送るtester.tap()ではなく、間にpumpを挟んで非同期処理が
    // 進む猶予を与える必要がある）。
    // Icons.format_color_fillは他のUI（カラーピッカー等）にも使われて
    // 複数ヒットするため、ツールバーのバケツボタンにだけ設定されている
    // ツールチップ文言で一意に特定する。
    final bucketToolFinder = find.byTooltip('バケツ（長押しでベタ/トーン切替）');
    expect(bucketToolFinder, findsOneWidget);
    expect(bucketToolFinder.hitTestable(), findsOneWidget);
    await tester.tap(bucketToolFinder);
    await tester.pump(const Duration(milliseconds: 350));

    final canvasFinder = find.byType(CanvasArea);
    expect(canvasFinder, findsOneWidget);
    final canvas = tester.widget<CanvasArea>(canvasFinder);
    expect(canvas.currentTool, DrawingTool.bucket);
    final area = tester.getRect(canvasFinder);
    final fillStart =
        area.topLeft +
        canvasDrawingRectFor(
          area.size,
          canvas.project,
          lift: canvasPaperLift(tester),
        ).center;
    final undoManagerBefore = tester
        .element(canvasFinder)
        .read<engine.UndoManager>();
    expect(undoManagerBefore.canUndo, isFalse, reason: '塗る前はUndoできる操作が無いはず');

    final bucketGesture = await tester.startGesture(fillStart);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    await bucketGesture.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'バケツ塗りで例外');

    final undoManagerAfter = tester
        .element(canvasFinder)
        .read<engine.UndoManager>();
    for (
      var attempt = 0;
      attempt < 60 && !undoManagerAfter.canUndo;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    }
    expect(
      undoManagerAfter.canUndo,
      isTrue,
      reason: '新規キャンバス全体への塗りがUndo履歴に積まれるはず',
    );
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→新規プロジェクト作成→キャンバス：自由変形/メッシュ変形の格子点'
      'ドラッグが独自ジェスチャーとして機能する（Task#128）', (WidgetTester tester) async {
    await bootToHome(tester);

    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモードへの遷移で例外');

    // スマホ幅で操作する。bootToHomeの1080x2280（論理ピクセル）は
    // PC表示になり、設定/編集シートの項目が画面下部でタップに
    // 反応しなかった（シートは開いたまま）。スマホ表示のメニュー
    // 項目タップは canvas_edit_menu_walkthrough_test でも検証済み。
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump(const Duration(milliseconds: 300));

    // 「設定/編集」メニュー→「自由変形・メッシュ変形」で変形モードへ入る。
    final settingsMenuFinder = find.byTooltip('設定/編集');
    expect(settingsMenuFinder, findsOneWidget);
    await tester.tap(settingsMenuFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '設定/編集メニュー表示で例外');

    final meshMenuItemFinder = find.text('自由変形・メッシュ変形');
    expect(meshMenuItemFinder, findsOneWidget);
    // メニューは項目数が多くスクロール可能なため、画面外にある項目を
    // スクロールして表示させてからタップする。
    await tester.ensureVisible(meshMenuItemFinder);
    // スクロールが動いている間にタップすると、タップではなくスクロール
    // 側が勝って項目が選ばれない（メニューが開いたままになる）。
    // アニメーションが終わるまで待ってからタップする。
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(meshMenuItemFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '自由変形・メッシュ変形パネル表示で例外');
    // 変形モードに入ったこと（キャンセル／適用が出ていること）を
    // ドラッグの前に確かめる。入っていないままドラッグしても例外は
    // 出ないので、ここで確かめないと最後のキャンセル探しで落ちる。
    expect(
      find.text('キャンセル', skipOffstage: false),
      findsOneWidget,
      reason: '自由変形・メッシュ変形に入っていない',
    );

    final canvasFinder = find.byType(CanvasArea);
    expect(canvasFinder, findsOneWidget);

    // 既定の分割数（density=1）は4隅のみの格子点（＝自由変形）になり、
    // 左上の格子点はキャンバスピクセル座標(0,0)と一致する
    // （MeshWarpEngine.regularGrid参照）。canvasDrawingRectFor
    // （canvas_area.dartが実際の座標変換にも使う計算元）でキャンバス
    // ウィジェット内の実際の描画矩形を求め、その左上を狙ってドラッグ
    // する（生のポインターイベント：_hitTestMeshPoint→
    // _meshPointerToIndexという、ペンストローク・ピンチズームと同じ
    // Listenerベースの独自ジェスチャー実装）。
    final project = tester
        .element(canvasFinder)
        .read<ProjectService>()
        .projects
        .first;
    final canvasWidgetRect = tester.getRect(canvasFinder);
    final drawingRect = canvasDrawingRectFor(
      canvasWidgetRect.size,
      project,
      lift: canvasPaperLift(tester),
    );
    final topLeftHandleScreenPos =
        canvasWidgetRect.topLeft + drawingRect.topLeft + const Offset(6, 6);

    final meshGesture = await tester.startGesture(topLeftHandleScreenPos);
    await tester.pump(const Duration(milliseconds: 50));
    await meshGesture.moveBy(const Offset(40, 40));
    await tester.pump(const Duration(milliseconds: 50));
    await meshGesture.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: '自由変形の格子点ドラッグで例外');

    // 変形モードを抜ける（キャンセルで確定はしない。ワープ確定
    // 処理自体はcompute()でのisolate実行を伴うため、ここでは
    // 「ドラッグ操作自体が例外なく機能するか」の検証に留める）。
    // The focus window opens scrolled to the end of its body, so the
    // cancel/apply bar at the top starts offstage: scroll it into view.
    final cancelButtonFinder = find.text('キャンセル', skipOffstage: false);
    expect(cancelButtonFinder, findsOneWidget);
    await tester.ensureVisible(cancelButtonFinder);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(cancelButtonFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '自由変形のキャンセルで例外');
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→新規プロジェクト作成→キャンバス：定規ツールの移動ハンドル'
      'ドラッグが独自ジェスチャーとして機能する（Task#128）', (WidgetTester tester) async {
    await bootToHome(tester);

    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモードへの遷移で例外');

    // ツールバーの「定規」ボタン→定規パネルの「直線定規」で
    // 定規ツールへ切り替え、アクティブな定規を新規作成する。
    final rulerToolFinder = find.byTooltip('定規');
    expect(rulerToolFinder, findsOneWidget);
    await tester.tap(rulerToolFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '定規パネル表示で例外');

    final lineRulerFinder = find.text('直線定規');
    expect(lineRulerFinder, findsOneWidget);
    await tester.tap(lineRulerFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '直線定規の新規作成で例外');

    final canvasFinder = find.byType(CanvasArea);
    expect(canvasFinder, findsOneWidget);

    final undoManager = tester.element(canvasFinder).read<engine.UndoManager>();
    expect(undoManager.canUndo, isFalse, reason: '定規は作品の履歴に入らない');

    // 直線定規の「move」ハンドルは定規のposition（既定でキャンバス
    // 中央）と一致する（_rulerHandlePositions参照）。キャンバス中央は
    // canvasDrawingRectFor（canvas_area.dartが実際の座標変換にも
    // 使う計算元）が返す描画矩形の中心と一致するため、そこから
    // ドラッグする（生のポインターイベント：_handleRulerDown→
    // _handleRulerMoveという、ペンストローク・自由変形と同じ
    // Listenerベースの独自ジェスチャー実装）。
    final project = tester
        .element(canvasFinder)
        .read<ProjectService>()
        .projects
        .first;
    final canvasWidgetRect = tester.getRect(canvasFinder);
    final drawingRect = canvasDrawingRectFor(
      canvasWidgetRect.size,
      project,
      lift: canvasPaperLift(tester),
    );
    final moveHandleScreenPos = canvasWidgetRect.topLeft + drawingRect.center;

    final rulerGesture = await tester.startGesture(moveHandleScreenPos);
    await tester.pump(const Duration(milliseconds: 50));
    await rulerGesture.moveBy(const Offset(30, 30));
    await tester.pump(const Duration(milliseconds: 50));
    await rulerGesture.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: '定規の移動ハンドルドラッグで例外');

    expect(undoManager.canUndo, isFalse, reason: '定規を移動しても作品の履歴は増えない');
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→新規プロジェクト作成→キャンバス：定規ツールの回転ハンドル'
      'ドラッグが独自ジェスチャーとして機能する（Task#128）', (WidgetTester tester) async {
    await bootToHome(tester);

    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモードへの遷移で例外');

    final rulerToolFinder = find.byTooltip('定規');
    expect(rulerToolFinder, findsOneWidget);
    await tester.tap(rulerToolFinder);
    await tester.pump(const Duration(milliseconds: 300));

    final lineRulerFinder = find.text('直線定規');
    expect(lineRulerFinder, findsOneWidget);
    await tester.tap(lineRulerFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '直線定規の新規作成で例外');

    final canvasFinder = find.byType(CanvasArea);
    expect(canvasFinder, findsOneWidget);
    final undoManager = tester.element(canvasFinder).read<engine.UndoManager>();
    expect(undoManager.canUndo, isFalse, reason: '定規は作品の履歴に入らない');

    // 直線定規の「rotate」ハンドルは、既定の回転角0（rad）のとき
    // position（キャンバス中央）からX軸正方向へ220（キャンバス
    // ピクセル単位）進んだ点になる（_rulerHandlePositions参照：
    // position + Offset.fromDirection(rotation, 220)）。moveハンドル
    // のテストと同じくcanvasDrawingRectForで実際の描画矩形の
    // 拡大縮小率を求め、220をその比率でスクリーン座標へ変換する。
    final project = tester
        .element(canvasFinder)
        .read<ProjectService>()
        .projects
        .first;
    final canvasWidgetRect = tester.getRect(canvasFinder);
    final drawingRect = canvasDrawingRectFor(
      canvasWidgetRect.size,
      project,
      lift: canvasPaperLift(tester),
    );
    final exportW = project.exportWidth.toDouble();
    final fitScale = drawingRect.width / exportW;
    final rotateHandleScreenPos =
        canvasWidgetRect.topLeft +
        drawingRect.center +
        Offset(220 * fitScale, 0);

    final rulerGesture = await tester.startGesture(rotateHandleScreenPos);
    await tester.pump(const Duration(milliseconds: 50));
    // 下方向へドラッグして回転角を変える
    // （_rulerWithHandleAtのhandleId=='rotate'は
    // (canvasPos - r.position).directionをそのまま新しいrotationにする）。
    await rulerGesture.moveBy(const Offset(0, 60));
    await tester.pump(const Duration(milliseconds: 50));
    await rulerGesture.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: '定規の回転ハンドルドラッグで例外');

    expect(undoManager.canUndo, isFalse, reason: '定規を回転しても作品の履歴は増えない');
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→新規プロジェクト作成→キャンバス：定規ツール（楕円定規）の'
      'サイズ変更ハンドルドラッグが独自ジェスチャーとして機能する'
      '（Task#128）', (WidgetTester tester) async {
    await bootToHome(tester);

    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモードへの遷移で例外');

    final rulerToolFinder = find.byTooltip('定規');
    expect(rulerToolFinder, findsOneWidget);
    await tester.tap(rulerToolFinder);
    await tester.pump(const Duration(milliseconds: 300));

    final ellipseRulerFinder = find.text('楕円定規');
    expect(ellipseRulerFinder, findsOneWidget);
    await tester.tap(ellipseRulerFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '楕円定規の新規作成で例外');

    final canvasFinder = find.byType(CanvasArea);
    expect(canvasFinder, findsOneWidget);
    final undoManager = tester.element(canvasFinder).read<engine.UndoManager>();
    expect(undoManager.canUndo, isFalse, reason: '定規は作品の履歴に入らない');

    // 楕円定規の「resizeX」ハンドルは、既定の回転角0（rad）のとき
    // position（キャンバス中央）からX軸正方向へradiusX（既定200×
    // キャンバス幅/1920のスケール）進んだ点になる
    // （_rulerHandlePositions参照：
    // position + _rotatePoint(Offset(rx, 0), rotation)）。
    final project = tester
        .element(canvasFinder)
        .read<ProjectService>()
        .projects
        .first;
    final canvasWidgetRect = tester.getRect(canvasFinder);
    final drawingRect = canvasDrawingRectFor(
      canvasWidgetRect.size,
      project,
      lift: canvasPaperLift(tester),
    );
    final exportW = project.exportWidth.toDouble();
    final fitScale = drawingRect.width / exportW;
    final radiusX = 200.0 * (exportW / 1920.0);
    final resizeXHandleScreenPos =
        canvasWidgetRect.topLeft +
        drawingRect.center +
        Offset(radiusX * fitScale, 0);

    final rulerGesture = await tester.startGesture(resizeXHandleScreenPos);
    await tester.pump(const Duration(milliseconds: 50));
    await rulerGesture.moveBy(const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await rulerGesture.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: '楕円定規のサイズ変更ハンドルドラッグで例外');

    expect(undoManager.canUndo, isFalse, reason: '定規をサイズ変更しても作品の履歴は増えない');
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→新規プロジェクト作成→キャンバス（PC/DeXモード）：ドッキング'
      'パネルのリサイズハンドルドラッグが独自ジェスチャーとして機能する'
      '（Task#128）', (WidgetTester tester) async {
    await bootToHome(tester);

    // isWideScreen()はワークスペース設定のforcePcMode（手動指定）を
    // 画面の向きより優先するため、実機のようにポインティングデバイスを
    // 検知させたり画面を横向きにしたりしなくても、これだけでPC/DeX
    // モードのドッキングパネルレイアウトを再現できる。ただし
    // bootToHome()が設定するスマホ縦長サイズ（1080×2280）の横幅の
    // ままだと、実機のPC/DeXモードでは通常あり得ない極端に狭い横幅で
    // 複数のドッキングパネル＋キャンバスを並べることになりRenderFlex
    // がわずかに収まらないため、横幅だけ実機のPC/DeXモードを想定した
    // 広さへ明示的に広げ直す（高さは新規プロジェクト作成フォームが
    // 縦スクロールなしで収まる元の高さのまま維持する）。
    tester.view.physicalSize = const Size(1920, 2280);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pump(const Duration(milliseconds: 100));

    final settingsContext = tester.element(find.byType(Scaffold).first);
    final settingsService = settingsContext.read<SettingsService>();
    await tester.runAsync(() => settingsService.setForcePcMode(true));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: 'PCモード強制切替で例外');
    expect(settingsService.desktopToolPanelWidth, 240.0, reason: '既定幅の前提');

    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモード（PC/DeX）への遷移で例外');

    // 縦画面は片側ドックの並びで、使っていない左の列は細い帯にたたまれて
    // リサイズハンドルが出ない。両側ドックの横画面にしてから確かめる。
    tester.view.physicalSize = const Size(1600, 1000);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '横画面への切り替えで例外');

    // 既定のドッキングパネル（ブラシ・カラーピッカー・レイヤー）が
    // 自動で開くため、_ResizeHandle（canvas_screen.dart内のprivateな
    // クラスで、ドッキング領域とキャンバスの境界に置かれる横方向
    // ドラッグ専用のGestureDetector。onHorizontalDragUpdateを持つ
    // ウィジェットはこの画面内に他に存在しない）が複数出現する。
    // 最初の1つ（ツールオプション系ドッキング領域＝ブラシパネルの
    // 右端）をドラッグする。
    final resizeHandleFinder = find.byKey(
      const ValueKey('dockColumnResize-left'),
    );
    expect(
      resizeHandleFinder,
      findsWidgets,
      reason: 'PC/DeXモードのリサイズハンドルが見つからない',
    );

    final handleCenter = tester.getCenter(resizeHandleFinder.first);
    final resizeGesture = await tester.startGesture(handleCenter);
    await tester.pump(const Duration(milliseconds: 50));
    // ドラッグの判定が始まるまでの移動分を差し引いても既定240pxから
    // 280pxを超えるよう、少しずつ合計90px動かす。
    for (var i = 0; i < 9; i++) {
      await resizeGesture.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await resizeGesture.up();
    // 確定値は非同期に保存される（レイアウトの固定→保存）ので、
    // 実時間を進めて保存が終わるまで待つ。
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 30));
      if ((settingsService.leftDockLayoutForTool('pen').width ?? 0) > 280.0) {
        break;
      }
    }
    expect(tester.takeException(), isNull, reason: 'リサイズハンドルドラッグで例外');

    // ドラッグ確定（onDragEnd）でSettingsServiceへ実際に永続化される
    // ため、既定値240.0から実際に変化したことまで検証する
    // （単なる例外の有無だけでなく実際の効果を確認する）。ツール連動
    // ドックの列幅はツールごとに保存するので、ペンの配置の幅で見る。
    expect(
      settingsService.leftDockLayoutForTool('pen').width,
      greaterThan(280.0),
      reason: 'リサイズハンドルドラッグでツールパネル幅が広がるはず',
    );
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→新規プロジェクト作成→タイムライン：カメラキーフレームのドラッグ'
      '移動が独自ジェスチャーとして機能する（Task#128）', (WidgetTester tester) async {
    await bootToHome(tester);

    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモードへの遷移で例外');

    final ps = tester
        .element(find.byType(Scaffold).first)
        .read<ProjectService>();
    final projectId = ps.projects.first.id;
    final sceneId = ps.scenesOf(projectId).first.id;

    final routerContext = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext).go('/timeline/$projectId');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'タイムラインモードへの遷移で例外');

    // 現在フレーム（新規プロジェクトの既定は先頭フレーム＝0）へ
    // カメラキーフレームを1件追加する。
    final addCameraKfButton = find.byIcon(Icons.camera);
    expect(addCameraKfButton, findsOneWidget);
    await tester.tap(addCameraKfButton);
    await tester.pumpAndSettle();
    final cameraSheet = find.byType(BottomSheet);
    final cameraL10n = AppLocalizations.of(tester.element(cameraSheet))!;
    await tester.tap(
      find.descendant(
        of: cameraSheet,
        matching: find.widgetWithText(FilledButton, cameraL10n.commonAdd),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'カメラキーフレーム追加で例外');
    expect(
      ps.cameraKeyframesOf(projectId, sceneId).map((k) => k.frameIndex),
      contains(0),
      reason: '追加したカメラキーフレームがフレーム0に存在するはず',
    );

    // 追加したキーフレームのマーカー（timeline_screen.dartでTask#128用に
    // ValueKeyを付与済み）を横方向にドラッグし、独自実装の
    // onHorizontalDragStart/Update/End（_beginCameraKfDrag等）で
    // フレーム位置が変わることを確認する。
    final markerFinder = find.byKey(const ValueKey('cameraKfMarker_0'));
    expect(markerFinder, findsOneWidget);
    await tester.drag(markerFinder, const Offset(200, 0));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: 'カメラキーフレームのドラッグ移動で例外');

    final frames = ps
        .cameraKeyframesOf(projectId, sceneId)
        .map((k) => k.frameIndex)
        .toList();
    expect(frames, isNot(contains(0)), reason: 'ドラッグ後は元のフレーム0から移動しているはず');
    expect(
      frames.any((f) => f > 0),
      isTrue,
      reason: 'ドラッグした分だけ後ろのフレームへ移動しているはず',
    );
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→新規プロジェクト作成→タイムライン：動画クリップの長押し'
      'ドラッグ移動・トリムハンドルが独自ジェスチャーとして機能する'
      '（Task#128）', (WidgetTester tester) async {
    // MaterialService.addMaterialが素材保存先を解決するのに
    // path_providerを使うため必要（mockPathProvider参照）。
    const ffmpegEvents = EventChannel('flutter.arthenica.com/ffmpeg_kit_event');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockStreamHandler(
      ffmpegEvents,
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
    addTearDown(() => messenger.setMockStreamHandler(ffmpegEvents, null));

    await bootToHome(tester);

    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモードへの遷移で例外');

    final ps = tester
        .element(find.byType(Scaffold).first)
        .read<ProjectService>();
    final ms = tester
        .element(find.byType(Scaffold).first)
        .read<MaterialService>();
    final projectId = ps.projects.first.id;
    final sceneId = ps.scenesOf(projectId).first.id;

    // 移動・トリム操作用の動画クリップを、画面を開く前に実保存する。
    // FilePickerの選択操作はこのgesture caseの対象外。
    // _TimelineScreenState._loadClipsFromProjectはシーンの
    // LayerType.timelineVideo/timelineImageレイヤーから_videoClips
    // 等を再構築する仕組みのため、ここで登録したレイヤーは実際の
    // 「＋動画」ボタン経由の追加と同じ形でタイムライン画面に表示される。
    final dummyDir = await tester.runAsync(
      () => Directory.systemTemp.createTemp('niarim_test_video_'),
    );
    addTearDown(() => dummyDir!.delete(recursive: true));
    final dummyFile = File('${dummyDir!.path}/dummy_video.mp4');
    await tester.runAsync(() => dummyFile.writeAsBytes(const [0, 1, 2, 3]));

    final asset = await tester.runAsync(
      () => ms.addMaterial(
        projectId: projectId,
        sourcePath: dummyFile.path,
        type: material_asset.MaterialType.video,
      ),
    );
    final layer = ps.addLayer(
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: 0,
      type: LayerType.timelineVideo,
      name: 'テスト動画',
    );
    ps.updateLayer(
      projectId: projectId,
      sceneId: sceneId,
      frameIndex: 0,
      layer: layer.copyWith(
        rangeMode: LayerRangeMode.frameRange,
        rangeStart: 1,
        rangeEnd: 12,
        materialId: asset!.id,
        sourceTrimStart: 0,
        sourceTrimEnd: 11,
      ),
    );

    final routerContext = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext).go('/timeline/$projectId');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'タイムラインモードへの遷移で例外');

    // Moving the clip can take it out of frame zero's visible layer list.
    Layer videoLayerOf(ProjectService s) => s
        .sceneOf(projectId, sceneId)!
        .frames
        .expand((frame) => frame.layers)
        .singleWhere((stored) => stored.id == layer.id);
    final layerBeforeMove = videoLayerOf(ps);
    final rangeStartBeforeMove = layerBeforeMove.rangeStart;
    final rangeEndBeforeMove = layerBeforeMove.rangeEnd;

    // クリップ本体（長押しドラッグで移動するGestureDetector。
    // onLongPressStartを持つのはタイムライン画面内でこれだけ）を
    // 取得する。トリムハンドル（onHorizontalDragUpdate）もこの
    // GestureDetectorのchild Stack内の兄弟要素として存在するため、
    // 後段でdescendantとして絞り込める。
    final clipMoveFinder = find.byWidgetPredicate(
      (w) => w is GestureDetector && w.onLongPressStart != null,
    );
    expect(clipMoveFinder, findsOneWidget, reason: '追加した動画クリップが見つからない');

    // ① 長押しドラッグで移動：kLongPressTimeout（500ms）以上ホールド
    // してから水平方向へ動かす。_beginClipDrag/_updateClipDrag/
    // _endClipDragという、キャンバスのペンストローク等と同じ
    // 生のジェスチャーコールバック実装。
    final clipCenter = tester.getCenter(clipMoveFinder);
    final moveGesture = await tester.startGesture(clipCenter);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    await moveGesture.moveBy(const Offset(80, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await moveGesture.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: '動画クリップの長押しドラッグ移動で例外');

    final layerAfterMove = videoLayerOf(ps);
    expect(
      layerAfterMove.rangeStart,
      isNot(rangeStartBeforeMove),
      reason: '長押しドラッグ移動でrangeStartが変わるはず',
    );

    // ② トリムハンドル（右端）を横方向へドラッグして長さを変える。
    // クリップが移動した分、GestureDetectorは再構築されているため
    // 改めて取得し直す。
    final clipMoveFinderAfterMove = find.byWidgetPredicate(
      (w) => w is GestureDetector && w.onLongPressStart != null,
    );
    expect(clipMoveFinderAfterMove, findsOneWidget);
    final resizeHandleFinders = find.descendant(
      of: clipMoveFinderAfterMove,
      matching: find.byWidgetPredicate(
        (w) => w is GestureDetector && w.onHorizontalDragUpdate != null,
      ),
    );
    expect(
      resizeHandleFinders,
      findsNWidgets(2),
      reason: '左右2つのトリムハンドルが見つからない',
    );

    final rightHandleCenter = tester.getCenter(resizeHandleFinders.last);
    final resizeGesture = await tester.startGesture(rightHandleCenter);
    await tester.pump(const Duration(milliseconds: 50));
    await resizeGesture.moveBy(const Offset(40, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await resizeGesture.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull, reason: '動画クリップのトリムハンドルドラッグで例外');

    final layerAfterResize = videoLayerOf(ps);
    expect(
      layerAfterResize.rangeStart,
      layerAfterMove.rangeStart,
      reason: '右端のトリムハンドルはrangeStartを変えないはず',
    );
    expect(
      layerAfterResize.rangeEnd,
      isNot(rangeEndBeforeMove),
      reason: '右端のトリムハンドルドラッグでrangeEndが変わるはず',
    );
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→新規プロジェクト作成→タイムライン再生：最終フレームから先頭へループする', (
    WidgetTester tester,
  ) async {
    await bootToHome(tester);

    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモードへの遷移で例外');

    final ps = tester
        .element(find.byType(Scaffold).first)
        .read<ProjectService>();
    final projectId = ps.projects.first.id;

    final routerContext = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext).go('/timeline/$projectId');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'タイムラインモードへの遷移で例外');

    // 新規プロジェクトは既定で百数十フレームあるため、まず最終フレーム
    // 付近まで一気に移動しておく（最初から全フレーム分再生し続けると
    // テストが長時間化する）。「最終フレームへ」→「1つ前へ戻る」で
    // 最終フレームの手前（total-2）に位置させ、そこから再生することで
    // 「途中から最終フレームに到達して自動停止する」経路を検証する。
    final skipToEndButton = find.byIcon(Icons.skip_next);
    expect(skipToEndButton, findsOneWidget);
    await tester.tap(skipToEndButton);
    await tester.pump();
    final stepBackButton = find.byIcon(Icons.fast_rewind);
    expect(stepBackButton, findsOneWidget);
    await tester.tap(stepBackButton);
    await tester.pump();

    final timestamp = find.byKey(const Key('timelineCurrentSeconds'));
    final nearEnd = tester.widget<Text>(timestamp).data;

    // 再生開始。
    final playButton = find.byIcon(Icons.play_arrow);
    expect(playButton, findsOneWidget);
    await tester.tap(playButton);
    await tester.pump();
    expect(
      find.byIcon(Icons.pause),
      findsOneWidget,
      reason: '再生中はpauseアイコンに切り替わるはず',
    );

    for (var tick = 0; tick < 12; tick++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final afterLoop = tester.widget<Text>(timestamp).data;
    double seconds(String? value) => double.parse(value!.replaceFirst('s', ''));
    expect(seconds(afterLoop), lessThan(seconds(nearEnd)));
    final pauseButton = find.byIcon(Icons.pause);
    expect(pauseButton, findsOneWidget);
    await tester.tap(pauseButton);
    await tester.pump();
    expect(playButton, findsOneWidget);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動画面→コミュニティ画面まで例外なく遷移できる', (WidgetTester tester) async {
    setPhoneViewSize(tester);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: '起動画面の描画で例外');

    final communityButtonFinder = find.byIcon(Icons.movie_filter_outlined);
    expect(communityButtonFinder, findsOneWidget);
    await tester.tap(communityButtonFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'コミュニティ画面への遷移で例外');
    await probeAllControls(tester);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('コミュニティ画面：作品タイトル・投稿者名のいずれでも検索絞り込みできる', (
    WidgetTester tester,
  ) async {
    setPhoneViewSize(tester);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));

    final communityButtonFinder = find.byIcon(Icons.movie_filter_outlined);
    expect(communityButtonFinder, findsOneWidget);
    await tester.tap(communityButtonFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'コミュニティ画面への遷移で例外');

    await tester.tap(find.byKey(const Key('communityTab3')));
    await tester.pumpAndSettle();
    final cards = find.byType(CommunityWorkCard);
    final cardCountBefore = cards.evaluate().length;
    expect(cardCountBefore, greaterThan(1));

    // 作品名に含まれず、投稿者名でだけ一致する語を探す。
    final searchFieldFinder = find.byKey(const Key('communitySearchInput'));
    expect(searchFieldFinder, findsOneWidget);
    await tester.enterText(searchFieldFinder, 'sakura_draws');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '投稿者名検索の絞り込みで例外');

    // 絞り込み後は全件表示より少なくなっているはず（該当作者の作品のみ）。
    final cardCountAfter = find.byType(CommunityWorkCard).evaluate().length;
    expect(cardCountAfter, lessThan(cardCountBefore));
    expect(cardCountAfter, greaterThan(0));
    expect(
      tester
          .widgetList<CommunityWorkCard>(cards)
          .map((card) => card.work.authorName),
      everyElement(contains('sakura_draws')),
    );

    // 存在しない語で検索すると「該当なし」の空状態表示になる
    // （クラッシュせず、CommunityWorkCard＝作品カードが0件になること）。
    await tester.enterText(searchFieldFinder, 'このキーワードには絶対一致しない__zzz');
    await tester.tap(find.byKey(const Key('communitySearchButton')));
    await pumpRealAsync(tester, const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '該当なし検索の表示で例外');
    expect(find.byIcon(Icons.search_off), findsOneWidget);

    // 検索欄をクリアすると全件表示に戻る。
    final closeIconFinder = find.descendant(
      of: find.byKey(const Key('communitySearchRow')),
      matching: find.byIcon(Icons.close),
    );
    expect(closeIconFinder, findsOneWidget);
    await tester.tap(closeIconFinder);
    await tester.pump();
    expect(tester.takeException(), isNull, reason: '検索クローズで例外');
    final cardCountRestored = find.byType(CommunityWorkCard).evaluate().length;
    expect(cardCountRestored, cardCountBefore);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets(
    'a floating preview keeps community filter save reachable at 360 dp',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final providers = (await tester.runAsync(buildAppProviders))!;
      await tester.pumpWidget(
        MultiProvider(providers: providers, child: const NiarimApp()),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byIcon(Icons.movie_filter_outlined));
      await tester.pumpAndSettle();
      final filter = find.byKey(const Key('communityContentFilterButton'));
      final context = tester.element(filter);
      final preview = context.read<CommunityPreviewService>();
      final community = context.read<CommunityService>();
      final l10n = AppLocalizations.of(context)!;
      preview.show(community.discoverableWorks.first);
      await tester.pumpAndSettle();
      final details = find.byKey(const Key('communityPreviewDetails'));
      final surface = find.byKey(const Key('communityPreviewSurface'));
      expect(surface, findsOneWidget);
      expect(details.hitTestable(), findsOneWidget);
      expect(filter.hitTestable(), findsOneWidget);
      await tester.tap(filter);
      await pumpRealAsync(tester, const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(details.hitTestable(), findsNothing);
      final save = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(l10n.commonSave),
      );
      expect(save.hitTestable(), findsOneWidget);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(details.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('コミュニティ画面：ショートモードでショート動画のみの全画面ビューアが開く（Task#159）', (
    WidgetTester tester,
  ) async {
    setPhoneViewSize(tester);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));

    final communityButtonFinder = find.byIcon(Icons.movie_filter_outlined);
    await tester.tap(communityButtonFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // 作品広場は横画面と縦画面に分かれていて、タブの下の切り替えで縦画面の
    // 側を開く（所有者の判断、2026-12-01）。縦画面の側では、作品を押すと
    // その作品から縦画面モードで開く（別のボタン・メニューの項目は無い）。
    final portraitSide = find.byKey(const Key('communityOrientation-portrait'));
    expect(portraitSide, findsOneWidget);
    await tester.tap(portraitSide);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('communitySortButton')));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) => w is PopupMenuItem<String> && w.value == 'shorts',
      ),
      findsNothing,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    // ダミーデータは約35%がショート動画になるよう生成している。2つ目の
    // 作品を押し、前の作品へも戻れることを確かめる。
    final cards = find.byType(CommunityWorkCard);
    expect(cards.evaluate().length, greaterThanOrEqualTo(2));
    final tapped = tester.widget<CommunityWorkCard>(cards.at(1)).work;
    expect(tapped.isShort, isTrue);
    final thumbnail = find.byKey(ValueKey('community-thumbnail-${tapped.id}'));
    await tester.ensureVisible(thumbnail);
    await tester.pumpAndSettle();
    await tester.tap(thumbnail);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'ショートモードを開く際に例外');
    final opened = tester.widget<CommunityShortsScreen>(
      find.byType(CommunityShortsScreen),
    );
    expect(opened.initialWorkId, tapped.id);
    expect(opened.works.every((w) => w.isShort), isTrue);
    final at = opened.works.indexWhere((w) => w.id == tapped.id);
    expect(at, greaterThanOrEqualTo(1));
    Finder page(int index) =>
        find.byKey(ValueKey('shorts-verified-${opened.works[index].id}'));
    expect(page(at), findsOneWidget, reason: '押した作品から始まる');
    // 下へ送ると次の作品、上へ送ると前の作品（送り終わるまで次の送りは
    // 受けないので、1回ずつ止まるまで進める）。
    Future<void> step(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await step(LogicalKeyboardKey.arrowDown);
    expect(page(at + 1), findsOneWidget, reason: '下へ送ると次の作品');
    expect(page(at), findsNothing);
    await step(LogicalKeyboardKey.arrowUp);
    await step(LogicalKeyboardKey.arrowUp);
    expect(page(at - 1), findsOneWidget, reason: '上へ送ると前の作品');

    // 全画面ビューア（CommunityShortsScreen）が開き、閉じるボタンが
    // 表示されていること。背後にはコミュニティ画面のTabBarView
    // （内部的に横方向PageViewを使う）がまだマウントされたままのため、
    // ショートモード側の縦方向PageViewのみを絞り込んで確認する。
    expect(find.byType(CommunityShortsScreen), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is PageView && w.scrollDirection == Axis.vertical,
      ),
      findsOneWidget,
    );

    // 終了の左矢印（下部3行目の左端）でコミュニティ画面へ戻れる。
    final closeFinder = find.descendant(
      of: find.byType(CommunityShortsScreen),
      matching: find.byKey(const Key('communityShortsClose')),
    );
    expect(closeFinder, findsOneWidget);
    await tester.tap(closeFinder);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'ショートモードを閉じる際に例外');
    expect(find.byType(CommunityShortsScreen), findsNothing);
  }, timeout: const Timeout(Duration(seconds: 60)));

  Future<void> openCommunityWorkDetails(
    WidgetTester tester,
    Finder card,
  ) async {
    final work = tester.widget<CommunityWorkCard>(card).work;
    // カード中央には投稿者リンクが来ることがあるため、サムネイルを押す。
    final thumbnail = find.descendant(
      of: card,
      matching: find.byKey(ValueKey('community-thumbnail-${work.id}')),
    );
    final preview = tester.element(card).read<CommunityPreviewService>();
    await tester.ensureVisible(thumbnail);
    expect(thumbnail.hitTestable(), findsOneWidget);
    await tester.tap(thumbnail);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'フローティングプレビュー表示で例外');
    expect(preview.work?.id, work.id);

    final detailsButton = find.byKey(const Key('communityPreviewDetails'));
    expect(detailsButton, findsOneWidget);
    expect(detailsButton.hitTestable(), findsOneWidget);
    await tester.tap(detailsButton);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '作品詳細画面表示で例外');
    final detail = find.byType(CommunityWorkDetailScreen);
    expect(tester.widget<CommunityWorkDetailScreen>(detail).workId, work.id);
    expect(ModalRoute.of(tester.element(detail))?.isCurrent, isTrue);
  }

  testWidgets('コミュニティ画面：タグの追加・タップでの絞り込み・削除ができる', (WidgetTester tester) async {
    setPhoneViewSize(tester);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byIcon(Icons.movie_filter_outlined));
    await tester.pumpAndSettle();

    // 縦画面ビューアはタグのタップで検索に移り、作品詳細のタグは操作メニューを開く。
    await tester.tap(find.byKey(const Key('communityOrientation-portrait')));
    await tester.pumpAndSettle();
    // 縦画面の側では、作品を押すと縦画面モードで開く。
    final firstShort = tester
        .widget<CommunityWorkCard>(find.byType(CommunityWorkCard).first)
        .work;
    final firstThumbnail = find.byKey(
      ValueKey('community-thumbnail-${firstShort.id}'),
    );
    await tester.ensureVisible(firstThumbnail);
    await tester.pumpAndSettle();
    await tester.tap(firstThumbnail);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '縦画面ビューア表示で例外');
    final shorts = find.byType(CommunityShortsScreen);
    expect(ModalRoute.of(tester.element(shorts))?.isCurrent, isTrue);
    final shortsScreen = tester.widget<CommunityShortsScreen>(shorts);
    expect(shortsScreen.initialWorkId, firstShort.id);
    final work = firstShort;
    // 作品の詳細の画面へは、操作の列の「その他」から移る。
    await tester.tap(
      find
          .descendant(
            of: shorts,
            matching: find.byKey(const Key('communityShortsMore')),
          )
          .hitTestable(),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithIcon(PopupMenuItem<String>, Icons.info_outline_rounded),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '作品詳細画面表示で例外');
    final detail = find.byType(CommunityWorkDetailScreen);
    expect(tester.widget<CommunityWorkDetailScreen>(detail).workId, work.id);
    final l10n = AppLocalizations.of(tester.element(detail))!;

    const newTag = 'テスト用タグ__probe';
    final newTagChip = find.byKey(const ValueKey('communityDetailTag-$newTag'));
    expect(newTagChip, findsNothing);
    final addTag = find.widgetWithText(ActionChip, l10n.communityAddTagButton);
    await tester.ensureVisible(addTag);
    await tester.tap(addTag);
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    await tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextField)),
      newTag,
    );
    // OKは入力できるタグのときだけ押せる。enterTextはフレームを進めない
    // ので、押す前に1フレーム進めてOKを有効にする（実機では入力の次の
    // フレームで有効になり、指がOKへ移る間に間に合う）。
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('communityAddTagOk')))
          .onPressed,
      isNotNull,
      reason: 'タグを入れたらOKが押せる',
    );
    await tester.tap(find.widgetWithText(FilledButton, l10n.commonOk));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'タグ追加で例外');
    expect(newTagChip, findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(ModalRoute.of(tester.element(shorts))?.isCurrent, isTrue);
    // タグは下部に常時出さず概要欄の中に置く（所有者の指定、2026-12-08）。
    // 概要欄を開き、その中のタグから「このタグで探す」を選ぶ。
    await tester.tap(
      find
          .descendant(
            of: shorts,
            matching: find.byKey(const Key('communityShortsAbout')),
          )
          .hitTestable(),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(newTagChip);
    await tester.pumpAndSettle();
    await tester.tap(newTagChip);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('communityTagSearch')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'タグタップでの絞り込みで例外');

    final tagField = find.byKey(const Key('communitySearchInput'));
    expect(tagField.hitTestable(), findsOneWidget);
    final field = tester.widget<TextField>(tagField);
    expect(field.decoration?.hintText, l10n.communityTagSearchHint);
    expect(field.controller!.text, newTag);
    final exactMatch = find.byKey(const Key('communitySearchExactMatch'));
    expect(tester.widget<CheckboxListTile>(exactMatch).value, isTrue);
    final cards = find.byType(CommunityWorkCard);
    expect(cards, findsOneWidget);
    expect(tester.widget<CommunityWorkCard>(cards).work.id, work.id);

    // 作品広場は縦画面の側のまま（タグで探しても側は変わらない）なので、
    // 作品を押すと縦画面モードで開き、「その他」から詳細の画面へ移る。
    final tagged = find.byKey(ValueKey('community-thumbnail-${work.id}'));
    await tester.ensureVisible(tagged);
    await tester.tap(tagged);
    await tester.pumpAndSettle();
    final reopened = find.byType(CommunityShortsScreen);
    expect(ModalRoute.of(tester.element(reopened))?.isCurrent, isTrue);
    await tester.tap(
      find
          .descendant(
            of: reopened,
            matching: find.byKey(const Key('communityShortsMore')),
          )
          .hitTestable(),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithIcon(PopupMenuItem<String>, Icons.info_outline_rounded),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(newTagChip);
    await tester.tap(newTagChip);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, l10n.commonDelete));
    await tester.pumpAndSettle();
    expect(find.text(l10n.communityTagDeleteConfirm), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, l10n.commonDelete));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'タグ削除で例外');
    expect(newTagChip, findsNothing);

    // 詳細の画面から縦画面モードへ、縦画面モードから作品広場へ戻る。
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'タグ削除後の検索結果表示で例外');
    expect(tagField.hitTestable(), findsOneWidget);
    expect(tester.widget<TextField>(tagField).controller!.text, newTag);
    expect(cards, findsNothing);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('コミュニティ画面：タグのロックは投稿者本人にのみ操作可能', (WidgetTester tester) async {
    setPhoneViewSize(tester);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byIcon(Icons.movie_filter_outlined));
    await tester.pumpAndSettle();

    final ownCards = find.byWidgetPredicate(
      (w) => w is CommunityWorkCard && w.work.authorId == kDummySelfAuthorId,
    );
    final ownWork = tester.widget<CommunityWorkCard>(ownCards.first).work;
    await openCommunityWorkDetails(tester, ownCards.first);
    final detail = find.byType(CommunityWorkDetailScreen);
    final l10n = AppLocalizations.of(tester.element(detail))!;

    final ownTag = ownWork.tags.firstWhere(
      (tag) => !ownWork.lockedTags.contains(tag),
    );
    final ownChip = find.byKey(ValueKey('communityDetailTag-$ownTag'));
    final lockedIcon = find.descendant(
      of: ownChip,
      matching: find.byIcon(Icons.lock_outline),
    );
    await tester.ensureVisible(ownChip);
    await tester.tap(ownChip);
    await tester.pumpAndSettle();
    final lock = find.widgetWithText(TextButton, l10n.communityTagLockAction);
    expect(lock.hitTestable(), findsOneWidget);
    await tester.tap(lock);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'タグロックで例外');
    expect(lockedIcon, findsOneWidget);

    await tester.tap(ownChip);
    await tester.pumpAndSettle();
    final unlock = find.widgetWithText(
      TextButton,
      l10n.communityTagUnlockAction,
    );
    expect(unlock.hitTestable(), findsOneWidget);
    await tester.tap(unlock);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'タグのロック解除で例外');
    expect(lockedIcon, findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final otherCards = find.byWidgetPredicate(
      (w) => w is CommunityWorkCard && w.work.authorId != kDummySelfAuthorId,
    );
    final otherWork = tester.widget<CommunityWorkCard>(otherCards.first).work;
    await openCommunityWorkDetails(tester, otherCards.first);
    // 他の投稿者のタグでは、ロック中かどうかに関わらず切り替えできない。
    for (final tag in [
      otherWork.lockedTags.first,
      otherWork.tags.firstWhere((tag) => !otherWork.lockedTags.contains(tag)),
    ]) {
      final chip = find.byKey(ValueKey('communityDetailTag-$tag'));
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      expect(
        find.descendant(of: dialog, matching: find.text(tag)),
        findsOneWidget,
      );
      expect(lock, findsNothing);
      expect(unlock, findsNothing);
      await tester.tap(
        find.widgetWithText(
          TextButton,
          otherWork.lockedTags.contains(tag)
              ? l10n.commonOk
              : l10n.commonCancel,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '他の投稿者のタグ操作メニューで例外');
    }
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('コミュニティでブックマークした作品が作品広場の「ブックマーク」タブに表示される', (
    WidgetTester tester,
  ) async {
    setPhoneViewSize(tester);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));

    final communityButtonFinder = find.byIcon(Icons.movie_filter_outlined);
    expect(communityButtonFinder, findsOneWidget);
    await tester.tap(communityButtonFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'コミュニティ画面への遷移で例外');

    // 先頭の作品カードのタイトルを記録し、そのカードのブックマーク
    // ボタン（サムネイル右上）をタップしてブックマークする。
    final firstCard = tester.widget<CommunityWorkCard>(
      find.byType(CommunityWorkCard).first,
    );
    final bookmarkedTitle = firstCard.work.title;
    final bookmarkButtonFinder = find.descendant(
      of: find.byType(CommunityWorkCard).first,
      matching: find.byIcon(Icons.bookmark_border),
    );
    await tester.tap(bookmarkButtonFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'ブックマーク操作で例外');
    expect(
      find.byIcon(Icons.bookmark).first,
      findsOneWidget,
      reason: 'ブックマーク済み表示に切り替わっていない',
    );

    final bookmarkedTabFinder = find.byKey(const Key('communityTab4'));
    expect(bookmarkedTabFinder, findsOneWidget);
    await tester.tap(bookmarkedTabFinder);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'ブックマークのタブ表示で例外');
    expect(
      find.widgetWithText(CommunityWorkCard, bookmarkedTitle),
      findsOneWidget,
      reason: 'ブックマークした作品がブクマ済みタブに表示されていない',
    );
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('コミュニティ作品詳細画面：リポストボタンでトグルできる（Task#145）', (
    WidgetTester tester,
  ) async {
    setPhoneViewSize(tester);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));

    final communityButtonFinder = find.byIcon(Icons.movie_filter_outlined);
    expect(communityButtonFinder, findsOneWidget);
    await tester.tap(communityButtonFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'コミュニティ画面への遷移で例外');

    final communityService = tester
        .element(find.byType(Scaffold).first)
        .read<CommunityService>();
    // 自作リポストも許可されているが（Task#134継続）、フォロー中作者
    // タブとの兼ね合いをテストしやすいよう自分以外の作者の作品を選ぶ。
    final work = communityService.works.firstWhere(
      (w) => w.authorId != kDummySelfAuthorId,
    );
    expect(communityService.isRepostedBySelf(work.id), isFalse);

    final routerContext = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext).push('/community/work/${work.id}');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '作品詳細画面への遷移で例外');

    // 左カラムが細い幅ではラベルがアイコンだけになることがあるので、
    // 常にフル名の吹き出しでボタンを探す。
    Finder repostButton(String label) => find.descendant(
      of: find.byTooltip(label),
      matching: find.byType(OutlinedButton),
    );
    final repostButtonFinder = repostButton('おすすめ');
    expect(repostButtonFinder, findsOneWidget, reason: 'リポストボタンが見つからない');
    await tester.tap(repostButtonFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'リポスト操作で例外');
    expect(communityService.isRepostedBySelf(work.id), isTrue);
    expect(repostButton('おすすめ済'), findsOneWidget);

    // もう一度タップして取り消せることも確認する。
    await tester.tap(repostButton('おすすめ済'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'リポスト取り消しで例外');
    expect(communityService.isRepostedBySelf(work.id), isFalse);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('コミュニティ画面：端末内件数milestoneのベル・一覧・既読が動作する', (
    WidgetTester tester,
  ) async {
    setPhoneViewSize(tester);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));

    final communityButtonFinder = find.byIcon(Icons.movie_filter_outlined);
    expect(communityButtonFinder, findsOneWidget);
    await tester.tap(communityButtonFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'コミュニティ画面への遷移で例外');

    final communityService = tester
        .element(find.byType(Scaffold).first)
        .read<CommunityService>();
    expect(communityService.milestoneNotifications, isEmpty);
    final store = CommunityMilestoneStore();
    await tester.runAsync(() async {
      await store.observe(kDummySelfAuthorId, followers: 9);
      await store.observe(kDummySelfAuthorId, followers: 10);
      await communityService.loadMilestones();
    });
    await tester.pumpAndSettle();
    final initialUnread = communityService.unreadMilestoneCount;
    expect(initialUnread, 1, reason: '9→10の匿名件数milestoneを1件保存');

    // 通知ベルのバッジだけで未読数を確認する。ほかのタブや作品に
    // 同じ数字があっても通知数の検証は影響を受けない。
    final bellFinder = find.byIcon(Icons.notifications_outlined);
    expect(bellFinder, findsOneWidget);
    final notificationBadge = find.ancestor(
      of: bellFinder,
      matching: find.byType(Badge),
    );
    expect(notificationBadge, findsOneWidget);
    expect(tester.widget<Badge>(notificationBadge).isLabelVisible, isTrue);
    expect(
      find.descendant(
        of: notificationBadge,
        matching: find.text('$initialUnread'),
      ),
      findsOneWidget,
    );
    await tester.tap(bellFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '件数milestone一覧画面への遷移で例外');
    await pumpRealAsync(tester, const Duration(milliseconds: 300));

    // 画面を開いた時点で全て既読になり、リストにも通知本文が表示される。
    expect(communityService.unreadMilestoneCount, 0);
    final l10n = AppLocalizations.of(
      tester.element(find.byType(Scaffold).last),
    )!;
    expect(find.text(l10n.communityFollowerMilestone('10')), findsOneWidget);
    expect(
      communityService.milestoneNotifications.every((n) => n.read),
      isTrue,
    );

    Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '通知一覧画面から戻る操作で例外');
    // Badgeは未読0件でもラベルのTextをWidgetツリーに保持する。
    // 画面に表示されないことは件数のText検索ではなく表示フラグで確認する。
    final clearedBadge = find.ancestor(
      of: find.byIcon(Icons.notifications_outlined),
      matching: find.byType(Badge),
    );
    expect(clearedBadge, findsOneWidget);
    expect(tester.widget<Badge>(clearedBadge).isLabelVisible, isFalse);
    expect(communityService.unreadMilestoneCount, 0);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('投稿者別作品一覧でフォロー一覧へ移動できるのは本人だけ', (tester) async {
    setPhoneViewSize(tester);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byIcon(Icons.movie_filter_outlined));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Scaffold).first);
    final community = context.read<CommunityService>();
    final other = community.works
        .firstWhere((w) => w.authorId != kDummySelfAuthorId)
        .authorId;
    for (final authorId in [kDummySelfAuthorId, other]) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CommunityAuthorWorksScreen(
            authorId: authorId,
            authorName: community.authorNameOf(authorId)!,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final screen = find.byType(CommunityAuthorWorksScreen);
      final l10n = AppLocalizations.of(tester.element(screen))!;
      final labels = [
        l10n.communityAuthorFollowingCount(
          community.followingCountOf(authorId),
        ),
        l10n.communityAuthorFollowerCount(community.followerCountOf(authorId)),
      ];
      expect(
        find.descendant(of: screen, matching: find.byType(Switch)),
        findsNothing,
      );
      for (final label in labels) {
        final count = find.descendant(of: screen, matching: find.text(label));
        expect(count, findsOneWidget);
        final action = find.ancestor(of: count, matching: find.byType(InkWell));
        if (authorId == kDummySelfAuthorId) {
          expect(action, findsOneWidget);
          expect(tester.widget<InkWell>(action).onTap, isNotNull);
          continue;
        }
        expect(action, findsNothing);
        await tester.ensureVisible(count);
        await tester.tap(count);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(screen, findsOneWidget);
      }
      Navigator.of(tester.element(screen)).pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→ホーム→ドロワー→有料会員画面まで例外なく遷移できる', (WidgetTester tester) async {
    await bootToHome(tester);

    final scaffoldState = tester.state<ScaffoldState>(
      find.byType(Scaffold).first,
    );
    scaffoldState.openEndDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'ドロワー表示で例外');

    final premiumTileFinder = find.byKey(
      const Key('homeMembershipBenefitsMenuItem'),
    );
    await tester.ensureVisible(premiumTileFinder);
    await tester.pump();
    expect(premiumTileFinder, findsOneWidget);
    await tester.tap(premiumTileFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '有料会員画面への遷移で例外');
    expect(find.byType(MembershipBenefitsScreen), findsOneWidget);
    expect(find.textContaining('みんなの作品'), findsNothing);
    await probeAllControls(tester);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→ホーム→各種設定画面（ショートカット以外）を例外なく巡回できる', (
    WidgetTester tester,
  ) async {
    await bootToHome(tester);
    await visitRoutesAndPop(tester, const [
      '/settings/gestures',
      '/settings/performance',
      '/settings/pen',
      '/settings/bucket',
      '/settings/workspace',
      '/settings/transfer',
      '/settings/theme',
      '/settings/watermark',
      '/settings/fonts',
      '/settings/license',
      '/settings/privacy-policy',
      '/settings/error-log',
      '/storage',
    ]);
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('起動→ホーム→ヘルプ・ヒント画面を例外なく表示できる', (WidgetTester tester) async {
    await bootToHome(tester);
    await visitRoutesAndPop(tester, const [
      '/help',
      '/tips',
    ], settleDelay: const Duration(milliseconds: 500));
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→ホーム→共有・ゴミ箱画面を例外なく表示できる', (WidgetTester tester) async {
    await bootToHome(tester);
    await visitRoutesAndPop(tester, const ['/shared', '/trash']);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→ホーム→特典・クリエイターミッション画面を例外なく表示できる', (WidgetTester tester) async {
    await bootToHome(tester);
    await visitRoutesAndPop(tester, const ['/rewards', '/creator-missions']);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→新規プロジェクト作成→詳細・素材管理・書き出し・自動塗りプリセット・'
      'セーブツリー画面を例外なく表示できる', (WidgetTester tester) async {
    await bootToHome(tester);

    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '新規プロジェクト画面への遷移で例外');

    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモードへの遷移で例外');

    final projectId = tester
        .element(find.byType(Scaffold).first)
        .read<ProjectService>()
        .projects
        .first
        .id;

    await visitRoutesAndPop(tester, [
      '/project/$projectId',
      '/materials/$projectId',
      '/export/$projectId',
      '/autofill-presets',
      '/save-tree/$projectId',
    ], settleDelay: const Duration(milliseconds: 500));
  }, timeout: const Timeout(Duration(seconds: 90)));

  // ここから先は、独立したルートを持たずNavigator.push（MaterialPageRoute）
  // で開く画面（対象UIのタップ操作が別途必要な画面）を巡回する。

  testWidgets('起動→自動塗りプリセット作成→詳細画面（別ルート）を例外なく表示できる', (
    WidgetTester tester,
  ) async {
    await bootToHome(tester);

    // ホーム画面にも同じ+アイコンのFABがあるため、pushではなくgoで
    // スタックごと置き換えて、FAB検索が2件ヒットしないようにする。
    final routerContext = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext).go('/autofill-presets');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    // FABはScaffoldのデフォルトHeroアニメーションの対象になるため、
    // 遷移アニメーションが完全に収まってからタップする必要がある。
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '自動塗りプリセット画面への遷移で例外');

    // FAB→「新規作成」を選び、プリセットを1件作成する。ホーム画面にも
    // 同じ+アイコンのFABが（画面遷移アニメーション中などに）同時に
    // 存在し得るため、AutofillPresetScreen配下のFABに絞って探す。
    final fabFinder = find.descendant(
      of: find.byType(AutofillPresetScreen),
      matching: find.byType(FloatingActionButton),
    );
    expect(fabFinder, findsOneWidget);
    await tester.tap(fabFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '新規作成/読み込み選択シート表示で例外');

    final newPresetOptionFinder = find.text('新規作成');
    expect(newPresetOptionFinder, findsWidgets);
    await tester.tap(newPresetOptionFinder.first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '新規作成ダイアログ表示で例外');

    const presetName = 'スモークテスト用';
    await tester.enterText(find.byType(TextField), presetName);
    await tester.pump(const Duration(milliseconds: 100));
    final createPresetFinder = find.text('作成');
    expect(createPresetFinder, findsWidgets);
    await tester.tap(createPresetFinder.last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'プリセット作成で例外');

    // 一覧に追加されたカードをタップして詳細画面（MaterialPageRoute）を開く。
    final presetCardFinder = find.text(presetName);
    expect(presetCardFinder, findsWidgets);
    await tester.tap(presetCardFinder.first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'プリセット詳細画面への遷移で例外');
    expect(find.byType(Scaffold), findsWidgets);
    await probeAllControls(tester);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→ホーム→設定→ワークスペース設定→PCレイアウト詳細設定画面'
      '（別ルート）を例外なく表示できる', (WidgetTester tester) async {
    await bootToHome(tester);

    final routerContext = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext).push('/settings/workspace');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'ワークスペース設定画面への遷移で例外');

    final pcLayoutButtonFinder = find.byIcon(
      Icons.dashboard_customize_outlined,
    );
    expect(pcLayoutButtonFinder, findsOneWidget);
    await tester.tap(pcLayoutButtonFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'PCレイアウト詳細設定画面への遷移で例外');
    expect(find.byType(Scaffold), findsWidgets);
    await probeAllControls(tester);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動画面→コミュニティ画面→作品詳細→投稿者別作品一覧画面'
      '（別ルート）を例外なく表示できる', (WidgetTester tester) async {
    setPhoneViewSize(tester);
    final providers = await tester.runAsync(buildAppProviders);
    await tester.pumpWidget(
      MultiProvider(providers: providers!, child: const NiarimApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: '起動画面の描画で例外');

    final communityButtonFinder = find.byIcon(Icons.movie_filter_outlined);
    expect(communityButtonFinder, findsOneWidget);
    await tester.tap(communityButtonFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'コミュニティ画面への遷移で例外');

    final card = find.byType(CommunityWorkCard).first;
    final work = tester.widget<CommunityWorkCard>(card).work;
    await openCommunityWorkDetails(tester, card);

    final detail = find.byType(CommunityWorkDetailScreen);
    final detailRoute = ModalRoute.of(tester.element(detail))!;
    final authorAvatar = find.descendant(
      of: detail,
      matching: find.byType(CircleAvatar),
    );
    await tester.ensureVisible(authorAvatar);
    await tester.tap(authorAvatar);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '投稿者別作品一覧画面への遷移で例外');
    final authorScreen = find.byType(CommunityAuthorWorksScreen);
    final authorWorks = tester.widget<CommunityAuthorWorksScreen>(authorScreen);
    expect(authorWorks.authorId, work.authorId);
    expect(authorWorks.authorName, work.authorName);
    final authorRoute = ModalRoute.of(tester.element(authorScreen))!;
    expect(authorRoute, isA<MaterialPageRoute<dynamic>>());
    expect(authorRoute, isNot(same(detailRoute)));
    expect(authorRoute.isCurrent, isTrue);
    expect(detailRoute.isCurrent, isFalse);
    await probeAllControls(tester);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→ホーム→新規プロジェクト画面→キャンバスサイズプリセット管理画面'
      '（別ルート）を例外なく表示できる', (WidgetTester tester) async {
    await bootToHome(tester);

    final routerContext = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '新規プロジェクト画面への遷移で例外');

    final presetManageButtonFinder = find.byIcon(Icons.tune);
    expect(presetManageButtonFinder, findsOneWidget);
    await tester.tap(presetManageButtonFinder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'キャンバスサイズプリセット管理画面への遷移で例外');
    expect(find.byType(Scaffold), findsWidgets);
    await probeAllControls(tester);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→ホーム→作品一覧タブ→フォルダ作成→フォルダ内画面（別ルート）を'
      '例外なく表示できる', (WidgetTester tester) async {
    await bootToHome(tester);

    // フォルダ一覧の表示条件（書き出し済みファイルが1件以上ある）を
    // 満たすため、exportsフォルダへダミーファイルを1件書き込む。実際の
    // 動画データではないため、一覧に表示される際のプレビュー生成は
    // 失敗するが、その失敗はVideoPlayerControllerのcatchErrorで
    // 捕捉される想定（アプリ側の設計）。
    final exportsDir = await tester.runAsync(ExportEngine.exportsDir);
    await tester.runAsync(
      () => File(
        '${exportsDir!.path}/smoke_test_dummy.mp4',
      ).writeAsBytes(const [0]),
    );
    // ExportEngine.listExportedFilesは結果を静的にキャッシュしており、
    // 起動画面のプリフェッチ（他のテストケースも含め、アプリを起動する
    // たびに走る）で既に空リストがキャッシュされている。作品一覧タブは
    // forceRefresh:falseで読むため、ここで明示的に強制更新しておかないと
    // 上で書き込んだダミーファイルが反映されない。
    await tester.runAsync(
      () => ExportEngine.listExportedFiles(forceRefresh: true),
    );

    final worksTabFinder = find.text('作品一覧');
    expect(worksTabFinder, findsWidgets);
    await tester.tap(worksTabFinder.first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    // 書き出し済みファイル一覧の非同期読み込み待ち。
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '作品一覧タブへの切り替えで例外');

    // 1080px幅はPCの並びで、追加は浮かぶボタンではなくタブ段の
    // 「追加」ボタン（homeAddButton）。狭い幅ではフォルダの浮かぶボタン。
    final addFinder = find.byKey(const Key('homeAddButton'));
    final fabFinder = addFinder.evaluate().isNotEmpty
        ? addFinder
        : find.byIcon(Icons.create_new_folder_outlined);
    expect(fabFinder, findsOneWidget);
    await tester.tap(fabFinder);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'フォルダ作成ダイアログ表示で例外');

    const folderName = 'スモークテスト用フォルダ';
    // PCの並びでは検索欄が常設されているので、ダイアログの中の欄を指定する。
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      folderName,
    );
    await tester.pump(const Duration(milliseconds: 100));
    final createFolderFinder = find.text('作成');
    expect(createFolderFinder, findsWidgets);
    await tester.tap(createFolderFinder.last);
    await tester.pump(const Duration(milliseconds: 300));
    // ダイアログの閉じるアニメーションが終わるまで待つ（入力欄の
    // EditableTextがまだ残っていると、find.text()が同じ文字列を持つ
    // 入力欄自体にもマッチしてしまい、意図しない場所をタップしうる）。
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'フォルダ作成で例外');

    final folderTileFinder = find.text(folderName);
    expect(folderTileFinder, findsWidgets);
    await tester.tap(folderTileFinder.first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'フォルダ内画面への遷移で例外');
    expect(find.byType(Scaffold), findsWidgets);
    await probeAllControls(tester);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('起動→保存データ超過状態→保存方式変更（別ルート）を例外なく表示できる', (
    WidgetTester tester,
  ) async {
    await bootToHome(tester);

    final routerContext1 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext1).push('/new-project');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '新規プロジェクト画面への遷移で例外');

    final createFinder = find.text('作成');
    expect(createFinder, findsOneWidget);
    await tester.tap(createFinder);
    await finishInitialSave(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'キャンバスモードへの遷移で例外');

    // 保存データ変更画面（スロット選択）は、ツリー方式（無制限）で保存件数を
    // 増やしたあと、より少ないスロット数の方式へ切り替えた場合にのみ
    // 表示される。切り替え自体はUI操作（品質プリセット→低品質）で行うが、
    // 事前の保存件数の積み上げはサービスを直接呼んで用意する（実際の
    // 保存ボタン連打をUI操作で再現するのは手間が大きいため）。
    final element = tester.element(find.byType(Scaffold).first);
    final performance = element.read<PerformanceService>();
    final saveService = element.read<SaveTreeService>();
    final projectService = element.read<ProjectService>();
    final project = projectService.projects.first;
    final scenes = projectService.scenesOf(project.id);
    final tileManager = projectService.tileManagerOf(project.id);

    performance.setQualityLevel(QualityLevel.high); // ツリー方式（無制限）
    saveService.setTreeMode(true);
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => saveService.saveAsChild(
          projectId: project.id,
          project: project,
          scenes: scenes,
          tileManager: tileManager,
        ),
      );
    }
    expect(tester.takeException(), isNull, reason: '保存データの積み上げで例外');

    // 設定→パフォーマンス設定画面で品質プリセットを「低」（スロット5件）へ
    // 切り替える。保存済み6件 > 5件のため、保存データ変更画面が開く。
    // routerContext1は新規プロジェクト作成でウィジェットツリーが
    // 差し替わり無効化されているため、ここで改めて取得し直す。
    final routerContext2 = tester.element(find.byType(Scaffold).first);
    GoRouter.of(routerContext2).push('/settings/performance');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'パフォーマンス設定画面への遷移で例外');

    final lowQualityFinder = find.text('低品質');
    expect(lowQualityFinder, findsWidgets);
    await tester.tap(lowQualityFinder.first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: '保存データ変更画面への遷移で例外');
    expect(find.byType(Scaffold), findsWidgets);
    await probeAllControls(tester);
  }, timeout: const Timeout(Duration(seconds: 60)));
}
