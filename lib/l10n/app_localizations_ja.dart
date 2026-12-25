// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get brushFoldTriggerDepthRatio => '折り返しが始まるカーブの深さ（ペン幅比）';

  @override
  String get homeTabProjects => 'プロジェクト';

  @override
  String get homeTabShared => '共有';

  @override
  String get homeTabTrash => 'ゴミ箱';

  @override
  String get homeTabWorks => '作品一覧';

  @override
  String get homeTabBookmarked => 'ブックマーク';

  @override
  String get homeBookmarkedEmptyTitle => '表示できるブックマーク作品がありません';

  @override
  String get homeBookmarkedEmptyBody => '作品広場で気に入った公開作品をブックマークすると、ここに表示されます。';

  @override
  String get homeBookmarkedHiddenTitle => 'ブックマークは保存されています';

  @override
  String get homeBookmarkedHiddenBody =>
      '表示フィルターや作品の公開状態により表示できない場合があります。作品広場で表示フィルターを確認できます。';

  @override
  String get homeBookmarkedLoading => 'ブックマークを読み込み中…';

  @override
  String get homeBookmarkedLoadFailed => 'ブックマークを読み込めませんでした';

  @override
  String get homeBookmarkedSignInBody =>
      '保存したブックマークを読み込むには、作品広場でGoogleアカウントを接続してください。';

  @override
  String get homeSearchHint => 'プロジェクト名で検索';

  @override
  String get homeSearchHintWorks => '作品名で検索';

  @override
  String get homeSearchHintShared => '共有ファイル名で検索';

  @override
  String get homeSearchHintTrash => 'ゴミ箱の中を名前で検索';

  @override
  String get homeBackToSplashTooltip => '起動画面に戻る';

  @override
  String get homeFavoritesOnly => 'お気に入り';

  @override
  String get homeAddSheetNewProject => '新規プロジェクト';

  @override
  String get homeAddSheetNewFolder => '新規フォルダ';

  @override
  String get homeSelectionAllSelect => '全選択';

  @override
  String get homeSelectionAllDeselect => '全解除';

  @override
  String homeSelectionCount(int count) {
    return '$count件選択中';
  }

  @override
  String get homeMoveToTrash => 'ゴミ箱へ移動';

  @override
  String homeMoveToTrashConfirm(int count) {
    return '$count件をゴミ箱へ移動しますか？';
  }

  @override
  String get commonMove => '移動';

  @override
  String get homeShareFileDialogTitle => '共有ファイル';

  @override
  String homeSharedFileTooLarge(String size) {
    return '共有ファイルが大きすぎるため開けません。この端末で開けるのは$size以下のファイルです。';
  }

  @override
  String homeSharedFileNoSpace(String size) {
    return '端末の空き容量が足りないため、共有ファイルを開けません。空き容量をあと$size以上増やしてから、もう一度開いてください。';
  }

  @override
  String get homeSharedFileUnreadable =>
      '共有ファイルを開けませんでした。ファイルを保存し直してから開いてください。';

  @override
  String get homeShareFileDialogContent => 'この共有ファイルの作品を「共有」の「受け取ったもの」へ保存しますか？';

  @override
  String homeMissingFontsSnackbar(String names) {
    return '不足フォントがあります。$names';
  }

  @override
  String get homeSharedImportedSnackbar => '「共有」の「受け取ったもの」へ追加しました';

  @override
  String get homeSharedImportedWithAutofillSnackbar =>
      '「共有」の「受け取ったもの」へ追加し、自動塗り設定も取り込みました';

  @override
  String homeSharedImportFailedSnackbar(String error) {
    return '共有ファイルの読み込みに失敗しました: $error';
  }

  @override
  String get homeViewModeLarge => '大';

  @override
  String get homeViewModeMedium => '中';

  @override
  String get homeViewModeSmall => '小';

  @override
  String get homeViewModeDetail => '詳細';

  @override
  String get homeViewLayoutHeading => '表示形式';

  @override
  String get homeViewLayoutTiles => 'タイル';

  @override
  String get homeViewSizeHeading => 'サイズ';

  @override
  String get homeSortFieldName => '名前';

  @override
  String get homeSortFieldUpdated => '更新日時';

  @override
  String get homeSortDirectionAscTooltip => '昇順（タップで降順に切り替え）';

  @override
  String get homeSortDirectionDescTooltip => '降順（タップで昇順に切り替え）';

  @override
  String get homeSharedEmpty => '共有プロジェクトがありません';

  @override
  String homeProjectMeta(int fps, String duration) {
    return '${fps}fps · $duration秒';
  }

  @override
  String get homeTrashLoadingFiles => '書き出した作品と、作成した共有ファイルを読み込み中…';

  @override
  String get homeTrashEmpty => 'ゴミ箱は空です';

  @override
  String homeTrashNoMatchTitle(String query) {
    return 'ゴミ箱に「$query」に一致するものはありません';
  }

  @override
  String get homeTrashNoKindTitle => '選んだ種類のものはゴミ箱にありません';

  @override
  String homeTrashNoKindMatchTitle(String query) {
    return '選んだ種類に「$query」に一致するものはありません';
  }

  @override
  String homeTrashDeletedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString 削除';
  }

  @override
  String get homePermanentDelete => '完全削除';

  @override
  String get homePermanentDeleteConfirmTitle => '完全に削除しますか？';

  @override
  String get homePermanentDeleteConfirmBody => '元に戻すことはできません。';

  @override
  String get homeWorksEmpty => '書き出した作品がありません';

  @override
  String get homeWorksEmptyHint => 'タイムラインから動画やGIFを書き出すと、ここに表示されます。';

  @override
  String get homeWorkFolderEmpty => 'このフォルダには書き出した作品がありません';

  @override
  String get homeSharedFolderEmpty => 'このフォルダには共有プロジェクトがありません';

  @override
  String homeDeleteFolderKeepContents(String name) {
    return '「$name」フォルダを削除します。中の項目は一覧に戻り、項目自体は削除されません。';
  }

  @override
  String get homeShareOpenWith => '共有・写真アプリ等で開く';

  @override
  String get homePreviewFailed => 'プレビューを再生できません';

  @override
  String get homeFirstLaunchMessage => '手描きアニメーションを制作できます';

  @override
  String get homeFirstLaunchStart => 'はじめる';

  @override
  String get homeFirstLaunchSaveFailed =>
      'この案内を見たことを保存できませんでした。もう一度「はじめる」を押してください。';

  @override
  String get settingsScreenTitle => '設定';

  @override
  String get settingsBasicTitle => '基本';

  @override
  String get settingsBasicSubtitle => 'FPS・言語・描画領域';

  @override
  String get settingsBasicSheetTitle => '基本設定';

  @override
  String get settingsDefaultFps => 'デフォルトFPS';

  @override
  String get settingsDefaultFpsSubtitle => '新規プロジェクト作成画面の初期値';

  @override
  String get settingsLanguage => '言語';

  @override
  String get settingsLanguageJapanese => '日本語';

  @override
  String get settingsLanguageEnglish => 'English';

  @override
  String get settingsLanguageChinese => '简体中文';

  @override
  String get settingsLanguageKorean => '한국어';

  @override
  String get settingsLanguageTraditionalChinese => '繁體中文';

  @override
  String get settingsLanguageFrench => 'Français';

  @override
  String get settingsLanguageSpanish => 'Español';

  @override
  String get settingsSearchHint => '設定を検索...';

  @override
  String get settingsPerformanceTitle => 'パフォーマンス';

  @override
  String get settingsPerformanceSubtitle => '品質設定・Undo回数・ゴミ箱・動作の軽さ';

  @override
  String get settingsGestureTitle => 'ジェスチャー';

  @override
  String get settingsGestureSubtitle => '2本指タップ・長押し';

  @override
  String get settingsPenTitle => 'ペン入力';

  @override
  String get settingsPenSubtitle => '筆圧・傾き・ペンボタン';

  @override
  String get settingsWorkspaceTitle => 'ワークスペース';

  @override
  String get settingsWorkspaceSubtitle => 'ツールバー編集・パネル配置';

  @override
  String get settingsBucketTitle => 'バケツ塗り';

  @override
  String get settingsBucketSubtitle => '許容誤差・拡張・線の下まで潜る';

  @override
  String get settingsThemeTitle => 'テーマ・外観';

  @override
  String get settingsThemeSubtitle => 'テーマ配色・文字色・背景色';

  @override
  String get settingsNotificationsSubtitle => 'この端末のプッシュ通知・作品の投稿と公開';

  @override
  String get settingsWatermarkTitle => 'ウォーターマーク';

  @override
  String get settingsWatermarkSubtitle => 'カスタムウォーターマーク';

  @override
  String get settingsTransferTitle => '引き継ぎ';

  @override
  String get settingsTransferSubtitle => '設定・素材・ブラシを他端末へ書き出し/読み込み';

  @override
  String get settingsStorageSubtitle => '使っている容量の内訳・整理・全データの削除';

  @override
  String get settingsFontTitle => 'フォント管理';

  @override
  String get settingsFontSubtitle => 'TTF/OTFの追加・検索・削除';

  @override
  String get settingsNoResults => '該当する設定項目が見つかりません';

  @override
  String get settingsTermsLicense => '利用規約・ライセンス';

  @override
  String get settingsDrawingAreaTitle => '描画領域初期値';

  @override
  String get settingsDrawingAreaHint => '新規プロジェクト作成時の初期値となります。';

  @override
  String get settingsDrawingAreaWiden => '描画領域を広くする';

  @override
  String get settingsDrawingAreaScale => '倍率';

  @override
  String settingsScaleValue(String scale) {
    return '$scale倍';
  }

  @override
  String get commonCancel => 'キャンセル';

  @override
  String get commonReset => 'リセット';

  @override
  String get commonCreate => '作成';

  @override
  String get commonChange => '変更';

  @override
  String get commonDelete => '削除';

  @override
  String get confirmDeleteGenericBody => '本当に削除しますか？この操作は取り消せません。';

  @override
  String confirmDeleteNamedBody(String name) {
    return '「$name」を削除しますか？この操作は取り消せません。';
  }

  @override
  String get commonFavoriteDeleteBlocked =>
      'お気に入り登録中は削除できません。先にお気に入りを解除してください。';

  @override
  String get commonSave => '保存';

  @override
  String commonSavedAsSnackbar(String name) {
    return '「$name」として保存しました';
  }

  @override
  String get commonRestore => '復元';

  @override
  String get commonClose => '閉じる';

  @override
  String get commonRename => '名前変更';

  @override
  String get commonCopy => 'コピー';

  @override
  String get commonCut => '切り取り';

  @override
  String get commonPaste => '貼り付け';

  @override
  String get commonDuplicate => '複製';

  @override
  String commonLabelWithValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get commonOk => 'OK';

  @override
  String get gestureSettingsTitle => 'ジェスチャー設定';

  @override
  String get gestureTwoFingerTap => '2本指タップ';

  @override
  String get gestureThreeFingerTap => '3本指タップ';

  @override
  String get gestureFourOrMoreFingerTap => '4本指以上のタップ';

  @override
  String get gestureTwoFingerSwipe => '2本指スワイプ左右';

  @override
  String get gestureLongPress => '長押し';

  @override
  String get gestureHoldEyedropperSection => '長押しスポイト';

  @override
  String get gestureHoldEyedropperTitle => '長押しでスポイトを起動';

  @override
  String get gestureHoldEyedropperHint =>
      'ペン・消しゴムで描画中、指を動かさず一定時間押し続けると、その場の色を拾って現在色に反映します。';

  @override
  String get gestureHoldEyedropperDurationLabel => '保持時間';

  @override
  String get gestureTouchSection => '指の操作';

  @override
  String get gestureHoldEyedropperNeedsLongPress =>
      '上の「長押し」を「スポイト」にしているときに使えます。';

  @override
  String get gestureHoldEyedropperUseLongPress => '長押しをスポイトにする';

  @override
  String gestureHoldEyedropperSecondsValue(String seconds) {
    return '$seconds秒';
  }

  @override
  String get gestureActionUndo => '取り消し（Undo）';

  @override
  String get gestureActionRedo => 'やり直し（Redo）';

  @override
  String get gestureActionEyedropper => 'スポイト';

  @override
  String get gestureActionPanTool => '手のひらツール';

  @override
  String get gestureActionEraserToggle => '消しゴム切替';

  @override
  String get gestureActionBrushToggle => 'ブラシ切替';

  @override
  String get gestureActionFrameMove => 'フレーム移動';

  @override
  String get gestureActionNextTool => 'ツール早替え';

  @override
  String get gestureActionOnionSkinToggle => 'オニオンスキンON/OFF';

  @override
  String get gestureActionNone => '何もしない';

  @override
  String get homeDrawerAppTagline => '手描きアニメ制作アプリ';

  @override
  String get homeDrawerAutofillPreset => '自動塗り設定';

  @override
  String get homeDrawerSettings => '設定';

  @override
  String get gestureActionNoneShort => 'なし';

  @override
  String get pressureTryDrawHint => 'この設定で試し書きできます（ペンの場合、実際の筆圧が反映されます）';

  @override
  String get pressureTryDrawClear => 'クリア';

  @override
  String get penSettingsStabilizationSection => '手ぶれ補正';

  @override
  String get penSettingsStabilizationStrength => '強さ';

  @override
  String get penSettingsStabilizationHint =>
      'ペン先の細かな揺れをならして、線をなめらかにします。強くするほど揺れは減りますが、線がペン先から少し遅れてついてきます。0にすると補正しません。どのブラシにも同じ強さで効きます。';

  @override
  String get penSettingsTitle => 'ペン入力設定';

  @override
  String get penSettingsPalmRejectionTitle => 'パームリジェクション';

  @override
  String get penSettingsPalmRejectionHint =>
      'ペン使用中の1本指タッチによる誤操作を防ぎます。2本指以上のジェスチャーは引き続き使用できます。';

  @override
  String get penSettingsCurveSection => '筆圧カーブ';

  @override
  String get penSettingsCurveHint => '弱い設定ほど筆圧の立ち上がりが緩やかに、強い設定ほど鋭くなります。';

  @override
  String get penSettingsCurveWeak => '弱';

  @override
  String get penSettingsCurveNormal => '普通';

  @override
  String get penSettingsCurveStrong => '強';

  @override
  String get penSettingsCurveCustom => 'カスタム';

  @override
  String get penSettingsCustomGraphHint =>
      'グラフの空いている場所をタップすると点を追加、点をドラッグで移動、ダブルタップで削除できます（始点・終点は削除できません）。';

  @override
  String get penSettingsGraphAxes => '横軸：ペンの筆圧　縦軸：線の太さ・濃さへの反映';

  @override
  String get penSettingsResetCurveButton => 'デフォルトにリセット';

  @override
  String get penSettingsPerBrushNote =>
      '※ 筆圧の「サイズ／不透明度に反映」設定はブラシごとの個別設定です（ブラシ設定パネルで変更）。';

  @override
  String get penSettingsButtonSection => 'ペンボタン設定';

  @override
  String get penSettingsButton1 => 'ボタン1';

  @override
  String get penSettingsButton2 => 'ボタン2';

  @override
  String get bucketSettingsTitle => 'バケツ塗り設定';

  @override
  String get bucketSettingsToleranceSection => '色の許容誤差';

  @override
  String get bucketSettingsToleranceHint =>
      'タップした位置の色からどこまでの色差を同じ領域とみなすかを調整します。値が大きいほど、色の境目がぼんやりしていても塗りが広がりやすくなります。';

  @override
  String get bucketSettingsExpandSection => '拡張';

  @override
  String get bucketSettingsExpandHint =>
      '塗った領域を境界の外側へ指定px分だけ広げ、線画とのわずかな隙間（塗り残し）をカバーします。';

  @override
  String get bucketSettingsUnderLineTitle => '線の下まで潜る';

  @override
  String get bucketSettingsUnderLineHint =>
      '拡張分を線画の上から塗りつぶさず、線の見た目を保ったまま背後へ塗り色を回り込ませます。線のアンチエイリアス部分に隙間が出にくくなります。';

  @override
  String get bucketSettingsUnderLineDisabledHint => '「拡張」が0pxの場合は効果がありません。';

  @override
  String fontCatalogSearchHint(int count) {
    return 'フォント名で検索...（全$count書体）';
  }

  @override
  String get fontCatalogCategories => 'フォントの分類';

  @override
  String get fontCatalogAll => 'すべて';

  @override
  String get fontCatalogNoResults => '該当するフォントが見つかりません';

  @override
  String get rulerPanelTitle => '定規';

  @override
  String get rulerTypeLine => '直線定規';

  @override
  String get rulerTypeEllipse => '楕円定規';

  @override
  String get rulerTypeRadial => '集中線定規';

  @override
  String get rulerTypeOnePoint => '1点透視';

  @override
  String get rulerTypeTwoPoint => '2点透視';

  @override
  String get rulerTypeThreePoint => '3点透視';

  @override
  String get rulerTypeFisheye => '魚眼パース';

  @override
  String get rulerTypeCurve => '曲線定規';

  @override
  String get rulerTypeRotational => '回転対称定規';

  @override
  String get rulerTypeRadialMirror => '放射対称定規';

  @override
  String get rulerTypeMirror => '線対称定規';

  @override
  String get rulerSnap => '定規に吸着';

  @override
  String get rulerDivisions => '分割数';

  @override
  String get compositionGuideTitle => '構図ガイド';

  @override
  String get compositionGuideGoldenSpiral => '黄金螺旋';

  @override
  String get compositionGuidePhiGrid => '黄金比グリッド';

  @override
  String get compositionGuideGoldenTriangles => '黄金三角形';

  @override
  String get compositionGuideRuleOfThirds => '三分割法';

  @override
  String get compositionGuideDiagonalMethod => '対角線構図';

  @override
  String get compositionGuideDynamicSymmetry => 'ダイナミックシンメトリー';

  @override
  String get compositionGuideRotate90 => '90°回転';

  @override
  String get compositionGuideFlipHorizontal => '左右反転';

  @override
  String get compositionGuideHintLocked => '黄金比を固定。移動・回転・比率を保ったサイズ変更ができます。';

  @override
  String get compositionGuideHintFree => '縦横比は自由。四隅を別々に動かして形を調整できます。';

  @override
  String get transferScreenTitle => '引き継ぎ（.niatra）';

  @override
  String get transferInstructionHint => '他の端末へ引き継ぐ項目を選択してください。';

  @override
  String get transferItemSettings => '設定';

  @override
  String get transferItemMaterials => '素材';

  @override
  String get transferItemBrush => 'ブラシ';

  @override
  String get transferItemPresets => '自動塗り設定';

  @override
  String get transferItemTheme => 'テーマ';

  @override
  String get transferItemPalette => 'パレット（カラーピッカー・ドット絵専用）';

  @override
  String get transferProjectsSectionTitle => '制作中のプロジェクト（任意）';

  @override
  String get transferProjectsHint =>
      '必要なプロジェクトだけ選んで引き継ぎ内容に含められます。選択したプロジェクトは素材・フォントも含めて丸ごと引き継がれます。';

  @override
  String get transferProjectsEmpty => 'プロジェクトがありません。';

  @override
  String get transferImport => '読み込み';

  @override
  String get transferExport => '書き出し';

  @override
  String get transferExportSuccessSnackbar => '.niatraファイルを書き出しました';

  @override
  String get transferImportSuccessSnackbar => '.niatraファイルを読み込みました';

  @override
  String transferImportAddedCopiesSnackbar(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '.niatraファイルを読み込みました。この端末の内容と違った$count件は、この端末の方をそのまま残し、読み込んだ方を「$name」などの名前で足しました',
      one:
          '.niatraファイルを読み込みました。この端末の内容と違った1件は、この端末の方をそのまま残し、読み込んだ方を「$name」として足しました',
    );
    return '$_temp0';
  }

  @override
  String transferImportShortcutsNotAddedSnackbar(
    int count,
    String name,
    String combo,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '読み込んだショートカット「$name」（$combo）など$count件は、この端末で同じキーを別の操作に使っているため足していません。使うときは、ショートカット設定から別のキーで追加してください',
      one:
          '読み込んだショートカット「$name」（$combo）は、この端末で同じキーを別の操作に使っているため足していません。使うときは、ショートカット設定から別のキーで追加してください',
    );
    return '$_temp0';
  }

  @override
  String get folderManagementTitle => 'フォルダ管理';

  @override
  String get folderManagementCreateNew => '新規作成';

  @override
  String get folderManagementEmpty => 'フォルダはまだありません';

  @override
  String get folderCreateFailed => 'フォルダを作成できませんでした。もう一度お試しください。';

  @override
  String get folderChangesSaveFailed => 'フォルダの変更を保存できませんでした。もう一度お試しください。';

  @override
  String get folderChangesPartiallySaved =>
      '一部の変更だけが保存されました。一覧を確認して、もう一度お試しください。';

  @override
  String get folderNameLabel => 'フォルダ名';

  @override
  String get folderMoveToTitle => 'フォルダへ移動';

  @override
  String folderMoveSheetSemanticsLabel(String name) {
    return '「$name」をフォルダへ移動';
  }

  @override
  String folderColorOptionSemanticsLabel(String code) {
    return 'フォルダ色 $code';
  }

  @override
  String colorPickerCurrentColorSemanticsLabel(String code) {
    return '選んでいる色 $code';
  }

  @override
  String get folderNone => 'フォルダなし';

  @override
  String folderMovedIntoSnackbar(String folder) {
    return '「$folder」へ移動しました';
  }

  @override
  String get folderMovedOutSnackbar => 'フォルダの外へ移動しました';

  @override
  String creativeFolderDeleteBody(String name) {
    return '「$name」を削除しますか？中の素材は「フォルダなし」に移動します。';
  }

  @override
  String get creativeAssetNameLabel => '名前';

  @override
  String creativeAssetNameEmptyHint(String defaultName) {
    return '空のまま作成すると「$defaultName」になります';
  }

  @override
  String get commonAdd => '追加';

  @override
  String get commonSearch => '検索';

  @override
  String get autofillPresetSelectionTitle => '使用する自動塗り設定';

  @override
  String get autofillPresetSelectionHint =>
      'このプロジェクトで使う自動塗り設定だけを選ぶと、パーツ割り当て時に一覧が見やすくなります。';

  @override
  String autofillPresetSelectionPartCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countパーツ',
    );
    return '$_temp0';
  }

  @override
  String get autofillPresetSelectionButton => '使用する自動塗り設定を選択';

  @override
  String autofillPresetSelectionCountLabel(int count) {
    return '自動塗り設定：$count件を使用';
  }

  @override
  String get commonEdit => '編集';

  @override
  String get commonFavoriteToggle => 'お気に入り登録/解除';

  @override
  String get commonIncrease => '増やす';

  @override
  String get commonDecrease => '減らす';

  @override
  String get commonPlay => '再生';

  @override
  String get commonPause => '一時停止';

  @override
  String get fontCatalogDownloadTooltip => 'フォントをダウンロード';

  @override
  String get timelineBackToCanvasTooltip => '保存してキャンバスに戻る';

  @override
  String get timelineBackToProjectListTooltip => 'プロジェクト一覧に戻る';

  @override
  String get timelineBackToProjectListSaveButton => '保存して戻る';

  @override
  String get timelineSkipToStart => '先頭フレームへ';

  @override
  String get timelineStepBack => '1フレーム戻る';

  @override
  String get timelineStepForward => '1フレーム進む';

  @override
  String get timelineSkipToEnd => '最終フレームへ';

  @override
  String get timelineLoopOnTooltip => 'ループ再生：ON（タップでOFFに）';

  @override
  String get timelineLoopOffTooltip => 'ループ再生：OFF（タップでONに）';

  @override
  String get quickToolPanelTitle => '早替えツール設定';

  @override
  String get quickToolBrushUnavailable => 'ブラシが見つかりません';

  @override
  String get quickToolEmpty => '登録されたツールがありません';

  @override
  String get quickToolAddCurrentBrush => '現在のブラシを追加';

  @override
  String get quickToolEraser => '消しゴム';

  @override
  String get quickToolEyedropper => 'スポイト';

  @override
  String get quickToolBucket => 'バケツ';

  @override
  String quickToolSizeDialogTitle(String brushName) {
    return '$brushNameのサイズ';
  }

  @override
  String get settingsShortcutTitle => 'ショートカット設定';

  @override
  String get settingsShortcutSubtitle => 'キーボード・左手デバイスにツールや操作を割り当て';

  @override
  String get shortcutSettingsTitle => 'ショートカット設定';

  @override
  String get shortcutSettingsHint =>
      'キーボードや左手デバイスのキーに、ツール（ブラシ・太さまで指定可）やUndo/Redoなどの操作を割り当てられます。キャンバス・タイムラインの両方で使えます。';

  @override
  String get shortcutEmpty => '登録されたショートカットがありません';

  @override
  String get shortcutResetButton => '既定のショートカットに戻す';

  @override
  String get shortcutResetConfirmTitle => '既定のショートカットに戻しますか？';

  @override
  String get shortcutResetConfirmBody =>
      '追加したショートカットは消え、変更・削除したショートカットは最初の割り当てに戻ります。';

  @override
  String get shortcutResetConfirmAction => '戻す';

  @override
  String get shortcutResetDone => '既定のショートカットに戻しました。';

  @override
  String get shortcutCaptureTitle => 'キーを押してください';

  @override
  String get shortcutCaptureHint =>
      '設定したいキーの組み合わせを押してください（Ctrl・Shift・Altなどの修飾キーも同時に押せます）。Escで取り消します。';

  @override
  String shortcutChooseActionTitle(String combo) {
    return '$combo に何を割り当てますか？';
  }

  @override
  String get shortcutActionTypeTool => 'ツール選択';

  @override
  String get shortcutActionTypeCommand => '主要操作';

  @override
  String get shortcutCommandUndo => '取り消し（Undo）';

  @override
  String get shortcutCommandRedo => 'やり直し（Redo）';

  @override
  String get shortcutCommandToggleLayerPanel => 'レイヤーパネル切替（キャンバス）';

  @override
  String get shortcutCommandPlayPause => '再生／一時停止（タイムライン）';

  @override
  String get shortcutCommandPreviousFrame => '1フレーム戻る（タイムライン）';

  @override
  String get shortcutCommandNextFrame => '1フレーム進む（タイムライン）';

  @override
  String get shortcutCommandSelectAll => '全選択';

  @override
  String get shortcutCommandCopy => 'コピー';

  @override
  String get shortcutCommandCut => '切り取り';

  @override
  String get shortcutCommandPaste => '貼り付け';

  @override
  String get shortcutConflictTitle => 'すでに割り当てられています';

  @override
  String shortcutBindingName(String key, String action) {
    return '$key：$action';
  }

  @override
  String shortcutConflictBody(String combo, String existingLabel) {
    return '$combo には既に「$existingLabel」が割り当てられています。上書きしますか？';
  }

  @override
  String get shortcutConflictOverwrite => '上書き';

  @override
  String get materialListTitle => '素材管理';

  @override
  String materialRemoveUnused(int count) {
    return '未使用素材を削除 ($count)';
  }

  @override
  String get materialEmptyTitle => '素材がありません';

  @override
  String get materialEmptyHint => 'タイムラインから画像・動画・音声を追加すると\nここに一覧表示されます';

  @override
  String get materialUsedLabel => '使用中';

  @override
  String get materialUnusedLabel => '未使用';

  @override
  String get materialMissingLabel => '不足';

  @override
  String get materialDeleteTooltipUsed => '使用中のため削除できません';

  @override
  String get materialRemoveOneConfirmTitle => '素材を削除しますか？';

  @override
  String get materialRemoveUnusedConfirmTitle => '未使用素材を一括削除しますか？';

  @override
  String get materialRemoveUnusedConfirmBody =>
      'プロジェクト内のどこからも参照されていない素材をまとめて削除します。この操作は元に戻せません。';

  @override
  String materialRemovedSnackbar(int count) {
    return '$count件の未使用素材を削除しました';
  }

  @override
  String get watermarkEmptyTitle => '登録されたウォーターマークがありません';

  @override
  String get watermarkEmptyHint => '右下の＋から画像または文字を登録してください';

  @override
  String get watermarkAddFromImage => '画像から追加';

  @override
  String get watermarkAddText => '文字を入力';

  @override
  String get watermarkImageImportFailed => '画像を読み込めません。画像を選び直してください。';

  @override
  String get watermarkAddedSnackbar => 'ウォーターマークを登録しました';

  @override
  String get watermarkTextDialogTitle => '文字ウォーターマークを追加';

  @override
  String get watermarkTextFieldLabel => '表示する文字';

  @override
  String get watermarkTextColorLabel => '文字色';

  @override
  String get watermarkTextColorTapHint => 'タップして色を選択';

  @override
  String get watermarkDropShadowLabel => 'ドロップシャドウ';

  @override
  String get watermarkShadowColorLabel => '影の色';

  @override
  String get watermarkShadowOffsetXLabel => '影の位置X';

  @override
  String get watermarkShadowOffsetYLabel => '影の位置Y';

  @override
  String get watermarkShadowBlurLabel => '影のぼかし';

  @override
  String get watermarkOutlineLabel => '縁取り';

  @override
  String get watermarkOutlineColorLabel => '縁の色';

  @override
  String get watermarkOutlineWidthLabel => '縁の太さ';

  @override
  String get premiumActiveLabel => 'プレミアム有効';

  @override
  String get premiumVsTitle => '無料版 vs プレミアム';

  @override
  String get premiumHeroTitle => '尺は最大2時間。エンドマークも消せます。';

  @override
  String get premiumHeroHighlightDuration => '尺は最大2時間';

  @override
  String get premiumHeroHighlightWatermark => '公式エンドマークの表示切り替え';

  @override
  String get premiumHeroHighlightGrading => 'トーンカーブ／\nレベル補正';

  @override
  String get premiumPlanSectionTitle => 'プラン';

  @override
  String get premiumCheckoutPending => 'Google Playで購入手続き中です。';

  @override
  String get premiumCheckoutStartFailed =>
      'Google Playの購入画面を開けませんでした。もう一度プランを選んでください。';

  @override
  String get premiumErrorSignInRequired =>
      '購入するには、Googleアカウントでのログインと、購入を確認するサーバーへの接続が必要です。';

  @override
  String get premiumErrorStoreUnavailable =>
      'Google Playに接続できません。通信状態を確かめて、もう一度お試しください。';

  @override
  String get premiumErrorProductUnavailable =>
      'プランの情報を取得できませんでした。しばらくしてからもう一度お試しください。';

  @override
  String get premiumErrorVerifierUnavailable =>
      '購入を確認するサーバーに接続できないため、購入を始められません。しばらくしてからもう一度お試しください。';

  @override
  String get premiumErrorNotConfirmed =>
      '購入をサーバーで確認できませんでした。「購入を復元」から確認し直してください。';

  @override
  String get premiumErrorNoValidPurchase => 'Google Playで有効な購入を確認できませんでした。';

  @override
  String get premiumErrorVerificationFailed =>
      '購入の確認に失敗しました。「購入を復元」から確認し直してください。';

  @override
  String get premiumErrorPurchaseFailed => '購入を完了できませんでした。もう一度お試しください。';

  @override
  String get premiumRestoreFailed => '購入を復元できませんでした。もう一度お試しください。';

  @override
  String get premiumStoreUnavailable =>
      'ストアから購入情報を取得できませんでした。通信を確認して再試行してください。';

  @override
  String get premiumYearlyTitle => '年額プラン';

  @override
  String get premiumYearlyPrice => '¥5,500/年';

  @override
  String get premiumYearlyOriginalPrice => '¥6,600';

  @override
  String get premiumMonthlyTitle => '月額プラン';

  @override
  String premiumYearlyPerMonth(String price) {
    return '1か月あたり$price';
  }

  @override
  String premiumYearlySaving(String price) {
    return '月額プランの12か月分より$priceお得';
  }

  @override
  String get premiumRestorePurchases => '購入を復元';

  @override
  String get premiumManageSubscription => 'Google Playで定期購入を管理';

  @override
  String get premiumManageSubscriptionFailed =>
      'Google Playの定期購入のページを開けませんでした。';

  @override
  String get premiumCheckoutStartFailedMicrosoft =>
      'Microsoft Storeの購入画面を開けませんでした。もう一度プランを選んでください。';

  @override
  String get desktopOAuthBrowserSuccess => 'NIARIMへのログインが完了しました。このタブは閉じて大丈夫です。';

  @override
  String get desktopOAuthBrowserFailure =>
      'NIARIMへのログインは完了しませんでした。このタブは閉じて大丈夫です。';

  @override
  String get premiumManageSubscriptionMicrosoft => 'Microsoftアカウントで定期購入を管理';

  @override
  String get premiumManageSubscriptionFailedMicrosoft =>
      'Microsoftアカウントの定期購入のページを開けませんでした。';

  @override
  String get premiumAutoRenewNoteMicrosoft =>
      '月額・年額プランは、解約しない限り自動で更新されます。解約はMicrosoftアカウントの「サービスとサブスクリプション」からいつでもできます。';

  @override
  String get premiumCancelSubscription => '定期購入を解約';

  @override
  String get premiumCancelDialogTitle => '定期購入を解約しますか？';

  @override
  String premiumCancelDialogBody(String date) {
    return '解約すると自動更新が止まり、次回から請求されません。プレミアムは$dateまで今までどおり使えます。支払い済みの期間分の返金はありません。';
  }

  @override
  String get premiumCancelDialogConfirm => '解約する';

  @override
  String get premiumCancelDialogBack => '戻る';

  @override
  String get premiumCancelCompleted => '解約しました。利用期限まではプレミアムを使えます。';

  @override
  String get premiumErrorCancelFailed => '解約できませんでした。しばらくしてからもう一度お試しください。';

  @override
  String get premiumRestoreNothingFound =>
      'このGoogleアカウントで復元できる購入は見つかりませんでした。購入したときのGoogleアカウントでログインしているか確かめてください。';

  @override
  String get premiumRestoreSignInRequired =>
      '購入を復元するには、購入したときのGoogleアカウントでログインしてください。';

  @override
  String get premiumRestoredSnackbar => '購入を復元しました。プレミアムが有効です。';

  @override
  String get premiumComparisonFeature => '機能';

  @override
  String get premiumComparisonFree => '無料';

  @override
  String get premiumFeatureDrawing => 'アニメ制作・描画機能';

  @override
  String get premiumFeatureTimeline => 'タイムライン';

  @override
  String get premiumFeatureExport => '動画書き出し';

  @override
  String get premiumDurationExportNote =>
      '90秒を超える作品の全編書き出しにはプレミアムまたは最大尺の特典が必要です。先頭の90秒を書き出すこともできます。';

  @override
  String get premiumFeatureMaxDuration => '作成・延長できる尺';

  @override
  String get premiumFeatureEndLogo => '公式エンドマーク';

  @override
  String get premiumFeatureMakingEndLogo => 'メイキング動画の公式エンドマーク';

  @override
  String get premiumFeatureGifCornerLogo => 'GIFの隅のNIARIMロゴ';

  @override
  String get premiumFeatureWatermark => '自分のウォーターマークを追加・編集';

  @override
  String get premiumFeatureToneCurve => 'トーンカーブ';

  @override
  String get premiumFeatureLevelCorrection => 'レベル補正';

  @override
  String get premiumFeatureAds => '広告';

  @override
  String get premiumFeatureCommunityUpload => '作品広場への投稿数/日';

  @override
  String get premiumValueYes => 'あり';

  @override
  String get premiumValueNo => 'なし';

  @override
  String get premiumValueRemovable => '削除可';

  @override
  String get premiumValueDuration2Hours => '2時間';

  @override
  String get premiumValueDuration90Sec => '90秒';

  @override
  String get premiumValueUploadFree => '1本';

  @override
  String get premiumValueUploadPremium => '3本';

  @override
  String get premiumPlanRecommendedBadge => 'おすすめ';

  @override
  String get premiumMonthlyPrice => '¥550/月';

  @override
  String get toolbarItemPen => 'ペン';

  @override
  String get toolbarItemEraser => '消しゴム';

  @override
  String get toolbarItemBucket => 'バケツ';

  @override
  String get toolbarItemEyedropper => 'スポイト';

  @override
  String get toolbarItemFinger => '指';

  @override
  String get toolbarItemPan => '手のひら';

  @override
  String get toolbarItemSelect => '選択';

  @override
  String get toolbarItemText => 'テキスト';

  @override
  String get toolbarItemShape => '図形';

  @override
  String get toolbarItemColor => '色';

  @override
  String get workspaceScreenTitle => 'ワークスペース設定';

  @override
  String get workspaceToolbarEditSection => 'ツールバー編集';

  @override
  String get workspaceToolbarEditHint => '表示するツールをチェックボックスで選択し、ドラッグで並び替えできます。';

  @override
  String get workspaceToolbarPcOnlyHint => '横画面の時のみツールバーに表示されます';

  @override
  String get workspaceToolbarPanDisabledHint => 'スマホモードでは使用できません';

  @override
  String get workspaceResetToolbarDefault => 'デフォルトに戻す';

  @override
  String get workspacePanelLayoutSection => 'パネル配置';

  @override
  String get workspaceLeftHandedMode => '左利きモード';

  @override
  String get workspaceLeftHandedSubtitlePc => 'パネルの左右を入れ替えて配置';

  @override
  String get workspaceLeftHandedSubtitleMobile => 'PC/DeXモードでのみ設定できます';

  @override
  String get workspacePcModeSection => 'PCモード（DeX）';

  @override
  String get workspacePcModeHint =>
      '横画面でマウス・ペン・トラックパッドが接続されているときは、パネルを常時表示するプロ向けの画面構成に自動で切り替わります。手動で固定したい場合はここで指定してください。幅600px未満の画面では、PCモードに固定していてもスマホモードの画面構成になります。';

  @override
  String get workspacePcModeAuto => '自動（横画面+マウス・ペン・トラックパッド接続時・推奨）';

  @override
  String get workspacePcModeAlwaysPc => '常にPCモード';

  @override
  String get workspacePcModeAlwaysMobile => '常にスマホモード';

  @override
  String get workspaceSaveSection => 'ワークスペース保存';

  @override
  String get workspaceSaveHint =>
      '左利きモード・PCモード・ツールバー・ツール早替え設定を名前を付けて保存し、後から呼び出せます。';

  @override
  String get workspaceLoadButton => 'ワークスペースを読み込み';

  @override
  String workspaceLoadConfirmBody(String name) {
    return '「$name」を読み込むと、現在のワークスペース設定が置き換わります。先に現在の設定を保存できます。';
  }

  @override
  String get workspaceEmptyToolbar => '表示するツールがありません';

  @override
  String get workspaceSaveDialogTitle => 'ワークスペースを保存';

  @override
  String get workspaceSaveDialogLabel => '名前（例：アニメ用・線画用）';

  @override
  String get workspaceLoadRightHanded => '右利き';

  @override
  String get workspaceLoadLeftHanded => '左利き';

  @override
  String get helpScreenTitle => 'ヘルプ';

  @override
  String get helpSearchHint => '検索...';

  @override
  String helpSearchResultCount(int count) {
    return '検索結果 $count件';
  }

  @override
  String get helpNoResults => '該当する項目が見つかりません';

  @override
  String get helpCategoryTool => 'ツール';

  @override
  String get helpCategoryLayer => 'レイヤー';

  @override
  String get helpCategoryAnimation => 'アニメーション';

  @override
  String get helpCategoryDrawing => '描画';

  @override
  String get helpCategoryBrush => 'ブラシ';

  @override
  String get helpCategoryPenInput => 'ペン入力';

  @override
  String get helpCategorySave => '保存';

  @override
  String get helpCategoryProjectManagement => 'プロジェクト管理';

  @override
  String get helpCategoryExport => '書き出し';

  @override
  String get helpCategoryPremium => 'プレミアム';

  @override
  String get helpCategorySettings => '設定';

  @override
  String get helpCategoryCommunity => 'コミュニティ';

  @override
  String get helpPenToolTitle => 'ペンツール';

  @override
  String get helpPenToolDesc =>
      'キャンバスに線を描くための基本ツールです。長押し（または上スワイプ）でブラシ・トーン・スタンプ・投げ縄塗りのサブツールを切り替えられます。ブラシの種類はブラシパネル、太さ・不透明度はスライダー、色はカラーピッカーで変えます（ダブルタップは簡易説明の表示）。板タブ・液晶タブレットの筆圧・傾きに対応しており、設定画面の「ペン入力」から筆圧カーブを調整すると筆圧の伝わり方（弱い力でどれだけ太さ・不透明度が変化するか）を細かくカスタマイズできます。';

  @override
  String get helpEraserToolTitle => '消しゴムツール';

  @override
  String get helpEraserToolDesc =>
      'ペンツールと対になる、描いた内容を消すためのツールです。ブラシと同様に太さ・不透明度を調整でき、フェードやストローク減衰などのブラシ設定も共通で反映されます。レイヤーの透明部分を「描き足す」のではなく既存の描画を「消す」処理を行うため、下のレイヤーが透けて見えるようになります。';

  @override
  String get helpBucketToolTitle => 'バケツツール';

  @override
  String get helpBucketToolDesc =>
      '囲まれた領域を一括で塗りつぶすツールです。線画で囲まれた範囲内をタップすると、その範囲全体が選択中の色（またはトーン）で塗られます。線画に隙間があると意図しない範囲まで塗り広がってしまうことがあるため、線画がきちんと閉じているか確認してから使うのがコツです。設定でベタ塗り／トーン塗りを切り替えられます。 詳細設定（許容誤差・拡張px・線の下まで潜る・途切れた線をつないで塗る）は設定画面の「バケツ塗り」から調整できます。';

  @override
  String get helpLassoFillTitle => '投げ縄塗り';

  @override
  String get helpLassoFillDesc =>
      '囲みたい範囲を指でなぞって多角形の範囲を作り、その内側をまとめて塗るツールです。バケツツールと違い、線画が閉じていない部分があっても自分で囲む範囲を指定できるため、複雑な形や線が途切れている部分の塗りに向いています。「囲って塗る」をオンにすると、囲んだ範囲の中にある線で閉じた領域を、いくつあってもバケツ塗りと同じように一括で塗ります（投げ縄と絵の間の余白は塗りません）。「囲って塗る」では、「線画と塗りの隙間を埋める」で線とみなす濃さを調整でき、「途切れた線をつないで塗る」で途切れた線をつないでから塗れます。';

  @override
  String get helpEyedropperToolTitle => 'スポイトツール';

  @override
  String get helpEyedropperToolDesc =>
      'タップした位置の色を拾って、描画色として選択するツールです。画面に実際に表示されている全レイヤーを合成した見た目の色を拾うため、複数レイヤーが重なっている部分でも「見た目通りの色」を正確に取得できます。';

  @override
  String get helpSelectToolTitle => '選択ツール';

  @override
  String get helpSelectToolDesc =>
      'キャンバスの一部分を範囲選択し、選択した範囲だけを移動・回転・拡大縮小できるツールです。長押しすると「矩形選択」「投げ縄選択（自由な形で囲む）」「自動選択（マジックワンド、似た色の範囲を自動でまとめて選択）」の3種類から選択方法を選べます。選択中は選択範囲を示す枠線がキャンバス上に表示され、選択を解除するまで全フレーム・全レイヤーで同じ範囲が固定表示されます。投げ縄選択では「線に吸着」をオンにすると、バケツ塗りと同じように線画で区切られた領域を見て、囲みの内側に大部分が入っている領域だけを選択します。選択範囲の縁は線画の外側の縁にぴったり沿い、領域を囲む線と内側にある線も一緒に選択されます（輪郭から外へ伸びている線は輪郭の所で切れます）。色を塗った面もバケツ塗りと同じく色ごとの領域として扱うので、塗りと線のあるレイヤーでも絵の形どおりに選択できます。「線画の隙間許容」で指定した幅までの線の途切れは、つながっているものとして扱います。囲みの中に線画が無いときは、囲んだ形のまま選択します。線画は選択の参照先（「作業レイヤーのみ」／「表示レイヤーすべて」）から探します。';

  @override
  String get helpFingerToolTitle => '指ツール（歪みツール）';

  @override
  String get helpFingerToolDesc =>
      '指でなぞった方向にピクセルを押し流すように歪ませる、液体絵の具を指でこすったような効果を作るツールです。細かい修正よりも、既に描いた線を有機的に歪ませて表情をつけたい時に使います。';

  @override
  String get helpShapeToolTitle => '図形ツール';

  @override
  String get helpShapeToolDesc =>
      '直線・四角形・円といった正確な図形をドラッグで描くためのツールです。始点から終点までドラッグするとその場でプレビューされ、指を離すと確定します。フリーハンドでは描きにくい直線や正円が必要な時に便利です。';

  @override
  String get helpTextToolTitle => 'テキストツール';

  @override
  String get helpTextToolDesc =>
      'キャンバス上に文字を配置するツールです。フォント・サイズ・色・縦書き/横書きを選べます。縦書きでは半角英数字の自動回転・縦中横（数字を横向きのまま並べる表記）・ルビ（ふりがな）にも対応しています。配置したテキストは書き出し時にもピクセルとして焼き込まれます。置いた文字はテキストツールで押すと編集でき、つかんで動かすと移動できます。新しい文字は最後に確定した文字と同じ書式で始まります。 テキストツールで使えるフォントを追加・検索・削除できる画面です。初期同梱フォント以外の追加フリーフォントは、初期インストール容量を抑えるためここからオンデマンドでダウンロードする方式になっています。';

  @override
  String get helpQuickToolTitle => '早替えツール';

  @override
  String get helpQuickToolDesc =>
      'よく使うブラシ・ツールの組み合わせをあらかじめ登録しておき、ボタン一つで順番に切り替えられる機能です。キャンバス上の「ツール早替え」ボタン（円形の矢印）を長押しまたは上スワイプすると、登録・並べ替え・削除ができる管理ポップアップが開きます。ドラッグで並び順を変更できます。';

  @override
  String get helpLayerTitle => 'レイヤー';

  @override
  String get helpLayerDesc =>
      '1枚のキャンバスを複数の透明な「層」に分けて描画できる仕組みです。線画・色塗り・背景などを別々のレイヤーに分けて描くことで、後から色だけをやり直したり、線画を消さずに背景を差し替えたりできます。画面上では上に重なっているレイヤーほど手前に表示されます。各レイヤー行のアイコンからワンタップで削除・下のレイヤーとの結合ができ、レイヤーパネル上部のアイコンから表示中の全レイヤーを一括結合することもできます。';

  @override
  String get helpClearDrawingTitle => '絵の全消し（フレーム・レイヤー）';

  @override
  String get helpClearDrawingDesc =>
      '描いた絵をまとめて消す機能です。「このフレームの絵を全消し」は、PC版では画面上部の反転ボタンの隣、スマホ版では編集メニューから使えます。そのフレーム自身の描画レイヤーの絵がすべて消えます。非表示のレイヤーも対象ですが、ロック中のレイヤー、共通レイヤー、文字、素材は残ります。レイヤーごとの「描画内容をクリア」は、PC版ではレイヤーウィンドウ上部のボタン、スマホ版ではレイヤーのメニューから使えます。選択範囲があるときはその中だけが消え、共通レイヤーでは表示されるすべてのフレームで消え、素材レイヤーではその1フレームだけ素材がなくなって前後はそのまま表示されます。どちらも実行前に確認が表示され、取り消しで元に戻せます。';

  @override
  String get helpBlendModeTitle => 'ブレンドモード';

  @override
  String get helpBlendModeDesc =>
      'レイヤーの合成方法を変更する機能です。トーンやカラー効果をレイヤーとして重ねる時によく使われます。\n通常：そのまま重ねます。\n乗算：下のレイヤーと掛け合わせて暗くします。影・陰影づけの定番です。\nスクリーン：明るさを足し合わせて明るくします。光の表現に向きます。\nオーバーレイ：暗い部分はより暗く、明るい部分はより明るくしてコントラストを強めます。\n加算・発光：色を単純に足し合わせます。光の効果線などに向きます。\n減算：色を差し引き、暗く沈んだ効果になります。\n比較（暗）：上下のレイヤーで暗い方の色を採用します。\n比較（明）：上下のレイヤーで明るい方の色を採用します。\n焼き込みカラー：下の色を暗く沈めながら濃く発色させます。\n覆い焼きカラー：下の色を明るく飛ばしながら発色させます。\nハードライト：オーバーレイより強くコントラストが付きます。\nソフトライト：オーバーレイより穏やかにコントラストが付きます。柔らかい陰影に向きます。\n差の絶対値：上下の色の差を表示します。色のズレ確認などに使えます。\n色相・彩度・カラー・輝度：それぞれ色相・彩度・色味・明るさだけを下のレイヤーへ反映します。\n焼き込み（リニア）：上下の色を足してから基準値を引き、強く暗くします。\n覆い焼き（リニア）：上下の色を線形に加算して明るくします。加算・発光とは別のブレンドモードで、レイヤーが半透明のときは加算・発光の方が明るくなります。\nビビッドライト：上の色に応じて焼き込みと覆い焼きを切り替え、強いコントラストを作ります。\nリニアライト：上の色を基準に明るさを線形に増減します。\nピンライト：上の色に応じて暗い側または明るい側へ置き換えます。\nハードミックス：ビビッドライトの結果を二値化し、原色的な強い色分離を作ります。\n除外：差の絶対値より穏やかな反転・差分効果です。\n除算：下の色を上の色で割り、明るい補正や色差の強調に使えます。\nブレンドモードの選択一覧では、各モードの横に、赤・黄・青・白・黒を暗い色から明るい色の上へ重ねた見本が出ます（見本の下の方は半透明で重ねた見え方です）。';

  @override
  String get helpClippingTitle => 'クリッピング';

  @override
  String get helpClippingDesc =>
      '同じフォルダの中で下にある、クリッピングしていない一番近い描画レイヤーの不透明なピクセルの範囲内にだけ表示されるようにする機能です。例えば下塗りレイヤーの上に影レイヤーを作ってクリッピングを有効にすると、影は下塗りのはみ出さない範囲にだけ付きます。線画レイヤーの上に色塗りレイヤーを置いてクリッピングすると、色は線そのものの上だけに付くので、はみ出し防止には下塗りを下に置いてください。クリッピングしたレイヤーが続く場合は、まとめてその下のレイヤーにそろいます。';

  @override
  String get helpCommonLayerTitle => '共通レイヤー';

  @override
  String get helpCommonLayerDesc =>
      '通常のレイヤーは1フレームごとに独立していますが、共通レイヤーは複数のフレーム・シーンで同じ内容を共有するレイヤーです。背景などフレームが変わっても動かさない要素を、フレームごとに描き直す手間なく一度描くだけで済ませられます。タイムライン上では専用のトラックとして表示されます。 通常レイヤーを共通レイヤー（複数フレームに同じ内容を表示し続けるレイヤー）へ変換できる機能です。表示中のレイヤーを複製して1枚に統合してから共通化することもできます。背景など毎フレーム同じ内容を使い回したい場合に、描き直す手間を省けます。';

  @override
  String get helpAutoFillTitle => '自動塗り';

  @override
  String get helpAutoFillDesc =>
      '「自動塗り設定」（パーツごとの色・トーンの組み合わせ）に沿って、線で囲んだ範囲をアプリが自動で塗る機能です。同じキャラクターを何度も描く手描きアニメーションで、色塗りの手間を大きく減らせます。\nパーツ（肌・髪・影など）ごとに「自動塗り用線画レイヤー」を1枚ずつ追加し、レイヤーの三点メニューの「パーツ設定」でパーツを割り当てます。このレイヤーには塗りたい範囲を途切れのない線で囲むだけで、色を塗る必要はありません。線が途切れている範囲は、パーツの「途切れた線をつないで塗る」をオンにしない限り塗られません。自動塗りを実行すると、囲まれた範囲がパーツの色で塗られます。塗りは線画レイヤーのすぐ下にできる「自動塗りレイヤー」に入ります。\nタイムライン画面の三点メニューから「自動塗り実行」を選ぶと、実行する範囲を「現在のフレームのみ」「シーン単位」「全フレーム」「フレーム範囲を指定」から選べます。「フレーム範囲を指定」では現在のシーンの開始フレームと終了フレームを数字で入力します。番号はタイムラインの表示と同じで、前回指定した範囲は作品ごとに覚えています。選んだ範囲にあるすべての自動塗り用線画レイヤーで、更新マークの有無にかかわらず、まとめて自動塗りが実行されます。自動塗り設定でパーツの色を変えた後にもう一度実行すると、その範囲の塗りと線画がすべて新しい設定の色になります。1枚のレイヤーだけで実行するときは、レイヤーパネルでそのレイヤーの三点メニューから「自動塗り実行」を選びます。線画を描き直したときやパーツの色を変えたときは、タイムラインとレイヤーパネルに更新マークが表示され、自動塗りの再実行が必要なことを知らせます。\n自動塗り設定の各パーツには線画の色をどう扱うかの設定（指定色・塗り色と同じ・色トレス）があります。自動塗りを実行するたびに、線画はこの設定の色に塗り替えられます。色トレス（線画馴染ませ）を選ぶと、線画の色を塗り色に合わせてHSLシフトし、線が浮かずに馴染んだ仕上がりになります。\n設定が増えてくると、パーツを割り当てるときの一覧が長くなって選びにくくなります。プロジェクト設定（またはレイヤーパネルのパーツ割り当てダイアログ）から、このプロジェクトで使う設定だけに絞り込んでおくと、一覧がすっきりして選びやすくなります。\n「線画と塗りの隙間を埋める」を大きくすると、線の薄いふちの下まで塗り、縁取りや塗り色と同じ線画色のときに見える線画と塗りの間の隙間が小さくなります。\nパーツの「途切れた線をつないで塗る」をオンにすると、線の始点と終点が離れているときや、線の端がほかの線の少し手前で止まっているときも、線の端をその向きと曲がり具合のまま延ばし、ぶつかる所までつないでから塗ります。途切れた円は円のまま、2本の直線は角のまま閉じます。延ばしてもぶつからないときは、すき間をまっすぐつなぎます。つなぐ線は描いた線と同じ太さです。離れた所にある別の線どうしはつなぎません。つなぐのは塗る範囲を決めるときだけで、線画は変わりません。\n線画を描く人と色を決める人で、作業を分けることもできます。線画を描く人はパーツごとの自動塗り用線画レイヤーに範囲を描き、「自動塗り設定を含める」を選んでプロジェクトを共有します。色を決める人は受け取った作品の自動塗り設定でパーツの色を決めて自動塗りを実行し、同じように共有して返します。受け取った設定と同じ設定がすでにあり、内容が違うときは、「上書きして更新」か「別の設定として追加」を選べます。「上書きして更新」を選ぶとパーツの割り当てはそのままで、次の自動塗りから受け取った色で塗られます。内容が同じなら、何も聞かずにそのまま使います。そのため、何度やり取りしてもパーツを割り当て直す必要はありません。.niafillファイルで自動塗り設定だけを読み込むときも、同じように選べます。\n「まとめて塗り分け」では、パーツごとに線画レイヤーを分けて閉じなくても、普通に描いた線画のまま塗り分けできます。自動塗り実行で「まとめて塗り分け」を選び、髪・肌・服などパーツの内側を短くなぞると、線画全体を境目にして各パーツを塗ります。毛束やしわの線で分かれた場所も同じパーツとして塗り、小さな線の隙間はつないで判断します。境目の線そのものが描かれていない場所だけ「見えない境目」を引いて区切れます（完成画像には出ません）。次のフレームへはパーツの割り当てを引き継ぎ、怪しいフレームは要確認として知らせます。そのフレームで種を足して実行し直すと、前後へ修正が伝わります。\n自動塗り設定では、背景が透明な参考用の線画を読み込んでパーツの場所をタップすると、パーツ名と色を設定できます。タップした場所はそのパーツの色で塗られ、線でつながったパーツ名が画像の横に出ます。\n「まとめて塗り分け」の境目には、自動塗り用線画レイヤーがあるフレームでは非表示のものも含めて全部合わせた線画を使い、ないフレームでは表示中の通常レイヤーの線画を使います。塗らない場所は「背景」としてなぞって指定できます。種を置いた基準フレームのないシーンのフレームは塗れずに飛ばされるので、そのシーンでも一度種を置いて実行してください。';

  @override
  String get helpOnionSkinTitle => 'オニオンスキン';

  @override
  String get helpOnionSkinDesc =>
      '現在編集中のフレームの前後のフレームを半透明で重ねて表示し、動きの繋がりを確認しながら描けるようにする機能です。表示する枚数（前後何枚まで）はパフォーマンス設定で、色・透明度はオニオンスキンのパネルで調整できます。';

  @override
  String get helpRulerTitle => '定規';

  @override
  String get helpRulerDesc =>
      '直線・円・楕円・パース定規（消失点を使った透視図法用の定規）など、フリーハンドでは描きにくい正確な線を補助するための機能です。配置した定規に沿ってペン先が自動でスナップするため、定規なしでは難しい奥行きのある構図も描きやすくなります。定規はハンドルを操作して移動・回転・サイズ変更ができます。魚眼パースは、レンズの縁の円の中で横・縦の線が弧を描き、奥行きの線が中心へ集まる5点の曲線透視です。描き始めた向きに合う線に沿って描け、ハンドルで中心の移動・半径（円の右の丸）・傾き（円の上の丸）を変えられます。 線対称・放射対称・回転対称定規は描いた線を複製し、曲線定規は線を沿わせます。 直線定規は定規から離れた位置でも角度に沿った平行線が引け、楕円定規は同じ中心で違う大きさの楕円が引けます。 集中線定規では、中心へ集まる集中線を引けます。';

  @override
  String get helpFadeTitle => 'フェード';

  @override
  String get helpFadeDesc =>
      '線の始点と終点に向かって色を透けさせるブラシ機能です。不透明度は始点から設定した距離までに開始値から100%へ、終点までの設定した距離で100%から終了値へなめらかに変わり、その間はブラシの不透明度のまま描きます。始点だけ・終点だけ、または非対称にも設定できます。線の太さは変わりません（太さを細くするのは入り抜きです）。縁取りペンにはフェードはありません。';

  @override
  String get helpTaperTitle => '入り抜き';

  @override
  String get helpTaperDesc =>
      '線の始点と終点に向かって太さを細くするブラシ機能です。太さは始点から設定した距離までに入りの値から100%へ、終点までの設定した距離で100%から抜きの値へなめらかに変わり、その間はブラシの太さのまま描きます。色と不透明度は変わりません。筆圧のないマウスでも、入りと抜きの細い線を描けます。筆圧で太さが変わるブラシではその太さをさらに細くし、縁取りペンでは縁取りを含む全体の形を細くします。';

  @override
  String get helpStrokeDecayTitle => 'ストローク減衰';

  @override
  String get helpStrokeDecayDesc =>
      'フェードと似ていますが、こちらは「インクが減っていく」ような表現に近く、描き続けるほど色が薄くなったりかすれたりする効果です。筆やマーカーで描き続けた時のインク切れのような質感を再現します。';

  @override
  String get helpColorMixingTitle => '混色';

  @override
  String get helpColorMixingDesc =>
      'ブラシで塗る際、同じレイヤーの中でブラシの直下にすでにある色と、これから塗ろうとしている選択色を混ぜ合わせながら描画する機能です。下のレイヤーの色とは混ざりません。ブラシ設定の「混色モード」で、混ぜずに塗る「デジタル」、絵の具のように混ざり拾った色を引きずって伸ばす「油彩風混色」、選んだ色の絵の具を重ねて塗る「水彩風混色」を選べます。水彩風混色では、水分量によって透け具合、下の色とのなじみ方、にじみ方が変わります。';

  @override
  String get helpPressureCurveTitle => '筆圧カーブ';

  @override
  String get helpPressureCurveDesc =>
      'ペン入力設定にある機能で、実際の筆圧の強さと、ブラシの太さ・不透明度への反映のされ方の関係をグラフで自由に調整できます。弱い筆圧でも太く出したい人、逆に強く押さないと太くならないようにしたい人など、手癖に合わせて描き心地を細かくカスタマイズできます。設定変更後はその場で試し書きしながら確認できます。';

  @override
  String get helpTimelineTitle => 'タイムライン';

  @override
  String get helpTimelineDesc =>
      'アニメーションの時間軸を管理する画面です。フレーム（静止画1コマ）を並べてパラパラ漫画のように再生することでアニメーションになります。テキスト・画像・動画・音声の素材トラック、共通レイヤートラック、カメラキーフレームも同じタイムライン上で管理します。テキスト・画像・動画とフレームのイラストの前後関係は「重なり順」で、シーン全体、または指定したフレームの範囲ごとに並べ替えられます。項目を長押しして複数選択し、まとめて動かすこともできます。';

  @override
  String get helpPlaybackTitle => '作品の再生';

  @override
  String get helpPlaybackDesc =>
      '描いたアニメーションの動きはタイムラインで再生して確かめます。キャンバスの右上にあるタイムラインのボタンでタイムラインを開き、プレビューの再生ボタンを押すと再生が始まり、もう一度押すと一時停止します。プロジェクト詳細画面のプレビューにも再生ボタンがあります。\n動画やGIFとして保存・共有するときは「書き出し」を使います。';

  @override
  String get helpSceneTitle => 'シーン';

  @override
  String get helpSceneDesc =>
      '1つのプロジェクト（1本の動画）の中を、場面（カット）ごとに分割して管理する機能です。フォルダがプロジェクト単位の整理なのに対し、シーンは1本の動画の中の場面転換を表現するために使います。タイムラインのシーンタブでは、シーンの追加・複製・削除・名前変更・並び替えができます。複数選択モードにすると複数シーンをまとめて移動・複製・削除することも可能です。';

  @override
  String get helpCameraKeyframeTitle => 'カメラキーフレーム';

  @override
  String get helpCameraKeyframeDesc =>
      'タイムライン上の特定の位置にカメラの位置・拡大率・回転を記録しておく機能です。キーフレーム間は自動で滑らかに補間されるため、パン（横移動）やズームイン・ズームアウトのようなカメラワークを簡単に付けられます。';

  @override
  String get helpEffectFilterTitle => '演出フィルター';

  @override
  String get helpEffectFilterDesc =>
      'シーンやフレームに適用できる映像効果（ぼかし・色調補正・フェードイン・アウト・ドット絵等）です。手描きの絵そのものを変えずに、演出として画面全体の見た目を調整したい時に使います。描画フィルターのうち、トーンカーブ（プリセットと強さ）・レベル補正・シャープ・アンシャープマスク・周辺減光（色・範囲・濃さ）・水彩境界・モニター風も、複数のフレームへ同じ効果を一度にかけられるよう演出フィルターに入っています。モニター風の「ちらつき」では、明るい帯が画面をゆっくり流れ、明るさがわずかに揺れます（同じフレームはいつも同じ見え方です）。ドット絵は配色方式（色を指定しない・色を指定する・色数を指定する・パレットから選ぶ）も選べます。色を限るときは、1色では元の色から遠い所を、使える色のうち2〜3色を規則正しく並べて（ディザリング）元の色に近づけます。輪郭の所は混ぜずにくっきり保ちます。色数を指定すると、絵の多くを占める色から選ばれます。ディザリングはスイッチでオン・オフでき、オフにすると最も近い1色で塗ります。 演出フィルターは複数重ねて適用でき、その適用順はタイムライン上での並び順に従います。フィルター一覧をドラッグで並び替えると、実際に画面へ反映される順序も変わります。 フィルムの粒状感のようなノイズをフレームごとに変化させながら適用する演出フィルターです。強度・量（ノイズが乗る密度）・粒の大きさをスライダーで調整できます。同じフレームに戻ると同じ粒状になるため、スクラブ中にちらつかず、再生すると粒が動いて見えます。 画面に降る雨を表現する演出フィルターです。降り方（本数）・速さ・粒の大きさ・風向きの角度をスライダーで調整できます。各雨粒はフレームが進むごとに一定の速度で降り続けるため、自然な雨の動きになります。 動くノイズは種類（フィルムの粒・砂嵐・カラーノイズ・古いフィルム・グリッチ）を選べます。ほかに、形を変えながら流れる霧、奥行きを持って舞い落ちる雪・花びら・紙吹雪、浮かび上がってまたたく光の粒、絵をゆらゆら揺らす陽炎もあります。どれもフレームの番号で動きが決まるので、同じフレームはいつも同じ見え方です。 カスタム散らしでは、好きな画像を選んで、密度・速さ・向き・ランダム度・明滅・ゆらぎ・大きさ・回転・出現範囲・寿命・重力・風・色の変化などを決めて散らせます。設定は名前を付けて保存したり、共有カードで渡したりできます。 移動をオフにするとその場でゆらぎや明滅だけが働きます。適用するときに名前を付けて保存すると、演出フィルターの一覧に並んで次から選べます。 各項目はオン・オフでき、オフでも値は残ります。保存したカスタム散らしは一覧のメニューから複製・編集・名前の変更・削除ができます。色調調整の彩度・明度・コントラスト・輝度はいずれも-100〜100で、輝度は白黒にしたときの明るさ（輝度）を調整します。黒は黒のまま、色相を保って明るく／暗くでき、鮮やかな色は白へ寄せながら輝度を上げます。 フェードイン・フェードアウト、色調調整、二値化、質感変更、墨溜まり、VHSノイズも演出フィルターとして選べます。セピアやモノクローム単体の項目は、演出フィルターの追加一覧にはありません。';

  @override
  String get helpEndCardTitle => 'エンドマーク';

  @override
  String get helpEndCardDesc =>
      'NIARIMのエンドマークは、MP4・WebM・AVIの本編末尾に付く5秒のロゴで、メイキング動画にも付きます。GIFにはエンドマークの代わりに、隅へ小さくNIARIMのアイコンとアプリ名が入ります。エンドマーク特典が有効な間は、作品ごとに表示を切り替えられます。期限後も作品の設定は保存されます。';

  @override
  String get helpAutoSaveTitle => '自動保存';

  @override
  String get helpAutoSaveDesc =>
      '編集中の内容を自動で記録し、最大3件残します。作品ファイルが壊れている場合は、読み込める最新の自動保存から自動で復旧します。保存データの一覧では、自動保存と手動保存（セーブスロット・セーブツリー）を切り替えて、読み込むデータを選べます。';

  @override
  String get saveDataManualTab => '手動保存';

  @override
  String get saveDataAutosavesEmpty => 'この作品の自動保存はまだありません。';

  @override
  String projectAutosaveRecovered(String time) {
    return '作品ファイルが壊れていたか見つからなかったため、最新の自動保存（$time）から復元しました。別の保存データを選んで読み込むこともできます。';
  }

  @override
  String get projectAutosaveRecoveredTitle => '作品ファイルを読み込めませんでした';

  @override
  String get projectAutosaveRecoveredContinue => 'この内容で続ける';

  @override
  String get autosaveRecoveryChooseData => '読み込むデータを選ぶ';

  @override
  String get helpSaveSlotTitle => 'セーブスロット';

  @override
  String get helpSaveSlotDesc =>
      '決まった数の保存枠（スロット）に、自分で保存先を選びながら保存する方式です。スロット数は設定（低品質5件・中品質10件）で決まります。上書きしたい枠を毎回自分で選ぶため、「このタイミングの状態は残しておきたい」という管理がしやすい方式です。';

  @override
  String get helpSaveTreeTitle => 'セーブツリー';

  @override
  String get helpSaveTreeDesc =>
      '保存するたびに新しい保存地点が作られ、過去の保存地点から分岐して別の履歴を作れる（枝分かれする）保存方式です。件数の上限がなく、「あの時のバージョンに戻ってから別の展開を試したい」といった使い方に向いています。画面には保存地点が下から上へ伸びる樹形図として表示されます。';

  @override
  String get helpFolderTitle => 'フォルダ';

  @override
  String get helpFolderDesc =>
      'プロジェクト（作品）をグループ化して整理する機能です。複数階層に対応しているので、同じ作品の複数話数やシリーズ物をまとめて管理する使い方もできます（例：「作品名」フォルダの中に「第1話」「第2話」…とプロジェクトを並べる）。1つの動画の中で場面を分けて作りたい場合は、フォルダではなくタイムライン画面のシーンタブにある「シーン」機能をご利用ください。';

  @override
  String get helpTrashTitle => 'ゴミ箱';

  @override
  String get helpTrashDesc =>
      '削除したプロジェクトが一時的に移動する場所です。完全に削除するまではここから元に戻せます。設定で自動削除までの日数（OFF/30日/60日/90日）を指定できます。';

  @override
  String get helpShareTitle => '共有（.niashare）';

  @override
  String get helpShareDesc =>
      'プロジェクトを他の人（または自分の他の端末）へ渡すための共有専用ファイル形式です。受け取った側がこのファイルを開くと、複製されて自分のプロジェクト一覧に追加されます。共有元の.niashare自体は変更されません。作品で自動塗り設定を使っているときは、作成時に「自動塗り設定を含める」を選ぶと、設定も一緒に渡せます。';

  @override
  String get helpTransferTitle => '引き継ぎ（.niatra）';

  @override
  String get helpTransferDesc =>
      '設定・素材・ブラシ・自動塗り設定・テーマ・パレット（カラーピッカー・ドット絵専用）など、アプリ全体の環境を別の端末へまとめて引き継ぐための機能です。引き継ぐ項目はチェックボックスで個別に選べるほか、制作中のプロジェクトも任意で選んで含められます（選択したプロジェクトは素材・フォントも含めて丸ごと引き継がれます）。個別のプロジェクトだけを渡したい場合は「共有（.niashare）」も使えます。';

  @override
  String get helpVideoExportTitle => '動画書き出し（MP4・WebM・GIF・AVI）';

  @override
  String get helpVideoExportDesc =>
      'MP4・WebM・GIF・AVIで書き出せます。無料版で尺を伸ばせるのは90秒までです。90秒を超える作品の全編書き出しにはプレミアムまたは最大尺の特典が必要です。先頭の90秒を書き出すこともできます。 書き出しFPSを変えても作品の再生時間を維持します。書き出す前に本編の長さとエンドマークの有無を確認できます。タイムラインの音声と動画素材の音は、MP4・WebM・AVIに入ります（GIFは音なし）。';

  @override
  String get helpTransparentWebmTitle => '透過WebM';

  @override
  String get helpCommunityTitle => '作品広場';

  @override
  String get helpCommunityDesc =>
      'アニメ・イラスト作品をYouTube動画としてコミュニティに投稿し、他のユーザーの作品を閲覧できる機能です。「新着」「ランキング」「フォロー中」「検索」「ブックマーク」の5つのタブで一覧を切り替えられます。「検索」タブでは作品タイトルまたは投稿者名で検索できるほか、タグ検索モードに切り替えるとタグから作品を絞り込めます。タグは投稿者以外のユーザーも自由に追加・削除できます（投稿者がロックしたタグは投稿者本人にしか外せません）。作品詳細画面でタグを押し、「このタグで探す」を選ぶと、同じタグの作品を探せます。\n作品カードをタップするとドラッグ・リサイズできるフローティングプレビューウィンドウが開き、他の画面を操作しながら視聴を続けられます。「詳細へ」ボタンで作品の詳細画面（投稿者・投稿日・タグ編集・ブックマーク・おすすめなど）を開けます。作者名の横の「フォロー」ボタンでフォローすると、「フォロー中」タブでその作者の投稿だけを新着順にまとめて追いかけられます。フォロー中のユーザー、フォロワー、ブックマークした作品の一覧は、本人だけが閲覧できます。他のユーザーにはフォロー数とフォロワー数だけを表示します。フォロー、ブックマークまたはおすすめを行っても、相手にその操作を知らせる個別通知は送信されません。他者の作品（自分の投稿を除く）は「おすすめ」ボタンでおすすめでき、フォロー中の作者が誰かの作品をおすすめすると、その作品も「投稿日時」と「おすすめ日時」のうちより新しい方を基準に「フォロー中」タブへ混ざって表示されます（カードに「○○さんがおすすめしました」と表示）。ブックマークした作品は作品広場の「ブックマーク」タブにまとめて表示されるほか、自分の作者ページの「ブックマーク」タブでも確認できます。投稿や投稿者を通報できます。ミュートは自分の表示だけに、ブロックはログイン中の双方の表示に反映します。タブの下の切り替えで「縦画面」を選んで作品をタップすると、その作品から「縦画面モード」で再生し、上へスクロールすると前の作品、下へスクロールすると次の作品に移ります。\n投稿できる本数には1日あたりの上限があり、無料会員は1日1本、プレミアム会員は1日3本までです。一覧の上の「表示フィルター」では「AI画像・AI動画使用」の作品を非表示にできます。画面右上の「非表示設定」（斜線の入った目のアイコン）では、作品タイトルだけを対象にする非表示ワードと、作品広場で作品に設定されたタグだけを対象にする非表示タグを「新規追加」から1件ずつ登録し、ペンで編集、ゴミ箱で削除できます。カンマや#は不要です。これらのフィルターは新着・ランキング・フォロー中（おすすめを含む）・縦画面モード・投稿者ページ・作品詳細・ブックマークに適用されます。「AI画像・AI動画使用」は投稿時に投稿者が申告するもので、投稿後に変更できるのも投稿者本人だけです（「自分の投稿」または作品詳細画面から変更できます）。YouTubeで動画を削除・非公開にした作品は、作品広場にも表示されなくなります（通常1日以内）。非公開にした動画をYouTubeで公開・限定公開に戻すと、作品広場にも再び表示されます。動画を削除した作品は数日のうちに作品広場からも削除され、元に戻せません。投稿者は自分の作品ごとにタグのNGワードを登録でき、その語を含むタグは誰も付けられなくなります（作品の設定画面から登録・削除できます）。';

  @override
  String get helpRankingPeriodTitle => 'ランキングの集計期間';

  @override
  String get helpRankingPeriodDesc =>
      'ランキングは、その期間に新しく付いたブックマーク数またはおすすめ数で順位が決まります。デイリーは日本時間の0時から24時、週間は月曜0時から日曜24時、月間は1日0時から月末24時、年間は1月1日0時から12月31日24時までです。期間中はブックマークやおすすめが付くたびに順位が入れ替わり、期間が終わった時点の順位で確定します。ミッションの判定も、この確定した順位で行います。累計は全期間の合計です。ブックマーク数とおすすめ数のどちらも、デイリー・週間・月間・年間・累計で切り替えられます。';

  @override
  String get helpGrievanceOfficerTitle => '苦情担当者（Grievance Officer）';

  @override
  String get helpGrievanceOfficerDesc =>
      '作品広場の投稿・コメントなどに関する苦情は、アプリ内の通報機能、または苦情担当者 Mizuki Nakura（名倉瑞月）宛てに support@miranima-studio.com へメールでお知らせください。対象の作品名またはURLと、苦情の理由を書いてください。受付から24時間以内に受付確認を行い、7日以内に対応結果をお知らせします。';

  @override
  String get helpWatermarkEntryTitle => 'ウォーターマーク';

  @override
  String get helpWatermarkEntryDesc =>
      '画像や文字で自分の署名やロゴを作品に追加できます。追加や再編集にはウォーターマーク特典が必要です。配置済みのウォーターマークは期限後も書き出せます。';

  @override
  String get helpPremiumEntryTitle => 'プレミアム';

  @override
  String get helpPremiumEntryDesc =>
      'プレミアムはAndroid版（Google Play）で月額550円・年額5,500円（税込）です。Windows版では現在プレミアムの購入は提供していません。Android版で購入したプレミアムは、同じGoogleアカウントでログインしたWindows版でも使えます。最大尺の特典が有効な間は、最大2時間まで制作・書き出しできます。期限後でも作品は残り、色補正などを反映した先頭90秒を書き出せます。エンドマークは書き出し開始時の特典で決まります。無料版ではMP4・WebM・AVIの末尾に5秒のエンドマークが付き、GIFの隅に小さくNIARIMのアイコンとアプリ名が入ります。';

  @override
  String get helpPremiumExpiryTitle => '特典の期限が切れたら';

  @override
  String get helpPremiumExpiryDesc =>
      '90秒を超える作品を全編書き出すには、プレミアムまたは最大尺の特典が必要です。期限後でも先頭90秒を書き出せます。作品データは保存されたままです。 フレームの新規追加・複製は90秒までです。編集履歴が残っていれば、取り消し・やり直しで削除したフレームを復元できます。エンドマーク特典の期限後に新しく書き出すMP4・WebM・AVIには、末尾にNIARIMロゴが5秒付きます。GIFと書き出し済みのファイルには影響しません。書き出し開始時の条件が最後まで適用されます。配置済みのウォーターマーク、適用済みの色補正、自動操作の結果は残ります。保存した自動操作をもう一度実行するには、有効な特典が必要です。';

  @override
  String get helpOpalRewardsTitle => 'オパール・特典';

  @override
  String get helpOpalRewardsDesc =>
      'ミッションの達成や広告の視聴でオパールを貯め、特典と交換できます。「オパール・特典」を開きます。残高を見たりオパールを獲得したりするには、Googleアカウントでのログインが必要です。プレミアム会員もオパールを貯められます。\n「ミッション」タブでは達成したミッションを「受け取る」または「まとめて受け取る」で受け取ります。「累計ログインボーナス」では毎日のオパールと、累計ログイン日数に応じたボーナスを受け取れます。「ウィークリー・マンスリーミッション」は週・月にログインした日数で達成し、「作品広場の滞在ミッション」は作品広場を開いている時間を日本時間で集計します（再生や操作は必要ありません）。ほかに、作品の投稿、ブックマーク、おすすめ、フォロワー、ブックマークランキングのミッションがあります。\n「広告を見てオパールGET」タブではリワード広告を見てオパールを貯められます。再生できる回数は広告の在庫などによって変わります。「特典交換」タブでは特典と期間を選ぶと必要なオパールの合計が表示され、「オパールと引き換え」で交換できます。「コンプリートパック（プレミアム会員と同内容）」も選べます。交換の前に「重複・有効期限を確認」で、特典の重なりと有効期限を確かめられます。オパールの出入りは残高の欄の「取引履歴」で見られます。\n「広告を見てオパールGET」と「特典交換」のタブの残高の欄では、「残高を更新」で残高を読み直せます。「クーポンコードを入力」からクーポンコードを入力すると、オパールを受け取れます（大文字と小文字、空白、ハイフンは区別しません）。「プレゼントボックス」では運営からのプレゼントを受け取れます。\n「スマホ×Windows連携ミッション」では、スマホ版とWindows版の両方で同じアカウントにログインすると、1回だけオパールを受け取れます。Windows版にはリワード広告のタブはありませんが、ミッションと特典交換は同じように使えます。';

  @override
  String get helpPerformanceSettingsTitle => 'パフォーマンス設定';

  @override
  String get helpPerformanceSettingsDesc =>
      '端末の性能に応じて、低品質・中品質・高品質のプリセットから選ぶか、各項目を個別に設定（カスタム）できます。保存方式・動作の軽さ・オニオンスキン・傾き検知に加えて、Undo回数やゴミ箱の自動削除などアプリの容量・動作の重さに影響する設定もここにまとまっています。';

  @override
  String get helpMaterialClipTitle => '素材クリップ（テキスト・画像・動画・音声）';

  @override
  String get helpMaterialClipDesc =>
      'タイムラインのテキスト・画像・動画・音声トラックに配置したクリップです。クリップ本体を長押しドラッグすると左右へ表示開始位置を、上下へ置く列を移動でき、左右端のハンドルをドラッグすると使用範囲（長さ）を変更できます。素材は追加するたび一番下の列に置かれます。列の名前の左のハンドルを上下へ引くと列同士を入れ替えられ、名前の右のペンで列の名前を変えられます。テキスト・画像・動画のクリップをタップすると、プレビューの下に編集パネルが開きます。文字の内容・フォント・色・縁取り、位置・拡大縮小・X軸／Y軸／Z軸回転・不透明度（プレビュー上のドラッグでも動かせます。キーフレームを追加すると動きになります）、マスク（四角・楕円・ぼかし・反転）、置く列を変えられ、複製・削除もここから行えます。音声クリップは詳細シートで音量・フェードを調整します。';

  @override
  String get helpGestureSettingsTitle => 'ジェスチャー設定';

  @override
  String get helpGestureSettingsDesc =>
      '2本指タップ・3本指タップ・2本指スワイプ・長押しに、Undo/Redo・フレーム移動・スポイトなどの操作を割り当てられる設定です。ペンボタン（対応スタイラス使用時）にも別途操作を割り当てられます。メニューを開かずに、よく使う操作をすぐ呼び出したい場合に便利です。 4本指以上のタップにも割り当てられます。長押しをスポイトにしているときは、描画中に指を止めたまま長押ししてその場の色を拾う「長押しスポイト」も使えます。';

  @override
  String get helpBucketDetailSettingsTitle => 'バケツ塗り詳細設定';

  @override
  String get helpBucketDetailSettingsDesc =>
      '設定画面の「バケツ塗り」から、許容誤差（クリックした位置の色からどこまでの色差を同一領域とみなすか）・拡張px（塗った範囲を境界の外側へ広げて線画との隙間を埋める量）・線の下まで潜る（拡張分を線画の上から上書きせず、線の見た目を保ったまま背後へ塗り色を合成する）を調整できます。「途切れた線をつないで塗る」をオンにすると、線の始点と終点が離れているときや、線の端がほかの線の少し手前で止まっているときも、線の端をその向きと曲がり具合のまま延ばして、すき間をつないでから塗ります。線画に細かい隙間がある場合や、塗り残しが気になる場合に調整すると仕上がりが安定します。';

  @override
  String get helpStampToolTitle => 'スタンプツール';

  @override
  String get helpStampToolDesc =>
      'キャンバスに登録済み画像をブラシのように配置するツールです。集中線や背景パターン、小物などを毎回描き直さず再利用できます。ドット絵モードでは、ドット絵フィルターと同じ処理で透明境界を硬く保ちながらピクセル化・減色します。モザイクは別のエフェクトで、スタンプのドット絵モードには使用しません。スタンプパネルでは配置するスタンプの回転角度とサイズも調整できます。';

  @override
  String get helpToneFillTitle => 'トーン塗り';

  @override
  String get helpToneFillDesc =>
      'バケツツールの設定でベタ塗りからトーン塗りへ切り替えると、選択した網点・ライン柄などのトーンパターンで塗りつぶせます。ドット絵モード専用の市松模様・格子柄トーンも用意されており、ドット絵の質感を活かした塗りができます。フリルやニット、タイツなど、手描きでは手間のかかる細かい柄も簡単に描けます。オリジナルのトーンを自作して追加したり、ほかの人と共有したりすることも可能です。 トーン一覧では網点・ライン・布柄・ピクセル柄をまとめて表示します。ピクセルディザの名前には目の細かさ、マス目の大きさ、濃度を表示します。';

  @override
  String get helpPixelModeTitle => 'ドット絵モード';

  @override
  String get helpPixelModeDesc =>
      'ブラシ・フォント・スタンプのそれぞれに用意されている設定で、ONにするとアンチエイリアスを取り除き、くっきりとしたドット絵風の輪郭で描画されます。あえて古いゲームのような質感を出したい時や、低解像度感を演出したい時に使います。配色方式は「色を指定しない」「色を指定する」「色数を指定する」「パレットから選ぶ」の4種類から選べ、ドット絵専用パレットを使った配色もできます。';

  @override
  String get helpHomeScreenTitle => 'ホーム画面';

  @override
  String get helpHomeScreenDesc =>
      'アプリを起動して最初に表示される画面で、プロジェクト・作品一覧・共有・ゴミ箱の各タブを切り替えて閲覧できます。検索からプロジェクト名で絞り込み検索もできます。プロジェクトタブでは新規プロジェクト作成とフォルダ作成を選べます。';

  @override
  String get helpNewProjectTitle => '新規プロジェクト作成';

  @override
  String get helpNewProjectDesc =>
      'キャンバスサイズ・fps・長さ（秒数。あとからタイムラインでのフレーム増減にも連動）・描画領域（書き出し範囲より広く描いておける設定）・使用する自動塗り設定などをまとめて指定してからプロジェクトを作成します。';

  @override
  String get helpThemeSettingsTitle => 'テーマ設定';

  @override
  String get helpThemeSettingsDesc =>
      '組み込みテーマ28種類のプリセットからアプリ全体の配色を選べます。プリセットの色は固定ではなく、カラーカスタマイズで7つの基本色（差し色・文字・ボタン文字・パネル背景・メニュー背景・更新マーク・警告）をカラーピッカーで自由に変えて組み合わせられます。「色の詳細設定」では差し色の文字・メニュー文字・選択中の色・選択中の文字も個別に指定できます。変えた色は今のテーマとして保存したり、ファイルで渡したりもできます。見出し・項目名用フォントと説明文用フォントが分かれており、視認性を保ちながら着せ替えを楽しめます。';

  @override
  String get helpWorkspaceSettingsTitle => 'ワークスペース設定';

  @override
  String get helpWorkspaceSettingsDesc =>
      '左利きモード（ドッキングパネルを左右反転）、手のひらツールの表示条件などをまとめて設定できる画面です。Android版ではPC/DeXモードの手動切替もここにあります。Windows版は常にPCレイアウトで、スマホモードへの切替はありません。使用端末や利き手に合わせて作業しやすいレイアウトに調整できます。';

  @override
  String get helpPenSettingsTitle => 'ペン設定';

  @override
  String get helpPenSettingsDesc =>
      '板タブ・液晶タブレットの筆圧カーブに加えて、ペン側面のボタン（対応スタイラス使用時）に消しゴム切替やスポイトなどの操作を割り当てられる設定画面です。手ぶれ補正の強さ（どのブラシにも同じ強さで効きます）もここで変えられます。';

  @override
  String get helpMaterialListTitle => '素材一覧';

  @override
  String get helpMaterialListDesc =>
      'プロジェクトで使用している画像・動画・音声素材をまとめて確認できる画面です。タイムラインへ配置した素材の元ファイルがここに集約されます。';

  @override
  String get helpFrameOperationsTitle => 'フレーム操作';

  @override
  String get helpFrameOperationsDesc =>
      'フレーム一覧では新規追加・複製・削除に加えて、複数選択モードで複数フレームをまとめて移動・複製・削除できます。保持セル数を増やすと同じフレームを複数コマ分表示させ続けられる（いわゆる「止め」）ので、動きの少ないカットで枚数を節約できます。キャンバスのフレーム一覧でコマを長押しすると、そのコマの複製・削除・保持セル数を選べます。';

  @override
  String get helpSceneOperationsTitle => 'シーン操作';

  @override
  String get helpSceneOperationsDesc =>
      'タイムラインのシーンタブでは、シーンの追加・複製・削除・名前変更・並び替えができます。複数選択モードにすると複数シーンをまとめて移動・複製・削除することも可能です。';

  @override
  String get helpQuickToolManagementTitle => '早替えツール管理';

  @override
  String get helpQuickToolManagementDesc =>
      'よく使うツールの組み合わせを登録し、タップひとつで順番に切り替えられる機能です。長押しまたは上スワイプで管理ポップアップを開き、登録内容や並び順を編集できます。';

  @override
  String get helpTransformSelectionTitle => '選択範囲の変形';

  @override
  String get helpTransformSelectionDesc =>
      '選択ツールで囲んだ範囲は、キャンバス左下に出る「移動」「拡大縮小」「回転」のボタンでモードを選び、選択範囲の中をドラッグして変形できます。誤って描いた部分の位置調整や、一部だけを拡大して強調したい時などに使います。同じバーの「全選択」を押せば描画中のレイヤー全体が選択範囲になるので、レイヤーまるごとの移動・回転・拡大縮小も同じ操作でできます（以前あった独立した「変形ツール」はここへ統合しました）。格子点を個別にドラッグしてもっと自由に歪ませたい場合は、同じバーの「自由変形」「メッシュ変形」を使ってください。';

  @override
  String get helpGradientAutofillTitle => 'グラデーション塗り（自動塗り設定）';

  @override
  String get helpGradientAutofillDesc =>
      '自動塗り設定の各パーツには単色だけでなくグラデーションも設定できます。ドラッグで移動できる対称ハンドルにより、直感的にグラデーションの範囲・角度を調整できます。 各パーツには「指定色で縁取り」も設定できます。チェックを入れると、塗り範囲の一番外側（線画に接する部分）に指定した色・太さのラインが引かれます。縁取り色はカラーピッカーで自由に選べ、太さはスライダー・±ボタン・数値タップでの直接入力のいずれでも調整できます。設定項目のすぐ上にプレビューが表示されるため、実際に自動塗りを実行する前に色と太さを確認できます。';

  @override
  String get helpColorPickerTitle => 'カラーピッカー';

  @override
  String get helpColorPickerDesc =>
      'HSVとRGBを1つの画面で切り替えながら色を選べるカラーピッカーです。パレット機能で使用中のカラーセットを保存・呼び出しできます。パレットはファイル書き出しやQRコードで他の端末と共有することもできます。';

  @override
  String get helpUndoSettingsTitle => 'Undo（元に戻す）回数設定';

  @override
  String get helpUndoSettingsDesc =>
      'パフォーマンス設定から、Undoで遡れる操作回数を調整できます。回数を増やすほど安心して試行錯誤できますが、メモリ使用量も増えるため、低スペック端末では回数を抑えると動作が軽くなります。';

  @override
  String get helpBrushFavoriteTitle => 'ブラシのお気に入り';

  @override
  String get helpBrushFavoriteDesc =>
      'ブラシ一覧の各ブラシにある星アイコンをタップすると、お気に入り登録・解除ができます（自動塗り設定・スタンプ・フォント・描画フィルターなど、アプリ内の他のお気に入り機能と同じ操作方法です）。一覧上部の星アイコンで、お気に入りのみ表示に絞り込むこともできます。誤って削除しないよう、お気に入り登録中のブラシは削除できません。';

  @override
  String get helpCustomBrushTitle => 'カスタムブラシ';

  @override
  String get helpCustomBrushDesc =>
      'ブラシ一覧でプリインストールのブラシを長押しして「複製」すると、それを元にした自分専用のカスタムブラシが作成されます。複製したブラシは太さ・不透明度・硬さ・回転・密度・散布・ぼかし半径などのパラメータを自由に編集でき、不要になれば削除もできます（プリインストールのブラシ自体は編集・削除できません）。キャンバスのスライダーで変えた太さ・不透明度はブラシごとに覚えます。プリインストールのブラシも同じで、一覧のメニューから既定の値に戻せます。フォルダで分類したり、星アイコンでお気に入り登録することもできます。';

  @override
  String get helpLayerFolderTitle => 'レイヤーフォルダ';

  @override
  String get helpLayerFolderDesc =>
      '複数のレイヤーをフォルダにまとめて整理できる機能です。パーツ数が多いイラストでもレイヤーパネルが見やすくなります。クリッピングはフォルダをまたいで適用できない仕様のため、クリッピングを使う場合は同じフォルダ内でまとめておくと安全です。';

  @override
  String get helpSelectionLayerTitle => '選択レイヤー';

  @override
  String get helpSelectionLayerDesc =>
      'レイヤーパネルの一番上に固定されている特別な行で、選択範囲そのものを描くレイヤーです。選択ツールで作った範囲を、ペン・消しゴム・バケツで描き足したり消したりできます。行の右のボタンからは「選択範囲をリセット」「選択範囲を反転」ができます。描画フィルターは、選択範囲そのものの形を変えるもの（ガウスぼかし・レンズぼかし・魚眼レンズ・眼鏡断層・ドット絵・モザイク）だけかけられます。追加メニューから追加することはできず、1つだけ存在します。ほかのレイヤーのメニューの「選択範囲にする」を使うと、そのレイヤーの絵のある部分から選択範囲を作れます。';

  @override
  String get helpLayerMultiSelectTitle => 'レイヤーの複数選択・一括操作';

  @override
  String get helpLayerMultiSelectDesc =>
      'レイヤーパネルの選択モードを使うと、複数のレイヤーをチェックボックスでまとめて選び、結合や一括削除ができます。結合は通常・自動塗り用線画・自動塗りレイヤー同士でのみ可能です（共通レイヤー・フォルダ・タイムライン素材は結合対象外）。';

  @override
  String get helpDrawingAreaTitle => '描画領域';

  @override
  String get helpDrawingAreaDesc =>
      '書き出し範囲よりも広い範囲まで描いておける設定です。キャンバス上には書き出し範囲を示す赤枠が表示され、枠の外側にはみ出して描いた部分は書き出されませんが、パン・ズームなどのカメラワークで見せる範囲を後から調整する余地を残せます。新規プロジェクト作成時に倍率を設定します。';

  @override
  String get helpCanvasBackgroundTitle => 'キャンバスの背景色';

  @override
  String get helpCanvasBackgroundDesc =>
      'プロジェクトのキャンバス背景色を設定できます。透過書き出し（透過WebM）を使う場合は背景色は書き出しに影響しませんが、作業中の見やすさのために好みの色に変更できます。';

  @override
  String get helpProjectDetailTitle => 'プロジェクト詳細画面';

  @override
  String get helpProjectDetailDesc =>
      'プロジェクト名・サムネイル・お気に入り登録・使用する自動塗り設定の絞り込みなど、プロジェクト単位の設定をまとめて確認・編集できる画面です。セーブツリーへの入り口もここにあります。';

  @override
  String get helpWatermarkEditTitle => 'ウォーターマークの再編集';

  @override
  String get helpWatermarkEditDesc =>
      'タイムラインの共通レイヤートラックから角度・大きさ・不透明度・表示範囲を調整できます。特典が終了しても配置済みのウォーターマークは作品や書き出しに残ります。設定の変更には有効な特典が必要です。';

  @override
  String get helpAudioClipTitle => '音量調整';

  @override
  String get helpAudioClipDesc =>
      'タイムラインに配置した音声クリップは、詳細シートから音量・フェードイン・フェードアウトの秒数を調整できます。効果音やBGMの音量バランスを整えたり、曲の始まり・終わりを滑らかにしたりできます。';

  @override
  String get helpPenSubToolTitle => 'ペン';

  @override
  String get helpPenSubToolDesc =>
      'ペンツールを長押しすると、通常の描画に加えてトーン貼り・スタンプ配置のサブツールへ切り替えられます。ツールをいちいち切り替えずに、同じペンから複数の作業を行き来できます。';

  @override
  String get helpTiltDetectionTitle => '傾き検知';

  @override
  String get helpTiltDetectionDesc =>
      '対応スタイラスの傾き情報を使って、筆先を寝かせたときに線を太く・薄くするなど、実際の筆記具に近い描き心地を再現する設定です。パフォーマンス設定からON/OFFを切り替えられます。';

  @override
  String get helpFontImportTitle => 'フォントの読み込み';

  @override
  String get helpFontImportDesc =>
      '端末内のフォントファイルを直接読み込んで使えるようにする機能です。設定画面のフォント管理「読み込み」タブから追加できます。配信されていない自作フォントや購入した商用フォントを使いたい場合に利用します。';

  @override
  String get helpExportScreenTitle => '書き出し画面';

  @override
  String get helpExportScreenDesc =>
      '形式（MP4・WebM・GIF・AVI）、書き出す範囲、大きさ・画質を選べます。「プリセット」で「標準」「高画質」「カスタム」を選べ、「カスタム」ではFPSを調整できます。フレームを連番のPNG画像で書き出すこともできます。動画・画像の書き出し中は進捗状況が表示され、途中でキャンセルすることもできます。書き出しにかかる時間は端末の性能によって変わります。書き出した作品はホームの「作品一覧」でプロジェクト名から探せます。写真アプリに保存したり、ほかのアプリで開いたりするには「共有」を選んでください。';

  @override
  String get helpDrawingFilterTitle => '描画フィルター';

  @override
  String get helpDrawingFilterDesc =>
      '選択中のレイヤーに直接適用するフィルターです（演出フィルターがタイムライン全体・シーン単位に適用されるのに対し、描画フィルターはレイヤー単位）。ガウスぼかし・レンズぼかし・アニメ風加工・トーンカーブ・レベル補正・縁取り・シャープ・アンシャープマスク・周辺減光・レトロアニメ・ブラウン管・二値化・魚眼レンズ・色収差・眼鏡断層・ドット絵・質感変更フィルター・背景馴染ませ・墨溜まり・自動線画・プリズム・色反転・モザイク・ノイズ・球体陰影・水彩境界・モニター風・バリューそろえの28種類が用意されています。水彩境界は作業レイヤーの塗った所の縁にだけ色を溜めて濃くし、乾いた水彩のようにします（縁より内側は塗ったときのままです。「色の境目にも付ける」で、隣り合う色の境目にも縁が付きます）。モニター風は絵をモニター越しに見たような質感にします。「画素の大きさ」が小さいとパソコンやテレビの細かい画素、大きいとライブ会場の大型LEDビジョンの丸い粒になります。「見る距離」が近いほど粒とすき間がくっきり見え、遠いほど粒がなじんで明るい所の光が広がります。アニメ風加工は色数を減らし、隣どうしの色の差が「色の違いの閾値」以上の境目に「境界線の太さ」の線を暗い側へ引きます（線画の線は太りません）。プリズムは、レイヤーに描いた形ごとに虹の6色（赤・緑・水色・青・紫・赤）で塗ってぼかし、合成モードを「覆い焼き（リニア）」にします。暗い色の細い葉のような形を別のレイヤーに描いてから使うと、絵の上に淡い虹の光の筋が入ります（「ぼかし量」は一般的なガウスぼかしと同じ尺度）。球体陰影は、楕円の光の内側を光色、外側を影色で、描いてあるところにだけ重ねます（光の位置・大きさはキャンバス上でもドラッグできます）。縁取りは元のレイヤーを書き換えず、縁どった内容だけを新規レイヤーへ描画します。眼鏡断層フィルターは、パネルの「ペン」「バケツ」でキャンバスに塗った範囲（「消しゴム」で修正）だけに、強い眼鏡レンズのような局所的な歪みをかけられます（選択範囲・選択レイヤーがあればその範囲から始まります）。キャンバスで選択範囲を作ってあると、描画フィルターはその中だけに適用されます。ドット絵は配色方式（色を指定しない・色を指定する・色数を指定する・パレットから選ぶ）も選べます。色を限るときは、1色では元の色から遠い所を、使える色のうち2〜3色を規則正しく並べて（ディザリング）元の色に近づけます。輪郭の所は混ぜずにくっきり保ちます。色数を指定すると、絵の多くを占める色から選ばれます。ディザリングはスイッチでオン・オフでき、オフにすると最も近い1色で塗ります。大きさは「ブロックサイズを指定」（1〜100の100段階）と「ドット数を指定」（横・縦のドット数のスライダー。左端で1、右端でキャンバスの画素数）を切り替えられ、縦横比を保ったまま横と縦が一緒に変わります。どちらの指定も連動します。どちらも正方形のドットのまま半透明の縁を作りません。 自動線画では、キャンバス上のプレビューに重なった一時的なベクター制御点を、適用前に直接編集できます。キャンバスを拡大・移動・回転しながら微調整できます。点をドラッグするとその点だけを移動します。「適用」の右の「制御点追加」を選んで線をタップすると制御点を追加、「制御点削除」を選んで点をタップすると削除できます（どちらも選んでいないときに点をタップすると、確認してから削除します）。編集した形状がそのまま適用結果になり、制御点の移動・追加・削除もフィルター編集の元に戻す・やり直すで1つずつ戻せます。 トーンカーブは曲線の何もない所をタップすると点を追加、点をドラッグで移動、長押しで削除でき、R・G・Bの色ごとのカーブはRGBのカーブの後にかかります。レベル補正もR・G・Bごとに調整でき、ガンマで中間の明るさを変えられます。縁取りは「内側への食い込み」で元の輪郭の内側まで縁を広げられ、縁取りの新規レイヤーは元のレイヤーの直下に作られます。色収差は、ずれをX（横）・Y（縦）・Z（中心から外向き）へどれだけ振り分けるかを指定できます。魚眼レンズの中心と半径は、キャンバス上の＋と円のつまみをドラッグしても変えられます。周辺減光はキャンバス全体の四隅をぼんやり暗くします（描いていない透明な所にも影がかかります）。「範囲」で四隅から中心へ向かってどこまで暗くするか、「濃さ」で四隅の暗さを調整できます。眼鏡断層は本物の度の強い眼鏡のように、レンズ越しの景色をレンズの中心へ向かって一様に縮め（負の値・近視用）、または広げ（正の値・遠視用）、レンズの縁で輪郭が段になってずれます。墨溜まりは線が「最大角度」以下で出会う所（初期値の90°では鋭角と直角：V字・交差の狭い側・T字・四角い角など）の角の内側にだけ溜まり、それより広い角には溜まりません。出会う点で線の縁から「中央の太さ」、そこから「範囲」の端に向かってまっすぐ細くなって、端で0pxになり、なめらかにとがって消えます。「中央の太さ」を大きくしても、両側の墨溜まりの端どうしを結ぶ直線より外へはふくらまず、いちばん太くても中央は平らになります。範囲の途中で線が途切れているときは、その線ではそこを終点として0pxまで細くなります（線ごとに長さが変わります）。そのときも2つの墨溜まりは角の真ん中で、どちらの線からも同じ太さで出会います（長い方の線の墨溜まりは、そこから範囲の端まで細くなります）。自動線画は下描きの線の中心をなぞって細い線にします。近くに並んだ線も間が少しでも空いていれば2本のまま描き、線の中の小さな白い点（かすれ）だけを埋めます。2本の線が近づいてくっついている所は、真ん中に1本の線を引くのではなく、下描きと同じように2本の線が徐々に近づいて合わさります。線が交差したり重なったりしている所も、下描きのとおりにそれぞれの線がそのまま続きます（交点で折れ曲がったり、重なった2本が1本に融けたりしません）。斜めに浅く交わる線もまっすぐ交差したまま続き、触れ合うだけの線（頭に沿って描いた髪の輪郭など）は、それぞれ自分の側を通る別々の線のままです。目のような点は塗りつぶした点のまま描きます。「対象ラフ線幅」より短い枝分かれは描きません。「入り抜き」はスイッチでオン・オフでき、オフにすると線の端まで同じ太さになります。背景馴染ませは、背景の光と影を合成モード「ハードライト」で重ねます（影の色は黒や灰色ではなく、背景の影の部分の色を暗くしたもの）。周りの色は「オーバーレイ」で全体に重ねて色の方向を合わせ、下からの照り返しや周りからの反射は「スクリーン」で、ネオンのような強い有色光は「加算・発光」で輪郭に入れます。「明るさ・色みを背景に合わせる」は、描いた色が背景より明るすぎたり鮮やかすぎたりする所を背景の範囲へ寄せ、暗い所・中間・明るい所をそれぞれ背景の同じ明るさの色みへ寄せます（線画の黒はそのまま）。「ぼかし具合」は色を拾う背景をぼかす量です。色調調整では彩度・明度・コントラスト・輝度をそれぞれ-100〜100で調整できます。明度は黒も含めて全体を足し引きするのに対し、輝度は白黒にしたときの明るさ（輝度）を調整するので、黒は黒のまま、色相を保ったまま明るく／暗くできます（-100で黒、+100で輝度が2倍）。鮮やかな色は白へ寄せながら輝度を上げるため、頭打ちにならずに明るくなります。バリューそろえは、色相と色味をできるだけ保ちながら、絵全体の輝度を指定した基準輝度にそろえます。適用量を下げるほど元の輝度が残り、彩度で色味の強さを調整できます。質感変更の「自動立体」は既定でオフで、元絵の明暗に沿って色が変わり陰影はそのまま残ります。オンにすると形に合わせて自動で立体感と陰影が付きます。 色調調整はこの28種類の一覧には入っておらず、キャンバスの「色調調整」パネルと演出フィルターから使います。ノイズの中にはフィルムグレイン・カラーノイズ・VHSノイズの種類があります。';

  @override
  String get helpLayerKeyframeTitle => 'レイヤーキーフレーム（パーツ単位アニメーション）';

  @override
  String get helpLayerKeyframeDesc =>
      '各レイヤーの位置・拡大縮小・回転をフレームごとに指定し、キーフレーム間を自動で補間する機能です。カメラキーフレームが画面全体を動かすのに対し、こちらは個々のレイヤーだけを動かします。自動塗りの各パーツはそれぞれ独立したレイヤーとして生成されるため、パーツ単位でのアニメーション（腕だけ動かす、口だけ開閉させる等）にそのまま使えます。各キーフレームには「等速」「ゆっくり始まる」「ゆっくり終わる」「ゆっくり始まって終わる」「弾む」というイージング（次のキーフレームへのつなぎ方）を個別に設定でき、単調な等速移動だけでなく弾むような動きも表現できます。タイムラインモードの「アニメーション（キーフレーム）」ボタンから対象のレイヤーを選んで設定します。レイヤーの絵自体は変わらず、表示位置だけが変わる非破壊な変形です。この機能はタイムラインの表示（プレビュー・書き出し）にのみ影響し、キャンバスモードでの実際の作画には影響しません。 位置・拡大縮小・回転のほか、不透明度・アンカー・スキューやX軸／Y軸回転もキーフレームで動かせます。イージングには、値を保持して次で切り替える「ホールド」や、少し行き過ぎて戻る種類もあります。';

  @override
  String get helpLayerGroupTitle => 'レイヤーグループ（複数パーツをまとめて動かす）';

  @override
  String get helpLayerGroupDesc =>
      '複数のレイヤーをまとめて1つのキーフレームストリームで動かす機能です。例えば「腕」が肌・袖の2枚の自動塗りパーツで構成されている場合、この2枚をグループ化しておけば、1回のキーフレーム操作でまとめて動かせます。レイヤーパネルで複数選択（チェックボックス）した状態で下部バーの「グループ化」アイコンから作成します。グループの動きは各レイヤー自身のキーフレーム（設定されていれば）に重ねて適用されるため、グループ全体の動き＋個別レイヤーの微調整、という組み合わせも可能です。1つのレイヤーは同時に1つのグループにのみ所属できます。';

  @override
  String get tipsScreenTitle => '活用Tips';

  @override
  String get tipsSearchHint => 'Tipsを検索...';

  @override
  String get tipsCategoryVideo => '動画制作のコツ';

  @override
  String get tipsCategoryEfficiency => '制作を効率化するコツ';

  @override
  String get tipsCategoryDrawing => '作画をなめらかにするコツ';

  @override
  String get tipsCategoryEffects => '演出・仕上げのコツ';

  @override
  String get tipsCategoryExport => '書き出し・操作のコツ';

  @override
  String get tipsClipDuplicateTitle => 'タイムラインの素材は複製・移動・削除ができる';

  @override
  String get tipsClipDuplicateDesc =>
      'タイムライン上の画像・動画・音声クリップをタップすると、詳細の画面が開きます。\n複製ボタンで選んだクリップを複製でき、削除ボタンで消せます。\nクリップを長押ししたままドラッグすると、表示を始める位置を動かせます。\n同じ効果音を繰り返したり、同じ画像を別の場面に配置したりするときに便利です。';

  @override
  String get tipsTextCaptionTitle => 'テキストツールで字幕を入れる';

  @override
  String get tipsTextCaptionDesc =>
      'テキストツールを使えば、字幕やコメントをフレームごとに配置できます。フォントをドット絵モードに切り替えると、レトロゲーム風の質感を演出することもできます。';

  @override
  String get tipsAutofillPresetTitle => '自動塗り設定はパーツごとに登録しておく';

  @override
  String get tipsAutofillPresetDesc =>
      '肌・髪・服などパーツごとに陰影込みで自動塗り設定を登録しておくと、線画を描くだけで色塗りの大部分を自動化できます。プロジェクトごとに使う設定だけを絞り込むこともできます。「まとめて塗り分け」なら、パーツごとに線画を分けなくても、内側を短くなぞるだけで髪・肌・服をまとめて塗り分けられます。';

  @override
  String get tipsAutofillBaseCoatTitle => '自動塗りはパーツ分けせず下塗り用に使うだけでも便利';

  @override
  String get tipsAutofillBaseCoatDesc =>
      '自動塗りは本来パーツごとに色分けする機能ですが、丁寧に分けなくても、線画全体を1色で塗るだけの下塗りレイヤーとして使うだけでも便利です。ただし自動塗り用線画で囲まれていない範囲は塗られません。線が閉じている範囲は一括で塗れるので、バケツ塗りを何度もタップする手間を減らせます。その上に手動で色を重ねれば、パーツ分けの手間をかけずに恩恵だけ得られます。';

  @override
  String get tipsAutofillManualPartColorTitle =>
      '仮色で塗り分けて色更新するなら、線画は通常レイヤー1枚でOK';

  @override
  String get tipsAutofillManualPartColorDesc =>
      'この方法は、目立つ仮色でパーツを手動で塗り分け、あとから本来の色に更新したい場合に向いています。実際の線画は通常レイヤー1枚にまとめて描き、塗りレイヤーより上に置きます。\nパーツごとに「自動塗り用線画レイヤー」を追加し、三点メニューの「パーツ設定」を開きます。\nパーツ設定で、対応するパーツを選んで割り当てます。\n同じメニューから「自動塗り実行」を選び、実行方法を指定します。\n補助用の自動塗り用線画レイヤーは空のままにし、対応する「自動塗りレイヤー」にパーツごとの仮色を線ではなく面として塗ります。\n形を整えたら「形状を保ったまま色だけ更新」を選びます。\n手動で塗った形を保ったまま、本来の色に更新できます。線画からパーツを自動判定したい場合は、線画を「自動塗り用線画レイヤー」に描いてください。';

  @override
  String get tipsBrushFavoriteTitle => 'ブラシはお気に入り登録で迷わず選べる';

  @override
  String get tipsBrushFavoriteDesc =>
      'よく使うブラシは一覧の星アイコンをタップしてお気に入り登録しておきましょう。一覧上部の星アイコンでお気に入りのみに絞り込めるので、探す手間が減ります。誤って削除しないよう、お気に入り登録中は削除できない仕組みになっています。';

  @override
  String get tipsPressureCurveTitle => '筆圧カーブを自分好みに調整する';

  @override
  String get tipsPressureCurveDesc =>
      '設定画面の筆圧カーブは制御点を自由に打てます。強弱の付き方が合わないと感じたら、自分の筆圧の癖に合わせて調整してみましょう。';

  @override
  String get tipsExportFormatTitle => '用途に合わせて書き出し形式を選ぶ';

  @override
  String get tipsExportFormatDesc =>
      'SNSに気軽に投稿したいときはGIF書き出し、他の動画に重ねたい・背景を透かしたいときは透過WebM、通常の動画として使いたいときはMP4書き出しが向いています。用途ごとに使い分けると、ファイルサイズと画質のバランスを取りやすくなります。';

  @override
  String get tipsGestureShortcutTitle => 'ジェスチャーで頻用操作をワンタッチに';

  @override
  String get tipsGestureShortcutDesc =>
      '設定画面の「ジェスチャー」から、2本指タップ・3本指タップ・長押しなどにUndo/Redoやスポイトを割り当てられます。ツールを切り替えずに済むので、作画のテンポを崩さずに済みます。';

  @override
  String get tipsAudioRepeatTitle => '効果音はクリップ複製×フェードでリズムよく鳴らす';

  @override
  String get tipsAudioRepeatDesc =>
      '同じ効果音を繰り返し使いたい場合、クリップを複製してタイミングをずらして並べ、それぞれにフェードイン・アウトを設定すると、リズムに合った自然な効果音の連打が作れます。';

  @override
  String get tipsVerticalRubyTitle => '縦書き×ルビでタイトルロゴ風の演出';

  @override
  String get tipsVerticalRubyDesc =>
      'テキストツールの縦書きにルビを組み合わせると、和風のタイトルロゴやこだわりの見出し演出が作れます。英字・記号は自動で90°回転し、半角数字が2桁連続すると縦中横で1文字分の高さに横並びで収まります。';

  @override
  String get tipsBrushTrySaveTreeTitle => '新しいブラシ設定はブラシを複製して試す';

  @override
  String get tipsBrushTrySaveTreeDesc =>
      'ブラシの設定はプロジェクトではなくアプリ全体で共有されます。セーブツリーに戻してもブラシの太さや安定化などの設定は戻りません。大きく変えて試したいときは、ブラシ一覧で元のブラシを複製してから変更してください。気に入らなければ複製を削除するだけで元のブラシのまま使えます。描いた絵そのものを試したいときは、セーブツリーへ保存しておくと元の状態へ戻せます。';

  @override
  String get tipsEyedropperGestureTitle => '2本指タップにスポイトを割り当てて配色を崩さない';

  @override
  String get tipsEyedropperGestureDesc =>
      'ジェスチャー設定で2本指タップにスポイトを割り当てておくと、ツールを切り替えずに近くの色をすぐ拾えます。キャラクターの配色を保ったまま塗り進めたいときに便利です。';

  @override
  String get tipsRulerOnionTitle => 'パース定規×オニオンスキンで背景を使い回す';

  @override
  String get tipsRulerOnionDesc =>
      'パース定規で背景の奥行きを決めておき、オニオンスキンで前後フレームを透かして見ながらキャラクターだけを動かすと、背景を毎フレーム描き直さずに済みます。';

  @override
  String get tipsGradientTraceTitle => 'グラデーション自動塗り×色トレスで馴染ませる';

  @override
  String get tipsGradientTraceDesc =>
      '自動塗り設定でグラデーションを使う際、線画色設定を色トレス（線画馴染ませ）にしておくと、グラデーションの微妙な色の変化に合わせて線画の色も馴染み、境界が浮きにくくなります。';

  @override
  String get tipsGradientOutlineHairTitle => 'グラデーション×指定色縁取りで前髪に透明感を出す';

  @override
  String get tipsGradientOutlineHairDesc =>
      '自動塗り設定で前髪パーツを作り、塗り色をグラデーションにして髪色と透明色の2色を選びます。角度を90度に変更し、ぼかしの強さと色の切り替え位置をお好みに調整したら、「指定色で縁取り」をチェックして縁取り色を「最近使った色」から先ほどの前髪の色と同じものを選びます。前髪の下塗りパーツだけでなく影色パーツにも同じ手順を繰り返すと、毛先が透けるような透明感のある髪の毛になります。';

  @override
  String get tipsRainNoiseTitle => '雨フィルター×動くノイズでしっとりした空気感';

  @override
  String get tipsRainNoiseDesc =>
      '雨フィルターに弱めの動くノイズフィルターを重ねると、雨粒だけでなく空気中の粒子感も加わり、しっとりとした雨の日らしい質感を演出できます。';

  @override
  String get tipsPartKeyframeGroupTitle => 'パーツキーフレーム×グループ化でキャラを弾ませる';

  @override
  String get tipsPartKeyframeGroupDesc =>
      '自動塗りの各パーツにレイヤーキーフレームを付けて動かし、さらに関連パーツをグループ化してまとめて弾ませると、音楽に合わせて揺れるようなミニアニメーションを描き直しなしで作れます。';

  @override
  String get tipsLowSpecSettingsTitle => '低スペック端末はパフォーマンス設定とUndo回数を見直す';

  @override
  String get tipsLowSpecSettingsDesc =>
      '動作が重いと感じたら、パフォーマンス設定を「低品質」プリセットに切り替え、Undo回数も減らしてみましょう。メモリ使用量が減り、動作が軽くなることがあります。';

  @override
  String get tipsSeriesPresetFolderTitle => 'シリーズ物は自動塗り設定の絞り込み×フォルダ整理で管理する';

  @override
  String get tipsSeriesPresetFolderDesc =>
      '同じ作品の複数話数を作るときは、フォルダで話数ごとにプロジェクトをまとめ、各プロジェクトで使う自動塗り設定を絞り込んでおくと、キャラごとの配色を混同せず効率よく作業できます。';

  @override
  String get tipsPixelToneRetroTitle => 'スタンプのドット絵モード×トーン塗りでレトロ統一';

  @override
  String get tipsPixelToneRetroDesc =>
      'ドット絵モードのスタンプと、ドット絵モード専用の市松・格子柄トーンを組み合わせると、画面全体をドット絵風の質感で統一できます。レトロゲーム風の演出に向いています。';

  @override
  String get tipsMagicWandLassoTitle => 'マジックワンド選択×投げ縄塗りで塗り分け効率化';

  @override
  String get tipsMagicWandLassoDesc =>
      '選択ツールの自動選択（マジックワンド）でおおまかな範囲を一括選択したあと、はみ出た部分や足りない部分は選択レイヤーをペン・消しゴム・バケツで描き足したり消したりして調整してください。投げ縄選択をそのまま使うと、前の選択範囲と置き換わります。';

  @override
  String get tipsCommonLayerFolderTitle => '共通レイヤー×フォルダで話数をまたいで使い回す';

  @override
  String get tipsCommonLayerFolderDesc =>
      'シリーズ物で毎話使うロゴやクレジット表記は、レイヤーを「共通レイヤー」に変換して使えます。共通レイヤーは同じプロジェクトの中で複数フレームに表示されるもので、別の話数のプロジェクトへそのままコピーされるものではありません。新しい話数でも使いたい場合は、プロジェクトを複製するか、共有ファイルで渡してください。共通レイヤーの表示範囲を設定しておくと、必要なフレームだけに表示できます。レイヤーパネルでは共通レイヤーとして通常レイヤーと区別して管理できます。';

  @override
  String get tipsSelectionLayerTitle => '選択レイヤーで選択範囲そのものを描き直す';

  @override
  String get tipsSelectionLayerDesc =>
      'レイヤーパネルの一番上に固定されている特別な行で、選択範囲そのものを描くレイヤーです。選択ツールで作った範囲を、ペン・消しゴム・バケツで描き足したり消したりできます。行の右のボタンからは「選択範囲をリセット」「選択範囲を反転」ができます。描画フィルターは、選択範囲そのものの形を変えるもの（ガウスぼかし・レンズぼかし・魚眼レンズ・眼鏡断層・ドット絵・モザイク）だけかけられます。追加メニューから追加することはできず、1つだけ存在します。ほかのレイヤーの︙の「選択範囲にする」を使うと、そのレイヤーの絵のある部分から選択範囲を作れます。';

  @override
  String get tipsStrokeDecayFadeTitle => 'ストローク減衰×フェードで毛筆表現';

  @override
  String get tipsStrokeDecayFadeDesc =>
      'フェードでは始点と終点の不透明度と距離を、入り抜きでは太さと距離を、それぞれ別々に調整できます。ストローク減衰も組み合わせると、始点だけ透けさせる、抜きだけ細く長く伸ばす、両端を非対称にするなど、毛筆やインクブラシらしい抑揚を作れます。';

  @override
  String get tipsColorMixingFadeTitle => '混色×フェードで絵の具のような混ざり';

  @override
  String get tipsColorMixingFadeDesc =>
      '混色を有効にしたブラシへフェードも組み合わせると、同じレイヤーの下の色と混ざりながら線の始点と終点が透けていく、実際の絵の具に近い塗り心地になります。';

  @override
  String get tipsOutlineAnimeStyleTitle => '縁取り×アニメ調でセルアニメ風の仕上げ';

  @override
  String get tipsOutlineAnimeStyleDesc =>
      '先にアニメ調フィルターで色数を落としてから、描画フィルターの縁取りで輪郭線を新規レイヤーへ描き出すと、セルアニメのようなくっきりした仕上げになります。縁取りのあとにアニメ調をかける場合は、縁取りレイヤーではなく絵のレイヤーにかけてください。';

  @override
  String get tipsLevelsToneCurveTitle => 'レベル補正×トーンカーブでグラフィック調に';

  @override
  String get tipsLevelsToneCurveDesc =>
      'レベル補正で明暗差を強めに調整してからトーンカーブで階調を作り込むと、写真的な階調から離れた、ポスターのようなグラフィック調の演出ができます。';

  @override
  String get tipsMosaicChromaticTitle => 'モザイク×色収差でブラウン管風の荒れた質感';

  @override
  String get tipsMosaicChromaticDesc =>
      'モザイクで解像度を落としてから色収差を重ねると、古いブラウン管テレビで見ているような荒れた質感を演出できます。ブラウン管フィルター単体とはひと味違う質感が作れます。';

  @override
  String get tipsEndCardWatermarkTitle => '自分の署名はウォーターマーク、エンドマークは別物';

  @override
  String get tipsEndCardWatermarkDesc =>
      '動画に自分の署名や透かしを入れたいときはウォーターマーク機能を使います。エンドマークはMP4・WebM・AVIの末尾に付くNIARIMのロゴです。プレミアム会員またはエンドマーク編集の特典を利用中は、作品ごとに表示・非表示を切り替えられます。GIFには付かず、代わりに隅へ小さくNIARIMのアイコンとアプリ名が入ります。エンドマークを使わず自分だけの締めくくりを作りたいときは、画像レイヤーの追加とフェードイン・アウトを組み合わせれば同じような演出を自作できます。';

  @override
  String get tipsVerticalPixelFontTitle => '実写動画×手描き作画で「実写×アニメ」を作る';

  @override
  String get tipsVerticalPixelFontDesc =>
      'イラストアプリと動画編集アプリを兼ねているので、こんな遊び方もできます。実写の動画クリップをタイムラインに配置し、その上のレイヤーへオニオンスキンを使いながら手描きで効果線やキャラクターを描き足せば、実写に手描きアニメが重なった「実写×アニメ」のミックスメディア動画が作れます。';

  @override
  String get tipsTimelineMarkerTitle => '音や口パクのタイミング合わせにはタイムスタンプ';

  @override
  String get tipsTimelineMarkerDesc =>
      'タイムスタンプはフレームにメモを残す機能です。名前かフレームの上の三角をタップすると、そのフレームに移動します。長押しするか、マウスで右クリックすると、編集・削除のメニューが開きます。';

  @override
  String get tipsCommunityYoutubeTitle => '作品広場への投稿はYouTube経由です';

  @override
  String get tipsCommunityYoutubeDesc =>
      '作品広場に投稿すると、YouTubeを通じて作品が公開されます。NIARIMは動画ファイル本体を開発者のサーバーへ送信・収集・保存する機能を持っていません。YouTube側の公開設定を「限定公開」にすると、YouTubeの検索結果やチャンネルの動画一覧には表示されず、作品広場から見られる状態にできます。ただし、限定公開の動画もリンクを知っている人なら誰でも見られます。';

  @override
  String get tipsToolbarCustomizeTitle => 'ツールバーの並び替え・非表示で指の移動距離を減らす';

  @override
  String get tipsToolbarCustomizeDesc =>
      '設定画面のツールバー編集から、使わないツールを非表示にし、よく使うツールを指の届きやすい位置へ並び替えられます。表示項目を絞ってすっきりさせるだけで、ツールを探す時間や指の移動距離が減り、作画のテンポが上がります。';

  @override
  String get tipsAutofillBlendModeTitle => '自動塗りパーツのブレンドモードで陰影の質感を変える';

  @override
  String get tipsAutofillBlendModeDesc =>
      '自動塗り設定の各パーツにはブレンドモードを設定できます。陰影パーツを「乗算」ではなく「オーバーレイ」や「ソフトライト」にすると、光が透けるような柔らかい陰影になります。同じ色でも質感を変えられる、隠れた自由度の高さです。';

  @override
  String get tipsStampBlendModeTitle => 'スタンプ×ブレンドモードで光のエフェクト';

  @override
  String get tipsStampBlendModeDesc =>
      '配置したスタンプのレイヤーをブレンドモード「スクリーン」や「加算・発光」にすると、光の効果線やキラキラしたエフェクトが背景に自然に馴染んで映えます。';

  @override
  String get tipsQuickToolPenSubTitle => '早替えツール×ペンサブツールで手を止めない作業導線';

  @override
  String get tipsQuickToolPenSubDesc =>
      'よく使うツールを早替えツールに登録しつつ、ペンの長押しでトーン貼り・スタンプへ切り替えられるペンサブツールも活用すると、画面を行き来する回数を減らして作業のテンポを保てます。';

  @override
  String get tipsAutofillToneReuseTitle => '自動塗りのトーン設定で線画差し替えだけで塗りを再現';

  @override
  String get tipsAutofillToneReuseDesc =>
      '自動塗り設定の各パーツを「トーンを使う」設定にしておくと、線画を描き直すたびにトーン込みの塗りを自動で再現できます。フレームごとにトーンを貼り直す手間を省けます。';

  @override
  String get tipsAutofillMisfillTitle => '自動塗りの仕組みを知ると塗りミスを減らせる';

  @override
  String get tipsAutofillMisfillDesc =>
      '自動塗りは生成AIを使った機能ではなく、レイヤーごとのバケツ塗りを応用したものです。そのため、長い髪のように同じパーツの中で線に囲まれた隙間ができていると、そこも一緒に塗りつぶされます。対策として、まずはパーツごとに彩度の高い目立つ色を割り当てて一度塗ってしまうのがおすすめです。塗り間違いがひと目で分かるので自動塗りレイヤーを手動で直しやすく、直したうえで本来の色に設定し直して上書きする形で自動塗りを再実行すれば、塗りミスをぐっと減らせます。';

  @override
  String get tipsHomeWidgetTitle => 'ホーム画面ウィジェットで作品を常に眺められる';

  @override
  String get tipsHomeWidgetDesc =>
      '設定の「ホーム画面ウィジェット」から作品を選ぶと、選んだ1コマをスマホのホーム画面に静止画として置けます。作品を選ぶ画面はプロジェクト一覧タブと同じ並び替え・検索・お気に入り絞り込みが使え、フレームを選ぶ画面ではタイムラインと同じ再生・シークバーで気に入った1コマを探せます。「作品をつくる」「作品広場」ウィジェットも合わせて置けば、ホーム画面からワンタップで制作や投稿作品の閲覧に入れます。 ホーム画面ウィジェットはAndroid版の機能で、Windows版にはありません。';

  @override
  String get tipsAutofillTransparentFixTitle => '自動塗りのはみ出しは透明色のバケツ塗りで消す';

  @override
  String get tipsAutofillTransparentFixDesc =>
      '自動塗りで本来塗られたくないところまで塗られてしまったときは、消しゴムでなぞるより、描画色に透明色を指定したうえでその範囲をバケツ塗りするのが簡単です。バケツ塗りは線で囲まれた領域をまとめて処理するので、はみ出した部分だけを一度のタップできれいに消せます。';

  @override
  String get tipsRadialVignetteTitle => '集中線定規×周辺減光で集中線演出';

  @override
  String get tipsRadialVignetteDesc =>
      '集中線定規で集中線を一気に描き、描画フィルターの周辺減光を重ねると、漫画のクライマックスのような迫力ある演出になります。';

  @override
  String get tipsClippingGradientTitle => 'クリッピング×グラデーションで陰影を描き直し可能に';

  @override
  String get tipsClippingGradientDesc =>
      'グラデーションレイヤーをキャラクターレイヤーへクリッピングしておくと、陰影の形をブラシで描き込まなくても、グラデーションの範囲・角度の変更だけで陰影を調整し直せます。';

  @override
  String get tipsToneCurveSepiaTitle => 'トーンカーブ×色調調整でレトロ写真風';

  @override
  String get tipsToneCurveSepiaDesc =>
      '演出フィルターにセピア単体の項目はありません。演出フィルターのトーンカーブで明暗のコントラストを整え、Rのカーブを少し上げてBのカーブを少し下げると茶色寄りになります。さらに色調調整で彩度を下げると、色あせた古い写真のような質感を演出できます。';

  @override
  String get tipsCameraLensBlurTitle => 'カメラキーフレーム×レンズぼかしでズームブラー演出';

  @override
  String get tipsCameraLensBlurDesc =>
      'カメラキーフレームでズームする動きを付けます。\nズームする瞬間に合わせて、レンズぼかしの演出フィルターを一時的に強めに設定します。\n実写のズームブラーのような迫力を演出できます。';

  @override
  String get tipsBlurVignetteBgTitle => 'ガウスぼかし×周辺減光で柔らかい背景ボケ';

  @override
  String get tipsBlurVignetteBgDesc =>
      '背景レイヤーだけにガウスぼかしと周辺減光の描画フィルターを重ねてかけると、主役のキャラクターが自然と目立つ、被写界深度のあるカメラ風の仕上がりになります。';

  @override
  String get tipsSepiaVignetteTitle => 'セピア風の色調×周辺減光でアンティーク写真風の動画に';

  @override
  String get tipsSepiaVignetteDesc =>
      '演出フィルターにセピア単体の項目はありません。トーンカーブのRを少し上げBを少し下げ、色調調整で彩度を下げてセピア風の色調にしてから、周辺減光を重ねると、四隅が暗く色あせたアンティーク写真のような雰囲気の動画に仕上げられます。';

  @override
  String get tipsVideoTrimReuseTitle => '動画クリップの使用範囲を変えて同じ素材を使い回す';

  @override
  String get tipsVideoTrimReuseDesc =>
      '同じ動画素材でも、クリップごとに使用開始・終了フレームを変えて配置すれば、別のカットとして使い回せます。素材を増やさずにバリエーションを作れます。';

  @override
  String get tipsSaveSlotAutoSaveTitle => 'セーブスロット×自動保存を使い分ける';

  @override
  String get tipsSaveSlotAutoSaveDesc =>
      '大事な時点のデータは、手動でセーブスロットに保存しておきましょう。\n自動保存は最大3件まで、直近の編集内容を自動で記録します。\n保存データの一覧から読み込むデータを選び、プレビューを確認してから復旧します。\n読み込むと、その保存時点のキャンバスとタイムラインに戻ります。';

  @override
  String get tipsQuickToolSwipeTitle => '早替えツールは上スワイプで並び替えできる';

  @override
  String get tipsQuickToolSwipeDesc =>
      '早替えツールの登録内容を変えたいときは、長押しだけでなく上スワイプでも管理ポップアップを開けます。片手で操作しているときに素早く並び替えたい場合に便利です。';

  @override
  String get tipsDrawingAreaCameraTitle => '描画領域を広めに×カメラキーフレームで安全にパン・ズーム';

  @override
  String get tipsDrawingAreaCameraDesc =>
      '描画領域を書き出し範囲より広めに設定しておくと、カメラキーフレームでパン・ズームしても画面の端が切れる心配がありません。動きの大きい演出を入れる前に確認しておくと安心です。';

  @override
  String get tipsWebmCommonLayerTitle => '透過WebM×背景を共通レイヤーで分離管理';

  @override
  String get tipsWebmCommonLayerDesc =>
      '透過WebMとして書き出したキャラクターを別の動画編集ソフトで背景と合成する場合、背景を共通レイヤーで別管理しておくと便利です。ただし表示中の共通レイヤーは書き出しにも入るので、透過WebMを書き出す前に背景の共通レイヤーを非表示にするか、表示範囲を書き出す範囲の外にしてください。';

  @override
  String get tipsLeftHandedWorkspaceTitle => '左利きモード×ワークスペース設定で作業しやすく';

  @override
  String get tipsLeftHandedWorkspaceDesc =>
      '左利きの場合、ワークスペース設定の左利きモードをONにするとドッキングパネルが左右反転し、利き手側の画面がパネルで隠れにくくなります。';

  @override
  String get tipsTransferDeviceTitle => '引き継ぎファイルで別端末へ環境を移す';

  @override
  String get tipsTransferDeviceDesc =>
      '使う端末を変えても同じ環境で描き続けたいときは、引き継ぎ（.niatra）機能を使うと、設定・ブラシ・トーン・スタンプ・パレットなどの環境をまとめて移動できます。制作中のプロジェクトそのものを渡したい場合は「共有（.niashare）」を使います。';

  @override
  String get fontSettingsTabDownloaded => 'ダウンロード済み';

  @override
  String get fontSettingsTabSearch => '探してDL';

  @override
  String get fontSettingsTabImport => '読み込み';

  @override
  String get fontDownloadedSearchHint => 'フォント名で検索...';

  @override
  String get fontPixelModeTooltip => 'ドット絵モード（ドットフォント用。アンチエイリアスなしでくっきり表示）';

  @override
  String get fontEmptyTitle => 'フォントがありません';

  @override
  String get fontEmptyHint => '「探してDL」または「読み込み」タブから追加できます';

  @override
  String fontDeleteUsageCounts(int projects, int watermarks) {
    return '使用中のプロジェクト（ゴミ箱を含む）: $projects件。ウォーターマーク設定: $watermarks件。';
  }

  @override
  String get fontDeleteSavedUsageWarning =>
      'このフォントを使用しているテキストは、過去のセーブも含め、削除後に別のフォントで表示される場合があります。';

  @override
  String get fontRenameDialogTitle => 'フォント名を変更';

  @override
  String get fontImportTitle => '端末に保存済みのフォントを読み込む';

  @override
  String get fontImportFormats => '対応形式：TTF / OTF';

  @override
  String get fontSelectFileButton => 'ファイルを選択';

  @override
  String get fontUnsupportedSnackbar => 'このフォントは読み込めません。';

  @override
  String fontAddedSnackbar(String name) {
    return '「$name」を追加しました（ダウンロード済みタブに表示されます）';
  }

  @override
  String get fontCorruptedSnackbar => 'フォントが破損しています。';

  @override
  String get licenseScreenTitle => '利用規約・ライセンス';

  @override
  String get licenseSectionTerms => '利用規約';

  @override
  String get licenseCreditBody => '基本の本文書体（白光明朝・はっこうみんちょう）';

  @override
  String get licenseCreditHeading => '見出し・タイトル・ボタンの書体（くらむぼん）';

  @override
  String get licenseCreditNumbers => 'Androidの数値表示';

  @override
  String get licenseCreditCjkBody => '中国語（簡体字・繁体字）の本文と韓国語の文字を表示する同梱サブセット';

  @override
  String get licenseCreditCjkHeading => '韓国語・中国語の見出しを補う同梱サブセット';

  @override
  String get licenseCreditFallback => 'くらむぼんにない文字の代替表示';

  @override
  String get licenseCreditTextTool => 'テキストツールの同梱書体';

  @override
  String licenseCreditCatalog(String path) {
    return 'テキストツールの追加書体は $path からダウンロードできます。';
  }

  @override
  String get licenseCreditCatalogAuthor =>
      '各書体の作者は Google Fonts の書体ページで確認できます。';

  @override
  String get licenseCreditCatalogLicense => '書体ごとのライセンスはフォント管理のカタログに表示されます。';

  @override
  String get licenseCreditIcons => '消しゴム・バケツ塗り・図形ツールのアイコン';

  @override
  String get licenseCreditIconLicense =>
      'アイコンは CC BY 4.0、フォントは SIL Open Font License 1.1、パッケージは MIT License。';

  @override
  String get licenseSectionFonts => '使用フォントについて';

  @override
  String get licenseSectionOss => 'オープンソースソフトウェアライセンス';

  @override
  String get licenseOssListTitle => '使用ライブラリのライセンス一覧';

  @override
  String get licenseOssListSubtitle => '本アプリが使用するOSSパッケージのライセンスを表示します';

  @override
  String get licenseFfmpegNote =>
      'WebM・AVIの書き出しと、MP4へ入れる音をまぜる処理にはFFmpeg（LGPL 3.0、ffmpeg_kit_flutter_new_video経由）を使用しています。改変版ソースコードの入手先：https://github.com/sk3llo/ffmpeg_kit_flutter\nMP4の映像と音声（AAC）は端末内蔵のエンコーダーで作っており、FFmpegでは作っていません。';

  @override
  String licenseFontCreditMeta(String author, String license) {
    return '作者：$author　ライセンス：$license';
  }

  @override
  String get toolbarPenTooltip => 'ペン（長押しでサブツール）';

  @override
  String get toolbarPenFirstUseTip => 'ペンを長押しすると、ブラシ・トーン・スタンプを切り替えられます。';

  @override
  String get toolbarBucketTooltip => 'バケツ（長押しでベタ/トーン切替）';

  @override
  String get toolbarBucketFirstUseTip => 'バケツを長押しすると、ベタ塗りとトーン塗りを切り替えられます。';

  @override
  String get toolbarSelectTooltip => '選択（長押しで種別変更）';

  @override
  String get toolbarShapeTooltip => '図形（タップで種別選択）';

  @override
  String get toolbarTextFirstUseTip => '文字を自由に配置できます。フォントや色、アウトラインも変更できます。';

  @override
  String get toolbarQuickToolFirstUseTip =>
      'タップで登録したツールを順番に切り替えられます。長押しまたは上にスワイプで登録内容を編集できます。';

  @override
  String get firstUseTipOperationGuideTitle => '基本の操作';

  @override
  String get firstUseTipOperationGuideBody =>
      'ツールバーのアイコンは、シングルタップでそのツールに切り替わります。同じアイコンを長押し、または上にスワイプすると、そのツールの詳細設定（ブラシの種類・塗り方・選択方法など）が開きます。アイコンをダブルタップすると、そのツールの短い説明が出ます。ここで閉じたあとも、ヘルプで読み直せます。';

  @override
  String get focusModeMenuPullDownFirstUseTip =>
      '窓が画面の下端にあるときは、タイトルをさらに下へ引くと窓が縮み、指を離すとたたまれます。';

  @override
  String get helpBasicGestureTitle => '基本の操作（タップ・長押し・スワイプ）';

  @override
  String get helpBasicMouseTitle => '基本の操作（マウス・ペン・キーボード）';

  @override
  String get helpBasicGestureDesc =>
      'ツールバーのアイコンはシングルタップでそのツールに切り替わります。同じアイコンを長押し、または上にスワイプすると詳細設定が開きます。ペンならブラシ・トーン・スタンプ・投げ縄塗りの切り替え、バケツならベタ塗りとトーン塗りの切り替え、選択ツールなら矩形・投げ縄・自動選択の切り替え、指ツールならぼかしとモザイクの切り替え、早替えツールなら登録内容の編集が、それぞれ長押し・上スワイプの先にあります。アイコンのダブルタップでは、そのツールの短い説明が画面下に出ます。\nキャンバスでは、2本指でつまむと拡大縮小、2本指でなぞると移動、2本指のタップで元に戻す、3本指のタップでやり直しです。画面の左右の端をダブルタップすると、前後のフレームへ移動します。\nマウスやペンタブレットを繋いでいる場合は、ホイールで拡大縮小、中ボタンや右ボタンのドラッグで移動でき、カーソルを重ねるとブラシの太さの円が出ます。横に並ぶ帯やスライダーの上ではホイールで横送りや値の調整ができ、行やカードを右クリックすると︙と同じメニューが開きます。マウスの戻るボタンやEscキー（編集画面以外）で前の画面へ戻れます。';

  @override
  String get toolbarStampColorLockedSnackbar => 'スタンプは色情報を保持しているため色変更できません';

  @override
  String get toolbarLayerTooltip => 'レイヤー';

  @override
  String get toolbarQuickToolTooltip => 'ツール早替え（長押し/上スワイプで編集）';

  @override
  String get toolbarSaveTooltip => '保存（セーブツリー）';

  @override
  String get toolbarBucketFlatFill => 'ベタ塗り';

  @override
  String get toolbarBucketToneListLabel => 'トーン一覧';

  @override
  String get toolbarSelectRect => '矩形選択';

  @override
  String get toolbarSelectLasso => '投げ縄選択';

  @override
  String get toolbarSelectMagicWand => '自動選択（マジックワンド）';

  @override
  String canvasSelectionShapeTooltip(String shape) {
    return '選択の種類：$shape';
  }

  @override
  String get creativePanelFavoritesOnlyTooltip => 'お気に入りのみ表示';

  @override
  String get creativePanelSearchTooltip => '名前で検索';

  @override
  String get creativePanelSearchModeKeyword => 'キーワード検索中（タップでタグ検索へ）';

  @override
  String get creativePanelSearchModeTag => 'タグ検索中（タップでキーワード検索へ）';

  @override
  String get communitySearchModeKeywordLabel => 'キーワード';

  @override
  String get communitySearchModeTagLabel => 'タグ';

  @override
  String get creativePanelTagSearchHint => 'タグで検索';

  @override
  String get creativePanelTagNoneYet => 'まだタグがありません。編集画面から付けられます';

  @override
  String get creativePanelTagsLabel => 'タグ';

  @override
  String get creativePanelTagsHint => 'カンマか空白で区切って入力';

  @override
  String get assetTagRemoveAllTitle => 'すべてのタグを外しますか';

  @override
  String assetTagRemoveAllBody(String name) {
    return '「$name」のタグをすべて外します。';
  }

  @override
  String get assetTagRemoveAllConfirm => 'すべて外す';

  @override
  String get creativePanelTagClearFilter => 'タグの絞り込みを解除';

  @override
  String get widgetSettingsTitle => 'ホーム画面ウィジェット';

  @override
  String get widgetSettingsDescription =>
      'スマホのホーム画面へ、「起動画面」「作品をつくる」「作品広場」の3種類のウィジェットを置けます。どのウィジェットも、アプリのテーマの色・選んだ色・好きな作品のフレーム1枚から見た目を選べます。ウィジェットの追加自体はホーム画面の長押しから行ってください。';

  @override
  String get widgetSettingsSubtitle => '表示する作品・ウィジェットの色';

  @override
  String get widgetArtworkPickButton => '作品を選ぶ';

  @override
  String get widgetSectionArtwork => '起動画面ウィジェット';

  @override
  String get widgetSectionArtworkDesc => 'タップするとNIARIMが起動します。';

  @override
  String get widgetSectionCreate => '作品をつくるウィジェット';

  @override
  String get widgetSectionCreateDesc => 'タップすると「新規プロジェクト」画面が開きます。';

  @override
  String get widgetSectionPlaza => '作品広場ウィジェット';

  @override
  String get widgetSectionPlazaDesc => 'タップすると「作品広場」が開きます。';

  @override
  String get widgetArtworkNone => '作品を選んでいません';

  @override
  String get widgetArtworkInTrash => '選んだ作品はゴミ箱にあります。復元すると再び表示されます。';

  @override
  String widgetArtworkFrameNumberLabel(int n) {
    return '$n枚目のフレーム';
  }

  @override
  String get widgetArtworkFramePickerHint => '表示したいフレームをタップして選んでください。';

  @override
  String get widgetArtworkFramePickerConfirmButton => '選んだフレームに決定';

  @override
  String get widgetArtworkNoFrames => 'このシーンにはまだフレームがありません。';

  @override
  String get widgetColorFollowTheme => 'アプリのテーマに合わせる';

  @override
  String get widgetColorCustom => '色を選ぶ';

  @override
  String get widgetColorBase => '背景色';

  @override
  String get widgetColorForeground => '文字・アイコンの色';

  @override
  String get widgetNoProjects => 'まだ作品がありません';

  @override
  String get widgetNoProjectsHint => '作品を作ると、ここで選んでウィジェットに表示できます。';

  @override
  String get widgetArtworkShowNone => '作品を表示しない';

  @override
  String get assetTagLineArt => '線画';

  @override
  String get assetTagBasic => '基本';

  @override
  String get assetTagMainLine => '主線';

  @override
  String get assetTagPaint => '塗り';

  @override
  String get assetTagBlur => 'ぼかし';

  @override
  String get assetTagMixing => '混色';

  @override
  String get assetTagAnalog => 'アナログ風';

  @override
  String get assetTagDecoration => '装飾';

  @override
  String get assetTagRough => 'ラフ';

  @override
  String get assetTagEffect => '効果';

  @override
  String get assetTagTaper => '入り抜き';

  @override
  String get assetTagPixelArt => 'ドット絵';

  @override
  String get assetTagHalftone => '網点';

  @override
  String get assetTagShadow => '影';

  @override
  String get assetTagLine => '線';

  @override
  String get assetTagGradient => 'グラデ';

  @override
  String get assetTagTexture => '質感';

  @override
  String get assetTagClothing => '服';

  @override
  String get assetTagMesh => '網目';

  @override
  String get assetTagBackground => '背景';

  @override
  String get assetTagPattern => '模様';

  @override
  String get assetTagShape => '図形';

  @override
  String get assetTagSymbol => '記号';

  @override
  String get assetTagManga => 'マンガ';

  @override
  String get creativePanelFolderButton => 'フォルダ';

  @override
  String get creativePanelCreateButton => '新規';

  @override
  String get creativePanelImportButton => '読込';

  @override
  String get creativePanelFolderAllChip => '全て';

  @override
  String get creativePanelEditAction => '編集';

  @override
  String get toneTitle => 'トーン';

  @override
  String get toneEmpty => 'トーンがありません';

  @override
  String get toneSearchHint => 'トーン名で検索';

  @override
  String get toneEditTitle => 'トーンを編集';

  @override
  String get toneChangeTextureButton => 'テクスチャ画像を変更';

  @override
  String get toneCreateDialogTitle => '自作トーン';

  @override
  String toneImportFailedSnackbar(String error) {
    return 'トーンの読み込みに失敗しました: $error';
  }

  @override
  String toneExportFailedSnackbar(String error) {
    return 'トーンの書き出しに失敗しました: $error';
  }

  @override
  String get privacyPolicyScreenTitle => 'プライバシーポリシー';

  @override
  String get stampTitle => 'スタンプ';

  @override
  String get stampSearchHint => 'スタンプ名で検索';

  @override
  String get stampEmpty => 'スタンプがありません';

  @override
  String get stampCreateDialogTitle => '自作スタンプ';

  @override
  String stampExportFailedSnackbar(String error) {
    return 'スタンプの書き出しに失敗しました: $error';
  }

  @override
  String stampImportFailedSnackbar(String error) {
    return 'スタンプの読み込みに失敗しました: $error';
  }

  @override
  String get stampEditTitle => 'スタンプを編集';

  @override
  String get stampRotationLabel => '回転';

  @override
  String get stampPixelModeLabel => 'ドット絵モード';

  @override
  String get stampPixelModeHint => 'ドット絵風（モザイク＋色数削減）に加工して描画します';

  @override
  String get stampDensityLabel => '密度';

  @override
  String get stampScatterLabel => '散布';

  @override
  String get stampChangeImageButton => 'スタンプ画像を変更';

  @override
  String get themeSettingsTitle => 'テーマ・外観';

  @override
  String get themeColorCustomizeSection => 'カラーカスタマイズ';

  @override
  String get themeColorAccent => 'アクセントカラー';

  @override
  String get themeColorText => '本文・通常の文字色';

  @override
  String get themeColorButtonText => '色付き面の文字・アイコン色';

  @override
  String get themeAdvancedColors => '色の詳細設定';

  @override
  String get themeAdvancedColorsHint =>
      '基本色と同じ項目は、基本色を変えると一緒に変わります。個別の色を選ぶこともできます。';

  @override
  String get themeColorMenuText => 'メニュー・上部バーの文字色';

  @override
  String get themeColorSelectionText => '選択中の文字・アイコン色';

  @override
  String get themeColorPanelBg => 'パネル背景色';

  @override
  String get themeColorMenuBg => 'メニュー背景色';

  @override
  String get themeColorSelection => '選択色';

  @override
  String get themeColorUpdateMark => '更新マーク色';

  @override
  String get themeColorUpdateMarkHint => '更新の印と、気をつけてほしい知らせに使います。';

  @override
  String get themeColorWarning => '警告色';

  @override
  String get themeColorWarningHint => '削除など取り消せない操作と、保存できなかったときの知らせに使います。';

  @override
  String get themeResetConfirmTitle => 'テーマカラーをリセットしますか？';

  @override
  String get themeResetConfirmAction => 'リセット';

  @override
  String get themeUnreadableResetButton => '既定の配色に戻す';

  @override
  String get themeUnreadableResetDone => 'テーマを既定の配色に戻しました。';

  @override
  String get themePresetSection => 'テーマ一覧';

  @override
  String get themePresetInUseLabel => '使用中';

  @override
  String themePresetDuplicateName(String name) {
    return '$name (コピー)';
  }

  @override
  String get themeDuplicateAction => '複製';

  @override
  String themeAdoptColorsSnackbar(String name) {
    return '「$name」の配色を現在の色へ反映しました。カラーカスタマイズで変えても元のテーマはそのままです';
  }

  @override
  String themeEditPresetSnackbar(String name) {
    return '「$name」を編集対象にしました。カラーカスタマイズの変更はこのテーマへ保存されます';
  }

  @override
  String get themeExportMenuItem => '書き出し (.niatheme)';

  @override
  String themeExportFailedSnackbar(String error) {
    return '書き出しに失敗しました: $error';
  }

  @override
  String get themeImportSuccessSnackbar => '.niathemeを読み込みました';

  @override
  String get themeImportInvalidFile => 'テーマのファイルではないか、ファイルが壊れています。';

  @override
  String get themeImportMissingColors => 'テーマに必要な色や設定が不足しているか、形式が正しくありません。';

  @override
  String get themeImportLowContrast => '文字が見えにくいテーマを一覧に追加しました。現在の配色で表示しています。';

  @override
  String get themeImportReadFailed => 'テーマのファイルを読み込めませんでした。';

  @override
  String get themeSaveAsNewButton => '現在の設定を新しいテーマとして保存';

  @override
  String get themeImportButton => '.niathemeを読み込む';

  @override
  String get themePresetNameDialogTitle => 'テーマ名';

  @override
  String get themeDefaultPresetName => 'マイテーマ';

  @override
  String get onionSkinTitle => 'オニオンスキン';

  @override
  String get onionSkinPrevFrame => '前フレーム';

  @override
  String get onionSkinNextFrame => '後フレーム';

  @override
  String get onionSkinFrameInterval => 'フレーム間隔';

  @override
  String get onionSkinFadeByDistance => '近いほど濃く表示';

  @override
  String get onionSkinColorPickerTitle => '色を選択';

  @override
  String get onionSkinOnFixed => 'ON（固定）';

  @override
  String get onionSkinFrameCount => '表示枚数';

  @override
  String onionSkinFrameCountFixed(int count) {
    return '$count枚（固定）';
  }

  @override
  String get onionSkinColorLabel => '色';

  @override
  String get onionSkinOpacityLabel => '不透明度';

  @override
  String get onionSkinMoreColors => 'ほかの色';

  @override
  String get onionSkinFrameCountHint =>
      '表示枚数は設定の「パフォーマンス」で品質を「カスタム」にすると変えられます。';

  @override
  String get exportScreenTitle => '書き出し';

  @override
  String get exportPresetSection => 'プリセット';

  @override
  String get exportPresetStandard => '標準';

  @override
  String get exportPresetHighQuality => '高画質';

  @override
  String get exportPresetCustom => 'カスタム';

  @override
  String get exportAdvancedSettings => '詳細設定';

  @override
  String get exportFpsLabel => 'FPS';

  @override
  String exportFpsDiffersNote(int source, int output) {
    return '作品は$source fpsです。$output fpsで書き出すと、長さはそのままで、コマを繰り返したり間引いたりして合わせます（プレビューは$source fpsで再生します）。';
  }

  @override
  String exportUseWorkFps(int fps) {
    return '作品と同じ$fps fpsにする';
  }

  @override
  String exportPreviewAtFps(int fps) {
    return 'タイムラインで$fps fpsのプレビューを見る';
  }

  @override
  String get exportFormatSection => '形式';

  @override
  String get exportRangeSection => '書き出す範囲';

  @override
  String get exportRangeAllScenes => 'すべてのシーン';

  @override
  String get exportSizeQualitySection => '大きさ・画質';

  @override
  String get exportQualitySmall => 'ファイルを小さく';

  @override
  String get exportQualityHigh => 'きれいに';

  @override
  String get exportSequenceButton => 'フレームを連番の画像（PNG）で書き出す';

  @override
  String exportSequenceFolderName(String name) {
    return '$name（連番）';
  }

  @override
  String exportSequenceDone(int count, String folder) {
    return '連番の画像を$count枚書き出しました（作品一覧の「$folder」）。';
  }

  @override
  String get exportFormatMp4 => 'MP4';

  @override
  String get exportFormatMp4Subtitle => '完成した動画を投稿・共有する';

  @override
  String get exportFormatGif => 'GIF';

  @override
  String get exportFormatGifSubtitle => '音のない短いアニメをくり返し再生する';

  @override
  String get exportFormatWebmSubtitle => '背景を透明にして、別の映像に重ねる';

  @override
  String get exportFormatAvi => 'AVI';

  @override
  String get exportFormatAviSubtitle => 'AVI対応の編集ソフトで使う（Motion JPEG・背景あり）';

  @override
  String get exportStartButton => '書き出し開始';

  @override
  String get timelineHideEndCard => 'エンドマークを非表示';

  @override
  String get timelineShowEndCard => 'エンドマークを表示';

  @override
  String get exportCurrentConditions => '現在の条件で書き出す';

  @override
  String get exportRetryBenefits => '特典を再確認';

  @override
  String get exportBenefitsUnavailable => '特典を確認できませんでした。再確認するか、表示中の条件で書き出せます。';

  @override
  String get exportBenefitsChecking => '特典を確認中です。';

  @override
  String get exportFirst90Seconds => '先頭90秒を書き出す';

  @override
  String get premiumBannerFullExportTitle => '作品を全編書き出す';

  @override
  String get premiumBannerEndCardBody =>
      '公式エンドマークとGIFの隅のロゴの表示・非表示は、プレミアム会員またはエンドマーク編集の特典を利用中に設定できます。メイキング動画にも同じ設定が使われます。';

  @override
  String get premiumBannerWatermarkBody =>
      '自分のウォーターマークの追加・編集は、プレミアム会員またはウォーターマークの特典を利用中にできます。';

  @override
  String get premiumBannerToneCurveBody =>
      '描画フィルター・演出フィルターのトーンカーブで明るさや色を調整するには、プレミアム会員またはトーンカーブの特典が必要です。';

  @override
  String get premiumBannerLevelsBody =>
      '描画フィルター・演出フィルターのレベル補正で明暗の範囲を調整するには、プレミアム会員またはレベル補正の特典が必要です。';

  @override
  String get premiumBannerAutomationBody =>
      '自動操作の作成・編集・実行は、プレミアム会員または自動操作の特典を利用中にできます。';

  @override
  String get premiumBannerMembershipDetails => 'プレミアム会員の詳細を見る';

  @override
  String get premiumBannerBenefitDetails => '特典の詳細を見る';

  @override
  String get premiumPackHalfPrice => 'コンプリートパックなら単品合計の半額';

  @override
  String get premiumPackPriceBasis => '同じ期間の特典を1つずつ交換した場合の合計との比較です。';

  @override
  String get exportKeepsPlaybackTime => '書き出しFPSを変えても作品の再生時間を維持します。';

  @override
  String get exportLongProjectNote =>
      '90秒を超える作品の全編書き出しにはプレミアムまたは最大尺の特典が必要です。先頭の90秒を書き出すこともできます。';

  @override
  String exportOutputWithoutEndCard(String duration) {
    return '本編 $duration（エンドマークなし）';
  }

  @override
  String exportOutputWithEndCard(String duration) {
    return '本編 $duration  +  NIARIMエンドマーク（5秒）';
  }

  @override
  String exportOutputWithCornerLogo(String duration) {
    return '本編 $duration（隅にNIARIMのロゴ）';
  }

  @override
  String get exportProjectNotFoundError => 'プロジェクトが見つかりません';

  @override
  String get exportFailedTitle => '書き出しできませんでした';

  @override
  String exportFailedError(String error) {
    return '書き出し失敗: $error';
  }

  @override
  String get exportInProgressTitle => '書き出し中';

  @override
  String get exportGifEncoding => 'GIFを生成しています';

  @override
  String get exportStageFrames => 'コマを描いています';

  @override
  String get exportStageMixingAudio => '音声を合わせています';

  @override
  String get exportStageEncodingVideo => '動画を生成しています';

  @override
  String get exportGifSizeWarningTitle => 'GIFの容量が大きくなります';

  @override
  String exportGifSizeWarning(String size) {
    return 'GIFは容量が大きくなりやすく、この設定では約$sizeになる見込みです。大きさやFPSを下げると小さくなります。';
  }

  @override
  String get exportNoFrames => '書き出すコマがありません。コマを追加してから書き出してください。';

  @override
  String get exportPostToPlaza => '広場に投稿する';

  @override
  String get projectSaveFailedNotice => '作品を保存できませんでした。端末の空き容量を確認してください。';

  @override
  String get projectSaveFailedNoSpace =>
      '空き容量が足りず、作品を保存できませんでした。不要なファイルを削除して空き容量を増やしてください。';

  @override
  String get canvasEditMenuExportSubtitle => 'MP4・GIFなどで書き出す';

  @override
  String get exportCancelledSnackbar => '書き出しをキャンセルしました';

  @override
  String get exportCancelHint => '最終処理中のため、完了後にキャンセルを反映します';

  @override
  String get exportOutdatedAutofillTitle => '自動塗りが最新ではありません';

  @override
  String get exportOutdatedAutofillBody => '更新されていない自動塗りレイヤーがあります。このまま書き出しますか？';

  @override
  String get exportContinueButton => '続行';

  @override
  String get exportCompleteTitle => '書き出し完了';

  @override
  String exportCompleteFramesBody(int count) {
    return '$count フレームの書き出しが完了しました。';
  }

  @override
  String exportSoundsLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '音声$count件を書き出しに入れられませんでした（素材のファイルが無い・読めない）。映像はそのまま書き出しました。',
    );
    return '$_temp0';
  }

  @override
  String exportVideosLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '動画素材$count件の映像を書き出しに入れられませんでした（素材のファイルが無い・読めない）。その部分には何も描かずに書き出しました。',
    );
    return '$_temp0';
  }

  @override
  String get exportSaveLocationHint =>
      '書き出した作品はホームの「作品一覧」でプロジェクト名から探せます。写真アプリに保存したり、ほかのアプリで開いたりするには「共有」を選んでください。';

  @override
  String get exportOpenWorks => '作品一覧を開く';

  @override
  String get exportBackToProjectsButton => 'プロジェクト一覧へ戻る';

  @override
  String get exportBackToTimelineButton => 'タイムラインへ戻る';

  @override
  String get exportAnotherButton => '続けて書き出す';

  @override
  String get newProjectScreenTitle => '新規プロジェクト';

  @override
  String get newProjectDefaultName => '新規プロジェクト';

  @override
  String get newProjectNameLabel => 'プロジェクト名';

  @override
  String get newProjectSizeLabel => 'サイズ';

  @override
  String get newProjectPresetFullHd => 'Full HD (16:9・YouTube等横動画向け)';

  @override
  String get newProjectPresetHd => 'HD (16:9・軽量版)';

  @override
  String get newProjectPresetSquare => '1:1 スクエア (Twitter/Instagram投稿向け)';

  @override
  String get newProjectPresetVertical => '9:16 縦型 (YouTubeショート/リール・ストーリーズ向け)';

  @override
  String get newProjectPresetPortrait => '4:5 縦長 (Instagramフィード投稿向け)';

  @override
  String get newProjectPresetAnalog => '4:3 (アナログ放送比率)';

  @override
  String get newProjectPresetQvga => 'QVGA (4:3・小さいサイズ)';

  @override
  String get newProjectPresetLight => '軽量 (4:3・一番小さいサイズ)';

  @override
  String get newProjectCustomSize => 'カスタム';

  @override
  String get newProjectMaxEdgeHint => '長辺は最大1920pxまで指定できます';

  @override
  String get newProjectWidthLabel => '幅(px)';

  @override
  String get newProjectHeightLabel => '高さ(px)';

  @override
  String get newProjectWidthShort => '幅';

  @override
  String get newProjectHeightShort => '高さ';

  @override
  String get newProjectSizePresetManageButton => 'サイズ設定';

  @override
  String get newProjectSaveCustomSizeButton => 'このサイズを保存する';

  @override
  String get newProjectSaveCustomSizeDialogTitle => 'サイズ名を入力';

  @override
  String get newProjectSaveCustomSizeNameLabel => 'サイズ名';

  @override
  String get newProjectSaveCustomSizeSavedSnackbar => 'サイズを保存しました';

  @override
  String get canvasSizePresetManageScreenTitle => 'サイズ設定';

  @override
  String get canvasSizePresetEmpty => '保存されたサイズはありません';

  @override
  String get canvasSizePresetEmptyHint =>
      '新規プロジェクト画面でカスタムサイズを指定し、「このサイズを保存する」から追加できます';

  @override
  String get canvasSizePresetEditDialogTitle => 'サイズを編集';

  @override
  String newProjectDurationLabel(String max) {
    return '長さ（最大$max）';
  }

  @override
  String newProjectDurationLabelWithPremiumHint(String max) {
    return '長さ（最大$max・プレミアムか最大尺の特典で2時間）';
  }

  @override
  String newProjectDurationSeconds(int n) {
    return '$n秒';
  }

  @override
  String get newProjectDurationUnit => '秒';

  @override
  String newProjectDurationHms(int h, int m, int s) {
    return '$h時間$m分$s秒';
  }

  @override
  String newProjectDurationHm(int h, int m) {
    return '$h時間$m分';
  }

  @override
  String newProjectDurationH(int h) {
    return '$h時間';
  }

  @override
  String newProjectDurationMs(int m, int s) {
    return '$m分$s秒';
  }

  @override
  String newProjectDurationM(int m) {
    return '$m分';
  }

  @override
  String get newProjectBackgroundColorLabel => '背景色';

  @override
  String get newProjectDrawingAreaTitle => '描画領域を広くする';

  @override
  String get newProjectDrawingAreaSubtitle => '書き出し範囲外にも描画できる領域を追加します';

  @override
  String get newProjectScaleLabel => '倍率';

  @override
  String newProjectScaleValue(String value) {
    return '$value倍';
  }

  @override
  String newProjectDrawableAreaInfo(String width, String scale, String result) {
    return '描画可能範囲: $width×$scale = $result';
  }

  @override
  String newProjectTotalFrames(int count) {
    return '総フレーム数: $count';
  }

  @override
  String newProjectExportSizeInfo(String size) {
    return '書き出しサイズ: $size';
  }

  @override
  String newProjectDrawingAreaInfo(String size) {
    return '描画領域: $size';
  }

  @override
  String get colorPickerTitle => '色選択';

  @override
  String get colorPickerWheelTab => 'カラーサークル';

  @override
  String get colorPickerSlidersTab => 'スライダー';

  @override
  String get colorPickerOpacityLabel => '不透明度';

  @override
  String get colorPickerHexCopiedSnackbar => 'HEXをコピーしました';

  @override
  String get colorPickerRecentColorsLabel => '最近使った色';

  @override
  String get colorPickerRecentColorsEmpty => 'まだありません';

  @override
  String get colorPickerPaletteLabel => 'パレット';

  @override
  String get colorPickerNewPaletteTooltip => '新しいパレット';

  @override
  String get colorPickerManagePaletteTooltip => 'パレット管理';

  @override
  String get colorPickerPaletteEmptyHint => '色がまだありません。「＋」で現在の色を追加できます。';

  @override
  String get colorPickerPaletteLongPressHint => '長押しで削除できます';

  @override
  String get colorPickerAddCurrentColorButton => '現在の色をパレットに追加';

  @override
  String get colorPickerPaletteNameLabel => 'パレット名';

  @override
  String get colorPickerDefaultPaletteName => 'マイパレット';

  @override
  String get colorPickerFavoriteAdd => 'お気に入り登録';

  @override
  String get colorPickerFavoriteRemove => 'お気に入り解除';

  @override
  String get penSubToolTabBrush => 'ブラシ';

  @override
  String get penSubToolTabTone => 'トーン';

  @override
  String get penSubToolTabStamp => 'スタンプ';

  @override
  String get penSubToolTabLassoFill => '投げ縄塗り';

  @override
  String get penSubToolToneTooltipMessage => 'トーンを選ぶと、バケツやペンでアミトーン柄を塗れます。';

  @override
  String get penSubToolStampTooltipMessage =>
      '決まった形のスタンプを配置できます。長押しで回転・密度などを設定できます。';

  @override
  String penSubToolBrushSizeOpacity(int size, int opacity) {
    return '${size}px · $opacity%';
  }

  @override
  String get brushSearchHint => 'ブラシ名で検索';

  @override
  String get brushEmpty => 'ブラシがありません';

  @override
  String get brushCreateDialogTitle => '自作ブラシ';

  @override
  String brushExportFailedSnackbar(String error) {
    return 'ブラシの書き出しに失敗しました: $error';
  }

  @override
  String get brushSettingsSizeLabel => 'サイズ';

  @override
  String get brushSettingsOpacityLabel => '不透明度';

  @override
  String get brushSettingsSpacingLabel => '間隔';

  @override
  String get brushSettingsBlurRadiusLabel => 'ぼかし半径';

  @override
  String get brushSettingsPixelModeTitle => 'ドット絵モード';

  @override
  String get brushSettingsFadeModeTitle => 'フェード';

  @override
  String get brushSettingsFadeOff => 'OFF';

  @override
  String get brushSettingsFadeWeak => '弱';

  @override
  String get brushSettingsFadeMedium => '中';

  @override
  String get brushSettingsFadeStrong => '強';

  @override
  String get brushSettingsFadeCustom => 'カスタム';

  @override
  String get brushSettingsFadeStartValueLabel => '開始値(%)';

  @override
  String get brushSettingsFadeEndValueLabel => '終了値(%)';

  @override
  String get brushSettingsFadeDistanceLabel => '距離(px)';

  @override
  String get brushSettingsTaperModeTitle => '入り抜き';

  @override
  String get brushSettingsTaperStartValueLabel => '入りの太さ(%)';

  @override
  String get brushSettingsTaperStartDistanceLabel => '入りの距離(px)';

  @override
  String get brushSettingsTaperEndValueLabel => '抜きの太さ(%)';

  @override
  String get brushSettingsTaperEndDistanceLabel => '抜きの距離(px)';

  @override
  String get brushSettingsStrokeDecayTitle => 'ストローク減衰';

  @override
  String get brushSettingsStrokeDecaySubtitle => '描き続けるほど不透明度が下がる';

  @override
  String get brushSettingsMixingTitle => '混色モード';

  @override
  String get brushSettingsMixingOff => 'デジタル';

  @override
  String get brushSettingsMixingOil => '油彩風混色';

  @override
  String get brushSettingsMixingWatercolor => '水彩風混色';

  @override
  String get brushSettingsMixingBrightnessCorrection => '輝度の補正';

  @override
  String get brushSettingsMixingAmount => '混色度合い';

  @override
  String get brushSettingsMixingStretch => '色延び';

  @override
  String get brushSettingsMixingWater => '水分量';

  @override
  String get brushSettingsMixingPigment => '絵具量';

  @override
  String get brushSettingsMixingBleed => 'にじみ';

  @override
  String get brushSettingsMixingTexture => 'むら';

  @override
  String get brushSettingsMixingSoftEdge => '境界のぼかし';

  @override
  String get brushSettingsMixingOilHint => '下の色と絵の具のように混ざり、拾った色を引きずって伸ばします。';

  @override
  String get brushSettingsMixingWatercolorHint =>
      '選んだ色で塗り、下に色があれば透明な絵の具のように重なって混ざります。ペンを離すと乾いて、筆の外へにじみます。水分量を多くすると、薄く透けて下の色となじみ、広くにじみます。少なくすると、くっきり塗れて混ざりにくく、ほとんど広がりません。縁に色を溜めるときは、描画フィルター「水彩境界」をかけます。';

  @override
  String get projectDetailNotFoundTitle => 'プロジェクト';

  @override
  String get projectDetailNotFoundBody => 'プロジェクトが見つかりません';

  @override
  String get projectDetailFirstFrameTooltip => '先頭フレーム';

  @override
  String get projectDetailPrevFrameTooltip => '1フレーム戻る';

  @override
  String get projectDetailPauseTooltip => '一時停止';

  @override
  String get projectDetailPlayTooltip => '再生';

  @override
  String get projectDetailNextFrameTooltip => '1フレーム進む';

  @override
  String get projectDetailLastFrameTooltip => '最終フレーム';

  @override
  String get projectDetailFullscreenTooltip => 'プレビューを全画面表示';

  @override
  String get projectDetailFullscreenCloseTooltip => '全画面プレビューを閉じる';

  @override
  String get projectDetailStartEditButton => '編集開始';

  @override
  String get projectDetailTagsQuickAction => 'タグ';

  @override
  String get projectDetailShareQuickAction => '共有';

  @override
  String get projectDetailFavoriteRegistered => 'お気に入り\n登録済み';

  @override
  String get projectDetailFavoriteUnregistered => 'お気に入り\n未登録';

  @override
  String get projectDetailInfoSectionTitle => 'プロジェクト情報';

  @override
  String get projectDetailInfoExportSize => '書き出しサイズ';

  @override
  String get projectDetailInfoDrawingArea => '描画領域';

  @override
  String projectDetailInfoDrawingAreaValue(String size, String scale) {
    return '$size  ($scale)';
  }

  @override
  String get projectDetailInfoTotalFrames => '総フレーム数';

  @override
  String get projectDetailInfoWorkTime => '制作時間';

  @override
  String get projectDetailInfoLastSaved => '最終保存';

  @override
  String get projectDetailInfoSize => '容量';

  @override
  String get projectDetailAddTagHint => 'タグを追加';

  @override
  String projectDetailNiashareFailedSnackbar(String error) {
    return '.niashareの作成に失敗しました: $error';
  }

  @override
  String projectNiashareSavedNotShared(String reason) {
    return '共有ファイルを作成し、「共有」の「自分が作成したもの」に保存しました。$reason';
  }

  @override
  String get projectDetailTrashMenuItem => 'ゴミ箱へ移動';

  @override
  String get commonOff => 'OFF';

  @override
  String get perfSettingsScreenTitle => 'パフォーマンス設定';

  @override
  String get perfSettingsQualitySection => '品質設定';

  @override
  String get perfSettingsQualityLow => '低品質';

  @override
  String get perfSettingsQualityMedium => '中品質';

  @override
  String get perfSettingsQualityHigh => '高品質';

  @override
  String get perfSettingsQualityCustom => 'カスタム';

  @override
  String get perfSettingsQualityDescLow => '動作を軽くしたい端末向け（オニオン前後1枚・スロット5件）';

  @override
  String get perfSettingsQualityDescMedium => '標準的な端末向け（オニオン前後3枚・スロット10件）';

  @override
  String get perfSettingsQualityDescHigh => '快適な動作に余裕のある端末向け（オニオン前後5枚・ツリー方式）';

  @override
  String get perfSettingsQualityDescCustom => '各項目を個別設定';

  @override
  String get perfSettingsCapacitySection => '容量・動作に関わる設定';

  @override
  String get perfSettingsUndoLimitTitle => 'Undo回数';

  @override
  String get perfSettingsUndoLimitSubtitle => '多いほどメモリを消費する';

  @override
  String perfSettingsUndoLimitValue(int n) {
    return '$n回';
  }

  @override
  String get perfSettingsTrashAutoDeleteTitle => 'ゴミ箱の自動削除';

  @override
  String get perfSettingsTrashAutoDeleteSubtitle => 'ゴミ箱の作品・ファイルの保持期間';

  @override
  String perfSettingsTrashApplyConfirm(int count) {
    return 'この設定を適用すると、期限切れの項目$count件を今すぐ完全に削除します。削除した項目は元に戻せません。';
  }

  @override
  String perfSettingsTrashApplied(int count) {
    return '期限切れの項目$count件を完全に削除しました。';
  }

  @override
  String homeTrashDaysUntilPermanentDelete(int days) {
    return '自動削除まで$days日';
  }

  @override
  String get perfSettingsTrashAutoDeleteOff => 'OFF';

  @override
  String perfSettingsTrashAutoDeleteValue(int n) {
    return '$n日';
  }

  @override
  String get perfSettingsCurrentSettingsSection => '現在の設定';

  @override
  String get perfSettingsTiltLabel => '傾き検知';

  @override
  String get perfSettingsTiltOn => 'ON';

  @override
  String get perfSettingsTiltOff => 'OFF';

  @override
  String get perfSettingsOnionPrevLabel => 'オニオンスキン（前）';

  @override
  String get perfSettingsOnionNextLabel => 'オニオンスキン（後）';

  @override
  String perfSettingsOnionFrameCountValue(int n) {
    return '$n枚';
  }

  @override
  String get perfSettingsSaveModeLabel => '保存方式';

  @override
  String get perfSettingsSlotCountLabel => 'スロット数';

  @override
  String perfSettingsSlotCountValue(int n) {
    return '$n件';
  }

  @override
  String get perfSettingsResetButton => '初期値に戻す';

  @override
  String get perfSettingsCopyPresetButton => 'プリセットからコピー';

  @override
  String get perfSettingsTiltSwitchTitle => 'ペンの傾きをブラシに反映';

  @override
  String get perfSettingsShowPrevOnionTitle => '前フレームを表示';

  @override
  String get perfSettingsOnionCountPrevLabel => 'オニオンスキン枚数（前）';

  @override
  String get perfSettingsShowNextOnionTitle => '後フレームを表示';

  @override
  String get perfSettingsOnionCountNextLabel => 'オニオンスキン枚数（後）';

  @override
  String get perfSettingsSaveModeSlot => 'スロット方式';

  @override
  String get perfSettingsSaveModeTree => 'ツリー方式';

  @override
  String get perfSettingsResetDialogTitle => 'カスタム品質設定を初期値に戻しますか？';

  @override
  String perfSettingsResetDialogBody(String preset) {
    return '初期値は、初回起動時に端末性能から自動判定された「$preset」の設定になります。';
  }

  @override
  String get perfSettingsResetConfirmButton => '戻す';

  @override
  String get perfSettingsCopyPresetDialogTitle => 'コピーするプリセットを選択';

  @override
  String get perfSettingsCopyPresetDialogBody => 'カスタム設定へコピーするプリセットを選択してください。';

  @override
  String get perfSettingsCopyDescLow => '前後1枚表示・軽量動作';

  @override
  String get perfSettingsCopyDescMedium => '前後3枚表示・標準';

  @override
  String get perfSettingsCopyDescHigh => '前後5枚表示・高品質';

  @override
  String get filterPanelTitle => 'フィルター';

  @override
  String filterPanelTitleBulk(int count) {
    return 'フィルター（$countフレームへ一括適用）';
  }

  @override
  String get filterSearchClear => '検索をクリア';

  @override
  String get filterSearchHint => 'フィルター検索';

  @override
  String get filterNameGaussianBlur => 'ガウスぼかし';

  @override
  String get filterNameLensBlur => 'レンズぼかし';

  @override
  String get filterNameAnimeStyle => 'アニメ風加工';

  @override
  String get filterNameOutline => '縁取り';

  @override
  String get filterNameInvert => '色反転';

  @override
  String get filterNameToneCurve => 'トーンカーブ';

  @override
  String get filterNameLevels => 'レベル補正';

  @override
  String get filterNameSharpen => 'シャープ';

  @override
  String get filterNameUnsharpMask => 'アンシャープマスク';

  @override
  String get filterSharpenStrength => 'シャープの強さ';

  @override
  String get filterUnsharpAmount => 'かかり具合';

  @override
  String get filterNameVignette => '周辺減光';

  @override
  String get filterVignetteRange => '範囲';

  @override
  String get filterVignetteDensity => '濃さ';

  @override
  String get filterVignetteHint => '範囲：四隅から中心へ向かってどこまで暗くするか。濃さ：四隅の暗さ。';

  @override
  String get filterVignetteColor => '減光色';

  @override
  String get filterNameNoise => 'フィルムグレイン';

  @override
  String get filterNoiseStrength => '粒子の強さ';

  @override
  String get filterNameRetroAnime => 'レトロアニメ';

  @override
  String get filterNameCrt => 'ブラウン管';

  @override
  String get filterRetroStrength => '強さ';

  @override
  String get filterCrtScreenStrength => '走査線・蛍光体の濃さ';

  @override
  String get filterCrtAberration => '色ずれの強さ';

  @override
  String get filterCrtBleed => 'にじみの強さ';

  @override
  String filterOutlineLayerNameSuffix(String name) {
    return '$name（縁取り）';
  }

  @override
  String get filterStrengthBlurRadius => '強さ（ぼかし半径）';

  @override
  String get filterColorLevels => '色数';

  @override
  String get filterEdgeStrength => '線の濃さ';

  @override
  String get filterAnimeBorderWidth => '境界線の太さ';

  @override
  String get filterAnimeBorderThreshold => '色の違いの閾値';

  @override
  String get filterAnimeBorderHint => '色の差がこの閾値以上の境目に、暗い側へ線を引きます。太さ0で線なし。';

  @override
  String get filterOutlineColor => '縁取り色';

  @override
  String get filterOutlineWidth => '縁取り線幅';

  @override
  String get filterOutlineErosion => '内側への食い込み（0で元の輪郭の外側だけ）';

  @override
  String get filterToneCurveLinear => '標準';

  @override
  String get filterToneCurveBrighten => '明るく';

  @override
  String get filterToneCurveDarken => '暗く';

  @override
  String get filterToneCurveHighContrast => 'コントラスト強';

  @override
  String get filterToneCurveLowContrast => 'コントラスト弱';

  @override
  String get filterToneCurveInvert => '反転';

  @override
  String get filterToneCurveHint =>
      '曲線の何もない所をタップすると点を追加、点をドラッグすると動かせます。両端以外の点は長押しで削除できます。R・G・Bは色ごとのカーブで、RGBのカーブの後にかかります。';

  @override
  String get filterToneCurveResetChannel => 'チャンネルをリセット';

  @override
  String get filterLevelsInputBlack => '入力：黒';

  @override
  String get filterLevelsInputWhite => '入力：白';

  @override
  String get filterLevelsGamma => 'ガンマ';

  @override
  String get filterLevelsOutputBlack => '出力：黒';

  @override
  String get filterLevelsOutputWhite => '出力：白';

  @override
  String get filterLevelsHint =>
      'R・G・Bは色ごとの補正で、RGBの補正の後にかかります。ガンマは中間の明るさを変えます（1より大きいと明るく、小さいと暗く）。';

  @override
  String get filterApplied => 'フィルターを適用しました';

  @override
  String get filterApplyButton => '適用';

  @override
  String filterApplyBulkButton(int count) {
    return '$countフレームへ適用';
  }

  @override
  String get filterEmpty => 'フィルターがありません';

  @override
  String get filterNoMatch => '条件に合うフィルターはありません';

  @override
  String get filterShowAll => 'すべて表示';

  @override
  String get filterReorder => '並べ替え';

  @override
  String get filterReorderDone => '並べ替えを終える';

  @override
  String get filterReorderReset => '最初の並びに戻す';

  @override
  String get filterReorderHint => '行の右のつまみをドラッグして並べ替えます。';

  @override
  String get filterApplyingTitle => 'フィルター適用中';

  @override
  String filterApplyingSubtitle(String name, int count) {
    return '$name　$countフレーム';
  }

  @override
  String get projectListNewFolderTitle => '新規フォルダ';

  @override
  String get projectListFolderHint => '同じ作品の複数話数やシリーズをまとめる場合にも使えます';

  @override
  String get projectListEmptyTitle => 'プロジェクトがありません';

  @override
  String get projectListEmptyHint => '＋ ボタンから新規作成';

  @override
  String get projectListOpenAction => '開く';

  @override
  String get projectListCreateShareAction => 'プロジェクトを共有';

  @override
  String get projectListEditFolderAction => '名前・色を編集';

  @override
  String get projectListDeleteFolderConfirmTitle => 'フォルダを削除しますか？';

  @override
  String get projectListFolderRootOption => 'フォルダなし（ルート）';

  @override
  String get projectListEditFolderTooltip => 'フォルダを編集';

  @override
  String get projectListCreateFolderAction => '新規フォルダを作成';

  @override
  String get projectListFolderColorLabel => 'フォルダ色';

  @override
  String get projectListMaterialIncludeTitle => '素材の同梱';

  @override
  String get projectListMaterialIncludeHint => '同梱しない場合、受信側で不足素材の警告が表示されます。';

  @override
  String get projectListMaterialImage => '画像';

  @override
  String get projectListMaterialVideo => '動画';

  @override
  String get projectListMaterialAudio => '音声';

  @override
  String get projectListShareFontNamesHint =>
      '使用中の追加フォントは名前だけを共有します。受け取った端末では、フォントを別途追加してください。';

  @override
  String get projectListIncludeAutofillPresets => '自動塗り設定を含める';

  @override
  String projectListIncludeAutofillPresetsHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'この作品で使っている自動塗り設定（$count件）も一緒に渡します。受け取った人はパーツの割り当てを付け直さずに色を決めて自動塗りできます。',
    );
    return '$_temp0';
  }

  @override
  String get blendModeNormal => '通常';

  @override
  String get blendModeMultiply => '乗算';

  @override
  String get blendModeScreen => 'スクリーン';

  @override
  String get blendModeOverlay => 'オーバーレイ';

  @override
  String get blendModeAddition => '加算・発光';

  @override
  String get blendModeSubtract => '減算';

  @override
  String get blendModeDarken => '比較（暗）';

  @override
  String get blendModeLighten => '比較（明）';

  @override
  String get blendModeColorBurn => '焼き込みカラー';

  @override
  String get blendModeColorDodge => '覆い焼きカラー';

  @override
  String get blendModeHardLight => 'ハードライト';

  @override
  String get blendModeSoftLight => 'ソフトライト';

  @override
  String get blendModeDifference => '差の絶対値';

  @override
  String get blendModeHue => '色相';

  @override
  String get blendModeSaturation => '彩度';

  @override
  String get blendModeColor => 'カラー';

  @override
  String get blendModeLuminosity => '輝度';

  @override
  String get blendModeLinearBurn => '焼き込み（リニア）';

  @override
  String get blendModeLinearDodge => '覆い焼き（リニア）';

  @override
  String get blendModeVividLight => 'ビビッドライト';

  @override
  String get blendModeLinearLight => 'リニアライト';

  @override
  String get blendModePinLight => 'ピンライト';

  @override
  String get blendModeHardMix => 'ハードミックス';

  @override
  String get blendModeExclusion => '除外';

  @override
  String get blendModeDivide => '除算';

  @override
  String get autofillLineColorModeSpecified => '指定色';

  @override
  String get autofillLineColorModeSameAsFill => '塗り色と同じ';

  @override
  String get autofillLineColorModeTraceAdjust => '色トレス・線画馴染ませ';

  @override
  String get autofillGradientTypeLinear => '直線';

  @override
  String get autofillGradientTypeRadialCenterOut => '放射：中央→外側';

  @override
  String get autofillGradientTypeRadialOutCenter => '放射：外側→中央';

  @override
  String get autofillSampleGray => 'グレー単色の下塗り';

  @override
  String get autofillSampleLead => '主人公';

  @override
  String get autofillSampleHeroine => 'ヒロイン';

  @override
  String get autofillSamplePartUnderpaint => '下塗り';

  @override
  String get autofillSamplePartHair => '髪';

  @override
  String get autofillSamplePartSkin => '肌';

  @override
  String get autofillSamplePartTop => 'トップス';

  @override
  String get autofillSamplePartBottom => 'ボトムス';

  @override
  String get autofillSamplePartShoes => 'シューズ';

  @override
  String get autofillSamplePartRibbon => 'リボン';

  @override
  String get autofillSamplePartEyeWhite => '白目';

  @override
  String get autofillSamplePartPupil => '瞳孔';

  @override
  String get autofillSamplePartIris => '瞳';

  @override
  String get autofillSamplePartCatchlight => '瞳キャッチライト';

  @override
  String autofillSamplePartShadow(String part, int number) {
    return '$part$number影';
  }

  @override
  String autofillSamplePartHighlight(String part) {
    return '$partハイライト';
  }

  @override
  String get autofillPresetScreenTitle => '自動塗り設定';

  @override
  String get autofillPresetSearchHint => '設定を検索';

  @override
  String get autofillPresetEmptyFavorites => 'お気に入りの設定がありません';

  @override
  String get autofillPresetEmpty => '設定がありません';

  @override
  String get autofillPresetEmptyHint => '右下の＋から作成できます';

  @override
  String autofillPresetPartsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countパーツ',
    );
    return '$_temp0';
  }

  @override
  String get autofillPresetNewDialogTitle => '新規作成';

  @override
  String get autofillPresetNameLabel => '設定名';

  @override
  String get autofillPresetRenameDialogTitle => '設定名を変更';

  @override
  String autofillPresetDeleteConfirmTitle(String name) {
    return '「$name」を削除しますか？';
  }

  @override
  String get autofillFabImportOption => '読み込み';

  @override
  String get autofillPresetExportMenuItem => '書き出し (.niafill)';

  @override
  String autofillPresetImportSuccessSnackbar(int count) {
    return '$count件のプリセットを読み込みました';
  }

  @override
  String autofillPresetImportFailedSnackbar(String error) {
    return '読み込みに失敗しました: $error';
  }

  @override
  String get autofillShareConflictTitle => '自動塗り設定の内容が違います';

  @override
  String autofillShareConflictBody(String name) {
    return '受け取った「$name」と同じ自動塗り設定がこの端末にありますが、色などの内容が違います。どちらにするか選んでください。';
  }

  @override
  String get autofillShareConflictOverwrite => '上書きして更新';

  @override
  String get autofillShareConflictOverwriteHint =>
      'この端末の設定を、受け取った内容に置き換えます。線画レイヤーのパーツの割り当てはそのままで、次に自動塗りを実行すると新しい色で塗られます。受け取った設定に無いこの端末のパーツは消さずに残します。';

  @override
  String get autofillShareConflictAddNew => '別の設定として追加';

  @override
  String get autofillShareConflictAddNewHint =>
      'この端末の設定はそのまま残し、受け取った内容を新しい設定として追加します。';

  @override
  String get autofillShareConflictAddNewWorkHint =>
      '受け取った作品の線画レイヤーは追加した設定のパーツを使います。';

  @override
  String autofillPresetExportFailedSnackbar(String error) {
    return '書き出しに失敗しました: $error';
  }

  @override
  String autofillPresetDuplicateName(String name) {
    return '$name (コピー)';
  }

  @override
  String get autofillPartSearchHint => 'パーツ名で検索';

  @override
  String autofillPartUnconfiguredBanner(int count, String names) {
    return '未設定のパーツが$count件あります：$names（トーン未選択）';
  }

  @override
  String autofillDeleteUsage(int projects, int layers) {
    return '$projects件の作品の線画レイヤー$layers件で使用中です。これらのレイヤーで自動塗りを実行するには、別のパーツを割り当ててください。';
  }

  @override
  String get autofillPartEmpty => 'パーツがありません\n＋ボタンで追加してください';

  @override
  String get autofillPartToneUnselected => 'トーンが未選択です';

  @override
  String get autofillPartAddDialogTitle => 'パーツ追加';

  @override
  String get autofillPartNameLabel => 'パーツ名';

  @override
  String get autofillPartAddButton => '追加';

  @override
  String get autofillPartRenameDialogTitle => 'パーツ名変更';

  @override
  String autofillPartDetailDialogTitle(String name) {
    return '$nameの詳細設定';
  }

  @override
  String get autofillPartFillColorLabel => '塗り色';

  @override
  String get autofillPartSelectColorButton => '色を選択';

  @override
  String get autofillPartOutlineLabel => '指定色で縁取り';

  @override
  String get autofillPartOutlineWidthName => '縁取り太さ';

  @override
  String get autofillPartLineGapName => '線画と塗りの隙間を埋める';

  @override
  String get autofillPartLineGapHint =>
      '大きいほど線の薄いふちの下まで塗り、線画と塗りの間の隙間が小さくなります（縁取りや、塗り色と同じ線画色のときに見える隙間の調整用）。';

  @override
  String get fillJoinOpenStrokesTitle => '途切れた線をつないで塗る';

  @override
  String get fillJoinOpenStrokesHint =>
      '線の端が離れて囲みが閉じていないときや、ほかの線の少し手前で止まっているときに、線の端をその向きと曲がり具合のまま延ばし、ぶつかる所までつないでから塗ります。延ばしてもぶつからないときは、すき間をまっすぐつなぎます。離れた所にある別の線どうしはつなぎません。つなぐのは塗る範囲を決めるときだけで、描いた線は変わりません。';

  @override
  String get lassoFillLineGapLabel => '線画と塗りの隙間を埋める';

  @override
  String get lassoFillLineGapHint =>
      '大きいほど線の薄いふちの下まで塗ります。0では少しでも色のある所を線とみなします。';

  @override
  String get autofillEyedropperFromThumbnailButton => '画像からスポイト';

  @override
  String get autofillEyedropperDialogTitle => '画像から色を拾う';

  @override
  String get autofillEyedropperDialogHint => '画像をタップして色を選択してください';

  @override
  String get autofillEyedropperPickedLabel => '選択した色';

  @override
  String get autofillEyedropperImageLoadFailedSnackbar => '画像を読み込めませんでした';

  @override
  String get autofillThumbnailMenuItem => 'サムネイル画像設定';

  @override
  String get autofillThumbnailLoadButton => '画像読み込み';

  @override
  String get autofillThumbnailDeleteButton => 'サムネイル画像削除';

  @override
  String get autofillThumbnailDeleteConfirmTitle => 'サムネイル画像を削除しますか？';

  @override
  String get autofillThumbnailDeleteConfirmBody => '削除すると既定のパーツ色表示（最大4色）に戻ります。';

  @override
  String get autofillThumbnailCropDialogTitle => 'サムネイル画像を調整';

  @override
  String get autofillThumbnailCropDialogHint => 'ドラッグで位置調整、ピンチで拡大縮小、2本指で回転できます';

  @override
  String get autofillThumbnailCropLoadFailed => '画像を読み込めませんでした。別の画像でお試しください。';

  @override
  String get autofillThumbnailSetSnackbar => 'サムネイル画像を設定しました';

  @override
  String get autofillPartGradientSetButton => 'グラデーション設定';

  @override
  String get autofillPartGradientEditButton => 'グラデーション編集';

  @override
  String get autofillPartFillOpacityName => '不透明度（塗りレイヤー）';

  @override
  String get autofillPartLineColorLabel => '線画色';

  @override
  String get autofillPartTraceHueName => '色相';

  @override
  String get autofillPartTraceSaturationName => '彩度';

  @override
  String get autofillPartTraceLightnessName => '明度';

  @override
  String get autofillPartLineOpacityName => '不透明度（線画レイヤー）';

  @override
  String get autofillPartToneLabel => 'トーン';

  @override
  String get autofillPartUseToneCheckbox => 'トーンを使用';

  @override
  String get autofillPartBlendModeLabel => 'ブレンドモード';

  @override
  String get autofillPartApplyButton => '適用';

  @override
  String autofillPartGradientDialogTitle(String name) {
    return '$nameのグラデーション';
  }

  @override
  String get autofillPartGradientTypeLabel => '種類';

  @override
  String get autofillPartGradientTypeInfo =>
      '直線：指定した角度に沿って色が変化します。放射：中央→外側は中心から外側へ、外側→中央は逆に外側から中心へ色が変化します。';

  @override
  String get autofillPartGradientFeatherInfo =>
      '0%にすると隣り合う色の境界がくっきり分かれます。100%にすると隣の色の端まで完全になめらかに混ざります。';

  @override
  String get autofillLineColorModeTraceAdjustInfo =>
      '元の線の色を保ったまま、色相・彩度・明度をずらして少しだけ色味を変える機能です。線を単色で塗りつぶすのではなく、線画の濃淡を活かしたい場合に使います。';

  @override
  String autofillPartGradientAngleLabel(int value) {
    return '角度: $value°';
  }

  @override
  String get autofillPartGradientAngleName => '角度';

  @override
  String get autofillPartGradientColorLabel => '色';

  @override
  String get autofillPartGradientAddColorButton => '色を追加';

  @override
  String get autofillPartGradientRemoveButton => 'グラデーション解除';

  @override
  String get autofillPartGradientFeatherName => 'ぼかしの強さ';

  @override
  String get autofillPartGradientDragHint => 'ドラッグ（右端のハンドル）で色の順番を入れ替えられます';

  @override
  String autofillPartGradientStopLabel(int value) {
    return '切り替え位置: $value%';
  }

  @override
  String get autofillPartGradientStopDragHint =>
      '▲をドラッグすると色の切り替え位置を調整できます。グラデーションはパーツの塗り範囲全体にかかります。';

  @override
  String get saveTreeScreenTitleTree => 'セーブツリー';

  @override
  String get saveTreeScreenTitleSlot => 'セーブスロット';

  @override
  String get timelineExportMenuItem => '書き出し';

  @override
  String get timelineExportFrameMenuItem => 'フレームを画像で書き出す';

  @override
  String get timelineExportFrameDialogTitle => 'フレームを画像で書き出す';

  @override
  String get timelineExportFrameDialogMessage =>
      '現在表示中のフレーム1枚を静止画として保存します。形式を選んでください。';

  @override
  String get timelineExportFramePngOption => 'PNGで保存';

  @override
  String get timelineExportFrameJpegOption => 'JPEGで保存';

  @override
  String timelineExportFrameSuccessSnackbar(String fileName) {
    return '$fileName として保存しました（作品一覧タブから確認できます）';
  }

  @override
  String get timelineExportFrameErrorSnackbar => 'フレームの書き出しに失敗しました';

  @override
  String get timelineDurationChangeMenuItem => '長さ変更';

  @override
  String get timelineCanvasSizeChangeMenuItem => 'キャンバスサイズ変更';

  @override
  String get timelineDurationFramesLabel => 'フレーム数';

  @override
  String get timelineDurationSecondsLabel => '秒数';

  @override
  String get timelineDurationShrinkConfirmTitle => '本当に短くしますか？';

  @override
  String get timelineDurationShrinkConfirmBody =>
      '短くすると、範囲外になるフレームとその描画・レイヤーが削除されます。削除しますか？';

  @override
  String get timelineCanvasSizeDragHint =>
      '枠内をドラッグして位置を、四隅をドラッグしてサイズを変更できます（元のサイズ付近でスナップします）';

  @override
  String get timelineCanvasSizeAngleLabel => '角度';

  @override
  String get saveTreeSaveAsChildHint => '選んでいる保存の続きとして保存します。';

  @override
  String get saveTreeSaveAsRootHint => 'ツリーのいちばん上に、新しい始まりとして保存します。';

  @override
  String get saveTreeCommentLabel => 'メモ';

  @override
  String get saveTreeCommentHint => '例：背景完成';

  @override
  String saveTreeSizeWarningSnackbar(String size) {
    return 'セーブツリーの容量が大きくなっています（約$size）。不要な保存データの削除をおすすめします。';
  }

  @override
  String get saveTreeDeleteFailedSnackbar => '保存データを削除できませんでした';

  @override
  String get saveTreeMemoNotSavedSnackbar => 'メモを保存できませんでした。空き容量などを確認してください';

  @override
  String saveTreeSaveFailedSnackbar(String error) {
    return '保存に失敗しました。空き容量などを確認してもう一度お試しください（$error）';
  }

  @override
  String get saveTreeSlotWriteTooltip => 'このスロットへ保存';

  @override
  String get saveTreeSlotLoadTooltip => 'このスロットから読み込む';

  @override
  String get saveTreeSlotDeleteTooltip => 'このスロットを削除';

  @override
  String saveTreeSlotSaveDialogTitle(int n) {
    return 'スロット$nに保存';
  }

  @override
  String saveTreeSlotOverwriteWarning(String date) {
    return '既存データ（$date）を上書きします。';
  }

  @override
  String get saveTreeRestoreAction => '読み込み';

  @override
  String get saveTreeTimelineActionChoiceBody =>
      'このセーブへ「上書き保存」するか、「ここから作業を再開」するか選んでください。';

  @override
  String get saveTreeOverwriteAction => '上書きする';

  @override
  String get saveTreeOverwriteConfirmBody =>
      'この保存データを今の作品で上書きします。前に保存した内容は消えます。よろしいですか？';

  @override
  String get saveTreeProjectDetailResumeBody =>
      'このセーブデータから作業を再開しますか？\n\n現在の作業は上書きされます。残すには、先に手動でセーブしてください。';

  @override
  String get saveTreeLoadFailedSnackbar => '保存データの読み込みに失敗しました';

  @override
  String saveTreeRestoredSnackbar(String name) {
    return 'セーブデータを読み込みました（$name）';
  }

  @override
  String saveTreeSlotLabel(int n) {
    return 'スロット$n';
  }

  @override
  String get saveTreeNoDataLabel => '保存データなし';

  @override
  String get saveTreeEmptyTitle => '保存データがありません';

  @override
  String get saveTreeEmptyHint => '上部の「保存」ボタンで最初のノードを作成できます';

  @override
  String get saveTreeNodeDefaultTitle => '保存';

  @override
  String saveTreeNodeDatedName(String date) {
    return '$dateの保存';
  }

  @override
  String get saveTreeChangeDataTitle => '保存データ変更';

  @override
  String saveTreeChangeDataTitleWithProject(String name) {
    return '保存データ変更（$name）';
  }

  @override
  String get saveTreeChangeExceedMessage =>
      '現在の保存データ数が\n新しい保存可能数を超えています。\n\n保持する保存データを選択してください。';

  @override
  String saveTreeKeepableCountLabel(int n) {
    return '保持できる保存数：$n件';
  }

  @override
  String saveTreeKeepLatestButton(int n) {
    return '最新$n件を保存';
  }

  @override
  String get saveTreeSelectDataButton => '保存データを選択';

  @override
  String saveTreeSelectedCountLabel(int selected, int limit) {
    return '選択中：$selected / $limit件';
  }

  @override
  String get saveTreeBackButton => '戻る';

  @override
  String get saveTreeNextButton => '次へ';

  @override
  String get saveTreeDiscardDialogTitle => '選択されなかった保存データ';

  @override
  String get saveTreeArchiveOptionTitle => 'アーカイブとして保持する（推奨）';

  @override
  String get saveTreeArchiveOptionSubtitle =>
      'セーブツリー方式へ戻したときに自動で復元されます。\nストレージ容量を使用します。';

  @override
  String get saveTreeDeleteOptionTitle => '完全に削除する';

  @override
  String saveTreeDeleteOptionSubtitle(int count) {
    return '選択されなかった$count件を完全に削除します。\nストレージ容量を節約できます。\n※削除したデータは元に戻せません。';
  }

  @override
  String get saveTreeApplyChangeButton => '変更する';

  @override
  String get canvasEditMenuAutofillPresets => '自動塗り設定';

  @override
  String get canvasEditMenuAutofillPresetsSubtitle => 'パーツごとの色・トーンの組み合わせを編集';

  @override
  String get canvasEditMenuBackgroundToggle => '背景切替';

  @override
  String get canvasEditMenuBackgroundCurrentColor => '現在：プロジェクト背景色（タップで透過へ）';

  @override
  String get canvasEditMenuBackgroundCurrentTransparent =>
      '現在：透過（タップでプロジェクト背景色へ）';

  @override
  String get canvasEditMenuOnionSkinSubtitle => '前後のフレームを薄く重ねて表示';

  @override
  String get canvasEditMenuFilterSubtitle => 'ぼかし・トーンカーブなどを適用';

  @override
  String get canvasEditMenuFrameMultiSelect => 'フレーム複数選択';

  @override
  String get canvasEditMenuFrameMultiSelectSubtitle => '大量処理（フィルター一括適用など）に使用';

  @override
  String get canvasEditMenuPressureCurve => '筆圧カーブ・手ぶれ補正';

  @override
  String get canvasEditMenuPressureCurveSubtitle => 'ペン入力設定を開く（設定画面と共通）';

  @override
  String get canvasEditMenuMeshTransform => '自由変形・メッシュ変形';

  @override
  String get canvasEditMenuMeshTransformSubtitle => 'レイヤー全体を選択せずに変形する';

  @override
  String get meshTransformPanelTitle => '自由変形・メッシュ変形';

  @override
  String get meshTransformDensityLabel => '分割数';

  @override
  String get meshTransformRotateLabel => '回転';

  @override
  String get meshTransformScaleLabel => '拡大縮小';

  @override
  String get meshTransformApplyButton => '適用';

  @override
  String get meshTransformDiscardConfirmTitle => '変形を破棄しますか？';

  @override
  String get meshTransformDiscardConfirmBody => '編集中の変形は破棄されます。';

  @override
  String get meshTransformDiscardConfirmAction => '破棄する';

  @override
  String get canvasLassoEnclosedLabel => '囲って塗る';

  @override
  String get canvasInvertSelectionTooltip => '選択範囲を反転';

  @override
  String get canvasRulerFirstUseTip => '定規を使うとまっすぐな線や綺麗な図形が描けます。';

  @override
  String get canvasRulerTooltip => '定規';

  @override
  String get commonUndo => '取り消し';

  @override
  String get commonRedo => 'やり直し';

  @override
  String get canvasSettingsMenuTooltip => '設定/編集';

  @override
  String canvasFrameSelectedCount(int selected, int total) {
    return '$selected / $total フレーム選択中';
  }

  @override
  String canvasFramesDeletedNotice(num count) {
    return '$countフレーム削除しました';
  }

  @override
  String get canvasSelectAllButton => '全選択';

  @override
  String get canvasDeselectAllButton => '全解除';

  @override
  String get canvasSelectionFreeTransform => '自由変形';

  @override
  String get canvasSelectionUnifiedTransform => '一体変形';

  @override
  String get canvasSelectionMeshTransform => 'メッシュ変形';

  @override
  String get canvasSelectionRevertButton => '変形キャンセル';

  @override
  String get canvasSelectionRevertTooltip => '変形を取り消して選択ツールを終了';

  @override
  String get canvasSelectionApplyButton => '変形適用';

  @override
  String get canvasSelectionApplyTooltip => '変形を確定して選択ツールを終了し、選択範囲は残す';

  @override
  String get canvasSelectionSliderMoveX => 'X移動';

  @override
  String get canvasSelectionSliderMoveY => 'Y移動';

  @override
  String get canvasSelectionSliderScale => '拡大縮小';

  @override
  String get canvasSelectionSliderRotate => '回転';

  @override
  String get canvasApplyFilterButton => 'フィルター適用';

  @override
  String get canvasShapeOff => 'OFF（通常ブラシへ戻る）';

  @override
  String get canvasShapeLine => '線';

  @override
  String get canvasShapeRect => '四角形';

  @override
  String get canvasShapeCircle => '円';

  @override
  String get canvasMissingMaterialsSnackbar => '不足素材があります';

  @override
  String get canvasResearchButton => '再検索';

  @override
  String get canvasTextInputTitle => 'テキスト入力';

  @override
  String get canvasTextEditTitle => 'テキスト編集';

  @override
  String get canvasTextInputHint => 'テキストを入力してください';

  @override
  String get canvasTextFontLabel => 'フォント';

  @override
  String get canvasTextStandardFont => '標準フォント';

  @override
  String get textFontBundledNotoSerifJp => '源ノ明朝';

  @override
  String get textFontBundledHakkouMincho => '白光明朝';

  @override
  String get textFontBundledKuramubon => 'くらむぼん';

  @override
  String get textFontBundledDelaGothicOne => 'Dela Gothic One';

  @override
  String get textFontPickerReady => 'すぐ使えるフォント';

  @override
  String get textFontPickerDownloadable => 'ダウンロードして使えるフォント';

  @override
  String get textFontPickerDownloadableNote =>
      'どれもSIL Open Font Licenseなどのライセンスで、商用でも無料で使えます。押したフォントをダウンロードして選びます。';

  @override
  String get fontScriptJapanese => '日本語';

  @override
  String get fontScriptKorean => '韓国語';

  @override
  String get fontScriptChinese => '中国語';

  @override
  String get canvasTextBold => '太字';

  @override
  String get canvasTextItalic => '斜体';

  @override
  String get canvasTextVertical => '縦書き';

  @override
  String get canvasTypesettingHelpTooltip => '組版・ルビについて';

  @override
  String get canvasTextLineHeight => '行間';

  @override
  String get canvasTextLetterSpacing => '文字間隔';

  @override
  String get canvasTextAlign => '揃え';

  @override
  String get canvasTextOutline => 'アウトライン';

  @override
  String get canvasOutlineWidthLabel => '太さ';

  @override
  String get canvasHelpRotationTitle => '半角英数字の回転（縦書きのみ）';

  @override
  String get canvasHelpRotationBody => '英字・記号は自動的に90°回転して表示されます。';

  @override
  String get canvasHelpTatechuyokoTitle => '縦中横（縦書きのみ）';

  @override
  String get canvasHelpTatechuyokoBody =>
      '半角数字が2桁連続すると、1文字分の高さに横並びで自動的に収まります（例：12）。';

  @override
  String get canvasHelpRubyTitle => 'ルビ（ふりがな）';

  @override
  String canvasHelpRubyBody(String example) {
    return '「$example」のように入力すると、基底文字の上（横書き）または右側（縦書き）に小さくふりがなが表示されます。縦書き・横書きどちらでも使えますが、ルビを含むテキストは横書きでの自動折り返しが効かなくなります（手動改行のみ対応）。';
  }

  @override
  String get canvasHelpRubyExample => '漢字|かんじ';

  @override
  String get layerPanelTitle => 'レイヤー';

  @override
  String get layerPanelHelpTooltip => 'ヘルプ';

  @override
  String get layerPanelSearchHint => 'レイヤー名で検索';

  @override
  String get layerPanelSelectAll => '全選択';

  @override
  String get layerPanelDeselectAll => '全解除';

  @override
  String get layerPanelNewLayerButton => '通常レイヤー';

  @override
  String get layerPanelNewFolderButton => '新規フォルダ';

  @override
  String get layerPanelImportImageButton => '画像読み込み';

  @override
  String get layerImportFit => '全体を入れる';

  @override
  String get layerImportFitDesc => '画像の全部がキャンバスに収まります。';

  @override
  String get layerImportFill => 'キャンバスいっぱいに広げる';

  @override
  String get layerImportFillDesc => 'キャンバスからはみ出す所は切れます。';

  @override
  String get layerImportReplace => '今のレイヤーを差し替える';

  @override
  String get layerImportReplaceDesc => '新しいレイヤーを作らず、今のレイヤーの絵を画像に替えます。';

  @override
  String get canvasImagePlacementTitle => '画像の配置';

  @override
  String get canvasImagePlacementHint =>
      '画像をドラッグして動かせます。四隅のつまみで拡大・縮小、右上の丸で回転できます。「キャンセル」を押すと画像を選び直せます。';

  @override
  String get canvasImagePlacementUnreadable => '画像を読み込めませんでした。別の画像を選んでください。';

  @override
  String layerPanelDefaultLayerName(int n) {
    return 'レイヤー$n';
  }

  @override
  String layerPanelDefaultFolderName(int n) {
    return 'フォルダ$n';
  }

  @override
  String layerPanelDefaultLineartName(int n) {
    return '線画$n';
  }

  @override
  String layerPanelDefaultAutofillName(int n) {
    return '自動塗り$n';
  }

  @override
  String layerPanelDefaultCommonName(int n) {
    return '共通$n';
  }

  @override
  String layerPanelDefaultTextName(int n) {
    return 'テキスト$n';
  }

  @override
  String layerPanelAutofillLineartLayerName(String name) {
    return '$name（線画）';
  }

  @override
  String layerPanelAutofillFillLayerName(String name) {
    return '$name（自動塗り）';
  }

  @override
  String get layerPanelClippingBadge => 'クリッピング';

  @override
  String get layerPanelAddTooltip => 'その他追加';

  @override
  String get layerPanelAutofillMarkTooltip =>
      '線画が更新されました。タップすると自動塗りを最新の状態に更新できます。';

  @override
  String get layerPanelRangeAllFrames => '全フレーム';

  @override
  String get layerPanelRangeCurrentScene => '現在シーン';

  @override
  String get layerPanelRangeSceneSpecified => 'シーン指定';

  @override
  String layerPanelRangeFrameSpan(int start, int end) {
    return '$start〜$end';
  }

  @override
  String get layerPanelMenuFrameRangeChange => '表示フレーム範囲変更';

  @override
  String get layerPanelMenuRangeChange => '表示範囲変更';

  @override
  String get layerPanelMenuPartAssign => 'パーツ設定';

  @override
  String get layerPanelMenuRunAutofill => '自動塗り実行';

  @override
  String get layerPanelMenuOrphanFill => '最新の色で塗りつぶす';

  @override
  String get layerPanelMenuOrphanFillSubtitle =>
      '対応する線画レイヤーが見つからないため色更新のみ実行します';

  @override
  String get layerPanelMenuReplaceMaterial => '素材差し替え';

  @override
  String layerPanelDeleteConfirmTitle(String name) {
    return '$nameを削除しますか？';
  }

  @override
  String get layerPanelDeleteConfirmBody => 'この素材の表示範囲内のすべてのフレームから削除されます。';

  @override
  String layerCommonDeleteThisFrameOnly(int n) {
    return 'このフレーム（F$n）だけから消す';
  }

  @override
  String get layerCommonDeleteThisFrameOnlyDesc => 'ほかのフレームには残ります。';

  @override
  String layerCommonDuplicateThisFrameOnly(int n) {
    return 'このフレーム（F$n）だけに複製する';
  }

  @override
  String get layerCommonDuplicateThisFrameOnlyDesc =>
      '通常のレイヤーとして、このフレームにだけ写します。';

  @override
  String get layerPanelRangeDialogTitle => '表示範囲';

  @override
  String get layerPanelRangeStartFrameLabel => '開始フレーム';

  @override
  String get layerPanelRangeEndFrameLabel => '終了フレーム';

  @override
  String get rangeSliderStartSide => '開始';

  @override
  String get rangeSliderEndSide => '終了';

  @override
  String get layerPanelRangeTilde => '〜';

  @override
  String get layerPanelRangeUseCurrentButton => '最初から最後のフレームまで';

  @override
  String layerPanelRangeNumberError(int count) {
    return '開始フレームと終了フレームを1〜$countの範囲で入力してください。';
  }

  @override
  String get layerPanelRangeOrderError => '終了フレームは開始フレーム以降にしてください。';

  @override
  String get layerPanelRangeTargetSceneLabel => '対象シーン';

  @override
  String get layerPanelRangeFrameRangeLabel => 'フレーム範囲指定';

  @override
  String get layerPanelMenuNormalLayer => '通常レイヤー';

  @override
  String get layerPanelMenuCommonLayer => '共通レイヤー';

  @override
  String get layerPanelMenuLineartLayer => '自動塗り用線画レイヤー';

  @override
  String get layerPanelMenuAutofillLayer => '自動塗りレイヤー';

  @override
  String get layerPanelOpacityLabel => '不透明度';

  @override
  String get layerPanelLockLabel => 'ロック';

  @override
  String get layerPanelOpacityLockLabel => '不透明度ロック';

  @override
  String get canvasLayerLockedNotice =>
      'このレイヤーはロック中のため編集できません。レイヤーの設定で「ロック」をオフにしてください。';

  @override
  String get layerPanelBrightnessToAlphaOpacityLocked =>
      'このレイヤーは不透明度ロック中のため、「明度で透過」は使えません。レイヤーの設定で「不透明度ロック」をオフにしてください。';

  @override
  String get layerPanelSelectionLayerName => '選択レイヤー';

  @override
  String get layerPanelSelectionReset => '選択範囲をリセット';

  @override
  String get layerPanelClearPixels => '描画内容をクリア';

  @override
  String get layerPanelClearPixelsInSelection => '選択範囲の中だけを消します';

  @override
  String get canvasClearFrame => 'このフレームの絵を全消し';

  @override
  String get canvasClearFrameConfirmTitle => 'このフレームの絵を全消ししますか？';

  @override
  String get canvasClearFrameConfirmBody =>
      'このフレームに描いた絵を、非表示のレイヤーの分も含めてすべて消します。ロック中のレイヤー、共通レイヤー、文字や素材は消えません。選択範囲があってもフレーム全体が対象です。取り消しで戻せます。';

  @override
  String get canvasClearFrameAction => '全消しする';

  @override
  String get canvasClearFrameNothing =>
      '消せる絵がありません。ロック中のレイヤーや共通レイヤー、文字や素材は全消しの対象ではありません。';

  @override
  String layerPanelClearConfirmTitle(String name) {
    return '$nameの絵を消しますか？';
  }

  @override
  String get layerPanelClearConfirmBody => 'このフレームのこのレイヤーの絵をすべて消します。取り消しで戻せます。';

  @override
  String get layerPanelClearConfirmBodyCommon =>
      '表示されるすべてのフレームで、この共通レイヤーの絵をすべて消します。取り消しで戻せます。';

  @override
  String get layerPanelClearConfirmBodyMaterial =>
      'このフレームだけ素材がなくなります。前後のフレームではそのまま表示されます。取り消しで戻せます。';

  @override
  String get layerPanelClearConfirmBodyInSelection =>
      '選択範囲の中にあるこのレイヤーの絵だけを消します。取り消しで戻せます。';

  @override
  String get layerPanelClearConfirmCommonNote =>
      '共通レイヤーなので、表示されるすべてのフレームで消えます。';

  @override
  String get canvasSelectionLayerNotice =>
      '選択レイヤーでは、ペン・消しゴム・バケツで選択範囲を描けます。ほかの操作は絵のレイヤーを選んでから行ってください。';

  @override
  String get layerPanelClearOpacityLocked =>
      'このレイヤーは不透明度ロック中のため、描画内容をクリアできません。レイヤーの設定で「不透明度ロック」をオフにしてください。';

  @override
  String get layerPreviewLoadFailed => 'このレイヤーの絵を表示できませんでした';

  @override
  String canvasHistoryMovedToScene(String scene, int frame) {
    return '「$scene」の$frameコマ目に移りました';
  }

  @override
  String get canvasMaterialLayerNotice =>
      'このレイヤーはタイムラインの素材のため、キャンバスでは編集できません。素材はタイムラインで編集し、絵はほかのレイヤーに描いてください。';

  @override
  String get canvasTextLayerNotice =>
      'このレイヤーはテキストツールで置いた文字のため、ペンなどでは編集できません。文字はテキストツールで押して直し、絵はほかのレイヤーに描いてください。';

  @override
  String brushPanelDeleteConfirmTitle(String name) {
    return '「$name」を削除しますか？';
  }

  @override
  String get brushPanelDeleteConfirmBody => '削除したブラシは元に戻せません。';

  @override
  String get brushPanelResetRememberedValues => '既定の太さ・不透明度に戻す';

  @override
  String numberInputRangeError(String min, String max) {
    return '$min〜$maxの数字を入力してください';
  }

  @override
  String get layerPanelClippingDescription => '下のレイヤーの不透明範囲内のみ描画';

  @override
  String get layerPanelConvertToCommonLabel => '共通レイヤーへ変更';

  @override
  String get layerPanelConvertOption1Title => '現在レイヤーを共通化';

  @override
  String get layerPanelConvertOption1Subtitle => 'このレイヤーのみを共通レイヤーとして設定します';

  @override
  String get layerPanelConvertOption2Title => '表示中レイヤーを複製して全統合して共通化';

  @override
  String get layerPanelConvertOption2Subtitle =>
      '表示中のすべてのレイヤーを統合した結果を共通レイヤーとして作成します';

  @override
  String get layerPanelCommonRangeTitle => '共通レイヤー範囲';

  @override
  String get layerPanelHelpDialogTitle => 'レイヤーについて';

  @override
  String get layerPanelHelpBlendModeBody =>
      'レイヤーの合成方法を変更します。乗算・スクリーン・オーバーレイなどがあります。タイルをタップすると、上のプレビューにこのフレームがその合成方法でどう見えるかが表示され、「適用」で決定します。';

  @override
  String get layerPanelHelpClippingBody =>
      '下のレイヤーの不透明ピクセル範囲内のみ描画します。描画範囲を制御したい場合はこちらを使用してください。';

  @override
  String get layerPanelCommonLayerLabel => '共通レイヤー';

  @override
  String get layerPanelHelpCommonLayerBody =>
      '複数のフレームで同じ内容を共有するレイヤーです。表示するフレーム範囲を設定できます。';

  @override
  String get layerPanelAutofillMethodTitle => '自動塗り方法';

  @override
  String get layerPanelAutofillNoLineartSnackbar => '対応する自動塗り用線画レイヤーが見つかりません。';

  @override
  String get layerPanelAutofillNote1 => '※ 自動塗りを初回実行する場合は、どの方法でも線画から新しく塗られます。';

  @override
  String get layerPanelAutofillNote2 =>
      '※ 自動塗りレイヤーが存在しない場合は、一から領域を判定して自動塗りします。';

  @override
  String get layerPanelAutofillSmartUpdateTitle => '変更された形状だけ更新';

  @override
  String get layerPanelAutofillSmartUpdateHint =>
      '通常はこちら。線画の変更を反映しつつ、既存の手動調整をできるだけ残します';

  @override
  String get layerPanelAutofillSmartUpdateNote =>
      '※ 新しい領域は自動で塗り、重なる既存領域の色は保持します。線画から外れた領域は削除されます。';

  @override
  String get layerPanelAutofillRepaintTitle => '線画から形状を更新して塗る';

  @override
  String get layerPanelAutofillRepaintHint => '自動塗り用線画の現在の形に合わせたい場合';

  @override
  String get layerPanelAutofillRepaintNote =>
      '※ 自動塗り用線画から領域を判定し直します。現在の自動塗りレイヤーの形状は置き換わります。';

  @override
  String get layerPanelAutofillColorUpdateTitle => '形状を保ったまま色だけ更新';

  @override
  String get layerPanelAutofillColorUpdateHint => '手動で調整した自動塗りの形状を残したい場合';

  @override
  String get layerPanelAutofillColorUpdateNote =>
      '※ 現在の不透明領域を保ったまま最新の色へ更新します。手動で整えた形状は維持されます。';

  @override
  String get layerPanelExecuteButton => '実行';

  @override
  String get layerPanelAutofillPartMissingSnackbar =>
      'パーツが未設定です。「パーツ設定」から設定してください。';

  @override
  String get layerPanelAutofillPickPartTitle => '塗るパーツを選ぶ';

  @override
  String get layerPanelAutofillPickPartEmptyHint => '自動塗り設定でパーツを作ると、ここで選べます。';

  @override
  String get layerPanelAutofillOpenPresets => '自動塗り設定を開く';

  @override
  String get layerPanelAutofillAddWithoutPart => 'パーツを選ばずに追加';

  @override
  String timelineAutofillPartlessLayers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'パーツが設定されていない自動塗りのレイヤーが$count枚あったため、塗っていません。レイヤーのメニューの「パーツ設定」で設定してください。',
    );
    return '$_temp0';
  }

  @override
  String get layerPanelAutofillPresetMissingSnackbar =>
      '対応する自動塗り設定のパーツが見つかりません。';

  @override
  String get layerPanelOrphanFillSuccessSnackbar =>
      '対応する線画レイヤーが見つからないため、最新の色で塗りつぶしました。';

  @override
  String get layerPanelOrphanFillFailSnackbar =>
      'パーツが未設定、または塗り形状がないため処理できませんでした。';

  @override
  String get layerPanelAutofillUpdateHelpTitle => '自動塗り更新マーク';

  @override
  String get layerPanelAutofillUpdateHelpBody =>
      '現在の自動塗りは最新ではありません。タップすると更新できます。';

  @override
  String layerPanelReplaceMaterialSuccessSnackbar(String name) {
    return '素材を差し替えました: $name';
  }

  @override
  String get layerPanelReplaceMaterialFailedSnackbar =>
      '素材を差し替えられませんでした。画像ファイルを確認してもう一度お試しください';

  @override
  String layerPanelImportImageSuccessSnackbar(String name) {
    return '画像を読み込みました: $name';
  }

  @override
  String layerPanelCopySuffix(String name) {
    return '$nameのコピー';
  }

  @override
  String get layerCopiedNotice => 'レイヤーをコピーしました。下スワイプで貼り付けできます';

  @override
  String get layerPastedNotice => 'レイヤーを貼り付けしました';

  @override
  String get layerCopyFailedNotice => 'レイヤーをコピーできませんでした';

  @override
  String get layerPasteEmptyNotice => 'コピーしたレイヤーがありません';

  @override
  String get layerPanelTwoFingerSwipeHint =>
      'レイヤーを2本指で上にスワイプするとコピー、下にスワイプすると貼り付けできます';

  @override
  String get timelineFullscreenPreviewCloseTooltip => '全画面プレビューを閉じる';

  @override
  String get timelineDefaultProjectName => 'プロジェクト名';

  @override
  String get timelinePreviewPlaceholder => 'プレビュー';

  @override
  String get timelinePreviewFullscreenTip =>
      'タップするとプレビューを全画面表示できます。仕上がりの確認に便利です。';

  @override
  String get timelineSplitTooltip => '分割';

  @override
  String timelineSplitResultOne(String name, int before, int after) {
    return '「$name」をF$beforeとF$afterの間で2つに分けます。';
  }

  @override
  String timelineSplitResultMany(int count, int before, int after) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count個のクリップをF$beforeとF$afterの間でそれぞれ2つに分けます。',
    );
    return '$_temp0';
  }

  @override
  String timelineSplitNoneAtPlayhead(int frame) {
    return '再生位置（F$frame）にかかるクリップがありません。分けたい所まで再生位置を動かしてください。';
  }

  @override
  String timelineSplitChosenAway(int frame) {
    return '選んだクリップは再生位置（F$frame）にかかっていません。再生位置を動かすか、ほかのクリップを選んでください。';
  }

  @override
  String get timelineSplitHintAll => 'クリップを押して選ぶと、選んだクリップだけを分けます。';

  @override
  String get timelineSplitHintChosen => '押して選んだクリップだけを分けます。もう一度押すと選択を外します。';

  @override
  String get timelineSplitApply => '分割する';

  @override
  String get timelineSplitClearChoice => '選択を解除';

  @override
  String get timelineClipMoveTip =>
      '長押ししたまま左右・上下へ動かすと、クリップを移動できます。上下は列の移動です。押すと設定が開きます。';

  @override
  String get timelineVideoFrameUnavailable => '動画の絵を表示できません';

  @override
  String get timelineFadeToColor => 'フェードアウト';

  @override
  String get timelineFadeFromColor => 'フェードイン';

  @override
  String get timelineEffectTrackFadeIn => 'フェードイン';

  @override
  String get timelineEffectTrackFadeOut => 'フェードアウト';

  @override
  String get previewShowCameraView => 'カメラの見え方で表示';

  @override
  String get previewShowWholeCanvas => 'キャンバス全体を表示';

  @override
  String get timelinePreviewFullscreenTooltip => 'プレビューを全画面表示';

  @override
  String get timelineAddVideoTooltip => '+ 動画';

  @override
  String get timelineAddAudioTooltip => '+ 音源';

  @override
  String get timelineEffectFilterLabel => '演出フィルター';

  @override
  String get timelineAddCameraKfTooltip => 'カメラキーフレーム追加';

  @override
  String get timelineAddWatermarkTooltip => '+ ウォーターマーク';

  @override
  String get timelineStackScopeRange => 'フレーム範囲';

  @override
  String get timelineStackTargetLabel => 'この重なり順を使う所';

  @override
  String get timelineStackTargetScenes => 'シーン複数選択';

  @override
  String get timelineStackTargetAllFrames => '全てのフレーム';

  @override
  String get timelineStackScenesHint =>
      '選んだシーンの全てのフレームに同じ順番を使います。並べ替えると、選んだシーンすべてがこの順番になります。';

  @override
  String get timelineStackAllFramesHint =>
      '全てのシーンの全てのフレームに同じ順番を使います。並べ替えると、全てのシーンがこの順番になります。';

  @override
  String get timelineStackRangesTakePriority =>
      'フレーム範囲を指定したフレームは、その範囲の順番が優先されます。';

  @override
  String timelineStackRangeLabel(int start, int end) {
    return 'F$start〜F$end';
  }

  @override
  String timelineStackRangeAdd(int n) {
    return 'F$nに範囲を追加';
  }

  @override
  String get timelineStackRangeHint =>
      '指定した範囲のフレームだけ、ここで並べた順番になります。範囲の外はシーン全体の順番です。';

  @override
  String get timelineStackRangeEmpty => '範囲がありません。上のボタンで今のフレームに作れます。';

  @override
  String timelineStackRangeOrderHint(String range) {
    return '$rangeの重なり順（上ほど手前）。つまみのドラッグか矢印で並べ替えます。';
  }

  @override
  String get timelineStackRangeDelete => 'この範囲を削除';

  @override
  String get timelineAddMaterialTooltip => '素材を追加';

  @override
  String get timelineAddSceneTooltip => 'シーンを追加';

  @override
  String sceneDefaultName(int number) {
    return 'シーン$number';
  }

  @override
  String get timelineMaterialRowLabel => '置く列';

  @override
  String get timelineMaterialNewRow => '新しい列';

  @override
  String get timelineAddTextTooltip => '+ テキスト';

  @override
  String get timelineAddImageTooltip => '+ 画像';

  @override
  String get timelineStackOrderTitle => '重なり順';

  @override
  String get timelineMaterialText => 'テキスト';

  @override
  String get timelineAddTextDialogTitle => 'テキストを追加';

  @override
  String get timelineEditSectionText => '文字';

  @override
  String get timelineEditSectionTransform => '配置';

  @override
  String get timelineEditSectionMask => 'マスク';

  @override
  String get timelineEditSectionCrop => 'トリミング';

  @override
  String get timelineCropHint =>
      '見える範囲を素材の辺から切り詰めます。プレビューの枠の角や辺をドラッグしても変えられます。元の画像・動画は変わりません。';

  @override
  String get timelineCropLeft => '左を切る';

  @override
  String get timelineCropRight => '右を切る';

  @override
  String get timelineCropTop => '上を切る';

  @override
  String get timelineCropBottom => '下を切る';

  @override
  String get timelineCropReset => 'トリミングを戻す';

  @override
  String get timelineEditSectionRegion => '範囲選択';

  @override
  String get timelineRegionHint =>
      'プレビューの上をドラッグして範囲を囲み、「移動・変形」「複製」「削除」から選びます。動画はどのコマにも同じ編集がかかります。元の画像・動画は変わりません。';

  @override
  String get timelineRegionShapeFreehand => '自由な形';

  @override
  String get timelineRegionNoSelection => 'まだ範囲を選んでいません。';

  @override
  String get timelineRegionMove => '移動・変形';

  @override
  String get timelineRegionSelectAll => '全体を選ぶ';

  @override
  String get timelineRegionClearSelection => '選択を解除';

  @override
  String timelineRegionLimit(int count) {
    return '範囲の編集は$count個までです。';
  }

  @override
  String get timelineRegionAdjustHint =>
      'プレビューでドラッグすると移動、角の丸で拡大縮小、辺の丸で縦か横に伸縮、上の丸で回転できます。2本指でも操作できます。';

  @override
  String get timelineRegionScaleX => '横の大きさ';

  @override
  String get timelineRegionScaleY => '縦の大きさ';

  @override
  String get timelineRegionFlipHorizontal => '左右反転';

  @override
  String get timelineRegionFlipVertical => '上下反転';

  @override
  String get timelineRegionResetTransform => '元の位置に戻す';

  @override
  String get timelineRegionDone => '完了';

  @override
  String timelineRegionEditsTitle(int count) {
    return '範囲の編集（$count）';
  }

  @override
  String timelineRegionEditNumbered(int number, String action) {
    return '$number. $action';
  }

  @override
  String get timelineRegionEditRemove => 'この編集を外す';

  @override
  String get timelineRegionRemoveAll => '範囲の編集をすべて外す';

  @override
  String get timelineEditSectionDuration => '長さ調整';

  @override
  String get timelineDurationRangeTitle => '時間範囲';

  @override
  String get timelineDurationRangeHint =>
      'タイムライン上で表示する最初と最後のフレームです。タイムラインのクリップの端をドラッグしても変えられます。';

  @override
  String get timelineDurationStartLabel => '開始フレーム';

  @override
  String get timelineDurationEndLabel => '終了フレーム';

  @override
  String timelineDurationLength(int frames, String seconds) {
    return '長さ：$framesフレーム（$seconds秒）';
  }

  @override
  String timelineDurationInvalid(int max) {
    return '1〜$maxの整数を入れてください。開始は終了より後にできません。';
  }

  @override
  String get timelineDurationOverlap => 'この範囲にすると同じ列の別のクリップと重なるため、変更しませんでした。';

  @override
  String get timelineDurationBeforeSource => '音声の先頭より前には広げられないため、変更しませんでした。';

  @override
  String get timelineTransformRotationX => 'X軸回転';

  @override
  String get timelineTransformRotationY => 'Y軸回転';

  @override
  String get timelineTransformRotationZ => 'Z軸回転';

  @override
  String get timelineTransformReset => '配置をリセット';

  @override
  String timelineKeyframeAddHere(int n) {
    return 'F$nにキーフレームを追加';
  }

  @override
  String timelineKeyframeRemoveHere(int n) {
    return 'F$nのキーフレームを削除';
  }

  @override
  String get timelineKeyframeWholeHint =>
      '素材全体に同じ配置が使われます。動かすときは、フレームを移動してキーフレームを追加してください。';

  @override
  String timelineKeyframeAnimHint(int count, int n) {
    return 'キーフレーム$count個：F$nの値として記録し、間は自動でつなぎます。';
  }

  @override
  String get timelineGizmoHint =>
      'プレビュー上でドラッグすると移動、角の丸で拡大縮小、上の丸で回転できます。2本指でも操作できます。';

  @override
  String timelineMaterialOutOfRange(int start, int end) {
    return 'このフレームには表示されていません（F$start〜F$endに表示）';
  }

  @override
  String get timelineMaskNone => 'なし';

  @override
  String get timelineMaskRectangle => '四角';

  @override
  String get timelineMaskEllipse => '楕円';

  @override
  String get timelineMaskCenterX => '中心 X';

  @override
  String get timelineMaskCenterY => '中心 Y';

  @override
  String get timelineMaskWidth => '幅';

  @override
  String get timelineMaskHeight => '高さ';

  @override
  String get timelineMaskFeather => 'ぼかし';

  @override
  String get timelineMaskInvert => '反転（内側を隠す）';

  @override
  String get timelineMaskHint => 'マスクの内側だけを見せます。反転すると内側を隠します。';

  @override
  String get timelineStackOrderHint =>
      '上にあるものほど手前に表示されます。つまみをドラッグするか矢印で並べ替えます。';

  @override
  String get timelineStackScopeScene => '現在のシーン全体';

  @override
  String get timelineStackFrameUnit => 'フレーム（イラスト）';

  @override
  String get timelineStackResetScene => '既定の順番に戻す';

  @override
  String get timelineStackFrameMaskTitle => 'フレーム（イラスト）のマスク';

  @override
  String get timelineStackFrameMaskHint =>
      '描いた絵だけを切り抜きます。テキスト・画像・動画には効きません。キャンバスで描いている間は隠れません。';

  @override
  String get timelineStackMoveUp => '手前へ';

  @override
  String get timelineStackMoveDown => '奥へ';

  @override
  String timelineStackSelectedCount(int count) {
    return '$count件選択中';
  }

  @override
  String get timelineStackBringToFront => '最前面へ';

  @override
  String get timelineStackSendToBack => '最背面へ';

  @override
  String get timelineStackDeselectAll => '全解除';

  @override
  String get timelineStackSelectAll => '全選択';

  @override
  String get timelineStackMultiSelectHint =>
      '項目を長押しすると複数選択できます。選んだ項目は矢印・ドラッグ・下のボタンでまとめて動かせます。';

  @override
  String get timelineWatermarkNotRegisteredTitle => 'ウォーターマーク未登録';

  @override
  String get timelineWatermarkNotRegisteredBody =>
      '設定画面の「ウォーターマーク」からあらかじめ画像または文字を登録してください。';

  @override
  String get timelineOpenSettingsButton => '設定を開く';

  @override
  String get timelineWatermarkSelectTitle => 'ウォーターマークを選択';

  @override
  String timelineWatermarkAddedSnackbar(String name) {
    return 'ウォーターマークを追加しました（全フレームに表示されます）: $name';
  }

  @override
  String get timelineWatermarkEditTitle => 'ウォーターマークを編集';

  @override
  String get timelineWatermarkAngleLabel => '角度';

  @override
  String get timelineWatermarkSizeLabel => '大きさ';

  @override
  String get timelineWatermarkOpacityLabel => '不透明度';

  @override
  String get timelineWatermarkLoopLabel => '常時表示（ループ表示）';

  @override
  String get timelineWatermarkLoopSubtitle => 'オフにすると現在のシーンのみに表示されます';

  @override
  String get timelineConfirmButton => '決定';

  @override
  String get timelineClipSelectDoneButton => '完了';

  @override
  String get timelineClipOverlapDialogTitle => '既存のクリップと重なります';

  @override
  String get timelineClipOverlapDialogBody =>
      '貼り付け先が既存のクリップと重なっています。どのように配置しますか？';

  @override
  String get timelineClipPasteTooLong =>
      '選択したクリップ群が貼り付け先のシーンに収まりません。先にシーンを長くしてください。';

  @override
  String get timelineClipOverlapPlaceBefore => '前に配置する';

  @override
  String get timelineClipOverlapPlaceAfter => '後ろに配置する';

  @override
  String get timelineClipOverlapPlaceNewRow => '重ねて配置する（行を増やす）';

  @override
  String get timelineSceneRenameTitle => 'シーン名変更';

  @override
  String get timelineSceneDeleteMenuItem => 'シーン削除';

  @override
  String get timelineDurationLimitTitle => '長さの上限に達します';

  @override
  String get timelineDurationLimitBodyFree =>
      '無料版で尺を伸ばせるのは90秒までです。最大尺の特典を使うと2時間まで伸ばせます。';

  @override
  String get timelineDurationLimitBodyPremium => '最大尺の特典で伸ばせるのは2時間までです。';

  @override
  String timelineSceneDeleteConfirmTitle(String name) {
    return '「$name」を削除しますか？';
  }

  @override
  String get timelineSceneDeleteConfirmBody =>
      'シーン内の全フレーム・共通レイヤー・テキスト素材・動画素材・画像素材・ウォーターマークを含むすべてのデータが削除されます。';

  @override
  String timelineSceneMultiDeleteConfirmTitle(int count) {
    return '選択中の$count件のシーンを削除しますか？';
  }

  @override
  String get timelineAutofillUpdateHelpBody =>
      'このシーン・フレームには最新ではない自動塗りレイヤーが含まれています。レイヤーパネルで対象レイヤーをタップすると更新できます。';

  @override
  String get timelineFrameTrackLabel => 'フレーム';

  @override
  String get timelineFrameClipboardStale => 'コピーしたフレームが削除されたため、貼り付けられません。';

  @override
  String get timelineCopiedSnackbar => 'コピーしました。貼り付けボタンで貼り付けできます。';

  @override
  String get timelineCutSnackbar => '切り取りました。貼り付けボタンで貼り付けできます。';

  @override
  String get timelineSceneClipboardGone => 'コピーしたシーンが削除されたため、貼り付けられません。';

  @override
  String get timelineTrackRowRenameTitle => '行名を変更';

  @override
  String get timelineTrackRowReorderTooltip => '列を上下に入れ替え（ドラッグ）';

  @override
  String get timelineClipRowOverlapRefused => '同じ列の別のクリップと重なるため、列は変えませんでした。';

  @override
  String get timelineCameraTrackLabel => 'カメラ';

  @override
  String timelineTrackRowName(String kind, int number) {
    return '$kind$number';
  }

  @override
  String get timelineEndCardDefaultLogoLabel => 'NIARIMロゴ';

  @override
  String get timelineEndCardHiddenLabel => '非表示';

  @override
  String get timelineEndCardTrackLabel => 'エンドマークトラック';

  @override
  String get timelineMarkerTrackLabel => 'タイムスタンプ';

  @override
  String timelineMarkerAddDialogTitle(int n) {
    return 'F$n にタイムスタンプを追加';
  }

  @override
  String timelineMarkerEditDialogTitle(int n) {
    return 'タイムスタンプ: F$n';
  }

  @override
  String get timelineMarkerCommentHint => 'コメント（例：ここで口パク「あ」）';

  @override
  String timelineAddClipDialogTitle(String trackName) {
    return '$trackNameクリップを追加';
  }

  @override
  String get timelineAddMaterialFailedSnackbar =>
      '素材を追加できませんでした。ファイルを確認してもう一度お試しください';

  @override
  String get timelineClipLabelFieldLabel => 'ラベル';

  @override
  String get timelineClipStartLabel => '開始:';

  @override
  String get timelineClipLengthLabel => '長さ:';

  @override
  String get timelineAutofillNote2 => '※ 自動塗りレイヤーが存在しない場合は、一から領域を判定して自動塗りします。';

  @override
  String get timelineAutofillTargetLabel => '実行対象';

  @override
  String get timelineAutofillScopeCurrentFrame => '現在のフレームのみ';

  @override
  String get timelineAutofillScopeCurrentScene => 'シーン単位（現在のシーンの全フレーム）';

  @override
  String get timelineAutofillScopeAllScenes => '全フレーム（プロジェクト全体）';

  @override
  String get timelineAutofillScopeFrameRange => 'フレーム範囲を指定（現在のシーン）';

  @override
  String timelineAutofillRangeHint(int count) {
    return 'フレームの番号はタイムラインの表示と同じです（1〜$count）。前回指定した範囲を作品ごとに覚えています。';
  }

  @override
  String get timelineAutofillProgressTitle => '自動塗り実行中';

  @override
  String timelineAutofillProgressSubtitle(int count) {
    return '$countフレーム';
  }

  @override
  String timelineAutofillCompleteSnackbar(int count) {
    return '自動塗りが完了しました（$count件処理）';
  }

  @override
  String get smartAutofillMethodTraditionalTitle => '従来の自動塗り';

  @override
  String get smartAutofillMethodTraditionalHint => 'パーツごとの線画レイヤーで囲んだ範囲を塗ります';

  @override
  String get smartAutofillMethodTitle => 'まとめて塗り分け';

  @override
  String get smartAutofillMethodHint =>
      '普通に描いた線画のまま、髪・肌・服などをまとめて塗り分けます。パーツごとに線画を分けて閉じる必要はありません';

  @override
  String get smartAutofillDialogTitle => 'まとめて塗り分け';

  @override
  String get smartAutofillDialogNote =>
      'パーツを選んで、その内側を短くなぞってください。線画全体を境目にして塗り分けます。毛束やしわの線で分かれていても同じパーツとして塗ります。境目の線が描かれていない場所だけ「見えない境目」で区切ってください（完成画像には出ません）。';

  @override
  String get smartAutofillPresetLabel => '自動塗り設定';

  @override
  String get smartAutofillBackground => '背景';

  @override
  String get smartAutofillDivider => '見えない境目';

  @override
  String get smartAutofillEraser => '消す';

  @override
  String get smartAutofillUndoStroke => '1つ戻す';

  @override
  String get smartAutofillClearStrokes => '全部消す';

  @override
  String get smartAutofillReferenceLayers => '境目にするレイヤー';

  @override
  String get smartAutofillReferenceNote =>
      '自動塗り用線画レイヤーは、非表示のものも含めて全部合わせて境目にします。自動塗り用線画がないときだけ、表示中の通常レイヤーを使います。';

  @override
  String get smartAutofillReviewLegend => '斜線の場所は自信が低いので確認してください';

  @override
  String get smartAutofillNeedSeed => '塗りたいパーツの内側を少なくとも1か所なぞってください';

  @override
  String get smartAutofillRunButton => 'この内容で塗る';

  @override
  String get smartAutofillProgressTitle => 'まとめて塗り分け中';

  @override
  String smartAutofillCompleteSnackbar(int count) {
    return 'まとめて塗り分けが完了しました（$countフレーム）';
  }

  @override
  String smartAutofillReviewSnackbar(int count) {
    return '要確認のフレームが$count件あります。種を足してそのフレームから実行し直すと直せます';
  }

  @override
  String smartAutofillSkippedSnackbar(int count) {
    return '基準フレームのないシーンの$countフレームは塗れませんでした';
  }

  @override
  String get timelineEffectTypeFade => 'フェード';

  @override
  String get timelineEffectTypeGaussianBlur => 'ガウスぼかし';

  @override
  String get timelineEffectTypeLensBlur => 'レンズぼかし';

  @override
  String get timelineEffectTypeMosaic => 'モザイク';

  @override
  String get timelineEffectTypeChromaticAberration => '色収差';

  @override
  String get timelineEffectTypeNoise => 'ノイズ';

  @override
  String get timelineEffectTypeSepia => 'セピア';

  @override
  String get timelineEffectTypeAnimeStyle => 'アニメ調';

  @override
  String get timelineEffectTypeRetroAnime => 'レトロアニメ';

  @override
  String get timelineEffectTypeCrt => 'ブラウン管';

  @override
  String get timelineEffectTypeAnimatedNoise => '動くノイズ';

  @override
  String get timelineEffectTypeRain => '雨';

  @override
  String get timelineEffectFilterEmptyState => 'フィルターがありません\n＋追加ボタンで追加してください';

  @override
  String get timelineRangeStartLabel => '開始';

  @override
  String get timelineRangeEndLabel => '終了';

  @override
  String get timelineEffectSizeLabel => 'サイズ';

  @override
  String get timelineEffectStrengthLabel => '強度';

  @override
  String get timelineEffectFadeLengthLabel => 'フェードの長さ';

  @override
  String get timelineEffectAmountLabel => '量';

  @override
  String get timelineEffectGrainSizeLabel => '粒の大きさ';

  @override
  String get timelineEffectRainIntensityLabel => '降り方';

  @override
  String get timelineEffectRainSpeedLabel => '速さ';

  @override
  String get timelineEffectRainSizeLabel => '粒の大きさ';

  @override
  String get timelineEffectWindAngleLabel => '風向き';

  @override
  String get timelineEffectTypeFog => '霧';

  @override
  String get timelineEffectTypeSnow => '雪・花びら';

  @override
  String get timelineEffectTypeSparkle => '光の粒';

  @override
  String get timelineEffectTypeHeatHaze => '陽炎';

  @override
  String get timelineEffectNoiseKindFilmGrain => 'フィルムの粒';

  @override
  String get timelineEffectNoiseKindStatic => '砂嵐';

  @override
  String get timelineEffectNoiseKindColor => 'カラーノイズ';

  @override
  String get timelineEffectNoiseKindOldFilm => '古いフィルム';

  @override
  String get timelineEffectNoiseKindGlitch => 'グリッチ';

  @override
  String get timelineEffectNoiseHintFilmGrain => 'フィルムのような細かい粒が、フレームごとに変わります。';

  @override
  String get timelineEffectNoiseHintStatic =>
      '電波の届かないテレビのような白黒の砂嵐が絵に重なり、明るい帯がゆっくり下へ流れます。';

  @override
  String get timelineEffectNoiseHintColor => '赤・緑・青の色の粒が、フレームごとに変わります。';

  @override
  String get timelineEffectNoiseHintOldFilm =>
      '古い映画のように、ほこりや毛、縦の傷が現れ、明るさが少し揺れます。';

  @override
  String get timelineEffectNoiseHintGlitch =>
      '信号が乱れたように、絵の横の帯が左右にずれて色が分かれます。乱れないフレームもまじります。';

  @override
  String get timelineEffectFogDensityLabel => '濃さ';

  @override
  String get timelineEffectFogSizeLabel => '霧の大きさ';

  @override
  String get timelineEffectFlowDirectionLabel => '流れる向き';

  @override
  String get timelineEffectFogGroundLabel => '下に溜める';

  @override
  String get timelineEffectFogHint =>
      '霧が形を変えながら、絵の上をゆっくり流れます。「下に溜める」を上げると、霧が画面の下の方に集まります。';

  @override
  String get timelineEffectFallingSnow => '雪';

  @override
  String get timelineEffectFallingPetals => '花びら';

  @override
  String get timelineEffectFallingConfetti => '紙吹雪';

  @override
  String get timelineEffectFallingAmountLabel => '降る量';

  @override
  String get timelineEffectSnowHint =>
      '雪・花びら・紙吹雪が、奥行きを持って舞い落ちます。手前のものほど大きく、速く落ちます。紙吹雪の色は自動で決まります。';

  @override
  String get timelineEffectTwinkleLabel => 'きらめき';

  @override
  String get timelineEffectSparkleHint =>
      '光の粒がゆっくり浮かび上がりながら、またたきます。蛍や魔法の光、光の中に舞うちりの表現に使えます。';

  @override
  String get timelineEffectHazeFinenessLabel => '揺れの細かさ';

  @override
  String get timelineEffectHazeRangeLabel => 'かかる高さ';

  @override
  String get timelineEffectHeatHazeHint =>
      '熱い空気越しに見たように、絵がゆらゆら揺れます。「かかる高さ」を下げると、画面の下の方だけが揺れます。水の中の揺らめきにも使えます。';

  @override
  String get timelineEffectTypeCustomScatter => 'カスタム散らし';

  @override
  String get timelineEffectScatterHint =>
      '好きな画像を選んで、好きな動きで散らします。画像を選ばない間は星が散ります。密度を1にすると1つだけになります。';

  @override
  String get timelineEffectScatterDensity => '密度（数）';

  @override
  String get timelineEffectScatterRandomness => '動きのランダム度';

  @override
  String get timelineEffectScatterTwinkle => '明滅';

  @override
  String get timelineEffectScatterTwinkleSpeed => '明滅の速さ';

  @override
  String get timelineEffectScatterSway => 'ゆらぎ';

  @override
  String get timelineEffectScatterSizeVariation => '大きさのばらつき';

  @override
  String get timelineEffectScatterRotation => '回転';

  @override
  String get timelineEffectScatterRotationSpeed => '回転速度';

  @override
  String get timelineEffectScatterOpacity => '透明度';

  @override
  String get timelineEffectScatterAreaWidth => '出現範囲の幅';

  @override
  String get timelineEffectScatterAreaHeight => '出現範囲の高さ';

  @override
  String get timelineEffectScatterAreaCenterX => '出現範囲の中心（横）';

  @override
  String get timelineEffectScatterAreaCenterY => '出現範囲の中心（縦）';

  @override
  String get timelineEffectScatterLifetime => '寿命（フレーム、0で無限）';

  @override
  String get timelineEffectScatterGravity => '重力';

  @override
  String get timelineEffectScatterWind => '風';

  @override
  String get timelineEffectScatterHueShift => '色の変化';

  @override
  String get timelineEffectScatterColorVariation => '色のばらつき';

  @override
  String get timelineEffectScatterFlip => '左右反転を混ぜる';

  @override
  String get timelineEffectScatterBlendAdd => '光のように重ねる';

  @override
  String get timelineEffectScatterChooseImage => '画像を選ぶ';

  @override
  String get timelineEffectScatterClearImage => '星に戻す';

  @override
  String get timelineEffectScatterReshuffle => '並びを変える';

  @override
  String get timelineEffectScatterImportCard => '共有カードを読み込む';

  @override
  String get timelineEffectScatterNoPreset => '保存済みの設定はありません';

  @override
  String get timelineEffectScatterMove => '移動する';

  @override
  String get timelineEffectScatterSavePromptTitle => 'このカスタム内容を保存しますか？';

  @override
  String get timelineEffectScatterSavePromptHint =>
      '名前を付けると演出フィルターの一覧に追加され、次から選んで使えます。';

  @override
  String get timelineEffectScatterSaveAndApply => '保存して適用';

  @override
  String get timelineColorLabel => '色';

  @override
  String get timelineColorBlack => '黒';

  @override
  String get timelineColorWhite => '白';

  @override
  String get timelineColorCustom => 'カスタム';

  @override
  String get timelineFadeColorDialogTitle => 'フェードカラー';

  @override
  String get timelineAddFilterDialogTitle => 'フィルターを追加';

  @override
  String get timelineClipVolumeLabel => '音量';

  @override
  String get timelineClipFadeInLabel => 'フェードイン';

  @override
  String get timelineClipFadeOutLabel => 'フェードアウト';

  @override
  String get timelineClipUseStartLabel => '使用開始F';

  @override
  String get timelineClipUseEndLabel => '使用終了F';

  @override
  String get timelineClipSpeedLabel => '速度';

  @override
  String get timelineClipSpeedInvalid => '0.01〜100の数を入力してください';

  @override
  String get timelineClipSpeedOverlap => 'この速度にすると同じ列の別のクリップと重なるため、変更しませんでした。';

  @override
  String get timelineClipSpeedPastSceneEnd =>
      'この速度にするとシーンの終わりを超えるため、変更しませんでした。先にシーンを長くしてください。';

  @override
  String get timelineClipSpeedKeyframeClash =>
      'キーフレームが同じフレームに重なるため、この速度にはできません。';

  @override
  String timelineClipSpeedEndPreview(int before, int after) {
    return '終了フレーム：F$before → F$after';
  }

  @override
  String get timelineClipSpeedSoundNote =>
      '速度を上げると音は聞き取りにくくなります（プレビューも書き出しも同じ音です）。音が要らなければ消せます。';

  @override
  String get timelineClipSpeedMute => '音を消す';

  @override
  String get timelinePlaybackSkipNotice =>
      '再生が追いつかないため、コマを飛ばして表示しています（書き出しにはすべてのコマが入ります）。';

  @override
  String timelinePreviewOutputFps(int output, int work) {
    return '書き出しの$output fpsで再生しています（作品は$work fps）';
  }

  @override
  String timelinePreviewWorkFps(int fps) {
    return '作品の$fps fpsに戻す';
  }

  @override
  String get timelineCameraFrameAlreadyHasKeyframe =>
      'このフレームにはカメラのキーフレームがあります。';

  @override
  String timelineCameraKfTitle(int n) {
    return 'カメラ KF: F$n';
  }

  @override
  String get timelineCameraMoveXLabel => 'X 移動';

  @override
  String get timelineCameraMoveYLabel => 'Y 移動';

  @override
  String get timelineCameraZoomLabel => 'ズーム';

  @override
  String get timelineCameraRotationLabel => '回転';

  @override
  String get layerPanelKeyframeLabel => 'アニメーション（キーフレーム）';

  @override
  String layerKeyframeSheetTitle(String name) {
    return '$name のキーフレーム';
  }

  @override
  String get layerKeyframeSheetDesc =>
      'このレイヤーの位置・拡大縮小・回転をフレームごとに指定し、キーフレーム間を自動で補間します。レイヤーの絵自体は変わりません。';

  @override
  String layerKeyframeAddAtCurrentFrame(int n) {
    return '現在のフレーム（F$n）に追加';
  }

  @override
  String layerKeyframeOverwriteConfirmBody(int n) {
    return 'F$nにはすでにキーフレームがあります。上書きすると、位置・拡大縮小・回転・つなぎ方が今の内容に置き換わります。';
  }

  @override
  String get layerKeyframeOverwriteAction => '上書きする';

  @override
  String layerKeyframeDeleteConfirmBody(int n) {
    return 'F$nのキーフレームを削除しますか？下の「取り消し」から元に戻せます。';
  }

  @override
  String layerKeyframeDeletedNotice(int n) {
    return 'キーフレーム（F$n）を削除しました';
  }

  @override
  String get layerKeyframeEmpty => 'キーフレームがありません。上のボタンから追加してください。';

  @override
  String get layerKeyframeScaleShort => '倍率';

  @override
  String get layerKeyframeRotationShort => '回転';

  @override
  String layerKeyframeEditTitle(int n) {
    return 'キーフレーム: F$n';
  }

  @override
  String get layerKeyframeFrameLabel => 'フレーム';

  @override
  String get layerKeyframeScaleLabel => '拡大縮小';

  @override
  String get layerKeyframeRotationLabel => '回転';

  @override
  String get layerKeyframeOpacityLabel => '不透明度';

  @override
  String get layerKeyframeScaleXLabel => '横の拡大率';

  @override
  String get layerKeyframeScaleYLabel => '縦の拡大率';

  @override
  String get layerKeyframeAnchorXLabel => '中心X';

  @override
  String get layerKeyframeAnchorYLabel => '中心Y';

  @override
  String get layerKeyframePositionXLabel => '位置X';

  @override
  String get layerKeyframePositionYLabel => '位置Y';

  @override
  String get layerKeyframeRotationXLabel => '回転X';

  @override
  String get layerKeyframeRotationYLabel => '回転Y';

  @override
  String get layerKeyframeSkewXLabel => 'スキューX';

  @override
  String get layerKeyframeSkewYLabel => 'スキューY';

  @override
  String layerTransformWholeHint(String menu) {
    return 'レイヤー全体に同じ大きさと角度が使われます。動かすときはタイムラインモードの「$menu」で設定してください。';
  }

  @override
  String get layerKeyframeEasingLabel => '次のキーフレームへのつなぎ方';

  @override
  String get layerKeyframeEasingLinear => '等速';

  @override
  String get layerKeyframeEasingEaseIn => 'ゆっくり始まる';

  @override
  String get layerKeyframeEasingEaseOut => 'ゆっくり終わる';

  @override
  String get layerKeyframeEasingEaseInOut => 'ゆっくり始まって終わる';

  @override
  String get layerKeyframeEasingBounceOut => '弾む';

  @override
  String get layerKeyframeEasingHold => '保持';

  @override
  String get layerKeyframeEasingEaseOutBack => '行き過ぎて戻る';

  @override
  String get layerKeyframeEasingEaseInBack => '引いてから進む';

  @override
  String get keyframeGraphEditor => 'グラフ';

  @override
  String get keyframeMotionPath => 'モーションパス';

  @override
  String get keyframeCopyKeys => 'コピー';

  @override
  String get keyframePasteKeys => '貼り付け';

  @override
  String get keyframeReverseKeys => '反転';

  @override
  String get keyframeLoopKeys => 'ループ';

  @override
  String get keyframePingPong => '往復';

  @override
  String get keyframeValueGraph => '値';

  @override
  String get keyframeSpeedGraph => '速度';

  @override
  String get keyframeGraphHint => '点をドラッグで値、ハンドルでつなぎ方を変更';

  @override
  String get layerPanelMenuNullLayer => 'ヌルレイヤー（制御専用）';

  @override
  String layerPanelDefaultNullName(int n) {
    return 'ヌル$n';
  }

  @override
  String get keyframePropertiesLabel => 'このキーで動かすもの';

  @override
  String get keyframePropertyPosition => '位置';

  @override
  String get keyframePropertyAnchor => '中心';

  @override
  String get keyframePropertySkew => 'スキュー';

  @override
  String get filterKeyframeLabel => '値のキーフレーム';

  @override
  String filterKeyframeAddAtFrame(int n) {
    return '現在のフレーム（F$n）に値を記録';
  }

  @override
  String get filterKeyframeHint =>
      '記録した値の間は自動でつながります。記録のあるフレームでスライダーを変えると、その記録も変わります。';

  @override
  String get keyframePathHint => '点をドラッグで位置を変更';

  @override
  String get layerParentLabel => '親レイヤー';

  @override
  String get layerParentNone => 'なし';

  @override
  String get boneSheetTitle => 'ボーン';

  @override
  String get boneAddJoint => '関節を追加';

  @override
  String get boneDeleteJoint => '関節を削除';

  @override
  String get boneAssignLayer => '動かすレイヤー';

  @override
  String get boneNoLayer => 'なし（制御用）';

  @override
  String get bonePoseKey => 'このフレームに姿勢キー';

  @override
  String get boneAngleLabel => '関節の角度';

  @override
  String get boneIkLabel => 'IK（先端を引く）';

  @override
  String get boneMeshLabel => 'メッシュ変形';

  @override
  String get boneStiffnessLabel => '硬さ';

  @override
  String get boneHint => '関節をドラッグで配置。選んだ関節の子として追加されます';

  @override
  String get boneLengthLabel => '長さ';

  @override
  String get layerPanelGroupTooltip => 'グループ化';

  @override
  String get layerPanelShowSelectedTooltip => '選択中のレイヤーを全て表示';

  @override
  String get layerPanelHideSelectedTooltip => '選択中のレイヤーを全て非表示';

  @override
  String get layerPanelGroupDefaultName => '新規グループ';

  @override
  String layerPanelGroupMembershipLabel(String name) {
    return 'グループ: $name';
  }

  @override
  String get layerPanelGroupLeaveAction => '解除';

  @override
  String frameStripHoldDialogTitle(int n) {
    return 'F$n 保持セル数';
  }

  @override
  String get frameStripHoldMenuItem => '保持セル数';

  @override
  String get frameStripHoldShiftTitle => '後ろのコマをずらす';

  @override
  String get frameStripHoldShiftSubtitle =>
      '増やすと後ろのコマを後ろへ送り、減らすと前へ詰めます。作品の長さが変わります。';

  @override
  String get frameStripHoldOverwriteTitle => '後ろのコマを上書きする';

  @override
  String get frameStripHoldOverwriteSubtitle =>
      '増やすと後ろのコマをこの絵で置き換えます。作品の長さは変わりません。減らした分は空のコマになります。';

  @override
  String frameStripHeldCellLabel(int n) {
    return 'F$nの絵を保持しているセル';
  }

  @override
  String get frameStripTimelineModeLabel => 'タイムライン';

  @override
  String get frameStripBulkAddTitle => 'フレームを一括追加';

  @override
  String get frameStripBulkAddHint => '長押しでまとめて追加';

  @override
  String get frameStripBulkAddUnit => '枚';

  @override
  String get progressDialogAdLoading => '広告読み込み中…';

  @override
  String get adMockPlaceholderLabel => '広告バナー（配置検討用モック）';

  @override
  String get adMediumRectangleMockPlaceholderLabel =>
      '中型レクタングル広告（300×250・配置検討用モック）';

  @override
  String get houseAdPremiumTitle => 'NIARIMプレミアム';

  @override
  String get houseAdPremiumSubtitle => '¥550/月〜';

  @override
  String get houseAdPremiumCta => '特典を見る';

  @override
  String get houseAdPremiumFeatures =>
      '広告なし · エンドマーク切替 · トーンカーブ · 尺は最大2時間 · ウォーターマーク · 自動操作';

  @override
  String get houseAdYoutubeTitle => 'MIRANIMA公式YouTube';

  @override
  String get houseAdYoutubeSubtitle => '@MIRANIMA_App｜作例と公式PV';

  @override
  String get houseAdYoutubeCta => '動画を見る';

  @override
  String get houseAdXTitle => 'MIRANIMA公式X';

  @override
  String get houseAdXSubtitle => '最新情報とお知らせ';

  @override
  String get houseAdXCta => '最新情報を見る';

  @override
  String get houseAdTiktokTitle => 'MIRANIMA公式TikTok';

  @override
  String get houseAdTiktokSubtitle => '短い作例動画';

  @override
  String get houseAdTiktokCta => '作品を見る';

  @override
  String get houseAdInstagramTitle => 'MIRANIMA公式Instagram';

  @override
  String get houseAdInstagramSubtitle => '作品と制作の様子';

  @override
  String get houseAdInstagramCta => '作品を見る';

  @override
  String get houseAdNiarimHpTitle => 'NIARIM公式サイト';

  @override
  String get houseAdNiarimHpSubtitle => 'niarim.miranima-studio.com｜機能紹介';

  @override
  String get houseAdHpCta => '公式サイトへ';

  @override
  String get houseAdMiranimaHpTitle => 'MIRANIMA公式サイト';

  @override
  String get houseAdMiranimaHpSubtitle => 'miranima-studio.com｜開発元について';

  @override
  String get progressDialogTipLabel => 'ヒント';

  @override
  String get progressDialogPreviousTip => '前のヒント';

  @override
  String get progressDialogNextTip => '次のヒント';

  @override
  String get legalLastUpdated => '最終更新日：2026年12月17日';

  @override
  String get legalConsentTitle => '利用規約とプライバシーポリシー';

  @override
  String get legalConsentBody =>
      'プレミアムの購入、Googleアカウントでのログイン、作品広場への投稿の前に、利用規約とプライバシーポリシーへの同意をお願いしています。同意した版と日時はこの端末に記録します。';

  @override
  String get legalConsentReadTerms => '利用規約を読む';

  @override
  String get legalConsentReadPrivacy => 'プライバシーポリシーを読む';

  @override
  String get legalConsentAgree => '同意して続ける';

  @override
  String get premiumAutoRenewNote =>
      '月額・年額プランは、解約しない限り自動で更新されます。解約はGoogle Playの「お支払いと定期購入」からいつでもできます。';

  @override
  String get licenseTermsArt1Title => '第1条（適用）';

  @override
  String get licenseTermsArt1Body =>
      'この利用規約（以下「本規約」といいます。）は、本アプリ「NIARIM」（以下「本アプリ」といいます。）の利用条件を定めるものです。ユーザーは、本規約に同意の上、本アプリをご利用いただくものとします。本アプリを利用することにより、本規約に同意したものとみなします。なお、プレミアム機能の購入、Googleアカウントでのログインおよび作品広場への投稿の前には、本アプリ内で本規約とプライバシーポリシーへの同意を確認し、同意した版と日時を端末に記録します。';

  @override
  String get licenseTermsArt2Title => '第2条（利用資格・対応環境）';

  @override
  String get licenseTermsArt2Body =>
      '1. 本アプリの対応OSや推奨動作環境の詳細は、各配布ストアおよび本アプリ内の表示に従います。\n2. 本アプリは、多様な性能の端末でも快適にご利用いただけるよう工夫していますが、端末の性能・OSのバージョン・空き容量・設定その他の利用環境によっては、一部機能が制限される、または正常に動作しない場合があります。\n3. 未成年の方は、ログイン・投稿・有料機能の利用等、個人情報の提供を伴う機能を利用するにあたり、保護者等の法定代理人の同意を得るものとします。\n4. 本アプリはAndroid版（Google Play）およびWindows版（Microsoft Store）で提供されます。広告の表示、プッシュ通知、購入・解約の方法など、利用できる機能や取扱いはプラットフォームにより異なる場合があり、その詳細は本規約およびプライバシーポリシーの各条項によります。';

  @override
  String get licenseTermsArt3Title => '第3条（禁止事項）';

  @override
  String get licenseTermsArt3Body =>
      'ユーザーは本アプリの利用にあたり、以下の行為をしてはなりません。\n・法令または公序良俗に違反する行為\n・本アプリ、開発者または第三者の著作権・商標権その他の知的財産権、肖像権、プライバシーその他の権利または利益を侵害する行為\n・本アプリの逆コンパイル、逆アセンブル、リバースエンジニアリングその他解析を目的とする行為（法令上認められる場合を除く）\n・本アプリの不正な改造、複製または再配布\n・本アプリまたはその提供基盤に対する不正アクセス、過度な負荷その他、正常な提供を妨げる行為\n・その他、開発者が合理的な理由に基づき不適切と判断する行為\n\n作品広場への投稿、タグ付け、通報その他のコミュニティ機能の利用にあたっては、次のコンテンツを投稿し、または次の行為をしてはなりません。\n・児童の性的搾取・虐待に該当するコンテンツ、児童を性的対象として描写・勧誘するコンテンツ、未成年者への性的接触・面会・個人情報提供の勧誘、児童を性的対象として描写する生成AIコンテンツ\n・性的に露骨なコンテンツ\n・差別、憎悪、脅迫、嫌がらせ、いじめ、誹謗中傷に該当するコンテンツまたは行為\n・他者の住所、連絡先、識別子その他の個人情報を、本人の同意なく公開するなど、プライバシーを侵害するコンテンツまたは行為\n・過度に暴力的なコンテンツ\n・自傷行為、自殺、危険行為その他の違法・有害な行為を助長・勧誘するコンテンツまたは行為\n・スパム、詐欺、なりすまし、作品の内容と無関係な宣伝・勧誘に該当するコンテンツまたは行為\n開発者は、これらに該当する、または該当するおそれがある投稿、タグ等について、第12条第5項に基づき、非表示、削除、投稿の停止その他の必要な措置を講じることがあります。';

  @override
  String get licenseTermsArt4Title => '第4条（作成コンテンツの権利）';

  @override
  String get licenseTermsArt4Body =>
      '1. ユーザーが本アプリを利用して作成したイラスト・アニメーション等のコンテンツ（プロジェクトデータ・書き出した画像・動画等を含みます。以下「作成コンテンツ」といいます。）に関する著作権その他の権利は、法令上認められる範囲において、当該コンテンツについて権利を有するユーザーまたは第三者に帰属します。\n2. 本アプリは、作成コンテンツを開発者のサーバーへ送信・収集・同期する機能を提供していません。プロジェクトデータは、原則としてユーザーの端末内にのみ保存されます。（作品広場へ投稿する場合でも、動画ファイル本体はユーザーのGoogleアカウントを通じてYouTubeへ送信され、開発者のサーバーへは送信されません。開発者のサーバーで管理するのは、投稿作品の識別・表示に必要な情報（YouTube動画ID、タイトル、統計情報、通報情報等）およびNIARIM User IDです。詳しくは第12条をご覧ください。）\n3. 無料版・プレミアム版のいずれを利用して作成した場合であっても、本アプリの利用料金やエディションを理由として、開発者が作成コンテンツの商用利用を制限することはありません。（無料版・プレミアム版の違いは、エンドマーク表示や書き出し時間の上限等の機能面に限られます。）\n4. 前項にかかわらず、ユーザーが本アプリに追加したフォント・画像・素材等、第三者が権利を有するものについては、それぞれの利用条件（第5条）に従う必要があります。';

  @override
  String get licenseTermsArt5Title => '第5条（同梱フォント・追加素材について）';

  @override
  String get licenseTermsArt5Body =>
      '1. 本アプリに同梱されるフォントその他の素材は、本画面「使用フォントについて」に記載された各ライセンス条件に従い利用されています。\n2. ユーザーが本アプリに追加登録・読み込みしたフォント、画像、トーン、スタンプ等の素材の権利関係については、ユーザー自身の責任において、必要な権利または許諾を取得の上、適法にご利用ください。\n3. ユーザーによる第三者素材の利用に起因して第三者との間で紛争等が生じた場合、損害賠償については第10条に従います。';

  @override
  String get licenseTermsArt6Title => '第6条（プレミアム機能・課金）';

  @override
  String get licenseTermsArt6Body =>
      '1. 本アプリには、無料でご利用いただける機能のほか、アプリ内課金（月額プラン、年額プランその他のプレミアムプラン）により利用可能となるプレミアム機能があります。\n2. プレミアム機能の価格、提供内容、購入方法その他の条件は、購入時点における本アプリ内または配布ストアの表示に従います。（例：月額550円（税込）・年額5,500円（税込）。購入確定画面の表示が優先します。）\n3. 月額プラン・年額プランは定期購入です。ユーザーが解約しない限り、各期間の終了時に同じ期間で自動的に更新され、更新の時点の料金が配布ストアを通じて請求されます。\n4. 定期購入の解約は、購入したプラットフォームで行います。Google Playで購入した場合は、Google Playアプリの「お支払いと定期購入」の「定期購入」からいつでも解約できます。Microsoft Storeで購入した場合は、Microsoftアカウントの「サービスとサブスクリプション」（https://account.microsoft.com/services）からいつでも解約できます。いずれの場合も、解約すると次回以降の更新は行われず、支払い済みの期間の終了までプレミアム機能を利用できます。本アプリを削除（アンインストール）しても定期購入は解約されません。解約期限は次回更新日時までです。購入完了後直ちに有効になります。プレミアム機能は、購入したプラットフォームではなく同一のNIARIMアカウントに結びつき、Android版とWindows版で共通して利用できます。購入・解約・返金・失効の反映には、プラットフォームや確認のタイミングにより最大で7日かかる場合があります。\n5. 購入後のキャンセル・返金その他決済に関する事項については、購入したプラットフォーム（Google Playで購入した場合はGoogle Play、Microsoft Storeで購入した場合はMicrosoft Store）の規定および法令に従います。返金や失効が確認された場合、プレミアム機能は次回の確認時に停止し、他のプラットフォームでは反映まで最大で7日残る場合があります。\n6. 開発者は、法令の改正、技術上の必要性、本アプリの改善その他の合理的な理由により、プレミアム機能の内容を変更することがあります。重要な変更を行う場合は、可能な限り事前に本アプリ内その他適切な方法でお知らせします。\n7. オパールは、ログインボーナス、ミッション、対象広告の視聴その他開発者が定める方法で無償付与される特典交換用のポイントです。購入することはできず、通貨・金銭債権・前払式支払手段ではなく、換金・払戻し・現金等との交換はできません。参考レートを表示する場合も換金価値を保証しません。\n8. オパールは付与を受けたアカウントでのみ使用でき、譲渡・貸与・売買・担保設定はできません。アカウント削除、連携解除、サービス終了、不正取得・誤付与の場合は失効・取消し・減算することがあります。\n9. 交換に必要なオパール数と特典内容・期間は交換画面の表示によります。交換完了後の取消し・返還は、法令上必要な場合または開発者の責めに帰すべき事由がある場合を除き行いません。\n10. 付与条件・交換条件を変更する場合は事前に告知し、保有オパールの取扱いを明示します。\n特定商取引法に基づく表記は、公式サイトの「特定商取引法に基づく表記」ページをご覧ください。';

  @override
  String get licenseTermsArt7Title => '第7条（広告表示）';

  @override
  String get licenseTermsArt7Body =>
      '1. 無料版では、広告が表示される環境（Android版など）において、第三者の広告配信サービスを通じた広告が表示される場合があります。Windows版では、現在広告を表示していません。\n2. 広告配信事業者による情報の取得・利用その他の取扱いについては、各広告配信事業者のプライバシーポリシーが適用されます。\n3. 将来、Windows版など現在広告を表示していない環境に広告を追加する場合は、追加の前にプライバシーポリシー等を更新し、本アプリ内その他適切な方法でお知らせします。';

  @override
  String get licenseTermsArt8Title => '第8条（情報の取扱い）';

  @override
  String get licenseTermsArt8Body =>
      '1. 本アプリは、ユーザーが作成したイラスト・アニメーション等のコンテンツおよびプロジェクトデータを、開発者のサーバーへ送信・収集する機能を提供していません。これらは原則としてユーザーの端末内にのみ保存されており、開発者はこれらを自ら保存する機能を持たないため、開発者側での保存期間という概念自体がありません。\n2. 本アプリが組み込む第三者サービス（広告配信・アプリ内課金等）による情報の取得その他ユーザーの情報の取扱いについては、別途定める「プライバシーポリシー」の定めに従うものとします。\n3. 本アプリをアンインストールした場合、端末内に保存されたデータ（プロジェクト、設定、追加したフォント等）は削除されます。';

  @override
  String get licenseTermsArt9Title => '第9条（提供の停止・変更・終了）';

  @override
  String get licenseTermsArt9Body =>
      '1. 開発者は、本アプリの保守・更新・修正を行う場合、提供基盤に不具合が生じた場合その他やむを得ない事情がある場合、本アプリの全部または一部の提供を一時的に停止することがあります。\n2. 開発者は、必要に応じて本アプリの内容を変更し、または本アプリの提供を終了することがあります。\n3. 前2項の場合、緊急のときを除き、可能な限り事前に本アプリ内その他適切な方法で告知します。\n4. 本条に基づく変更・停止・終了によってユーザーに生じた損害の賠償については、第10条に従います。';

  @override
  String get licenseTermsArt10Title => '第10条（免責事項）';

  @override
  String get licenseTermsArt10Body =>
      '1. 開発者は、本アプリについて、事実上または法律上の瑕疵（安全性・信頼性・正確性・完全性・特定目的への適合性・バグや不具合がないこと等を含みます。）がないことを保証するものではありません。\n2. ユーザーは、本アプリを自己の責任においてご利用いただくものとします。端末の故障・誤操作・OSの更新その他の事情によりデータが失われる場合がありますので、作成中のデータについては、書き出し・共有機能等を利用した定期的なバックアップを推奨します。\n3. 開発者の故意または重大な過失によってユーザーに損害が生じた場合、開発者はその損害を賠償します。\n4. 開発者の軽過失（重大な過失を除く過失をいいます。）によってユーザーに損害が生じた場合、開発者は、ユーザーに現実に生じた直接かつ通常の損害に限り、賠償します。';

  @override
  String get licenseTermsArt11Title => '第11条（本規約の変更）';

  @override
  String get licenseTermsArt11Body =>
      '1. 開発者は、法令の改正、本アプリの内容の変更その他必要と判断した場合、本規約を変更することがあります。\n2. 本規約を変更する場合、変更内容および効力発生日を、本アプリ内その他適切な方法により、事前に周知します。\n3. 変更後の本規約は、法令上認められる範囲において、前項の効力発生日から適用されます。\n4. 本規約の変更は、変更が利用者の一般の利益に適合する場合、または契約をした目的に反せず、変更の必要性、変更後の内容の相当性その他の変更に係る事情に照らして合理的な場合に行います（民法第548条の4）。\n5. 変更内容および効力発生日は、効力発生日前に本アプリ内その他適切な方法により周知します。支払済みのプレミアム期間中に利用者にとって不利益となる変更は、当該期間の終了後から適用するか、解約の機会を提供します。';

  @override
  String get licenseTermsArt12Title => '第12条（作品広場：コミュニティ投稿機能）';

  @override
  String get licenseTermsArt12Body =>
      '1. 本アプリは、ユーザーが作成したアニメーション作品を、ユーザー自身のGoogleアカウントを通じてYouTubeへ投稿し、「作品広場」上で公開・閲覧できる機能（以下「本コミュニティ機能」といいます。）を任意で提供します。作品の閲覧・作成自体は、本コミュニティ機能を利用しなくても行えます。\n2. 投稿された動画ファイル本体はYouTube上に保存され、開発者のサーバーには保存されません。一方、投稿作品の識別・表示に必要な情報（YouTube動画ID、タイトル、統計情報、通報情報等）、および投稿・通報・ブロック機能の利用にあたり発行されるNIARIM User ID（Googleアカウントとは別に本アプリ内部で発行する識別子）は、開発者のサーバーで管理します。\n3. 本コミュニティ機能のうち、作品の投稿、通報およびユーザーのブロックには、Googleアカウントによるログインが必要です。\n4. 投稿できる作品数には1日あたりの上限があります。（無料会員・プレミアム会員で上限が異なります。）当該上限は、運営上の都合により変更されることがあります。\n5. ユーザーは、他のユーザーが投稿した作品のうち、法令もしくは公序良俗に違反する、または第3条各号に該当するおそれがあると考えるものについて、本アプリ内の通報機能を通じて開発者に報告できます。開発者は、通報の内容を確認のうえ、合理的な理由に基づき当該作品の一覧からの非表示その他の必要な措置を講じることがあります。虚偽の通報または通報機能の濫用は禁止します。通報が重なった作品または重大な違反のおそれがある作品は、確認が終わるまで一時的に非表示にすることがあります。開発者は、本規約に反する投稿を繰り返したユーザーについて、作品広場への投稿を停止することがあります。これらの措置への異議は、お問い合わせフォームまたはメール（support@miranima-studio.com）で受け付けます。\n6. ユーザーが投稿を非公開にした場合、または本アプリにおけるGoogleアカウント連携を解除した場合でも、当該投稿に対応するYouTube動画は削除されません。YouTube上の動画の削除等は、ユーザーがYouTube上で行うものとします。また、YouTube側で動画が非公開または削除された場合、当該作品は作品広場上でも表示されなくなります。\n7. 本コミュニティ機能の利用にあたっては、本規約に加えてYouTubeの利用規約およびコミュニティガイドラインが適用されます。\n8. ユーザーは、他のユーザーをフォローし、他のユーザーの作品をブックマークまたはおすすめできます。フォロー中のユーザー、フォロワー、ブックマークした作品の一覧は、本人だけが閲覧できます。他のユーザーには、フォロー数とフォロワー数だけを表示します。フォロー、ブックマークまたはおすすめを行っても、相手にその操作を知らせる個別通知は送信されません。\n9. 作品に付けるタグは、投稿者以外のユーザーも追加・削除できます。投稿者は、自分の作品のタグをロックして他のユーザーによる編集を禁止できます。ユーザーは、他人を誹謗中傷するタグ、作品の内容と無関係なタグその他不適切なタグを付けてはなりません。開発者は、不適切なタグを削除することがあります。\n10. 開発者は、本人の作品の投稿・公開やミッション達成などに関する通知を、本アプリ内の通知一覧に表示します。プッシュ通知に対応する環境（Android版など）で端末の通知が許可されている場合は、プッシュ通知が送信されることがあります。プッシュ通知は本アプリまたは端末の設定から無効にできます。Windows版ではプッシュ通知を送信しません。\n11. ユーザーは、本コミュニティ機能を、他のユーザーへの嫌がらせ、宣伝・勧誘、その他本来の目的（作品の公開と閲覧）から外れる目的で利用してはなりません。 ミュートは自分の表示だけに反映されます。ブロックすると、作品広場にログイン中の双方に相手の投稿が表示されなくなります。どちらの操作でも相手に通知は送られません。\n12. 投稿コンテンツの権利は投稿者・正当な権利者に帰属し、譲渡されません。投稿により、投稿者は開発者に対し、作品広場の運営に必要な範囲（表示・検索・ランキング・おすすめ・サムネイル生成・キャッシュ・通報対応・モデレーション・法令対応、および表示形式に合わせるリサイズ等の技術的改変）で、無償・非独占的に利用することを許諾します。宣伝目的の利用は、原則として事前に同意を得ます。他のユーザーによる閲覧・ブックマーク・おすすめ・共有リンクの作成も許諾しますが、複製・再投稿・販売は含みません。投稿者は、投稿に必要な権利・許諾を有することを表明し、保証します。投稿を非公開にした場合または掲載を終了した場合は、許諾は将来に向かって終了します（法令・通報・障害対応のための保持を除きます）。\n13. 生成AIで生成した映像・画像・音声・音楽・素材等を主要な表現要素に使用した場合は、定められた方法で申告しなければならず、虚偽の申告をしてはなりません。申告の誤りに対しては訂正・表示の追加・ランキングからの除外・非表示等の措置を、故意または反復する違反に対しては投稿の停止等の措置を講じることがあります。申告は投稿者本人の申告を基準とし、根拠なく他人の作品を生成AI作品と断定するタグ等は禁止します。他人の声・顔等を模して、本人または公式であると誤認させる投稿も禁止します。\n14. なりすまし（他人・公式・開発者の代理人を装う行為）、他人のアカウントの使用・アカウントの譲渡・貸与、bot・複数アカウント・購入等によるランキング・おすすめ・統計の不正操作、および作品広場のデータの無断大量取得を禁止します。\n15. 権利侵害等の申立ては、お問い合わせフォームまたはsupport@miranima-studio.comで受け付けます。対象作品、権利の内容、侵害箇所、申立者の連絡先等の提供を求めることがあります。確認のうえ、非表示・タグ削除・投稿停止等の措置を行い、申立者へ原則7日以内に結果または措置しない理由を通知するよう努めます。投稿者は措置に対して異議を申し立てることができます。これらの措置は作品広場上の表示等に関するものであり、YouTube本体の動画の削除ではありません。虚偽の申立てによる濫用は禁止します。\n16. 発信者情報は、法令に基づく場合、裁判所の命令がある場合、公的機関の適法な要請がある場合、または本人の同意がある場合を除き、開示しません。情報流通プラットフォーム対処法等に基づく開示請求は、法令の手続と投稿者への意見照会に従って判断します。保有していない情報は開示できません。';

  @override
  String get licenseTermsArt13Title => '第13条（準拠法・裁判管轄）';

  @override
  String get licenseTermsArt13Body =>
      '1. 本規約の解釈にあたっては、日本法を準拠法とします。\n2. 本アプリに関して紛争が生じた場合には、開発者の所在地を管轄する裁判所またはユーザーの住所地を管轄する裁判所（訴額に応じて地方裁判所または簡易裁判所）を第一審の管轄裁判所とします。';

  @override
  String get privacyPolicyArt1Title => '第1条（本ポリシーの位置づけ）';

  @override
  String get privacyPolicyArt1Body =>
      'このプライバシーポリシー（以下「本ポリシー」といいます。）は、本アプリ「NIARIM」（以下「本アプリ」といいます。）における情報の取扱いについて定めるものです。本ポリシーにおいて「開発者」とは、本アプリの提供者をいいます。開発者はMizuki Nakura（名倉瑞月）です。開発者の住所は、第9条の窓口へご請求いただければ遅滞なくお知らせします。本アプリの利用条件全般については別途「利用規約・ライセンス」画面をご確認ください。';

  @override
  String get privacyPolicyArt2Title => '第2条（本アプリが取得しないデータ）';

  @override
  String get privacyPolicyArt2Body =>
      '本アプリは、ユーザーが作成したイラスト・アニメーション等のコンテンツ（プロジェクトデータ・書き出し画像・動画等を含みます。以下同じです。）を、開発者のサーバーへ送信・収集・保存する機能を提供していません。これらのデータは、原則としてユーザーの端末内にのみ保存されます。（クラウド同期機能は搭載していません。）開発者はこれらのコンテンツを自ら保存する機能を持たないため、開発者側での保存期間という概念自体がありません。端末内に保存されたデータは、本アプリの削除機能により随時削除できるほか、アプリをアンインストールした場合はプロジェクト・設定・追加したフォント等のデータも併せて削除されます。（作品広場へ投稿する場合でも、動画ファイル本体はユーザーのGoogleアカウントを通じてYouTubeへ送信され、開発者のサーバーへは送信されません。開発者のサーバーで管理するのは、投稿作品の識別・表示に必要な情報（YouTube動画ID、タイトル、統計情報、投稿日時、タグ等）およびNIARIM User IDです。詳しくは第7条および利用規約第12条をご覧ください。）';

  @override
  String get privacyPolicyArt2AiTrainingClause =>
      '開発者は、ユーザーが作成または投稿したコンテンツ、プロジェクトデータその他の制作データを、生成AIモデルその他の機械学習モデルの学習データとして利用しません。';

  @override
  String get privacyPolicyArt3Title => '第3条（第三者サービスによる情報の取得）';

  @override
  String get privacyPolicyArt3Body =>
      '本アプリは、以下の第三者サービスを組み込んでおり、それぞれのサービス提供者が、サービス提供に必要な範囲で情報を取得する場合があります。本アプリの開発者は、これらの情報を独自に取得・保存する機能を実装していません。（各サービスが取得した情報の管理は、それぞれのサービス提供者のプライバシーポリシーに従います。）ただし、プレミアムの購入確認のために開発者のサーバーに保存する情報については、第7条に示します。\n\n【広告配信（Google AdMob）】\n本項は、広告を表示するAndroid版等にのみ適用されます。Windows版では広告を表示せず、広告識別子（Microsoft Advertising IDを含みます）を取得しません。\n無料版では、Google AdMobを通じて広告を配信しています。広告の配信、効果測定、不正防止等の目的で、広告識別子（Advertising ID）その他の端末情報が、Googleまたはその関連事業者によって取得・利用される場合があります。取得・利用の詳細は、Googleのプライバシーポリシー（https://policies.google.com/privacy）をご確認ください。端末の設定（Android設定アプリの「プライバシー」等）から、広告識別子のリセットや、パーソナライズ広告の無効化が可能です。欧州経済領域（EEA）・英国・スイスにお住まいの場合は、起動時等に表示される同意フォームで、広告のパーソナライズに関する同意設定を選択できます。設定はいつでも本画面下部の「広告の同意設定を変更」ボタンから変更できます。\n\nGoogle Mobile Ads SDKは、広告配信・効果測定・分析・不正防止のため、IPアドレス（おおよその地域の推定に利用される場合があります）、アプリの操作情報（アプリの起動・タップ・動画視聴など）、アプリの動作に関する情報（クラッシュログ・アプリの起動時間・応答停止の割合・電力使用量など）、端末・アカウント識別子（Advertising ID、App Set ID、該当する場合は端末上のアカウントに関連するその他の識別子）を自動的に収集し、Googleまたはそのサービス提供・広告配信を支援する事業者と共有する場合があります。これらの情報は通信時にTLSで暗号化されます。広告のパーソナライズは、上記の同意フォームで選択した設定に従います。\n\n【アプリ内課金（Google Play Billing）】\n本項は、Android版等でGoogle Playからプレミアム機能を購入する場合に適用されます。\nプレミアム機能の購入は、Google Playの決済システムを通じて行われます。クレジットカード番号等の決済情報は、開発者側が直接取得・保持することはありません。決済に関する情報の取扱いは、Google Playの規定に従います。\n\n【アプリ内課金（Microsoft Store）】\nWindows版でプレミアム機能を購入する場合は、Microsoft Storeの決済システムを通じて行われ、購入・請求に関する情報はMicrosoftが処理します。クレジットカード番号等の決済情報を開発者が直接取得・保持することはありません。購入の確認のため、開発者のサーバーはMicrosoftのサービスへ購入状態を照会します。開発者は、Microsoftが発行するStore ID keyそのものを保存せず、購入アイテム識別子のSHA-256ハッシュ値、商品ID、有効期限、検証・確認の時刻、およびその購入が結びつくNIARIMアカウントの記録のみを保存します（第7条）。これらは、プレミアム機能の確認、不正利用の防止、およびAndroid版とWindows版でプレミアムを共通して利用できるようにするために用います。Microsoftによる情報の取扱いは、Microsoftのプライバシーステートメント（https://privacy.microsoft.com/privacystatement）に従います。\n\n【Googleアカウントでのログイン（Google Sign-In）】\n作品広場・オパール・プレミアムの購入の確認を利用するときに限り、Googleアカウントでログインします。ログインの際、Googleから本アプリへ、アカウントの識別子・メールアドレス・表示名等を含む本人確認の情報が渡されます。開発者のサーバーは、この情報を本人確認とNIARIM User ID（第7条）の発行・照合にだけ使い、表示名をサーバーに保存しません。メールアドレスは、運営からのお知らせ（作品の非表示や投稿の停止など、通報の確認結果の連絡）をアプリ内のお知らせとメールで送るためにだけ保存し、アカウントの削除とともに削除します。ログイン状態を保つため、最後にログインしたアカウントの識別子・メールアドレス・表示名と、開発者のサーバーが発行するセッショントークンを、端末内の安全な保存領域に保持し、アプリの起動時にログイン状態を復元します。ログアウトすると、端末内に保持したこれらの情報を消去し、サーバー側のセッションも失効させます（第7条参照）。\n\n【YouTube（YouTube APIサービス）】\n作品広場は、YouTube APIサービスを利用しています。作品を投稿するときは、ユーザーがGoogleアカウントで許可した権限で、動画をユーザー自身のYouTubeチャンネルへアップロードし、チャンネル名とアイコンを取得します。投稿した後に作品管理で動画の設定（タイトル・説明・公開範囲・公開日時・申告・サムネイル）を変えるときは、ユーザーが許可した権限で、その動画の設定を読み取り・変更します。変更の後、作品広場に反映するため、開発者のサーバーがその許可で動画の公開状態を1回読み取ります（許可の情報は保存しません）。投稿した動画は、YouTubeの利用規約（https://www.youtube.com/t/terms）とGoogleのプライバシーポリシー（https://policies.google.com/privacy）に従って扱われます。本アプリへの許可は、Googleのセキュリティ設定のページ（https://security.google.com/settings/security/permissions）からいつでも取り消せます。\n\n【プッシュ通知（Firebase Cloud Messaging）】\n本項はAndroid版にのみ適用されます。Windows版ではFirebase Cloud Messagingを初期化せず、プッシュ通知の識別子（通知トークン等）を発行・登録しません。お知らせはアプリ内の通知一覧で確認できます。\nFirebase Cloud Messaging（FCM）とFirebase Installationsは、Firebaseサービスの提供・維持・改善等のため、通知の設定にかかわらず、アプリのバージョン、Firebase Installation ID（FID。アプリのインストールごとに生成される識別子）、およびFirebaseユーザーエージェントを自動的に収集する場合があります。Firebaseユーザーエージェントには、OSのバージョン、端末の名称・モデル・ブランド・フォームファクタ、アプリのインストール元、アプリで使用するFirebase SDKとそのバージョン等が含まれます。FIDはアプリのインストールを識別するもので、個人または物理的な端末を一意に識別するものではありません。FirebaseユーザーエージェントはFirebaseサービスの提供・維持・改善のためGoogle内部で使用され、ユーザーIDや端末IDとは紐付けられません。Firebaseはこれらの情報をHTTPSで暗号化して送信します。別途、通知トークンは、ユーザーがGoogleアカウントでログインし、作品広場の通知を有効にした場合に限り発行し、開発者のサーバーに登録します。ログイン中に通知を無効にした場合、アプリはサーバーへトークンの削除を依頼します。ログアウトした場合はFCMの自動初期化を停止し、端末上のトークンを削除します。ログアウト後にサーバー側へ残るトークン記録は、FCMが無効と判定した送信時に削除するか、最終登録から180日で自動失効します。\n\n【開発者のサーバー（Amazon Web Services）】\n作品広場・オパール・プレミアムの購入の確認と、お問い合わせ（第9条第4項）の保存に使う開発者のサーバーは、Amazon Web Services, Inc.が提供するクラウド（日本の東京リージョン）で運用しています。\n\n【追加フォントのダウンロード（GitHub）】\n設定画面の「フォント管理」から追加フォントをダウンロードする操作を行った場合に限り、フォントの配布元であるGitHub（GitHub, Inc.）のサーバーへ通信が発生します。この通信はお客様がダウンロードを選択したときにのみ行われ、アプリの起動時や通常の利用では発生しません。送信されるのは通信に必要な情報（IPアドレス、取得するフォントファイルの指定等）のみで、作品データやお客様を特定する情報を送信することはありません。取得された情報の取扱いは、GitHubのプライバシーポリシー（https://docs.github.com/site-policy/privacy-policies/github-privacy-statement）に従います。\n\n【クラッシュ解析・利用状況分析】\n本アプリは、現時点でクラッシュ解析・利用状況分析を目的としたSDKを組み込んでいません。将来これらのサービスを導入する場合は、本ポリシーを更新し、本アプリ内で告知します。\n\n\n通報の内容と通報された作品の公開情報（タイトル・説明・タグ・サムネイル・投稿者名）は、確認の補助のため、Meta Platforms, Inc.（米国）のClaudeへ送ることがあります（通報した人を特定する情報は送りません）。開発者は、委託先を必要かつ適切に監督します。\n\n\n通報の知らせのメールの送信、お問い合わせの送信およびお問い合わせへの返信のため、Resend, Inc.（米国）のメール送信サービスを利用します。開発者は、委託先を必要かつ適切に監督します。\n\n\n公式サイトとお問い合わせフォームの配信のため、Cloudflare, Inc.（米国）のサービスを利用します。開発者は、委託先を必要かつ適切に監督します。';

  @override
  String get privacyPolicyArt4Title => '第4条（Cookie等のトラッキング技術について）';

  @override
  String get privacyPolicyArt4Body =>
      '本アプリ自体はCookieを使用しませんが、第3条記載の広告配信サービス（Google AdMob）が、広告の配信・効果測定のために、これに類する識別技術（広告識別子等）を使用する場合があります。端末から外部へ送信される情報、その送信先および利用目的は、第3条および第6条に示すとおりです。広告識別子は、端末の設定からリセットしたり、パーソナライズ広告を無効化したりできます。広告識別子は、広告が表示される環境（Android版など）でのみ使用され、Windows版では使用しません。';

  @override
  String get privacyPolicyArt5Title => '第5条（お子様の個人情報について）';

  @override
  String get privacyPolicyArt5Body =>
      '本アプリは、13歳未満（お住まいの国・地域の法令がこれより高い年齢を定めている場合は、その年齢未満。たとえば韓国では14歳未満）のお子様を主な対象として意図的に情報を収集するものではありません。保護者の方は、お子様が本アプリを利用する際、必要に応じて端末の設定からパーソナライズ広告の無効化等をご検討ください。13歳未満（お住まいの国・地域の法令がこれより高い年齢を定めている場合は、その年齢未満）のお子様の個人情報を取得したことが判明した場合は、速やかに削除します。未成年者がログイン・投稿・購入等、個人情報の提供を伴う機能を利用する場合は、法定代理人の同意を得るものとします。保護者の方は、お子様の個人情報の開示・削除を第9条の窓口へ請求できます。';

  @override
  String get privacyPolicyArt6Title => '第6条（情報の越境移転について）';

  @override
  String get privacyPolicyArt6Body =>
      '本アプリが利用する次のサービスの提供者は日本国外の事業者であり、情報が日本国外のサーバーで処理される場合があります。\n・Google LLC（米国）：Google AdMob、Google Play Billing、Googleアカウントでのログイン、YouTube、Firebase Cloud Messaging\n・Microsoft Corporation（米国等）：Microsoft Storeでの購入・請求の処理、およびプレミアム購入状態の確認\n・Amazon Web Services, Inc.（米国）：開発者のサーバーの運用（サーバーは日本の東京リージョンに置いています）\n・GitHub, Inc.（米国）：追加フォントのダウンロード\n・Meta Platforms, Inc.（米国）：通報の内容と通報された作品の公開情報（タイトル・説明・タグ・サムネイル・投稿者名）を確認の補助のために Muse へ送ることがあります（通報した人を特定する情報は送りません）\n・Resend, Inc.（米国）：通報の知らせのメールの送信（通報の内容と作品の公開情報）、およびお問い合わせの送信と、お問い合わせへの返信\n・Cloudflare, Inc.（米国）：公式サイトとお問い合わせフォームの配信\n米国の個人情報の保護に関する制度は、個人情報保護委員会が公表している「外国における個人情報の保護に関する制度等の調査」で確認できます。各事業者は、それぞれのプライバシーポリシーに従って情報を取り扱います。\n米国には包括的な連邦個人情報保護法がなく、分野別の法令や州法等により規律されています。外国にある第三者への個人情報の提供については、個人情報保護法第28条に基づき、必要な情報の提供と本人の同意の取得、または同法の基準に適合する体制の整備等の相当措置の継続的な確保を行い、本人の求めに応じて、当該措置に関する情報を提供します。';

  @override
  String get privacyPolicyArt7Title => '第7条（作品広場・オパール・プレミアムの確認における情報の取扱い）';

  @override
  String get privacyPolicyArt7Body =>
      '1. 本アプリは、ユーザーが自らの意思でGoogleアカウントでログインし、「作品広場」機能（利用規約第12条）、オパール（ログインボーナス・ミッション・特典との交換）またはプレミアムの購入の確認を利用する場合に限り、以下の情報を開発者のサーバーで管理します。\n・投稿作品を識別・表示するための情報（YouTube動画ID、タイトル、統計情報、投稿日時、タグ等）\n・ログインしたユーザーに発行するNIARIM User ID（Googleアカウントとは別に本アプリ内部で発行する識別子）\n・ログイン状態を保つためのセッション記録（セッショントークンのSHA-256ハッシュ値、発行したアプリの種類（スマホ版／Windows版）、発行日時、最終利用日時、有効期限。有効期限は発行または延長から365日で、利用に応じて延長します。セッショントークンそのものはサーバーに保存しません。ログアウトまたはアカウントの削除で失効・削除します）\n・連携したYouTubeチャンネルの公開情報（チャンネル名、チャンネルアイコンの画像URL）。これは投稿者名・アイコンの表示に用いるため、開発者のサーバーに複製して保持します\n・通報機能を利用した場合の通報内容および通報者のNIARIM User ID\n・規約に反する投稿への対応の記録（非表示にした作品の数、投稿の停止の状態）\n・ブロックした相手のNIARIM User ID\n・フォローした相手のNIARIM User ID、およびフォロー数・フォロワー数\n・ブックマークした作品のIDおよびブックマークした日時\n・おすすめした作品のIDおよびおすすめした日時\n・作品に付けられたタグ（第4項参照）\n・プッシュ通知を有効にした場合の端末トークン（通知の宛先を特定するための識別子。通知の送信のみに用います）\n・プレミアムの購入を確認するための情報（購入した商品のID、確認の結果と有効期限、検証・確認の時刻。Google Playで購入した場合はGoogle Playが発行する購入トークンのSHA-256ハッシュ値、Microsoft Storeで購入した場合はStore ID keyそのものではなく購入アイテム識別子のSHA-256ハッシュ値と、その購入が結びつくNIARIMアカウントの記録）\n・オパールの残高と増減の履歴、ログインボーナス・ミッションの達成と受け取りの記録、特典との交換の記録\n・リワード広告を最後まで見たことの確認の記録（Google AdMobから届く報酬の確認の取引ID・報酬の量・日時）\n・リワード広告の国別単価を判定するため、送信元のIPアドレスから導出した国コード（ISO）のみを報酬の受付記録に保存します。IPアドレス自体は保存しません\n2. 投稿された動画ファイル本体はYouTube上に保存され、開発者のサーバーには保存されません。\n3. 前2項の情報は、本条の機能の提供（ログイン状態の維持、作品の一覧表示・ランキング・検索、通報への対応、投稿上限の管理、フォロー・ブックマーク・おすすめの反映、通知の送信、プレミアムの購入の確認、オパールの付与・交換と不正な付与の防止等）の目的の範囲内でのみ利用します。開発者はこれらの情報を広告配信の目的で第三者へ提供しません。\n4. タグは、投稿者以外のユーザーも追加・削除できます（投稿者は自分の作品のタグをロックして編集を禁止できます）。タグは作品広場上で公開され、誰が付けたかは表示されません。\n5. フォロー中のユーザー、フォロワー、ブックマークした作品の一覧は、本人だけが閲覧できます。他のユーザーには、フォロー数とフォロワー数だけを表示します。フォロー、ブックマークまたはおすすめを行っても、相手にその操作を知らせる個別通知は送信されません。\n6. YouTubeで限定公開の作品もランキングの対象です。投稿作品を非公開にした場合、またはYouTube上で動画が非公開・削除された場合、当該作品は作品広場の一覧・ランキングに表示されなくなります。YouTube上で動画が削除されたことを確認した場合は、開発者のサーバーからも当該作品の記録を削除します（同じ動画が再び投稿されないようにするための作品IDのみの記録は残します）。NIARIMのアカウント（NIARIM User ID）は、アプリの設定または公式サイトのプライバシーポリシーから開く削除ページで、Googleアカウントによる本人確認のうえ、ユーザー自身の操作で削除できます。削除すると、当該アカウントに結びつく作品広場の投稿・フォロー・ブックマーク・おすすめ・ブロック・通報、オパールの残高・履歴・特典、通知と端末トークン、ログインセッション、プレミアム購入確認の記録（購入トークン・購入アイテム識別子のハッシュ値と所有アカウントの結合記録を含みます）等を順次削除し、元に戻すことはできません。削除後は、次のものだけを保持します：古いログインを受け付けないためのGoogleアカウントの識別子のハッシュ値（2時間）、手続きの完了を確認するための個人を識別しない記号（24時間）、広告報酬の二重付与を防ぐための、個人を識別する情報を取り除いた受付記録（既存の有効期限まで）、削除した作品が再び表示されないようにするための作品IDのみの記録。障害時に一時的に保存したデータは7日以内、サーバーの記録（ログ）は1か月以内に自動で削除されます。端末内の作品、YouTube上の動画、およびGoogle Play・Microsoft Storeの定期購入自体は本削除の対象外であり、アカウントを削除しても定期購入は解約されません。定期購入は、購入した各ストアで管理・解約してください。その他の記録の削除を希望する場合は、第9条の窓口へご連絡ください。\n7. 開発者は、前各項の情報を守るため、サーバーとの通信を暗号化し、サーバーの情報を扱える者とその権限を必要な範囲に限っています。\n8. 本条の機能を利用しない場合、本条に基づく情報の取扱いは発生しません。（第2条の原則どおり、開発者のサーバーへの送信は行われません。ただし、公式サイトのお問い合わせフォームから送られたお問い合わせと、support@miranima-studio.comへ直接送られたメールは、第9条第4項のとおり開発者のサーバーに保存します。）';

  @override
  String get privacyPolicyArt8Title => '第8条（本ポリシーの変更）';

  @override
  String get privacyPolicyArt8Body =>
      '開発者は、法令の改正、本アプリの内容の変更その他必要と判断した場合、本ポリシーを変更することがあります。本ポリシーを変更する場合、変更内容および効力発生日を、本アプリ内その他適切な方法により、事前に周知します。';

  @override
  String get privacyPolicyArt9Title => '第9条（開示等の請求・苦情・お問い合わせ）';

  @override
  String get privacyPolicyArt9Body =>
      '1. ユーザーは、開発者が保有するご自身の個人情報について、利用目的の通知、開示、訂正・追加・削除、利用の停止・消去、第三者への提供の停止を請求できます。下記の窓口へご連絡ください。ご本人であることを確認したうえで、法令に従い遅滞なく対応します。手数料はいただきません。\n2. 本ポリシーおよび個人情報の取扱いに関する苦情・ご相談も、下記の窓口で受け付けます。\n3. 欧州経済領域（EEA）・英国・米国の一部の州などにお住まいの方は、お住まいの地域の法令に基づく権利（アクセス、訂正、削除、処理の制限、データポータビリティ、異議、同意の撤回、監督機関への苦情の申立て等）を行使できます。開発者は、第7条の情報を、ユーザーが求めた機能を提供するため（契約の履行）および不正を防ぐため（正当な利益）に処理します。第4項のお問い合わせとメールの情報はお問い合わせに対応するため（正当な利益）に処理します。広告のパーソナライズは、第3条の同意フォームで選んだ設定に従います。開発者は個人情報を販売しません。\n4. 公式サイトのお問い合わせフォームから送られたお問い合わせは、メールで開発者に届きます。あわせて、対応のため、このお問い合わせと、support@miranima-studio.comへ直接送られたメールについて、お名前・メールアドレス・お問い合わせの種類と内容（メールでは件名と本文）・受け付けた日時と、添付ファイルの名前・種類・大きさを、開発者のサーバー（日本の東京リージョン）に保存します（添付ファイルそのものは保存しません）。サーバーに保存した内容は、受け付けてから1年が過ぎると自動で削除します。\n5. 開示等の請求にあたっては、ご本人であること（代理人による請求の場合は、その代理権）を確認します。開示は、電磁的記録の提供その他の法令に定める方法により行い、開示しない場合はその理由を説明します。第三者提供記録についても、開示を請求できます。\n6. 開発者は、通信の暗号化、アクセス権限の最小化、委託先の監督等の安全管理措置を講じます。\n7. 漏えい等の事態が生じた場合は、個人情報保護法第26条に基づき、個人情報保護委員会への報告および本人への通知を行います。\n本ポリシーに関するお問い合わせは、下記の連絡先までご連絡ください。\nsupport@miranima-studio.com';

  @override
  String get privacyPolicyAdConsentButton => '広告の同意設定を変更';

  @override
  String get tipsPcDexLayoutTitle => 'ワイド画面ではPCモード（DeX）の本格レイアウトに';

  @override
  String get tipsPcDexLayoutDesc =>
      'Chromebookやタブレット×キーボード、DeXなど画面の広い環境で使うと、ドッキングパネル方式の本格的なレイアウトへ自動で切り替わります。Android版ではワークスペース設定から常にPCモード・常にスマホモードへ手動で固定することもできるので、外部ディスプレイに接続して作業するときなどにも活用できます。Windows版は常にPCレイアウトです。';

  @override
  String get workspaceTimelineSection => 'タイムライン表示';

  @override
  String get workspaceTimelineHint =>
      '動画・音源トラックの1行あたりの高さを5段階で調整できます。指2本でのピンチイン・ピンチアウトでも、タイムライン上のフレーム幅を一時的に拡大縮小できます。';

  @override
  String get workspaceTimelineTrackHeightLabel => 'トラックの高さ';

  @override
  String get workspaceTimelinePreviewLabel => 'プレビュー';

  @override
  String get workspaceEndCardSection => 'エンドマーク';

  @override
  String get workspaceEndCardHint =>
      '作品ごとの表示設定がない場合に使う設定です。エンドマーク特典が有効な間に適用され、期限後も設定は保存されます。GIFの隅のロゴにも同じ設定が使われます。';

  @override
  String get workspaceEndCardDefaultHiddenTitle => 'エンドマークをデフォルトで非表示にする';

  @override
  String get tipsTransparentColorTitle => '透明色はただの消しゴムじゃない、ペンと同じ感覚で使える';

  @override
  String get tipsTransparentColorDesc =>
      '透明色を選ぶと、ブラシ・投げ縄・図形など好きなツールでそのまま「消す」ことができます。ブラシの筆圧や滑らかさをそのまま活かして輪郭だけ丸く削ったり、グラデーションブラシで境界をふわっと透明にぼかしたりと、消しゴムツールにはない繊細な表現が可能です。';

  @override
  String get tipsQuickToolVariantTitle => '早替えツールはツール違いだけでなくブラシ・サイズ違いも登録できる';

  @override
  String get tipsQuickToolVariantDesc =>
      '早替えツールには、ペン・消しゴムのようなツールの切り替えだけでなく、同じペンでもブラシの種類が違うものや、同じ消しゴムでもサイズ違いのものを別々に登録できます。よく使う組み合わせだけを厳選して並べておけば、細かい設定変更のたびにパネルを開き直す手間が減ります。';

  @override
  String get tipsCommonLayerLipSyncTitle => '共通レイヤーは背景だけでなく人物の容量削減にも使える';

  @override
  String get tipsCommonLayerLipSyncDesc =>
      '背景だけでなく、人物レイヤーそのものを共通レイヤー化するのも有効です。口や瞬きする瞳など、フレームごとに変化する部分だけを通常レイヤーとして重ね、体や髪など動かない部分は共通レイヤーにしておけば、口パクや瞬きのアニメーションでも容量を大きく削減できます。';

  @override
  String get tipsCommonLayerKeyframeTitle => '共通レイヤー×レイヤーキーフレームでも容量削減できる';

  @override
  String get tipsCommonLayerKeyframeDesc =>
      '共通レイヤーはレイヤーキーフレームで位置・拡大・回転を動かせます。フレームごとに描き直す代わりに、1枚の絵を共通レイヤー化してキーフレームで動かすだけで、容量を増やさずに簡単な動きを付けられます。';

  @override
  String get tipsTransferCustomizationTitle => '引き継ぎ機能で端末を変えてもいつもの使い心地のまま';

  @override
  String get tipsTransferCustomizationDesc =>
      '引き継ぎ（.niatra）機能では、ブラシ・テーマ・ツールバーの並び・パレットなどカスタマイズした設定をまとめて別端末へ移せます。機種変更や複数端末の使い分けをしても、毎回イチから設定し直す必要がありません。';

  @override
  String get tipsBlendModeUsageTitle => 'ブレンドモードは目的別に使い分けると効果的';

  @override
  String get tipsBlendModeUsageDesc =>
      '影をつけたい時は「乗算」、光や輝きを足したい時は「スクリーン」や「加算・発光」、陰影に質感を出したい時は「オーバーレイ」や「ソフトライト」が向いています。同じ色でもブレンドモードを変えるだけで印象が大きく変わるので、まずは候補をいくつか切り替えて見比べてみるのがおすすめです。';

  @override
  String get timelineSaveFailedDialogTitle => '保存に失敗しました';

  @override
  String get timelineSaveFailedDialogBody => '保存に失敗しました。もう一度お試しください。';

  @override
  String get licenseSectionIcons => '使用アイコンについて';

  @override
  String get layerPanelMergeAllVisibleTooltip => '表示中の全レイヤーを結合';

  @override
  String get canvasBrushSliderToggleLabel => '詳細';

  @override
  String get canvasFingerRangeLabel => '範囲';

  @override
  String get canvasFingerStrengthLabel => '度合い';

  @override
  String get helpMeshTransformTitle => '自由変形・メッシュ変形';

  @override
  String get helpMeshTransformDesc =>
      'キャンバス右上の設定/編集メニューから開ける、レイヤー全体を対象にした変形ツールです。範囲選択の変形と異なり選択範囲は不要で、角や格子点を指で個別にドラッグして自由な形に変形できます。コントロールパネルの分割数スライダーでメッシュを最大10×10まで細かくでき、2本の指で別々の点を同時につまめば回転・拡大縮小のような操作も直感的に行えます。';

  @override
  String get layerPanelBrightnessToAlphaLabel => '明度で透過';

  @override
  String get layerPanelBrightnessToAlphaHint =>
      '白い部分ほど透明にします。色はそのまま半透明になります（白背景が消えるのではなく、絵全体が薄くなるイメージ）。';

  @override
  String get layerPanelBrightnessToAlphaColorButton => 'カラー';

  @override
  String get layerPanelBrightnessToAlphaGrayButton => 'グレー';

  @override
  String get tipsRoughLayerRescueTitle => '下描きに線画を描いてしまった時は「明度で透過」で救出';

  @override
  String get tipsRoughLayerRescueDesc =>
      '下描きレイヤーに誤って線画を重ねて描いてしまっても、レイヤーを消さずに線画だけを取り出せます。①新しいレイヤーを追加し、ブレンドモードを「除算」にする。②スポイトで下描きの色を拾い、その除算レイヤー全体を塗りつぶす（下描きが薄くなります）。③除算レイヤーを複製すると、下描きが完全に消えます。④レイヤーパネルの「表示中の全レイヤーを結合」で1枚にまとめる。⑤結合したレイヤーの三点メニューから「明度で透過（グレー）」を選べば、白い部分が透明になり線画だけが残ります。';

  @override
  String get timelineEffectTypeMonochrome => '単色化フィルター';

  @override
  String get filterNameColorAdjust => '色調調整';

  @override
  String get filterColorAdjustSaturationLabel => '彩度';

  @override
  String get filterColorAdjustBrightnessLabel => '明度';

  @override
  String get filterColorAdjustContrastLabel => 'コントラスト';

  @override
  String get filterColorAdjustValueLabel => '輝度';

  @override
  String get canvasColorAdjustTitle => '色調調整';

  @override
  String get canvasColorAdjustAddToDrawFilter => '描画フィルターに追加する';

  @override
  String get canvasColorAdjustAddToEffectFilter => '演出フィルターに追加する';

  @override
  String canvasColorAdjustDrawFilterAdded(String name) {
    return '描画フィルターに「$name」を追加しました。';
  }

  @override
  String canvasColorAdjustEffectFilterAdded(String name) {
    return '演出フィルターに「$name」を追加しました。タイムラインで確認できます。';
  }

  @override
  String get canvasColorAdjustMenuTitle => '色調調整';

  @override
  String get canvasEditMenuReferenceWindow => '資料ウィンドウ';

  @override
  String get canvasEditMenuGroupView => '表示';

  @override
  String get canvasEditMenuGroupEdit => '編集';

  @override
  String get canvasEditMenuGroupAutomation => '自動化と入力';

  @override
  String get canvasEditMenuReferenceWindowSubtitle => '三面図・資料画像をフローティング表示';

  @override
  String get referenceWindowTitle => '資料ウィンドウ';

  @override
  String get referenceWindowSelectImageButton => '画像を選択';

  @override
  String get referenceWindowClearImage => '画像を外す';

  @override
  String get referenceWindowResetView => '表示を元に戻す';

  @override
  String get workspaceDockPanelSection => 'PCモード版で既定で開くパネル';

  @override
  String get workspaceDockPanelHint =>
      'PC/DeXモードでは、チェックした複数のパネルを同時にドッキング表示できます（スマホ版は誤操作防止のため対象外）。';

  @override
  String get workspaceDockPanelBrush => 'ブラシ';

  @override
  String get workspaceDockPanelColorPicker => 'カラーピッカー';

  @override
  String get workspaceDockPanelLayer => 'レイヤー';

  @override
  String get workspaceDockPanelTone => 'トーン';

  @override
  String get workspaceDockPanelStamp => 'スタンプ';

  @override
  String get workspaceDockPanelPenSubTool => 'ペン';

  @override
  String get workspaceDockPanelBrushParams => '太さ・不透明度';

  @override
  String get workspaceDockPanelOnionSkin => 'オニオンスキン';

  @override
  String get workspaceDockPanelRuler => '定規';

  @override
  String get workspaceDockPanelFilter => 'フィルター';

  @override
  String get workspaceDockPanelQuickTool => '早替えツール';

  @override
  String get workspaceDockPanelColorAdjust => '色調調整';

  @override
  String get workspaceDockPanelCanvasPreview => 'ナビゲーター';

  @override
  String get workspaceDockPanelEraser => '消しゴム';

  @override
  String get workspaceDockPanelFill => '塗り';

  @override
  String get workspaceDockPanelSelection => '範囲選択';

  @override
  String get workspaceDockPanelTransform => '変形';

  @override
  String get workspaceDockPanelBlur => 'ぼかし・歪み';

  @override
  String get workspaceDockPanelShape => '図形';

  @override
  String get workspaceDockPanelText => 'テキスト';

  @override
  String get workspacePcLayoutButton => 'PCレイアウト設定';

  @override
  String get pcWorkspaceResizeGrip => 'ドラッグしてサイズを変更';

  @override
  String get pcWorkspaceLayoutScreenTitle => 'PCレイアウト設定';

  @override
  String get pcWorkspaceLayoutIntroHint =>
      'PCモード（横画面＋マウス・ペンタブ接続）でキャンバス画面を開いた際の、パネルの並び順・幅を調整できます。';

  @override
  String get pcWorkspaceLayoutToolOrderSection => 'ツールパネルの並び順';

  @override
  String get pcWorkspaceLayoutRightOrderSection => 'レイヤー等パネルの並び順';

  @override
  String get pcWorkspaceLayoutResetWidthButton => '幅と高さをデフォルトに戻す';

  @override
  String get pcWorkspaceLayoutResetOrderButton => '並び順をデフォルトに戻す';

  @override
  String get pcWorkspaceLayoutResetWorkspaceConfirmBody =>
      'パネルの並び順・幅・高さ・収納状態・自動収納の設定と、最初から開くパネルをデフォルトに戻します。';

  @override
  String get pcWorkspaceLayoutResetSizeConfirmBody => 'パネルの幅と高さをデフォルトに戻します。';

  @override
  String get pcWorkspaceLayoutResetOrderConfirmBody => 'パネルの並び順をデフォルトに戻します。';

  @override
  String get canvasPreviewNavigatorTitle => 'ナビゲーター';

  @override
  String get canvasEditMenuPreviewNavigator => 'ナビゲーター';

  @override
  String get canvasEditMenuPreviewNavigatorSubtitle => '全体を縮小表示（ナビゲーター）';

  @override
  String get filterNamePrism => 'プリズム';

  @override
  String get filterNameThreshold => '二値化';

  @override
  String get filterMonochromeColorLabel => '単色化の色';

  @override
  String get filterThresholdLabel => '閾値';

  @override
  String get filterNameFisheye => '魚眼レンズ';

  @override
  String get filterFisheyeStrength => '歪み';

  @override
  String get filterNameChromaticAberration => '色収差';

  @override
  String get filterChromaticAberrationStrength => 'ずれの強さ';

  @override
  String get filterNameLensDistortion => '眼鏡断層';

  @override
  String get filterLensDistortionStrength => 'レンズの強さ（負で凹レンズ、正で凸レンズ）';

  @override
  String get filterLensDistortionOffsetX => '中心位置の微調整（左右）';

  @override
  String get filterNamePixelate => 'ドット絵';

  @override
  String get filterNameAuroraHologram => '質感変更';

  @override
  String get filterAuroraHologramStrength => 'フィルター強度';

  @override
  String get filterAuroraHologramBrightness => '明度';

  @override
  String get filterAuroraHologramSaturation => '彩度';

  @override
  String get filterHologramKeepLines => '線画を残す';

  @override
  String get filterHologramKeepLinesHint =>
      '黒に近い細い線（同じレイヤーに描いた線画）は元の色のまま残し、面にだけ質感をかけます。';

  @override
  String get filterHologramAutoRelief => '自動立体';

  @override
  String get filterHologramAutoReliefHint =>
      'オフでは元絵の明暗に沿って色が変わり、陰影はそのまま残ります。オンにすると形に合わせて自動で立体感と陰影を付けます。';

  @override
  String get filterAuroraHologramPresetSilverHologram => 'オーロラホログラム';

  @override
  String get filterAuroraHologramPresetSilverFoil => 'プラチナシルバー';

  @override
  String get filterAuroraHologramPresetSampledGold => 'サンプルゴールド';

  @override
  String get filterAuroraHologramPresetLuminousPearl => 'ルミナスパール';

  @override
  String get filterAuroraHologramPresetAuroraPastel => 'オーロラパステル';

  @override
  String get filterAuroraHologramPresetDarkRainbow => 'ダークレインボー';

  @override
  String get filterNameBackgroundBlend => '背景馴染ませ';

  @override
  String get filterBackgroundBlendDirection => '影と光（連動）の向き';

  @override
  String get filterBackgroundBlendLength => '影と光（連動）の長さ';

  @override
  String get filterBackgroundBlendBlur => 'ぼかし具合';

  @override
  String get filterPixelateBlockSize => 'ブロックサイズ';

  @override
  String get filterPixelateDither => 'ディザリング';

  @override
  String get filterPixelateDitherHint => '1色では元の色から遠い所を、使える色を規則正しく並べて近づけます';

  @override
  String get filterPixelateModeBlock => 'ブロックサイズを指定';

  @override
  String get filterPixelateModeDots => 'ドット数を指定';

  @override
  String get filterPixelateDotsWide => '横のドット数';

  @override
  String get filterPixelateDotsHigh => '縦のドット数';

  @override
  String filterPixelateDotsSummary(int wide, int high) {
    return '横$wide×縦$highドット';
  }

  @override
  String get filterLensDistortionOffsetY => '中心位置の微調整（上下）';

  @override
  String get filterLensDistortionNoMaskHint =>
      'レンズにする範囲（眼鏡のレンズ部分など）を、「ペン」か「バケツ」でキャンバスに塗ってください。選択範囲や選択レイヤーがあれば、その範囲から始まります。';

  @override
  String get filterLensMaskTitle => 'レンズの範囲';

  @override
  String get filterLensMaskPen => 'ペン';

  @override
  String get filterLensMaskEraser => '消しゴム';

  @override
  String get filterLensMaskBucket => 'バケツ';

  @override
  String get filterLensMaskBrushSize => 'ペンの太さ';

  @override
  String get filterLensMaskClear => '範囲を消す';

  @override
  String get filterSelectionOnlyHint => '選択範囲の中だけに適用されます';

  @override
  String get tipsStockingDenierTitle => 'ストッキング・タイツはデニールが上がるほど濃く、透けにくくなる';

  @override
  String get tipsStockingDenierDesc =>
      'トーン一覧では30デニール未満をストッキング、30デニール以上をタイツと呼んでいます。デニールは糸の太さを表す数です。網目の間隔はどれも同じで、デニールが上がるほど糸が太くなり、色が濃く、肌が透けにくくなります。20デニールは肌がはっきり透け、80デニールはほとんど透けない黒いタイツのように見えます。キャラクターの脚に合わせて選んでください。';

  @override
  String get tipsFisheyeChromaticTitle => '魚眼レンズ・色収差フィルターでレンズらしい歪み・にじみを演出';

  @override
  String get tipsFisheyeChromaticDesc =>
      '魚眼レンズフィルターは画面中心を膨らませ、周辺を圧縮することで広角・魚眼レンズで撮ったような湾曲を再現します。色収差フィルターはRGBチャンネルを少しずつずらすことで、安いレンズで撮影したときのような色のにじみを再現します。どちらも描画フィルター（レイヤーへ直接適用）・演出フィルター（タイムライン上で範囲指定して適用）の両方から使えます。魚眼レンズの中心は、キャンバス上の＋をドラッグしても動かせます。';

  @override
  String get tipsLensDistortionTitle => '眼鏡断層フィルターで、眼鏡のレンズ越しの歪みを再現';

  @override
  String get tipsLensDistortionDesc =>
      '眼鏡断層フィルターを選び、レンズにする範囲（眼鏡のレンズ部分など）をパネルの「ペン」でキャンバスに塗るか、「バケツ」で線に囲まれた所をタップすると、その範囲だけに局所的な歪みをかけられます。はみ出したら「消しゴム」で消せ、塗った範囲は元に戻す・やり直すで1手ずつ戻せます。選択範囲や選択レイヤーがあれば、その範囲から始まります。レンズの強さのスライダーは負の値で凹レンズ風に縮小、正の値で凸レンズ風に拡大し、中心位置も微調整できます。両目分のレンズを塗って一括で適用することも可能です。塗った範囲は書き出し・最終的な絵には写り込みません。眼鏡以外にも、カメラのレンズ越しに景色を見ているような歪みを再現したいときにも使えます。背景など広い範囲を塗り、弱めの強さにするのがおすすめです。';

  @override
  String get tipsSphereShadingTitle => '球体陰影フィルターで丸い立体感を一度に付ける';

  @override
  String get tipsSphereShadingDesc =>
      '球体陰影フィルターは、楕円の光の内側を光色、外側を影色で、描いてあるところにだけ重ねます。光の位置と大きさはスライダーのほか、キャンバス上の＋（位置）と丸いつまみ（大きさ）のドラッグでも変えられ、境目のぼかしで球のような柔らかい陰影にできます。影色・光色はそれぞれブレンドモードを選べ（例：影は乗算、光はスクリーン）、「まとめて1つで」にすると影色から光色へのグラデーションを1つのブレンドモード（ハードライト等）で重ねます。色は透明にもでき、透明にした側は何もしません。選択範囲か選択レイヤーがあれば、その範囲だけに付きます。';

  @override
  String get tipsBackgroundBlendTitle => '背景と人物をなじませる手順';

  @override
  String get tipsBackgroundBlendDesc =>
      '描いた人物を背景の写真や絵になじませるには、まず人物のレイヤーで描画フィルター「背景馴染ませ」をかけます。描いた色の明るさ・彩度が背景の範囲に収まり、背景の色の方向（オーバーレイ）、背景の影の色の影と光（ハードライト）、照り返し（スクリーン）、ネオンのような強い光（加算・発光）がまとめて入ります。さらに整えるなら、大きな影から乗算かハードライトのレイヤーに描き足し、ガラスや金属など素材ごとの映り込みや輪郭の光をスクリーン・加算・発光のレイヤーで足します。見せたい所（顔など）は明るく鮮やかに残し、周辺減光で周りを少し暗くすると主役が引き立ちます。最後にトーンカーブやレベル補正で全体の色を整えます。';

  @override
  String get tipsLineArtExtractionTitle => '色調調整・二値化・明度で透過を組み合わせて線画を抽出する';

  @override
  String get tipsLineArtExtractionDesc =>
      '色調調整でコントラストを強めて線を際立たせたあと、二値化フィルターで画像を白黒2色に分けると、線とそれ以外がはっきり分離します。二値化の閾値はスライダーで自由に調整でき、線の太さ・かすれ具合を好みに合わせられます。仕上げにレイヤーの三点メニューにある「明度で透過（グレー）」を使うと、白い部分（線以外）だけが透過し、線画だけを抽出できます。写真や下描きから線画だけを取り出したいときに便利です。';

  @override
  String get tipsLineColorUsageTitle => '線画色は用途で使い分けると仕上がりが変わる';

  @override
  String get tipsLineColorUsageDesc =>
      'パーツの輪郭をはっきり見せつつ線を周囲になじませたい場合は、「線画色」を「色トレス・線画馴染ませ」にします。影やハイライトを塗るパーツでは、「線画色」を「塗り色と同じ」にすると、線画も塗り色に合わせて色づき、線だけが濃く浮くのを防げます。意図的に別の線色を使いたい場合は「指定色」を選びます。';

  @override
  String get tipsBlushAutofillTitle => '頬の赤みも自動塗りでふんわり乗せられる';

  @override
  String get tipsBlushAutofillDesc =>
      '線画色を指定色にして透明色を選び、塗り色を放射：中央→外側にして頬の赤みと透明色の2色を指定すると、肌の上に頬の赤みだけをふわっと重ねられます。赤みの不透明度と色の切り替え位置を調整すると、境界がより馴染みやすくなります。';

  @override
  String get autofillPartResetTraceButton => 'デフォルトに戻す';

  @override
  String get premiumScreenTitle => 'プレミアム';

  @override
  String get premiumComparisonPremium => 'プレミアム';

  @override
  String premiumRegisteredDateLabel(String date) {
    return '登録日: $date';
  }

  @override
  String premiumNextRenewalDateLabel(String date) {
    return '次回更新日: $date';
  }

  @override
  String get workspaceAppliedSnackbar => 'ワークスペース設定を反映しました';

  @override
  String get workspaceSaveAsButton => 'ワークスペースに名前を付けて保存・上書き保存';

  @override
  String get workspaceShareButton => 'ワークスペースを共有';

  @override
  String get workspaceShareSelectTitle => '共有するワークスペースを選択';

  @override
  String workspaceShareFailedSnackbar(String error) {
    return '共有に失敗しました: $error';
  }

  @override
  String get workspaceImportFromFileButton => '外部ファイルを読み込み';

  @override
  String workspaceImportFailedSnackbar(String error) {
    return '読み込みに失敗しました: $error';
  }

  @override
  String get workspaceNameRequiredError => '名前を入力してください';

  @override
  String get workspaceOverwriteSelectTitle => '上書きするワークスペースを選択';

  @override
  String get workspaceOverwriteConfirmTitle => '上書きの確認';

  @override
  String workspaceOverwriteConfirmBody(String name) {
    return '「$name」を現在の設定で上書きします。元の内容は削除されます。よろしいですか？';
  }

  @override
  String get workspaceOverwriteButton => '上書き保存';

  @override
  String get splashCommunityButtonTitle => '作品広場';

  @override
  String get splashCommunityButtonSubtitle => '投稿作品をみる';

  @override
  String get splashCreateButton => '作品をつくる';

  @override
  String get communitySampleBadge => '見本データ';

  @override
  String get communityScreenTitle => '作品広場';

  @override
  String get communityTabNew => '新着';

  @override
  String get communityTabRanking => 'ランキング';

  @override
  String get communityTabFavoriteAuthors => 'フォロー中';

  @override
  String get communitySearchHint => '作品タイトル・投稿者名で検索';

  @override
  String get communitySearchClearTooltip => '検索語を消す';

  @override
  String get communityEmptyState => '作品がありません';

  @override
  String get communityFilterNoResults => '絞り込みに合う作品がありません';

  @override
  String get communityClearFilters => '絞り込みを解除';

  @override
  String get communitySearchPendingHint => '入力した言葉はまだ検索していません。「検索」を押すと結果が変わります';

  @override
  String communitySearchNoResults(String query) {
    return '「$query」に一致する作品が見つかりませんでした';
  }

  @override
  String get communityTagSearchHint => 'タグ名で検索';

  @override
  String get communityAddTagButton => 'タグを追加';

  @override
  String get communityAddTagDialogTitle => 'タグを追加';

  @override
  String get communityAddTagDialogHint => 'タグ名を入力';

  @override
  String get communityTagLockTooltip => 'タグをロック（投稿者のみ）';

  @override
  String get communityTagUnlockTooltip => 'タグのロックを解除（投稿者のみ）';

  @override
  String get communityRemoveTagTooltip => 'タグを削除';

  @override
  String get communityPostButton => '投稿する';

  @override
  String get communityRankingPeriodAllTime => '累計';

  @override
  String get communityRankingPeriodYearly => '年間';

  @override
  String get communityRankingPeriodMonthly => '月間';

  @override
  String get communityRankingPeriodWeekly => '週間';

  @override
  String get communityRankingPeriodDaily => 'デイリー';

  @override
  String get communityRankingSortBookmarks => 'ブックマーク数';

  @override
  String get communityRankingSortAscendingTooltip => '昇順（少ない順）';

  @override
  String get communityRankingSortDescendingTooltip => '降順（多い順）';

  @override
  String communityWorkDetailPostedLabel(String date) {
    return '$dateに投稿';
  }

  @override
  String get communityWorkDetailViewOnYoutube => 'YouTubeでみる';

  @override
  String get communityWorkDetailViewOnYoutubeShort => 'YouTube';

  @override
  String get communityWorkDetailBookmarkAdd => 'ブックマーク';

  @override
  String get communityWorkDetailBookmarkAddShort => 'ブクマ';

  @override
  String get communityWorkDetailBookmarkRemove => 'ブックマーク済';

  @override
  String get communityWorkDetailBookmarkRemoveShort => 'ブクマ済';

  @override
  String get communityWorkDetailReportButton => '通報';

  @override
  String get communityWorkDetailBlockButton => 'ブロック';

  @override
  String get communityVisibilityCardTitle => '作品広場での公開状態';

  @override
  String get communityVisibilityPublishedDesc => '公開中：新着・投稿者別作品一覧に表示されています。';

  @override
  String get communityVisibilityHiddenDesc =>
      '非公開中：新着・ランキング・投稿者別作品一覧から非表示です（YouTube側の公開設定とは独立した設定です）。';

  @override
  String get communityVisibilityHiddenBadge => '非公開';

  @override
  String get communityWorkDetailTitle => '作品詳細';

  @override
  String get communityWorkHiddenByFilterMessage =>
      '表示フィルターの設定により、この作品は非表示になっています';

  @override
  String get communityWorkHiddenByMuteMessage =>
      'このユーザーをミュートしているため、この作品は表示されません';

  @override
  String get communityBookmarkAddedMessage => 'この作品をブックマークしました';

  @override
  String get communityBookmarkRemovedMessage => 'ブックマークを解除しました';

  @override
  String get communityRecommendAddedMessage => 'この作品をおすすめしました';

  @override
  String get communityRecommendRemovedMessage => 'おすすめを解除しました';

  @override
  String get communityEditFailed => '変更を保存できませんでした。通信状態を確認して、もう一度お試しください。';

  @override
  String get communityEditSignInRequired => '変更するにはGoogleアカウントでログインしてください';

  @override
  String get communityFloatingPreviewDetailButton => '詳細へ';

  @override
  String get communityFloatingPreviewResizeTooltip => 'プレビューのサイズを変更';

  @override
  String get communityFloatingPreviewMoveHint =>
      'ドラッグで移動できます。Alt＋矢印キーでも移動できます。';

  @override
  String get communityFloatingPreviewCompactHint => 'この作品は詳細画面で確認できます。';

  @override
  String communityAuthorWorksCount(int count) {
    return '$count作品';
  }

  @override
  String communityAuthorFollowerCount(int count) {
    return 'フォロワー$count人';
  }

  @override
  String communityAuthorFollowingCount(int count) {
    return 'フォロー$count人';
  }

  @override
  String get communityFollowNotificationsTooltip => '通知';

  @override
  String get communityFollowNotificationsEmpty => '通知はありません';

  @override
  String get communityFollowNotificationsSignInRequired =>
      '作品広場の通知を見るには、Googleアカウントでログインしてください。';

  @override
  String get communityNoWorksMessage => '作品がありません';

  @override
  String get communityFavoriteAuthorFollow => 'フォロー';

  @override
  String get communityFavoriteAuthorFollowing => 'フォロー中';

  @override
  String get communityFavoriteAuthorsEmptyTitle => 'フォロー中の作者がいません';

  @override
  String get communityFavoriteAuthorsEmptyBody =>
      '気に入った投稿者のページで「フォロー」すると、ここにその人の新着作品が並びます。';

  @override
  String get communityRepostCount => 'おすすめ数';

  @override
  String get communityViewCount => '再生回数';

  @override
  String get communityLikeCount => '高評価数';

  @override
  String get communityCommentCount => 'コメント数';

  @override
  String get communityCountsFetching => '取得中';

  @override
  String get communityRepostButton => 'おすすめ';

  @override
  String get communityRepostButtonShort => 'おすすめ';

  @override
  String get communityRepostedButton => 'おすすめ済';

  @override
  String get communityRepostedButtonShort => 'おすすめ済';

  @override
  String communityRepostedByBadge(String name) {
    return '$nameさんがおすすめしました';
  }

  @override
  String get communityAuthorSortPosted => '投稿日時';

  @override
  String get communityAuthorTabWorks => '作品';

  @override
  String get communityAuthorTabBookmarks => 'ブックマーク';

  @override
  String get communityAuthorTabReposts => 'おすすめ';

  @override
  String get communityBookmarksHiddenMessage =>
      'ブックマークした作品は、まだ読み込めていないか、今は公開されていません';

  @override
  String get communityBookmarksEmptyMessage => 'ブックマークした作品がありません';

  @override
  String get communityShortsBadge => '縦画面';

  @override
  String get communityLandscapeBadge => '横画面';

  @override
  String get communityShowPortraitWorks => '縦画面の作品を見る';

  @override
  String get communityShowLandscapeWorks => '横画面の作品を見る';

  @override
  String get communityNoPortraitWorksHere => 'この一覧に縦画面の作品はありません';

  @override
  String get communityNoLandscapeWorksHere => 'この一覧に横画面の作品はありません';

  @override
  String get communityVideoTypeFilterTooltip => '動画の種類を絞り込む';

  @override
  String get communityVideoTypeFilterAll => '総合';

  @override
  String get communityVideoTypeFilterShortOnly => '縦画面のみ';

  @override
  String get communityVideoTypeFilterLongOnly => '横画面のみ';

  @override
  String get communityShortsModeExitTooltip => '縦画面モードを終了する';

  @override
  String get communityShortsPrevious => '前の作品';

  @override
  String get communityShortsNext => '次の作品';

  @override
  String get pixelColorModeLabel => '配色方式';

  @override
  String get pixelColorModeNone => '色を指定しない';

  @override
  String get pixelColorModePalette => 'パレットから選ぶ';

  @override
  String get pixelColorModeExplicit => '色を指定する';

  @override
  String get pixelColorModeCount => '色数を指定する';

  @override
  String get pixelColorChipDeleteTooltip => 'この色を削除';

  @override
  String get pixelColorChipAddButton => '色を追加';

  @override
  String get pixelArtPaletteNameRequiredError => 'パレット名を入力してください';

  @override
  String get pixelArtPaletteEditTitle => 'パレットを編集';

  @override
  String get pixelArtPaletteAddTitle => 'パレットを追加';

  @override
  String get pixelArtPaletteNameLabel => 'パレット名';

  @override
  String get pixelArtPalettePickerTitle => 'パレットから選ぶ';

  @override
  String get pixelArtPalettePickerEmpty => '保存済みのパレットがありません。「追加」から作成してください';

  @override
  String get pixelArtPalettePickerApplyButton => '適用';

  @override
  String get storageScreenTitle => '容量削減';

  @override
  String get storageDeviceChartTitle => '端末の容量';

  @override
  String get storageBreakdownChartTitle => 'NIARIMの内訳';

  @override
  String get storageActionsTitle => '整理する';

  @override
  String get storageCalculating => '集計中…';

  @override
  String get storageBreakdownLoadFailed => '内訳を集計できませんでした';

  @override
  String get storageBreakdownIncomplete =>
      '一部のデータを読み取れなかったため、実際より少なく表示されている可能性があります';

  @override
  String get storageBreakdownEmpty => 'まだデータはありません。プロジェクトを作ると、ここに内訳が出ます。';

  @override
  String get storageDeviceSpaceUnavailable => '端末の容量を取得できませんでした';

  @override
  String get storageCategoryNiarimTotal => 'NIARIM';

  @override
  String get storageCategoryOtherApps => 'その他';

  @override
  String get storageCategoryFree => '空き容量';

  @override
  String get storageCategoryMaterials => '素材';

  @override
  String get storageCategoryProjectData => 'プロジェクトデータ';

  @override
  String get storageCategoryExports => '書き出し済みファイル';

  @override
  String get storageCategoryCustomAssets => '自作素材・音声モデル';

  @override
  String get storageCategoryCache => 'キャッシュ';

  @override
  String get storageCategoryTrash => 'ゴミ箱';

  @override
  String get storageClearCacheButton => 'キャッシュを削除';

  @override
  String get storageRemoveUnusedMaterialsButton => '未使用素材を一括削除（全プロジェクト）';

  @override
  String storageRemoveUnusedMaterialsConfirmBody(int count, String size) {
    return '未使用の素材を$count件（$size）削除します。この操作は取り消せません。';
  }

  @override
  String get storageNoUnusedMaterials => '未使用の素材はありません。';

  @override
  String get storageEmptyTrashButton => 'ゴミ箱を空にする';

  @override
  String storageEmptyTrashKeptUnreadFolders(String retry) {
    return 'ゴミ箱を空にしませんでした。読み込めていないプロジェクトを含むフォルダは、読み込めるまで削除できません。ホームの「$retry」でもう一度読み込んでください。';
  }

  @override
  String get storageOrganizeProjectsButton => 'プロジェクトを整理する';

  @override
  String get storageEraseAllButton => '全データを削除（初期化）';

  @override
  String storageClearCacheDoneSnackbar(String size) {
    return '$sizeのキャッシュを削除しました';
  }

  @override
  String fileSizeBytes(String size) {
    return '${size}B';
  }

  @override
  String fileSizeKilobytes(String size) {
    return '${size}KB';
  }

  @override
  String fileSizeMegabytes(String size) {
    return '${size}MB';
  }

  @override
  String fileSizeGigabytes(String size) {
    return '${size}GB';
  }

  @override
  String fileSizeTerabytes(String size) {
    return '${size}TB';
  }

  @override
  String get storageEraseAllConfirmTitle => '全データを削除しますか？';

  @override
  String get storageEraseAllConfirmBody =>
      'NIARIMを入れたばかりの状態に戻し、最初の画面から起動し直します。この操作は元に戻せません。';

  @override
  String get storageEraseAllErasedTitle => '削除するもの';

  @override
  String get storageEraseAllErasedItems =>
      '作品と素材（ゴミ箱・セーブ・自動保存を含む）\n書き出したファイル\n自作のブラシ・トーン・スタンプ・パレット・テーマ・フォント・自動操作\nすべての設定（Googleアカウントからもログアウトします）';

  @override
  String get storageEraseAllKeptTitle => '残るもの';

  @override
  String get storageEraseAllKeptItems =>
      'オパール・ミッション・プレミアムの契約（Googleアカウントに残り、同じアカウントでログインすると戻ります）\n作品広場へ投稿した作品\n他のアプリへ共有したファイルと、以前の共有フォルダにある書き出し';

  @override
  String get storageEraseAllConfirmWord => '削除';

  @override
  String storageEraseAllConfirmPrompt(String word) {
    return '確認のため「$word」と入力してください';
  }

  @override
  String get storageEraseAllInProgress => '全データを削除しています…';

  @override
  String get storageEraseAllDoneSnackbar => '全データを削除しました。アプリを再起動してください';

  @override
  String get homeDrawerStorage => '容量削減';

  @override
  String get helpStorageTitle => '容量削減';

  @override
  String get helpStorageDesc =>
      '端末容量に対するNIARIMの使用量と、NIARIM内部（プロジェクト・素材・書き出し済みファイル・自作ブラシ/トーン/スタンプ/フォント・キャッシュ・ゴミ箱）の内訳を円グラフで確認できます。キャッシュの削除・未使用素材の一括削除（全プロジェクト）・ゴミ箱を空にする・プロジェクトの整理・全データ削除（初期化）が行えます。';

  @override
  String get helpWidgetSettingsTitle => 'ホーム画面ウィジェット';

  @override
  String get helpWidgetSettingsDesc =>
      'スマホのホーム画面に置ける3種類のウィジェット（起動画面／作品をつくる／作品広場）の設定です。ウィジェット自体の追加はホーム画面の長押しから行います（アプリ内には追加ボタンはありません）。3種類とも見た目を「アプリのテーマに合わせる」「色を選ぶ」「作品を選ぶ」から選べます。「色を選ぶ」では背景色と文字・アイコンの色を指定できます。「作品を選ぶ」では、プロジェクト一覧タブと同じ並び替え・表示方法・検索・お気に入り絞り込みを使って作品を選び、再生コントロール付きのプレビューで表示するフレームまで選べます。 ホーム画面ウィジェットはAndroid版の機能で、Windows版にはありません。';

  @override
  String get colorPickerImportPaletteTooltip => 'パレットを取り込む';

  @override
  String get colorPickerSharePaletteTooltip => '共有する';

  @override
  String get colorPickerShareViaFile => 'ファイルで共有';

  @override
  String colorPickerShareFailedSnackbar(String error) {
    return '共有に失敗しました: $error';
  }

  @override
  String get colorPickerShareViaQr => 'QRコードで共有';

  @override
  String get qrShareTooLargeHint => '画像を含む素材やQRコードに収まらない設定は、ファイル共有をご利用ください。';

  @override
  String get colorPickerImportViaFile => 'ファイルから選択';

  @override
  String colorPickerImportFailedSnackbar(String error) {
    return '読み込みに失敗しました: $error';
  }

  @override
  String get colorPickerImportViaQr => 'QRコードのテキストを貼り付け';

  @override
  String get qrImportFailedError => '読み込みに失敗しました。テキストが正しいか確認してください';

  @override
  String get qrImportHint =>
      '相手の端末で表示されたQRコードを標準カメラアプリ等で読み取り、コピーした文字列をここに貼り付けてください';

  @override
  String get qrImportFieldHint => '読み取った文字列を貼り付け';

  @override
  String get qrImportPasteButton => 'クリップボードから貼り付け';

  @override
  String get qrImportSubmitButton => '読み込む';

  @override
  String get qrShareHint =>
      '標準カメラアプリ等でこのQRコードを読み取ると、テキストをコピーできます。相手の端末で「取り込む」からQRコードのテキストを貼り付けてください。';

  @override
  String get qrShareCopiedSnackbar => 'テキストをコピーしました';

  @override
  String get qrShareCopyButton => 'テキストをコピー';

  @override
  String get toolbarItemBlur => 'ガウスぼかし';

  @override
  String get toolbarItemMosaic => 'モザイク';

  @override
  String get toolbarFingerSubtoolWarp => '歪み';

  @override
  String get brushSettingsEdgeJitterTitle => 'ふち滲み';

  @override
  String get filterNameInkPool => '墨溜まり';

  @override
  String get filterInkPoolColor => '色';

  @override
  String get filterInkPoolRange => '範囲';

  @override
  String get filterInkPoolCenterWidth => '中央の太さ';

  @override
  String get filterInkPoolMaxAngle => '最大角度';

  @override
  String get filterInkPoolMaxAngleHint =>
      '線どうしがこの角度以下で出会う角の内側に溜まります（90°で鋭角と直角、180°で鈍角まで）。';

  @override
  String filterInkPoolLayerNameSuffix(String name) {
    return '$name（墨溜まり）';
  }

  @override
  String get filterCanvasEyedropperTooltip => 'キャンバスから色を選択';

  @override
  String get filterInkPoolEyedropperHint => 'タップで墨溜まりの色を選択してください';

  @override
  String get filterOutlineEyedropperHint => 'タップで縁取りの色を選択してください';

  @override
  String get filterNameAutoLineart => '自動線画';

  @override
  String get filterAutoLineartRoughWidth => '対象ラフ線幅';

  @override
  String get filterAutoLineartOutputWidth => '線画の太さ';

  @override
  String get filterAutoLineartTaperLength => '入り抜きの長さ';

  @override
  String get filterAutoLineartTaper => '入り抜き';

  @override
  String get filterAutoLineartSmoothing => 'なめらか補正';

  @override
  String filterAutoLineartLayerNameSuffix(String name) {
    return '$name（自動線画）';
  }

  @override
  String get customAutomationTitle => '自動操作';

  @override
  String get customAutomationAdd => '自動操作を新規追加';

  @override
  String get customAutomationNewTitle => '新しい自動操作';

  @override
  String get customAutomationNameLabel => '名前';

  @override
  String get customAutomationStartRecording => '操作記録開始';

  @override
  String get customAutomationStopRecording => '操作記録停止';

  @override
  String get customAutomationRunConfirmTitle => '実行しますか？';

  @override
  String get customAutomationCurrentFrame => 'この操作を現在のフレームに行う';

  @override
  String get customAutomationAllFrames => 'この操作を全フレームに行う';

  @override
  String get customAutomationYes => 'はい';

  @override
  String get customAutomationNo => 'いいえ';

  @override
  String get customAutomationRenameTitle => '名前を変更';

  @override
  String get customAutomationDeleteTitle => '自動操作を削除しますか？';

  @override
  String get customAutomationImport => '自動操作を読み込む';

  @override
  String get customAutomationExport => '自動操作を配布・書き出し';

  @override
  String get customAutomationRerecord => '再記録';

  @override
  String get customAutomationImportInvalid => 'この自動操作ファイルは読み込めません';

  @override
  String get customAutomationEmpty => '記録済みの自動操作はありません';

  @override
  String customAutomationStepCount(int count) {
    return '$count 手順';
  }

  @override
  String get customAutomationStopConfirmTitle => '自動操作の登録をやめますか？';

  @override
  String get customAutomationStopConfirmContinue => '続ける';

  @override
  String get customAutomationReviewHint => '手順を並べ替えたり削除してから保存できます';

  @override
  String get customAutomationNoRecordedSteps => '記録された操作がありません';

  @override
  String get customAutomationCanvasStep => 'キャンバス操作';

  @override
  String get customAutomationTimelineStep => 'タイムライン操作';

  @override
  String get customAutomationBackToRecording => '操作記録に戻る';

  @override
  String get customAutomationStopConfirmStop => 'やめる';

  @override
  String get filterNameVhsNoise => 'VHSノイズ';

  @override
  String get filterNameMosaic => 'モザイク';

  @override
  String get filterNameGenericNoise => 'ノイズ';

  @override
  String get filterVhsNoiseStrength => 'ノイズ';

  @override
  String get filterVhsScanlineStrength => '走査線';

  @override
  String get filterVhsColorBleed => '色にじみ';

  @override
  String get filterVhsTracking => 'トラッキング';

  @override
  String get timelineEffectTypeVhsNoise => 'VHSノイズ';

  @override
  String get customAutomationSpecifiedFrames => '指定したフレームで行う';

  @override
  String get customAutomationFrameFrom => '開始フレーム';

  @override
  String get customAutomationFrameTo => '終了フレーム';

  @override
  String get customAutomationFrameRangeInvalid => '有効なフレーム範囲を入力してください。';

  @override
  String get customAutomationRunAction => '実行';

  @override
  String get customAutomationFavoriteAction => 'お気に入りに追加';

  @override
  String get customAutomationUnfavoriteAction => 'お気に入りを解除';

  @override
  String get brushSettingsStrokeSection => '描き味';

  @override
  String get brushSettingsEffectsSection => '縁取り・折り畳み・反復';

  @override
  String get brushSettingsPressureOnSection => '筆圧ON';

  @override
  String get brushSettingsPressureOffSection => '筆圧OFF';

  @override
  String get brushSettingsWeakPressureLabel => '弱';

  @override
  String get brushSettingsStrongPressureLabel => '強';

  @override
  String get helpCustomAutomationTitle => '自動操作（操作記録）';

  @override
  String get helpCustomAutomationDesc =>
      'キャンバスまたはタイムラインで行った対応操作を手順として記録し、名前を付けて繰り返し実行できる機能です。「自動操作」から新規追加して記録を開始し、停止後の確認画面で手順の並べ替え・削除をして保存します。保存した操作は名前変更・再記録・削除ができ、お気に入りだけに絞り込めます。JSONファイルとして書き出し・読み込みもできます。キャンバスだけで、かつ同じ1フレーム内に記録した操作では、実行時に現在のフレーム・指定したフレーム範囲・全フレームを選べます。タイムライン操作や複数フレームにまたがる記録では、このフレーム範囲選択は表示されません。 記録・保存した自動操作の実行には、プレミアムまたは自動操作の特典が有効であることが必要です。特典の期限が切れると、保存した自動操作は残りますが、もう一度実行するには有効な特典が必要です。';

  @override
  String get tipsOfficialAutomationPresetsTitle => '公式の自動操作プリセットを自分用に調整する';

  @override
  String get tipsOfficialAutomationPresetsDesc =>
      '「線画作成（デジタル）」は、自動線画から墨溜まりまでの処理をまとめたプリセットです。\n確認画面では、手順の並べ替えや削除ができ、再記録では操作を追加できます。\n編集前に設定を書き出しておくと、元の状態へ戻せて安心です。\n「線画抽出（アナログ）」は、色調調整→二値化→明度で透過の順に処理します。\n「線画色トレス」は、下の塗り色を線画へ取り込み、ぼかし・複製・結合・色トレス補正で線を隣の塗りより深い色になじませます。 公式プリセットも自動操作なので、実行や編集にはプレミアムまたは自動操作の特典が有効であることが必要です。';

  @override
  String get tipsTexturePrismVhsTitle => '質感・プリズム・VHSは複製レイヤーで試す';

  @override
  String get tipsTexturePrismVhsDesc =>
      '質感変更フィルターはオーロラホログラム・サンプルゴールド・プラチナシルバー・ルミナスパール・オーロラパステル・ダークレインボーから土台を選び、明るさと彩度で調整できます。プリズムはぼかし量と虹の向きで光の帯を作り、VHSノイズはノイズ・彩度・明るさ・コントラストをまとめて古いテープ風にします。複製したレイヤーで一つずつ試すと比較しやすく、気に入った設定をお気に入りにすると再利用も速くなります。質感変更の「自動立体」は既定でオフで、元絵の明暗に沿って色が変わり陰影はそのまま残ります。オンにすると形に合わせて自動で立体感と陰影が付きます。';

  @override
  String get customAutomationExecutionFailed =>
      '自動操作を完了できませんでした。設定と対象レイヤーを確認してください。';

  @override
  String get brushLateralRepeat => '横方向反復';

  @override
  String get brushLateralRepeatCount => '横方向反復個数';

  @override
  String get brushLateralRepeatSpacing => '横方向間隔';

  @override
  String get brushOutline => '縁取り';

  @override
  String get brushOutlineWidth => '縁取り幅';

  @override
  String get brushOutlineColor => '縁取り色';

  @override
  String get brushOutlineColorPicker => 'カラーピッカー';

  @override
  String get brushOutlineEyedropper => 'スポイト';

  @override
  String get brushOutlineKeepOverlap => '重なりを維持する';

  @override
  String get brushOutlineKeepOverlapHelp =>
      'オンでは、ストローク同士が重なった所にも縁取りを描きます。オフでは、重なった所は縁取りも折り返し線も描かず、全体の周りだけを縁取ります。';

  @override
  String get brushOutlineAccent => '強弱';

  @override
  String get brushOutlineAccentWidth => '頂点の縁取り幅';

  @override
  String get brushOutlineAccentHelp =>
      'ストロークのカーブの頂点に向かって縁取り線を太くします。カーブの始まりと終わりは縁取り幅のまま、頂点でこの太さになるよう徐々に太くなります（筆圧・入り抜きは縁取り線の太さを変えないので、縁取り線の強弱はこれでつけます）。ペンを離したときに反映されます。';

  @override
  String get brushFold => '折り畳みモード';

  @override
  String get brushFoldCurveStart => '折り返し線のカーブ開始位置';

  @override
  String get brushFoldLength => '折り返し長さ';

  @override
  String get brushFoldMode => '折り畳みタイプ';

  @override
  String get brushFoldModeWaveTopView => 'ウェーブ俯瞰';

  @override
  String get brushFoldModeWaveLowAngle => 'ウェーブ煽り';

  @override
  String get brushFoldModeCurlRight => '右巻き';

  @override
  String get brushFoldModeCurlLeft => '左巻き';

  @override
  String get brushFoldModeCrescent => '三日月カール';

  @override
  String get helpBrushFoldTitle => 'ブラシの折り返し';

  @override
  String get helpBrushFoldDesc =>
      'ブラシ設定で「縁取り」をONにすると「折り畳みモード」を使えます。OFFでは通常の縁取りペンと同じ描画です。ONにすると、描いたストロークの方向と曲がりをもとに、縁取りペンの線そのものが折れたり巻いたりします。波形を自動生成する機能ではありません。曲がり角ごとに、内側の輪郭から分かれてカーブし、すっと消える折り返し線が入ります。同じ向きに回り続けたときは270°ごとに控えめな折り返し線が入ります。折り畳みタイプは5種類です。「ウェーブ俯瞰」は先に描いた側、「ウェーブ煽り」は後に描いた側を手前にします。「右巻き」はストロークの進行方向の右へ、「左巻き」は左へ巻き込むように前後を決めます。基準は画面の向きではなく描いた向きです。「三日月カール」は描いたC字のカーブに沿って三日月がつながる形に整えます。「折り返し長さ」は折り返し線の長さ（ブラシサイズに連動）、「折り返し角度」はストロークのカーブへの追従の強さ（50%で自然に連動）、「折り返し線のカーブ開始位置」は素材の見かけの厚み（0%で分岐位置からすぐにカーブ）を調整します。縁取りペンの筆圧と入り抜きは縁取りを含む全体の形だけを変え、縁取り線の太さと色の濃さは変わりません。縁取りの「重なりを維持する」をオフにすると、重なったストロークは境目を縁取らずにつながり（重なった所には折り返し線も描きません）、全体の周りだけを縁取ります。縁取りの「強弱」をオンにすると、ストロークのカーブの頂点に向かって縁取り線が太くなります（カーブの始まりと終わりは縁取り幅のまま、頂点で「頂点の縁取り幅」になるよう徐々に太くなり、ペンを離したときに反映されます）。';

  @override
  String get tipsBrushFoldTitle => '折り返しの手前側を選んで髪の流れを描く';

  @override
  String get tipsBrushFoldDesc =>
      '縁取りと折り畳みモードをONにし、まずは初期値のままゆるいS字を描いてみましょう。先に描いた側を手前にするなら「ウェーブ俯瞰」、後に描いた側なら「ウェーブ煽り」を選びます。巻き込みを表すときは、進行方向の右へ巻く「右巻き」と左へ巻く「左巻き」を比べると決めやすくなります。C字のカーブを続けて描くときは「三日月カール」で三日月のつながりを整えます。どのタイプも描いた曲がりを使うため、直線が自動で波形に変わることはありません。折り返し線が短ければ「折り返し長さ」を、曲がりが足りなければ「折り返し角度」を上げ、薄い髪やリボンに見せたいときは「折り返し線のカーブ開始位置」を上げてください。折り畳みモードをOFFにすると通常のストロークへ戻ります。';

  @override
  String get tipsFourPanelBrushTitle => '四コマ漫画ブラシ×直線定規でコマをすばやく作る';

  @override
  String get tipsFourPanelBrushDesc =>
      'プリセットの「四コマ漫画」ブラシは、ストロークに沿って細い線の四角い枠を並べます。ブラシサイズでコマの大きさと間隔が一緒に変わります。直線定規をオンにして、横や縦へまっすぐ引いてください。';

  @override
  String get canvasSelectionReferenceWorkingLayer => '作業レイヤーのみ';

  @override
  String get canvasSelectionReferenceVisibleLayers => '表示レイヤーすべて';

  @override
  String get brushTipSettingsTitle => 'ペン先・画像素材';

  @override
  String get brushTipShapeLabel => 'ペン先の形';

  @override
  String get brushTipRound => '円形';

  @override
  String get brushTipSquare => '中空の四角';

  @override
  String get brushTipHexagon => '六角形';

  @override
  String get brushTipChain => 'チェーンの輪';

  @override
  String get brushTipBallChain => 'ボールチェーン';

  @override
  String get brushTipRelativeSpacing => '太さに比例する間隔';

  @override
  String get brushTipSpacingRatio => '太さに対する間隔';

  @override
  String get brushChainAspect => 'リンクの縦横比';

  @override
  String get brushChainThickness => 'リンクの太さ';

  @override
  String get brushNibFlat => '扁平なペン先';

  @override
  String get brushNibAngle => 'ペン先の角度';

  @override
  String get brushImagesAdd => '画像を追加';

  @override
  String get brushImageInkLabel => '画像の描画部分';

  @override
  String get brushImageInkDark => '暗い部分';

  @override
  String get brushImageInkLight => '明るい部分';

  @override
  String get brushImageInkAlpha => '不透明な部分';

  @override
  String get brushImageInkHelp => '選んだ部分を現在色で描画します。素材は複数登録でき、1ストロークごとに切り替わります。';

  @override
  String get brushImageOrderLabel => '素材の切り替え';

  @override
  String get brushImageOrderRandom => 'ランダム';

  @override
  String get brushImageOrderSequential => '登録順';

  @override
  String get brushImageOrderRandomPerStamp => 'ランダム（描画中も切り替え）';

  @override
  String get brushImageMoveUp => '上へ移動';

  @override
  String get brushImageMoveDown => '下へ移動';

  @override
  String get brushImageRemove => '素材を外す';

  @override
  String get filterNoiseStyle => 'ノイズの種類';

  @override
  String get filterNoiseColor => 'カラーノイズ';

  @override
  String get filterNoiseSeed => '模様のシード値';

  @override
  String get communityContentFilterTitle => '表示フィルター';

  @override
  String get communityNotificationSettingsTitle => '通知の設定';

  @override
  String get communityHideGenerativeAiImageVideo => 'AIで生成した画像・動画を使用した作品を表示しない';

  @override
  String get communityMutedWords => '非表示ワード登録';

  @override
  String get communityMutedWordsHint =>
      '作品タイトルにこの語句を含む作品を非表示にします（投稿者名・タグは対象外）。1件ずつ追加・編集できます。';

  @override
  String get communityMutedTags => '非表示タグ登録';

  @override
  String get communityMutedTagsHint =>
      '作品広場で一致するタグの作品を非表示にします。タグを1件ずつ登録でき、#は不要です。';

  @override
  String get communityMuteAddNew => '新規追加';

  @override
  String get communityScrollToTop => '最上部に戻る';

  @override
  String get communityPostPeriodTitle => '投稿期間';

  @override
  String get communityDurationFilterTitle => '動画の長さ';

  @override
  String get communitySavedSearches => '保存した検索条件';

  @override
  String get communitySignInPromptTitle => 'Googleアカウントでログイン';

  @override
  String get communitySignInPromptBody =>
      '作品の投稿・管理、フォロー、ブックマーク、通報などの機能を利用するにはGoogleアカウントとの連携が必要です。';

  @override
  String get communitySignInPromptConnect => 'Googleアカウントを連携';

  @override
  String get communitySignInUnavailable => 'Googleログインを利用できないため、連携を開始できません。';

  @override
  String get communitySaveSearch => '現在の検索条件を保存';

  @override
  String get communitySavedSearchName => '検索条件の名前';

  @override
  String get communitySavedSearchLimit => '保存できる検索条件は10件までです';

  @override
  String get communitySavedSearchEmpty => '保存した検索条件はありません';

  @override
  String get communityDurationAny => '長さを指定しない';

  @override
  String get communityDurationUpTo => '〇分以内（スライダー）';

  @override
  String get communityDurationRange => '〇分以上〇分以内（数値入力）';

  @override
  String communityDurationUpToMinutes(int count) {
    return '$count分以内';
  }

  @override
  String get communityDurationMinimum => '最短（分）';

  @override
  String get communityDurationMaximum => '最長（分）';

  @override
  String get communityTagExactMatch => '検索語を完全一致で検索する（オフなら部分一致）';

  @override
  String get communityMinimumViews => '再生回数';

  @override
  String get communityMinimumBookmarks => 'ブックマーク数';

  @override
  String get communityPostPeriodAll => 'すべての期間';

  @override
  String get communityPostPeriodToday => '今日';

  @override
  String get communityPostPeriodWeek => '今週';

  @override
  String get communityPostPeriodMonth => '今月';

  @override
  String get communityPostPeriodYear => '今年';

  @override
  String get communityPostPeriodCustom => '日付期間を指定';

  @override
  String get communityPostPeriodChooseRange => '日付を選ぶ';

  @override
  String get communityMutedAuthors => 'ミュートしたユーザー';

  @override
  String get communityMutedAuthorsEmpty => 'ミュートしたユーザーはいません';

  @override
  String get communityUnmuteAuthor => 'ミュートを解除';

  @override
  String get communityMyWorksManagementHeading => '作品管理';

  @override
  String get communityWorkTagsTitle => '作品のタグ管理';

  @override
  String get communityWorkTagsHint =>
      'タグを追加・編集・削除できます。ロックすると他のユーザーは変更できません。ロックしたタグの編集・削除は先に解除してください。';

  @override
  String get communityWorkEditTag => 'タグを編集';

  @override
  String get communityWorkTagChangeFailed => 'タグを変更できませんでした';

  @override
  String get communityWorkTagNgWordsTitle => 'タグのNGワード';

  @override
  String communityWorkTagNgWordsHint(int max) {
    return '登録した語を含むタグは、あなたを含め誰もこの作品に付けられず、改名でその形に変えることもできません。登録すると、既に付いている該当タグはロック済みのものも外れます。一覧はあなたにだけ表示されます。1作品につき$max件までです。';
  }

  @override
  String get communityWorkTagNgWordsEmpty => 'NGワードはありません';

  @override
  String get communityAddTagNgWordButton => 'NGワードを追加';

  @override
  String get communityAddTagNgWordDialogTitle => 'NGワードを追加';

  @override
  String get communityAddTagNgWordDialogHint => '付けられたくない語を入力';

  @override
  String get communityRemoveTagNgWordTooltip => 'NGワードを削除';

  @override
  String get communityRemoveTagNgWordConfirm => '本当にこのNGワードを削除しますか？';

  @override
  String get communityWorkTagNgWordChangeFailed => 'NGワードを変更できませんでした';

  @override
  String get communityErrorTagNgWordBlocked => 'この作品では付けられないタグです。別のタグにしてください。';

  @override
  String get communityErrorOperatorNgBlocked => '使用できない表現が含まれています。内容を変更してください。';

  @override
  String communityErrorTagNgWordLimitExceeded(int max) {
    return 'タグのNGワードは1作品につき$max件までです。';
  }

  @override
  String get communityContainsGenerativeAiImageVideo => 'AI画像・AI動画使用';

  @override
  String get communityContainsGenerativeAiImageVideoHelp =>
      '画像または動画の生成に生成AIを使用した作品でONにしてください。音声合成ソフト等は「AI画像・AI動画使用」の対象外です。';

  @override
  String get communityAiImageVideoUpdateFailed =>
      '「AI画像・AI動画使用」を変更できませんでした。通信状態を確認して、もう一度お試しください。';

  @override
  String get communityRetry => '再試行';

  @override
  String get communityPlazaLoading => '作品を読み込んでいます…';

  @override
  String get communityPlazaLoadFailedTitle => '作品を読み込めませんでした';

  @override
  String get communityPlazaLoadFailedBody => '通信状態を確認して、もう一度お試しください。';

  @override
  String get communityPlazaEmptyTitle => 'まだ作品がありません';

  @override
  String get communityPlazaEmptyBody => 'NIARIMで作ったアニメを投稿すると、ここに並びます。';

  @override
  String get communityReloadTooltip => '再読み込み';

  @override
  String get communityGoogleSignInNotConfigured => 'Googleアカウントが連携されていません';

  @override
  String get communityGoogleAccountBusy =>
      'Googleアカウントの別の操作を処理中です。完了してから、もう一度お試しください。';

  @override
  String get communityMyWorksTitle => '自分の投稿';

  @override
  String get communityMyWorksViewAuthorPage => '自分の作品一覧ページを見る';

  @override
  String get communityMyWorksAccountRequired =>
      '作品一覧を表示するにはGoogleアカウントに接続してください';

  @override
  String get communityMyWorksSettingsTitle => '作品の設定';

  @override
  String get communityMyWorksPublishInNiarim => '作品広場で公開';

  @override
  String get communityMyWorksOpenYoutubeStudio => 'YouTube Studioで動画を管理する';

  @override
  String get communityMyWorksYoutubeStudioHelp =>
      'YouTubeのタイトル・説明・公開範囲・サムネイルなどは、「YouTubeの動画の設定」で変えられます。動画の削除と、そのほかの設定はYouTube Studioで行います。YouTubeの公開範囲は作品広場での公開・非公開とは別の設定です。ただし、YouTubeで動画を削除・非公開にすると、作品広場にも表示されなくなります（YouTube Studioで変えたときは通常1日以内）。作品広場で公開にしている作品は、YouTubeで公開・限定公開に戻すと、作品広場にも再び表示されます。作品広場で公開にしている作品の動画をYouTubeで削除すると、数日のうちに作品広場の作品も削除されます。削除された作品は元に戻せません。作品広場から作品を外すときは、「作品広場で公開」をオフにしてください。';

  @override
  String get communityWorkYoutubeSettingsTitle => 'YouTubeの動画の設定';

  @override
  String get communityWorkYoutubeSettingsRowHelp =>
      'YouTubeのタイトル・説明・公開範囲・サムネイルなどを変えられます。';

  @override
  String get communityWorkYoutubeSettingsNoPermission =>
      'この動画の設定を変えられません。投稿したときのGoogleアカウントでログインし、Googleの画面でYouTubeの動画の編集を許可してください。';

  @override
  String get communityWorkYoutubeSettingsNotFound =>
      'YouTubeでこの動画が見つかりません。投稿したときのGoogleアカウントでログインしているか確かめてください。';

  @override
  String get communityWorkYoutubeSettingsRejected =>
      'YouTubeがこの設定を受け付けませんでした。タイトル・説明・公開日時を確かめてください。';

  @override
  String communityWorkYoutubeSettingsQuota(String date, String time) {
    return '今日はこれ以上YouTubeの設定を変えられません。$date $timeから、また変えられます。';
  }

  @override
  String get communityWorkYoutubeSettingsLoadFailed =>
      'YouTubeから動画の設定を読み込めませんでした。';

  @override
  String get communityWorkYoutubeSettingsSaveFailed =>
      'YouTubeに設定を保存できませんでした。もう一度お試しください。';

  @override
  String get communityWorkYoutubeSettingsSaved => 'YouTubeの動画の設定を保存しました';

  @override
  String get communityWorkYoutubeSettingsSavedLater =>
      'YouTubeの動画の設定を保存しました。作品広場には1日以内に反映されます。';

  @override
  String get communityWorkYoutubeSettingsThumbnailFailed =>
      '動画の設定は保存しましたが、サムネイルを変えられませんでした。';

  @override
  String get communityWorkYoutubeSettingsScheduleOnlyPrivate =>
      '公開日時を指定できるのは、YouTubeでまだ一度も公開していない非公開の動画だけです。';

  @override
  String get communityWorkYoutubeSettingsThumbnailNote =>
      '保存すると、選んだ画像がYouTubeのサムネイルになります。';

  @override
  String get communityMyWorksYoutubeOpenFailed => 'YouTube Studioを開けませんでした';

  @override
  String communityMyWorksOperationFailed(String reason) {
    return '操作に失敗しました。$reason';
  }

  @override
  String get communityMyWorksBulkPublish => '一括公開';

  @override
  String get communityMyWorksBulkHide => '一括非公開';

  @override
  String communityMyWorksBulkResult(int success, int failed) {
    return '完了: $success件 / 失敗: $failed件';
  }

  @override
  String get communityMyWorksAccountNotConnected => 'Googleアカウント未接続';

  @override
  String get communityMyWorksAddAccount => 'Googleアカウントを連携';

  @override
  String get communityMyWorksSwitchAccount => 'Googleアカウントを切り替え・追加';

  @override
  String get communityMyWorksLoading => '投稿を読み込んでいます…';

  @override
  String communityMyWorksLoadFailed(String reason) {
    return '自分の投稿を読み込めませんでした。$reason';
  }

  @override
  String communityAccountSwitchFailed(String reason) {
    return 'Googleアカウントを切り替えられませんでした。$reason';
  }

  @override
  String communitySignInFailed(String reason) {
    return 'Googleアカウントでログインできませんでした。$reason';
  }

  @override
  String get communityMyWorksDeletedCannotPublish =>
      'YouTubeから削除された動画は、作品広場で再公開できません';

  @override
  String get communityMyWorksStatusDeletedOnYoutube =>
      'YouTubeから削除済み • 作品広場で再公開できません';

  @override
  String get communityMyWorksStatusGoneOnYoutube =>
      'YouTubeで見つかりません • 数日で作品広場から消えます';

  @override
  String get communityMyWorksGoneOnYoutubeNotice =>
      'YouTubeで動画が見つかりません。数日で作品広場から消えます。';

  @override
  String get communityMyWorksStatusYoutubePrivate =>
      '作品広場で公開中 • YouTubeが非公開のため一時的に非表示';

  @override
  String get communityMyWorksStatusHiddenYoutubePrivate =>
      '作品広場で非公開 • YouTubeも非公開';

  @override
  String get communityVisibilityPublishedBadge => '公開中';

  @override
  String communityYoutubeVideoIdLabel(String videoId) {
    return 'YouTube動画ID: $videoId';
  }

  @override
  String get communityPostTitleLabel => 'タイトル';

  @override
  String get communityPostPickVideo => '動画を選択';

  @override
  String get communityPostVideoHint =>
      '作品一覧に書き出した動画から選べます。共有プロジェクトを含む、動画にしていないプロジェクトはここから書き出せます。';

  @override
  String get communityPostChooseVideoTitle => '投稿する動画を選ぶ';

  @override
  String get communityPostExportedVideosHeading => '作品一覧の動画';

  @override
  String get communityPostNoExportedVideos =>
      '作品一覧に動画がありません。「プロジェクトを動画に書き出す」で書き出すと、ここに並びます。';

  @override
  String get communityPostExportProject => 'プロジェクトを動画に書き出す';

  @override
  String get communityPostExportProjectDesc => '書き出した動画は作品一覧にも残ります';

  @override
  String get communityPostChooseProjectTitle => '書き出すプロジェクトを選ぶ';

  @override
  String get communityPostNoProjects => 'プロジェクトがありません';

  @override
  String get exportUseForPost => 'この動画で投稿する';

  @override
  String get exportForPostNote =>
      '書き出した動画をそのまま投稿に使えます。GIFはYouTubeに上げられないため、ここでは選べません。';

  @override
  String get communityPostOrientationDetected => '動画の縦横比から自動で選びました';

  @override
  String get communityOrientationTitle => '画面の向き';

  @override
  String get communityOrientationHelp => '作品広場の横画面と縦画面のどちらに出すかを選びます';

  @override
  String get communityPostOrientationDiffers => '動画の縦横比とは違う向きを選んでいます';

  @override
  String get communityErrorOrientationNotSaved =>
      '画面の向きを変えられませんでした。時間をおいてもう一度お試しください。';

  @override
  String get communityPostShowInPlaza => '作品広場で公開';

  @override
  String get communityPostShowInPlazaHelp =>
      '作品広場での公開・非公開は、YouTubeでの公開範囲とは別に管理します。';

  @override
  String get communityPostUploadedHeading => 'YouTubeへアップロード済み';

  @override
  String communityPostUploadedAccount(String email) {
    return 'Googleアカウント: $email';
  }

  @override
  String get communityPostNoReupload => '再試行しても、動画が再アップロードされることはありません。';

  @override
  String get communityPostDiscardPending => '作品広場への登録をやめる';

  @override
  String get communityPostDiscardPendingConfirm =>
      '登録待ちの入力が削除され、この動画の登録を再開できなくなります。YouTubeにアップロード済みの動画は残ります。';

  @override
  String get communityPostPendingDiscarded =>
      '保留中だった作品広場への登録を取りやめました。YouTubeの動画は削除していません。';

  @override
  String get communityPostYoutubeSyntheticQuestion =>
      'YouTube 向けの申告：現実と見分けにくい改変・合成コンテンツを含みますか？';

  @override
  String get communityPostYoutubeSyntheticHelp =>
      '実在する人がしていないことをしたように見せたり、実際には起きていない出来事を本物のように表現した場合などが該当します。';

  @override
  String get communityPostYoutubeKidsQuestion =>
      'YouTube の視聴者設定：この動画は子ども向けですか？';

  @override
  String get communityPostYoutubeKidsHelp => '子どもを対象に制作した動画なら「はい」を選んでください。';

  @override
  String get communityPostYoutubeDeclarationsRequired =>
      'YouTube の改変・合成コンテンツと子ども向けの設定を両方選んでください。';

  @override
  String get communityPostYoutubeDeclarationsStudio =>
      'アップロード済みの動画の改変・合成コンテンツと視聴者の設定は YouTube Studio で確認・変更できます。';

  @override
  String get communityPostSubmitUpload => 'YouTubeへアップロードして投稿';

  @override
  String get communityPostSubmitRetry => '作品広場への登録を再試行';

  @override
  String communityPostErrorLabel(String message) {
    return 'エラー: $message';
  }

  @override
  String communityPostDoneSnackbar(String videoId) {
    return '投稿しました（YouTube動画ID: $videoId）';
  }

  @override
  String communityPostRecoveredSnackbar(String videoId) {
    return '投稿済みの作品を復旧しました（YouTube動画ID: $videoId）';
  }

  @override
  String get communityPostStatusPendingRestored =>
      '前回YouTubeへアップロードした動画があります。作品広場への登録だけを再試行できます。';

  @override
  String get communityPostStatusPendingUnavailable =>
      '保留中のYouTube動画は削除されたか見つからないため、復旧できません。新しい動画を選択してください。';

  @override
  String get communityPostStatusRecovered => '投稿済みの作品を復旧しました';

  @override
  String get communityPostStatusCompleted => '投稿が完了しました';

  @override
  String get communityPostStatusCheckingAccount => 'Googleアカウントを確認しています…';

  @override
  String get communityPostStatusCheckingRegistration => '作品広場への登録状況を確認しています…';

  @override
  String get communityPostStatusSyncingAiFlag =>
      '投稿済み作品の「AI画像・AI動画使用」を同期しています…';

  @override
  String get communityPostStatusSyncingVisibility => '投稿済み作品の公開状態を同期しています…';

  @override
  String get communityPostStatusUploading => 'YouTubeへアップロードしています…';

  @override
  String get communityPostCancelUpload => 'アップロードを取り消す';

  @override
  String get communityPostKeepUploading => 'アップロードを続ける';

  @override
  String get communityPostCancelUploadConfirm =>
      'アップロードを取り消しますか？入力した内容はこの画面に残ります。';

  @override
  String get communityPostStatusUploadCancelled =>
      'アップロードを中止しました。完了直前に中止した場合は、再試行の前にYouTube Studioで動画を確認してください。';

  @override
  String get communityPostStatusRegistering =>
      'YouTubeへのアップロードが完了しました。作品広場へ登録しています…';

  @override
  String get communityPostStatusUploadFailed => 'アップロードに失敗しました';

  @override
  String get communityPostStatusRegistrationRetryable =>
      'YouTubeの動画は保存されています。作品広場への登録だけを再試行できます。';

  @override
  String get communityPostStatusRegistrationClosed =>
      'この動画は作品広場に登録できません。YouTubeの動画はアップロードしたまま残っています。登録をやめると、新しい動画を選べます。';

  @override
  String get communityPostErrorNoVideo => '投稿する動画を選択してください';

  @override
  String get communityPostErrorNoTitle => 'タイトルを入力してください';

  @override
  String get communityPostErrorServerNotConfigured =>
      '作品広場の接続先が設定されていないため、投稿できません';

  @override
  String get communityPostErrorPendingVideoUnavailable =>
      'YouTube動画が見つかりません。この動画の作品広場への登録は再試行できません';

  @override
  String communityPostErrorUploadedByAccount(String email) {
    return 'この動画は$emailでアップロードされています。そのGoogleアカウントに切り替えてから、作品広場への登録を再試行してください';
  }

  @override
  String get communityPostErrorUploadedByAnotherAccount =>
      'この動画は別のGoogleアカウントでアップロードされています。そのアカウントに切り替えてから、作品広場への登録を再試行してください';

  @override
  String communityPostErrorAccountChanged(String email) {
    return '処理の途中でGoogleアカウントが切り替わりました。$emailに戻してから、もう一度お試しください';
  }

  @override
  String get communityPostErrorYoutubePermission => 'YouTubeへの投稿権限を取得できませんでした';

  @override
  String get communityPostErrorNoVideoId => 'YouTubeから動画IDを受け取れませんでした';

  @override
  String get communityShortsEndBehaviorTooltip => '再生終了時の動作';

  @override
  String get communityShortsEndBehaviorLoop => '同じ動画をループ再生';

  @override
  String get communityShortsEndBehaviorAutoAdvance => '次の動画へ自動スクロール';

  @override
  String get communityErrorNetwork => '通信できませんでした。通信状態を確認して、もう一度お試しください。';

  @override
  String get communityErrorSignInRequired =>
      'Googleアカウントでのログインが必要です。ログインし直してから、もう一度お試しください。';

  @override
  String get communityErrorForbidden => 'この操作を行う権限がありません。';

  @override
  String get communityErrorNotFound => '対象が見つかりませんでした。削除された可能性があります。';

  @override
  String get communityErrorRateLimited => '操作が集中しています。しばらく待ってから、もう一度お試しください。';

  @override
  String get apiErrorTooManyActions => '操作が多すぎます。少し待ってからもう一度お試しください。';

  @override
  String get communityErrorServer => 'サーバーで問題が発生しました。しばらく待ってから、もう一度お試しください。';

  @override
  String get communityErrorGeneric => '問題が発生しました。もう一度お試しください。';

  @override
  String get fileFailureReasonAccess => 'ファイルを読み書きできませんでした';

  @override
  String get fileFailureReasonFormat => 'ファイルの形式が違うか、壊れています';

  @override
  String get fileFailureReasonOther => '予期しない問題が起きました';

  @override
  String get fileFailureReasonEncoding => '動画のエンコードに必要な機能がこの端末にありません。';

  @override
  String communityErrorTagLimitExceeded(int max) {
    return 'タグは1作品につき$max個までです。';
  }

  @override
  String get communityErrorTagTooLong => 'タグが長すぎます。短くしてから、もう一度お試しください。';

  @override
  String get communityErrorTagUpdateConflict =>
      'ほかの人が同時にタグを変更しました。もう一度お試しください。';

  @override
  String get communityErrorWorkChanged => '作品がほかの操作で更新されました。もう一度お試しください。';

  @override
  String get communityErrorVideoNotFound => 'YouTube動画が見つかりませんでした。';

  @override
  String get communityErrorVideoNotRecent => '作品広場にはアップロードしてすぐの動画だけを登録できます。';

  @override
  String get communityErrorVideoAgeRestricted =>
      'この動画は YouTube で年齢制限がかかっているため、作品広場には投稿できません';

  @override
  String get communityErrorVideoAlreadyRegistered =>
      'この動画は、既に別のユーザーが作品広場に登録しています。';

  @override
  String get communityErrorWorkDeleted => 'この動画は作品広場から削除済みのため、再登録できません。';

  @override
  String get communityErrorVideoRegistrationConflict =>
      'この動画は同時に別の登録処理で使われました。自分の投稿を再読み込みしてから、もう一度お試しください。';

  @override
  String communityErrorPostQuotaUntil(String date, String time) {
    return '1日あたりの投稿の上限に達しました。$date $timeから、また投稿できます。';
  }

  @override
  String get communityErrorPostingSuspended =>
      '規約に反する投稿が続いたため、作品広場への投稿を停止しています。異議はお問い合わせフォームまたはメール（support@miranima-studio.com）でお送りください。';

  @override
  String get communityErrorSignInCanceled => 'ログインがキャンセルされました。';

  @override
  String get communityErrorGoogleSignIn =>
      'Googleアカウントでのログインを完了できませんでした。もう一度お試しください。';

  @override
  String get communityErrorYoutubeUpload =>
      'YouTubeへのアップロードに失敗しました。通信状態を確認して、もう一度お試しください。';

  @override
  String get communityErrorYoutubeThumbnail =>
      'YouTubeへサムネイルを設定できませんでした。別の画像を選ぶか、自動サムネイルを使ってください。';

  @override
  String get communityErrorVideoFile => '動画ファイルを読み込めませんでした。動画を選び直してください。';

  @override
  String get communityErrorUnsupported => 'この端末では、この操作に対応していません。';

  @override
  String get canvasLassoSnapToLines => '線に吸着';

  @override
  String get canvasLassoGapTolerance => '線画の隙間許容';

  @override
  String get filterBackToList => 'フィルター一覧へ戻る';

  @override
  String get filterPanelCollapse => 'パネルをたたむ';

  @override
  String get filterPanelExpand => 'パネルを広げる';

  @override
  String get customAutomationShowAll => 'すべて表示';

  @override
  String get customAutomationFavoritesOnly => 'お気に入りのみ';

  @override
  String get customAutomationBuiltinDraftToLineart => '線画作成（デジタル）';

  @override
  String get customAutomationBuiltinAnalogLineart => '線画抽出（アナログ）';

  @override
  String get customAutomationBuiltinLineartColorTrace => '線画色トレス';

  @override
  String customAutomationStepFrame(int frame) {
    return 'フレーム$frameへ移動';
  }

  @override
  String get customAutomationStepAddFrame => 'フレームを追加';

  @override
  String customAutomationStepBrushSize(String size) {
    return 'ブラシの太さ ${size}px';
  }

  @override
  String customAutomationStepBrushOpacity(int opacity) {
    return 'ブラシの不透明度 $opacity%';
  }

  @override
  String customAutomationStepToolStrength(int value) {
    return 'ツールの度合い $value';
  }

  @override
  String customAutomationStepTool(String tool) {
    return 'ツール：$tool';
  }

  @override
  String customAutomationStepColor(String color) {
    return '描画色 $color';
  }

  @override
  String customAutomationStepFilter(String name) {
    return 'フィルター「$name」を適用';
  }

  @override
  String get customAutomationStepColorsBelowClipped => '下の塗りの色を線画にクリッピング';

  @override
  String get customAutomationStepDuplicateLayer => 'レイヤーを複製';

  @override
  String get customAutomationStepMergeDown => '下のレイヤーと結合';

  @override
  String get customAutomationStepColorTraceAdjust => '色トレス補正';

  @override
  String get customAutomationStepVisibleComposite =>
      '表示中のレイヤーを結合した新規レイヤーを一番上に作成';

  @override
  String get brushFoldAngle => '折り返し角度';

  @override
  String get brushFoldModeHelp => 'ストロークに沿った折り畳み方を選択します。';

  @override
  String get brushFoldLengthHelp => '折り畳みが伸びる長さを調整します。ブラシサイズに連動します。';

  @override
  String get brushFoldAngleHelp =>
      'ストロークのカーブに対する折り畳みの強さを調整します。50%でストロークのカーブに自然に連動します。';

  @override
  String get brushFoldDepartureAngle => '折り返し線の出る角度';

  @override
  String get brushFoldDepartureAngleHelp => '0°は縁取りの向きに沿い、+は内側、−は外側に傾きます。';

  @override
  String get brushFoldCurveStartHelp =>
      '折り返し線のどこから曲がるかを調整します。0%で始点から曲がり、100%で直線になります。';

  @override
  String get filterAutoLineartAddPointTooltip => '制御点追加';

  @override
  String get filterAutoLineartDeletePointTooltip => '制御点削除';

  @override
  String get filterAutoLineartDeletePointConfirm => 'この制御点を削除しますか？';

  @override
  String get filterPrismDescription => '参照レイヤーのα領域を6等分で着色 → ガウスぼかし → 覆い焼き（リニア）';

  @override
  String get filterPrismBlurAmount => 'ぼかし量';

  @override
  String get filterPrismColorDirection => '色方向';

  @override
  String get filterFisheyeRadius => '半径';

  @override
  String get filterNameSphereShading => '球体陰影';

  @override
  String get filterSphereModeSeparate => '影と光を別々に';

  @override
  String get filterSphereModeCombined => 'まとめて1つで';

  @override
  String get filterSphereCombinedHint =>
      '影色から光色へのグラデーションを1つのブレンドモードで重ねます。ハードライトなら、中間の灰色より暗い色は暗く、明るい色は明るくします。';

  @override
  String get filterSphereShadowColor => '影色';

  @override
  String get filterSphereLightColor => '光色';

  @override
  String get filterSphereShadowBlend => '影のブレンドモード';

  @override
  String get filterSphereLightBlend => '光のブレンドモード';

  @override
  String get filterSphereBlend => 'ブレンドモード';

  @override
  String get filterSphereLightX => '光の位置 X';

  @override
  String get filterSphereLightY => '光の位置 Y';

  @override
  String get filterSphereLightWidth => '光の大きさ X';

  @override
  String get filterSphereLightHeight => '光の大きさ Y';

  @override
  String get filterSphereLightBlur => '光側のぼかし';

  @override
  String get filterSphereShadowBlur => '影側のぼかし';

  @override
  String get filterSphereCanvasHint =>
      'キャンバス上の＋で光を動かし、丸いつまみで大きさを変えられます。影と光は描いてあるところにだけ付きます。';

  @override
  String get filterNameWatercolorBorder => '水彩境界';

  @override
  String get filterWatercolorBorderRange => '範囲';

  @override
  String get filterWatercolorBorderBlur => 'ぼかし幅';

  @override
  String get filterWatercolorBorderDarken => '縁の濃さ';

  @override
  String get filterWatercolorBorderColorEdges => '色の境目にも付ける';

  @override
  String get filterWatercolorBorderHint =>
      '塗った所の縁にだけ色が溜まって濃くなり、乾いた水彩のようになります（作業レイヤーに直接描きます。縁より内側は塗ったときのままです）。範囲：縁から内側へどこまで濃くするか。縁の濃さ：縁に溜まる色の濃さ。ぼかし幅：濃さの移り変わりのなめらかさ。';

  @override
  String get filterNameMonitor => 'モニター風';

  @override
  String get filterMonitorSize => '画素の大きさ';

  @override
  String get filterMonitorDistance => '見る距離';

  @override
  String get filterMonitorGlow => '光のにじみ';

  @override
  String get filterMonitorVignette => '周辺減光';

  @override
  String get filterMonitorFlicker => 'ちらつき';

  @override
  String get filterMonitorHint =>
      '絵をモニター越しに見たような質感にします。画素の大きさ：小さいとパソコンやテレビの細かい画素、大きいとライブ会場の大型LEDビジョンの丸い粒になります。見る距離：近いと粒とすき間がくっきりして色が赤・緑・青に分かれ、遠いと粒がなじんで明るい所の光が広がります。光のにじみ：明るい所から光が広がる量。周辺減光：四隅の暗さ。';

  @override
  String get filterMonitorFlickerHint =>
      '明るい帯が画面をゆっくり流れ、明るさがわずかに揺れます。同じフレームはいつも同じ見え方です。';

  @override
  String get filterNameValue => 'バリューそろえ';

  @override
  String get filterValueTargetLuminance => '基準輝度';

  @override
  String get filterValueAmount => '適用量';

  @override
  String get filterValueDescription =>
      '色相と色味をできるだけ保ちながら、絵全体の輝度を指定した基準輝度にそろえます。適用量を下げるほど元の輝度が残り、彩度で色味の強さを調整できます。';

  @override
  String get filterFisheyeCanvasHint => 'キャンバス上の＋で中心を、円の上の丸いつまみで半径を動かせます。';

  @override
  String get filterCenterX => '中心 X';

  @override
  String get filterCenterY => '中心 Y';

  @override
  String get filterAxisX => 'X 軸';

  @override
  String get filterAxisY => 'Y 軸';

  @override
  String get filterAxisZ => 'Z 軸';

  @override
  String get filterBgBlendAutoLight => '光源方向を自動推定';

  @override
  String get filterBgBlendStrength => '馴染み強度';

  @override
  String get filterBgBlendLightStrength => '主光源の強さ';

  @override
  String get filterBgBlendShadowStrength => '影の強さ';

  @override
  String get filterBgBlendAmbient => '環境光';

  @override
  String get filterBgBlendBounce => '下方反射光';

  @override
  String get filterBgBlendColorSpill => '局所的な色移り';

  @override
  String get filterBgBlendSoftness => '光の柔らかさ';

  @override
  String get filterBgBlendSecondary => '副光源';

  @override
  String get filterBgBlendMaterialProtection => '素材保護';

  @override
  String get filterBgBlendToneMatch => '明るさ・色みを背景に合わせる';

  @override
  String get filterBgBlendSamplingBand => '環境サンプリング帯';

  @override
  String get canvasAutofillCheckView => '自動塗り確認表示';

  @override
  String get canvasAutofillCheckNormal => '通常表示';

  @override
  String get canvasAutofillCheckParts => 'パーツ分け確認';

  @override
  String get canvasAutofillCheckSilhouette => 'シルエット確認';

  @override
  String get canvasBackgroundColorChoices => '白 / 透明 / ほかの色';

  @override
  String get canvasBackgroundColorHiddenWhileTransparent =>
      '透過で表示している間は、キャンバスに背景色は出ません（書き出しでは使います）';

  @override
  String get canvasBackgroundTransparent => '透明';

  @override
  String get backgroundColorOther => 'ほかの色';

  @override
  String get canvasTimelineModeTooltip => 'タイムラインモード';

  @override
  String get startupFailedTitle => 'NIARIMを起動できませんでした';

  @override
  String get startupFailedBody =>
      '保存されている作品や設定はそのまま残っています。もう一度お試しください。何度も起きる場合は、詳細をコピーして開発元へお知らせください。';

  @override
  String get startupFailedRetry => 'もう一度試す';

  @override
  String get startupFailedRetrying => '起動しています…';

  @override
  String get startupFailedCopyDetails => '詳細をコピー';

  @override
  String get startupFailedDetailsCopied => '詳細をコピーしました';

  @override
  String get startupFailedDetails => '詳細';

  @override
  String get errorViewTitle => 'この部分の表示でエラーが発生しました';

  @override
  String get errorViewBody =>
      '作業中のデータは保持されています。前の画面へ戻ってからもう一度お試しください。以下の内容を開発元へお知らせいただけると原因の特定に役立ちます。';

  @override
  String get homeWorksLoadFailed => '作品一覧を読み込めませんでした';

  @override
  String get newProjectCreating => '作成しています…';

  @override
  String get newProjectCreateFailed =>
      'プロジェクトを保存できませんでした。空き容量や保存先を確認して、もう一度お試しください。';

  @override
  String get communityCreatorLabel => '作者';

  @override
  String get communityThresholdAny => '条件なし';

  @override
  String communityMinimumViewsOption(String count) {
    return '$count回再生以上';
  }

  @override
  String communityMinimumBookmarksOption(String count) {
    return '$count件以上';
  }

  @override
  String get communityTileSize => '作品の表示サイズ';

  @override
  String get communityMutedWordsEmpty => '非表示ワードはありません';

  @override
  String get communityMutedTagsEmpty => '非表示タグはありません';

  @override
  String get communityMuteShort => 'ミュート';

  @override
  String get communityMuteConfirmTitle => 'このユーザーをミュートしますか？';

  @override
  String get communityMuteConfirmBody => 'ミュートすると、このユーザーの投稿が自分の画面に表示されなくなります。';

  @override
  String get communityMuteConfirmAction => 'ミュートする';

  @override
  String get communityUnmuteConfirmTitle => 'このユーザーのミュートを解除しますか？';

  @override
  String get communityUnmuteConfirmAction => 'ミュートを解除';

  @override
  String get communityMuteNo => 'いいえ';

  @override
  String get communityMuteDone => 'このユーザーをミュートしました';

  @override
  String get communityUnmuteDone => 'このユーザーのミュートを解除しました';

  @override
  String communityFollowerMilestone(String count) {
    return 'フォロワーが$count人に達しました';
  }

  @override
  String communityBookmarkMilestone(String title, String count) {
    return '作品「$title」のブックマークが$count件に達しました';
  }

  @override
  String communityNoticeRankingPlaced(
    String title,
    String period,
    String side,
    int place,
  ) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'daily': 'デイリー',
      'weekly': '週間',
      'monthly': '月間',
      'other': '年間',
    });
    String _temp1 = intl.Intl.selectLogic(side, {
      'portrait': '縦画面',
      'other': '横画面',
    });
    return '作品「$title」が$_temp0ランキング（$_temp1）の$place位に入りました';
  }

  @override
  String communityNoticeRankingPlacedNoTitle(
    String period,
    String side,
    int place,
  ) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'daily': 'デイリー',
      'weekly': '週間',
      'monthly': '月間',
      'other': '年間',
    });
    String _temp1 = intl.Intl.selectLogic(side, {
      'portrait': '縦画面',
      'other': '横画面',
    });
    return '作品が$_temp0ランキング（$_temp1）の$place位に入りました';
  }

  @override
  String get communityNoticeRankingPlacedGeneric => '作品がランキングに入りました';

  @override
  String get communityPushRankingLabel => 'ランキング入りの通知';

  @override
  String get communitySearchHistory => '検索履歴';

  @override
  String get communitySearchHistoryEmpty => '検索履歴はありません';

  @override
  String get communityDeleteSavedSearchConfirm => '保存した検索条件を削除しますか？';

  @override
  String get communitySortLabel => '並び替え';

  @override
  String get homeTrashOperationFailed => '操作を完了できませんでした。保存先を確認して、もう一度お試しください。';

  @override
  String get homeTrashWorking => '処理中…';

  @override
  String get commonShowExplanation => '説明を表示';

  @override
  String get homeViewModeTooltip => '表示形式とサイズ';

  @override
  String homeMovedToTrashSnackbar(int count) {
    return '$count件をゴミ箱へ移動しました';
  }

  @override
  String get homeUndoAction => '元に戻す';

  @override
  String homeTrashMoveUndone(int count) {
    return '$count件をゴミ箱から元に戻しました';
  }

  @override
  String homeCutSnackbar(int count) {
    return '$count件を切り取りました。移動先を開いて、画面下部のバーにある貼り付けを押してください。';
  }

  @override
  String homeCopiedSnackbar(int count) {
    return '$count件をコピーしました。貼り付けたい場所を開いて、画面下部のバーにある貼り付けを押してください。';
  }

  @override
  String homePastedSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件を貼り付けました。',
    );
    return '$_temp0';
  }

  @override
  String homePasteUndoneToTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '貼り付けを取り消しました。複製した$count件はゴミ箱へ移しました。',
    );
    return '$_temp0';
  }

  @override
  String homePasteUndoneMovedBack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '貼り付けを取り消し、$count件を元の場所へ戻しました。',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedIntoSelf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'フォルダ$count件は、自分自身やその中へは移動できないため、切り取ったまま残しました。',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件は、元の作品・フォルダが見つからないため貼り付けられませんでした（ゴミ箱へ移動・削除済み）。',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedFavorite(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count件は、お気に入りの作品・フォルダ（またはそれが入っているフォルダ）のため、ゴミ箱へ移さずに残しました。お気に入りを外してから貼り付けてください。',
    );
    return '$_temp0';
  }

  @override
  String get homePasteToTrashKeepsFavorites =>
      '次のものは、お気に入りの作品・フォルダ（またはそれが入っているフォルダ）のため、ゴミ箱へ移さずに残します：';

  @override
  String get homeTrashFolderHoldsFavorite =>
      'お気に入りの作品・フォルダが入っているフォルダは、ゴミ箱へ移動できません。中のお気に入りを外してから移動してください。';

  @override
  String homePasteSkippedFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件は貼り付けられませんでした。保存先を確認して、もう一度お試しください。',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedPartial(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件は一部だけ貼り付けられました。一覧を確認して、もう一度お試しください。',
    );
    return '$_temp0';
  }

  @override
  String get homeCutPendingHint => '切り取り中（貼り付けを待っています）';

  @override
  String projectDuplicateName(String name) {
    return '$name (コピー)';
  }

  @override
  String projectDuplicateNameNumbered(String name, int number) {
    return '$name (コピー $number)';
  }

  @override
  String projectDuplicatedSnackbar(String name) {
    return '複製を作りました：$name';
  }

  @override
  String get homeSelectionOneAtATime => 'このタブでは、切り取り・コピーは1件ずつです。1件だけ選んでください。';

  @override
  String homeTrashCutUnavailable(String restore) {
    return 'ゴミ箱からは切り取れません。元の場所へ戻すときは「$restore」を押してください。';
  }

  @override
  String get homeTrashCopyOneAtATime => 'ゴミ箱では、コピーは1件ずつです。1件だけ選んでください。';

  @override
  String get homeShareFileNameTaken => '同じ名前の共有ファイルがあります。別の名前にしてください。';

  @override
  String get homeShareFileRenameFailed => '名前を変更できませんでした。もう一度お試しください。';

  @override
  String get homeWorkFileNameTaken => '同じ名前の作品のファイルがあります。別の名前にしてください。';

  @override
  String get homeDrawerTutorial => '使い方';

  @override
  String get themeColorAccentText => 'アクセントの文字・アイコン色';

  @override
  String get projectDetailNotFoundBackToList => 'プロジェクトの一覧へ';

  @override
  String projectListNoMatchTitle(String query) {
    return '「$query」に一致する作品はありません';
  }

  @override
  String get projectListNoMatchNameHint =>
      'フォルダの中も含めて、名前の一部で探しています。大文字と小文字、全角と半角、カタカナとひらがなは区別しません。';

  @override
  String get projectListNoMatchTagHint => 'フォルダの中も含めて、作品に付けたタグの一部で探しています。';

  @override
  String get projectListClearSearch => '検索をやめる';

  @override
  String get projectListNoFavoritesTitle => 'お気に入りの作品はありません';

  @override
  String get projectListNoFavoritesHint =>
      '作品やフォルダのメニューで「お気に入り登録」を選ぶと、ここに表示されます。';

  @override
  String get projectListShowAll => 'すべて表示';

  @override
  String get projectListEmptyFolderTitle => 'このフォルダは空です';

  @override
  String projectListNoFavoriteMatchTitle(String query) {
    return '「$query」に一致するお気に入りはありません';
  }

  @override
  String get projectListNoFavoritesInFolderTitle => 'このフォルダにお気に入りはありません';

  @override
  String get projectListNoFavoritesOutsideFoldersTitle => 'フォルダの外にお気に入りはありません';

  @override
  String projectListUpdatedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '$dateString 更新';
  }

  @override
  String projectListFolderCreatedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '$dateString 作成';
  }

  @override
  String projectListInFolder(String path) {
    return 'フォルダ：$path';
  }

  @override
  String get homeProjectsLoadFailed => 'プロジェクトを読み込めませんでした';

  @override
  String get homeOutgoingSharesLoadFailed => '作成した共有ファイルを読み込めませんでした';

  @override
  String get settingsErrorLogTitle => 'エラーの記録';

  @override
  String get settingsErrorLogSubtitle => '不具合を知らせるときに、アプリで起きたエラーを確認してコピーできます';

  @override
  String get errorLogHint =>
      'このアプリを閉じるまでに起きたエラーを、新しい順に最大20件表示します。メールアドレスやログインの情報は伏せてあります。';

  @override
  String savedListUnreadableNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '保存の中に読み込めない項目が$count件あります。元のデータは消さずに残してあり、次に起動したときにもう一度読み込みを試します。',
    );
    return '$_temp0';
  }

  @override
  String get errorLogEmpty => 'エラーは記録されていません';

  @override
  String get errorLogCopyAll => 'すべてコピー';

  @override
  String get errorLogCopied => 'エラーの記録をコピーしました';

  @override
  String get errorLogClear => '記録を消す';

  @override
  String get errorLogCleared => 'エラーの記録を消しました';

  @override
  String get tutorialSkip => 'スキップ';

  @override
  String get tutorialNext => '次へ';

  @override
  String tutorialPageIndicator(int current, int total) {
    return '$totalページ中$currentページ目';
  }

  @override
  String get tutorialPage1Title => 'NIARIMへようこそ';

  @override
  String get tutorialPage1Step1 => '1枚の絵を「フレーム」に描きます';

  @override
  String get tutorialPage1Step2 => '少しずつ動きを変えたフレームを並べます';

  @override
  String get tutorialPage1Step3 => '続けて再生するとアニメーションになり、動画として書き出せます';

  @override
  String get tutorialPage2Title => '作品をつくる';

  @override
  String get tutorialPage2Step1 => 'ホームの＋ボタンを押します';

  @override
  String get tutorialPage2Step2 => '「新規プロジェクト」を選び、名前や大きさを決めて「作成」を押します';

  @override
  String get tutorialPage2Step3 => '作った作品は「プロジェクト」に並びます。押して「編集開始」を選ぶと続きを描けます';

  @override
  String get tutorialPage3Title => 'キャンバスで描く';

  @override
  String get tutorialPage3Step1 => 'ツールバーで、ペン・消しゴム・塗りつぶしなどの道具を選びます';

  @override
  String get tutorialPage3Step2 => '色の丸を押すと、描く色を変えられます';

  @override
  String get tutorialPage3Step3 => '取り消し・やり直しのボタンで、操作を戻したり進めたりできます';

  @override
  String get tutorialPage4Title => 'フレームを足して動かす';

  @override
  String get tutorialPage4Step1 => 'フレーム一覧で、いま描いているフレームが分かります';

  @override
  String get tutorialPage4Step2 => '＋で次のフレームを足し、少しずつ動かして描きます';

  @override
  String get tutorialPage4Step3 => '「オニオンスキン」をオンにすると、前のフレームを薄く重ねて見られます';

  @override
  String get tutorialPage5Title => '再生して書き出す';

  @override
  String get tutorialPage5Step1 => 'タイムラインのボタンで、タイムラインを開きます';

  @override
  String get tutorialPage5Step2 => '再生ボタンで、動きを確かめます';

  @override
  String get tutorialPage5Step3 => '「書き出し」で、動画やGIFとして保存・共有できます';

  @override
  String get tutorialPage6Title => '困ったときは';

  @override
  String get tutorialPage6Step1 => 'ホームのメニューの「使い方」にある「ヘルプ」で、機能の説明を検索できます';

  @override
  String get tutorialPage6Step2 => 'はじめて使う機能では、短い説明が出ます';

  @override
  String get tutorialPage6Step3 =>
      'この使い方は、ホームのメニューの「使い方」にある「使い方を見る」から、いつでも見直せます';

  @override
  String get helpTutorialSubtitle => 'イラスト付きの使い方ガイドを開きます';

  @override
  String get settingsTipsResetTitle => '機能の説明をもう一度表示';

  @override
  String get settingsTipsResetSubtitle => 'はじめて使う機能に出る短い説明を、次に使うときにもう一度出します';

  @override
  String get settingsTipsResetDone => '機能の説明を、次に使うときにもう一度表示します';

  @override
  String get helpTutorialButton => '使い方を見る';

  @override
  String get projectListTrashFolderConfirmTitle => 'フォルダをゴミ箱へ移動しますか？';

  @override
  String homeFolderMovedToTrashSnackbar(String name) {
    return '「$name」をゴミ箱へ移動しました';
  }

  @override
  String homeRestoredFromTrashSnackbar(String name) {
    return '「$name」をゴミ箱から戻しました';
  }

  @override
  String homeRestoredFromTrashCount(int count) {
    return '$count件をゴミ箱から戻しました';
  }

  @override
  String homeMoveToTrashFolderContents(String contents) {
    return 'フォルダの中の$contentsも一緒に移動します。';
  }

  @override
  String get homeMoveToTrashUnreadNote =>
      '読み込めていないプロジェクトがフォルダの中にあれば、読み込めたときにゴミ箱のそのフォルダへ入ります。';

  @override
  String homeTrashFolderPermanentDeleteBody(String name) {
    return '「$name」を完全に削除します。元に戻すことはできません。';
  }

  @override
  String homeFolderContents(int projects, int folders) {
    String _temp0 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: '・フォルダ$folders件',
      zero: '',
    );
    String _temp1 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: 'フォルダ$folders件',
      zero: '中身なし',
    );
    String _temp2 = intl.Intl.pluralLogic(
      projects,
      locale: localeName,
      other: 'プロジェクト$projects件$_temp0',
      zero: '$_temp1',
    );
    return '$_temp2';
  }

  @override
  String homeTrashFolderPermanentDeleteContents(String contents) {
    return 'フォルダの中の$contentsも一緒に削除します。';
  }

  @override
  String newProjectNumberRangeError(int min, int max) {
    return '$min〜$maxの数字を入力してください';
  }

  @override
  String get pcViewFit => '全体を表示';

  @override
  String pcStatusFrame(int current, int total) {
    return 'フレーム $current/$total';
  }

  @override
  String pcStatusFps(int fps) {
    return '$fps fps';
  }

  @override
  String get communityChannelRefreshButton => 'YouTube名・アイコンを更新（1日1回）';

  @override
  String get communityChannelRefreshSuccess => 'YouTubeの名前・アイコンを更新しました';

  @override
  String get communityChannelRefreshNoToken => 'YouTubeの認証が必要です';

  @override
  String get communityChannelRefreshUnavailable => 'ログインとサーバー接続が必要です';

  @override
  String communityChannelRefreshFailed(String error) {
    return 'YouTube情報を更新できませんでした: $error';
  }

  @override
  String get communityPlazaMuteWork => 'この作品を非表示にする';

  @override
  String get communityPlazaUnmuteWork => 'この作品の非表示を解除する';

  @override
  String get communityPlazaMutedPlaceholder => 'この作品は非表示対象です';

  @override
  String get communityPlazaUnmuteQuestion => 'この作品の非表示を常に解除しますか？';

  @override
  String get communityPlazaUnmuteAlways => '常に解除する';

  @override
  String get communityPlazaUnmuteTemporary => '一時的に解除する';

  @override
  String get communityPlazaMuteSettings => '非表示設定';

  @override
  String get communityPlazaPartialHint => '※OFFなら部分一致検索';

  @override
  String get communityPlazaDeleteHistory => 'この検索履歴を削除しますか？';

  @override
  String get communityPlazaLocalData => '端末保存データ';

  @override
  String get communityPlazaExactTitle => '検索語を完全一致で検索する';

  @override
  String get communityPlazaUnavailablePlaceholder => 'この作品は表示できません';

  @override
  String get communityPlazaUnavailableNote => '削除・非公開・ブロックのいずれかが原因です';

  @override
  String get communityWorkDetailBlockedReadOnlyNote =>
      'ブロックしたユーザーの作品です。ブロックを解除するまで、見ることだけできます。';

  @override
  String get communityPlazaBlockedPlaceholder => 'ブロックしたユーザーの作品です';

  @override
  String get communityPlazaBlockedRevealQuestion => 'ブロックしたユーザーの作品を表示しますか？';

  @override
  String get communityPlazaBlockedRevealNote =>
      '一時的に表示しても、ブロックは解除されません。作品は開けますが、ブックマークやフォローなどはできません。';

  @override
  String get communityPlazaBlockedRevealTemporary => '一時的に表示する';

  @override
  String get communityPlazaSearchTab => '検索';

  @override
  String get communityPlazaMutePrivacyNotice => 'ミュートしても相手に通知は送られません。';

  @override
  String get communityPostVisibilityHeading => 'YouTubeでの公開範囲';

  @override
  String get communityPostVisibilityUnlistedTitle => '作品広場にのみ投稿する';

  @override
  String get communityPostVisibilityUnlistedHelp => '※YouTube上では限定公開になります。';

  @override
  String get communityPostVisibilityPublicTitle => 'YouTubeにも同時投稿する';

  @override
  String get communityPostVisibilityPublicHelp => '※YouTube上では全体公開になります。';

  @override
  String get communityPostVisibilityUnlistedDisclosure =>
      '※ 限定公開は非公開ではありません。動画のURLを知る人は、NIARIM外でも視聴・共有できます。';

  @override
  String get communityRankingLayoutTitle => 'ランキングの表示形式';

  @override
  String get communityRankingLayoutHorizontal => '横長リスト';

  @override
  String get communityRankingLayoutLargeThumbnail => '大きいサムネイル';

  @override
  String communityRankingLayoutRankedPlace(int rank) {
    return '$rank位';
  }

  @override
  String get communityRankingLayoutPeriodBookmarks => '期間内ブックマーク';

  @override
  String get communityRankingLayoutPeriodReposts => '期間内おすすめ';

  @override
  String get communityWorkMetadataTitle => '作品タイトル';

  @override
  String get communityWorkMetadataDescription => '作品の概要欄';

  @override
  String get communityWorkDescriptionReadMore => 'さらに読む';

  @override
  String get communityWorkDescriptionShowLess => '閉じる';

  @override
  String get communityWorkMetadataDescriptionHint => '作品の説明や制作について（任意）';

  @override
  String get communityWorkMetadataEdit => 'タイトル・概要欄を編集';

  @override
  String get communityWorkMetadataSaved => 'タイトルと概要欄を保存しました';

  @override
  String get communityWorkMetadataInfo =>
      'NIARIM内の情報を編集します。YouTube上のタイトル・概要欄は変わりません。';

  @override
  String get communityWorkMetadataLoadFailed => '概要欄を読み込めませんでした';

  @override
  String get communityWorkMetadataYoutubeDescription => 'YouTubeの説明欄（任意）';

  @override
  String get communityWorkMetadataYoutubeDescriptionHint =>
      'YouTube動画の説明。NIARIMの概要欄とは別に管理されます';

  @override
  String get communityWorkMetadataYoutubeDescriptionInvalid =>
      'YouTubeの説明欄は5,000バイト以内で入力し、< と > は使用しないでください';

  @override
  String get communityWorkMetadataYoutubeTitle => 'YouTubeのタイトル';

  @override
  String get communityWorkMetadataCopyTitleToYoutube => 'YouTubeのタイトルにコピー';

  @override
  String get communityWorkMetadataCopyTitleToNiarim => 'NIARIMのタイトルにコピー';

  @override
  String get communityWorkMetadataCopyDescriptionToYoutube => 'YouTubeの説明欄にコピー';

  @override
  String get communityWorkMetadataCopyDescriptionToNiarim => 'NIARIMの概要欄にコピー';

  @override
  String get communityWorkMetadataYoutubeTitleRequired =>
      'YouTubeのタイトルを入力してください';

  @override
  String get communityWorkMetadataCopyConfirmTitle => 'コピー先の内容を上書きしますか？';

  @override
  String get communityWorkMetadataCopyConfirmMessage =>
      'コピー先に現在入力されている内容はすべて上書きされます。コピーを実行しますか？';

  @override
  String get communityWorkMetadataCopyCancel => 'キャンセル';

  @override
  String get communityWorkMetadataCopyConfirmAction => 'コピーする';

  @override
  String get communityYoutubeCommentHeading => 'YouTubeのコメントを見る';

  @override
  String get communityYoutubeCommentLoadMore => 'さらに表示';

  @override
  String get communityYoutubeCommentOpenYouTube => '続きをYouTubeでみる';

  @override
  String get communityYoutubeCommentNoComments => 'コメントはまだありません';

  @override
  String get communityYoutubeCommentUnavailable => 'YouTubeコメントを取得できませんでした';

  @override
  String get communityYoutubeCommentMadeForKids =>
      'この動画はキッズ向けです。そのためコメント無効になっています';

  @override
  String get communityYoutubeCommentRetry => '再読み込み';

  @override
  String communityYoutubeCommentReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '返信 $count件',
    );
    return '$_temp0';
  }

  @override
  String get communityYoutubeCommentAttribution =>
      'コメントはYouTubeから取得しています。投稿・返信はできません。';

  @override
  String get creatorMissionTitle => 'ミッション';

  @override
  String get creatorMissionGenericPublished => '投稿した作品を公開する';

  @override
  String get creatorMissionDetailsTitle => '達成条件';

  @override
  String get creatorMissionDetailsHint =>
      '目標を満たしてから受け取れます。受取済みのミッションは同じアカウント・同じ作品では再受取できません。';

  @override
  String get creatorMissionNotAchieved => '未達成';

  @override
  String get creatorMissionDetailsTooltip => '内容を確認';

  @override
  String get creatorMissionReviewing => '達成確認中';

  @override
  String get creatorMissionCoinReward => 'オパール報酬';

  @override
  String get creatorMissionClaim => '受け取る';

  @override
  String get creatorMissionActivityTitle => '通知';

  @override
  String get creatorMissionActivityObserved => '達成を確認した日';

  @override
  String get creatorMissionActivityEmpty => 'まだミッション達成の通知はありません';

  @override
  String get creatorMissionActivitySyncMore => '達成通知をさらに確認';

  @override
  String get creatorMissionActivityHistoryMore => '過去の通知を表示';

  @override
  String get creatorMissionActivityError => '通知を取得できませんでした';

  @override
  String get creatorMissionActivitySignIn => 'サインインすると達成履歴を確認できます';

  @override
  String get creatorMissionDetailsDraftCount =>
      '複数作品の達成数は暫定集計です。正式な受取時にサーバーが再確認します。';

  @override
  String get creatorMissionDetailsPerWorkRule =>
      '作品ごとに1回受け取れます。別の作品で同じ条件を達成すると、別途受け取れます。';

  @override
  String get creatorMissionDetailsAccountRule => 'この条件の報酬はアカウントにつき1回限りです。';

  @override
  String get creatorMissionDetailsTemplateRule =>
      '作品が条件を達成すると、上部に作品名入りの達成項目が追加されます。この見本の行は常に未達成のまま表示されます。';

  @override
  String get creatorMissionDetailsPending => '受け取りを確認中です。';

  @override
  String get creatorMissionDetailsOffline => 'この報酬の受け取りを一時的に停止しています。';

  @override
  String get creatorMissionDrawerAttention => '未受取の達成ミッションがあります';

  @override
  String get creatorMissionAchieved => '条件達成';

  @override
  String get creatorMissionClaimReceived => '報酬を受け取りました';

  @override
  String get creatorMissionHoldStarted => '受け取りを確認中です。';

  @override
  String get creatorMissionClaimFailed => '受取処理に失敗しました。再読み込みしてお試しください。';

  @override
  String get creatorMissionWorkSection => '作品ごとの達成ミッション';

  @override
  String get creatorMissionWorkWarning =>
      '達成作品だけを表示します。同じ作品・同じミッションの報酬は1回限りです。';

  @override
  String get creatorMissionNoAchievements => 'このページに達成した作品ミッションはありません。';

  @override
  String get creatorMissionLoadMore => '次の25作品を確認';

  @override
  String get creatorMissionWorkListError => '作品別ミッションを読み込めませんでした。';

  @override
  String get creatorMissionSubtitle => '制作・作品広場の達成でオパールを獲得';

  @override
  String get creatorMissionPerWork => '作品ごとに1回ずつ';

  @override
  String get creatorMissionClaimed => '獲得済み';

  @override
  String get creatorMissionPending => '達成確認中';

  @override
  String get creatorMissionNotClaimed => '未獲得';

  @override
  String get creatorMissionUpcoming => '一時停止中';

  @override
  String get creatorMissionTemplateClaim => '作品が達成すると受け取れます';

  @override
  String get creatorMissionLogin => 'Googleアカウントでログインするとミッションを確認できます。';

  @override
  String get creatorMissionOffline => 'ミッションサーバーに接続されていません。';

  @override
  String get creatorMissionRetry => '再読み込み';

  @override
  String get creatorMissionLoading => '達成状況を確認中…';

  @override
  String get creatorMissionLoadError => '達成状況を取得できませんでした。';

  @override
  String get creatorMissionTimeWarning => '制作時間は表示用の記録で、オパールの報酬の対象ではありません。';

  @override
  String get creatorMissionBudget => 'ミッション報酬はそれぞれ1回限りです。';

  @override
  String get loginBonusTitle => '累計ログインボーナス';

  @override
  String get loginBonusDaily => '今日のログインボーナス';

  @override
  String get loginBonusClaim => '受け取る';

  @override
  String get loginBonusClaimed => '受取済み';

  @override
  String get loginBonusNotYet => '未達成';

  @override
  String get loginBonusMilestones => '節目の追加ボーナス';

  @override
  String get loginBonusUnknown => '確認できません';

  @override
  String get loginBonusUnavailable => '報酬の受け取りを一時的に停止しています';

  @override
  String get loginBonusUtc => '日付は日本時間の午前0時に切替。休んでも累計日数は減りません。';

  @override
  String get loginBonusRetry => '更新';

  @override
  String get loginBonusFailed => '受取を確認できませんでした';

  @override
  String get loginBonusSuccess => 'オパールの受取が確認できました';

  @override
  String get loginBonusVisitMissing => '今日のログインを確認中です';

  @override
  String get loginBonusSignInPrompt => 'ログインすると、ログインボーナスが受け取れます。';

  @override
  String get loginBonusMenuItem => 'ログインボーナス';

  @override
  String get loginBonusSignInInviteTitle =>
      'Googleアカウントでログインしてログインボーナスを受け取りますか？';

  @override
  String get loginBonusSignInInviteBody =>
      'ログインすると、毎日作品広場に入ったときにオパールがもらえます。ログインしなくても、描くことと作品広場を見ることはできます。';

  @override
  String get loginBonusSignInInviteSignIn => 'Googleでログイン';

  @override
  String get loginBonusSignInInviteSkip => 'ログインしない';

  @override
  String get rewardNavigationExchange => '特典交換';

  @override
  String get rewardNavigationHub => 'オパール・特典';

  @override
  String get rewardNavigationEarnTab => '広告を見てオパールGET';

  @override
  String get rewardNavigationMissions => 'ミッション';

  @override
  String get rewardNavigationEarn => '無料でオパールを貯める';

  @override
  String get rewardNavigationMembership => '契約状態・アカウント';

  @override
  String get membershipSignOut => 'ログアウト';

  @override
  String get membershipDeleteAccount => 'アカウント削除（退会）';

  @override
  String get rewardNavigationMembershipDetail => 'プレミアム会員について詳しく見る';

  @override
  String get rewardNavigationMembershipFree => '無料会員';

  @override
  String get rewardNavigationMembershipMonthly => 'プレミアム（月額）';

  @override
  String get rewardNavigationMembershipYearly => 'プレミアム（年額）';

  @override
  String get rewardNavigationMembershipPlay => 'プレミアム会員';

  @override
  String get rewardNavigationMembershipCoin => 'オパールで解放中';

  @override
  String get rewardNavigationMembershipBenefit => '利用中の特典';

  @override
  String get rewardNavigationMembershipNoBenefit => '現在利用中の交換特典はありません';

  @override
  String get rewardNavigationMembershipUpsell =>
      'プレミアムでは機能制限を気にせず制作できます。内容や料金を確認してから登録できます。';

  @override
  String rewardNavigationMembershipExpiresAt(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '利用期限：$expiryString';
  }

  @override
  String rewardNavigationMembershipCoinExpiresAt(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'オパールで解放中 · 利用期限：$expiryString';
  }

  @override
  String get rewardNavigationMembershipUnavailable => '特典情報を確認できませんでした';

  @override
  String get rewardNavigationMembershipLogin => '特典情報の確認にはログインが必要です';

  @override
  String get rewardNavigationPremiumCompare => 'プレミアム会員について詳しく見る';

  @override
  String get rewardNavigationPremiumJoin => 'プレミアム会員になる';

  @override
  String get rewardNavigationPremiumPlans => '月額・年額プランを選ぶ';

  @override
  String get rewardNavigationEarnDescription => '広告を見るとオパールを獲得できます';

  @override
  String get rewardNavigationEarnUnavailable => 'リワード広告は一時的に停止しています';

  @override
  String get rewardUnlockTitle => '報酬';

  @override
  String get rewardUnlockMissionTitle => 'ミッション';

  @override
  String get rewardUnlockMissionSubtitle => '作品の投稿やブックマーク達成でオパールを獲得';

  @override
  String get rewardUnlockLoading => '残高を確認中…';

  @override
  String get rewardUnlockRedeeming => '交換中…';

  @override
  String get rewardUnlockPaused => '保管中（残りの時間はそのまま残ります）';

  @override
  String get rewardUnlockActiveUntil => '利用期限';

  @override
  String get rewardUnlockSubscriptionBenefit =>
      'オパールは広告視聴で無料で貯められます。広告視聴の時間を省きたい方には月額・年額のプレミアム会員が便利です。';

  @override
  String get rewardUnlockActive => '現在利用中の特典';

  @override
  String get rewardUnlockActivePremium => 'プレミアム会員として全特典を利用中';

  @override
  String get rewardUnlockDuration => '利用期間';

  @override
  String get rewardUnlockChooseDuration => '期間を選択';

  @override
  String get rewardUnlockChooseBenefits => '特典を選択';

  @override
  String get rewardUnlockNotReady => '交換できません';

  @override
  String get rewardUnlockTotal => '合計必要オパール';

  @override
  String get rewardUnlockUnavailable => '特典を選ぶと、必要なオパールの合計が表示されます';

  @override
  String get rewardUnlockBalanceSignIn => 'Googleでログインすると、オパールの残高が表示されます';

  @override
  String get rewardUnlockEarnSignIn => 'オパールを獲得するには、Googleでログインしてください';

  @override
  String get rewardUnlockBalanceLoadFailed => 'オパールの残高を読み込めませんでした';

  @override
  String get rewardUnlockRedeem => 'オパールと引き換え';

  @override
  String rewardUnlockOpalsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'あと$countStringオパールで交換できます';
  }

  @override
  String get rewardUnlockWatchRewardedAd => 'リワード広告を見てオパールを貯める';

  @override
  String get rewardUnlockRewardPending => '広告の確認待ちです。Googleの検証後にオパールが反映されます。';

  @override
  String get rewardUnlockRewardUnavailable =>
      '広告を表示できませんでした。しばらくしてから再試行してください。';

  @override
  String get rewardedAdLoadingTitle => '広告を読み込んでいます';

  @override
  String get rewardedAdLoadingBody =>
      '通信環境の悪い場合や、広告ブロックアプリ等を使用している場合、広告の再生ができないことがあります。';

  @override
  String get rewardUnlockRewardClosedEarly => '広告を途中で閉じたため、オパールは貯まりませんでした。';

  @override
  String get rewardUnlockRewardRefresh => '残高を更新';

  @override
  String get rewardUnlockCoinHistory => '取引履歴';

  @override
  String get rewardUnlockHistoryEmpty => 'まだ取引履歴はありません';

  @override
  String get rewardUnlockHistoryError => '履歴を取得できませんでした';

  @override
  String get rewardUnlockHistoryMore => 'さらに読み込む';

  @override
  String get rewardUnlockHistoryAd => '広告視聴';

  @override
  String get rewardUnlockHistoryMission => 'ミッション';

  @override
  String get rewardUnlockHistoryRedemption => 'オパール交換';

  @override
  String get rewardUnlockHistoryOther => 'その他の取引';

  @override
  String get rewardUnlockRewardQuotaReached => '本日の獲得上限に達しました（UTC）';

  @override
  String get rewardUnlockRewardQuotaUncapped => 'NIARIM側の回数上限なし';

  @override
  String get rewardUnlockRewardQuotaCaution =>
      '広告の在庫・AdMobの表示制限により、再生できる回数は異なります。';

  @override
  String get rewardUnlockRedemptionSuccess => '交換が完了しました。サーバーの利用期限を更新しました。';

  @override
  String get rewardUnlockRedemptionUncertain =>
      '交換状況を確認できませんでした。再試行時は同じ取引を確認します。';

  @override
  String get rewardUnlockFreeOnly => '広告を見るとオパールが貯まります';

  @override
  String get rewardUnlockSubscribe => 'プレミアム（月額・年額）を見る';

  @override
  String get rewardUnlockBestValue => '最もお得';

  @override
  String get rewardUnlockBestExplain => 'プレミアム会員と同じ対象機能を、個別交換よりお得にまとめて使えます';

  @override
  String get rewardUnlockEarning => 'プレミアム加入中もオパールを貯められます';

  @override
  String get rewardUnlockHour => '時間';

  @override
  String get rewardUnlockDay => '日';

  @override
  String get rewardUnlockWeek => '週間';

  @override
  String get rewardUnlockMonth => 'か月';

  @override
  String get rewardUnlockEndCardEdit => 'エンドマークとGIFロゴの編集・削除（メイキング動画を含む）';

  @override
  String get rewardUnlockWatermark => '自分のウォーターマークを追加・編集';

  @override
  String get rewardUnlockToneCurve => 'トーンカーブ';

  @override
  String get rewardUnlockLevelAdjustment => 'レベル補正';

  @override
  String get rewardUnlockUnlimitedDuration => '最大尺2時間';

  @override
  String get rewardUnlockCustomAutomation => '自動操作（操作記録）';

  @override
  String get rewardUnlockCommunityPostQuota => '作品広場の投稿枠（1日1作品→3作品）';

  @override
  String get rewardUnlockProjectListAds => 'プロジェクト一覧の広告なし';

  @override
  String get rewardUnlockCanvasAds => 'キャンバスの広告なし';

  @override
  String get rewardUnlockTimelineAds => 'タイムラインの広告なし';

  @override
  String get rewardUnlockProcessingAds => '処理中の広告なし';

  @override
  String get rewardUnlockAllAds => 'すべての広告なし';

  @override
  String get rewardUnlockFullPremium => 'コンプリートパック（プレミアム会員と同内容）';

  @override
  String get rewardUnlockChoose => '選択';

  @override
  String get sharedArchiveReceived => '受け取った';

  @override
  String get sharedArchiveCreated => '作成した';

  @override
  String get sharedArchiveShare => '共有する';

  @override
  String get sharedArchiveEmpty => '作成した共有ファイルはまだありません';

  @override
  String coinAmount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringオパール';
  }

  @override
  String creatorMissionGenericRepost(int count) {
    return '投稿した作品がおすすめ数$count件を達成する';
  }

  @override
  String creatorMissionGenericBookmark(int count) {
    return '投稿した作品がブックマーク数$count件達成する';
  }

  @override
  String creatorMissionNamedRepost(String title, int count) {
    return '$titleがおすすめ数$count件を達成する';
  }

  @override
  String creatorMissionNamedBookmark(String title, int count) {
    return '$titleがブックマーク数$count件達成する';
  }

  @override
  String creatorMissionNamedPublished(String title) {
    return '$titleを投稿する';
  }

  @override
  String creatorMissionWorksGoal(int works, int count) {
    return '$works作品でブックマーク数を各$count件達成する';
  }

  @override
  String creatorMissionWorksPublished(int works) {
    return '$works作品を投稿する';
  }

  @override
  String creatorMissionActivityPublished(String title) {
    return '$titleを投稿しました';
  }

  @override
  String creatorMissionActivityFollowers(int count) {
    return 'フォロワーが$count人になりました';
  }

  @override
  String creatorMissionActivityWorkReposts(String title, int count) {
    return '$titleがおすすめ数$count件を達成しました';
  }

  @override
  String creatorMissionActivityWorkBookmarks(String title, int count) {
    return '$titleがブックマーク数$count件を達成しました';
  }

  @override
  String creatorMissionActivityWorksBookmarks(int works, int count) {
    return 'あなたが投稿した$works作品で各$count件のブックマークを達成しました';
  }

  @override
  String creatorMissionActivityWorksPublished(int works) {
    return 'あなたが$works作品を投稿しました';
  }

  @override
  String creatorMissionDetailsRepostProgress(int progress, int goal) {
    return '現在のおすすめ数：$progress件（必要：$goal件）';
  }

  @override
  String creatorMissionDetailsWorkProgress(int progress, int goal) {
    return '現在のブックマーク数：$progress件（必要：$goal件）';
  }

  @override
  String creatorMissionDetailsWorksProgress(int progress, int goal) {
    return '条件を満たす作品：$progress作品（必要：$goal作品）';
  }

  @override
  String creatorMissionDetailsFollowersProgress(int progress, int goal) {
    return '現在のフォロワー：$progress人（必要：$goal人）';
  }

  @override
  String creatorMissionTime(int hours) {
    return '検証済みの制作時間 累計$hours時間';
  }

  @override
  String creatorMissionFollowers(int count) {
    return 'フォロワー$count人';
  }

  @override
  String creatorMissionRank(int rank) {
    return 'ブックマークランキング$rank位以内';
  }

  @override
  String creatorMissionLocalTime(int hours) {
    return 'この端末の制作時間（参考）: $hours時間';
  }

  @override
  String creatorMissionCandidateMinutes(int minutes) {
    return 'サーバーに届いた制作時間の候補: $minutes分（報酬審査前）';
  }

  @override
  String get creatorMissionClaimAll => 'まとめて受け取る';

  @override
  String creatorMissionClaimAllResult(int received, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: ' / $failed件は受取できませんでした',
      zero: '',
    );
    return 'まとめて受取：$received件完了$_temp0';
  }

  @override
  String get creatorMissionClaimAllLoadFailed => '受取状況を読み込めませんでした。再度お試しください。';

  @override
  String get creatorMissionRankOne => 'ブックマークランキング1位';

  @override
  String get creatorMissionDetailsRepostRule =>
      'NIARIMで公開中の自分の作品が対象です。おすすめ数は作品ごとに集計します。';

  @override
  String get creatorMissionDetailsBookmarkRule =>
      '【作品のブックマーク数】自分がNIARIMで公開中の作品について、NIARIM内で付けられたブックマーク数が目標以上であることが条件です。作品ごとに判定します。公開を取り消した作品や削除された作品は対象外です。';

  @override
  String get creatorMissionDetailsWorksRule =>
      '【複数作品の条件】NIARIMで公開中の自分の作品のうち、それぞれが指定のブックマーク数以上を獲得している作品が、指定作品数以上必要です。ブックマーク0件の条件は公開作品数のみで判定します。サーバーで対象作品を再確認します。';

  @override
  String get creatorMissionDetailsFollowerRule =>
      '【フォロワーの条件】NIARIMアカウントの現在のフォロワー数が目標以上必要です。端末から申告した人数ではなく、サーバーの記録を使用します。';

  @override
  String get creatorMissionDetailsTimeRule =>
      '【制作時間の条件】制作時間は端末で計った記録のため、オパールの報酬の対象ではありません。画面に表示される制作時間は目安です。';

  @override
  String get creatorMissionDetailsClaimRule =>
      '【受取方法】「受け取る」を押すとサーバーが達成条件を確認し、満たしていればすぐに報酬を付与します。報酬は同じミッションにつきアカウントまたは作品ごとに1回限りです。';

  @override
  String get creatorMissionRankSelectWork => '作品を選択すると現在の達成状況を確認できます';

  @override
  String creatorMissionNamedRank(String title, int rank) {
    String _temp0 = intl.Intl.pluralLogic(
      rank,
      locale: localeName,
      other: '$titleがブックマークランキング$rank位以内に入る',
      one: '$titleがブックマークランキング1位になる',
    );
    return '$_temp0';
  }

  @override
  String creatorMissionRankWindowDaily(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateStringのデイリーランキング';
  }

  @override
  String creatorMissionRankWindowWeekly(DateTime start, DateTime end) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(localeName);
    final String startString = startDateFormat.format(start);
    final intl.DateFormat endDateFormat = intl.DateFormat.yMMMd(localeName);
    final String endString = endDateFormat.format(end);

    return '$startString〜$endStringの週間ランキング';
  }

  @override
  String creatorMissionRankWindowMonthly(DateTime month) {
    final intl.DateFormat monthDateFormat = intl.DateFormat.yMMMM(localeName);
    final String monthString = monthDateFormat.format(month);

    return '$monthStringの月間ランキング';
  }

  @override
  String creatorMissionRankWindowYearly(DateTime year) {
    final intl.DateFormat yearDateFormat = intl.DateFormat.y(localeName);
    final String yearString = yearDateFormat.format(year);

    return '$yearStringの年間ランキング';
  }

  @override
  String creatorMissionRankAchievedIn(String window, int place, int bookmarks) {
    return '達成した順位：$windowで$place位（期間中のブックマーク$bookmarks件）';
  }

  @override
  String creatorMissionRankBestIn(String window, int place, int bookmarks) {
    return 'これまでの最高順位：$windowで$place位（期間中のブックマーク$bookmarks件）';
  }

  @override
  String creatorMissionRankAchievedShort(String period, int place) {
    return '$periodランキング$place位で達成';
  }

  @override
  String creatorMissionRankBestShort(String period, int place) {
    return '最高順位：$periodランキング$place位';
  }

  @override
  String get creatorMissionRankNotPlaced => '終わった期間のランキングではまだ条件を満たしていません。';

  @override
  String get creatorMissionRankNotInRankings =>
      'この作品は今ランキングに表示されていません。ランキングに表示されるのは、作品広場で公開中の作品です。表示されていない間は順位に数えられず、報酬も受け取れません。';

  @override
  String creatorMissionRankRule(int rank, int bookmarks) {
    String _temp0 = intl.Intl.pluralLogic(
      rank,
      locale: localeName,
      other: '$rank位以内に入り',
      one: '1位になり',
    );
    return '【達成条件】日本時間で区切ったデイリー・週間・月間・年間のブックマークランキングのどれかで、期間が終わった時点の順位が$_temp0、その期間に付いたブックマークが$bookmarks件以上あれば達成です。順位はランキングのページと同じ並びで決まります。横画面と縦画面の作品は別々に数え、ブックマークの数が同じ作品は同じ順位になります。順位は、期間が終わって10分ほどたつと確定します。';
  }

  @override
  String get creatorMissionRankClaimRule =>
      '【受取方法】作品がランキングに表示されている間に「受け取る」を押すと、サーバーが達成を確認し、すぐに報酬を付与します。同じ作品の同じ順位の報酬は1回だけ受け取れます。';

  @override
  String get creatorMissionRankNotShownButton => 'ランキングに出ていません';

  @override
  String get creatorMissionEditTimeUnverified =>
      '制作時間は端末で計った記録のため、オパールの報酬の対象ではありません。計った時間は目安です。';

  @override
  String creatorMissionVerifiedMinutes(int minutes) {
    return 'サーバー時刻で検証した制作時間: $minutes分';
  }

  @override
  String loginBonusDays(int days) {
    return '累計$days日';
  }

  @override
  String loginBonusDailyCoins(int coins) {
    return '$coinsオパール';
  }

  @override
  String loginBonusMilestone(int days) {
    return '累計$days日達成';
  }

  @override
  String loginBonusActivityMilestone(int days) {
    return '累計ログイン$days日を達成しました';
  }

  @override
  String rewardUnlockRewardQuotaRemaining(int count) {
    return '本日のオパール獲得：残り$count回（UTC）';
  }

  @override
  String get rewardUnlockFixedPrice => '確定価格（サーバーに接続すると交換できます）';

  @override
  String get missionClaimFailed => '受取に失敗しました';

  @override
  String get missionClaimUnconfirmed => '受取を確認できませんでした';

  @override
  String get missionClaimed => '受取済み';

  @override
  String get missionComingSoon => '一時停止中';

  @override
  String get missionClaim => '受け取る';

  @override
  String get missionNotYet => '未達成';

  @override
  String get missionPeriodDaily => 'デイリー';

  @override
  String get missionPeriodWeekly => 'ウィークリー';

  @override
  String get missionPeriodMonthly => 'マンスリー';

  @override
  String get missionRefresh => '更新';

  @override
  String get missionPayoutPending => 'オパールの受け取りを一時的に停止しています。';

  @override
  String get recurringMissionsPayoutPending => 'オパールの受け取りを一時的に停止しています。';

  @override
  String missionDurationHours(int count) {
    return '$count時間';
  }

  @override
  String missionDurationMinutes(int count) {
    return '$count分';
  }

  @override
  String get plazaMissionsTitle => '作品広場の滞在ミッション';

  @override
  String get plazaMissionsNote => '再生・操作は不要。作品広場を開いている時間を日本時間で集計します。';

  @override
  String get plazaMissionsUnavailable => '作品広場ミッションを読み込めません';

  @override
  String plazaMissionGoal(String duration) {
    return '作品広場を合計$duration開く';
  }

  @override
  String get recurringMissionsTitle => 'ウィークリー・マンスリーミッション';

  @override
  String get recurringMissionsNote => '日本時間で集計（週は月曜日開始）';

  @override
  String get recurringMissionsUnavailable => '期間ミッションを取得できませんでした';

  @override
  String recurringMissionProgress(int days, int goal) {
    return '$days / $goal日';
  }

  @override
  String get missionDetailsTooltip => '達成条件を確認';

  @override
  String get missionDetailsTitle => '達成条件';

  @override
  String get missionDetailsClaimedThisPeriod => 'この期間の報酬は受取済みです。';

  @override
  String get missionDetailsGoalCompleted => '条件達成済みです。';

  @override
  String get missionDetailsGoalNotCompleted => 'まだ達成条件を満たしていません。';

  @override
  String get missionDetailsPayoutUnavailable => 'オパールの受け取りを一時的に停止しています。';

  @override
  String plazaMissionDetailsConditions(String period, String duration) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'デイリー',
      'week': 'ウィークリー',
      'other': 'マンスリー',
    });
    return '【達成条件】$_temp0の期間中、NIARIMの作品広場を開いている時間の合計が$duration以上になると達成です。動画を再生したり、画面を操作したりする必要はありません。';
  }

  @override
  String get plazaMissionDetailsMeasurement =>
      '計測はサーバー時刻に基づく定期通信で行います。端末が申告した秒数は使用しません。通信が長く途切れた時間やページを閉じていた時間は加算されません。';

  @override
  String get plazaMissionDetailsPeriods =>
      '期間は日本時間で区切り、1日は午前0時に、週は月曜日に、月は1日に切り替わります。';

  @override
  String plazaMissionDetailsProgress(String progress, String goal) {
    return '現在の閲覧時間：$progress / $goal';
  }

  @override
  String plazaMissionDetailsClaim(int coins) {
    return '【受取】条件を満たすと$coinsオパールを受け取れます。各ミッションの受取は同じ期間中に1回限りです。次の期間には再度挑戦できます。前の期間の報酬は期間終了後に受け取れません。';
  }

  @override
  String recurringMissionGoalWeek(int days) {
    return '週に$days日ログイン';
  }

  @override
  String recurringMissionGoalMonth(int days) {
    return '月に$days日ログイン';
  }

  @override
  String recurringMissionDetailsConditionsWeek(int days) {
    return '【達成条件】日本時間の同じ週（月曜日から日曜日）内に、異なる日付で$days日以上ログインしてください。連続ログインは必要ありません。1日に複数回ログインしても1日として数えます。ログイン日数はサーバーで確認します。';
  }

  @override
  String recurringMissionDetailsConditionsMonth(int days) {
    return '【達成条件】日本時間の同じ月（1日から末日）内に、異なる日付で$days日以上ログインしてください。連続ログインは必要ありません。1日に複数回ログインしても1日として数えます。ログイン日数はサーバーで確認します。';
  }

  @override
  String recurringMissionDetailsProgress(int progress, int goal) {
    return '現在の達成日数：$progress / $goal日';
  }

  @override
  String recurringMissionDetailsClaim(int coins) {
    return '【受取】条件を満たすと$coinsオパールを受け取れます。同じ期間の同じ段階は1回限りです。新しい週・月には進捗がリセットされ、再度達成できます。期間終了後は前の期間の報酬を受け取れません。';
  }

  @override
  String get missionCompletedTitle => 'ミッション達成';

  @override
  String missionCompletedListItem(String title) {
    return '・$title';
  }

  @override
  String get missionCompletedBody => 'ミッションページで報酬を受け取れます。';

  @override
  String get missionCompletedGoToMissions => 'ミッションページへ';

  @override
  String plazaMissionCompletedItem(String period, String goal) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'デイリー',
      'week': 'ウィークリー',
      'other': 'マンスリー',
    });
    return '$_temp0：$goal';
  }

  @override
  String missionLoginWeek(int days) {
    return '週$days日ログイン';
  }

  @override
  String missionLoginMonth(int days) {
    return '月$days日ログイン';
  }

  @override
  String missionLoginTotal(int days) {
    return '累計$days日ログイン';
  }

  @override
  String communityWorkMetadataCopyTooLong(int max) {
    return 'コピー先の上限（$max文字）を超えるためコピーできません';
  }

  @override
  String rewardDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count時間',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count日間',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count週間',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countか月',
    );
    return '$_temp0';
  }

  @override
  String get rewardUnlockReviewButton => '重複・有効期限を確認';

  @override
  String get rewardUnlockReviewTitle => '特典の重複・有効期限の確認';

  @override
  String rewardUnlockRedeemExtendNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '現在プレミアム特典を利用中です。交換すると有効期限が$expiryStringまで延長される見込みです。よろしいですか？';
  }

  @override
  String rewardUnlockRedeemExpiryNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '交換後の有効期限（参考）：$expiryString';
  }

  @override
  String rewardUnlockReviewPlayPremiumUntil(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '現在プレミアム会員を利用中です（$expiryStringまで）。';
  }

  @override
  String get rewardUnlockReviewPlayPremiumUnknown =>
      '現在プレミアム会員を利用中です。契約終了日時は確認できていません。';

  @override
  String rewardUnlockReviewCoinPremiumUntil(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '現在プレミアム特典を利用中です（$expiryStringまで）。';
  }

  @override
  String rewardUnlockReviewFullIncludes(String bundle) {
    return '「$bundle」はほかの単品特典を含みます。利用中の単品特典は「$bundle」の間は進まず、その後に残りの期間が続きます。';
  }

  @override
  String rewardUnlockReviewAdsOverlap(String bundle) {
    return '「$bundle」は場所ごとの広告非表示を含みます。利用中の場所ごとの広告非表示は「$bundle」の間は進まず、その後に残りの期間が続きます。';
  }

  @override
  String rewardUnlockReviewItem(String benefit, DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit：参考の延長後期限 $expiryString';
  }

  @override
  String rewardUnlockReviewSelectionTogether(String bundle) {
    return '「$bundle」に含まれる特典は一緒に選んで交換できません。';
  }

  @override
  String rewardUnlockReviewItemStartsAfter(
    String benefit,
    DateTime start,
    DateTime expiry,
  ) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String startString = startDateFormat.format(start);
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit：$startStringから$expiryStringまで（利用中の特典が終わった後に始まります）';
  }

  @override
  String rewardUnlockReviewItemMoved(
    String benefit,
    DateTime before,
    DateTime after,
  ) {
    final intl.DateFormat beforeDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String beforeString = beforeDateFormat.format(before);
    final intl.DateFormat afterDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String afterString = afterDateFormat.format(after);

    return '$benefit：今の期限 $beforeString → $afterString';
  }

  @override
  String get rewardUnlockReviewIncludedInPlay =>
      'Google Playのプレミアムに含まれているため、加入中は交換できません。';

  @override
  String rewardUnlockRedeemedUntil(String benefit, DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit：$expiryStringまで使えます';
  }

  @override
  String rewardUnlockRedeemedStartsAt(
    String benefit,
    DateTime start,
    DateTime expiry,
  ) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String startString = startDateFormat.format(start);
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit：$startStringから$expiryStringまで使えます';
  }

  @override
  String rewardNavigationMembershipPeriod(DateTime start, DateTime expiry) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String startString = startDateFormat.format(start);
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$startStringから$expiryStringまで';
  }

  @override
  String rewardNavigationMembershipWaiting(DateTime start, DateTime expiry) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String startString = startDateFormat.format(start);
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$startStringから$expiryStringまで（利用中の特典が終わった後に始まります）';
  }

  @override
  String get rewardNavigationMembershipPausedByPlay =>
      'Google Playのプレミアムの間は、オパールの特典は進まず、終わった後に残りの期間が続きます。';

  @override
  String premiumEndsDateLabel(String date) {
    return '利用期限: $date（自動更新は停止しています）';
  }

  @override
  String premiumCoinPremiumPausesNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'オパールで交換したプレミアムが$expiryStringまで有効です。Google Playのプレミアムに加入すると、加入中はオパールのプレミアムが進まず、終わった後に残りの期間が続きます。';
  }

  @override
  String rewardUnlockReviewFixedTotal(String coins) {
    return '確定単価による合計：$coins。交換の直前に、サーバーが正式な見積もりと有効期限を確かめます。';
  }

  @override
  String get rewardUnlockRestoreLast => '前回の組み合わせを復元';

  @override
  String get rewardUnlockRestorePartial => '前回の組み合わせのうち、今は交換できない特典を除いて復元しました。';

  @override
  String get homeTrashKindCreatedProject => '作成したプロジェクト';

  @override
  String get homeTrashKindReceivedShare => '受け取った共有ファイル';

  @override
  String get homeTrashKindCreatedShare => '自分が作成した共有ファイル';

  @override
  String get homeTrashKindExportedWork => '書き出した作品';

  @override
  String get homeSharedReceivedFilter => '受け取ったもの';

  @override
  String get homeSharedCreatedFilter => '自分が作成したもの';

  @override
  String get homePasteRestrictionTitle => 'ここには貼り付けられません';

  @override
  String get homePasteCrossFormatBody =>
      '形式の違うタブ・区分へは貼り付けられません。作品・ファイルは元のタブ・区分に貼り付けてください。中にファイルの無いフォルダだけは、別の場所にも貼り付けられます。';

  @override
  String get homePasteOutgoingNoFolders =>
      '「共有」の「自分が作成したもの」にはファイルしか置けないため、フォルダは貼り付けられません。';

  @override
  String get homePasteNestedFolders =>
      'このフォルダには子フォルダがあります。貼り付け先はフォルダの入れ子に対応していないため、中の構造を失わないよう貼り付けを中止しました。';

  @override
  String get homePasteFolderUnreadable =>
      'フォルダの中身を確認できませんでした。データを守るため、貼り付けを中止しました。';

  @override
  String get homePasteFolderNotTrashable => 'この種類のフォルダはゴミ箱に入れられません。';

  @override
  String get homePasteToTrashQuestion => '以下の作品・フォルダをゴミ箱へ移動しますか？';

  @override
  String homeTrashAutoDeleteNotice(int days) {
    return '※ゴミ箱に移動されたファイルは$days日後に完全削除されます。';
  }

  @override
  String get homeTrashAutoDeleteOffNotice => '※ゴミ箱の自動削除はオフです。手動で削除するまで保存されます。';

  @override
  String get homeRestoreFromTrashTitle => 'ゴミ箱から復元';

  @override
  String commonBulletItem(String item) {
    return '・$item';
  }

  @override
  String get commonListSeparator => '、';

  @override
  String get commonNameListSeparator => '・';

  @override
  String get commonMetaSeparator => ' ・ ';

  @override
  String get homeFolderMenuTooltip => 'フォルダのメニュー';

  @override
  String homeClipboardCutStatus(int count) {
    return '$count件を切り取り中';
  }

  @override
  String homeClipboardCopiedStatus(int count) {
    return '$count件をコピー中';
  }

  @override
  String get homeTrashPasteElsewhere => '元のタブを開き、「貼り付け」を押すと復元できます。';

  @override
  String get homePasteRestoreOriginalQuestion => '以下の項目を元の場所に復元しますか？';

  @override
  String get homePasteRestoredOriginalCollection => 'ゴミ箱から元の一覧に復元しました。';

  @override
  String get homeClipboardClear => 'クリア';

  @override
  String homeExportedWorkMetadata(DateTime date, String size) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '$dateString ・ $size';
  }

  @override
  String homeWorkFolderContents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '作品$count件',
      zero: '中身なし',
    );
    return '$_temp0';
  }

  @override
  String get thumbnailChangeAction => 'サムネイル変更';

  @override
  String get thumbnailDefaultLatestWork => 'デフォルト（最新の作品）';

  @override
  String get thumbnailHide => 'サムネイル表示しない';

  @override
  String get thumbnailChooseWork => 'サムネイルにする作品を選ぶ';

  @override
  String get thumbnailChooseDeviceImage => '端末から画像を読み込む';

  @override
  String get thumbnailChooseWorkInFolder => 'フォルダ内の作品から選択';

  @override
  String get thumbnailFolderNoWorks => 'このフォルダに作品はありません';

  @override
  String get thumbnailPickImage => '画像を選択';

  @override
  String get thumbnailImageLoadFailed => '画像を読み込めませんでした';

  @override
  String get thumbnailPreviewFailed => 'プレビューを表示できませんでした';

  @override
  String get thumbnailSaveFailed => 'サムネイルを保存できませんでした';

  @override
  String get thumbnailVideoInfoFailed => '動画情報を読み取れませんでした';

  @override
  String thumbnailCurrentFrame(int current, int total) {
    return '現在のフレーム: $current / $total';
  }

  @override
  String get thumbnailStillImageOneFrame => '静止画像は1フレームとして扱います。';

  @override
  String get thumbnailLastSavedFrame => '最後に保存したフレーム';

  @override
  String get thumbnailSelectFrame => 'フレームを指定する';

  @override
  String get commonApply => '適用';

  @override
  String get commonShare => '共有';

  @override
  String get shareCardExportMenu => '共有カードを書き出す';

  @override
  String get shareCardCreatedTitle => '共有カードを作成しました';

  @override
  String get shareCardKeepOriginalNote => '元のPNGファイルをそのまま保存・共有してください。';

  @override
  String get shareCardSaveToDevice => '端末に保存';

  @override
  String get shareCardSaveDialogTitle => '共有カードの保存先';

  @override
  String get shareCardSavedSnackbar => '共有カードを保存しました';

  @override
  String shareCardSaveFailedSnackbar(String error) {
    return '共有カードを保存できませんでした: $error';
  }

  @override
  String shareCardImportConfirmTitle(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': 'ブラシを読み込みますか？',
      'tone': 'トーンを読み込みますか？',
      'other': 'スタンプを読み込みますか？',
    });
    return '$_temp0';
  }

  @override
  String shareCardAddedSnackbar(String kind, String name) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': 'ブラシ「$name」を追加しました',
      'tone': 'トーン「$name」を追加しました',
      'other': 'スタンプ「$name」を追加しました',
    });
    return '$_temp0';
  }

  @override
  String shareCardWrongKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': 'これはブラシの共有カードです。ブラシの一覧から読み込んでください。',
      'tone': 'これはトーンの共有カードです。トーンの一覧から読み込んでください。',
      'stamp': 'これはスタンプの共有カードです。スタンプの一覧から読み込んでください。',
      'other': 'これはこの一覧で読み込める共有カードではありません。カードに書かれた種類の一覧から読み込んでください。',
    });
    return '$_temp0';
  }

  @override
  String shareCardImportFailedSnackbar(String error) {
    return '共有カードを読み込めませんでした: $error';
  }

  @override
  String get shareCardSampleHeading => '素材の見本・使用画像';

  @override
  String shareCardSourceImageCount(int count) {
    return '元画像 $count枚';
  }

  @override
  String shareCardSourceImageCountFirst(int count, int shown) {
    return '元画像 $count枚（先頭$shown枚を表示）';
  }

  @override
  String get shareCardBuiltInPattern => '内蔵パターン / 設定で生成';

  @override
  String get shareCardNoSourceImages => '外部の使用画像はありません';

  @override
  String get shareCardCompleteTitle => '共有カード';

  @override
  String shareCardRestoreHint(String button) {
    return 'この画像をNIARIMの「$button」から選ぶと、設定と使用画像を復元できます。';
  }

  @override
  String get shareCardQrNote => 'QRはカードの識別用です';

  @override
  String get shareCardQrCannotRestore => '単独のQRでは素材を復元できません';

  @override
  String get communityUnfollowAction => 'フォロー解除';

  @override
  String get communityUnfollowedLabel => 'フォロー解除済み';

  @override
  String get communityFollowersTitle => 'フォロワー';

  @override
  String get communityFollowersEmpty => 'フォロワーはまだいません';

  @override
  String get communityFollowersLoadMore => 'さらに表示';

  @override
  String get communityFollowingListEmpty => 'フォロー中のユーザーはいません';

  @override
  String get communityRecentlyUnfollowedHeader => '最近フォローを解除したユーザー';

  @override
  String communityMyWorksStatusScheduled(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '予約公開中 • $dateString';
  }

  @override
  String communityMyWorksStatusScheduledHidden(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '予約公開中 • $dateString • 作品広場は非公開';
  }

  @override
  String get communityMyWorksStatusSchedulePassed =>
      '公開予定日時経過 • YouTubeの公開処理を確認中';

  @override
  String get communityWorkDetailYoutubeOpenFailed => 'YouTubeの動画を開けませんでした';

  @override
  String get communityPlayerNotLinked => 'YouTube動画が連携されていません';

  @override
  String get communityPlayerPlaybackFailed => 'YouTube動画を再生できませんでした';

  @override
  String get communityPlayerRuntimeMissing => '再生に必要な部品（WebView2ランタイム）が入っていません';

  @override
  String get communityPlayerRuntimeInstall => 'インストールして再生';

  @override
  String get communityPlayerRuntimeInstalling => 'インストールしています…';

  @override
  String get communityPlayerRuntimeInstallFailed =>
      'インストールできませんでした。もう一度お試しください';

  @override
  String communityPlayerTooSmall(int size) {
    return '動画を再生するには、縦横${size}px以上の表示の場所が必要です';
  }

  @override
  String get communityPlaybackDeletedTitle => '動画は削除済みです';

  @override
  String get communityPlaybackDeletedBody => 'この動画は削除されているため再生できません。';

  @override
  String get communityPlaybackPrivateTitle => 'この動画は非公開です';

  @override
  String get communityPlaybackPrivateBody => '投稿者の公開設定により再生できません。';

  @override
  String get communityPlaybackUnavailableTitle => 'この動画を利用できません';

  @override
  String get communityPlaybackUnavailableBody => '削除・非公開・ブロックのいずれかが原因です。';

  @override
  String get communityPlaybackUnknownTitle => '再生状態を確認できません';

  @override
  String get communityPlaybackUnknownBody => '通信や動画サービスの問題により確認できませんでした。';

  @override
  String get communityPlaybackCheckingTitle => '動画の状態を確認中';

  @override
  String get communityPlaybackCheckingBody => '再生できるか確認しています。';

  @override
  String get communityPlaybackRecheck => '再確認';

  @override
  String get communityPlaybackLocalVideoMissingTitle => '端末内の元の動画がありません';

  @override
  String get communityPlaybackLocalVideoMissingBody =>
      'この作品はYouTubeでは再生できず、投稿したときの動画もこの端末に残っていないため、ここでは再生できません。';

  @override
  String get communityPostThumbnailHeading => 'サムネイル';

  @override
  String get communityPostThumbnailUnreadable => '画像を読み込めません。画像を選び直してください。';

  @override
  String get communityPostThumbnailApplied => 'YouTubeへサムネイルを設定済み';

  @override
  String get communityPostThumbnailAutoHint => '未指定の場合はYouTubeの自動サムネイルを使用します。';

  @override
  String get communityPostThumbnailPickImage => '画像を指定';

  @override
  String get communityPostThumbnailPickFrame => '動画のフレームを指定';

  @override
  String get communityPostThumbnailUseAuto => '自動サムネイルに戻す';

  @override
  String get communityPostThumbnailWrongFormat => 'PNGまたはJPEGの画像を指定してください';

  @override
  String communityPostThumbnailTooLarge(int mb) {
    return 'サムネイル画像は${mb}MB以内にしてください';
  }

  @override
  String get communityPostThumbnailPickFailed => '画像を選択できませんでした。別の画像を選んでください。';

  @override
  String get communityPostFramePickerTitle => 'サムネイルにするフレームを選択';

  @override
  String get communityPostFramePickerTimeLabel => '位置';

  @override
  String communityPostFramePickerPosition(String current, String total) {
    return '$current / $total 秒';
  }

  @override
  String get communityPostFramePickerUse => 'このフレームを使う';

  @override
  String get communityPostVideoLengthUnavailable =>
      'この動画を読み込めません。ファイルが壊れている可能性があるので、作品をもう一度書き出してから選んでください。';

  @override
  String get communityPostFrameUnavailable => '動画のフレームを取得できません';

  @override
  String get communityPostFrameUnsupported =>
      'この環境では動画のフレームを取り出せません。画像を選択してください。';

  @override
  String get communityPostFrameFailed =>
      'フレームを取得できませんでした。別のフレームを選ぶか、もう一度お試しください。';

  @override
  String communityPostScheduleTooSoon(int minutes) {
    return '現在時刻から$minutes分以上先の日時を指定してください';
  }

  @override
  String get communityPostVisibilityPrivateTitle => '非公開';

  @override
  String get communityPostVisibilityPrivateHelp => 'YouTubeにも作品広場にも一般公開されません。';

  @override
  String get communityPostVisibilityScheduledTitle => '日時を指定して予約公開';

  @override
  String get communityPostVisibilityScheduledHelp =>
      '指定日時まではYouTubeで非公開。公開後に作品広場にも反映します。';

  @override
  String get communityPostScheduleUnset => '公開日時が未設定です';

  @override
  String communityPostScheduleAt(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '公開予定: $dateString';
  }

  @override
  String get communityPostScheduleChoose => '予約日時を選択';

  @override
  String get communityPostScheduleChange => '予約日時を変更';

  @override
  String get fontDownloadNetworkError => 'ネットワークに接続できません。';

  @override
  String get fontDownloadUnavailable => 'このフォントは読み込めません。';

  @override
  String get fontDownloadCorrupted => 'フォントが破損しています。';

  @override
  String get fontCategorySansSerif => 'ゴシック';

  @override
  String get fontCategorySerif => '明朝・セリフ';

  @override
  String get fontCategoryDisplay => '装飾';

  @override
  String get fontCategoryHandwriting => '手書き風';

  @override
  String get fontCategoryMonospace => '等幅';

  @override
  String fontCatalogEntrySubtitle(String category, String license) {
    return '$category ・ $license';
  }

  @override
  String fontCatalogEntrySubtitleWithSize(
    String category,
    String license,
    String size,
  ) {
    return '$category ・ $license ・ $size';
  }

  @override
  String get brushSettingsPaperGrain => '紙目・粒子';

  @override
  String get brushSettingsBristleStreaks => '毛のすじ';

  @override
  String get brushSettingsDryBrush => 'かすれ';

  @override
  String get colorPickerCurrentColorLabel => '現在の色';

  @override
  String get helpShortcutSettingsDesc =>
      'キーボードや左手デバイスのキーに、ツール（ブラシ・太さまで指定可）や、取り消し・やり直し・再生・コマ送り・全選択・コピー・切り取り・貼り付けなどの操作を割り当てる画面です。キャンバスとタイムラインの両方で使えます。すでにほかの操作に使っているキーの組み合わせを割り当てようとすると、置き換えてよいか確認します。';

  @override
  String get themePreviewCardTitle => '画面プレビュー';

  @override
  String get themePreviewCardSubtitle => 'プロジェクト一覧の見本';

  @override
  String themePreviewCardViewAll(int count) {
    return 'タップして全$count画面を見る';
  }

  @override
  String themePreviewCardViewAllClick(int count) {
    return 'クリックして全$count画面を見る';
  }

  @override
  String get themePreviewCloseTooltip => 'プレビューを閉じる';

  @override
  String get themePreviewSampleCaption => '配色見本';

  @override
  String get themePreviewPreviousScreen => '前の画面';

  @override
  String get themePreviewNextScreen => '次の画面';

  @override
  String get themePreviewHideControls => '操作バーを隠す';

  @override
  String get themePreviewShowControls => '操作バーを表示';

  @override
  String get themePreviewThumbnailSemantics => '現在のテーマで描画したプロジェクト一覧の縮小見本';

  @override
  String get themePreviewScreenSplash => '起動画面';

  @override
  String get themePreviewScreenProjects => 'プロジェクト一覧';

  @override
  String get themePreviewScreenProjectDetail => 'プロジェクト詳細';

  @override
  String get themePreviewScreenCanvas => 'キャンバスモード';

  @override
  String get themePreviewScreenTimeline => 'タイムラインモード';

  @override
  String get themePreviewScreenExport => '作品書き出し';

  @override
  String get themePreviewScreenSaves => 'セーブ管理';

  @override
  String get themePreviewScreenWorkDetail => '作品広場・作品詳細';

  @override
  String get themePreviewScreenPost => '作品広場・投稿';

  @override
  String get themePreviewScreenAuthor => '投稿者の作品';

  @override
  String get themePreviewScreenNotifications => '通知';

  @override
  String get themePreviewSampleProjectName => 'はじめてのアニメ';

  @override
  String get themePreviewSampleWorkTitle1 => '雨上がりの約束';

  @override
  String get themePreviewSampleWorkTitle2 => '夜明けの冒険';

  @override
  String get themePreviewSampleWorkTitle3 => '最後のメロディ';

  @override
  String get themePreviewSampleArtist => 'サンプル作者';

  @override
  String get themePreviewSampleStudio => 'あさかぜ工房';

  @override
  String get themePreviewSampleDescriptionLabel => '説明';

  @override
  String get themePreviewSampleDescriptionHint => '説明を入力';

  @override
  String get workspaceToolbarSizeLabel => 'ツールの表示サイズ';

  @override
  String get pcLayoutAutoFoldTitle => 'ツールウィンドウの自動収納';

  @override
  String get pcLayoutAutoFoldHelp =>
      '高さを縮めても収まらないときだけ、最近使っていないウィンドウを一時収納します。操作中のものは維持し、空きが戻ると復元します。OFFでは列内スクロールのみ使用します。';

  @override
  String get pcLayoutResetWorkspace => 'ワークスペースを初期化';

  @override
  String get pcLayoutInstruction =>
      'プレビューのウィンドウ端をドラッグして幅・高さを変更し、左上のハンドルを長押しして移動・入れ替えできます。ピンチで拡大できます。';

  @override
  String get brushNibWidthRatio => 'ペン先の幅（高さ比）';

  @override
  String get brushFoldEndTaper => '折り返し線の先細り';

  @override
  String get timelineSelectionScenes => 'シーン';

  @override
  String get timelineSelectionClips => '素材クリップ';

  @override
  String get helpShowAllTopics => 'すべての項目を表示';

  @override
  String get transferExportFileFailed => '引き継ぎファイルを作成できませんでした。';

  @override
  String get transferImportFileFailed => '引き継ぎファイルを読み込めませんでした。';

  @override
  String get transferImportInterrupted => '読み込みを完了できませんでした。取り込み済みの項目は残っています。';

  @override
  String get transferImportStepSettings => '設定・テーマ・パレット';

  @override
  String get transferImportStepDeviceData => '端末の設定と登録項目';

  @override
  String get transferImportStepProjects => 'プロジェクト';

  @override
  String get transferImportCompletedSteps => '完了した処理';

  @override
  String get transferImportFailedStep => '中断した処理（一部反映された可能性があります）';

  @override
  String get transferImportPendingSteps => '開始していない処理';

  @override
  String get communityChannelRefreshRetry =>
      'YouTube情報を更新できませんでした。もう一度お試しください。';

  @override
  String get timelineAutofillBatchCancelled => '自動塗りを中止しました。';

  @override
  String timelineAutofillFailedFrames(int count) {
    return '自動塗りで$countコマの処理に失敗しました。';
  }

  @override
  String get timelineAutofillFileError => '一部のファイルデータにアクセスできませんでした。';

  @override
  String get timelineAutofillProcessingError => '描画データの処理中にエラーが発生しました。';

  @override
  String get timelineAutofillBatchFailed => '自動塗りの途中でエラーが発生しました。';

  @override
  String get pcBinEmpty => '素材はまだありません';

  @override
  String pcBinSceneFrames(int count) {
    return '$countフレーム';
  }

  @override
  String get pcInspectorHint => 'タイムラインの素材を選ぶと、ここで位置・大きさ・不透明度などを調整できます。';

  @override
  String get pcPaneInspector => '詳細';

  @override
  String get pcPaneProgram => 'プレビュー';

  @override
  String get pcTimelineZoomIn => 'タイムラインを拡大';

  @override
  String get pcTimelineZoomOut => 'タイムラインを縮小';

  @override
  String get communityTagLockedMessage => 'このタグはロックされています。編集できるのは投稿者本人です。';

  @override
  String get communityTagEditPrompt => 'このタグを編集しますか？';

  @override
  String get communityTagSearchAction => 'このタグで探す';

  @override
  String get communityTagDeleteConfirm => '本当にこのタグを削除しますか？';

  @override
  String get communityTagLockAction => 'ロック';

  @override
  String get communityTagUnlockAction => 'ロック解除';

  @override
  String get communityTagUnlockBeforeDelete =>
      'このタグを削除するには、投稿者がロックを解除する必要があります。';

  @override
  String get settingsSupportTitle => 'ヘルプ・お問い合わせ';

  @override
  String get settingsSupportEmailCopied => 'メールアドレスをコピーしました';

  @override
  String get settingsGroupGeneral => '全般';

  @override
  String get settingsGroupDrawing => '描く・操作';

  @override
  String get settingsGroupAppearance => '見た目・画面';

  @override
  String get settingsGroupDataSupport => 'データ・サポート';

  @override
  String get settingsSupportForm => 'お問い合わせフォームを開く';

  @override
  String get settingsSupportLinkFailed => 'お問い合わせフォームを開けませんでした。';

  @override
  String get settingsRateAppTitle => 'アプリを評価する';

  @override
  String get settingsRateAppSubtitle => 'ストアで評価・レビューを書く';

  @override
  String get settingsRateAppLinkFailed => 'ストアを開けませんでした。';

  @override
  String get canvasToolbarToggleTooltip => 'ツールバーを開閉';

  @override
  String get canvasFrameStripToggleTooltip => 'フレーム一覧を開閉';

  @override
  String get canvasFirstPanelsHint =>
      'ブラシは下のツールバーの「ブラシ設定」で、色は色の丸で選べます。ボタンが見えないときは、ツールバーを横にスクロールしてください。';

  @override
  String get canvasEdgeDoubleTapHint => '画面の端をダブルタップすると、前後のコマへ移動します';

  @override
  String get canvasFirstPanelsHintPc =>
      'ブラシと色のパネルを開いています。右上の「PCレイアウト設定」ボタンからパネルを開き閉じできます。';

  @override
  String get windowHeightRecommendation =>
      'ウィンドウの高さが 800px 未満のため、一部の画面が見切れる場合があります。ウィンドウを高くすることをおすすめします。';

  @override
  String get layerPanelToggleFolderTooltip => 'フォルダを開閉';

  @override
  String get layerPanelShowLayerTooltip => 'レイヤーを表示';

  @override
  String get layerPanelHideLayerTooltip => 'レイヤーを非表示';

  @override
  String get layerPanelMergeDownTooltip => '下のレイヤーと結合';

  @override
  String get timelineVideoTrackShowingFrames => '映像のコマを表示中（タップで音声の波形に切り替え）';

  @override
  String get timelineVideoTrackShowingWaveform => '音声の波形を表示中（タップで映像のコマに切り替え）';

  @override
  String get timelineVideoSoundFollowsSpeed => '音も同じ速度にする';

  @override
  String get timelineVideoSoundFollowsSpeedHint =>
      'オフにすると、音はクリップの始めから通常の速さで鳴り、映像の速度だけが変わります。';

  @override
  String get timelinePitchLabel => '音の高さ（半音）';

  @override
  String get timelinePitchHint =>
      '速度を変えても音の高さは変わりません。ここで高さだけを上げ下げできます。「速度に合わせる」を押すと、テープを速く回したときのように速度に合った高さになります。';

  @override
  String get timelinePitchMatchSpeed => '速度に合わせる';

  @override
  String get timelinePitchReset => '元の高さ';

  @override
  String get timelinePitchInputLabel => '半音で入力';

  @override
  String get timelinePitchInvalid => '-24〜+24の数を入力してください（小数も使えます）。';

  @override
  String get keyframeRetimeTitle => 'キーフレームの速度';

  @override
  String get keyframeRetimeHint =>
      '選んだ範囲のキーの間隔を、速度に合わせて変えます。値と補間はそのままで、範囲の外のキーは動きません。';

  @override
  String get keyframeRetimeFrom => '範囲の始めのキー';

  @override
  String get keyframeRetimeTo => '範囲の終わりのキー';

  @override
  String get keyframeRetimeClash =>
      'キーが同じフレームに重なる、範囲の後ろのキーを追い越す、またはシーンの外へ出るため、この速度にはできません。';

  @override
  String keyframeRetimePreview(String before, String after) {
    return 'キーの位置：$before → $after';
  }

  @override
  String get keyframePreviewGestureHint => 'プレビューをドラッグして移動。2本指で拡大・縮小、回転できます。';

  @override
  String get settingsAccountDeletionTitle => 'NIARIMアカウントを削除';

  @override
  String get accountDeletionConfirmTitle => 'アカウントを削除しますか？';

  @override
  String get accountDeletionConfirmBody =>
      'アカウントを削除すると、オパール・ミッション・プレミアムの契約など、このアカウントに残っているものが使えなくなります。この操作は元に戻せません。確認が終わると、公式サイトの手続きページを開きます。';

  @override
  String get accountDeletionConfirmButton => 'アカウントを削除する';

  @override
  String get settingsAccountDeletionSubtitle => '公式サイトで手続きする';

  @override
  String get settingsAccountDeletionLinkFailed => 'アカウント削除ページを開けませんでした。';

  @override
  String get settingsCommerceDisclosure => '特定商取引法に基づく表記';

  @override
  String get settingsCommerceDisclosureLinkFailed =>
      '特定商取引法に基づく表記のページを開けませんでした。';

  @override
  String get communitySampleReportUnavailable => '見本の作品や作者は通報できません。';

  @override
  String get communityReportAuthor => 'ユーザーを通報';

  @override
  String get communityReportReason =>
      '通報理由（運営のみ閲覧）。児童安全の懸念は先頭に [CSAE] を付けてください';

  @override
  String get communityReportSend => '通報を送信';

  @override
  String get communityReportSent => '運営に通報を送信しました';

  @override
  String get communityChildSafetyStandards => '子どもの安全基準を確認';

  @override
  String get communityModerationSaved => '変更を保存しました';

  @override
  String get communityModerationFailed => '操作を完了できませんでした。時間をおいてもう一度お試しください。';

  @override
  String get communityBlockAuthor => 'ブロックする';

  @override
  String get communityUnblockAuthor => 'ブロックを解除';

  @override
  String get communityBlockPrivacyNotice =>
      '作品広場にログインしている間、お互いの投稿が表示されなくなります。お互いのフォローも解除され、ブロックを解除してもフォローは元に戻りません。相手に通知は送られません。';

  @override
  String get communityBlockedUsers => 'ブロックしたユーザー';

  @override
  String get communityBlockedUsersEmpty => 'ブロックしたユーザーはいません';

  @override
  String get canvasViewActions => 'キャンバスの表示';

  @override
  String get canvasViewZoomIn => '拡大';

  @override
  String get canvasViewZoomOut => '縮小';

  @override
  String get canvasViewActualPixels => '等倍表示';

  @override
  String get canvasViewRotateLeft => '左に回転';

  @override
  String get canvasViewRotateRight => '右に回転';

  @override
  String get canvasViewResetRotation => '回転を戻す';

  @override
  String get canvasViewFlipHorizontal => '表示を左右反転';

  @override
  String get canvasViewFlipVertical => '表示を上下反転';

  @override
  String get projectDetailShowPlaybackControls => '再生メニューを表示';

  @override
  String get projectDetailHidePlaybackControls => '再生メニューを非表示';

  @override
  String get filterSaveSettings => 'この設定を保存する';

  @override
  String get filterLoadSettings => '保存済みの設定を適用する';

  @override
  String get filterSettingsName => '設定の名前';

  @override
  String get filterSettingsEmpty => 'このフィルターの保存済み設定はありません。';

  @override
  String get filterSettingsSaved => 'フィルター設定を保存しました';

  @override
  String get filterSettingsOverwriteTitle => '同じ名前の設定があります';

  @override
  String filterSettingsOverwriteBody(String name) {
    return '「$name」は既に保存されています。今の設定で上書きしますか？前に保存した内容は消えます。';
  }

  @override
  String get makingRecordProject => 'この作品のメイキングを記録';

  @override
  String get makingRecordProjectHint =>
      'OFFが初期設定です。ONにすると、描く・取り消す・やり直すたびに、変わった所だけを記録します。端末の容量を使います。';

  @override
  String get makingStartFrame => '開始フレーム';

  @override
  String get makingPlay => 'メイキング再生';

  @override
  String get makingTitle => 'メイキング';

  @override
  String get makingEmpty =>
      'この作品のメイキング記録はありません。新規作成時に記録をONにするか、作品詳細で記録を有効にしてから制作してください。';

  @override
  String get makingEmptyRecordingOn => '記録はオンです。キャンバスで描くと、ここにメイキングが記録されます。';

  @override
  String get makingLoadFailed => 'メイキングの記録を読み込めませんでした';

  @override
  String get makingStorageLimit =>
      'メイキングの保存上限（2GB）に達しました。これ以上の自動記録は停止しています。既存の記録は保持されています。';

  @override
  String get makingExportLength => '動画の長さ';

  @override
  String makingExportLengthOriginal(String duration) {
    return '元の長さ（$duration）';
  }

  @override
  String get makingExportSpeedOriginal => '等倍';

  @override
  String makingExportSpeedTimes(int times) {
    return '$times倍速';
  }

  @override
  String makingExportLengthWithSpeed(String duration, String speed) {
    return '$duration（約$speed倍速）';
  }

  @override
  String get makingFormatWebm => 'WebM';

  @override
  String get makingExportLabel => 'メイキングを書き出す';

  @override
  String get makingExportComplete => 'メイキング動画を書き出しました。';

  @override
  String get makingExportFailed => 'メイキング動画を書き出せませんでした。';

  @override
  String get makingDeleteHistory => 'メイキング履歴を削除';

  @override
  String get makingDeleteHistoryConfirm =>
      'この作品のメイキング画像と記録情報をすべて削除します。この操作は元に戻せません。';

  @override
  String get makingDeleteFailed => 'メイキング履歴を削除できませんでした。';

  @override
  String get makingHistoryDeleted => 'メイキング履歴を削除しました。';

  @override
  String makingFrameCounter(int current, int total) {
    return '記録 $current / $total';
  }

  @override
  String get makingSkipToFirst => '最初の記録へ';

  @override
  String get makingStepBack => '前の記録へ';

  @override
  String get makingStepForward => '次の記録へ';

  @override
  String get makingSkipToLast => '最後の記録へ';

  @override
  String get opalGiftPresentBox => 'プレゼントボックス';

  @override
  String opalGiftUnclaimedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '受け取っていないプレゼントが$count件あります',
    );
    return '$_temp0';
  }

  @override
  String get opalGiftPresentEmpty => '受け取れるプレゼントはありません';

  @override
  String get opalGiftPresentEmptyHint =>
      '運営からのプレゼントはここに届きます。受け取り期限を過ぎたプレゼントは表示されません。';

  @override
  String get opalGiftClaim => '受け取る';

  @override
  String get opalGiftClaimed => '受け取り済み';

  @override
  String opalGiftClaimUntil(DateTime deadline) {
    final intl.DateFormat deadlineDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String deadlineString = deadlineDateFormat.format(deadline);

    return '受け取り期限：$deadlineString';
  }

  @override
  String opalGiftReceived(String amount) {
    return '$amountを受け取りました';
  }

  @override
  String get opalGiftPresentExpired => 'このプレゼントは受け取り期限を過ぎました。';

  @override
  String get opalGiftPresentEnded => 'このプレゼントは受け取れなくなりました。';

  @override
  String get opalGiftLoadFailed => 'プレゼントを読み込めませんでした';

  @override
  String get opalGiftReload => 'もう一度読み込む';

  @override
  String get opalGiftClaimFailed => '受け取れませんでした。通信状態を確かめて、もう一度お試しください。';

  @override
  String get opalGiftSignInRequired => 'Googleアカウントのログインが切れました。ログインし直してください。';

  @override
  String get opalCouponEnter => 'クーポンコードを入力';

  @override
  String get opalCouponIntro => 'SNSなどで配られたクーポンコードを入力すると、オパールを受け取れます。';

  @override
  String get opalCouponOfferTitle => 'クーポンコードをお持ちの方へ';

  @override
  String get opalCouponOfferBody =>
      'クーポンコードを入力すると、オパールを受け取れます。あとから「オパール・特典」の画面でも入力できます。';

  @override
  String get opalCouponField => 'クーポンコード';

  @override
  String get opalCouponFieldHint => '例：ABCD-2345-EFGH';

  @override
  String get opalCouponFieldHelper => '大文字と小文字、空白、ハイフンは区別しません';

  @override
  String get opalCouponLater => 'あとで';

  @override
  String get opalCouponErrorFormat => 'コードは英数字4〜32文字です。入力を確かめてください。';

  @override
  String get opalCouponErrorNotFound => 'このクーポンコードは見つかりません。入力を確かめてください。';

  @override
  String get opalCouponErrorEnded => 'このクーポンの配布は終了しました。';

  @override
  String get opalCouponErrorExpired => 'このクーポンは有効期限が過ぎています。';

  @override
  String get opalCouponErrorNotYet => 'このクーポンはまだ使えません。配布が始まってから入力してください。';

  @override
  String get opalCouponErrorLimit => 'このクーポンは配布数の上限に達しました。';

  @override
  String get opalCouponErrorUsed => 'このクーポンはこのアカウントで使用済みです。';

  @override
  String get opalCouponErrorNewOnly => 'このクーポンは登録して間もないアカウントだけが使えます。';

  @override
  String get opalCouponErrorNotEligible => 'このアカウントではこのクーポンを使えません。';

  @override
  String get opalCouponErrorRateLimited =>
      '入力が続いたため、しばらく受け付けていません。1時間ほどおいてから入力してください。';

  @override
  String get rewardUnlockHistoryPresent => 'プレゼント';

  @override
  String get rewardUnlockHistoryCoupon => 'クーポン';

  @override
  String loginAdDoubleEarned(String amount) {
    return '$amountを獲得しました';
  }

  @override
  String loginAdDoubleOffer(String amount) {
    return '広告を見ると、通常の広告の2倍の$amountをさらに獲得できます';
  }

  @override
  String loginAdDoubleRemaining(int count) {
    return '報酬が2倍の広告は今日あと$count回見られます';
  }

  @override
  String get loginAdDoubleWatch => '広告を見る';

  @override
  String get loginAdDoubleCheckAgain => '再確認する';

  @override
  String get loginAdDoubleEnded => '報酬が2倍の広告は終わりました。次のログインボーナスを受け取ると、また見られます。';

  @override
  String get loginAdDoublePaused => '報酬が2倍の広告は一時的に停止しています';

  @override
  String get loginAdDoubleOfferChanged => '広告の報酬が変わりました。新しい額を確かめて、もう一度お試しください。';

  @override
  String get rewardUnlockHistoryAdDouble => '広告視聴（2倍）';

  @override
  String opalEarnedMission(String mission) {
    return 'ミッション達成：$mission';
  }

  @override
  String opalEarnedPeriodicMission(String mission, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'デイリー',
      'week': 'ウィークリー',
      'other': 'マンスリー',
    });
    return 'ミッション達成：$mission（$_temp0）';
  }

  @override
  String opalEarnedLoginMilestone(int days) {
    return '累計ログイン$days日の達成ボーナス';
  }

  @override
  String get opalEarnedLoginDaily => 'ログインボーナス';

  @override
  String opalEarnedPresent(String title) {
    return 'プレゼント：$title';
  }

  @override
  String opalEarnedCoupon(String code) {
    return 'クーポン：$code';
  }

  @override
  String get filterSelectionTargetNote =>
      '選択範囲そのものが対象です。形を変えるフィルターだけが使えます。色だけを変えるものや、新しいレイヤーへ描くものは、選択範囲には効かないため表示していません。';

  @override
  String get filterNotForSelection =>
      'このフィルターは選択範囲そのものには使えません。形を変えるフィルター（ぼかし・ゆがみ・ドット絵など）を選んでください。';

  @override
  String get layerPanelMenuSelectionFromLayer => '選択範囲にする';

  @override
  String get privacyPolicyOnlineLink => 'オンライン版のプライバシーポリシーを開く';

  @override
  String get licenseTermsOnlineLink => 'オンライン版の利用規約を開く';

  @override
  String get unsavedChangesDiscard => '破棄して戻る';

  @override
  String get paletteColorRemoved => 'パレットから色を削除しました';

  @override
  String paletteColorSemantics(String hex) {
    return '色 $hex。タップで選択、長押しで削除';
  }

  @override
  String get communityPlazaMenuTooltip => 'メニュー';

  @override
  String get communityPlazaMenuSwitchAccount => 'アカウントを切り替え';

  @override
  String get communityPlazaMenuAddAccount => 'アカウント追加';

  @override
  String get communityPlazaMenuInUse => '使用中';

  @override
  String get communityPlazaMenuFreePlan => '無料プラン';

  @override
  String get communityPlazaMenuPremiumPlan => 'プレミアム';

  @override
  String communityPlazaMenuTapToSwitch(String plan) {
    return '$plan・タップで切り替え';
  }

  @override
  String get communityPlazaMenuSwitchNote => '切り替えると、投稿やオパールもそのアカウントのものに変わります';

  @override
  String communityPlazaMenuBalance(int amount) {
    return '残高 $amount';
  }

  @override
  String get communityPlazaMenuPremiumCheck => '契約状態を確認';

  @override
  String get communityPlazaMenuMuteSettingsSub => 'ワード・タグ・ユーザー';

  @override
  String get autofillReferenceImageTitle => '参考用の線画';

  @override
  String get autofillReferenceImageHint =>
      '背景が透明な線画を読み込んで、パーツの場所をタップしてください。タップした場所がそのパーツの色で塗られ、横にパーツ名が出ます。';

  @override
  String get autofillReferenceImageLoad => '参考用の線画を読み込む';

  @override
  String get autofillReferenceImageChange => '参考用の線画を変える';

  @override
  String get autofillReferenceImageRemove => '参考用の線画を外す';

  @override
  String get autofillReferenceTapTransparent => '透過部分をタップしてください';

  @override
  String get autofillReferenceZoomIn => '拡大する';

  @override
  String get autofillReferenceZoomOut => '縮小する';

  @override
  String get autofillReferencePan => '移動する';

  @override
  String get autofillReferenceOpenColorScreen => 'タップで色を指定する';

  @override
  String get crossPlatformMissionTitle => 'スマホ×Windows連携ミッション';

  @override
  String get crossPlatformMissionGoal => 'スマホ版とWindows版の両方で同じアカウントにログインする';

  @override
  String get crossPlatformMissionMobile => 'スマホ版';

  @override
  String get crossPlatformMissionWindows => 'Windows版';

  @override
  String get crossPlatformMissionUnavailable => '連携ミッションを取得できませんでした';
}
