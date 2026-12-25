// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get brushFoldTriggerDepthRatio => '开始折叠的曲线深度（相对笔宽）';

  @override
  String get homeTabProjects => '项目';

  @override
  String get homeTabShared => '共享';

  @override
  String get homeTabTrash => '回收站';

  @override
  String get homeTabWorks => '作品列表';

  @override
  String get homeTabBookmarked => '已收藏';

  @override
  String get homeBookmarkedEmptyTitle => '没有可显示的收藏作品';

  @override
  String get homeBookmarkedEmptyBody => '在作品广场收藏喜欢的公开作品，即可在这里查看。';

  @override
  String get homeBookmarkedHiddenTitle => '收藏仍然保留';

  @override
  String get homeBookmarkedHiddenBody =>
      '显示筛选条件或作品的公开状态可能使作品无法显示。可在作品广场检查显示筛选条件。';

  @override
  String get homeBookmarkedLoading => '正在加载收藏…';

  @override
  String get homeBookmarkedLoadFailed => '无法加载收藏';

  @override
  String get homeBookmarkedSignInBody => '请在作品广场连接 Google 账号，以加载已保存的收藏。';

  @override
  String get homeSearchHint => '按项目名称搜索';

  @override
  String get homeSearchHintWorks => '按作品名称搜索';

  @override
  String get homeSearchHintShared => '按共享文件名称搜索';

  @override
  String get homeSearchHintTrash => '按名称搜索回收站';

  @override
  String get homeBackToSplashTooltip => '返回启动页';

  @override
  String get homeFavoritesOnly => '星标';

  @override
  String get homeAddSheetNewProject => '新建项目';

  @override
  String get homeAddSheetNewFolder => '新建文件夹';

  @override
  String get homeSelectionAllSelect => '全选';

  @override
  String get homeSelectionAllDeselect => '取消全选';

  @override
  String homeSelectionCount(int count) {
    return '已选择$count项';
  }

  @override
  String get homeMoveToTrash => '移至回收站';

  @override
  String homeMoveToTrashConfirm(int count) {
    return '要将$count项移至回收站吗？';
  }

  @override
  String get commonMove => '移动';

  @override
  String get homeShareFileDialogTitle => '共享文件';

  @override
  String homeSharedFileTooLarge(String size) {
    return '共享文件过大，无法打开。此设备可打开不超过 $size 的文件。';
  }

  @override
  String homeSharedFileNoSpace(String size) {
    return '设备的可用空间不足，无法打开共享文件。请再释放至少 $size 的空间后重新打开。';
  }

  @override
  String get homeSharedFileUnreadable => '无法打开共享文件。请重新保存文件后再打开。';

  @override
  String get homeShareFileDialogContent => '要将此共享文件中的作品保存到“共享”中的“收到的文件”吗？';

  @override
  String homeMissingFontsSnackbar(String names) {
    return '缺少字体：$names';
  }

  @override
  String get homeSharedImportedSnackbar => '已添加到“共享”中的“收到的文件”';

  @override
  String get homeSharedImportedWithAutofillSnackbar =>
      '已添加到“共享”中的“收到的文件”，并导入了自动上色设置';

  @override
  String homeSharedImportFailedSnackbar(String error) {
    return '读取共享文件失败：$error';
  }

  @override
  String get homeViewModeLarge => '大';

  @override
  String get homeViewModeMedium => '中';

  @override
  String get homeViewModeSmall => '小';

  @override
  String get homeViewModeDetail => '详情';

  @override
  String get homeViewLayoutHeading => '显示方式';

  @override
  String get homeViewLayoutTiles => '缩略图';

  @override
  String get homeViewSizeHeading => '大小';

  @override
  String get homeSortFieldName => '名称';

  @override
  String get homeSortFieldUpdated => '更新时间';

  @override
  String get homeSortDirectionAscTooltip => '升序（点击切换为降序）';

  @override
  String get homeSortDirectionDescTooltip => '降序（点击切换为升序）';

  @override
  String get homeSharedEmpty => '没有共享项目';

  @override
  String homeProjectMeta(int fps, String duration) {
    return '${fps}fps · $duration秒';
  }

  @override
  String get homeTrashLoadingFiles => '正在加载导出的作品和我创建的共享文件…';

  @override
  String get homeTrashEmpty => '回收站是空的';

  @override
  String homeTrashNoMatchTitle(String query) {
    return '回收站中没有与“$query”匹配的项目';
  }

  @override
  String get homeTrashNoKindTitle => '回收站中没有所选类型的项目';

  @override
  String homeTrashNoKindMatchTitle(String query) {
    return '所选类型中没有与“$query”匹配的项目';
  }

  @override
  String homeTrashDeletedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString 删除';
  }

  @override
  String get homePermanentDelete => '彻底删除';

  @override
  String get homePermanentDeleteConfirmTitle => '确定要彻底删除吗？';

  @override
  String get homePermanentDeleteConfirmBody => '此操作无法撤销。';

  @override
  String get homeWorksEmpty => '还没有导出的作品';

  @override
  String get homeWorksEmptyHint => '从时间轴导出视频或 GIF 后，即可在这里查看。';

  @override
  String get homeWorkFolderEmpty => '此文件夹中没有导出的作品';

  @override
  String get homeSharedFolderEmpty => '此文件夹中没有共享项目';

  @override
  String homeDeleteFolderKeepContents(String name) {
    return '将删除文件夹“$name”。其中的项目将返回主列表，不会被删除。';
  }

  @override
  String get homeShareOpenWith => '分享、用照片应用等打开';

  @override
  String get homePreviewFailed => '无法播放预览';

  @override
  String get homeFirstLaunchMessage => '你可以制作手绘动画';

  @override
  String get homeFirstLaunchStart => '开始使用';

  @override
  String get homeFirstLaunchSaveFailed => '无法保存已看过此提示的记录。请再次点击“开始使用”。';

  @override
  String get settingsScreenTitle => '设置';

  @override
  String get settingsBasicTitle => '基本';

  @override
  String get settingsBasicSubtitle => 'FPS、语言、绘图区域';

  @override
  String get settingsBasicSheetTitle => '基本设置';

  @override
  String get settingsDefaultFps => '默认FPS';

  @override
  String get settingsDefaultFpsSubtitle => '新建项目界面的初始值';

  @override
  String get settingsLanguage => '语言';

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
  String get settingsSearchHint => '搜索设置...';

  @override
  String get settingsPerformanceTitle => '性能';

  @override
  String get settingsPerformanceSubtitle => '画质设置、撤销次数、回收站、运行速度';

  @override
  String get settingsGestureTitle => '手势';

  @override
  String get settingsGestureSubtitle => '双指点按、长按';

  @override
  String get settingsPenTitle => '笔输入';

  @override
  String get settingsPenSubtitle => '笔压、倾斜、笔按钮';

  @override
  String get settingsWorkspaceTitle => '工作区';

  @override
  String get settingsWorkspaceSubtitle => '工具栏编辑、面板布局';

  @override
  String get settingsBucketTitle => '油漆桶填充';

  @override
  String get settingsBucketSubtitle => '容差、扩展、潜入线稿下方';

  @override
  String get settingsThemeTitle => '主题、外观';

  @override
  String get settingsThemeSubtitle => '主题配色、文字色、背景色';

  @override
  String get settingsNotificationsSubtitle => '此设备的推送通知、作品投稿与公开';

  @override
  String get settingsWatermarkTitle => '水印';

  @override
  String get settingsWatermarkSubtitle => '自定义水印';

  @override
  String get settingsTransferTitle => '数据迁移';

  @override
  String get settingsTransferSubtitle => '将设置、素材、画笔导出/导入到其他设备';

  @override
  String get settingsStorageSubtitle => '查看占用空间的内容、清理或删除全部数据';

  @override
  String get settingsFontTitle => '字体管理';

  @override
  String get settingsFontSubtitle => '添加、搜索、删除TTF/OTF字体';

  @override
  String get settingsNoResults => '未找到相关设置项';

  @override
  String get settingsTermsLicense => '使用条款、许可';

  @override
  String get settingsDrawingAreaTitle => '绘图区域初始值';

  @override
  String get settingsDrawingAreaHint => '将作为新建项目时的初始值。';

  @override
  String get settingsDrawingAreaWiden => '扩大绘图区域';

  @override
  String get settingsDrawingAreaScale => '倍率';

  @override
  String settingsScaleValue(String scale) {
    return '$scale倍';
  }

  @override
  String get commonCancel => '取消';

  @override
  String get commonReset => '重置';

  @override
  String get commonCreate => '创建';

  @override
  String get commonChange => '更改';

  @override
  String get commonDelete => '删除';

  @override
  String get confirmDeleteGenericBody => '确定要删除吗？此操作无法撤销。';

  @override
  String confirmDeleteNamedBody(String name) {
    return '要删除“$name”吗？此操作无法撤销。';
  }

  @override
  String get commonFavoriteDeleteBlocked => '已加星标的项目无法删除，请先取消星标。';

  @override
  String get commonSave => '保存';

  @override
  String commonSavedAsSnackbar(String name) {
    return '已保存为“$name”';
  }

  @override
  String get commonRestore => '恢复';

  @override
  String get commonClose => '关闭';

  @override
  String get commonRename => '重命名';

  @override
  String get commonCopy => '复制';

  @override
  String get commonCut => '剪切';

  @override
  String get commonPaste => '粘贴';

  @override
  String get commonDuplicate => '创建副本';

  @override
  String commonLabelWithValue(String label, String value) {
    return '$label：$value';
  }

  @override
  String get commonOk => '确定';

  @override
  String get gestureSettingsTitle => '手势设置';

  @override
  String get gestureTwoFingerTap => '双指点按';

  @override
  String get gestureThreeFingerTap => '三指点按';

  @override
  String get gestureFourOrMoreFingerTap => '四指及以上轻触';

  @override
  String get gestureTwoFingerSwipe => '双指左右滑动';

  @override
  String get gestureLongPress => '长按';

  @override
  String get gestureHoldEyedropperSection => '长按取色';

  @override
  String get gestureHoldEyedropperTitle => '长按启动取色';

  @override
  String get gestureHoldEyedropperHint =>
      '使用笔或橡皮擦绘图时，手指不动按住一段时间即可拾取该处颜色并设为当前颜色。';

  @override
  String get gestureHoldEyedropperDurationLabel => '保持时长';

  @override
  String get gestureTouchSection => '手指操作';

  @override
  String get gestureHoldEyedropperNeedsLongPress => '将上方的“长按”设为“吸管”后即可使用。';

  @override
  String get gestureHoldEyedropperUseLongPress => '将长按设为吸管';

  @override
  String gestureHoldEyedropperSecondsValue(String seconds) {
    return '$seconds秒';
  }

  @override
  String get gestureActionUndo => '撤销';

  @override
  String get gestureActionRedo => '重做';

  @override
  String get gestureActionEyedropper => '吸管';

  @override
  String get gestureActionPanTool => '抓手工具';

  @override
  String get gestureActionEraserToggle => '切换橡皮擦';

  @override
  String get gestureActionBrushToggle => '切换画笔';

  @override
  String get gestureActionFrameMove => '切换帧';

  @override
  String get gestureActionNextTool => '快速切换工具';

  @override
  String get gestureActionOnionSkinToggle => '洋葱皮开/关';

  @override
  String get gestureActionNone => '不执行任何操作';

  @override
  String get homeDrawerAppTagline => '手绘动画制作应用';

  @override
  String get homeDrawerAutofillPreset => '自动上色设置';

  @override
  String get homeDrawerSettings => '设置';

  @override
  String get gestureActionNoneShort => '无';

  @override
  String get pressureTryDrawHint => '可以用此设置试写（使用触控笔时会反映实际笔压）';

  @override
  String get pressureTryDrawClear => '清除';

  @override
  String get penSettingsStabilizationSection => '防抖';

  @override
  String get penSettingsStabilizationStrength => '强度';

  @override
  String get penSettingsStabilizationHint =>
      '减轻笔尖的细小抖动，让线条更流畅。强度越高抖动越少，但线条会稍微落后于笔尖。设为0时不进行修正。所有画笔都使用相同的强度。';

  @override
  String get penSettingsTitle => '笔输入设置';

  @override
  String get penSettingsPalmRejectionTitle => '防误触';

  @override
  String get penSettingsPalmRejectionHint =>
      '使用触控笔时，防止单指触摸造成误操作。双指及以上手势仍可正常使用。';

  @override
  String get penSettingsCurveSection => '笔压曲线';

  @override
  String get penSettingsCurveHint => '设置越弱，笔压的起始越平缓；设置越强，起始越陡峭。';

  @override
  String get penSettingsCurveWeak => '弱';

  @override
  String get penSettingsCurveNormal => '普通';

  @override
  String get penSettingsCurveStrong => '强';

  @override
  String get penSettingsCurveCustom => '自定义';

  @override
  String get penSettingsCustomGraphHint =>
      '点击图表空白处添加控制点，拖动控制点移动，双击可删除（起点和终点无法删除）。';

  @override
  String get penSettingsGraphAxes => '横轴：笔压　纵轴：对线条粗细和浓度的影响';

  @override
  String get penSettingsResetCurveButton => '恢复默认';

  @override
  String get penSettingsPerBrushNote =>
      '※笔压的“反映到大小/不透明度”设置是各画笔单独设置的（在画笔设置面板中更改）。';

  @override
  String get penSettingsButtonSection => '笔按钮设置';

  @override
  String get penSettingsButton1 => '按钮1';

  @override
  String get penSettingsButton2 => '按钮2';

  @override
  String get bucketSettingsTitle => '油漆桶填充设置';

  @override
  String get bucketSettingsToleranceSection => '颜色容差';

  @override
  String get bucketSettingsToleranceHint =>
      '调整与点击位置颜色的差异在多大范围内仍被视为同一区域。数值越大，即使颜色边界模糊也更容易扩散填充。';

  @override
  String get bucketSettingsExpandSection => '扩展';

  @override
  String get bucketSettingsExpandHint => '将填充区域向外扩展指定像素数，用于覆盖与线稿之间的细小缝隙（漏填部分）。';

  @override
  String get bucketSettingsUnderLineTitle => '潜入线稿下方';

  @override
  String get bucketSettingsUnderLineHint =>
      '扩展部分不会直接覆盖线稿，而是在保持线条外观的同时，将填充色绘制到现有像素的背后，减少线条抗锯齿边缘处出现的缝隙。';

  @override
  String get bucketSettingsUnderLineDisabledHint => '当“扩展”为0px时无效果。';

  @override
  String fontCatalogSearchHint(int count) {
    return '按字体名称搜索...（共$count种字体）';
  }

  @override
  String get fontCatalogCategories => '字体分类';

  @override
  String get fontCatalogAll => '全部';

  @override
  String get fontCatalogNoResults => '未找到匹配的字体';

  @override
  String get rulerPanelTitle => '标尺';

  @override
  String get rulerTypeLine => '直线标尺';

  @override
  String get rulerTypeEllipse => '椭圆标尺';

  @override
  String get rulerTypeRadial => '集中线标尺';

  @override
  String get rulerTypeOnePoint => '一点透视';

  @override
  String get rulerTypeTwoPoint => '两点透视';

  @override
  String get rulerTypeThreePoint => '三点透视';

  @override
  String get rulerTypeFisheye => '鱼眼透视';

  @override
  String get rulerTypeCurve => '曲线尺';

  @override
  String get rulerTypeRotational => '旋转对称尺';

  @override
  String get rulerTypeRadialMirror => '放射对称尺';

  @override
  String get rulerTypeMirror => '线对称尺';

  @override
  String get rulerSnap => '吸附到标尺';

  @override
  String get rulerDivisions => '分割数';

  @override
  String get compositionGuideTitle => '构图辅助线';

  @override
  String get compositionGuideGoldenSpiral => '黄金螺旋';

  @override
  String get compositionGuidePhiGrid => '黄金比例网格';

  @override
  String get compositionGuideGoldenTriangles => '黄金三角形';

  @override
  String get compositionGuideRuleOfThirds => '三分法';

  @override
  String get compositionGuideDiagonalMethod => '对角线构图';

  @override
  String get compositionGuideDynamicSymmetry => '动态对称';

  @override
  String get compositionGuideRotate90 => '旋转90°';

  @override
  String get compositionGuideFlipHorizontal => '水平翻转';

  @override
  String get compositionGuideHintLocked => '锁定黄金比例，可移动、旋转并等比例调整大小。';

  @override
  String get compositionGuideHintFree => '自由比例，可分别拖动四角调整宽高。';

  @override
  String get transferScreenTitle => '数据迁移（.niatra）';

  @override
  String get transferInstructionHint => '请选择要迁移到其他设备的项目。';

  @override
  String get transferItemSettings => '设置';

  @override
  String get transferItemMaterials => '素材';

  @override
  String get transferItemBrush => '画笔';

  @override
  String get transferItemPresets => '自动上色设置';

  @override
  String get transferItemTheme => '主题';

  @override
  String get transferItemPalette => '调色板（取色器、像素画专用）';

  @override
  String get transferProjectsSectionTitle => '制作中的项目（可选）';

  @override
  String get transferProjectsHint => '只需选择要包含在迁移内容中的项目。所选项目将连同素材和字体一起完整迁移。';

  @override
  String get transferProjectsEmpty => '暂无项目。';

  @override
  String get transferImport => '导入';

  @override
  String get transferExport => '导出';

  @override
  String get transferExportSuccessSnackbar => '已导出.niatra文件';

  @override
  String get transferImportSuccessSnackbar => '已导入.niatra文件';

  @override
  String transferImportAddedCopiesSnackbar(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已导入.niatra文件。有$count项与本设备的内容不同：已保留本设备的版本，导入的版本已以“$name”等名称添加',
      one: '已导入.niatra文件。有1项与本设备的内容不同：已保留本设备的版本，导入的版本已添加为“$name”',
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
          '导入的快捷键“$name”（$combo）等$count个未添加，因为本设备已将相同的按键用于其他操作。如需使用，请在快捷键设置中用其他按键添加',
      one: '导入的快捷键“$name”（$combo）未添加，因为本设备已将相同的按键用于其他操作。如需使用，请在快捷键设置中用其他按键添加',
    );
    return '$_temp0';
  }

  @override
  String get folderManagementTitle => '文件夹管理';

  @override
  String get folderManagementCreateNew => '新建';

  @override
  String get folderManagementEmpty => '还没有文件夹';

  @override
  String get folderCreateFailed => '无法创建文件夹。请重试。';

  @override
  String get folderChangesSaveFailed => '无法保存文件夹更改。请重试。';

  @override
  String get folderChangesPartiallySaved => '仅保存了部分更改。请检查列表后重试。';

  @override
  String get folderNameLabel => '文件夹名称';

  @override
  String get folderMoveToTitle => '移至文件夹';

  @override
  String folderMoveSheetSemanticsLabel(String name) {
    return '将“$name”移至文件夹';
  }

  @override
  String folderColorOptionSemanticsLabel(String code) {
    return '文件夹颜色 $code';
  }

  @override
  String colorPickerCurrentColorSemanticsLabel(String code) {
    return '所选颜色 $code';
  }

  @override
  String get folderNone => '无文件夹';

  @override
  String folderMovedIntoSnackbar(String folder) {
    return '已移至“$folder”';
  }

  @override
  String get folderMovedOutSnackbar => '已移出文件夹';

  @override
  String creativeFolderDeleteBody(String name) {
    return '要删除“$name”吗？其中的素材将移到“无文件夹”。';
  }

  @override
  String get creativeAssetNameLabel => '名称';

  @override
  String creativeAssetNameEmptyHint(String defaultName) {
    return '留空将以“$defaultName”创建。';
  }

  @override
  String get commonAdd => '添加';

  @override
  String get commonSearch => '搜索';

  @override
  String get autofillPresetSelectionTitle => '要使用的自动上色设置';

  @override
  String get autofillPresetSelectionHint =>
      '只选择本项目中使用的自动上色设置，可以让分配部位时的列表更简洁、更易于查看。';

  @override
  String autofillPresetSelectionPartCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count个部件',
    );
    return '$_temp0';
  }

  @override
  String get autofillPresetSelectionButton => '选择要使用的自动上色设置';

  @override
  String autofillPresetSelectionCountLabel(int count) {
    return '自动上色设置：已选$count个';
  }

  @override
  String get commonEdit => '编辑';

  @override
  String get commonFavoriteToggle => '加星标/取消星标';

  @override
  String get commonIncrease => '增加';

  @override
  String get commonDecrease => '减少';

  @override
  String get commonPlay => '播放';

  @override
  String get commonPause => '暂停';

  @override
  String get fontCatalogDownloadTooltip => '下载字体';

  @override
  String get timelineBackToCanvasTooltip => '保存并返回画布';

  @override
  String get timelineBackToProjectListTooltip => '返回项目列表';

  @override
  String get timelineBackToProjectListSaveButton => '保存并返回';

  @override
  String get timelineSkipToStart => '跳到第一帧';

  @override
  String get timelineStepBack => '后退一帧';

  @override
  String get timelineStepForward => '前进一帧';

  @override
  String get timelineSkipToEnd => '跳到最后一帧';

  @override
  String get timelineLoopOnTooltip => '循环播放：开启（点击关闭）';

  @override
  String get timelineLoopOffTooltip => '循环播放：关闭（点击开启）';

  @override
  String get quickToolPanelTitle => '快捷工具设置';

  @override
  String get quickToolBrushUnavailable => '找不到画笔';

  @override
  String get quickToolEmpty => '暂无已添加的工具';

  @override
  String get quickToolAddCurrentBrush => '添加当前画笔';

  @override
  String get quickToolEraser => '橡皮擦';

  @override
  String get quickToolEyedropper => '吸管';

  @override
  String get quickToolBucket => '填充桶';

  @override
  String quickToolSizeDialogTitle(String brushName) {
    return '$brushName的大小';
  }

  @override
  String get settingsShortcutTitle => '快捷键设置';

  @override
  String get settingsShortcutSubtitle => '为键盘、左手设备分配工具和操作';

  @override
  String get shortcutSettingsTitle => '快捷键设置';

  @override
  String get shortcutSettingsHint =>
      '可以为键盘或左手设备的按键分配工具（可细到具体画笔和粗细）或撤销/重做等操作。画布模式、时间轴模式均可使用。';

  @override
  String get shortcutEmpty => '尚未注册任何快捷键';

  @override
  String get shortcutResetButton => '恢复默认快捷键';

  @override
  String get shortcutResetConfirmTitle => '要恢复默认快捷键吗？';

  @override
  String get shortcutResetConfirmBody => '添加的快捷键将被删除，更改或删除过的快捷键将恢复为最初的分配。';

  @override
  String get shortcutResetConfirmAction => '恢复';

  @override
  String get shortcutResetDone => '已恢复默认快捷键。';

  @override
  String get shortcutCaptureTitle => '请按下按键';

  @override
  String get shortcutCaptureHint =>
      '请按下想要设置的按键组合（可同时按住Ctrl/Shift/Alt等辅助键）。按Esc取消。';

  @override
  String shortcutChooseActionTitle(String combo) {
    return '要为$combo分配什么？';
  }

  @override
  String get shortcutActionTypeTool => '选择工具';

  @override
  String get shortcutActionTypeCommand => '主要操作';

  @override
  String get shortcutCommandUndo => '撤销';

  @override
  String get shortcutCommandRedo => '重做';

  @override
  String get shortcutCommandToggleLayerPanel => '切换图层面板（画布）';

  @override
  String get shortcutCommandPlayPause => '播放/暂停（时间轴）';

  @override
  String get shortcutCommandPreviousFrame => '后退1帧（时间轴）';

  @override
  String get shortcutCommandNextFrame => '前进1帧（时间轴）';

  @override
  String get shortcutCommandSelectAll => '全选';

  @override
  String get shortcutCommandCopy => '复制';

  @override
  String get shortcutCommandCut => '剪切';

  @override
  String get shortcutCommandPaste => '粘贴';

  @override
  String get shortcutConflictTitle => '该按键已被分配';

  @override
  String shortcutBindingName(String key, String action) {
    return '$key：$action';
  }

  @override
  String shortcutConflictBody(String combo, String existingLabel) {
    return '$combo已经分配给了“$existingLabel”。要覆盖吗？';
  }

  @override
  String get shortcutConflictOverwrite => '覆盖';

  @override
  String get materialListTitle => '素材管理';

  @override
  String materialRemoveUnused(int count) {
    return '删除未使用素材（$count）';
  }

  @override
  String get materialEmptyTitle => '没有素材';

  @override
  String get materialEmptyHint => '从时间轴添加图片、视频、音频后，\n将显示在这里';

  @override
  String get materialUsedLabel => '使用中';

  @override
  String get materialUnusedLabel => '未使用';

  @override
  String get materialMissingLabel => '缺失';

  @override
  String get materialDeleteTooltipUsed => '使用中，无法删除';

  @override
  String get materialRemoveOneConfirmTitle => '要删除该素材吗？';

  @override
  String get materialRemoveUnusedConfirmTitle => '要批量删除未使用的素材吗？';

  @override
  String get materialRemoveUnusedConfirmBody => '将删除项目中未被任何地方引用的全部素材。此操作无法撤销。';

  @override
  String materialRemovedSnackbar(int count) {
    return '已删除$count个未使用素材';
  }

  @override
  String get watermarkEmptyTitle => '还没有已注册的水印';

  @override
  String get watermarkEmptyHint => '点击右下角的+号添加图片或文字水印';

  @override
  String get watermarkAddFromImage => '从图片添加';

  @override
  String get watermarkAddText => '输入文字';

  @override
  String get watermarkImageImportFailed => '无法加载图片，请重新选择。';

  @override
  String get watermarkAddedSnackbar => '已添加水印';

  @override
  String get watermarkTextDialogTitle => '添加文字水印';

  @override
  String get watermarkTextFieldLabel => '要显示的文字';

  @override
  String get watermarkTextColorLabel => '文字颜色';

  @override
  String get watermarkTextColorTapHint => '点击选择颜色';

  @override
  String get watermarkDropShadowLabel => '投影';

  @override
  String get watermarkShadowColorLabel => '阴影颜色';

  @override
  String get watermarkShadowOffsetXLabel => '阴影位置X';

  @override
  String get watermarkShadowOffsetYLabel => '阴影位置Y';

  @override
  String get watermarkShadowBlurLabel => '阴影模糊';

  @override
  String get watermarkOutlineLabel => '描边';

  @override
  String get watermarkOutlineColorLabel => '描边颜色';

  @override
  String get watermarkOutlineWidthLabel => '描边粗细';

  @override
  String get premiumActiveLabel => 'Premium已开通';

  @override
  String get premiumVsTitle => '免费版 vs Premium';

  @override
  String get premiumHeroTitle => '时长最长 2 小时，还可隐藏片尾标识。';

  @override
  String get premiumHeroHighlightDuration => '时长最长2小时';

  @override
  String get premiumHeroHighlightWatermark => '显示或隐藏官方片尾标记';

  @override
  String get premiumHeroHighlightGrading => '色调曲线 /\n色阶调整';

  @override
  String get premiumPlanSectionTitle => '套餐';

  @override
  String get premiumCheckoutPending => '正在通过 Google Play 办理购买手续。';

  @override
  String get premiumCheckoutStartFailed => '无法打开 Google Play 购买页面。请重新选择方案。';

  @override
  String get premiumErrorSignInRequired => '购买前，请使用Google账号登录，并连接到确认购买的服务器。';

  @override
  String get premiumErrorStoreUnavailable => '无法连接到 Google Play。请检查网络后重试。';

  @override
  String get premiumErrorProductUnavailable => '未能获取方案信息。请稍后重试。';

  @override
  String get premiumErrorVerifierUnavailable => '无法连接到确认购买的服务器，因此无法开始购买。请稍后重试。';

  @override
  String get premiumErrorNotConfirmed => '服务器未能确认此次购买。请通过“恢复购买”重新确认。';

  @override
  String get premiumErrorNoValidPurchase => '未能确认有效的 Google Play 购买。';

  @override
  String get premiumErrorVerificationFailed => '购买确认失败。请通过“恢复购买”重新确认。';

  @override
  String get premiumErrorPurchaseFailed => '未能完成购买。请重试。';

  @override
  String get premiumRestoreFailed => '未能恢复购买记录，请重试。';

  @override
  String get premiumStoreUnavailable => '无法加载商店的购买信息。请检查网络连接后重试。';

  @override
  String get premiumYearlyTitle => '年付套餐';

  @override
  String get premiumYearlyPrice => '5,500日元/年';

  @override
  String get premiumYearlyOriginalPrice => '6,600日元';

  @override
  String get premiumMonthlyTitle => '月付套餐';

  @override
  String premiumYearlyPerMonth(String price) {
    return '每月$price';
  }

  @override
  String premiumYearlySaving(String price) {
    return '比月付套餐12个月省$price';
  }

  @override
  String get premiumRestorePurchases => '恢复购买';

  @override
  String get premiumManageSubscription => '在Google Play中管理订阅';

  @override
  String get premiumManageSubscriptionFailed => '无法打开Google Play的订阅页面。';

  @override
  String get premiumCheckoutStartFailedMicrosoft =>
      '无法打开 Microsoft Store 购买页面。请重新选择方案。';

  @override
  String get desktopOAuthBrowserSuccess => '已登录 NIARIM。可以关闭此标签页。';

  @override
  String get desktopOAuthBrowserFailure => 'NIARIM 登录未完成。可以关闭此标签页。';

  @override
  String get premiumManageSubscriptionMicrosoft => '在Microsoft账户中管理订阅';

  @override
  String get premiumManageSubscriptionFailedMicrosoft =>
      '无法打开Microsoft账户的订阅页面。';

  @override
  String get premiumAutoRenewNoteMicrosoft =>
      '月度方案和年度方案在取消之前会自动续订。可随时在Microsoft账户的“服务和订阅”中取消。';

  @override
  String get premiumCancelSubscription => '取消订阅';

  @override
  String get premiumCancelDialogTitle => '要取消订阅吗？';

  @override
  String premiumCancelDialogBody(String date) {
    return '取消后将停止自动续订，之后不会再扣费。您可以继续使用Premium，直到$date。已支付的当前周期不予退款。';
  }

  @override
  String get premiumCancelDialogConfirm => '取消订阅';

  @override
  String get premiumCancelDialogBack => '返回';

  @override
  String get premiumCancelCompleted => '已取消订阅。在当前周期结束前，您可以继续使用Premium。';

  @override
  String get premiumErrorCancelFailed => '无法取消订阅。请稍后再试。';

  @override
  String get premiumRestoreNothingFound =>
      '未找到此Google账号可恢复的购买。请确认已使用购买时的Google账号登录。';

  @override
  String get premiumRestoreSignInRequired => '要恢复购买，请使用购买时的Google账号登录。';

  @override
  String get premiumRestoredSnackbar => '已恢复购买。Premium已开通。';

  @override
  String get premiumComparisonFeature => '功能';

  @override
  String get premiumComparisonFree => '免费';

  @override
  String get premiumFeatureDrawing => '动画制作、绘图功能';

  @override
  String get premiumFeatureTimeline => '时间轴';

  @override
  String get premiumFeatureExport => '视频导出';

  @override
  String get premiumDurationExportNote =>
      '完整导出超过90秒的作品需要 Premium 会员或时长延长权益。你也可以导出开头90秒。';

  @override
  String get premiumFeatureMaxDuration => '最大时长';

  @override
  String get premiumFeatureEndLogo => '官方片尾标记';

  @override
  String get premiumFeatureMakingEndLogo => '制作过程视频的官方片尾标记';

  @override
  String get premiumFeatureGifCornerLogo => 'GIF 角落的 NIARIM 标志';

  @override
  String get premiumFeatureWatermark => '添加和编辑自定义水印';

  @override
  String get premiumFeatureToneCurve => '色调曲线';

  @override
  String get premiumFeatureLevelCorrection => '色阶校正';

  @override
  String get premiumFeatureAds => '广告';

  @override
  String get premiumFeatureCommunityUpload => '作品广场每日投稿数';

  @override
  String get premiumValueYes => '有';

  @override
  String get premiumValueNo => '无';

  @override
  String get premiumValueRemovable => '可删除';

  @override
  String get premiumValueDuration2Hours => '2小时';

  @override
  String get premiumValueDuration90Sec => '1.5分钟';

  @override
  String get premiumValueUploadFree => '1个';

  @override
  String get premiumValueUploadPremium => '3个';

  @override
  String get premiumPlanRecommendedBadge => '推荐';

  @override
  String get premiumMonthlyPrice => '550日元/月';

  @override
  String get toolbarItemPen => '笔';

  @override
  String get toolbarItemEraser => '橡皮擦';

  @override
  String get toolbarItemBucket => '填充桶';

  @override
  String get toolbarItemEyedropper => '吸管';

  @override
  String get toolbarItemFinger => '手指';

  @override
  String get toolbarItemPan => '手掌';

  @override
  String get toolbarItemSelect => '选择';

  @override
  String get toolbarItemText => '文字';

  @override
  String get toolbarItemShape => '图形';

  @override
  String get toolbarItemColor => '颜色';

  @override
  String get workspaceScreenTitle => '工作区设置';

  @override
  String get workspaceToolbarEditSection => '工具栏编辑';

  @override
  String get workspaceToolbarEditHint => '通过复选框选择要显示的工具，并可拖动调整顺序。';

  @override
  String get workspaceToolbarPcOnlyHint => '仅在横屏时显示于工具栏';

  @override
  String get workspaceToolbarPanDisabledHint => '手机模式下无法使用';

  @override
  String get workspaceResetToolbarDefault => '恢复默认';

  @override
  String get workspacePanelLayoutSection => '面板布局';

  @override
  String get workspaceLeftHandedMode => '左手模式';

  @override
  String get workspaceLeftHandedSubtitlePc => '左右互换面板的位置';

  @override
  String get workspaceLeftHandedSubtitleMobile => '仅可在PC/DeX模式下设置';

  @override
  String get workspacePcModeSection => 'PC模式（DeX）';

  @override
  String get workspacePcModeHint =>
      '在横屏且连接了鼠标、笔或触控板时，会自动切换为面板固定排列的专业布局。如需手动固定，请在此处指定。在宽度小于600px的屏幕上，即使固定为PC模式，也会使用手机模式的布局。';

  @override
  String get workspacePcModeAuto => '自动（横屏+连接鼠标/笔/触控板时、推荐）';

  @override
  String get workspacePcModeAlwaysPc => '始终使用PC模式';

  @override
  String get workspacePcModeAlwaysMobile => '始终使用手机模式';

  @override
  String get workspaceSaveSection => '保存工作区';

  @override
  String get workspaceSaveHint => '可将左手模式、PC模式、工具栏、快捷工具设置命名保存，之后随时调用。';

  @override
  String get workspaceLoadButton => '加载工作区';

  @override
  String workspaceLoadConfirmBody(String name) {
    return '加载“$name”将替换当前工作区设置。你可以先保存当前设置。';
  }

  @override
  String get workspaceEmptyToolbar => '没有要显示的工具';

  @override
  String get workspaceSaveDialogTitle => '保存工作区';

  @override
  String get workspaceSaveDialogLabel => '名称（例：动画用、线稿用）';

  @override
  String get workspaceLoadRightHanded => '右手';

  @override
  String get workspaceLoadLeftHanded => '左手';

  @override
  String get helpScreenTitle => '帮助';

  @override
  String get helpSearchHint => '搜索...';

  @override
  String helpSearchResultCount(int count) {
    return '搜索结果（$count）';
  }

  @override
  String get helpNoResults => '未找到相关项目';

  @override
  String get helpCategoryTool => '工具';

  @override
  String get helpCategoryLayer => '图层';

  @override
  String get helpCategoryAnimation => '动画';

  @override
  String get helpCategoryDrawing => '绘图';

  @override
  String get helpCategoryBrush => '画笔';

  @override
  String get helpCategoryPenInput => '笔输入';

  @override
  String get helpCategorySave => '保存';

  @override
  String get helpCategoryProjectManagement => '项目管理';

  @override
  String get helpCategoryExport => '导出';

  @override
  String get helpCategoryPremium => 'Premium';

  @override
  String get helpCategorySettings => '设置';

  @override
  String get helpCategoryCommunity => '社区';

  @override
  String get helpPenToolTitle => '笔工具';

  @override
  String get helpPenToolDesc =>
      '在画布上画线的基本工具。长按（或上滑）可切换画笔、网点、印章、套索填充子工具。画笔种类在画笔面板中更改，粗细·不透明度用滑块，颜色用取色器（双击显示简要说明）。支持数位板·数位屏的压感与倾斜，在设置画面的「笔输入」中调整压感曲线，可细致自定义压感如何反映到粗细与不透明度。';

  @override
  String get helpEraserToolTitle => '橡皮擦工具';

  @override
  String get helpEraserToolDesc =>
      '与笔工具相对，用于擦除已绘制的内容。与画笔一样可以调整粗细与不透明度，淡出、笔画衰减等画笔设置也同样适用。它进行的是“擦除”已有绘制内容的处理，而不是在图层的透明部分“添加”内容，因此下方图层会透出显示。';

  @override
  String get helpBucketToolTitle => '填充桶工具';

  @override
  String get helpBucketToolDesc =>
      '一次性填充被包围的区域。在线稿所围成的区域内点击，整个区域就会被填充为当前选择的颜色（或网点）。如果线稿有缝隙，颜色可能会扩散到意料之外的范围，因此使用前请确认线稿是否已完全闭合。可以在设置中切换纯色填充/网点填充。 详细设置（容差、扩展px、潜入线稿下方、连接断开的线条后填充）可以在设置界面的“油漆桶填充”中调整。';

  @override
  String get helpLassoFillTitle => '套索填充';

  @override
  String get helpLassoFillDesc =>
      '用手指沿想要包围的范围描画出多边形区域，然后一次性填充其内部的工具。与填充桶不同，即使线稿有未闭合的部分，也可以自行指定要包围的范围，因此适合形状复杂或线条中断处的填色。开启“填充封闭区域”后，会像填充桶一样一次性填充套索内所有由线条封闭的区域，无论有多少个（套索与画之间的空白不会被填充）。此时可以用“填补线稿与填色之间的缝隙”调整多浓的像素才视为线条，用“连接断开的线条后填充”先把断开的线条连起来再填充。';

  @override
  String get helpEyedropperToolTitle => '吸管工具';

  @override
  String get helpEyedropperToolDesc =>
      '拾取点击位置的颜色并将其设为绘图色的工具。它拾取的是画面上实际显示的全部图层合成后的颜色，因此即使在多个图层重叠的部分，也能准确获取“肉眼所见的颜色”。';

  @override
  String get helpSelectToolTitle => '选择工具';

  @override
  String get helpSelectToolDesc =>
      '选取画布的一部分区域，仅对所选区域进行移动、旋转、缩放的工具。长按可以从“矩形选择”“套索选择（自由形状包围）”“自动选择（魔术棒，自动合并相近颜色的区域）”三种选择方式中选择。选择中会在画布上显示表示所选范围的边框，在取消选择之前，所有帧、所有图层都会固定显示相同的范围。在套索选择中开启“吸附到线条”后，会像油漆桶填充一样查看线稿划分出的区域，只选择大部分位于套索内的区域。选区边缘会精确沿着线稿的外缘，围住这些区域的线条和内部的线条也会一并选中（从轮廓向外延伸的线条会在轮廓处截断）。上色的面也会像油漆桶填充一样按颜色视为各自的区域，因此在有上色和线条的图层上也能按画的形状选择。线条中不超过“线条间隙容差”宽度的断口会被视为相连。套索内没有线稿时，按圈出的形状原样选择。线稿取自选择参照（“仅工作图层”／“所有可见图层”）。';

  @override
  String get helpFingerToolTitle => '手指工具（扭曲工具）';

  @override
  String get helpFingerToolDesc =>
      '沿手指划动的方向推挤像素使其扭曲，营造出用手指涂抹湿颜料般的效果。相较于精细修正，更常用于将已画好的线条进行有机的扭曲以增添表现力。';

  @override
  String get helpShapeToolTitle => '图形工具';

  @override
  String get helpShapeToolDesc =>
      '用拖动绘制直线、四边形、圆等精确图形的工具。从起点拖到终点时会即时预览，松开手指即确定。需要徒手难以画出的直线或正圆时很方便。';

  @override
  String get helpTextToolTitle => '文字工具';

  @override
  String get helpTextToolDesc =>
      '在画布上放置文字的工具。可选择字体、大小、颜色、竖排/横排。竖排时还支持半角字母数字的自动旋转、纵中横（数字保持横向排列的表记）、注音标注（类似日语振假名的读音标注）。放置的文字在导出时也会作为像素烧录进画面。使用文字工具时，点击已放置的文字即可编辑，拖动即可移动。新的文字会沿用上次确定的文字格式。 可添加、搜索、删除文字工具可用字体的界面。除初始内置字体外的其他免费字体，为控制初始安装容量，需从此处按需下载。';

  @override
  String get helpQuickToolTitle => '快捷工具';

  @override
  String get helpQuickToolDesc =>
      '预先登记常用的画笔、工具组合，只需点击一个按钮即可依次切换。长按或向上滑动画布上的快捷工具按钮（环形箭头），即可打开可以添加、排序、删除的管理弹窗。可通过拖动改变顺序。';

  @override
  String get helpLayerTitle => '图层';

  @override
  String get helpLayerDesc =>
      '将一块画布分成多个透明“图层”来绘制的机制。将线稿、上色、背景等分别绘制在不同图层上，之后可以只重做上色，或在不擦除线稿的情况下更换背景。画面中，叠得越靠上的图层显示在越靠前的位置。每个图层行的图标可一键删除或与下方图层合并，图层面板顶部的图标还可以一次性合并所有可见图层。';

  @override
  String get helpClearDrawingTitle => '清除整帧或图层画面';

  @override
  String get helpClearDrawingDesc =>
      '这是将绘制内容一次性清除的功能。“清除这一帧的全部绘画”在电脑版位于顶部栏翻转按钮旁，在手机版位于编辑菜单中。它会清除该帧自身绘画图层上的全部画面，包括隐藏图层；锁定的图层、共通图层、文字和素材会保留。单个图层的“清除绘制内容”在电脑版是图层窗口顶部的按钮，在手机版位于图层菜单中。有选区时只清除选区内部；共通图层则会在它出现的所有帧中清除；素材图层则只在该帧消失，前后帧仍会显示。两种操作执行前都会显示确认，并可撤销。';

  @override
  String get helpBlendModeTitle => '混合模式';

  @override
  String get helpBlendModeDesc =>
      '用于更改图层与下方图层的合成方式，常用于叠加网点或颜色效果的图层。\n正常：直接叠加。\n正片叠底：与下方图层相乘后变暗，是阴影表现的经典手法。\n滤色：叠加亮度后变亮，适合表现光效。\n叠加：暗部更暗、亮部更亮，增强对比度。\n相加（发光）：直接相加颜色，适合光效线条等。\n减去：相减颜色，呈现暗沉的效果。\n变暗：取上下两图层中较暗的颜色。\n变亮：取上下两图层中较亮的颜色。\n颜色加深：使下方颜色变暗，同时让颜色更浓重。\n颜色减淡：使下方颜色变亮，同时让颜色更鲜明。\n强光：比叠加更强烈的对比效果。\n柔光：比叠加更柔和的对比效果，适合柔和的阴影。\n差值：显示上下两色的差异，可用于检查颜色偏差等。\n色相、饱和度、颜色、明度：分别仅将该图层的色相、饱和度、色彩或明度反映到下方图层。\n线性加深：将上下颜色相加后减去基准值，产生更强的变暗效果。\n线性减淡：线性相加上下颜色使其变亮。它与“相加（发光）”是不同的混合模式，图层半透明时“相加（发光）”会更亮。\n亮光：根据上层颜色在加深与减淡之间切换，产生很强的对比。\n线性光：根据上层颜色线性提高或降低亮度。\n点光：根据上层颜色向较暗或较亮一侧替换。\n实色混合：对亮光结果进行阈值化，形成强烈的原色分离。\n排除：比“差值”更柔和的反相与差异效果。\n划分：用上层颜色除下层颜色，可用于提亮校正和强调色差。\n在混合模式列表中，每种模式旁会显示将红、黄、蓝、白、黑叠加在由暗到亮的颜色上的样例（样例下方为半透明叠加时的效果）。';

  @override
  String get helpClippingTitle => '剪贴蒙版';

  @override
  String get helpClippingDesc =>
      '使图层只显示在同一文件夹中下方最近的未剪贴绘画图层的不透明像素范围内。例如在底色图层上方建阴影图层并启用剪贴，阴影只会落在底色范围内。若把放在线稿上方的上色图层剪贴，颜色只会落在描线本身上，因此防溢出时请把底色放在下方。连续剪贴的图层会一起对齐其下方的图层。';

  @override
  String get helpCommonLayerTitle => '公共图层';

  @override
  String get helpCommonLayerDesc =>
      '普通图层按每一帧独立存在，而公共图层则是在多个帧、场景中共享同一内容的图层。像背景这样不随帧变化而移动的元素，无需每帧重新绘制，只需画一次即可。在时间轴上会以专用轨道的形式显示。 可以把普通图层转换为公共图层（在多个帧中持续显示相同内容的图层）的功能。也可以先复制当前显示的图层并合并为一张，再转为公共图层。想反复使用背景等每帧内容相同的部分时，可以省去重新绘制的麻烦。';

  @override
  String get helpAutoFillTitle => '自动上色';

  @override
  String get helpAutoFillDesc =>
      '根据预先制作的“自动上色设置”（各部位的颜色、网点组合），由应用自动为用线条围起来的区域上色的功能。能大幅减少需要反复绘制同一角色的手绘动画中的上色工作量。\n为每个部位（皮肤、头发、阴影等）各添加一个“自动上色用线稿图层”，并在图层三点菜单的“部件设置”中分配部位。在该图层上，只需用没有缺口的闭合线条围出想要上色的区域，无需自己上色。线条有缺口的区域不会被上色，除非为该部位开启“连接断开的线条后填充”。执行自动上色后，被围起来的区域会以部位的颜色上色，颜色画在线稿图层正下方生成的“自动上色图层”上。\n在时间轴界面的三点菜单中选择“执行自动上色”，可以从“仅当前帧”“以场景为单位”“全部帧”“指定帧范围”中选择执行范围。选择“指定帧范围”时，输入数字来指定当前场景的起始帧和结束帧。编号与时间轴上显示的相同，并会按作品记住上次指定的范围。所选范围内的所有自动上色用线稿图层，无论有没有更新标记，都会一次性执行自动上色。在自动上色设置中更改部位的颜色后再次执行，该范围内的填色和线稿都会变为新设置的颜色。如果只想对一个图层执行，请在图层面板中从该图层的三点菜单选择“执行自动上色”。重新绘制线稿或更改部位的颜色后，时间轴和图层面板会显示更新标记，提示需要重新执行自动上色。\n自动上色设置的每个部位都有关于如何处理线稿颜色的设置（指定颜色、与填色相同、颜色描线）。每次执行自动上色时，线稿都会改为此设置的颜色。选择“颜色描线、与线稿融合”后，线稿颜色会按HSL偏移以匹配填充色，使线条不显突兀、自然融合。\n设置越积越多，分配部位时显示的列表就会变长、难以浏览。可以在项目设置（或图层面板的部位分配对话框）中，将列表筛选为只显示本项目使用的设置，让列表更简洁、更易于挑选。\n“填补线稿与填色之间的缝隙”调大后，会填充到线条较淡的边缘下方，描边或线稿颜色与填充色相同时可见的线稿与填色之间的缝隙会变小。\n为部位开启“连接断开的线条后填充”后，当线条的起点和终点没有相接，或线条的末端停在另一条线条前面一点时，也会先把线条的末端按原来的方向和弯曲程度延长，连到碰到的地方再上色。断开的圆会闭合成圆，两条直线会闭合成尖角。延长后碰不到任何线条时，会用直线把缺口连起来。连接的线与画好的线条粗细相同。相距较远的线条不会被连接。连接只用于确定上色范围，线稿不会改变。\n也可以由画线稿的人和决定颜色的人分工合作。画线稿的人在各部件的自动上色用线稿图层中画出范围，勾选“包含自动上色设置”后共享项目。决定颜色的人在收到的项目的自动上色设置中决定部件颜色，执行自动上色后，用同样的方式共享回去。如果此设备上已有相同但内容不同的设置，可以选择“覆盖并更新”或“作为另一个设置添加”。选择“覆盖并更新”后，部件分配保持不变，下次自动上色会使用收到的颜色。内容相同时会直接使用，不会询问，因此无论来回多少次，都无需重新分配部件。用.niafill文件只导入自动上色设置时，也可以同样选择。\n使用“一次分开涂全部部件”时，无需为每个部件单独准备闭合的线稿图层，平时画的线稿即可。运行自动上色时选择它，在头发、皮肤、衣服等部件内部短短描一笔，全部线稿合起来作为边界来区分上色。被发束或褶皱线分开的区域仍算同一部件，线条的小缺口在判断时会被接上。完全没有画边界线的地方可以用“看不见的边界”隔开（不会出现在成品中）。部件的归属会延续到后续帧，不确定的帧会提示检查；在该帧补上标记重新运行，修正会传到前后帧。\n在自动填色设置中，还可以载入背景透明的参考线稿，点按部件所在的位置来设置部件名称和颜色。点按的区域会涂上该部件的颜色，并通过引线在图片旁显示部件名称。\n「一次分开涂全部部件」的边界，在有自动填充用线稿图层的帧中使用包括隐藏图层在内的全部线稿合并结果，在没有的帧中使用显示中的普通图层线稿。不涂的地方可描为「背景」指定。没有放置种子基准帧的场景中的帧会被跳过不涂，请在该场景也放置一次种子并运行。';

  @override
  String get helpOnionSkinTitle => '洋葱皮';

  @override
  String get helpOnionSkinDesc =>
      '将当前编辑帧前后的帧半透明叠加显示，以便边确认动作衔接边绘制。显示张数（前后各几张）在性能设置中调整，颜色·透明度在洋葱皮面板中调整。';

  @override
  String get helpRulerTitle => '标尺';

  @override
  String get helpRulerDesc =>
      '直线、圆、椭圆、透视标尺（使用消失点的透视图法专用标尺）等，用于辅助绘制徒手难以画出的精确线条的功能。放置的标尺会使笔尖自动吸附，即使是没有标尺就难以绘制的具有纵深感的构图也会更容易画出。标尺可以通过操作控制柄进行移动、旋转、调整大小。鱼眼透视标尺是五点曲线透视：在镜头圆内，横线和竖线弯成圆弧，纵深方向的线汇聚到中心。笔画会沿着与开始绘制方向相符的线条，拖动控制柄可移动中心、改变半径（圆右侧的点）和倾斜（圆上方的点）。 线对称、放射对称和旋转对称尺会复制画出的线；曲线尺会引导线条。 直线尺即使在远离标尺的位置也能沿其角度画平行线，椭圆尺可以以同一中心画不同大小的椭圆。 集中线标尺可画出向中心汇聚的集中线。';

  @override
  String get helpFadeTitle => '淡出';

  @override
  String get helpFadeDesc =>
      '让颜色在笔画起点和终点附近逐渐变透明的画笔功能。在从起点开始设定的距离内，不透明度从起始值平滑升到100%；在终点前设定的距离内，从100%平滑降到结束值；中间部分按画笔的不透明度绘制。可以只设置起点、只设置终点，或使用非对称设置。线条粗细不会改变（要让线条变细，请使用入笔与收笔）。描边笔没有淡出。';

  @override
  String get helpTaperTitle => '入笔与收笔';

  @override
  String get helpTaperDesc =>
      '让笔画在起点和终点附近逐渐变细的画笔功能。在从起点开始设定的距离内，粗细从入笔值平滑增加到100%；在终点前设定的距离内，从100%平滑减到收笔值；中间部分按画笔的粗细绘制。颜色和不透明度不会改变。即使使用没有笔压的鼠标，也能画出入笔和收笔都很细的线条。对于粗细随笔压变化的画笔，会让其粗细进一步变细；描边笔则会让包括描边在内的整体形状变细。';

  @override
  String get helpStrokeDecayTitle => '笔画衰减';

  @override
  String get helpStrokeDecayDesc =>
      '与淡出类似，但更接近“墨水逐渐用尽”的表现，绘制得越久颜色越淡或越干涩的效果。可再现毛笔或马克笔持续书写时墨水耗尽般的质感。';

  @override
  String get helpColorMixingTitle => '混色';

  @override
  String get helpColorMixingDesc =>
      '用画笔涂抹时，将同一图层中画笔正下方已有的颜色与即将涂抹的所选颜色混合绘制。不会与下方图层的颜色混合。在画笔设置的「混色模式」中，可选择不混合的「数码」、像颜料般混合并拖拽拾取颜色的「油彩风混色」、叠加所选颜色颜料的「水彩风混色」。水彩风混色中，水分量会改变透感、与下方颜色的融合及晕染程度。';

  @override
  String get helpPressureCurveTitle => '笔压曲线';

  @override
  String get helpPressureCurveDesc =>
      '笔输入设置中的功能，可通过图表自由调整实际笔压强度与画笔粗细、不透明度反映方式之间的关系。无论是希望轻压也能画出粗线的人，还是相反希望必须用力按压才会变粗的人，都能根据自己的用笔习惯细致自定义画感。更改设置后可当场试写确认效果。';

  @override
  String get helpTimelineTitle => '时间轴';

  @override
  String get helpTimelineDesc =>
      '管理动画时间轴的界面。将帧（单张静止图像）排列并像翻页动画一样播放，就形成了动画。文字、图片、视频、音频素材轨道、公共图层轨道、摄像机关键帧也都在同一条时间轴上管理。文字、图片、视频与帧插画之间的前后关系可在“叠放顺序”中按整个场景或指定的帧范围调整。也可以长按项目进行多选，一起移动。';

  @override
  String get helpPlaybackTitle => '播放作品';

  @override
  String get helpPlaybackDesc =>
      '可以在时间轴中播放动画，确认动作。点击画布右上角的时间轴按钮打开时间轴，再点击预览的播放按钮即可开始播放，再次点击会暂停。项目详情页面的预览中也有播放按钮。\n如需保存或分享为视频或 GIF，请使用“导出”。';

  @override
  String get helpSceneTitle => '场景';

  @override
  String get helpSceneDesc =>
      '将一个项目（一段视频）内部按场景（分镜）划分管理的功能。文件夹是以项目为单位进行整理，而场景则用于表现一段视频内部的场景转换。在时间轴的场景标签中可以新增、复制、删除、重命名、重新排序场景。切换到多选模式后，还可以一次性移动、复制或删除多个场景。';

  @override
  String get helpCameraKeyframeTitle => '摄像机关键帧';

  @override
  String get helpCameraKeyframeDesc =>
      '在时间轴上的特定位置记录摄像机的位置、缩放比例、旋转角度的功能。关键帧之间会自动平滑插值，因此可以轻松添加平移（横向移动）或拉近拉远等镜头运动。';

  @override
  String get helpEffectFilterTitle => '演出滤镜';

  @override
  String get helpEffectFilterDesc =>
      '可应用于场景或帧的画面效果（模糊、色调校正、淡入淡出、像素画等）。在不改变手绘画面本身的前提下，作为演出手段调整整个画面观感时使用。绘图滤镜中的色调曲线（预设与强度）、色阶、锐化、USM锐化、暗角（颜色、范围、浓度）、水彩边界、显示器风格也收录在演出滤镜中，可以一次对多个帧施加相同的效果。显示器风格的“闪烁”会让明亮的光带缓缓流过画面，亮度轻微闪动（同一帧的画面始终相同）。像素画也可以选择配色方式（不指定颜色、指定颜色、指定颜色数、从调色板选择）。限制颜色时，单用一种颜色与原色相差较远的地方，会用可用颜色中的两到三种按规则排列（抖动）来接近原色；轮廓处不混色，保持清晰。指定颜色数时，会从占画面大部分的颜色中选取。抖动可以用开关打开或关闭，关闭后用最接近的一种颜色填充。 演出滤镜可以叠加应用多个，其应用顺序依照时间轴上的排列顺序。拖动滤镜列表重新排序后，实际反映到画面上的顺序也会随之改变。 一种演出滤镜，会逐帧改变类似胶片颗粒感的噪点。可以用滑块调整强度、数量（噪点出现的密度）和颗粒大小。回到同一帧时噪点形态相同（拖动时不会闪烁），播放时颗粒则会呈现出跳动的效果。 用来表现画面中降雨的演出滤镜。可以用滑块调整降雨强度（雨滴数量）、速度、雨滴大小和风向角度。每滴雨都会随着帧数推进以恒定速度持续下落，呈现自然的降雨效果。 动态噪点可以选择种类（胶片颗粒、电视雪花、彩色噪点、老电影、故障风）。此外还有一边变化形状一边流动的雾、带着纵深感飘落的雪·花瓣·彩纸、缓缓上升并闪烁的光点，以及让画面摇曳的热浪。它们的动作由帧编号决定，因此同一帧的画面始终相同。 使用自定义散布，可以选择喜欢的图片，并设置密度、速度、方向、随机度、明灭、摇摆、大小、旋转、出现范围、寿命、重力、风和颜色变化。设置可以命名保存，也可以通过分享卡传递。 关闭移动后只会在原地摇摆和明灭。应用时命名保存后，会加入演出滤镜列表，下次可以直接选用。 每项设置都可以开启或关闭，关闭时数值会保留。已保存的自定义散布可以在列表菜单中复制、编辑、重命名或删除。色调调整的饱和度、明度、对比度和辉度均为-100～100；辉度调整的是画面转为黑白时的明亮程度（辉度），会在保持黑色不变、保留色相的同时变亮或变暗，鲜艳的颜色会一边向白色靠近一边提高辉度。 淡入、淡出、色调调整、二值化、质感变换、积墨、VHS噪点也可作为演出滤镜选择。演出滤镜添加列表中没有单独的棕褐色或单色项目。';

  @override
  String get helpEndCardTitle => '片尾标记';

  @override
  String get helpEndCardDesc =>
      'NIARIM 片尾标记是 MP4、WebM 和 AVI 末尾的 5 秒标志，制作过程视频也会添加。GIF 则在角落加入小的 NIARIM 图标和应用名称。片尾标记权益有效时可按作品切换显示。到期后仍保留设置。';

  @override
  String get helpAutoSaveTitle => '自动保存';

  @override
  String get helpAutoSaveDesc =>
      '编辑时会自动保存，最多保留 3 个版本。作品文件损坏时，会自动从最新的可读取自动保存恢复。在保存列表中可切换自动保存与手动保存（存档槽或存档树），选择要读取的版本。';

  @override
  String get saveDataManualTab => '手动保存';

  @override
  String get saveDataAutosavesEmpty => '此作品还没有自动保存版本。';

  @override
  String projectAutosaveRecovered(String time) {
    return '作品文件已损坏或找不到，因此已从最新的自动保存（$time）恢复。也可以选择其他保存数据来读取。';
  }

  @override
  String get projectAutosaveRecoveredTitle => '无法打开作品文件';

  @override
  String get projectAutosaveRecoveredContinue => '以此内容继续';

  @override
  String get autosaveRecoveryChooseData => '选择要读取的数据';

  @override
  String get helpSaveSlotTitle => '存档槽';

  @override
  String get helpSaveSlotDesc =>
      '在固定数量的存档槽中，由自己选择保存位置进行保存的方式。存档槽的数量由设置决定（低画质5个、中画质10个）。由于每次都需要自己选择要覆盖的存档槽，适合“想保留这个时间点的状态”这类管理方式。';

  @override
  String get helpSaveTreeTitle => '存档树';

  @override
  String get helpSaveTreeDesc =>
      '每次保存都会创建一个新的存档点，并可以从过去的存档点分支出另一段历史（分叉）的保存方式。没有数量上限，适合“想回到那个版本后再尝试另一种展开”这类用法。界面上存档点会以从下往上生长的树状图形式显示。';

  @override
  String get helpFolderTitle => '文件夹';

  @override
  String get helpFolderDesc =>
      '将项目（作品）分组整理的功能。支持多层级，也可将同一作品的多集或系列一起管理（例如在「作品名」文件夹中排列「第1集」「第2集」…等项目）。想在单个视频内划分场面时，请使用时间轴画面场景标签页中的「场景」功能，而不是文件夹。';

  @override
  String get helpTrashTitle => '回收站';

  @override
  String get helpTrashDesc =>
      '已删除项目暂时移动到的地方。在被彻底删除之前，都可以从这里恢复。可以在设置中指定自动删除的天数（关闭/30天/60天/90天）。';

  @override
  String get helpShareTitle => '共享（.niashare）';

  @override
  String get helpShareDesc =>
      '用于将项目传递给他人（或自己的其他设备）的专用共享文件格式。接收方打开此文件后，会复制并添加到自己的项目列表中。共享源的.niashare文件本身不会被更改。如果项目使用了自动上色设置，创建文件时勾选“包含自动上色设置”，即可一并传递设置。';

  @override
  String get helpTransferTitle => '数据迁移（.niatra）';

  @override
  String get helpTransferDesc =>
      '将设置、素材、画笔、自动上色设置、主题、调色板（取色器、像素画专用）等整个应用环境一次性转移到其他设备的功能。可以通过复选框单独选择要转移的项目，还可以选择性地一并包含制作中的项目（所选项目会连同素材、字体一起完整转移）。如果只想传递单个项目，也可以改用“共享（.niashare）”。';

  @override
  String get helpVideoExportTitle => '视频导出（MP4/WebM/GIF/AVI）';

  @override
  String get helpVideoExportDesc =>
      '支持导出 MP4、WebM、GIF 和 AVI。免费版最多只能将作品延长至 90 秒。完整导出超过90秒的作品需要 Premium 会员或时长延长权益。你也可以导出开头90秒。 更改导出帧率会保留原播放时长。导出前可以确认正片长度和是否有片尾标记。时间轴上的音频和视频素材的声音会放入 MP4、WebM 和 AVI（GIF 无声音）。';

  @override
  String get helpTransparentWebmTitle => '透明WebM';

  @override
  String get helpCommunityTitle => '作品广场';

  @override
  String get helpCommunityDesc =>
      '可以将动画、插画作品以YouTube视频的形式发布到社区，并浏览其他用户的作品。可以切换“最新”“排行榜”“关注”“搜索”“已收藏”五个标签页。在“搜索”标签页中可以按作品标题或投稿者名称搜索，切换到标签搜索模式后可按标签筛选作品。标签不仅投稿者本人，其他用户也可以自由添加或删除（投稿者锁定的标签只能由投稿者本人解锁）。在作品详情页面点击标签并选择“搜索此标签”，即可找到相同标签的作品。\n点击作品卡片会打开可拖动、可调整大小的悬浮预览窗口，可以在继续操作其他界面的同时观看。点击“详情”按钮可打开作品详情页面（投稿者、发布日期、标签编辑、收藏、推荐等）。点击投稿者名称旁的“关注”按钮即可将其加入关注列表，“关注”标签页会按从新到旧的顺序汇总显示该作者的作品。仅本人可查看关注的用户列表、粉丝列表和已收藏的作品列表。其他用户只能看到关注数和粉丝数。关注、收藏或推荐时，系统不会向对方发送有关该操作的单独通知。除自己发布的作品外，都可以用“推荐”按钮推荐；当关注的作者推荐了他人的作品时，该作品也会以“发布日期”和“推荐日期”中较新的一方为基准，混入“关注”标签页中显示（卡片上会显示“○○推荐了”）。收藏的作品会汇总显示在作品广场的“已收藏”标签页中，也可以在自己的投稿者页面的“收藏”标签页中查看。你可以举报作品和用户。隐藏只影响自己的显示，屏蔽则会在登录作品广场期间，让双方都看不到对方的投稿。在标签页下方的切换中选择“竖屏”后点按作品，即可从该作品开始以“竖屏模式”播放，向上滚动切换到上一个作品，向下滚动切换到下一个作品。\n每日可发布的作品数量有上限，免费会员每天1个，Premium 会员每天3个。点击列表上方的“显示筛选”按钮，可以隐藏“包含生成式 AI 图像或视频”的作品。在界面右上角的“隐藏设置”按钮（带斜线的眼睛图标）中，可以通过“新增”逐条登记只匹配作品标题的隐藏标题关键词，以及只匹配作品广场标签的隐藏标签。可用编辑图标修改或垃圾桶图标删除，无需输入逗号或 #。这些筛选适用于“最新”“排行榜”“关注”（含推荐）、竖屏模式、投稿者页面、作品详情和收藏。“包含生成式 AI 图像或视频”由投稿者在发布时自行声明，发布后也只有投稿者本人可以更改（可在“我的投稿”或作品详情页面中更改）。在 YouTube 上删除视频或设为私享的作品，也会从作品广场中隐藏（通常在一天内）。设为私享的视频在 YouTube 上恢复为公开或不公开列出后，作品会重新显示。删除了视频的作品会在几天内从作品广场中删除，且无法恢复。 发布者可以为自己的每部作品登记标签屏蔽词，之后任何人都不能添加包含该词语的标签（可在作品设置画面中登记和删除）。';

  @override
  String get helpRankingPeriodTitle => '排行榜统计期间';

  @override
  String get helpRankingPeriodDesc =>
      '排行榜按每个期间内新增的收藏数或推荐数决定名次。每日为日本时间0时至24时，每周为周一0时至周日24时，每月为1日0时至月末24时，每年为1月1日0时至12月31日24时。期间内每新增一个收藏或推荐，名次都会实时变化，并在期间结束时确定最终名次。任务判定也以这一最终名次为准。累计为全部期间的总数。收藏数和推荐数都可以切换每日、每周、每月、每年和累计。';

  @override
  String get helpGrievanceOfficerTitle => '投诉处理负责人（Grievance Officer）';

  @override
  String get helpGrievanceOfficerDesc =>
      '如对作品广场中的作品、评论等内容有投诉，请使用应用内的举报功能，或发送邮件至投诉处理负责人 Mizuki Nakura：support@miranima-studio.com。请写明作品名称或URL以及投诉理由。我们将在收到后24小时内确认受理，并在7天内告知处理结果。';

  @override
  String get helpWatermarkEntryTitle => '水印';

  @override
  String get helpWatermarkEntryDesc =>
      '可以添加自己的签名或标志。添加或编辑需要水印权益。到期后仍可导出已放置的水印。';

  @override
  String get helpPremiumEntryTitle => 'Premium';

  @override
  String get helpPremiumEntryDesc =>
      'Premium在Android版（Google Play）为每月550日元、每年5,500日元（含税）。Windows版目前不提供Premium购买。在Android版购买的Premium，用同一Google账号登录Windows版也可使用。最大时长特典有效期间，可制作·导出最长2小时。到期后作品仍保留，可导出反映了色彩校正等的前90秒。片尾标记由导出开始时的特典决定。免费版的MP4·WebM·AVI末尾会附5秒片尾标记，GIF角落会小小放入NIARIM图标与应用名。';

  @override
  String get helpPremiumExpiryTitle => '权益到期后';

  @override
  String get helpPremiumExpiryDesc =>
      '完整导出超过90秒的作品需要 Premium 会员或时长延长权益。你也可以导出开头90秒。 添加和复制帧时适用 90 秒上限。编辑记录仍在时，可以通过撤销与重做恢复已删除的帧。片尾标记权益到期后，新导出的 MP4、WebM 和 AVI 末尾会添加 5 秒 NIARIM 标志。GIF 和已导出的文件不受影响。导出开始时的条件适用到处理结束。已放置的水印、已应用的调色和自动操作结果都会保留。再次运行已保存的自动操作需要有效权益。';

  @override
  String get helpOpalRewardsTitle => '欧泊与奖励';

  @override
  String get helpOpalRewardsDesc =>
      '完成任务、观看广告即可积攒欧泊，并用来兑换权益。打开“欧泊与奖励”。查看余额和获取欧泊需要使用 Google 账号登录。Premium 会员也能积攒欧泊。\n在“任务”标签页中，可通过“领取”或“全部领取”领取已达成任务的奖励。“累计登录奖励”可领取每日的欧泊，以及按累计登录天数发放的奖励。“每周·每月任务”按一周或一个月内的登录天数达成；“作品广场停留任务”按日本时间统计作品广场的打开时长（无需播放或操作）。此外还有发布作品、收藏、推荐、关注者和收藏榜的任务。\n在“看广告赚欧泊”标签页中，可观看激励广告积攒欧泊。可播放的次数会因广告库存等而不同。在“兑换权益”标签页中选择权益和期限后，会显示所需欧泊的合计，点击“用欧泊兑换”即可兑换。也可以选择“全功能组合包（与 Premium 会员内容相同）”。兑换前可通过“查看重复与有效期”确认权益是否重复以及有效期。获得和使用的欧泊可在余额区域的“欧泊记录”中查看。\n在“看广告赚欧泊”和“兑换权益”标签页的余额区域，可用“刷新余额”重新读取余额。通过“输入兑换码”输入兑换码即可领取欧泊（不区分大小写、空格和连字符）。在“礼物箱”中可以领取运营方发放的礼物。\n“手机×Windows联动任务”中，在手机版和Windows版中用同一账号登录后，可领取一次欧泊。Windows版没有激励广告标签页，但任务和权益兑换的使用方式相同。';

  @override
  String get helpPerformanceSettingsTitle => '性能设置';

  @override
  String get helpPerformanceSettingsDesc =>
      '可根据设备性能从低画质、中画质、高画质预设中选择，也可逐项单独设置（自定义）。除保存方式、运行速度、洋葱皮、倾斜检测外，撤销次数、回收站自动删除等影响应用容量与运行负载的设置也都集中在这里。';

  @override
  String get helpMaterialClipTitle => '素材片段（文字、图片、视频、音频）';

  @override
  String get helpMaterialClipDesc =>
      '放置在时间轴文字、图片、视频、音频轨道上的片段。长按左右拖动片段本身可移动其起始位置，上下拖动可移到另一行，拖动两端的手柄可改变使用范围（长度）。素材每次添加都会放到最下面的一行。上下拖动行名左侧的手柄可交换行，点击名称右侧的笔可更改行名。点击文字、图片、视频片段，会在预览下方打开编辑面板：可修改文字内容、字体、颜色、描边，位置、缩放、X轴／Y轴／Z轴旋转、不透明度（也可在预览上拖动，添加关键帧即可产生动画），蒙版（矩形、椭圆、羽化、反转）以及所在行，也可在此复制或删除。音频片段在详情面板中调整音量和淡入淡出。';

  @override
  String get helpGestureSettingsTitle => '手势设置';

  @override
  String get helpGestureSettingsDesc =>
      '可以将撤销/重做、跳转帧、取色等操作分配给双指点击、三指点击、双指滑动或长按。数位笔按键（在支持的触控笔上）也可以单独分配操作。想不打开菜单就立即调出常用操作时很方便。 也可分配给四指以上点按。当长按设为吸管时，绘制中手指停住长按即可拾取该处颜色（长按吸管）。';

  @override
  String get helpBucketDetailSettingsTitle => '油漆桶填充详细设置';

  @override
  String get helpBucketDetailSettingsDesc =>
      '在设置界面的“油漆桶填充”中可以调整容差（点击位置的颜色相差多少仍视为同一区域）、扩展px（填充区域向边界外扩展多少以填补线稿的缝隙）以及潜入线条下方（不覆盖线稿本身，而是把扩展部分合成到已有像素的背后，从而保持线条外观不变）。开启“连接断开的线条后填充”后，当线条的起点和终点没有相接，或线条的末端停在另一条线条前面一点时，也会先把线条的末端按原来的方向和弯曲程度延长，把缺口连起来再填充。当线稿有细小缝隙或填色感觉不完整时，调整这些设置能让效果更稳定。';

  @override
  String get helpStampToolTitle => '图章工具';

  @override
  String get helpStampToolDesc =>
      '像画笔一样把已注册的图像放到画布上，可重复使用速度线、背景图案和小道具而无需重新绘制。像素模式使用与像素画滤镜相同的处理，在像素化和减色时保持清晰的透明边界。马赛克是独立效果，不用于图章像素模式。图章面板还可调整旋转角度和大小。';

  @override
  String get helpToneFillTitle => '网点上色';

  @override
  String get helpToneFillDesc =>
      '在填充桶工具的设置中把纯色填充切换为网点填充，就能用选中的网点、线条等网点图案进行填充。还提供像素模式专用的方格纹、格子纹网点，可以做出符合像素画质感的上色效果。荷叶边、针织纹理、连裤袜等手绘起来很费工夫的细致花纹也能轻松画出。还可以自制原创网点并添加使用，或与其他用户分享。 网点列表按网点、线条、织物图案和像素图案分组。像素抖动的名称会显示颗粒粗细、矩阵大小和覆盖率。';

  @override
  String get helpPixelModeTitle => '像素模式';

  @override
  String get helpPixelModeDesc =>
      '画笔、字体、图章各自都提供的设置，开启后会去除抗锯齿，呈现清晰的像素画风轮廓。想特意做出老游戏般的质感，或想营造低分辨率效果时使用。配色方式可从“不指定颜色”“指定颜色”“指定颜色数”“从调色板选择”4种中选择，也可以使用像素画专用调色板。';

  @override
  String get helpHomeScreenTitle => '主页';

  @override
  String get helpHomeScreenDesc =>
      '启动应用后首先显示的画面，可切换项目、作品列表、共享、回收站各标签页。也可通过搜索按项目名筛选。在项目标签页中可选择新建项目或新建文件夹。';

  @override
  String get helpNewProjectTitle => '新建项目';

  @override
  String get helpNewProjectDesc =>
      '在创建项目前，统一设定画布尺寸、fps、时长（以秒为单位，之后会与时间轴上的帧数增减联动）、绘制区域（可以在导出范围之外多画一些的设置）、要使用的自动上色设置等。';

  @override
  String get helpThemeSettingsTitle => '主题设置';

  @override
  String get helpThemeSettingsDesc =>
      '可从28种内置主题预设中选择应用整体配色。预设颜色并非固定：在颜色自定义中，可用取色器自由更改并组合7种基本颜色（强调色、文字、按钮文字、面板背景、菜单背景、更新标记、警告）。在「颜色详细设置」中还可单独指定强调文字、菜单文字、选中颜色和选中文字。更改后的颜色可保存为主题，也可通过文件传递。标题·项目名用字体与说明文用字体是分开的，可在保持易读的同时享受换装。';

  @override
  String get helpWorkspaceSettingsTitle => '工作区设置';

  @override
  String get helpWorkspaceSettingsDesc =>
      '可集中设置左手模式（左右翻转停靠面板）、抓手工具显示条件等。Android版的PC/DeX模式手动切换也在这里。Windows版始终是PC布局，没有切换到手机模式的选项。可按使用设备与惯用手调整为易于作业的布局。';

  @override
  String get helpPenSettingsTitle => '笔输入设置';

  @override
  String get helpPenSettingsDesc =>
      '除了数位板、数位屏的压感曲线外，这个设置界面还能把切换橡皮擦、取色器等操作分配给支持的触控笔侧面按键。防抖的强度也可以在这里调整，所有画笔都使用相同的强度。';

  @override
  String get helpMaterialListTitle => '素材列表';

  @override
  String get helpMaterialListDesc =>
      '可以统一查看项目中使用的图片、视频、音频素材的界面。放置在时间轴上的素材的原始文件都汇集在这里。';

  @override
  String get helpFrameOperationsTitle => '帧操作';

  @override
  String get helpFrameOperationsDesc =>
      '在帧列表中，除了新增、复制、删除之外，还可以在多选模式下一次性移动、复制、删除多个帧。增加保留格数可以让同一帧持续显示多个格子（即所谓的“停格”），从而在动作较少的镜头中节省作画张数。在画布的帧列表中长按某一帧，即可复制、删除该帧或更改其保持格数。';

  @override
  String get helpSceneOperationsTitle => '场景操作';

  @override
  String get helpSceneOperationsDesc =>
      '在时间轴的场景标签页中，可以新增、复制、删除、重命名、重新排序场景。切换到多选模式后，还可以一次性移动、复制、删除多个场景。';

  @override
  String get helpQuickToolManagementTitle => '快捷工具管理';

  @override
  String get helpQuickToolManagementDesc =>
      '登记一组常用工具组合，只需一次点击即可依次切换。长按或向上滑动可打开管理弹窗，编辑已登记的内容和顺序。';

  @override
  String get helpTransformSelectionTitle => '变换选区';

  @override
  String get helpTransformSelectionDesc =>
      '用选择工具圈出的区域，可以在画布左下方的“移动”“缩放”“旋转”按钮中选择模式，然后在选区内拖动进行变形。适合用来调整误画部分的位置，或只放大强调某一部分。按同一栏的“全选”会把当前图层整体变成选区，因此整个图层的移动、旋转、缩放也可以用同样的方式完成（原先独立的“变换工具”已整合到这里）。如果想单独拖动各个网格点做出更自由的变形，请使用同一栏的“自由变形”“网格变形”。';

  @override
  String get helpGradientAutofillTitle => '渐变上色（自动上色设置）';

  @override
  String get helpGradientAutofillDesc =>
      '自动上色设置的每个部位不仅可以使用单色，还可以设置渐变。可拖动的对称控制点让你直观地调整渐变的范围和角度。每个部件还可以设置“用指定颜色描边”。勾选后，会在填色范围的最外侧（紧贴线稿的部分）画出指定颜色和粗细的线条。描边颜色可通过取色器自由选择，粗细可通过滑块、±按钮或点击数字直接输入来调整。设置项上方会显示预览，可以在实际执行自动上色之前确认颜色和粗细。';

  @override
  String get helpColorPickerTitle => '取色器';

  @override
  String get helpColorPickerDesc =>
      '可在同一界面中切换HSV与RGB来选色的取色器。调色板功能可保存、调用正在使用的配色组合。调色板也可以通过文件导出或二维码与其他设备共享。';

  @override
  String get helpUndoSettingsTitle => '撤销次数设置';

  @override
  String get helpUndoSettingsDesc =>
      '在性能设置中可以调整撤销能回溯的操作次数。次数越多越能放心地反复尝试，但也会占用更多内存；在低性能设备上减少次数可以让运行更轻快。';

  @override
  String get helpBrushFavoriteTitle => '星标画笔';

  @override
  String get helpBrushFavoriteDesc =>
      '点击画笔列表中画笔上的星形图标即可加星标或取消星标（与应用内其他星标功能——自动上色设置、图章、字体、绘图滤镜等——操作方式相同）。列表顶部的星形图标还可以筛选为仅显示星标项目。已加星标的画笔不会被误删。';

  @override
  String get helpCustomBrushTitle => '自定义画笔';

  @override
  String get helpCustomBrushDesc =>
      '在画笔列表中长按预装画笔并选择“复制”，即可基于它创建专属自定义画笔。复制后的画笔可以自由编辑粗细、不透明度、硬度、旋转、密度、散布、模糊半径等参数，不需要时也可以删除（预装画笔本身无法编辑或删除）。用画布上的滑块调整的粗细和不透明度会按画笔分别记住，预装画笔也一样，并可以从列表的菜单恢复为默认值。还可以用文件夹分类，或用星形图标加星标。';

  @override
  String get helpLayerFolderTitle => '图层文件夹';

  @override
  String get helpLayerFolderDesc =>
      '可以把多个图层整理到文件夹中的功能。即使是部位较多的插画，也能让图层面板保持清晰易看。剪裁无法跨文件夹套用，如果要使用剪裁，建议把相关图层放在同一个文件夹内。';

  @override
  String get helpSelectionLayerTitle => '选择图层';

  @override
  String get helpSelectionLayerDesc =>
      '固定在图层面板最上方的特殊行，是用来绘制选区本身的图层。可以用画笔、橡皮擦或油漆桶对选择工具创建的范围进行补充绘制或擦除。点击该行右侧的按钮可以使用“重置选区”和“反转选区”。只能对其应用会改变选区本身形状的绘制滤镜（高斯模糊、镜头模糊、鱼眼镜头、眼镜断层、像素画、马赛克）。无法从添加菜单中添加，只会有一个。其他图层的菜单中有“从图层创建选区”，可根据该图层上已绘制的部分创建选区。';

  @override
  String get helpLayerMultiSelectTitle => '图层多选、批量操作';

  @override
  String get helpLayerMultiSelectDesc =>
      '使用图层面板的选择模式，可以用勾选框一次选中多个图层进行合并或批量删除。合并只能在普通图层、自动上色用线稿、自动上色图层之间进行（公共图层、文件夹、时间轴素材不能合并）。';

  @override
  String get helpDrawingAreaTitle => '作画区域';

  @override
  String get helpDrawingAreaDesc =>
      '可以在比导出范围更大的区域内作画的设置。画布上会显示表示导出范围的红色边框，画到边框外的部分不会被导出，但可以为之后用推拉镜头等运镜方式调整所展示的范围留出余地。在新建项目时设置放大倍率。';

  @override
  String get helpCanvasBackgroundTitle => '画布背景色';

  @override
  String get helpCanvasBackgroundDesc =>
      '可以设置项目画布的背景色。使用透明导出（透明WebM）时背景色不会影响导出结果，但可以改成自己喜欢的颜色，方便作画时查看。';

  @override
  String get helpProjectDetailTitle => '项目详情页面';

  @override
  String get helpProjectDetailDesc =>
      '可以在一个页面中集中查看、编辑项目名称、缩略图、星标状态、要启用的自动上色设置筛选等项目相关设置。存档树的入口也在这里。';

  @override
  String get helpWatermarkEditTitle => '重新编辑水印';

  @override
  String get helpWatermarkEditDesc =>
      '可在时间轴的公共图层轨道调整角度、大小、不透明度及显示范围。到期后，已放置的水印仍会保留在作品及导出文件中。更改设置需要有效权益。';

  @override
  String get helpAudioClipTitle => '音量调整';

  @override
  String get helpAudioClipDesc =>
      '放置在时间轴上的音频片段，可以在详情面板中调整音量、淡入、淡出的秒数。可用来调整音效和背景音乐的音量平衡，或让曲子的开头、结尾更加顺滑。';

  @override
  String get helpPenSubToolTitle => '笔';

  @override
  String get helpPenSubToolDesc =>
      '长按笔工具，可以从普通绘图切换到网点填充或图章放置等子工具。无需每次切换工具，就能用同一支笔在多种作业之间来回操作。';

  @override
  String get helpTiltDetectionTitle => '倾斜检测';

  @override
  String get helpTiltDetectionDesc =>
      '利用支持的触控笔的倾斜信息，在笔尖倾斜放倒时让线条变粗或变淡，重现更接近实际画具的书写手感的设置。可以在性能设置中开关。';

  @override
  String get helpFontImportTitle => '导入字体';

  @override
  String get helpFontImportDesc =>
      '可以直接导入设备内的字体文件来使用的功能。可在设置界面字体管理的“导入”标签页中添加。想使用未公开发布的自制字体或已购买的商用字体时可以使用此功能。';

  @override
  String get helpExportScreenTitle => '导出界面';

  @override
  String get helpExportScreenDesc =>
      '可选择形式（MP4·WebM·GIF·AVI）、导出范围、大小·画质。在「预设」中可选择「标准」「高画质」「自定义」，「自定义」可调整FPS。还可将帧导出为连号PNG图片。导出视频·图片时会显示进度，也可中途取消。所需时间因设备性能而异。导出的作品可在主页「作品列表」中按项目名查找。想保存到照片应用或用其他应用打开时请选择「分享」。';

  @override
  String get helpDrawingFilterTitle => '绘图滤镜';

  @override
  String get helpDrawingFilterDesc =>
      '直接应用于所选图层的滤镜（演出滤镜作用于整条时间轴或整个场景，而绘图滤镜按图层生效）。内置28种滤镜：高斯模糊、镜头模糊、动漫风格、色调曲线、色阶、描边、锐化、USM锐化、暗角、复古动漫、老电视、二值化、鱼眼镜头、色差、眼镜断层、像素画、质感变换、背景融入、积墨、自动线稿、棱镜、反色、马赛克、噪点、球体阴影、水彩边界、显示器风格和明度对齐。水彩边界只会让工作图层上涂色部分的边缘聚集颜色并加深，就像干了的水彩（边缘以内保持涂色时的样子；开启“颜色交界处也添加”后，相邻颜色的交界处也会出现边缘）。显示器风格会让画面看起来像隔着显示器观看。“像素大小”较小时为电脑显示器或电视的细密像素，较大时为演唱会现场大型LED屏幕的圆形光点。“观看距离”越近，光点与间隙越清晰；越远，光点越融为一体，明亮处的光扩散得越广。动漫风格会减少颜色数，并在相邻颜色之差达到“颜色差阈值”以上的边界上，于较暗的一侧画出“边界线粗细”的线（线稿的线条不会变粗）。棱镜会把图层上每个形状分别涂上彩虹六色（红、绿、青色、蓝、紫、红）并模糊，再把图层设为线性减淡。先在单独的图层上用深色画出细小的叶片状形状再使用，画面上就会出现柔和的彩虹光痕（模糊量与一般的高斯模糊采用相同标准）。球体阴影会在椭圆形光的内侧叠加光色、外侧叠加阴影色，且只加在已绘制的地方（光的位置和大小也可以在画布上拖动调整）。描边不会改写原图层，只会把结果绘制到新图层。眼镜断层只对用面板的“画笔”“填充桶”在画布上涂抹的范围（可用“橡皮擦”修改）施加类似强力眼镜镜片的局部变形（如果有选区或选择图层，会从该范围开始）。画布上有选区时，绘图滤镜只应用于选区内。像素画还可选择配色方式（不限制、指定颜色、指定颜色数或从调色板选择）。限制颜色时，单用一种颜色与原色相差较远的地方，会用可用颜色中的两到三种按规则排列（抖动），使其更接近原色；轮廓处不混色，保持清晰。指定颜色数时，会从占画面大部分的颜色中选取。抖动可以用开关打开或关闭，关闭后用最接近的一种颜色填充。大小可在“指定色块大小”（1～100共100级）和“指定点数”（横向、纵向点数滑块，最左为1，最右为画布尺寸）之间切换，横向和纵向会在保持画面宽高比的同时一起变化，两种指定方式也会联动。两种方式下点都保持正方形，不会产生半透明的边缘。 自动线稿会在画布上的预览上叠加显示临时矢量控制点，可在应用滤镜前直接编辑。可以一边缩放、移动、旋转画布，一边微调。拖动控制点时只移动该点。选择“应用”右侧的“添加控制点”后点击线条可添加控制点，选择“删除控制点”后点击控制点可将其删除（两者都未选择时点击控制点，会先确认再删除）。编辑后的形状会直接用于最终应用结果，控制点的移动、添加和删除也可以用滤镜编辑的撤销、重做逐一恢复。 色调曲线中，轻点曲线上的空白处可添加点，拖动点可移动，长按可删除；R、G、B 各颜色的曲线在 RGB 曲线之后生效。色阶也可按 R、G、B 分别调整，伽马可改变中间调的亮度。描边的“向内延伸”可将边缘扩展到原轮廓内侧，描边的新图层会放在原图层的正下方。色差可指定将偏移分配到 X（横向）、Y（纵向）、Z（从中心向外）各多少。鱼眼镜头的中心和半径也可以在画布上拖动 ＋ 和圆上的手柄来更改。暗角会柔和地压暗整个画布的四个角（没有绘画的透明处也会有阴影）。可用“范围”调整从四角向中心压暗到多远，用“浓度”调整四角的暗度。眼镜断层像真正的高度数眼镜一样，让透过镜片看到的景物朝镜片中心均匀缩小（负值，近视用）或放大（正值，远视用），并在镜片边缘使轮廓错开成台阶状。积墨只积在线条以“最大角度”或更小角度相交处（初始值90°时为锐角和直角：V字、交叉的窄侧、T字、方角）的夹角内侧，更宽的角不积：在相交点从线条边缘起为“中央宽度”，再朝“范围”的末端笔直变细，末端为0px，平滑地收成尖端（即使加大“中央宽度”，也不会鼓出连接两侧积墨末端的直线之外，最宽时中间也是平的）；若线条在范围内中断，该线条上的积墨会以中断处为终点细到0px（每条线的长度可以不同），此时两处积墨仍会在夹角的正中相接，距两条线的宽度相同（较长线条的积墨从那里再细到范围的末端）。自动线稿沿草稿线条的中心描出细线。靠得很近的线条只要中间有一点空隙，就仍画成两条线，只填补线条内部的小白点。两条线靠拢并贴在一起的地方，不会在中间画成一条线，而是像草稿一样两条线逐渐靠近并合在一起。线条交叉或重叠的地方，也会像草稿一样让每条线照原样延续（不会在交点处折弯，重叠的两条线也不会融成一条）。以较浅角度斜向交叉的线也会笔直地穿过交叉处，仅相互接触的线（例如沿着头部画的头发轮廓）则各自留在自己的一侧，仍是分开的线。眼睛之类的点会画成实心的点。比“草稿线宽”短的分叉不绘制。“起笔收笔”可以用开关打开或关闭，关闭后线条直到末端都保持相同粗细。背景融入以混合模式“强光”叠加背景的光与影（影子的颜色不是黑色或灰色，而是把背景中阴影部分的颜色压暗后的颜色）。周围的颜色以“叠加”覆盖整幅画来统一色彩方向，从下方反上来的光和周围的反射光以“滤色”加入，霓虹灯之类的强烈有色光以“相加（发光）”加在轮廓上。“匹配背景的明暗与色调”会把比背景过亮或过于鲜艳的颜色拉回背景的范围，并让暗部、中间调、亮部分别带上背景中相同明度的色调（线稿的黑色保持不变）。“模糊程度”是取色前模糊背景的程度。色调调整可以分别以-100～100调节饱和度、明度、对比度和辉度。明度会对包括黑色在内的所有颜色做加减，而辉度调整的是画面转为黑白时的明亮程度（辉度），因此黑色仍为黑色，可以在保持色相的同时变亮或变暗（-100为黑色，+100为辉度2倍）。鲜艳的颜色会一边向白色靠近一边提高辉度，不会停在上限而继续变亮。明度对齐会尽可能保留色相和色彩，把整幅画的辉度对齐到所设定的基准辉度；降低应用量会保留更多原来的辉度，饱和度可以调整色彩的浓淡。质感变换的“自动立体”默认关闭，颜色随原画的明暗变化，阴影保持原样；开启后会根据形状自动添加立体感和阴影。 色调调整不在这28种列表中，请从画布的「色调调整」面板和演出滤镜使用。噪点中包含胶片颗粒、彩色噪点、VHS噪点等种类。';

  @override
  String get helpLayerKeyframeTitle => '图层关键帧（分部件动画）';

  @override
  String get helpLayerKeyframeDesc =>
      '按帧设置每个图层的位置、缩放、旋转，关键帧之间会自动插值。摄像机关键帧移动的是整个画面，而这个功能只移动单个图层。由于自动上色的每个部件都会生成为独立的图层，因此可以直接用它来做分部件动画（只动一只手臂、只让嘴巴开合等）。每个关键帧还可以单独设置“匀速”“缓入”“缓出”“缓入缓出”“弹跳”这类缓动（与下一个关键帧的衔接方式），不仅限于单调的匀速移动，还能表现出弹跳般的动作。在时间轴模式的“动画（关键帧）”按钮中选择目标图层来设置。图层本身的画面内容不会改变，只是显示位置发生变化的非破坏性变形。此功能只影响时间轴的显示（预览、导出），不会影响画布模式下的实际作画。 除位置·缩放·旋转外，不透明度、锚点、倾斜以及X轴/Y轴旋转也可用关键帧驱动。缓动还包括保持数值到下一关键帧再切换的「保持」，以及稍微过冲再返回的种类。';

  @override
  String get helpLayerGroupTitle => '图层分组（把多个部件一起移动）';

  @override
  String get helpLayerGroupDesc =>
      '用同一组关键帧把多个图层一起移动的功能。例如“手臂”由皮肤、袖子两个自动上色部件组成时，把这两个图层分到同一组后，只需一次关键帧操作就能让它们一起移动。在图层面板中多选（勾选框）图层，再点击底部工具栏的“分组”图标即可创建。分组的运动会叠加在每个成员图层自身的关键帧（如果设置了的话）之上，因此可以把分组整体的运动和单个图层的微调结合起来使用。一个图层同一时间只能属于一个分组。';

  @override
  String get tipsScreenTitle => '使用技巧';

  @override
  String get tipsSearchHint => '搜索技巧...';

  @override
  String get tipsCategoryVideo => '视频制作技巧';

  @override
  String get tipsCategoryEfficiency => '提高制作效率的技巧';

  @override
  String get tipsCategoryDrawing => '让作画更流畅的技巧';

  @override
  String get tipsCategoryEffects => '演出与收尾的技巧';

  @override
  String get tipsCategoryExport => '导出与操作技巧';

  @override
  String get tipsClipDuplicateTitle => '时间轴上的素材也能复制、移动、删除';

  @override
  String get tipsClipDuplicateDesc =>
      '点击图片、视频或音频素材可打开详情面板。点复制图标即可复制，点删除图标即可删除。长按素材并拖动，可以移动它开始出现的位置。反复使用同一段音效，或把同一张图片放到其他场景时很方便。';

  @override
  String get tipsTextCaptionTitle => '用文字工具添加字幕';

  @override
  String get tipsTextCaptionDesc =>
      '使用文字工具可以逐帧放置字幕或注释文字。将字体切换为像素模式，还能为文字营造出复古游戏般的质感。';

  @override
  String get tipsAutofillPresetTitle => '按部位预先登记自动上色设置';

  @override
  String get tipsAutofillPresetDesc =>
      '按皮肤、头发、衣服等部位预先登记好含阴影的自动上色设置，只需画好线稿就能自动完成大部分上色。也可以按项目筛选要使用的设置。用“一次分开涂全部部件”，只要在每个部件内部短短描一笔，就能一起区分头发、皮肤和衣服上色，无需按部件分开线稿。';

  @override
  String get tipsAutofillBaseCoatTitle => '自动上色也可以只当作一张单色底色图层来用';

  @override
  String get tipsAutofillBaseCoatDesc =>
      '自动填充本来是按部件分色的功能，但即使不仔细划分，只用作将整个线稿涂成一色的底涂图层也很方便。不过未被自动填充用线稿围住的范围不会被填充。线条闭合的范围可一次填充，减少反复点油漆桶的麻烦。在其上手动叠色，即可不费部件划分的功夫而得到好处。';

  @override
  String get tipsAutofillManualPartColorTitle => '先手动分开临时色块，实际线稿仍放在一张普通图层上';

  @override
  String get tipsAutofillManualPartColorDesc =>
      '如果你想先用醒目的临时色分开各部位，再替换成正式颜色，可以使用这种方法。把实际线稿全部画在一张普通图层上，并将它放在填色图层上方。\n每个部位添加一个“自动上色用线稿图层”，在其三点菜单中选择“部件设置”来关联部位。这种方法里，这些图层只用于关联设置，可以保持空白；不要在上面画实际线稿。从同一菜单执行一次“执行自动上色”，创建配对的“自动上色图层”。\n在每个“自动上色图层”中，手动用醒目的临时色涂出实心色块。请直接填满之后要更换颜色的区域，而不是只画轮廓线。\n调整好形状后，从对应的“自动上色用线稿图层”菜单打开“执行自动上色”，并选择“保持形状，仅更新颜色”。这样会保留手动涂出的形状，并应用“自动上色设置”中的正式颜色。如果希望应用直接根据线稿自动识别并一次完成各部位的上色，请使用另一种方法：把实际线稿画在“自动上色用线稿图层”上。';

  @override
  String get tipsBrushFavoriteTitle => '给常用画笔加星标，切换时不用再找';

  @override
  String get tipsBrushFavoriteDesc =>
      '点击列表中的星形图标，给常用的画笔加星标。列表顶部的星形图标可以筛选为只显示星标项目，减少查找的麻烦。已加星标的画笔无法被误删。';

  @override
  String get tipsPressureCurveTitle => '把压感曲线调整成适合自己的手感';

  @override
  String get tipsPressureCurveDesc =>
      '设置界面中的压感曲线可以自由添加控制点。如果觉得力度反馈不太合适，可以按照自己的下笔习惯来调整。';

  @override
  String get tipsExportFormatTitle => '根据用途选择导出格式';

  @override
  String get tipsExportFormatDesc =>
      '想轻松发到社交平台时用GIF导出，想叠加到其他视频上或保留透明背景时用透明WebM，想作为普通视频使用时用MP4导出。按用途区分使用，更容易在文件大小和画质之间取得平衡。';

  @override
  String get tipsGestureShortcutTitle => '用手势把常用操作变成一触即达';

  @override
  String get tipsGestureShortcutDesc =>
      '在设置界面的“手势”中，可以把撤销/重做或取色器分配给双指点击、三指点击或长按。不用切换工具，就不会打乱作画的节奏。';

  @override
  String get tipsAudioRepeatTitle => '用复制片段×淡入淡出让音效更有节奏感';

  @override
  String get tipsAudioRepeatDesc =>
      '想反复使用同一段音效时，复制片段并错开时间排列，再分别设置淡入淡出，就能做出有节奏感的自然音效连击。';

  @override
  String get tipsVerticalRubyTitle => '竖排×注音打造标题Logo风效果';

  @override
  String get tipsVerticalRubyDesc =>
      '将文本工具的竖排与注音（ruby）组合，可做出日式标题标志或讲究的标题效果。英文字母·符号会自动旋转90°，连续2位半角数字会以纵中横形式横排收进一个字的高度内。';

  @override
  String get tipsBrushTrySaveTreeTitle => '复制画笔来试新的画笔设置';

  @override
  String get tipsBrushTrySaveTreeDesc =>
      '画笔设置在整个应用中共享，并非按项目保存。回到保存树也不会恢复画笔粗细、稳定化等设置。想大幅更改试用时，请先在画笔列表中复制原画笔再修改；不喜欢时删掉副本即可继续用原画笔。想试画本身的更改时，保存到保存树即可回到原状态。';

  @override
  String get tipsEyedropperGestureTitle => '把取色器绑定到双指点击，保持配色不跑偏';

  @override
  String get tipsEyedropperGestureDesc =>
      '在手势设置中把取色器分配给双指点击，就能不切换工具、立即吸取附近的颜色。想保持角色配色统一地继续上色时很方便。';

  @override
  String get tipsRulerOnionTitle => '透视标尺×洋葱皮，重复利用背景';

  @override
  String get tipsRulerOnionDesc =>
      '先用透视标尺定好背景的纵深，再一边用洋葱皮透视前后帧，一边只移动角色，就不用每一帧都重新画背景了。';

  @override
  String get tipsGradientTraceTitle => '渐变自动上色×颜色描线，让色彩更自然融合';

  @override
  String get tipsGradientTraceDesc =>
      '在自动上色设置中使用渐变时，将线稿颜色设置为“颜色描线、与线稿融合”，线稿颜色就会随渐变的细微色彩变化而变化，使边界不易显得突兀。';

  @override
  String get tipsGradientOutlineHairTitle => '渐变×指定颜色描边，让刘海呈现透明感';

  @override
  String get tipsGradientOutlineHairDesc =>
      '在自动上色设置中创建刘海部件，将填充色设为渐变，选择发色和透明色这两种颜色。将角度改为90度，按喜好调整羽化强度和颜色切换位置后，勾选“用指定颜色描边”，并从“最近使用的颜色”中选择与刚才刘海相同的颜色作为描边色。不仅刘海的底色部件，阴影色部件也重复同样的步骤，就能做出发梢透亮的透明感头发。';

  @override
  String get tipsRainNoiseTitle => '下雨×动态噪点，营造湿润的空气感';

  @override
  String get tipsRainNoiseDesc =>
      '在下雨滤镜上叠加较弱的动态噪点滤镜，除了雨滴本身，还能加上空气中的颗粒感，营造出湿润的雨天质感。';

  @override
  String get tipsPartKeyframeGroupTitle => '部件关键帧×分组，让角色一起跳动';

  @override
  String get tipsPartKeyframeGroupDesc =>
      '给自动上色的各个部件加上图层关键帧使其运动，再把相关部件分组让它们一起跳动，无需重新绘制就能做出随音乐摇摆的迷你动画。';

  @override
  String get tipsLowSpecSettingsTitle => '低性能设备请重新检查性能设置和撤销次数';

  @override
  String get tipsLowSpecSettingsDesc =>
      '如果感觉运行卡顿，可以把性能设置切换为“低画质”预设，同时减少撤销次数。这样能降低内存占用，有时能让运行更轻快。';

  @override
  String get tipsSeriesPresetFolderTitle => '系列作品用自动上色设置筛选×文件夹整理来管理';

  @override
  String get tipsSeriesPresetFolderDesc =>
      '制作同一作品的多集时，用文件夹按集数归类项目，并为每个项目筛选要使用的自动上色设置，这样就不会混淆各角色的配色，工作效率也更高。';

  @override
  String get tipsPixelToneRetroTitle => '图章像素模式×网点上色，统一复古感';

  @override
  String get tipsPixelToneRetroDesc =>
      '把像素模式的图章和像素模式专用的方格纹、格子纹网点组合使用，可以让整个画面统一呈现像素画质感。适合复古游戏风的演出。';

  @override
  String get tipsMagicWandLassoTitle => '魔术棒选取×套索上色，提高分色效率';

  @override
  String get tipsMagicWandLassoDesc =>
      '用选择工具的自动选择（魔棒）一次选中大致范围后，溢出或不足的部分请用笔、橡皮、油漆桶在选择图层上补画或擦除来调整。直接使用套索选择会替换之前的选择范围。';

  @override
  String get tipsCommonLayerFolderTitle => '公共图层×文件夹，跨集数重复使用';

  @override
  String get tipsCommonLayerFolderDesc =>
      '系列作品中每集都用的标志或演职员表记，可将图层转换为「共通图层」使用。共通图层是在同一项目内显示于多帧的，并不会原样复制到另一集的项目。想在新一集也使用时，请复制项目或用共享文件传递。设置共通图层的显示范围后，可只在需要的帧显示。在图层面板中可作为共通图层与普通图层区分管理。';

  @override
  String get tipsSelectionLayerTitle => '在选择图层上重绘选区本身';

  @override
  String get tipsSelectionLayerDesc =>
      '固定在图层面板最上方的特殊行，是用来绘制选区本身的图层。可以用画笔、橡皮擦或油漆桶对选择工具创建的范围进行补充绘制或擦除。点击该行右侧的按钮可以使用“重置选区”和“反转选区”。只能对其应用会改变选区本身形状的绘制滤镜（高斯模糊、镜头模糊、鱼眼镜头、眼镜断层、像素画、马赛克）。无法从添加菜单中添加，只会有一个。其他图层的 ︙ 菜单中有“从图层创建选区”，可根据该图层上已绘制的部分创建选区。';

  @override
  String get tipsStrokeDecayFadeTitle => '笔画衰减×淡出，做出毛笔般的表现';

  @override
  String get tipsStrokeDecayFadeDesc =>
      '在画笔设置中，淡出可以调整笔画起点和终点的不透明度与距离，入笔与收笔可以调整粗细与距离，两者分别设置。再配合笔画衰减，可以只让起点变透明、只让收笔细长地延伸，或让两端采用非对称设置，做出毛笔或墨水笔般富有轻重变化的线条。';

  @override
  String get tipsColorMixingFadeTitle => '混色×淡出，做出类似颜料的融合感';

  @override
  String get tipsColorMixingFadeDesc =>
      '给启用混色的画笔再组合淡入淡出，会在与同一图层下方颜色混合的同时让线条起终点透出，更接近真实颜料的涂抹感。';

  @override
  String get tipsOutlineAnimeStyleTitle => '描边×动画风，做出赛璐璐动画质感';

  @override
  String get tipsOutlineAnimeStyleDesc =>
      '先用动漫风格滤镜减少色数，再用绘图滤镜的描边将轮廓线画到新图层，即可做出赛璐璐动画般清晰的收尾。若在描边后施加动漫风格，请施加于画面图层，而不是描边图层。';

  @override
  String get tipsLevelsToneCurveTitle => '色阶×色调曲线，打造平面设计风格';

  @override
  String get tipsLevelsToneCurveDesc =>
      '先用色阶把明暗对比调得较强，再用色调曲线细致调整层次，可以做出脱离照片式层次感、类似海报的平面设计风格。';

  @override
  String get tipsMosaicChromaticTitle => '马赛克×色差，营造老式显像管的粗糙质感';

  @override
  String get tipsMosaicChromaticDesc =>
      '先用马赛克降低分辨率，再叠加色差效果，能营造出像在看老式显像管电视般的粗糙质感，与单独使用老电视滤镜的效果又有所不同。';

  @override
  String get tipsEndCardWatermarkTitle => '水印是你的签名，片尾标记是另一回事';

  @override
  String get tipsEndCardWatermarkDesc =>
      '想在视频中加入自己的签名或标记时，请使用水印功能。片尾标记是导出的 MP4、WebM 和 AVI 视频末尾的 NIARIM 标志。Premium 会员或片尾标记编辑权益有效时，可以为每部作品设置显示或隐藏。GIF 不添加片尾标记，而是在角落加入小的 NIARIM 图标和应用名称。如果不想使用片尾标记而想自制专属的结尾效果，只需添加图片图层并配合淡入淡出，就能自行还原类似的效果。';

  @override
  String get tipsVerticalPixelFontTitle => '实拍视频×手绘作画，打造“实拍×动画”';

  @override
  String get tipsVerticalPixelFontDesc =>
      '这款应用兼具插画App和视频剪辑App的双重身份，所以也可以这样玩。把实拍视频片段放到时间轴上，在其上方图层用洋葱皮一边参考一边手绘特效线或角色，就能做出实拍画面叠加手绘动画的“实拍×动画”混合媒体视频。';

  @override
  String get tipsTimelineMarkerTitle => '对齐声音与口型的时间点，交给时间戳';

  @override
  String get tipsTimelineMarkerDesc =>
      '时间戳可以在帧上留下备注。点按名称或帧上方的三角形即可跳到对应帧。长按或用鼠标右键点按，可打开编辑或删除的菜单。';

  @override
  String get tipsCommunityYoutubeTitle => '投稿到作品广场需要通过YouTube';

  @override
  String get tipsCommunityYoutubeDesc =>
      '投稿到作品广场后，作品将通过YouTube公开。NIARIM不具备将视频文件本体发送、收集或保存到开发者服务器的功能。如果在YouTube一侧将视频设置为“不公开列出”，该视频就不会显示在YouTube的搜索结果和频道的视频列表中，但仍可以从作品广场观看。不过，即使是不公开列出的视频，任何知道链接的人也都可以观看。';

  @override
  String get tipsToolbarCustomizeTitle => '重新排列、隐藏工具栏，缩短手指移动距离';

  @override
  String get tipsToolbarCustomizeDesc =>
      '在设置界面的工具栏编辑中，可以隐藏不用的工具，把常用工具排到手指容易点到的位置。只是精简显示项目、让界面更清爽，就能减少寻找工具的时间和手指移动距离，提升作画节奏。';

  @override
  String get tipsAutofillBlendModeTitle => '用自动上色部位的混合模式改变阴影质感';

  @override
  String get tipsAutofillBlendModeDesc =>
      '自动上色设置的每个部位都可以设置混合模式。将阴影部位设为“叠加”或“柔光”而不是“正片叠底”，可以做出仿佛透光般的柔和阴影。即使颜色相同，也能改变质感，这是一个隐藏的自由度。';

  @override
  String get tipsStampBlendModeTitle => '图章×混合模式，做出发光特效';

  @override
  String get tipsStampBlendModeDesc =>
      '把放置的图章图层的混合模式设为“滤色”或“相加（发光）”，光效线条或闪亮特效就能自然融入背景，显得更加突出。';

  @override
  String get tipsQuickToolPenSubTitle => '快捷工具×笔的子工具，打造不间断的作业流程';

  @override
  String get tipsQuickToolPenSubDesc =>
      '把常用工具登记到快捷工具，同时善用长按笔工具即可切换到网点填充、图章放置的子工具，就能减少界面间的来回切换，保持作业节奏。';

  @override
  String get tipsAutofillToneReuseTitle => '利用自动上色的网点设置，只需重画线稿就能重现上色';

  @override
  String get tipsAutofillToneReuseDesc =>
      '将自动上色设置的每个部位设为“使用网点”，每次重新绘制线稿时都能自动重现含网点的上色效果，省去逐帧重新贴网点的麻烦。';

  @override
  String get tipsAutofillMisfillTitle => '了解自动上色的原理就能减少涂错';

  @override
  String get tipsAutofillMisfillDesc =>
      '自动上色并非使用生成式AI的功能，而是逐图层油漆桶填充的应用。因此，当同一个部位内部存在被线条围住的空隙（例如长发内侧）时，那里也会一起被填满。建议的对策是：先为每个部位指定一个高饱和度的醒目颜色填一遍。这样涂错的地方一眼就能看出来，便于手动修正自动上色图层；修正之后再设回原本的颜色，以覆盖的方式重新执行自动上色，涂错就会大幅减少。';

  @override
  String get tipsHomeWidgetTitle => '用主屏幕小组件随时查看作品';

  @override
  String get tipsHomeWidgetDesc =>
      '在设置的“主屏幕小组件”中选择作品后，选中的那一帧会以静态图片的形式显示在手机主屏幕上。“选择作品”界面可以使用与项目标签页相同的排序、搜索和星标筛选；在选择帧的界面中，还能用与时间轴相同的播放和拖动控件，找到自己满意的那一帧。同时放置“创作作品”和“作品广场”小组件，就能从主屏幕一键进入创作或浏览已发布的作品。 主屏幕小部件是Android版功能，Windows版没有。';

  @override
  String get tipsAutofillTransparentFixTitle => '自动上色溢出的部分用透明色油漆桶擦掉';

  @override
  String get tipsAutofillTransparentFixDesc =>
      '当自动上色填到了不该填的地方时，比起用橡皮反复擦，把绘图色设为透明色再对该范围使用油漆桶更为简便。油漆桶会一次性处理被线条围住的整个区域，因此轻点一下就能干净地只清除溢出的部分。';

  @override
  String get tipsRadialVignetteTitle => '集中线标尺×暗角，营造集中线效果';

  @override
  String get tipsRadialVignetteDesc =>
      '用集中线标尺一口气画出集中线，再叠加绘图滤镜的暗角效果，就能做出如漫画高潮般富有气势的演出。';

  @override
  String get tipsClippingGradientTitle => '剪裁×渐变，让阴影可以随时重画';

  @override
  String get tipsClippingGradientDesc =>
      '把渐变图层剪裁到角色图层上，之后只需改变渐变的范围和角度就能重新调整阴影，不必用画笔重新描绘阴影形状。';

  @override
  String get tipsToneCurveSepiaTitle => '色调曲线×色调调整做复古照片风';

  @override
  String get tipsToneCurveSepiaDesc =>
      '演出滤镜中没有单独的棕褐色（sepia）项目。用演出滤镜的色调曲线调整明暗对比，稍微抬高R曲线、压低B曲线使其偏棕，再用色调调整降低饱和度，即可做出褪色旧照片的质感。';

  @override
  String get tipsCameraLensBlurTitle => '摄像机关键帧×镜头模糊，做出变焦拉伸效果';

  @override
  String get tipsCameraLensBlurDesc =>
      '在摄像机关键帧推近的瞬间，临时把镜头模糊演出滤镜调强，就能演绎出如实拍变焦拉伸般的气势。';

  @override
  String get tipsBlurVignetteBgTitle => '高斯模糊×暗角，做出柔和的背景虚化';

  @override
  String get tipsBlurVignetteBgDesc =>
      '只对背景图层叠加高斯模糊和暗角绘图滤镜，主角就会自然地更加突出，呈现出具有景深感的镜头效果。';

  @override
  String get tipsSepiaVignetteTitle => '棕褐色调×暗角做古董照片风视频';

  @override
  String get tipsSepiaVignetteDesc =>
      '演出滤镜中没有单独的棕褐色项目。稍微抬高色调曲线的R、压低B，并用色调调整降低饱和度做成棕褐色调，再叠加暗角，即可做出四角发暗、褪色的古董照片氛围视频。';

  @override
  String get tipsVideoTrimReuseTitle => '改变视频片段的使用范围，重复利用同一素材';

  @override
  String get tipsVideoTrimReuseDesc =>
      '即使是同一个视频素材，只要为每个片段设置不同的使用开始、结束帧，就能当作不同的镜头重复使用。不用增加素材也能做出变化。';

  @override
  String get tipsSaveSlotAutoSaveTitle => '区分使用存档槽和自动保存';

  @override
  String get tipsSaveSlotAutoSaveDesc =>
      '最多保留 3 个自动保存版本。重要版本可保存到存档槽，之后从保存列表中读取。';

  @override
  String get tipsQuickToolSwipeTitle => '快捷工具可以用上滑手势重新排序';

  @override
  String get tipsQuickToolSwipeDesc =>
      '想更改快捷工具的登记内容时，除了长按，也可以用向上滑动打开管理弹窗。单手操作时想快速重新排序会很方便。';

  @override
  String get tipsDrawingAreaCameraTitle => '作画区域留宽×摄像机关键帧，安全地推拉与平移';

  @override
  String get tipsDrawingAreaCameraDesc =>
      '把作画区域设置得比导出范围更宽，就不用担心用摄像机关键帧做平移、缩放时画面边缘被裁切。在加入较大幅度的运镜之前先确认一下会比较放心。';

  @override
  String get tipsWebmCommonLayerTitle => '透明WebM×用公共图层分开管理背景';

  @override
  String get tipsWebmCommonLayerDesc =>
      '将导出为透明WebM的角色在其他视频编辑软件中与背景合成时，把背景用共通图层单独管理会很方便。但显示中的共通图层也会进入导出，因此导出透明WebM前请隐藏背景共通图层，或将其显示范围设在导出范围之外。';

  @override
  String get tipsLeftHandedWorkspaceTitle => '左手模式×工作区设置，让操作更顺手';

  @override
  String get tipsLeftHandedWorkspaceDesc =>
      '如果是左撇子，打开工作区设置中的左手模式后，停靠面板会左右翻转，惯用手一侧的画面就不容易被面板遮住。';

  @override
  String get tipsTransferDeviceTitle => '用数据迁移文件把创作环境搬到其他设备';

  @override
  String get tipsTransferDeviceDesc =>
      '想换设备也保持相同环境继续绘制时，使用数据迁移（.niatra）功能，可以把设置、画笔、网点、图章、调色板等环境一起搬过去。如果想传递正在制作的项目本身，请改用“共享（.niashare）”。';

  @override
  String get fontSettingsTabDownloaded => '已下载';

  @override
  String get fontSettingsTabSearch => '搜索下载';

  @override
  String get fontSettingsTabImport => '导入';

  @override
  String get fontDownloadedSearchHint => '按字体名称搜索...';

  @override
  String get fontPixelModeTooltip => '像素模式（适用于点阵字体，无抗锯齿清晰显示）';

  @override
  String get fontEmptyTitle => '没有字体';

  @override
  String get fontEmptyHint => '可从“搜索下载”或“导入”标签页添加';

  @override
  String fontDeleteUsageCounts(int projects, int watermarks) {
    return '使用中的项目（含回收站）：$projects 个。水印预设：$watermarks 个。';
  }

  @override
  String get fontDeleteSavedUsageWarning =>
      '删除后，使用此字体的文字（包括在以前的存档中）可能会以其他字体显示。';

  @override
  String get fontRenameDialogTitle => '更改字体名称';

  @override
  String get fontImportTitle => '导入设备中已保存的字体';

  @override
  String get fontImportFormats => '支持格式：TTF / OTF';

  @override
  String get fontSelectFileButton => '选择文件';

  @override
  String get fontUnsupportedSnackbar => '无法读取该字体。';

  @override
  String fontAddedSnackbar(String name) {
    return '已添加“$name”（显示在已下载标签页）';
  }

  @override
  String get fontCorruptedSnackbar => '字体已损坏。';

  @override
  String get licenseScreenTitle => '使用条款、许可';

  @override
  String get licenseSectionTerms => '使用条款';

  @override
  String get licenseCreditBody => '默认正文字体';

  @override
  String get licenseCreditHeading => '标题和按钮字体';

  @override
  String get licenseCreditNumbers => 'Android 数字显示';

  @override
  String get licenseCreditCjkBody => '内置字体子集用于简体中文和繁体中文正文以及韩文字符';

  @override
  String get licenseCreditCjkHeading => '内置字体子集用于补充韩文和中文标题';

  @override
  String get licenseCreditFallback => '用于显示 Kuramubon 中缺少的字符';

  @override
  String get licenseCreditTextTool => '文本工具内置字体';

  @override
  String licenseCreditCatalog(String path) {
    return '可从 $path 下载文本工具的其他字体。';
  }

  @override
  String get licenseCreditCatalogAuthor => '每种字体的设计者可在 Google Fonts 的相应字体页面查看。';

  @override
  String get licenseCreditCatalogLicense => '每种字体的许可信息均显示在字体目录中。';

  @override
  String get licenseCreditIcons => '橡皮擦、填充和形状工具图标';

  @override
  String get licenseCreditIconLicense =>
      '图标使用 CC BY 4.0，字体使用 SIL Open Font License 1.1，软件包使用 MIT License。';

  @override
  String get licenseSectionFonts => '关于所用字体';

  @override
  String get licenseSectionOss => '开源软件许可';

  @override
  String get licenseOssListTitle => '所用库的许可列表';

  @override
  String get licenseOssListSubtitle => '显示本应用所使用的OSS软件包的许可信息';

  @override
  String get licenseFfmpegNote =>
      'WebM、AVI导出以及混合放入MP4的声音时，使用了FFmpeg（LGPL 3.0，通过ffmpeg_kit_flutter_new_video调用）。修改版源代码获取地址：https://github.com/sk3llo/ffmpeg_kit_flutter\nMP4的视频和声音（AAC）由设备内置的编码器生成，不由FFmpeg生成。';

  @override
  String licenseFontCreditMeta(String author, String license) {
    return '作者：$author　许可：$license';
  }

  @override
  String get toolbarPenTooltip => '笔（长按打开子工具）';

  @override
  String get toolbarPenFirstUseTip => '长按笔工具，可切换画笔、网点、图章。';

  @override
  String get toolbarBucketTooltip => '填充桶（长按切换纯色/网点填充）';

  @override
  String get toolbarBucketFirstUseTip => '长按填充桶，可在纯色填充和网点填充之间切换。';

  @override
  String get toolbarSelectTooltip => '选择（长按变更类型）';

  @override
  String get toolbarShapeTooltip => '图形（点击选择种类）';

  @override
  String get toolbarTextFirstUseTip => '可自由放置文字，也能更改字体、颜色和描边。';

  @override
  String get toolbarQuickToolFirstUseTip => '点击可依次切换已注册的工具。长按或向上滑动可编辑已注册的内容。';

  @override
  String get firstUseTipOperationGuideTitle => '基本操作';

  @override
  String get firstUseTipOperationGuideBody =>
      '单击工具栏图标即可切换到该工具。长按同一图标或向上滑动，可打开该工具的详细设置（画笔种类、填充方式、选择方式等）。双击图标会显示该工具的简短说明。关闭之后，也可以在帮助中重新阅读。';

  @override
  String get focusModeMenuPullDownFirstUseTip =>
      '窗口位于屏幕底部时，将标题继续向下拖动可缩小窗口，松开手指即可收起。';

  @override
  String get helpBasicGestureTitle => '基本操作（点击、长按、上滑）';

  @override
  String get helpBasicMouseTitle => '基本操作（鼠标、笔、键盘）';

  @override
  String get helpBasicGestureDesc =>
      '单击工具栏图标即可切换到该工具。长按同一图标或向上滑动，可打开详细设置。笔工具可切换画笔、网点、图章、套索填充，填充桶可切换纯色填充与网点填充，选择工具可切换矩形、套索、自动选择，手指工具可切换模糊与马赛克，快捷工具可编辑已登记的内容，这些都在长按或上滑之后。双击图标时，界面下方会显示该工具的简短说明。\n在画布上，双指捏合可缩放，双指拖动可平移，双指点击撤销，三指点击重做。双击画面左右边缘可移动到前后一帧。\n连接鼠标或数位板时，可用滚轮缩放、按住中键或右键拖动平移，将光标悬停时会显示与画笔粗细相同大小的圆。在横向排列的条带或滑杆上可用滚轮横向滚动和调整数值，右键单击行或卡片会打开与三点按钮相同的菜单。鼠标后退按钮和Esc键（编辑画面以外）可返回上一画面。';

  @override
  String get toolbarStampColorLockedSnackbar => '图章保留了自身的颜色信息，因此无法更改颜色';

  @override
  String get toolbarLayerTooltip => '图层';

  @override
  String get toolbarQuickToolTooltip => '快捷工具（长按/向上滑动可编辑）';

  @override
  String get toolbarSaveTooltip => '保存（存档树）';

  @override
  String get toolbarBucketFlatFill => '纯色填充';

  @override
  String get toolbarBucketToneListLabel => '网点列表';

  @override
  String get toolbarSelectRect => '矩形选择';

  @override
  String get toolbarSelectLasso => '套索选择';

  @override
  String get toolbarSelectMagicWand => '自动选择（魔术棒）';

  @override
  String canvasSelectionShapeTooltip(String shape) {
    return '选择类型：$shape';
  }

  @override
  String get creativePanelFavoritesOnlyTooltip => '仅显示星标';

  @override
  String get creativePanelSearchTooltip => '按名称搜索';

  @override
  String get creativePanelSearchModeKeyword => '正在按关键词搜索（点按切换到标签搜索）';

  @override
  String get creativePanelSearchModeTag => '正在按标签搜索（点按切换到关键词搜索）';

  @override
  String get communitySearchModeKeywordLabel => '关键词';

  @override
  String get communitySearchModeTagLabel => '标签';

  @override
  String get creativePanelTagSearchHint => '按标签搜索';

  @override
  String get creativePanelTagNoneYet => '还没有标签，可在编辑界面添加';

  @override
  String get creativePanelTagsLabel => '标签';

  @override
  String get creativePanelTagsHint => '用逗号或空格分隔输入';

  @override
  String get assetTagRemoveAllTitle => '移除全部标签？';

  @override
  String assetTagRemoveAllBody(String name) {
    return '这将移除“$name”的全部标签。';
  }

  @override
  String get assetTagRemoveAllConfirm => '全部移除';

  @override
  String get creativePanelTagClearFilter => '清除标签筛选';

  @override
  String get widgetSettingsTitle => '主屏幕小组件';

  @override
  String get widgetSettingsDescription =>
      '可在手机主屏幕放置三种小组件：“启动页”“创作作品”和“作品广场”。每种小组件都可以从应用主题色、自选颜色或所选作品的一帧画面中选择外观。添加小组件请长按主屏幕。';

  @override
  String get widgetSettingsSubtitle => '要显示的作品、小组件颜色';

  @override
  String get widgetArtworkPickButton => '选择作品';

  @override
  String get widgetSectionArtwork => '启动页小组件';

  @override
  String get widgetSectionArtworkDesc => '点按即可打开 NIARIM。';

  @override
  String get widgetSectionCreate => '创作作品小组件';

  @override
  String get widgetSectionCreateDesc => '点按即可打开“新建项目”界面。';

  @override
  String get widgetSectionPlaza => '作品广场小组件';

  @override
  String get widgetSectionPlazaDesc => '点按即可打开“作品广场”。';

  @override
  String get widgetArtworkNone => '尚未选择作品';

  @override
  String get widgetArtworkInTrash => '所选作品在回收站中。恢复后会重新显示。';

  @override
  String widgetArtworkFrameNumberLabel(int n) {
    return '第 $n 帧';
  }

  @override
  String get widgetArtworkFramePickerHint => '点按想要显示的画面。';

  @override
  String get widgetArtworkFramePickerConfirmButton => '使用此帧';

  @override
  String get widgetArtworkNoFrames => '该场景还没有画面。';

  @override
  String get widgetColorFollowTheme => '跟随应用主题';

  @override
  String get widgetColorCustom => '选择颜色';

  @override
  String get widgetColorBase => '背景色';

  @override
  String get widgetColorForeground => '文字与图标颜色';

  @override
  String get widgetNoProjects => '还没有作品';

  @override
  String get widgetNoProjectsHint => '创作作品后，即可在这里选择并显示在小组件上。';

  @override
  String get widgetArtworkShowNone => '不显示作品';

  @override
  String get assetTagLineArt => '线稿';

  @override
  String get assetTagBasic => '基础';

  @override
  String get assetTagMainLine => '主线';

  @override
  String get assetTagPaint => '上色';

  @override
  String get assetTagBlur => '模糊';

  @override
  String get assetTagMixing => '混色';

  @override
  String get assetTagAnalog => '仿手绘';

  @override
  String get assetTagDecoration => '装饰';

  @override
  String get assetTagRough => '草稿';

  @override
  String get assetTagEffect => '效果';

  @override
  String get assetTagTaper => '起收笔';

  @override
  String get assetTagPixelArt => '像素画';

  @override
  String get assetTagHalftone => '网点';

  @override
  String get assetTagShadow => '阴影';

  @override
  String get assetTagLine => '线条';

  @override
  String get assetTagGradient => '渐变';

  @override
  String get assetTagTexture => '质感';

  @override
  String get assetTagClothing => '服装';

  @override
  String get assetTagMesh => '网眼';

  @override
  String get assetTagBackground => '背景';

  @override
  String get assetTagPattern => '图案';

  @override
  String get assetTagShape => '图形';

  @override
  String get assetTagSymbol => '符号';

  @override
  String get assetTagManga => '漫画';

  @override
  String get creativePanelFolderButton => '文件夹';

  @override
  String get creativePanelCreateButton => '新建';

  @override
  String get creativePanelImportButton => '导入';

  @override
  String get creativePanelFolderAllChip => '全部';

  @override
  String get creativePanelEditAction => '编辑';

  @override
  String get toneTitle => '网点';

  @override
  String get toneEmpty => '没有网点';

  @override
  String get toneSearchHint => '按网点名称搜索';

  @override
  String get toneEditTitle => '编辑网点';

  @override
  String get toneChangeTextureButton => '更改纹理图片';

  @override
  String get toneCreateDialogTitle => '自制网点';

  @override
  String toneImportFailedSnackbar(String error) {
    return '网点读取失败：$error';
  }

  @override
  String toneExportFailedSnackbar(String error) {
    return '网点导出失败：$error';
  }

  @override
  String get privacyPolicyScreenTitle => '隐私政策';

  @override
  String get stampTitle => '图章';

  @override
  String get stampSearchHint => '按图章名称搜索';

  @override
  String get stampEmpty => '没有图章';

  @override
  String get stampCreateDialogTitle => '自制图章';

  @override
  String stampExportFailedSnackbar(String error) {
    return '图章导出失败：$error';
  }

  @override
  String stampImportFailedSnackbar(String error) {
    return '印章读取失败：$error';
  }

  @override
  String get stampEditTitle => '编辑图章';

  @override
  String get stampRotationLabel => '旋转';

  @override
  String get stampPixelModeLabel => '像素模式';

  @override
  String get stampPixelModeHint => '以像素画风格（马赛克＋减少颜色数）绘制';

  @override
  String get stampDensityLabel => '密度';

  @override
  String get stampScatterLabel => '散布';

  @override
  String get stampChangeImageButton => '更改图章图片';

  @override
  String get themeSettingsTitle => '主题、外观';

  @override
  String get themeColorCustomizeSection => '颜色自定义';

  @override
  String get themeColorAccent => '强调色';

  @override
  String get themeColorText => '正文及普通文字颜色';

  @override
  String get themeColorButtonText => '有色背景上的文字与图标颜色';

  @override
  String get themeAdvancedColors => '高级颜色设置';

  @override
  String get themeAdvancedColorsHint => '与基础颜色相同的颜色会随它一起改变。你也可以单独设置这些颜色。';

  @override
  String get themeColorMenuText => '菜单和顶部栏文字颜色';

  @override
  String get themeColorSelectionText => '选中项文字与图标颜色';

  @override
  String get themeColorPanelBg => '面板背景色';

  @override
  String get themeColorMenuBg => '菜单背景色';

  @override
  String get themeColorSelection => '选中色';

  @override
  String get themeColorUpdateMark => '更新标记颜色';

  @override
  String get themeColorUpdateMarkHint => '用于更新标记和需要注意的提示。';

  @override
  String get themeColorWarning => '警告颜色';

  @override
  String get themeColorWarningHint => '用于删除等无法撤销的操作，以及无法保存时的提示。';

  @override
  String get themeResetConfirmTitle => '要重置主题颜色吗？';

  @override
  String get themeResetConfirmAction => '重置';

  @override
  String get themeUnreadableResetButton => '还原为默认配色';

  @override
  String get themeUnreadableResetDone => '已将主题还原为默认配色。';

  @override
  String get themePresetSection => '主题列表';

  @override
  String get themePresetInUseLabel => '使用中';

  @override
  String themePresetDuplicateName(String name) {
    return '$name（副本）';
  }

  @override
  String get themeDuplicateAction => '创建副本';

  @override
  String themeAdoptColorsSnackbar(String name) {
    return '已把“$name”的配色套用到当前颜色。之后修改颜色不会改动原主题';
  }

  @override
  String themeEditPresetSnackbar(String name) {
    return '已将“$name”设为编辑对象。颜色自定义的修改会保存到该主题';
  }

  @override
  String get themeExportMenuItem => '导出 (.niatheme)';

  @override
  String themeExportFailedSnackbar(String error) {
    return '导出失败：$error';
  }

  @override
  String get themeImportSuccessSnackbar => '已导入.niatheme文件';

  @override
  String get themeImportInvalidFile => '此文件不是主题文件，或文件已损坏。';

  @override
  String get themeImportMissingColors => '主题缺少必需的颜色或设置，或其格式无效。';

  @override
  String get themeImportLowContrast => '已将对比度较低的主题添加至列表。界面仍然使用当前配色。';

  @override
  String get themeImportReadFailed => '无法读取主题文件。';

  @override
  String get themeSaveAsNewButton => '将当前设置保存为新主题';

  @override
  String get themeImportButton => '导入.niatheme';

  @override
  String get themePresetNameDialogTitle => '主题名称';

  @override
  String get themeDefaultPresetName => '我的主题';

  @override
  String get onionSkinTitle => '洋葱皮';

  @override
  String get onionSkinPrevFrame => '前一帧';

  @override
  String get onionSkinNextFrame => '后一帧';

  @override
  String get onionSkinFrameInterval => '帧间隔';

  @override
  String get onionSkinFadeByDistance => '越近越深';

  @override
  String get onionSkinColorPickerTitle => '选择颜色';

  @override
  String get onionSkinOnFixed => '开启（固定）';

  @override
  String get onionSkinFrameCount => '显示帧数';

  @override
  String onionSkinFrameCountFixed(int count) {
    return '$count帧（固定）';
  }

  @override
  String get onionSkinColorLabel => '颜色';

  @override
  String get onionSkinOpacityLabel => '不透明度';

  @override
  String get onionSkinMoreColors => '更多颜色';

  @override
  String get onionSkinFrameCountHint => '在设置的“性能”中将画质设为“自定义”，即可更改显示帧数。';

  @override
  String get exportScreenTitle => '导出';

  @override
  String get exportPresetSection => '预设';

  @override
  String get exportPresetStandard => '标准';

  @override
  String get exportPresetHighQuality => '高画质';

  @override
  String get exportPresetCustom => '自定义';

  @override
  String get exportAdvancedSettings => '详细设置';

  @override
  String get exportFpsLabel => 'FPS';

  @override
  String exportFpsDiffersNote(int source, int output) {
    return '作品为 $source fps。以 $output fps 导出时，会重复或跳过帧来保持时长（预览以 $source fps 播放）。';
  }

  @override
  String exportUseWorkFps(int fps) {
    return '使用作品的 $fps fps';
  }

  @override
  String exportPreviewAtFps(int fps) {
    return '在时间轴上以 $fps fps 预览';
  }

  @override
  String get exportFormatSection => '格式';

  @override
  String get exportRangeSection => '导出范围';

  @override
  String get exportRangeAllScenes => '所有场景';

  @override
  String get exportSizeQualitySection => '尺寸与画质';

  @override
  String get exportQualitySmall => '文件更小';

  @override
  String get exportQualityHigh => '画面更清晰';

  @override
  String get exportSequenceButton => '将帧导出为编号图片（PNG）';

  @override
  String exportSequenceFolderName(String name) {
    return '$name（序列）';
  }

  @override
  String exportSequenceDone(int count, String folder) {
    return '已导出 $count 张编号图片（作品列表的“$folder”）。';
  }

  @override
  String get exportFormatMp4 => 'MP4';

  @override
  String get exportFormatMp4Subtitle => '发布或分享完成的视频。';

  @override
  String get exportFormatGif => 'GIF';

  @override
  String get exportFormatGifSubtitle => '循环播放一段无声短动画。';

  @override
  String get exportFormatWebmSubtitle => '保留透明背景，将动画叠加到其他视频上。';

  @override
  String get exportFormatAvi => 'AVI';

  @override
  String get exportFormatAviSubtitle => '用于支持 Motion JPEG AVI 的编辑器，背景不透明。';

  @override
  String get exportStartButton => '开始导出';

  @override
  String get timelineHideEndCard => '隐藏片尾标记';

  @override
  String get timelineShowEndCard => '显示片尾标记';

  @override
  String get exportCurrentConditions => '按当前条件导出';

  @override
  String get exportRetryBenefits => '重新确认权益';

  @override
  String get exportBenefitsUnavailable => '暂时无法确认权益。请重试，或按当前显示的条件导出。';

  @override
  String get exportBenefitsChecking => '正在确认权益…';

  @override
  String get exportFirst90Seconds => '导出开头90秒';

  @override
  String get premiumBannerFullExportTitle => '导出完整作品';

  @override
  String get premiumBannerEndCardBody =>
      '使用 Premium 会员或片尾标记编辑权益时，可以显示或隐藏官方片尾标记和 GIF 角落的标志。制作过程视频也使用相同的设置。';

  @override
  String get premiumBannerWatermarkBody => 'Premium 会员或水印权益可以添加和编辑自定义水印。';

  @override
  String get premiumBannerToneCurveBody =>
      'Premium 会员或色调曲线权益可以在绘图滤镜和演出滤镜中用色调曲线调整亮度和颜色。';

  @override
  String get premiumBannerLevelsBody =>
      'Premium 会员或色阶校正权益可以在绘图滤镜和演出滤镜中用色阶校正调整明暗范围。';

  @override
  String get premiumBannerAutomationBody => 'Premium 会员或自动操作权益可以创建、编辑和运行自动操作。';

  @override
  String get premiumBannerMembershipDetails => '了解 Premium 会员详情';

  @override
  String get premiumBannerBenefitDetails => '了解权益详情';

  @override
  String get premiumPackHalfPrice => '全功能组合包是单项合计的一半';

  @override
  String get premiumPackPriceBasis => '与相同期限内逐项兑换各项权益的合计相比。';

  @override
  String get exportKeepsPlaybackTime => '更改导出帧率会保留原播放时长。';

  @override
  String get exportLongProjectNote =>
      '完整导出超过90秒的作品需要 Premium 会员或时长延长权益。你也可以导出开头90秒。';

  @override
  String exportOutputWithoutEndCard(String duration) {
    return '正片 $duration（无片尾标记）';
  }

  @override
  String exportOutputWithEndCard(String duration) {
    return '正片 $duration  +  NIARIM 片尾标记（5 秒）';
  }

  @override
  String exportOutputWithCornerLogo(String duration) {
    return '正片 $duration（角落带 NIARIM 标志）';
  }

  @override
  String get exportProjectNotFoundError => '未找到项目';

  @override
  String get exportFailedTitle => '无法导出';

  @override
  String exportFailedError(String error) {
    return '导出失败：$error';
  }

  @override
  String get exportInProgressTitle => '正在导出';

  @override
  String get exportGifEncoding => '正在编码 GIF…';

  @override
  String get exportStageFrames => '正在绘制帧…';

  @override
  String get exportStageMixingAudio => '正在混合音频…';

  @override
  String get exportStageEncodingVideo => '正在编码视频…';

  @override
  String get exportGifSizeWarningTitle => 'GIF 文件会很大';

  @override
  String exportGifSizeWarning(String size) {
    return 'GIF 文件容易变得很大，按当前设置预计约为 $size。减小尺寸或 FPS 可以让它更小。';
  }

  @override
  String get exportNoFrames => '没有可导出的帧。请先添加帧。';

  @override
  String get exportPostToPlaza => '发布到广场';

  @override
  String get projectSaveFailedNotice => '作品未能保存。请检查设备剩余空间。';

  @override
  String get projectSaveFailedNoSpace => '剩余空间不足，作品未能保存。请删除不需要的文件以腾出空间。';

  @override
  String get canvasEditMenuExportSubtitle => '导出为 MP4、GIF 等';

  @override
  String get exportCancelledSnackbar => '已取消导出';

  @override
  String get exportCancelHint => '正在进行最终处理，完成后将反映取消操作';

  @override
  String get exportOutdatedAutofillTitle => '自动上色不是最新状态';

  @override
  String get exportOutdatedAutofillBody => '存在尚未更新的自动上色图层。要直接导出吗？';

  @override
  String get exportContinueButton => '继续';

  @override
  String get exportCompleteTitle => '导出完成';

  @override
  String exportCompleteFramesBody(int count) {
    return '已完成$count帧的导出。';
  }

  @override
  String exportSoundsLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 段声音未能放入导出文件（素材文件缺失或无法读取）。视频已照常导出。',
    );
    return '$_temp0';
  }

  @override
  String exportVideosLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 段视频素材的画面未能放入导出文件（素材文件缺失或无法读取）。该部分未绘制任何内容。',
    );
    return '$_temp0';
  }

  @override
  String get exportSaveLocationHint =>
      '在首页的“作品列表”中，可以按项目名称查找导出的文件。选择“分享”即可将文件保存到相册或用其他应用打开。';

  @override
  String get exportOpenWorks => '打开作品列表';

  @override
  String get exportBackToProjectsButton => '返回项目列表';

  @override
  String get exportBackToTimelineButton => '返回时间轴';

  @override
  String get exportAnotherButton => '继续导出';

  @override
  String get newProjectScreenTitle => '新建项目';

  @override
  String get newProjectDefaultName => '新建项目';

  @override
  String get newProjectNameLabel => '项目名称';

  @override
  String get newProjectSizeLabel => '尺寸';

  @override
  String get newProjectPresetFullHd => 'Full HD（16:9、适合YouTube等横版视频）';

  @override
  String get newProjectPresetHd => 'HD（16:9、轻量版）';

  @override
  String get newProjectPresetSquare => '1:1 正方形（适合Twitter/Instagram发布）';

  @override
  String get newProjectPresetVertical =>
      '9:16 竖版（适合YouTube Shorts/Reels/Stories）';

  @override
  String get newProjectPresetPortrait => '4:5 竖长（适合Instagram信息流发布）';

  @override
  String get newProjectPresetAnalog => '4:3（模拟电视比例）';

  @override
  String get newProjectPresetQvga => 'QVGA（4:3、小尺寸）';

  @override
  String get newProjectPresetLight => '轻量（4:3、最小尺寸）';

  @override
  String get newProjectCustomSize => '自定义';

  @override
  String get newProjectMaxEdgeHint => '长边最大可设置为1920px';

  @override
  String get newProjectWidthLabel => '宽度(px)';

  @override
  String get newProjectHeightLabel => '高度(px)';

  @override
  String get newProjectWidthShort => '宽';

  @override
  String get newProjectHeightShort => '高';

  @override
  String get newProjectSizePresetManageButton => '尺寸设置';

  @override
  String get newProjectSaveCustomSizeButton => '保存此尺寸';

  @override
  String get newProjectSaveCustomSizeDialogTitle => '请输入此尺寸的名称';

  @override
  String get newProjectSaveCustomSizeNameLabel => '尺寸名称';

  @override
  String get newProjectSaveCustomSizeSavedSnackbar => '已保存尺寸';

  @override
  String get canvasSizePresetManageScreenTitle => '尺寸设置';

  @override
  String get canvasSizePresetEmpty => '尚无已保存的尺寸';

  @override
  String get canvasSizePresetEmptyHint => '在新建项目界面指定自定义尺寸后，点击“保存此尺寸”即可添加';

  @override
  String get canvasSizePresetEditDialogTitle => '编辑尺寸';

  @override
  String newProjectDurationLabel(String max) {
    return '时长（最大$max）';
  }

  @override
  String newProjectDurationLabelWithPremiumHint(String max) {
    return '时长（最大$max，Premium 会员或时长延长权益可达最长2小时）';
  }

  @override
  String newProjectDurationSeconds(int n) {
    return '$n秒';
  }

  @override
  String get newProjectDurationUnit => '秒';

  @override
  String newProjectDurationHms(int h, int m, int s) {
    return '$h小时$m分$s秒';
  }

  @override
  String newProjectDurationHm(int h, int m) {
    return '$h小时$m分';
  }

  @override
  String newProjectDurationH(int h) {
    return '$h小时';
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
  String get newProjectDrawingAreaTitle => '扩大绘图区域';

  @override
  String get newProjectDrawingAreaSubtitle => '添加可在导出范围外绘制的区域';

  @override
  String get newProjectScaleLabel => '倍率';

  @override
  String newProjectScaleValue(String value) {
    return '$value倍';
  }

  @override
  String newProjectDrawableAreaInfo(String width, String scale, String result) {
    return '可绘制范围：$width×$scale = $result';
  }

  @override
  String newProjectTotalFrames(int count) {
    return '总帧数：$count';
  }

  @override
  String newProjectExportSizeInfo(String size) {
    return '导出尺寸：$size';
  }

  @override
  String newProjectDrawingAreaInfo(String size) {
    return '绘图区域：$size';
  }

  @override
  String get colorPickerTitle => '选择颜色';

  @override
  String get colorPickerWheelTab => '色环';

  @override
  String get colorPickerSlidersTab => '滑杆';

  @override
  String get colorPickerOpacityLabel => '不透明度';

  @override
  String get colorPickerHexCopiedSnackbar => '已复制HEX值';

  @override
  String get colorPickerRecentColorsLabel => '最近使用的颜色';

  @override
  String get colorPickerRecentColorsEmpty => '暂无记录';

  @override
  String get colorPickerPaletteLabel => '调色盘';

  @override
  String get colorPickerNewPaletteTooltip => '新建调色盘';

  @override
  String get colorPickerManagePaletteTooltip => '调色盘管理';

  @override
  String get colorPickerPaletteEmptyHint => '还没有颜色。点击“＋”可添加当前颜色。';

  @override
  String get colorPickerPaletteLongPressHint => '长按可删除';

  @override
  String get colorPickerAddCurrentColorButton => '将当前颜色添加到调色盘';

  @override
  String get colorPickerPaletteNameLabel => '调色盘名称';

  @override
  String get colorPickerDefaultPaletteName => '我的调色盘';

  @override
  String get colorPickerFavoriteAdd => '加星标';

  @override
  String get colorPickerFavoriteRemove => '取消星标';

  @override
  String get penSubToolTabBrush => '画笔';

  @override
  String get penSubToolTabTone => '网点';

  @override
  String get penSubToolTabStamp => '图章';

  @override
  String get penSubToolTabLassoFill => '套索填色';

  @override
  String get penSubToolToneTooltipMessage => '选择网点后，可以用填充桶或笔涂上网点纹理。';

  @override
  String get penSubToolStampTooltipMessage => '可以放置固定形状的图章。长按可设置旋转、密度等。';

  @override
  String penSubToolBrushSizeOpacity(int size, int opacity) {
    return '${size}px · $opacity%';
  }

  @override
  String get brushSearchHint => '按画笔名称搜索';

  @override
  String get brushEmpty => '没有画笔';

  @override
  String get brushCreateDialogTitle => '自制画笔';

  @override
  String brushExportFailedSnackbar(String error) {
    return '画笔导出失败：$error';
  }

  @override
  String get brushSettingsSizeLabel => '大小';

  @override
  String get brushSettingsOpacityLabel => '不透明度';

  @override
  String get brushSettingsSpacingLabel => '间距';

  @override
  String get brushSettingsBlurRadiusLabel => '模糊半径';

  @override
  String get brushSettingsPixelModeTitle => '像素模式';

  @override
  String get brushSettingsFadeModeTitle => '淡出';

  @override
  String get brushSettingsFadeOff => '关闭';

  @override
  String get brushSettingsFadeWeak => '弱';

  @override
  String get brushSettingsFadeMedium => '中';

  @override
  String get brushSettingsFadeStrong => '强';

  @override
  String get brushSettingsFadeCustom => '自定义';

  @override
  String get brushSettingsFadeStartValueLabel => '起始值(%)';

  @override
  String get brushSettingsFadeEndValueLabel => '结束值(%)';

  @override
  String get brushSettingsFadeDistanceLabel => '距离(px)';

  @override
  String get brushSettingsTaperModeTitle => '入笔与收笔';

  @override
  String get brushSettingsTaperStartValueLabel => '入笔粗细(%)';

  @override
  String get brushSettingsTaperStartDistanceLabel => '入笔距离(px)';

  @override
  String get brushSettingsTaperEndValueLabel => '收笔粗细(%)';

  @override
  String get brushSettingsTaperEndDistanceLabel => '收笔距离(px)';

  @override
  String get brushSettingsStrokeDecayTitle => '笔画衰减';

  @override
  String get brushSettingsStrokeDecaySubtitle => '持续绘制不透明度会降低';

  @override
  String get brushSettingsMixingTitle => '混色模式';

  @override
  String get brushSettingsMixingOff => '数字';

  @override
  String get brushSettingsMixingOil => '油画风混色';

  @override
  String get brushSettingsMixingWatercolor => '水彩风混色';

  @override
  String get brushSettingsMixingBrightnessCorrection => '亮度校正';

  @override
  String get brushSettingsMixingAmount => '混色程度';

  @override
  String get brushSettingsMixingStretch => '颜色延展';

  @override
  String get brushSettingsMixingWater => '水分量';

  @override
  String get brushSettingsMixingPigment => '颜料量';

  @override
  String get brushSettingsMixingBleed => '晕染';

  @override
  String get brushSettingsMixingTexture => '斑驳';

  @override
  String get brushSettingsMixingSoftEdge => '边界柔化';

  @override
  String get brushSettingsMixingOilHint => '像颜料一样与下方的颜色混合，并把沾到的颜色沿笔画拖开。';

  @override
  String get brushSettingsMixingWatercolorHint =>
      '用所选颜色上色，下面已有颜色时会像透明颜料一样叠加并混合。抬笔后颜料变干，向画笔外晕开。水分量越多，颜色越淡越通透，越容易与下面的颜色融合，晕开得越广。水分量越少，涂出的颜色越清晰，越不易混合，很少晕开。要让颜色聚集在边缘，请使用绘图滤镜“水彩边界”。';

  @override
  String get projectDetailNotFoundTitle => '项目';

  @override
  String get projectDetailNotFoundBody => '找不到项目';

  @override
  String get projectDetailFirstFrameTooltip => '第一帧';

  @override
  String get projectDetailPrevFrameTooltip => '后退1帧';

  @override
  String get projectDetailPauseTooltip => '暂停';

  @override
  String get projectDetailPlayTooltip => '播放';

  @override
  String get projectDetailNextFrameTooltip => '前进1帧';

  @override
  String get projectDetailLastFrameTooltip => '最后一帧';

  @override
  String get projectDetailFullscreenTooltip => '全屏显示预览';

  @override
  String get projectDetailFullscreenCloseTooltip => '关闭全屏预览';

  @override
  String get projectDetailStartEditButton => '开始编辑';

  @override
  String get projectDetailTagsQuickAction => '标签';

  @override
  String get projectDetailShareQuickAction => '分享';

  @override
  String get projectDetailFavoriteRegistered => '已加星标';

  @override
  String get projectDetailFavoriteUnregistered => '未加星标';

  @override
  String get projectDetailInfoSectionTitle => '项目信息';

  @override
  String get projectDetailInfoExportSize => '导出尺寸';

  @override
  String get projectDetailInfoDrawingArea => '绘图区域';

  @override
  String projectDetailInfoDrawingAreaValue(String size, String scale) {
    return '$size  ($scale)';
  }

  @override
  String get projectDetailInfoTotalFrames => '总帧数';

  @override
  String get projectDetailInfoWorkTime => '制作时间';

  @override
  String get projectDetailInfoLastSaved => '最近保存';

  @override
  String get projectDetailInfoSize => '容量';

  @override
  String get projectDetailAddTagHint => '添加标签';

  @override
  String projectDetailNiashareFailedSnackbar(String error) {
    return '.niashare创建失败：$error';
  }

  @override
  String projectNiashareSavedNotShared(String reason) {
    return '已创建共享文件，并保存在“共享”中的“我创建的文件”里。$reason';
  }

  @override
  String get projectDetailTrashMenuItem => '移至回收站';

  @override
  String get commonOff => '关闭';

  @override
  String get perfSettingsScreenTitle => '性能设置';

  @override
  String get perfSettingsQualitySection => '画质设置';

  @override
  String get perfSettingsQualityLow => '低画质';

  @override
  String get perfSettingsQualityMedium => '中画质';

  @override
  String get perfSettingsQualityHigh => '高画质';

  @override
  String get perfSettingsQualityCustom => '自定义';

  @override
  String get perfSettingsQualityDescLow => '适合想要更轻量运行的设备（前后各1张洋葱皮、5个存档槽）';

  @override
  String get perfSettingsQualityDescMedium => '适合一般设备（前后各3张洋葱皮、10个存档槽）';

  @override
  String get perfSettingsQualityDescHigh => '适合性能有余裕的设备（前后各5张洋葱皮、树状存档）';

  @override
  String get perfSettingsQualityDescCustom => '分别设置各项目';

  @override
  String get perfSettingsCapacitySection => '容量与运行相关设置';

  @override
  String get perfSettingsUndoLimitTitle => '撤销次数';

  @override
  String get perfSettingsUndoLimitSubtitle => '次数越多越消耗内存';

  @override
  String perfSettingsUndoLimitValue(int n) {
    return '$n次';
  }

  @override
  String get perfSettingsTrashAutoDeleteTitle => '回收站自动删除';

  @override
  String get perfSettingsTrashAutoDeleteSubtitle => '回收站中项目和文件的保留期限';

  @override
  String perfSettingsTrashApplyConfirm(int count) {
    return '应用此设置将立即永久删除回收站中 $count 个已到期的项目。';
  }

  @override
  String perfSettingsTrashApplied(int count) {
    return '已永久删除回收站中 $count 个到期项目。';
  }

  @override
  String homeTrashDaysUntilPermanentDelete(int days) {
    return '距自动删除还有 $days 天';
  }

  @override
  String get perfSettingsTrashAutoDeleteOff => '关闭';

  @override
  String perfSettingsTrashAutoDeleteValue(int n) {
    return '$n天';
  }

  @override
  String get perfSettingsCurrentSettingsSection => '当前设置';

  @override
  String get perfSettingsTiltLabel => '倾斜检测';

  @override
  String get perfSettingsTiltOn => '开启';

  @override
  String get perfSettingsTiltOff => '关闭';

  @override
  String get perfSettingsOnionPrevLabel => '洋葱皮（前）';

  @override
  String get perfSettingsOnionNextLabel => '洋葱皮（后）';

  @override
  String perfSettingsOnionFrameCountValue(int n) {
    return '$n张';
  }

  @override
  String get perfSettingsSaveModeLabel => '存档方式';

  @override
  String get perfSettingsSlotCountLabel => '存档槽数量';

  @override
  String perfSettingsSlotCountValue(int n) {
    return '$n个';
  }

  @override
  String get perfSettingsResetButton => '恢复初始值';

  @override
  String get perfSettingsCopyPresetButton => '从预设复制';

  @override
  String get perfSettingsTiltSwitchTitle => '将笔的倾斜反映到画笔';

  @override
  String get perfSettingsShowPrevOnionTitle => '显示前一帧';

  @override
  String get perfSettingsOnionCountPrevLabel => '洋葱皮张数（前）';

  @override
  String get perfSettingsShowNextOnionTitle => '显示后一帧';

  @override
  String get perfSettingsOnionCountNextLabel => '洋葱皮张数（后）';

  @override
  String get perfSettingsSaveModeSlot => '存档槽方式';

  @override
  String get perfSettingsSaveModeTree => '树状方式';

  @override
  String get perfSettingsResetDialogTitle => '要将自定义画质设置恢复为初始值吗？';

  @override
  String perfSettingsResetDialogBody(String preset) {
    return '初始值将恢复为首次启动时根据设备性能自动判定的“$preset”设置。';
  }

  @override
  String get perfSettingsResetConfirmButton => '恢复';

  @override
  String get perfSettingsCopyPresetDialogTitle => '选择要复制的预设';

  @override
  String get perfSettingsCopyPresetDialogBody => '请选择要复制到自定义设置的预设。';

  @override
  String get perfSettingsCopyDescLow => '前后各显示1张、轻量运行';

  @override
  String get perfSettingsCopyDescMedium => '前后各显示3张、标准';

  @override
  String get perfSettingsCopyDescHigh => '前后各显示5张、高画质';

  @override
  String get filterPanelTitle => '滤镜';

  @override
  String filterPanelTitleBulk(int count) {
    return '滤镜（批量应用到$count帧）';
  }

  @override
  String get filterSearchClear => '清除搜索';

  @override
  String get filterSearchHint => '搜索滤镜';

  @override
  String get filterNameGaussianBlur => '高斯模糊';

  @override
  String get filterNameLensBlur => '镜头模糊';

  @override
  String get filterNameAnimeStyle => '动漫风格';

  @override
  String get filterNameOutline => '描边';

  @override
  String get filterNameInvert => '反色';

  @override
  String get filterNameToneCurve => '色调曲线';

  @override
  String get filterNameLevels => '色阶';

  @override
  String get filterNameSharpen => '锐化';

  @override
  String get filterNameUnsharpMask => 'USM锐化';

  @override
  String get filterSharpenStrength => '锐化强度';

  @override
  String get filterUnsharpAmount => '强度';

  @override
  String get filterNameVignette => '暗角';

  @override
  String get filterVignetteRange => '范围';

  @override
  String get filterVignetteDensity => '浓度';

  @override
  String get filterVignetteHint => '范围：从四角向中心压暗到多远。浓度：四角的暗度。';

  @override
  String get filterVignetteColor => '暗角颜色';

  @override
  String get filterNameNoise => '胶片颗粒';

  @override
  String get filterNoiseStrength => '颗粒强度';

  @override
  String get filterNameRetroAnime => '复古动漫';

  @override
  String get filterNameCrt => '老电视';

  @override
  String get filterRetroStrength => '强度';

  @override
  String get filterCrtScreenStrength => '扫描线、荧光体浓度';

  @override
  String get filterCrtAberration => '色偏强度';

  @override
  String get filterCrtBleed => '晕染强度';

  @override
  String filterOutlineLayerNameSuffix(String name) {
    return '$name（描边）';
  }

  @override
  String get filterStrengthBlurRadius => '强度（模糊半径）';

  @override
  String get filterColorLevels => '颜色数';

  @override
  String get filterEdgeStrength => '线条浓度';

  @override
  String get filterAnimeBorderWidth => '边界线粗细';

  @override
  String get filterAnimeBorderThreshold => '颜色差阈值';

  @override
  String get filterAnimeBorderHint => '在颜色差达到此阈值以上的边界上，于较暗的一侧画线。粗细为0时不画线。';

  @override
  String get filterOutlineColor => '描边颜色';

  @override
  String get filterOutlineWidth => '描边宽度';

  @override
  String get filterOutlineErosion => '向内延伸（0为仅在原轮廓外侧）';

  @override
  String get filterToneCurveLinear => '标准';

  @override
  String get filterToneCurveBrighten => '变亮';

  @override
  String get filterToneCurveDarken => '变暗';

  @override
  String get filterToneCurveHighContrast => '高对比度';

  @override
  String get filterToneCurveLowContrast => '低对比度';

  @override
  String get filterToneCurveInvert => '反转';

  @override
  String get filterToneCurveHint =>
      '轻点曲线上的空白处可添加点，拖动点可移动它，长按除两端以外的点可将其删除。R、G、B 是各颜色的曲线，在 RGB 曲线之后生效。';

  @override
  String get filterToneCurveResetChannel => '重置通道';

  @override
  String get filterLevelsInputBlack => '输入：黑';

  @override
  String get filterLevelsInputWhite => '输入：白';

  @override
  String get filterLevelsGamma => '伽马';

  @override
  String get filterLevelsOutputBlack => '输出：黑';

  @override
  String get filterLevelsOutputWhite => '输出：白';

  @override
  String get filterLevelsHint =>
      'R、G、B 分别调整各颜色，在 RGB 调整之后生效。伽马改变中间调的亮度（大于 1 变亮，小于 1 变暗）。';

  @override
  String get filterApplied => '已应用滤镜';

  @override
  String get filterApplyButton => '应用';

  @override
  String filterApplyBulkButton(int count) {
    return '应用到$count帧';
  }

  @override
  String get filterEmpty => '没有滤镜';

  @override
  String get filterNoMatch => '没有符合条件的滤镜';

  @override
  String get filterShowAll => '显示全部';

  @override
  String get filterReorder => '调整顺序';

  @override
  String get filterReorderDone => '完成调整顺序';

  @override
  String get filterReorderReset => '恢复初始顺序';

  @override
  String get filterReorderHint => '拖动行右侧的手柄来调整顺序。';

  @override
  String get filterApplyingTitle => '正在应用滤镜';

  @override
  String filterApplyingSubtitle(String name, int count) {
    return '$name　$count帧';
  }

  @override
  String get projectListNewFolderTitle => '新建文件夹';

  @override
  String get projectListFolderHint => '也可用于整理同一作品的多集内容或系列作品';

  @override
  String get projectListEmptyTitle => '没有项目';

  @override
  String get projectListEmptyHint => '点击“＋”新建';

  @override
  String get projectListOpenAction => '打开';

  @override
  String get projectListCreateShareAction => '创建.niashare';

  @override
  String get projectListEditFolderAction => '编辑名称与颜色';

  @override
  String get projectListDeleteFolderConfirmTitle => '要删除此文件夹吗？';

  @override
  String get projectListFolderRootOption => '无文件夹（根目录）';

  @override
  String get projectListEditFolderTooltip => '编辑文件夹';

  @override
  String get projectListCreateFolderAction => '新建文件夹';

  @override
  String get projectListFolderColorLabel => '文件夹颜色';

  @override
  String get projectListMaterialIncludeTitle => '包含素材';

  @override
  String get projectListMaterialIncludeHint => '若不包含，接收方将看到缺少素材的警告。';

  @override
  String get projectListMaterialImage => '图片';

  @override
  String get projectListMaterialVideo => '视频';

  @override
  String get projectListMaterialAudio => '音频';

  @override
  String get projectListShareFontNamesHint =>
      '只共享此项目所用的已添加字体名称。请在接收设备上另行安装这些字体。';

  @override
  String get projectListIncludeAutofillPresets => '包含自动上色设置';

  @override
  String projectListIncludeAutofillPresetsHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '同时发送本项目使用的$count个自动上色设置。接收方无需重新分配部件，即可决定颜色并执行自动上色。',
    );
    return '$_temp0';
  }

  @override
  String get blendModeNormal => '正常';

  @override
  String get blendModeMultiply => '正片叠底';

  @override
  String get blendModeScreen => '滤色';

  @override
  String get blendModeOverlay => '叠加';

  @override
  String get blendModeAddition => '相加（发光）';

  @override
  String get blendModeSubtract => '减去';

  @override
  String get blendModeDarken => '变暗';

  @override
  String get blendModeLighten => '变亮';

  @override
  String get blendModeColorBurn => '颜色加深';

  @override
  String get blendModeColorDodge => '颜色减淡';

  @override
  String get blendModeHardLight => '强光';

  @override
  String get blendModeSoftLight => '柔光';

  @override
  String get blendModeDifference => '差值';

  @override
  String get blendModeHue => '色相';

  @override
  String get blendModeSaturation => '饱和度';

  @override
  String get blendModeColor => '颜色';

  @override
  String get blendModeLuminosity => '明度';

  @override
  String get blendModeLinearBurn => '线性加深';

  @override
  String get blendModeLinearDodge => '线性减淡';

  @override
  String get blendModeVividLight => '亮光';

  @override
  String get blendModeLinearLight => '线性光';

  @override
  String get blendModePinLight => '点光';

  @override
  String get blendModeHardMix => '实色混合';

  @override
  String get blendModeExclusion => '排除';

  @override
  String get blendModeDivide => '划分';

  @override
  String get autofillLineColorModeSpecified => '指定颜色';

  @override
  String get autofillLineColorModeSameAsFill => '与填色相同';

  @override
  String get autofillLineColorModeTraceAdjust => '颜色描线、与线稿融合';

  @override
  String get autofillGradientTypeLinear => '直线';

  @override
  String get autofillGradientTypeRadialCenterOut => '放射：中央→外侧';

  @override
  String get autofillGradientTypeRadialOutCenter => '放射：外侧→中央';

  @override
  String get autofillSampleGray => '灰色底色';

  @override
  String get autofillSampleLead => '主角';

  @override
  String get autofillSampleHeroine => '女主角';

  @override
  String get autofillSamplePartUnderpaint => '底色';

  @override
  String get autofillSamplePartHair => '头发';

  @override
  String get autofillSamplePartSkin => '皮肤';

  @override
  String get autofillSamplePartTop => '上衣';

  @override
  String get autofillSamplePartBottom => '下装';

  @override
  String get autofillSamplePartShoes => '鞋子';

  @override
  String get autofillSamplePartRibbon => '丝带';

  @override
  String get autofillSamplePartEyeWhite => '眼白';

  @override
  String get autofillSamplePartPupil => '瞳孔';

  @override
  String get autofillSamplePartIris => '虹膜';

  @override
  String get autofillSamplePartCatchlight => '眼睛高光';

  @override
  String autofillSamplePartShadow(String part, int number) {
    return '$part阴影$number';
  }

  @override
  String autofillSamplePartHighlight(String part) {
    return '$part高光';
  }

  @override
  String get autofillPresetScreenTitle => '自动上色设置';

  @override
  String get autofillPresetSearchHint => '搜索设置';

  @override
  String get autofillPresetEmptyFavorites => '没有加星标的设置';

  @override
  String get autofillPresetEmpty => '没有设置';

  @override
  String get autofillPresetEmptyHint => '点击右下角的“＋”创建';

  @override
  String autofillPresetPartsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count个部件',
    );
    return '$_temp0';
  }

  @override
  String get autofillPresetNewDialogTitle => '新建';

  @override
  String get autofillPresetNameLabel => '设置名称';

  @override
  String get autofillPresetRenameDialogTitle => '重命名设置';

  @override
  String autofillPresetDeleteConfirmTitle(String name) {
    return '要删除“$name”吗？';
  }

  @override
  String get autofillFabImportOption => '导入';

  @override
  String get autofillPresetExportMenuItem => '导出 (.niafill)';

  @override
  String autofillPresetImportSuccessSnackbar(int count) {
    return '已导入$count个预设';
  }

  @override
  String autofillPresetImportFailedSnackbar(String error) {
    return '导入失败：$error';
  }

  @override
  String get autofillShareConflictTitle => '自动上色设置的内容不同';

  @override
  String autofillShareConflictBody(String name) {
    return '此设备上已有与收到的“$name”相同的自动上色设置，但颜色等内容不同。请选择处理方式。';
  }

  @override
  String get autofillShareConflictOverwrite => '覆盖并更新';

  @override
  String get autofillShareConflictOverwriteHint =>
      '将此设备上的设置替换为收到的内容。线稿图层的部件分配保持不变，下次执行自动上色时会用新颜色上色。收到的设置中没有的此设备上的部件不会删除，会保留下来。';

  @override
  String get autofillShareConflictAddNew => '作为另一个设置添加';

  @override
  String get autofillShareConflictAddNewHint => '保留此设备上的设置不变，将收到的内容作为新设置添加。';

  @override
  String get autofillShareConflictAddNewWorkHint => '收到的项目中的线稿图层会使用新添加的设置中的部件。';

  @override
  String autofillPresetExportFailedSnackbar(String error) {
    return '导出失败：$error';
  }

  @override
  String autofillPresetDuplicateName(String name) {
    return '$name（副本）';
  }

  @override
  String get autofillPartSearchHint => '按部件名称搜索';

  @override
  String autofillPartUnconfiguredBanner(int count, String names) {
    return '有$count个部件尚未设置：$names（未选择网点）';
  }

  @override
  String autofillDeleteUsage(int projects, int layers) {
    return '有$projects个作品的$layers个线稿图层正在使用。对这些图层执行自动上色前，请指定其他部件。';
  }

  @override
  String get autofillPartEmpty => '没有部件\n请点击＋按钮添加';

  @override
  String get autofillPartToneUnselected => '未选择网点';

  @override
  String get autofillPartAddDialogTitle => '添加部件';

  @override
  String get autofillPartNameLabel => '部件名称';

  @override
  String get autofillPartAddButton => '添加';

  @override
  String get autofillPartRenameDialogTitle => '重命名部件';

  @override
  String autofillPartDetailDialogTitle(String name) {
    return '$name的详细设置';
  }

  @override
  String get autofillPartFillColorLabel => '填充颜色';

  @override
  String get autofillPartSelectColorButton => '选择颜色';

  @override
  String get autofillPartOutlineLabel => '用指定颜色描边';

  @override
  String get autofillPartOutlineWidthName => '描边粗细';

  @override
  String get autofillPartLineGapName => '填补线稿与填色之间的缝隙';

  @override
  String get autofillPartLineGapHint =>
      '数值越大，越会填充到线条较淡的边缘下方，线稿与填色之间的缝隙越小（用于调整描边或线稿颜色与填色相同时可见的缝隙）。';

  @override
  String get fillJoinOpenStrokesTitle => '连接断开的线条后填充';

  @override
  String get fillJoinOpenStrokesHint =>
      '当线条的起点和终点没有相接，或线条的末端停在另一条线条前面一点时，会先把线条的末端按原来的方向和弯曲程度延长，连到碰到的地方再填充。延长后碰不到任何线条时，会用直线把缺口连起来。相距较远的线条不会被连接。连接只用于确定填充范围，画好的线条不会改变。';

  @override
  String get lassoFillLineGapLabel => '填补线稿与填色之间的缝隙';

  @override
  String get lassoFillLineGapHint => '数值越大，越会填充到线条较淡的边缘下方。为0时，只要有一点颜色就视为线条。';

  @override
  String get autofillEyedropperFromThumbnailButton => '从图片取色';

  @override
  String get autofillEyedropperDialogTitle => '从图片中拾取颜色';

  @override
  String get autofillEyedropperDialogHint => '点击图片以选择颜色';

  @override
  String get autofillEyedropperPickedLabel => '已选颜色';

  @override
  String get autofillEyedropperImageLoadFailedSnackbar => '无法加载图片。';

  @override
  String get autofillThumbnailMenuItem => '设置缩略图';

  @override
  String get autofillThumbnailLoadButton => '载入图片';

  @override
  String get autofillThumbnailDeleteButton => '删除缩略图';

  @override
  String get autofillThumbnailDeleteConfirmTitle => '要删除缩略图吗？';

  @override
  String get autofillThumbnailDeleteConfirmBody => '删除后将恢复为默认的部件颜色显示（最多4色）。';

  @override
  String get autofillThumbnailCropDialogTitle => '调整缩略图';

  @override
  String get autofillThumbnailCropDialogHint => '拖动调整位置，双指缩放，双指旋转';

  @override
  String get autofillThumbnailCropLoadFailed => '无法加载图片，请尝试其他图片。';

  @override
  String get autofillThumbnailSetSnackbar => '已设置缩略图';

  @override
  String get autofillPartGradientSetButton => '设置渐变';

  @override
  String get autofillPartGradientEditButton => '编辑渐变';

  @override
  String get autofillPartFillOpacityName => '不透明度（填色图层）';

  @override
  String get autofillPartLineColorLabel => '线稿颜色';

  @override
  String get autofillPartTraceHueName => '色相';

  @override
  String get autofillPartTraceSaturationName => '饱和度';

  @override
  String get autofillPartTraceLightnessName => '明度';

  @override
  String get autofillPartLineOpacityName => '不透明度（线稿图层）';

  @override
  String get autofillPartToneLabel => '网点';

  @override
  String get autofillPartUseToneCheckbox => '使用网点';

  @override
  String get autofillPartBlendModeLabel => '混合模式';

  @override
  String get autofillPartApplyButton => '应用';

  @override
  String autofillPartGradientDialogTitle(String name) {
    return '$name的渐变';
  }

  @override
  String get autofillPartGradientTypeLabel => '种类';

  @override
  String get autofillPartGradientTypeInfo =>
      '线性：颜色沿指定角度渐变。放射：中心→外侧从中心向外变化，外侧→中心则相反。';

  @override
  String get autofillPartGradientFeatherInfo =>
      '设为0%时相邻颜色的边界会清晰分明。设为100%时会与相邻颜色的边缘完全平滑混合。';

  @override
  String get autofillLineColorModeTraceAdjustInfo =>
      '保留原本的线条颜色，只微调色相、饱和度、明度。想保留线稿的浓淡而不是用单色填满线条时使用此功能。';

  @override
  String autofillPartGradientAngleLabel(int value) {
    return '角度：$value°';
  }

  @override
  String get autofillPartGradientAngleName => '角度';

  @override
  String get autofillPartGradientColorLabel => '颜色';

  @override
  String get autofillPartGradientAddColorButton => '添加颜色';

  @override
  String get autofillPartGradientRemoveButton => '解除渐变';

  @override
  String get autofillPartGradientFeatherName => '模糊强度';

  @override
  String get autofillPartGradientDragHint => '拖动右侧的手柄可调整颜色顺序';

  @override
  String autofillPartGradientStopLabel(int value) {
    return '切换位置: $value%';
  }

  @override
  String get autofillPartGradientStopDragHint =>
      '拖动▲标记可调整各颜色的位置。渐变覆盖部件的整个填充区域。';

  @override
  String get saveTreeScreenTitleTree => '存档树';

  @override
  String get saveTreeScreenTitleSlot => '存档槽';

  @override
  String get timelineExportMenuItem => '导出';

  @override
  String get timelineExportFrameMenuItem => '将当前帧导出为图片';

  @override
  String get timelineExportFrameDialogTitle => '将当前帧导出为图片';

  @override
  String get timelineExportFrameDialogMessage => '将当前显示的这一帧保存为静态图片。请选择格式。';

  @override
  String get timelineExportFramePngOption => '保存为PNG';

  @override
  String get timelineExportFrameJpegOption => '保存为JPEG';

  @override
  String timelineExportFrameSuccessSnackbar(String fileName) {
    return '已保存为$fileName（可在作品列表标签页中查看）';
  }

  @override
  String get timelineExportFrameErrorSnackbar => '帧导出失败';

  @override
  String get timelineDurationChangeMenuItem => '更改长度';

  @override
  String get timelineCanvasSizeChangeMenuItem => '更改画布尺寸';

  @override
  String get timelineDurationFramesLabel => '帧数';

  @override
  String get timelineDurationSecondsLabel => '秒数';

  @override
  String get timelineDurationShrinkConfirmTitle => '确定要缩短吗？';

  @override
  String get timelineDurationShrinkConfirmBody =>
      '缩短场景会删除新范围之外的帧及其中的绘制内容和图层。要删除吗？';

  @override
  String get timelineCanvasSizeDragHint => '拖动框内可移动位置，拖动四角可调整大小（在接近原始尺寸时会自动吸附）';

  @override
  String get timelineCanvasSizeAngleLabel => '角度';

  @override
  String get saveTreeSaveAsChildHint => '将作为所选存档的后续保存。';

  @override
  String get saveTreeSaveAsRootHint => '将作为新的起点保存在树的最上方。';

  @override
  String get saveTreeCommentLabel => '备注';

  @override
  String get saveTreeCommentHint => '例：背景完成';

  @override
  String saveTreeSizeWarningSnackbar(String size) {
    return '存档树的容量正在变大（约$size）。建议删除不需要的存档数据。';
  }

  @override
  String get saveTreeDeleteFailedSnackbar => '存档数据删除失败';

  @override
  String get saveTreeMemoNotSavedSnackbar => '备注保存失败。请检查剩余存储空间';

  @override
  String saveTreeSaveFailedSnackbar(String error) {
    return '保存失败。请检查剩余存储空间后重试（$error）';
  }

  @override
  String get saveTreeSlotWriteTooltip => '保存到此存档槽';

  @override
  String get saveTreeSlotLoadTooltip => '从此存档槽读取';

  @override
  String get saveTreeSlotDeleteTooltip => '删除此存档槽';

  @override
  String saveTreeSlotSaveDialogTitle(int n) {
    return '保存到存档槽$n';
  }

  @override
  String saveTreeSlotOverwriteWarning(String date) {
    return '将覆盖现有数据（$date）。';
  }

  @override
  String get saveTreeRestoreAction => '读取';

  @override
  String get saveTreeTimelineActionChoiceBody =>
      '请选择是用当前内容“覆盖保存”这个存档，还是“从此处继续作业”。';

  @override
  String get saveTreeOverwriteAction => '覆盖保存';

  @override
  String get saveTreeOverwriteConfirmBody => '将用当前作品覆盖此存档。之前保存的内容将会消失，确定吗？';

  @override
  String get saveTreeProjectDetailResumeBody =>
      '要从这份存档继续作业吗？\n\n当前进度将被覆盖。如需保留，请先手动保存。';

  @override
  String get saveTreeLoadFailedSnackbar => '存档数据读取失败';

  @override
  String saveTreeRestoredSnackbar(String name) {
    return '已读取存档数据（$name）';
  }

  @override
  String saveTreeSlotLabel(int n) {
    return '存档槽$n';
  }

  @override
  String get saveTreeNoDataLabel => '没有存档数据';

  @override
  String get saveTreeEmptyTitle => '没有存档数据';

  @override
  String get saveTreeEmptyHint => '点击上方的“保存”按钮即可创建第一个节点';

  @override
  String get saveTreeNodeDefaultTitle => '存档';

  @override
  String saveTreeNodeDatedName(String date) {
    return '$date的存档';
  }

  @override
  String get saveTreeChangeDataTitle => '更改存档数据';

  @override
  String saveTreeChangeDataTitleWithProject(String name) {
    return '更改存档数据（$name）';
  }

  @override
  String get saveTreeChangeExceedMessage =>
      '当前的存档数量已\n超过新的可存档数量上限。\n\n请选择要保留的存档数据。';

  @override
  String saveTreeKeepableCountLabel(int n) {
    return '可保留的存档数：$n个';
  }

  @override
  String saveTreeKeepLatestButton(int n) {
    return '保留最新$n个';
  }

  @override
  String get saveTreeSelectDataButton => '选择存档数据';

  @override
  String saveTreeSelectedCountLabel(int selected, int limit) {
    return '已选择：$selected / $limit个';
  }

  @override
  String get saveTreeBackButton => '返回';

  @override
  String get saveTreeNextButton => '下一步';

  @override
  String get saveTreeDiscardDialogTitle => '未选择的存档数据';

  @override
  String get saveTreeArchiveOptionTitle => '作为存档保留（推荐）';

  @override
  String get saveTreeArchiveOptionSubtitle => '切换回存档树方式时会自动还原。\n会占用存储空间。';

  @override
  String get saveTreeDeleteOptionTitle => '彻底删除';

  @override
  String saveTreeDeleteOptionSubtitle(int count) {
    return '将彻底删除未选择的$count个数据。\n可节省存储空间。\n※删除后的数据无法恢复。';
  }

  @override
  String get saveTreeApplyChangeButton => '应用更改';

  @override
  String get canvasEditMenuAutofillPresets => '自动上色设置';

  @override
  String get canvasEditMenuAutofillPresetsSubtitle => '编辑各部位的颜色、网点组合';

  @override
  String get canvasEditMenuBackgroundToggle => '切换背景';

  @override
  String get canvasEditMenuBackgroundCurrentColor => '当前：项目背景色（点击切换为透明）';

  @override
  String get canvasEditMenuBackgroundCurrentTransparent => '当前：透明（点击切换为项目背景色）';

  @override
  String get canvasEditMenuOnionSkinSubtitle => '以淡淡的方式叠加显示前后帧';

  @override
  String get canvasEditMenuFilterSubtitle => '应用模糊、色调曲线等效果';

  @override
  String get canvasEditMenuFrameMultiSelect => '多选帧';

  @override
  String get canvasEditMenuFrameMultiSelectSubtitle => '用于批量处理（如批量应用滤镜等）';

  @override
  String get canvasEditMenuPressureCurve => '笔压曲线·防抖';

  @override
  String get canvasEditMenuPressureCurveSubtitle => '打开笔输入设置（与设置界面共用）';

  @override
  String get canvasEditMenuMeshTransform => '自由变形、网格变形';

  @override
  String get canvasEditMenuMeshTransformSubtitle => '无需选区即可变形整个图层';

  @override
  String get meshTransformPanelTitle => '自由变形、网格变形';

  @override
  String get meshTransformDensityLabel => '网格密度';

  @override
  String get meshTransformRotateLabel => '旋转';

  @override
  String get meshTransformScaleLabel => '缩放';

  @override
  String get meshTransformApplyButton => '应用';

  @override
  String get meshTransformDiscardConfirmTitle => '要舍弃变形吗？';

  @override
  String get meshTransformDiscardConfirmBody => '正在编辑的变形将被舍弃。';

  @override
  String get meshTransformDiscardConfirmAction => '舍弃';

  @override
  String get canvasLassoEnclosedLabel => '填充封闭区域';

  @override
  String get canvasInvertSelectionTooltip => '反转选区';

  @override
  String get canvasRulerFirstUseTip => '使用标尺可以画出笔直的线条和整齐的图形。';

  @override
  String get canvasRulerTooltip => '标尺';

  @override
  String get commonUndo => '撤销';

  @override
  String get commonRedo => '重做';

  @override
  String get canvasSettingsMenuTooltip => '设置/编辑';

  @override
  String canvasFrameSelectedCount(int selected, int total) {
    return '已选择 $selected / $total 帧';
  }

  @override
  String canvasFramesDeletedNotice(num count) {
    return '已删除$count帧';
  }

  @override
  String get canvasSelectAllButton => '全选';

  @override
  String get canvasDeselectAllButton => '取消全选';

  @override
  String get canvasSelectionFreeTransform => '自由变形';

  @override
  String get canvasSelectionUnifiedTransform => '一体变形';

  @override
  String get canvasSelectionMeshTransform => '网格变形';

  @override
  String get canvasSelectionRevertButton => '取消变形';

  @override
  String get canvasSelectionRevertTooltip => '放弃变形并退出选择工具';

  @override
  String get canvasSelectionApplyButton => '应用变形';

  @override
  String get canvasSelectionApplyTooltip => '保留变形和选区并退出选择工具';

  @override
  String get canvasSelectionSliderMoveX => 'X 移动';

  @override
  String get canvasSelectionSliderMoveY => 'Y 移动';

  @override
  String get canvasSelectionSliderScale => '缩放';

  @override
  String get canvasSelectionSliderRotate => '旋转';

  @override
  String get canvasApplyFilterButton => '应用滤镜';

  @override
  String get canvasShapeOff => '关闭（返回普通画笔）';

  @override
  String get canvasShapeLine => '线条';

  @override
  String get canvasShapeRect => '矩形';

  @override
  String get canvasShapeCircle => '圆形';

  @override
  String get canvasMissingMaterialsSnackbar => '有缺失的素材';

  @override
  String get canvasResearchButton => '重新搜索';

  @override
  String get canvasTextInputTitle => '输入文字';

  @override
  String get canvasTextEditTitle => '编辑文字';

  @override
  String get canvasTextInputHint => '请输入文字';

  @override
  String get canvasTextFontLabel => '字体';

  @override
  String get canvasTextStandardFont => '标准字体';

  @override
  String get textFontBundledNotoSerifJp => 'Noto Serif JP';

  @override
  String get textFontBundledHakkouMincho => 'Hakkou Mincho';

  @override
  String get textFontBundledKuramubon => 'Kuramubon';

  @override
  String get textFontBundledDelaGothicOne => 'Dela Gothic One';

  @override
  String get textFontPickerReady => '可直接使用的字体';

  @override
  String get textFontPickerDownloadable => '可下载的字体';

  @override
  String get textFontPickerDownloadableNote =>
      '均采用 SIL Open Font License 等许可，可免费用于商业用途。点按即可下载并选用该字体。';

  @override
  String get fontScriptJapanese => '日语';

  @override
  String get fontScriptKorean => '韩语';

  @override
  String get fontScriptChinese => '中文';

  @override
  String get canvasTextBold => '粗体';

  @override
  String get canvasTextItalic => '斜体';

  @override
  String get canvasTextVertical => '竖排';

  @override
  String get canvasTypesettingHelpTooltip => '关于排版与注音';

  @override
  String get canvasTextLineHeight => '行距';

  @override
  String get canvasTextLetterSpacing => '字间距';

  @override
  String get canvasTextAlign => '对齐';

  @override
  String get canvasTextOutline => '描边';

  @override
  String get canvasOutlineWidthLabel => '粗细';

  @override
  String get canvasHelpRotationTitle => '半角英数字旋转（仅限竖排）';

  @override
  String get canvasHelpRotationBody => '英文字母和符号会自动旋转90°显示。';

  @override
  String get canvasHelpTatechuyokoTitle => '纵中横（仅限竖排）';

  @override
  String get canvasHelpTatechuyokoBody =>
      '连续2位半角数字会自动以横向排列的方式收纳在一个字符的高度内（例：12）。';

  @override
  String get canvasHelpRubyTitle => '注音标注（类似日语振假名的读音标注）';

  @override
  String canvasHelpRubyBody(String example) {
    return '输入类似“$example”的格式，会在基底文字上方（横排时）或右侧（竖排时）显示小号的读音标注。竖排、横排均可使用，但含有注音标注的文字在横排时将无法自动换行（仅支持手动换行）。';
  }

  @override
  String get canvasHelpRubyExample => '名字|míngzi';

  @override
  String get layerPanelTitle => '图层';

  @override
  String get layerPanelHelpTooltip => '帮助';

  @override
  String get layerPanelSearchHint => '按图层名称搜索';

  @override
  String get layerPanelSelectAll => '全选';

  @override
  String get layerPanelDeselectAll => '取消全选';

  @override
  String get layerPanelNewLayerButton => '普通图层';

  @override
  String get layerPanelNewFolderButton => '新建文件夹';

  @override
  String get layerPanelImportImageButton => '导入图片';

  @override
  String get layerImportFit => '放入整张图片';

  @override
  String get layerImportFitDesc => '整张图片都放在画布内。';

  @override
  String get layerImportFill => '填满画布';

  @override
  String get layerImportFillDesc => '超出画布的部分会被裁掉。';

  @override
  String get layerImportReplace => '替换当前图层';

  @override
  String get layerImportReplaceDesc => '不新建图层，把当前图层的画替换为图片。';

  @override
  String get canvasImagePlacementTitle => '放置图片';

  @override
  String get canvasImagePlacementHint =>
      '拖动图片可移动位置，拖动四角可调整大小，拖动右上角的圆圈可旋转。点按“取消”可重新选择图片。';

  @override
  String get canvasImagePlacementUnreadable => '无法加载图片，请选择其他图片。';

  @override
  String layerPanelDefaultLayerName(int n) {
    return '图层$n';
  }

  @override
  String layerPanelDefaultFolderName(int n) {
    return '文件夹$n';
  }

  @override
  String layerPanelDefaultLineartName(int n) {
    return '线稿$n';
  }

  @override
  String layerPanelDefaultAutofillName(int n) {
    return '自动上色$n';
  }

  @override
  String layerPanelDefaultCommonName(int n) {
    return '公共$n';
  }

  @override
  String layerPanelDefaultTextName(int n) {
    return '文字$n';
  }

  @override
  String layerPanelAutofillLineartLayerName(String name) {
    return '$name（线稿）';
  }

  @override
  String layerPanelAutofillFillLayerName(String name) {
    return '$name（自动上色）';
  }

  @override
  String get layerPanelClippingBadge => '剪贴';

  @override
  String get layerPanelAddTooltip => '添加其他';

  @override
  String get layerPanelAutofillMarkTooltip => '线稿已更新。点按可将自动上色更新为最新状态。';

  @override
  String get layerPanelRangeAllFrames => '全部帧';

  @override
  String get layerPanelRangeCurrentScene => '当前场景';

  @override
  String get layerPanelRangeSceneSpecified => '指定场景';

  @override
  String layerPanelRangeFrameSpan(int start, int end) {
    return '$start～$end';
  }

  @override
  String get layerPanelMenuFrameRangeChange => '更改显示帧范围';

  @override
  String get layerPanelMenuRangeChange => '更改显示范围';

  @override
  String get layerPanelMenuPartAssign => '部件设置';

  @override
  String get layerPanelMenuRunAutofill => '执行自动上色';

  @override
  String get layerPanelMenuOrphanFill => '用最新颜色填充';

  @override
  String get layerPanelMenuOrphanFillSubtitle => '未找到对应的线稿图层，因此仅执行颜色更新';

  @override
  String get layerPanelMenuReplaceMaterial => '替换素材';

  @override
  String layerPanelDeleteConfirmTitle(String name) {
    return '要删除$name吗？';
  }

  @override
  String get layerPanelDeleteConfirmBody => '将从该素材显示范围内的所有帧中删除。';

  @override
  String layerCommonDeleteThisFrameOnly(int n) {
    return '仅从此帧（F$n）移除';
  }

  @override
  String get layerCommonDeleteThisFrameOnlyDesc => '其他帧仍会保留。';

  @override
  String layerCommonDuplicateThisFrameOnly(int n) {
    return '仅复制到此帧（F$n）';
  }

  @override
  String get layerCommonDuplicateThisFrameOnlyDesc => '作为普通图层，只复制到此帧。';

  @override
  String get layerPanelRangeDialogTitle => '显示范围';

  @override
  String get layerPanelRangeStartFrameLabel => '起始帧';

  @override
  String get layerPanelRangeEndFrameLabel => '结束帧';

  @override
  String get rangeSliderStartSide => '开始';

  @override
  String get rangeSliderEndSide => '结束';

  @override
  String get layerPanelRangeTilde => '～';

  @override
  String get layerPanelRangeUseCurrentButton => '从第一帧到最后一帧';

  @override
  String layerPanelRangeNumberError(int count) {
    return '请输入介于 1 和 $count 之间的开始帧和结束帧。';
  }

  @override
  String get layerPanelRangeOrderError => '结束帧不能早于开始帧。';

  @override
  String get layerPanelRangeTargetSceneLabel => '目标场景';

  @override
  String get layerPanelRangeFrameRangeLabel => '指定帧范围';

  @override
  String get layerPanelMenuNormalLayer => '普通图层';

  @override
  String get layerPanelMenuCommonLayer => '公共图层';

  @override
  String get layerPanelMenuLineartLayer => '自动上色用线稿图层';

  @override
  String get layerPanelMenuAutofillLayer => '自动上色图层';

  @override
  String get layerPanelOpacityLabel => '不透明度';

  @override
  String get layerPanelLockLabel => '锁定';

  @override
  String get layerPanelOpacityLockLabel => '锁定不透明度';

  @override
  String get canvasLayerLockedNotice => '此图层已锁定，无法编辑。请在图层设置中关闭“锁定”。';

  @override
  String get layerPanelBrightnessToAlphaOpacityLocked =>
      '此图层的不透明度已锁定，无法使用“按明度透明化”。请在图层设置中关闭“锁定不透明度”。';

  @override
  String get layerPanelSelectionLayerName => '选择图层';

  @override
  String get layerPanelSelectionReset => '重置选区';

  @override
  String get layerPanelClearPixels => '清除绘制内容';

  @override
  String get layerPanelClearPixelsInSelection => '只清除选区内部';

  @override
  String get canvasClearFrame => '清除这一帧的全部绘画';

  @override
  String get canvasClearFrameConfirmTitle => '要清除这一帧的全部绘画吗？';

  @override
  String get canvasClearFrameConfirmBody =>
      '将清除这一帧上画的全部内容，包括隐藏图层。锁定的图层、公共图层、文字和素材不会被清除。即使有选区，也会清除整帧。可以撤销恢复。';

  @override
  String get canvasClearFrameAction => '全部清除';

  @override
  String get canvasClearFrameNothing => '没有可清除的绘画。锁定的图层、公共图层、文字和素材不在全部清除的范围内。';

  @override
  String layerPanelClearConfirmTitle(String name) {
    return '要清除$name的绘画吗？';
  }

  @override
  String get layerPanelClearConfirmBody => '将清除这一帧中该图层的全部绘画。可以撤销恢复。';

  @override
  String get layerPanelClearConfirmBodyCommon =>
      '将在它显示的每一帧中清除该公共图层的全部绘画。可以撤销恢复。';

  @override
  String get layerPanelClearConfirmBodyMaterial => '素材只在这一帧消失，前后帧仍会正常显示。可以撤销。';

  @override
  String get layerPanelClearConfirmBodyInSelection =>
      '只清除该图层绘画中位于选区内的部分。可以撤销恢复。';

  @override
  String get layerPanelClearConfirmCommonNote => '这是公共图层，因此会在它显示的每一帧中都被清除。';

  @override
  String get canvasSelectionLayerNotice =>
      '在选择图层上，可以用笔、橡皮擦和填充桶绘制选区。其他操作请先选择要绘画的图层。';

  @override
  String get layerPanelClearOpacityLocked =>
      '此图层的不透明度已锁定，无法清除绘制内容。请在图层设置中关闭“锁定不透明度”。';

  @override
  String get layerPreviewLoadFailed => '无法显示此图层的画面';

  @override
  String canvasHistoryMovedToScene(String scene, int frame) {
    return '已移至“$scene”的第$frame帧';
  }

  @override
  String get canvasMaterialLayerNotice =>
      '此图层是时间轴的素材，无法在画布上编辑。请在时间轴中编辑素材，并在其他图层上绘画。';

  @override
  String get canvasTextLayerNotice =>
      '此图层是用文字工具放置的文字，无法用画笔等工具编辑。请用文字工具点按文字进行修改，并在其他图层上绘画。';

  @override
  String brushPanelDeleteConfirmTitle(String name) {
    return '要删除“$name”吗？';
  }

  @override
  String get brushPanelDeleteConfirmBody => '删除的画笔无法恢复。';

  @override
  String get brushPanelResetRememberedValues => '将粗细和不透明度恢复为默认值';

  @override
  String numberInputRangeError(String min, String max) {
    return '请输入$min到$max之间的数字';
  }

  @override
  String get layerPanelClippingDescription => '仅在下方图层的不透明范围内绘制';

  @override
  String get layerPanelConvertToCommonLabel => '更改为公共图层';

  @override
  String get layerPanelConvertOption1Title => '将当前图层设为公共图层';

  @override
  String get layerPanelConvertOption1Subtitle => '仅将此图层设置为公共图层';

  @override
  String get layerPanelConvertOption2Title => '合并显示中的图层后设为公共图层';

  @override
  String get layerPanelConvertOption2Subtitle => '将当前显示中的所有图层合并后的结果创建为公共图层';

  @override
  String get layerPanelCommonRangeTitle => '公共图层范围';

  @override
  String get layerPanelHelpDialogTitle => '关于图层';

  @override
  String get layerPanelHelpBlendModeBody =>
      '更改图层的合成方式，包括正片叠底、滤色、叠加等。点按图块后，上方的预览会显示此帧使用该合成方式的效果，点按“应用”即可确定。';

  @override
  String get layerPanelHelpClippingBody => '仅在下方图层的不透明像素范围内绘制。需要控制绘制范围时请使用此功能。';

  @override
  String get layerPanelCommonLayerLabel => '公共图层';

  @override
  String get layerPanelHelpCommonLayerBody => '在多个帧之间共享相同内容的图层。可以设置显示的帧范围。';

  @override
  String get layerPanelAutofillMethodTitle => '自动上色方式';

  @override
  String get layerPanelAutofillNoLineartSnackbar => '未找到对应的自动上色用线稿图层。';

  @override
  String get layerPanelAutofillNote1 => '※ 首次执行自动上色时，无论选择哪种方式都会根据线稿新建填色。';

  @override
  String get layerPanelAutofillNote2 => '※ 若不存在自动上色图层，无论选择哪一项都将从头判定区域进行自动上色。';

  @override
  String get layerPanelAutofillSmartUpdateTitle => '仅更新发生变化的形状';

  @override
  String get layerPanelAutofillSmartUpdateHint => '通常推荐使用。应用线稿变化，同时尽量保留已有的手动调整';

  @override
  String get layerPanelAutofillSmartUpdateNote =>
      '※ 新增区域会自动填色，重叠的已有区域保留原有颜色，已从线稿移除的区域会被清除。';

  @override
  String get layerPanelAutofillRepaintTitle => '按线稿更新形状并上色';

  @override
  String get layerPanelAutofillRepaintHint => '需要让填色形状跟随当前自动上色用线稿时使用';

  @override
  String get layerPanelAutofillRepaintNote =>
      '※ 将根据自动上色用线稿重新判定区域。当前自动上色形状会被替换。';

  @override
  String get layerPanelAutofillColorUpdateTitle => '保持形状，仅更新颜色';

  @override
  String get layerPanelAutofillColorUpdateHint => '希望保留手动调整过的自动上色形状时使用';

  @override
  String get layerPanelAutofillColorUpdateNote =>
      '※ 在保持当前不透明区域的同时更新为最新颜色。手动调整的形状会保留。';

  @override
  String get layerPanelExecuteButton => '执行';

  @override
  String get layerPanelAutofillPartMissingSnackbar => '尚未设置部件。请通过“部件设置”进行设置。';

  @override
  String get layerPanelAutofillPickPartTitle => '选择要上色的部件';

  @override
  String get layerPanelAutofillPickPartEmptyHint => '在自动上色设置中创建部件后，即可在此选择。';

  @override
  String get layerPanelAutofillOpenPresets => '打开自动上色设置';

  @override
  String get layerPanelAutofillAddWithoutPart => '不选择部件直接添加';

  @override
  String timelineAutofillPartlessLayers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count个自动上色图层未设置部件，因此没有上色。请在图层菜单的“部件设置”中设置。',
    );
    return '$_temp0';
  }

  @override
  String get layerPanelAutofillPresetMissingSnackbar => '在自动上色设置中找不到对应的部位。';

  @override
  String get layerPanelOrphanFillSuccessSnackbar => '未找到对应的线稿图层，已改为用最新颜色填充。';

  @override
  String get layerPanelOrphanFillFailSnackbar => '未设置部件，或没有填充形状，因此无法处理。';

  @override
  String get layerPanelAutofillUpdateHelpTitle => '自动上色更新标记';

  @override
  String get layerPanelAutofillUpdateHelpBody => '当前的自动上色不是最新状态。点按即可更新。';

  @override
  String layerPanelReplaceMaterialSuccessSnackbar(String name) {
    return '已替换素材：$name';
  }

  @override
  String get layerPanelReplaceMaterialFailedSnackbar => '无法替换素材。请检查图片文件后重试。';

  @override
  String layerPanelImportImageSuccessSnackbar(String name) {
    return '已导入图片：$name';
  }

  @override
  String layerPanelCopySuffix(String name) {
    return '$name的副本';
  }

  @override
  String get layerCopiedNotice => '已复制图层。向下滑动即可粘贴';

  @override
  String get layerPastedNotice => '已粘贴图层';

  @override
  String get layerCopyFailedNotice => '无法复制图层';

  @override
  String get layerPasteEmptyNotice => '没有可粘贴的已复制图层';

  @override
  String get layerPanelTwoFingerSwipeHint => '用两根手指在图层上向上滑动可复制，向下滑动可粘贴';

  @override
  String get timelineFullscreenPreviewCloseTooltip => '关闭全屏预览';

  @override
  String get timelineDefaultProjectName => '项目名称';

  @override
  String get timelinePreviewPlaceholder => '预览';

  @override
  String get timelinePreviewFullscreenTip => '点击可全屏显示预览，便于确认成品效果。';

  @override
  String get timelineSplitTooltip => '分割';

  @override
  String timelineSplitResultOne(String name, int before, int after) {
    return '将“$name”在F$before与F$after之间分成两段。';
  }

  @override
  String timelineSplitResultMany(int count, int before, int after) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '将$count个片段在F$before与F$after之间各分成两段。',
    );
    return '$_temp0';
  }

  @override
  String timelineSplitNoneAtPlayhead(int frame) {
    return '播放位置（F$frame）上没有片段。请将播放位置移到要分割的地方。';
  }

  @override
  String timelineSplitChosenAway(int frame) {
    return '所选片段不在播放位置（F$frame）上。请移动播放位置，或选择其他片段。';
  }

  @override
  String get timelineSplitHintAll => '点按片段将其选中，即可只分割选中的片段。';

  @override
  String get timelineSplitHintChosen => '只分割点按选中的片段。再次点按可取消选择。';

  @override
  String get timelineSplitApply => '分割';

  @override
  String get timelineSplitClearChoice => '取消选择';

  @override
  String get timelineClipMoveTip => '长按片段并左右或上下拖动即可移动。上下拖动可移到另一行。点按可打开设置。';

  @override
  String get timelineVideoFrameUnavailable => '无法显示视频画面';

  @override
  String get timelineFadeToColor => '淡出';

  @override
  String get timelineFadeFromColor => '淡入';

  @override
  String get timelineEffectTrackFadeIn => '淡入';

  @override
  String get timelineEffectTrackFadeOut => '淡出';

  @override
  String get previewShowCameraView => '按相机视角显示';

  @override
  String get previewShowWholeCanvas => '显示整个画布';

  @override
  String get timelinePreviewFullscreenTooltip => '全屏显示预览';

  @override
  String get timelineAddVideoTooltip => '+ 视频';

  @override
  String get timelineAddAudioTooltip => '+ 音源';

  @override
  String get timelineEffectFilterLabel => '演出滤镜';

  @override
  String get timelineAddCameraKfTooltip => '添加相机关键帧';

  @override
  String get timelineAddWatermarkTooltip => '+ 水印';

  @override
  String get timelineStackScopeRange => '帧范围';

  @override
  String get timelineStackTargetLabel => '此叠放顺序用于';

  @override
  String get timelineStackTargetScenes => '多选场景';

  @override
  String get timelineStackTargetAllFrames => '所有帧';

  @override
  String get timelineStackScenesHint =>
      '所选场景的所有帧使用相同的顺序。在这里调整后，所选的全部场景都会使用该顺序。';

  @override
  String get timelineStackAllFramesHint =>
      '所有场景的所有帧使用相同的顺序。在这里调整后，所有场景都会使用该顺序。';

  @override
  String get timelineStackRangesTakePriority => '指定了帧范围的帧优先使用该范围的顺序。';

  @override
  String timelineStackRangeLabel(int start, int end) {
    return 'F$start～F$end';
  }

  @override
  String timelineStackRangeAdd(int n) {
    return '在F$n添加范围';
  }

  @override
  String get timelineStackRangeHint => '只有指定范围内的帧使用这里排列的顺序，范围外使用整个场景的顺序。';

  @override
  String get timelineStackRangeEmpty => '还没有范围。用上面的按钮可在当前帧创建。';

  @override
  String timelineStackRangeOrderHint(String range) {
    return '$range的叠放顺序（越靠上越在前）。拖动手柄或使用箭头调整顺序。';
  }

  @override
  String get timelineStackRangeDelete => '删除此范围';

  @override
  String get timelineAddMaterialTooltip => '添加素材';

  @override
  String get timelineAddSceneTooltip => '添加场景';

  @override
  String sceneDefaultName(int number) {
    return '场景$number';
  }

  @override
  String get timelineMaterialRowLabel => '所在行';

  @override
  String get timelineMaterialNewRow => '新行';

  @override
  String get timelineAddTextTooltip => '+ 文字';

  @override
  String get timelineAddImageTooltip => '+ 图片';

  @override
  String get timelineStackOrderTitle => '叠放顺序';

  @override
  String get timelineMaterialText => '文字';

  @override
  String get timelineAddTextDialogTitle => '添加文字';

  @override
  String get timelineEditSectionText => '文字';

  @override
  String get timelineEditSectionTransform => '位置';

  @override
  String get timelineEditSectionMask => '蒙版';

  @override
  String get timelineEditSectionCrop => '裁剪';

  @override
  String get timelineCropHint => '从素材的边缘裁掉可见的部分。也可以在预览上拖动边框的角和边。原图片或视频不会改变。';

  @override
  String get timelineCropLeft => '裁剪左侧';

  @override
  String get timelineCropRight => '裁剪右侧';

  @override
  String get timelineCropTop => '裁剪顶部';

  @override
  String get timelineCropBottom => '裁剪底部';

  @override
  String get timelineCropReset => '重置裁剪';

  @override
  String get timelineEditSectionRegion => '选区';

  @override
  String get timelineRegionHint =>
      '在预览上拖动圈出一个范围，然后选择移动/变形、创建副本或删除。视频的每一帧都会应用相同的编辑。原图片或视频不会改变。';

  @override
  String get timelineRegionShapeFreehand => '自由形状';

  @override
  String get timelineRegionNoSelection => '尚未选择范围。';

  @override
  String get timelineRegionMove => '移动/变形';

  @override
  String get timelineRegionSelectAll => '全选';

  @override
  String get timelineRegionClearSelection => '取消选择';

  @override
  String timelineRegionLimit(int count) {
    return '最多可添加$count个选区编辑。';
  }

  @override
  String get timelineRegionAdjustHint =>
      '在预览上拖动可移动，拖动角上的圆点可缩放，拖动边上的圆点可横向或纵向拉伸，拖动上方的圆点可旋转。也可以用两指操作。';

  @override
  String get timelineRegionScaleX => '横向缩放';

  @override
  String get timelineRegionScaleY => '纵向缩放';

  @override
  String get timelineRegionFlipHorizontal => '水平翻转';

  @override
  String get timelineRegionFlipVertical => '垂直翻转';

  @override
  String get timelineRegionResetTransform => '恢复原位';

  @override
  String get timelineRegionDone => '完成';

  @override
  String timelineRegionEditsTitle(int count) {
    return '选区编辑（$count）';
  }

  @override
  String timelineRegionEditNumbered(int number, String action) {
    return '$number. $action';
  }

  @override
  String get timelineRegionEditRemove => '移除此编辑';

  @override
  String get timelineRegionRemoveAll => '移除全部选区编辑';

  @override
  String get timelineEditSectionDuration => '长度调整';

  @override
  String get timelineDurationRangeTitle => '时间范围';

  @override
  String get timelineDurationRangeHint =>
      '片段在时间轴上占用的第一帧和最后一帧。也可以在时间轴上拖动片段的边缘来更改。';

  @override
  String get timelineDurationStartLabel => '起始帧';

  @override
  String get timelineDurationEndLabel => '结束帧';

  @override
  String timelineDurationLength(int frames, String seconds) {
    return '长度：$frames帧（$seconds秒）';
  }

  @override
  String timelineDurationInvalid(int max) {
    return '请输入1到$max之间的整数。起始不能在结束之后。';
  }

  @override
  String get timelineDurationOverlap => '未更改：使用此范围会与同一行的其他片段重叠。';

  @override
  String get timelineDurationBeforeSource => '未更改：片段不能早于其音频的开头。';

  @override
  String get timelineTransformRotationX => 'X轴旋转';

  @override
  String get timelineTransformRotationY => 'Y轴旋转';

  @override
  String get timelineTransformRotationZ => 'Z轴旋转';

  @override
  String get timelineTransformReset => '重置位置';

  @override
  String timelineKeyframeAddHere(int n) {
    return '在F$n添加关键帧';
  }

  @override
  String timelineKeyframeRemoveHere(int n) {
    return '删除F$n的关键帧';
  }

  @override
  String get timelineKeyframeWholeHint => '整个素材使用相同的位置。要让它动起来，请移到其他帧并添加关键帧。';

  @override
  String timelineKeyframeAnimHint(int count, int n) {
    return '$count个关键帧：修改会记录在F$n，中间的帧自动补间。';
  }

  @override
  String get timelineGizmoHint => '在预览上拖动可移动，拖动角上的圆点可缩放，拖动上方的圆点可旋转。也可以用两指操作。';

  @override
  String timelineMaterialOutOfRange(int start, int end) {
    return '此帧不显示（在F$start～F$end显示）';
  }

  @override
  String get timelineMaskNone => '无';

  @override
  String get timelineMaskRectangle => '矩形';

  @override
  String get timelineMaskEllipse => '椭圆';

  @override
  String get timelineMaskCenterX => '中心 X';

  @override
  String get timelineMaskCenterY => '中心 Y';

  @override
  String get timelineMaskWidth => '宽度';

  @override
  String get timelineMaskHeight => '高度';

  @override
  String get timelineMaskFeather => '羽化';

  @override
  String get timelineMaskInvert => '反转（隐藏内侧）';

  @override
  String get timelineMaskHint => '只显示蒙版内侧。反转后改为隐藏内侧。';

  @override
  String get timelineStackOrderHint => '越靠上越显示在前面。拖动手柄或使用箭头调整顺序。';

  @override
  String get timelineStackScopeScene => '当前整个场景';

  @override
  String get timelineStackFrameUnit => '帧（插画）';

  @override
  String get timelineStackResetScene => '恢复默认顺序';

  @override
  String get timelineStackFrameMaskTitle => '帧（插画）蒙版';

  @override
  String get timelineStackFrameMaskHint => '只裁切绘制的画面，不影响文字、图片和视频。在画布上绘制时不会被隐藏。';

  @override
  String get timelineStackMoveUp => '上移一层';

  @override
  String get timelineStackMoveDown => '下移一层';

  @override
  String timelineStackSelectedCount(int count) {
    return '已选择$count项';
  }

  @override
  String get timelineStackBringToFront => '移到最前';

  @override
  String get timelineStackSendToBack => '移到最后';

  @override
  String get timelineStackDeselectAll => '取消全选';

  @override
  String get timelineStackSelectAll => '全选';

  @override
  String get timelineStackMultiSelectHint =>
      '长按项目即可多选。选中的项目可以用箭头、拖动或下方的按钮一起移动。';

  @override
  String get timelineWatermarkNotRegisteredTitle => '尚未注册水印';

  @override
  String get timelineWatermarkNotRegisteredBody => '请先在设置界面的“水印”中注册图片或文字。';

  @override
  String get timelineOpenSettingsButton => '打开设置';

  @override
  String get timelineWatermarkSelectTitle => '选择水印';

  @override
  String timelineWatermarkAddedSnackbar(String name) {
    return '已添加水印（将显示在全部帧中）：$name';
  }

  @override
  String get timelineWatermarkEditTitle => '编辑水印';

  @override
  String get timelineWatermarkAngleLabel => '角度';

  @override
  String get timelineWatermarkSizeLabel => '大小';

  @override
  String get timelineWatermarkOpacityLabel => '不透明度';

  @override
  String get timelineWatermarkLoopLabel => '始终显示（循环显示）';

  @override
  String get timelineWatermarkLoopSubtitle => '关闭后仅在当前场景中显示';

  @override
  String get timelineConfirmButton => '确定';

  @override
  String get timelineClipSelectDoneButton => '完成';

  @override
  String get timelineClipOverlapDialogTitle => '与现有片段重叠';

  @override
  String get timelineClipOverlapDialogBody => '粘贴位置与现有片段重叠，要如何放置？';

  @override
  String get timelineClipPasteTooLong => '所选片段组无法放入目标场景。请先延长场景，再粘贴。';

  @override
  String get timelineClipOverlapPlaceBefore => '放在前面';

  @override
  String get timelineClipOverlapPlaceAfter => '放在后面';

  @override
  String get timelineClipOverlapPlaceNewRow => '重叠放置（新增一行）';

  @override
  String get timelineSceneRenameTitle => '场景改名';

  @override
  String get timelineSceneDeleteMenuItem => '删除场景';

  @override
  String get timelineDurationLimitTitle => '已达到长度上限';

  @override
  String get timelineDurationLimitBodyFree =>
      '免费版可将作品延长至 90 秒。时长权益可将上限提高到 2 小时。';

  @override
  String get timelineDurationLimitBodyPremium => '时长权益可将作品延长至 2 小时。';

  @override
  String timelineSceneDeleteConfirmTitle(String name) {
    return '要删除“$name”吗？';
  }

  @override
  String get timelineSceneDeleteConfirmBody =>
      '场景内的全部帧、公共图层、文字素材、视频素材、图片素材、水印等全部数据都将被删除。';

  @override
  String timelineSceneMultiDeleteConfirmTitle(int count) {
    return '要删除已选中的$count个场景吗？';
  }

  @override
  String get timelineAutofillUpdateHelpBody =>
      '该场景/帧中包含并非最新状态的自动上色图层。在图层面板中点按目标图层即可更新。';

  @override
  String get timelineFrameTrackLabel => '帧';

  @override
  String get timelineFrameClipboardStale => '复制的帧已被删除，无法粘贴。';

  @override
  String get timelineCopiedSnackbar => '已复制，可使用粘贴按钮进行粘贴。';

  @override
  String get timelineCutSnackbar => '已剪切，可使用粘贴按钮进行粘贴。';

  @override
  String get timelineSceneClipboardGone => '复制的场景已被删除，无法粘贴。';

  @override
  String get timelineTrackRowRenameTitle => '重命名行';

  @override
  String get timelineTrackRowReorderTooltip => '拖动以将此行上下交换';

  @override
  String get timelineClipRowOverlapRefused => '未更改所在行：片段会与该行的另一个片段重叠。';

  @override
  String get timelineCameraTrackLabel => '相机';

  @override
  String timelineTrackRowName(String kind, int number) {
    return '$kind$number';
  }

  @override
  String get timelineEndCardDefaultLogoLabel => 'NIARIM标志';

  @override
  String get timelineEndCardHiddenLabel => '隐藏';

  @override
  String get timelineEndCardTrackLabel => '片尾标记轨道';

  @override
  String get timelineMarkerTrackLabel => '时间戳';

  @override
  String timelineMarkerAddDialogTitle(int n) {
    return '在F$n添加时间戳';
  }

  @override
  String timelineMarkerEditDialogTitle(int n) {
    return '时间戳：F$n';
  }

  @override
  String get timelineMarkerCommentHint => '备注（例：这里对口型“啊”）';

  @override
  String timelineAddClipDialogTitle(String trackName) {
    return '添加$trackName片段';
  }

  @override
  String get timelineAddMaterialFailedSnackbar => '无法添加素材。请检查文件后重试。';

  @override
  String get timelineClipLabelFieldLabel => '标签';

  @override
  String get timelineClipStartLabel => '开始：';

  @override
  String get timelineClipLengthLabel => '长度：';

  @override
  String get timelineAutofillNote2 => '※ 若不存在自动上色图层，无论选择哪一项都将从头判定区域进行自动上色。';

  @override
  String get timelineAutofillTargetLabel => '执行对象';

  @override
  String get timelineAutofillScopeCurrentFrame => '仅当前帧';

  @override
  String get timelineAutofillScopeCurrentScene => '以场景为单位（当前场景的全部帧）';

  @override
  String get timelineAutofillScopeAllScenes => '全部帧（整个项目）';

  @override
  String get timelineAutofillScopeFrameRange => '指定帧范围（当前场景）';

  @override
  String timelineAutofillRangeHint(int count) {
    return '帧编号与时间轴上显示的相同（1到$count）。会按作品记住上次指定的范围。';
  }

  @override
  String get timelineAutofillProgressTitle => '正在执行自动上色';

  @override
  String timelineAutofillProgressSubtitle(int count) {
    return '$count帧';
  }

  @override
  String timelineAutofillCompleteSnackbar(int count) {
    return '自动上色已完成（处理了$count项）';
  }

  @override
  String get smartAutofillMethodTraditionalTitle => '传统自动上色';

  @override
  String get smartAutofillMethodTraditionalHint => '填充每个部件线稿图层中圈出的区域';

  @override
  String get smartAutofillMethodTitle => '一次分开涂全部部件';

  @override
  String get smartAutofillMethodHint =>
      '直接用平时画的线稿区分头发、皮肤、衣服等上色，无需为每个部件单独分开并闭合线条';

  @override
  String get smartAutofillDialogTitle => '一次分开涂全部部件';

  @override
  String get smartAutofillDialogNote =>
      '选择部件，在其内部短短描一笔。全部线稿合起来作为边界；被发束或褶皱线分开的区域仍算同一部件。只有没有画边界线的地方才用“看不见的边界”隔开（不会出现在成品中）。';

  @override
  String get smartAutofillPresetLabel => '自动上色设置';

  @override
  String get smartAutofillBackground => '背景';

  @override
  String get smartAutofillDivider => '看不见的边界';

  @override
  String get smartAutofillEraser => '擦除';

  @override
  String get smartAutofillUndoStroke => '撤销一笔';

  @override
  String get smartAutofillClearStrokes => '全部清除';

  @override
  String get smartAutofillReferenceLayers => '用作边界的图层';

  @override
  String get smartAutofillReferenceNote =>
      '所有自动填色线稿图层（包括隐藏的）都会合起来作为边界。只有在没有自动填色线稿时，才会使用显示中的普通图层。';

  @override
  String get smartAutofillReviewLegend => '斜线区域不太确定，请检查';

  @override
  String get smartAutofillNeedSeed => '请至少在想涂的一个部件内部描一笔';

  @override
  String get smartAutofillRunButton => '按这些标记上色';

  @override
  String get smartAutofillProgressTitle => '正在一次分开涂全部部件';

  @override
  String smartAutofillCompleteSnackbar(int count) {
    return '一次分开涂全部部件已完成（$count帧）';
  }

  @override
  String smartAutofillReviewSnackbar(int count) {
    return '有$count帧需要检查。补上标记后从其中一帧重新运行即可修正';
  }

  @override
  String smartAutofillSkippedSnackbar(int count) {
    return '没有标记帧的场景中有$count帧未能上色';
  }

  @override
  String get timelineEffectTypeFade => '淡入淡出';

  @override
  String get timelineEffectTypeGaussianBlur => '高斯模糊';

  @override
  String get timelineEffectTypeLensBlur => '镜头模糊';

  @override
  String get timelineEffectTypeMosaic => '马赛克';

  @override
  String get timelineEffectTypeChromaticAberration => '色差';

  @override
  String get timelineEffectTypeNoise => '噪点';

  @override
  String get timelineEffectTypeSepia => '怀旧棕褐';

  @override
  String get timelineEffectTypeAnimeStyle => '动漫风';

  @override
  String get timelineEffectTypeRetroAnime => '复古动漫';

  @override
  String get timelineEffectTypeCrt => '老电视';

  @override
  String get timelineEffectTypeAnimatedNoise => '动态噪点';

  @override
  String get timelineEffectTypeRain => '下雨';

  @override
  String get timelineEffectFilterEmptyState => '没有滤镜\n请点击＋添加按钮进行添加';

  @override
  String get timelineRangeStartLabel => '开始';

  @override
  String get timelineRangeEndLabel => '结束';

  @override
  String get timelineEffectSizeLabel => '大小';

  @override
  String get timelineEffectStrengthLabel => '强度';

  @override
  String get timelineEffectFadeLengthLabel => '淡入淡出时长';

  @override
  String get timelineEffectAmountLabel => '数量';

  @override
  String get timelineEffectGrainSizeLabel => '颗粒大小';

  @override
  String get timelineEffectRainIntensityLabel => '降雨强度';

  @override
  String get timelineEffectRainSpeedLabel => '速度';

  @override
  String get timelineEffectRainSizeLabel => '雨滴大小';

  @override
  String get timelineEffectWindAngleLabel => '风向角度';

  @override
  String get timelineEffectTypeFog => '雾';

  @override
  String get timelineEffectTypeSnow => '雪·花瓣';

  @override
  String get timelineEffectTypeSparkle => '光点';

  @override
  String get timelineEffectTypeHeatHaze => '热浪';

  @override
  String get timelineEffectNoiseKindFilmGrain => '胶片颗粒';

  @override
  String get timelineEffectNoiseKindStatic => '电视雪花';

  @override
  String get timelineEffectNoiseKindColor => '彩色噪点';

  @override
  String get timelineEffectNoiseKindOldFilm => '老电影';

  @override
  String get timelineEffectNoiseKindGlitch => '故障风';

  @override
  String get timelineEffectNoiseHintFilmGrain => '像胶片一样的细小颗粒，每一帧都会变化。';

  @override
  String get timelineEffectNoiseHintStatic =>
      '像没有信号的电视一样，黑白雪花覆盖在画面上，同时一条明亮的光带缓缓向下移动。';

  @override
  String get timelineEffectNoiseHintColor => '红、绿、蓝三色颗粒，每一帧都会变化。';

  @override
  String get timelineEffectNoiseHintOldFilm => '像老电影一样出现灰尘、毛发和竖直划痕，亮度会轻微闪动。';

  @override
  String get timelineEffectNoiseHintGlitch =>
      '画面中的横条向两侧错开、颜色分离，就像信号出了故障。有些帧保持平静。';

  @override
  String get timelineEffectFogDensityLabel => '浓度';

  @override
  String get timelineEffectFogSizeLabel => '雾的大小';

  @override
  String get timelineEffectFlowDirectionLabel => '流动方向';

  @override
  String get timelineEffectFogGroundLabel => '向下聚集';

  @override
  String get timelineEffectFogHint => '雾一边变化形状，一边在画面上缓缓流动。调高“向下聚集”，雾会聚到画面下方。';

  @override
  String get timelineEffectFallingSnow => '雪';

  @override
  String get timelineEffectFallingPetals => '花瓣';

  @override
  String get timelineEffectFallingConfetti => '彩纸';

  @override
  String get timelineEffectFallingAmountLabel => '飘落数量';

  @override
  String get timelineEffectSnowHint => '雪、花瓣或彩纸带着纵深感飘落：越近的越大、落得越快。彩纸的颜色会自动决定。';

  @override
  String get timelineEffectTwinkleLabel => '闪烁';

  @override
  String get timelineEffectSparkleHint => '光点一边缓缓上升一边闪烁，可用于表现萤火虫、魔法或光中飞舞的尘埃。';

  @override
  String get timelineEffectHazeFinenessLabel => '波纹细密度';

  @override
  String get timelineEffectHazeRangeLabel => '从下往上的高度';

  @override
  String get timelineEffectHeatHazeHint =>
      '画面像隔着热空气看到的一样摇曳。调低“从下往上的高度”，只有画面下方会摇曳。也可用于表现水中的晃动。';

  @override
  String get timelineEffectTypeCustomScatter => '自定义散布';

  @override
  String get timelineEffectScatterHint =>
      '选择喜欢的图片，用喜欢的动作散布。未选择图片时散布星星。密度设为1时只有一个。';

  @override
  String get timelineEffectScatterDensity => '密度（数量）';

  @override
  String get timelineEffectScatterRandomness => '动作随机度';

  @override
  String get timelineEffectScatterTwinkle => '明灭';

  @override
  String get timelineEffectScatterTwinkleSpeed => '明灭速度';

  @override
  String get timelineEffectScatterSway => '摇摆';

  @override
  String get timelineEffectScatterSizeVariation => '大小差异';

  @override
  String get timelineEffectScatterRotation => '旋转';

  @override
  String get timelineEffectScatterRotationSpeed => '旋转速度';

  @override
  String get timelineEffectScatterOpacity => '不透明度';

  @override
  String get timelineEffectScatterAreaWidth => '出现范围宽度';

  @override
  String get timelineEffectScatterAreaHeight => '出现范围高度';

  @override
  String get timelineEffectScatterAreaCenterX => '出现范围中心（横）';

  @override
  String get timelineEffectScatterAreaCenterY => '出现范围中心（纵）';

  @override
  String get timelineEffectScatterLifetime => '寿命（帧，0为无限）';

  @override
  String get timelineEffectScatterGravity => '重力';

  @override
  String get timelineEffectScatterWind => '风';

  @override
  String get timelineEffectScatterHueShift => '颜色变化';

  @override
  String get timelineEffectScatterColorVariation => '颜色差异';

  @override
  String get timelineEffectScatterFlip => '混入左右翻转';

  @override
  String get timelineEffectScatterBlendAdd => '像光一样叠加';

  @override
  String get timelineEffectScatterChooseImage => '选择图片';

  @override
  String get timelineEffectScatterClearImage => '恢复星星';

  @override
  String get timelineEffectScatterReshuffle => '重新排列';

  @override
  String get timelineEffectScatterImportCard => '载入分享卡';

  @override
  String get timelineEffectScatterNoPreset => '没有保存的设置';

  @override
  String get timelineEffectScatterMove => '移动';

  @override
  String get timelineEffectScatterSavePromptTitle => '要保存这个自定义内容吗？';

  @override
  String get timelineEffectScatterSavePromptHint => '起个名字后会加入演出滤镜列表，下次可以直接选用。';

  @override
  String get timelineEffectScatterSaveAndApply => '保存并应用';

  @override
  String get timelineColorLabel => '颜色';

  @override
  String get timelineColorBlack => '黑';

  @override
  String get timelineColorWhite => '白';

  @override
  String get timelineColorCustom => '自定义';

  @override
  String get timelineFadeColorDialogTitle => '淡入淡出颜色';

  @override
  String get timelineAddFilterDialogTitle => '添加滤镜';

  @override
  String get timelineClipVolumeLabel => '音量';

  @override
  String get timelineClipFadeInLabel => '淡入';

  @override
  String get timelineClipFadeOutLabel => '淡出';

  @override
  String get timelineClipUseStartLabel => '使用起始帧';

  @override
  String get timelineClipUseEndLabel => '使用结束帧';

  @override
  String get timelineClipSpeedLabel => '速度';

  @override
  String get timelineClipSpeedInvalid => '请输入 0.01 到 100 之间的数';

  @override
  String get timelineClipSpeedOverlap => '未更改：使用此速度会与同一行的其他片段重叠。';

  @override
  String get timelineClipSpeedPastSceneEnd => '未更改：使用此速度会超出场景的结尾。请先延长场景。';

  @override
  String get timelineClipSpeedKeyframeClash => '无法使用此速度：两个关键帧会落在同一帧上。';

  @override
  String timelineClipSpeedEndPreview(int before, int after) {
    return '结束帧：F$before → F$after';
  }

  @override
  String get timelineClipSpeedSoundNote =>
      '速度越快，声音越不清楚（预览和导出的声音相同）。如果不需要声音，可以静音。';

  @override
  String get timelineClipSpeedMute => '静音';

  @override
  String get timelinePlaybackSkipNotice => '播放跟不上，正在跳过部分帧（导出时包含所有帧）。';

  @override
  String timelinePreviewOutputFps(int output, int work) {
    return '正在以导出的 $output fps 播放（作品为 $work fps）';
  }

  @override
  String timelinePreviewWorkFps(int fps) {
    return '恢复为作品的 $fps fps';
  }

  @override
  String get timelineCameraFrameAlreadyHasKeyframe => '此帧已有相机关键帧。';

  @override
  String timelineCameraKfTitle(int n) {
    return '相机关键帧：F$n';
  }

  @override
  String get timelineCameraMoveXLabel => 'X 移动';

  @override
  String get timelineCameraMoveYLabel => 'Y 移动';

  @override
  String get timelineCameraZoomLabel => '缩放';

  @override
  String get timelineCameraRotationLabel => '旋转';

  @override
  String get layerPanelKeyframeLabel => '动画（关键帧）';

  @override
  String layerKeyframeSheetTitle(String name) {
    return '$name 的关键帧';
  }

  @override
  String get layerKeyframeSheetDesc =>
      '按帧设置该图层的位置、缩放、旋转，关键帧之间会自动插值。图层本身的画面内容不会改变。';

  @override
  String layerKeyframeAddAtCurrentFrame(int n) {
    return '在当前帧（F$n）添加';
  }

  @override
  String layerKeyframeOverwriteConfirmBody(int n) {
    return 'F$n已有关键帧。覆盖后，位置、缩放、旋转和缓动将替换为新内容。';
  }

  @override
  String get layerKeyframeOverwriteAction => '覆盖';

  @override
  String layerKeyframeDeleteConfirmBody(int n) {
    return '要删除F$n的关键帧吗？可以通过下方的“撤销”恢复。';
  }

  @override
  String layerKeyframeDeletedNotice(int n) {
    return '已删除F$n的关键帧';
  }

  @override
  String get layerKeyframeEmpty => '还没有关键帧，请用上方按钮添加。';

  @override
  String get layerKeyframeScaleShort => '缩放';

  @override
  String get layerKeyframeRotationShort => '旋转';

  @override
  String layerKeyframeEditTitle(int n) {
    return '关键帧：F$n';
  }

  @override
  String get layerKeyframeFrameLabel => '帧';

  @override
  String get layerKeyframeScaleLabel => '缩放';

  @override
  String get layerKeyframeRotationLabel => '旋转';

  @override
  String get layerKeyframeOpacityLabel => '不透明度';

  @override
  String get layerKeyframeScaleXLabel => '横向缩放';

  @override
  String get layerKeyframeScaleYLabel => '纵向缩放';

  @override
  String get layerKeyframeAnchorXLabel => '锚点 X';

  @override
  String get layerKeyframeAnchorYLabel => '锚点 Y';

  @override
  String get layerKeyframePositionXLabel => '位置 X';

  @override
  String get layerKeyframePositionYLabel => '位置 Y';

  @override
  String get layerKeyframeRotationXLabel => '旋转 X';

  @override
  String get layerKeyframeRotationYLabel => '旋转 Y';

  @override
  String get layerKeyframeSkewXLabel => '倾斜 X';

  @override
  String get layerKeyframeSkewYLabel => '倾斜 Y';

  @override
  String layerTransformWholeHint(String menu) {
    return '整个图层使用相同的大小和角度。要让它动起来，请在时间轴模式的“$menu”中设置。';
  }

  @override
  String get layerKeyframeEasingLabel => '过渡到下一关键帧的方式';

  @override
  String get layerKeyframeEasingLinear => '匀速';

  @override
  String get layerKeyframeEasingEaseIn => '缓入（开始慢）';

  @override
  String get layerKeyframeEasingEaseOut => '缓出（结束慢）';

  @override
  String get layerKeyframeEasingEaseInOut => '缓入缓出';

  @override
  String get layerKeyframeEasingBounceOut => '弹跳';

  @override
  String get layerKeyframeEasingHold => '保持';

  @override
  String get layerKeyframeEasingEaseOutBack => '超出后返回';

  @override
  String get layerKeyframeEasingEaseInBack => '先退后进';

  @override
  String get keyframeGraphEditor => '图表';

  @override
  String get keyframeMotionPath => '运动路径';

  @override
  String get keyframeCopyKeys => '复制';

  @override
  String get keyframePasteKeys => '粘贴';

  @override
  String get keyframeReverseKeys => '反转';

  @override
  String get keyframeLoopKeys => '循环';

  @override
  String get keyframePingPong => '往返';

  @override
  String get keyframeValueGraph => '数值';

  @override
  String get keyframeSpeedGraph => '速度';

  @override
  String get keyframeGraphHint => '拖动点改数值，拖动手柄改曲线';

  @override
  String get layerPanelMenuNullLayer => '空对象图层（仅控制）';

  @override
  String layerPanelDefaultNullName(int n) {
    return '空对象$n';
  }

  @override
  String get keyframePropertiesLabel => '此关键帧控制的内容';

  @override
  String get keyframePropertyPosition => '位置';

  @override
  String get keyframePropertyAnchor => '中心';

  @override
  String get keyframePropertySkew => '倾斜';

  @override
  String get filterKeyframeLabel => '数值关键帧';

  @override
  String filterKeyframeAddAtFrame(int n) {
    return '在当前帧（F$n）记录数值';
  }

  @override
  String get filterKeyframeHint => '记录之间的数值会自动连接。在已记录的帧上调整滑块会更新该记录。';

  @override
  String get keyframePathHint => '拖动点移动位置';

  @override
  String get layerParentLabel => '父图层';

  @override
  String get layerParentNone => '无';

  @override
  String get boneSheetTitle => '骨骼';

  @override
  String get boneAddJoint => '添加关节';

  @override
  String get boneDeleteJoint => '删除关节';

  @override
  String get boneAssignLayer => '要移动的图层';

  @override
  String get boneNoLayer => '无（控制用）';

  @override
  String get bonePoseKey => '在此帧添加姿势关键帧';

  @override
  String get boneAngleLabel => '关节角度';

  @override
  String get boneIkLabel => 'IK（拖动末端）';

  @override
  String get boneMeshLabel => '网格变形';

  @override
  String get boneStiffnessLabel => '硬度';

  @override
  String get boneHint => '拖动关节放置。新关节成为所选关节的子级';

  @override
  String get boneLengthLabel => '长度';

  @override
  String get layerPanelGroupTooltip => '分组';

  @override
  String get layerPanelShowSelectedTooltip => '显示所有选中的图层';

  @override
  String get layerPanelHideSelectedTooltip => '隐藏所有选中的图层';

  @override
  String get layerPanelGroupDefaultName => '新建分组';

  @override
  String layerPanelGroupMembershipLabel(String name) {
    return '分组：$name';
  }

  @override
  String get layerPanelGroupLeaveAction => '解除';

  @override
  String frameStripHoldDialogTitle(int n) {
    return 'F$n 保持格数';
  }

  @override
  String get frameStripHoldMenuItem => '保持格数';

  @override
  String get frameStripHoldShiftTitle => '后移后面的帧';

  @override
  String get frameStripHoldShiftSubtitle => '增加时将后面的帧向后移，减少时向前移。作品的长度会改变。';

  @override
  String get frameStripHoldOverwriteTitle => '覆盖后面的帧';

  @override
  String get frameStripHoldOverwriteSubtitle =>
      '增加时用这张画替换后面的帧。作品的长度不变。减少的部分会变成空白帧。';

  @override
  String frameStripHeldCellLabel(int n) {
    return '保持F$n画面的格';
  }

  @override
  String get frameStripTimelineModeLabel => '时间轴';

  @override
  String get frameStripBulkAddTitle => '批量添加帧';

  @override
  String get frameStripBulkAddHint => '长按可批量添加';

  @override
  String get frameStripBulkAddUnit => '张';

  @override
  String get progressDialogAdLoading => '广告加载中…';

  @override
  String get adMockPlaceholderLabel => '广告横幅（用于位置试验的模型）';

  @override
  String get adMediumRectangleMockPlaceholderLabel => '中矩形广告（300×250 位置测试模型）';

  @override
  String get houseAdPremiumTitle => 'NIARIM高级版';

  @override
  String get houseAdPremiumSubtitle => '每月¥550起';

  @override
  String get houseAdPremiumCta => '查看特典';

  @override
  String get houseAdPremiumFeatures =>
      '无广告 · 片尾标志开关 · 色调曲线 · 最长2小时 · 水印 · 自动操作';

  @override
  String get houseAdYoutubeTitle => 'MIRANIMA官方YouTube';

  @override
  String get houseAdYoutubeSubtitle => '@MIRANIMA_App｜作例与官方PV';

  @override
  String get houseAdYoutubeCta => '观看视频';

  @override
  String get houseAdXTitle => 'MIRANIMA官方X';

  @override
  String get houseAdXSubtitle => '最新信息与通知';

  @override
  String get houseAdXCta => '查看最新信息';

  @override
  String get houseAdTiktokTitle => 'MIRANIMA官方TikTok';

  @override
  String get houseAdTiktokSubtitle => '短作例视频';

  @override
  String get houseAdTiktokCta => '查看作品';

  @override
  String get houseAdInstagramTitle => 'MIRANIMA官方Instagram';

  @override
  String get houseAdInstagramSubtitle => '作品与制作过程';

  @override
  String get houseAdInstagramCta => '查看作品';

  @override
  String get houseAdNiarimHpTitle => 'NIARIM官方网站';

  @override
  String get houseAdNiarimHpSubtitle => 'niarim.miranima-studio.com｜功能介绍';

  @override
  String get houseAdHpCta => '前往官方网站';

  @override
  String get houseAdMiranimaHpTitle => 'MIRANIMA官方网站';

  @override
  String get houseAdMiranimaHpSubtitle => 'miranima-studio.com｜关于开发方';

  @override
  String get progressDialogTipLabel => '提示';

  @override
  String get progressDialogPreviousTip => '上一条提示';

  @override
  String get progressDialogNextTip => '下一条提示';

  @override
  String get legalLastUpdated => '最后更新日期：2026年12月17日';

  @override
  String get legalConsentTitle => '使用条款和隐私政策';

  @override
  String get legalConsentBody =>
      '在购买Premium、使用Google账号登录或在作品广场发布作品之前，请同意使用条款和隐私政策。所同意的版本及日期时间将记录在此设备上。';

  @override
  String get legalConsentReadTerms => '阅读使用条款';

  @override
  String get legalConsentReadPrivacy => '阅读隐私政策';

  @override
  String get legalConsentAgree => '同意并继续';

  @override
  String get premiumAutoRenewNote =>
      '月度方案和年度方案在取消之前会自动续订。可随时在Google Play的“付款和订阅”中取消。';

  @override
  String get licenseTermsArt1Title => '第1条（适用）';

  @override
  String get licenseTermsArt1Body =>
      '本使用条款（以下称“本条款”）规定了本应用“NIARIM”（以下称“本应用”）的使用条件。用户须在同意本条款的前提下使用本应用。使用本应用即视为已同意本条款。此外，在购买Premium功能、使用Google账号登录以及在作品广场发布作品之前，本应用会确认用户同意本条款和隐私政策，并在设备上记录所同意的版本及日期时间。';

  @override
  String get licenseTermsArt2Title => '第2条（使用资格、适用环境）';

  @override
  String get licenseTermsArt2Body =>
      '1. 有关支持的操作系统及推荐运行环境的详细信息，请以各分发商店及本应用内的显示内容为准。\n2. 本应用力求在各种性能的设备上都能流畅使用，但根据设备性能、操作系统版本、剩余存储空间、设置等使用环境的不同，部分功能可能受到限制或无法正常运作。\n3. 未成年人在使用登录、投稿、使用付费功能等涉及提供个人信息的功能时，应事先取得法定代理人的同意。\n4. 本应用提供Android版（Google Play）和Windows版（Microsoft Store）。是否展示广告、推送通知以及购买与取消的方法等可用功能及处理方式可能因平台而异，详情见本条款和隐私政策的各条规定。';

  @override
  String get licenseTermsArt3Title => '第3条（禁止事项）';

  @override
  String get licenseTermsArt3Body =>
      '用户在使用本应用时，不得实施以下行为：\n• 违反法令或公序良俗的行为\n• 侵害本应用、开发者或第三方的著作权、商标权等知识产权、肖像权、隐私权或其他权利或利益的行为\n• 以反编译、反汇编、逆向工程或其他解析为目的的行为（法令允许的情况除外）\n• 对本应用进行未经授权的改造、复制或再分发\n• 对本应用或其提供基础设施进行未经授权的访问、施加过度负荷等妨碍其正常提供的行为\n• 其他开发者基于合理理由判断为不当的行为\n\n在向作品广场投稿、添加标签、举报或以其他方式使用社区功能时，用户不得发布以下内容或实施以下行为：\n• 构成儿童性剥削或性虐待的内容，或以性方式描绘、引诱儿童的内容、引诱未成年人进行性接触、见面或提供个人信息，以及将儿童描绘为性对象的生成式AI内容\n• 露骨的性内容\n• 构成歧视、仇恨、威胁、骚扰、欺凌或诽谤的内容或行为\n• 侵害他人隐私的内容或行为，例如未经本人同意公开其地址、联系方式、标识符或其他个人信息\n• 过度暴力的内容\n• 鼓励或引诱自伤、自杀、危险行为或其他违法、有害行为的内容或行为\n• 构成垃圾信息、诈骗、冒充他人，或与作品内容无关的宣传、招揽的内容或行为\n对于符合或可能符合上述情形的投稿、标签等，开发者可依据第12条第5款采取隐藏、删除、停止发布等必要措施。';

  @override
  String get licenseTermsArt4Title => '第4条（创作内容的权利）';

  @override
  String get licenseTermsArt4Body =>
      '1. 用户使用本应用制作的插画、动画等内容（包括项目数据、导出的图片、视频等，以下称“创作内容”）所涉及的著作权及其他权利，在法令允许的范围内，归属于对该内容享有权利的用户或第三方。\n2. 本应用未提供将创作内容发送、收集或同步至开发者服务器的功能。项目数据原则上仅保存在用户设备内。（即使向作品广场投稿，视频文件本身也是通过用户自己的Google账号发送至YouTube，不会发送至开发者的服务器。开发者服务器管理的，是用于识别和展示已发布作品的信息（YouTube 视频 ID、标题、统计信息、举报信息等）以及 NIARIM User ID。详情请参见第12条。）\n3. 无论使用免费版还是Premium版制作，开发者均不会以本应用的使用费用或版本为由限制创作内容的商业使用（免费版与Premium版的区别仅限于片尾标记显示、导出时长上限等功能方面）。\n4. 尽管有前项规定，用户添加至本应用中的字体、图片、素材等由第三方享有权利的内容，仍需遵守第5条规定的各自使用条件。';

  @override
  String get licenseTermsArt5Title => '第5条（内置字体、追加素材相关规定）';

  @override
  String get licenseTermsArt5Body =>
      '1. 本应用内置的字体及其他素材，均依照本页面“关于所用字体”中所记载的各许可条款进行使用。\n2. 关于用户自行添加注册或读取至本应用中的字体、图片、网点、图章等素材的权利关系，应由用户自行负责，在取得必要权利或许可的前提下合法使用。\n3. 因用户使用第三方素材而与第三方产生纠纷的，损害赔偿依照第10条处理。';

  @override
  String get licenseTermsArt6Title => '第6条（Premium功能、付费）';

  @override
  String get licenseTermsArt6Body =>
      '1. 本应用除可免费使用的功能外，还提供通过应用内购买（月度方案、年度方案及其他Premium方案）方可使用的Premium功能。\n2. Premium功能的价格、提供内容、购买方式及其他条件，以购买时本应用内或分发商店的显示内容为准。（例：月费550日元（含税）、年费5,500日元（含税）。以购买确认界面的显示为准。）\n3. 月度方案和年度方案为订阅。除非用户取消，订阅将在每个期间结束时按相同期间自动续订，并通过分发商店收取续订时的价格。\n4. 订阅应在购买的平台上取消。在Google Play购买的，可随时在Google Play应用的“付款和订阅”中的“订阅”里取消。在Microsoft Store购买的，可随时通过Microsoft账号的“服务和订阅”（https://account.microsoft.com/services）取消。无论哪种情况，取消后将不再续订，用户可继续使用Premium功能，直至已付费期间结束。删除（卸载）本应用并不会取消订阅。解约期限为下次续订日期时间之前。购买完成后立即生效。Premium功能与同一NIARIM账号绑定，而非与购买平台绑定，可在Android版和Windows版中共通使用。购买、取消、退款或到期的反映，视平台和确认时机，可能需要最长7天。\n5. 购买后的取消、退款及其他与结算相关的事项，适用购买平台（在Google Play购买的适用Google Play，在Microsoft Store购买的适用Microsoft Store）的规定及法令。确认退款或到期后，Premium功能将在下次确认时停止，在其他平台上可能保留至反映为止，最长7天。\n6. 开发者可能基于法令修订、技术上的必要性、本应用的改进等合理事由变更Premium功能的内容。进行重大变更时，将在合理可行的范围内，通过本应用内或其他适当方式事先告知。\n7. 欧泊是通过登录奖励、任务、观看指定广告及开发者规定的其他方法免费发放的权益兑换积分。欧泊不可购买，不属于货币、金钱债权或预付式支付手段，不能兑换现金、退款或与现金等交换。即使显示参考汇率，也不保证其现金价值。\n8. 欧泊仅可在获发账号中使用，不得转让、出借、买卖或设定担保。在删除账号、解除关联、终止服务，或不正当取得、误发的情况下，欧泊可能失效、被取消或被扣减。\n9. 兑换所需的欧泊数量以及权益的内容与期限，以兑换界面的显示为准。兑换完成后，除法令要求或因可归责于开发者的事由外，不予取消或返还。\n10. 变更发放条件或兑换条件时，开发者将事先公告，并明示已持有欧泊的处理方式。\n有关日本特定商业交易法的标示，请参阅官方网站的“特定商业交易法相关标示”页面。';

  @override
  String get licenseTermsArt7Title => '第7条（广告展示）';

  @override
  String get licenseTermsArt7Body =>
      '1. 免费版中，在展示广告的环境（如Android版）下，可能通过第三方广告投放服务展示广告。Windows版目前不展示广告。\n2. 广告投放商对信息的获取、使用及其他处理，适用各广告投放商各自的隐私政策。\n3. 将来如在Windows版等目前不展示广告的环境中添加广告，将在添加之前更新隐私政策等文件，并通过本应用内或其他适当方式告知。';

  @override
  String get licenseTermsArt8Title => '第8条（信息处理）';

  @override
  String get licenseTermsArt8Body =>
      '1. 本应用未提供将用户制作的插画、动画等内容及项目数据发送或收集至开发者服务器的功能。这些数据原则上仅保存在用户设备内；由于开发者自身不具备保存此类内容的功能，因此开发者一方不存在所谓的保存期限概念。\n2. 本应用内置的第三方服务（广告投放、应用内购买等）所获取的信息及其他用户信息的处理，依照另行制定的《隐私政策》办理。\n3. 卸载本应用后，保存在设备内的数据（项目、设置、已添加的字体等）将被删除。';

  @override
  String get licenseTermsArt9Title => '第9条（提供的中止、变更、终止）';

  @override
  String get licenseTermsArt9Body =>
      '1. 开发者在对本应用进行维护、更新、修正时，或提供基础设施发生故障时，或存在其他不可避免的情形时，可能暂时中止本应用全部或部分功能的提供。\n2. 开发者可根据需要变更本应用的内容，或终止本应用的提供。\n3. 前两项情形，除紧急情况外，开发者将尽可能在本应用内或以其他适当方式事先公告。\n4. 因本条所述变更、中止、终止而给用户造成的损害，其赔偿依照第10条处理。';

  @override
  String get licenseTermsArt10Title => '第10条（免责事项）';

  @override
  String get licenseTermsArt10Body =>
      '1. 开发者不保证本应用不存在事实上或法律上的瑕疵（包括安全性、可靠性、准确性、完整性、对特定目的的适用性、无错误或故障等）。\n2. 用户应自行负责使用本应用。由于设备故障、误操作、操作系统更新等原因，数据可能会丢失，因此建议用户利用导出、分享等功能对制作中的数据进行定期备份。\n3. 因开发者的故意或重大过失给用户造成损害的，开发者赔偿该损害。\n4. 因开发者的轻微过失（指重大过失以外的过失）给用户造成损害的，开发者仅赔偿用户实际遭受的直接且通常的损害。';

  @override
  String get licenseTermsArt11Title => '第11条（本条款的变更）';

  @override
  String get licenseTermsArt11Body =>
      '1. 因法令修订、本应用内容变更或其他开发者认为必要的情形，开发者可能变更本条款。\n2. 变更本条款时，开发者将事先通过本应用内或其他适当方式，公告变更内容及生效日期。\n3. 变更后的本条款，在法令允许的范围内，自前项所述生效日期起适用。\n4. 本条款的变更，仅在变更符合用户一般利益，或不违背合同目的且根据变更的必要性、变更后内容的相当性及其他与变更相关的情况判断为合理时进行（日本民法第548条之4）。\n5. 变更内容及生效日期将在生效日期之前通过本应用内或其他适当方式告知。在已付费的Premium期间内对用户不利的变更，将自该期间结束后适用，或提供解约机会。';

  @override
  String get licenseTermsArt12Title => '第12条（作品广场：社区发布功能）';

  @override
  String get licenseTermsArt12Body =>
      '1. 本应用以可选功能的形式提供以下功能：用户可通过自己的Google账号，将自己制作的动画作品发布至YouTube，并在“作品广场”上公开、浏览（以下称“本社区功能”）。即使不使用本社区功能，用户也可以浏览和制作作品。\n2. 已发布的视频文件本身保存在YouTube上，不会保存在开发者的服务器上。另一方面，用于识别、显示已发布作品所需的信息（YouTube视频ID、标题、统计信息、举报信息等），以及用户使用发布、举报、屏蔽功能时颁发的NIARIM User ID（与Google账号不同、由本应用内部颁发的识别码），由开发者的服务器管理。\n3. 本社区功能中的作品发布、举报以及屏蔽其他用户，均需通过Google账号登录。\n4. 可发布的作品数量设有每日上限（免费会员与Premium会员的上限不同）。该上限可能因运营原因而变更。\n5. 若用户认为其他用户发布的作品违反法令或公序良俗，或可能符合第3条各项所述情形，可通过本应用内的举报功能向开发者举报。开发者在确认举报内容后，可基于合理理由，对相关作品采取从列表中隐藏等必要措施。禁止进行虚假举报或滥用举报功能。收到多次举报的作品或可能存在重大违规的作品，可能会在确认完成前被暂时隐藏。对于反复发布违反本条款内容的用户，开发者可能停止其在作品广场的发布。对上述措施的异议，可通过联系表单或电子邮件（support@miranima-studio.com）提出。\n6. 即使用户将发布内容设为非公开，或解除本应用与Google账号的关联，对应的YouTube视频也不会被删除。删除YouTube上的视频等操作，由用户在YouTube上自行进行。此外，若视频在YouTube一方被设为非公开或被删除，该作品也将不再在作品广场上显示。\n7. 使用本社区功能时，除本条款外，还需遵守YouTube的服务条款及社区准则。\n8. 用户可以关注其他用户，并可收藏或推荐其他用户的作品。仅本人可查看关注的用户列表、粉丝列表和已收藏的作品列表。其他用户只能看到关注数和粉丝数。关注、收藏或推荐时，系统不会向对方发送有关该操作的单独通知。\n9. 作品上的标签也可由发布者以外的用户添加或删除。发布者可锁定自己作品的标签，以禁止其他用户编辑。用户不得添加诽谤他人的标签、与作品内容无关的标签或其他不当标签。开发者可能删除不当标签。\n10. 开发者会在本应用的通知列表中显示关于用户本人作品的发布、公开和任务达成等通知。在支持推送通知的环境（如Android版）中，如果设备已允许通知，本应用可能发送推送通知，用户可以在本应用或设备的设置中关闭。Windows版不发送推送通知。\n11. 用户不得将本社区功能用于骚扰其他用户、宣传、招揽或其他偏离其本来目的（作品的公开与浏览）的目的。 隐藏（静音）只影响用户自己的显示。屏蔽后，双方登录作品广场时都不会看到对方的投稿。这两项操作都不会通知对方。\n12. 投稿内容的权利归投稿者或正当权利人所有，不发生转让。投稿即视为投稿者许可开发者在作品广场运营所需的范围内（展示、搜索、排行、推荐、生成缩略图、缓存、举报处理、内容审核、法令应对，以及为适应展示形式而调整尺寸等技术性修改）免费、非独占地使用。以宣传为目的的使用，原则上应事先取得同意。投稿者亦许可其他用户浏览、收藏、推荐及创建分享链接，但不包括复制、再投稿或销售。投稿者声明并保证其拥有投稿所需的权利与许可。投稿设为非公开或停止刊载时，许可向将来终止（为法令、举报或故障应对而保留的除外）。\n13. 将生成式AI生成的影像、图片、声音、音乐、素材等用作主要表现要素时，必须按规定的方法申报，不得虚假申报。对于申报错误，开发者可采取更正、追加标示、排除排行、隐藏等措施；对于故意或反复违反，可采取停止投稿等措施。申报以投稿者本人的申报为准，禁止无依据地断定他人作品为生成式AI作品的标签等。模仿他人的声音、面孔等，使人误认为本人或官方的投稿亦予禁止。\n14. 禁止冒充（冒充他人、官方或开发者的代理人）、使用他人账号、转让或出借账号、通过机器人、多账号、购买等不正当操纵排行、推荐或统计，以及未经许可大量获取作品广场数据。\n15. 权利侵害等申诉可通过联系表单或support@miranima-studio.com受理。开发者可能要求提供对象作品、权利内容、侵害位置、申诉人联系方式等。经确认后，开发者将采取隐藏、删除标签、停止投稿等措施，并努力原则上在7日内向申诉人通知结果或不采取措施的理由。投稿者可对措施提出异议。此类措施仅涉及作品广场上的展示等，并非删除YouTube本体上的视频。禁止以虚假申诉滥用本程序。\n16. 除依据法令、法院命令、公共机构的合法要求或经本人同意外，开发者不披露发送者信息。依据信息流通平台应对法等提出的披露请求，将按照法令程序并征询投稿者意见后判断。开发者未持有的信息无法披露。';

  @override
  String get licenseTermsArt13Title => '第13条（适用法律、管辖法院）';

  @override
  String get licenseTermsArt13Body =>
      '1. 本条款的解释适用日本法律。\n2. 若因本应用产生纠纷，以管辖开发者所在地的法院或管辖用户住所地的法院（根据诉讼标的额为地方法院或简易法院）作为第一审管辖法院。';

  @override
  String get privacyPolicyArt1Title => '第1条（本政策的定位）';

  @override
  String get privacyPolicyArt1Body =>
      '本隐私政策（以下称“本政策”）规定了本应用“NIARIM”（以下称“本应用”）中信息的处理方式。本政策中的“开发者”是指本应用的提供者。开发者为 Mizuki Nakura。如通过第9条所述窗口提出请求，开发者将及时告知其地址。有关本应用使用条件的整体内容，请另行参阅“使用条款、许可”页面。';

  @override
  String get privacyPolicyArt2Title => '第2条（本应用不会获取的数据）';

  @override
  String get privacyPolicyArt2Body =>
      '本应用未提供将用户制作的插画、动画等内容（包括项目数据、导出的图片、视频等，以下同）发送、收集或保存至开发者服务器的功能。这些数据原则上仅保存在用户设备内（本应用未搭载云同步功能）。由于开发者自身不具备保存此类内容的功能，因此开发者一方不存在所谓的保存期限概念。设备内保存的数据可随时通过本应用的删除功能予以删除；卸载本应用后，保存在设备内的项目、设置、已添加字体等数据也将一并删除（即使向作品广场投稿，视频文件本身也是通过用户自己的Google账号发送至YouTube，不会发送至开发者的服务器。开发者服务器管理的，是用于识别和展示已发布作品的信息（YouTube 视频 ID、标题、统计信息、发布时间、标签等）以及 NIARIM User ID。详情请参见第7条及使用条款第12条。）';

  @override
  String get privacyPolicyArt2AiTrainingClause =>
      '开发者不会将用户创作或发布的内容、项目数据及其他创作数据，用作生成式 AI 模型或其他机器学习模型的训练数据。';

  @override
  String get privacyPolicyArt3Title => '第3条（第三方服务获取的信息）';

  @override
  String get privacyPolicyArt3Body =>
      '本应用内置以下第三方服务，各服务提供商可能在提供各自服务所需的范围内获取信息。本应用的开发者未实现独立获取或保存这些信息的功能（各服务所获取信息的管理，依照该服务提供商各自的隐私政策办理）。但为确认Premium购买而保存在开发者服务器上的信息，见第7条。\n\n【广告投放（Google AdMob）】\n本项仅适用于展示广告的Android版等。Windows版不展示广告，也不获取广告标识符（包括Microsoft Advertising ID）。\n免费版通过Google AdMob投放广告。出于广告投放、效果测量、防止不正当行为等目的，Google或其关联公司可能会获取并使用广告标识符（Advertising ID）等设备信息。有关获取及使用的详情，请参阅Google隐私权政策（https://policies.google.com/privacy）。用户可通过设备设置（如Android设置应用中的“隐私”等）重置广告标识符或停用个性化广告。若您位于欧洲经济区（EEA）、英国或瑞士，可在启动时显示的同意表单中选择广告个性化相关的同意设置，并可随时通过本页面下方的“变更广告同意设置”按钮进行修改。\n\nGoogle Mobile Ads SDK 可能会自动收集并共享您的 IP 地址（可能用于估算大致位置）、应用互动信息（例如应用启动、点击和视频观看）、运行信息（例如崩溃日志、应用启动时间、无响应比例和能耗），以及设备或账号标识符（例如 Advertising ID 和 App Set ID；适用时也包括与设备上账号相关的其他标识符）。这些收集和共享用于广告投放、效果衡量、分析和防止不正当广告行为。这些信息在传输过程中通过 TLS 加密。广告个性化设置遵循您在上述同意表单中的选择。\n\n【应用内购买（Google Play Billing）】\n本项适用于在Android版等通过Google Play购买Premium功能的情况。\nPremium功能的购买通过Google Play的结算系统进行。开发者不会直接获取或保存信用卡号等结算信息。结算相关信息的处理依照Google Play的规定。\n\n【应用内购买（Microsoft Store）】\n在Windows版购买Premium功能时，通过Microsoft Store的结算系统进行，购买与计费相关信息由Microsoft处理。开发者不会直接获取或持有信用卡号等结算信息。为确认购买，开发者的服务器会向Microsoft的服务查询购买状态。开发者不保存Microsoft发放的Store ID key本身，仅保存购买项目标识符的SHA-256哈希值、商品ID、到期日、验证与确认的时间，以及该购买所绑定的NIARIM账号记录（第7条）。这些信息用于确认Premium功能、防止不正当使用，以及使Premium可在Android版和Windows版共通使用。Microsoft对信息的处理，适用Microsoft隐私声明（https://privacy.microsoft.com/privacystatement）。\n\n【使用Google账号登录（Google Sign-In）】\n仅在使用作品广场、欧泊或Premium购买确认时，才会使用Google账号登录。登录时，Google会向本应用提供包含账号标识符、电子邮件地址、显示名称等的身份确认信息。开发者的服务器仅将这些信息用于确认身份以及发放和核对NIARIM User ID（第7条），不会在服务器上保存显示名称。电子邮件地址仅用于通过应用内通知和邮件向您发送运营相关通知（例如举报的确认结果，包括作品被隐藏或发布被暂停），并会随账号删除一并删除。为保持登录状态，本应用会将您上次登录账号的标识符、电子邮件地址和显示名称，以及开发者服务器发放的会话令牌，保存在您设备的安全存储区域中，并在应用启动时恢复登录状态。退出登录时，本应用会删除设备上保存的这些信息，并使服务器上的会话失效（参见第7条）。\n\n【YouTube（YouTube API服务）】\n作品广场使用YouTube API服务。发布作品时，本应用会使用用户在Google账号上授予的权限，将视频上传到用户自己的YouTube频道，并获取频道名称和图标。发布后在“作品管理”中更改视频设置（标题、说明、公开范围、公开时间、内容声明和缩略图）时，本应用会使用用户授予的权限，读取并更改该视频的设置。更改后，为了反映到作品广场，开发者的服务器会使用该授权读取一次视频的公开状态（不会保存授权信息）。所发布的视频按照YouTube服务条款（https://www.youtube.com/t/terms）和Google隐私权政策（https://policies.google.com/privacy）进行处理。用户可随时在Google安全设置页面（https://security.google.com/settings/security/permissions）撤销对本应用的授权。\n\n【推送通知（Firebase Cloud Messaging）】\n本项仅适用于Android版。Windows版不初始化Firebase Cloud Messaging，也不发放或登记推送通知标识符（如通知令牌）。通知可在应用内的通知列表中查看。\nFirebase Cloud Messaging（FCM）和 Firebase Installations SDK 可能会在通知设置之外，为了提供、维护和改进 Firebase 服务而自动收集应用版本、为每次应用安装生成 Firebase Installation ID（FID），并发送 Firebase 用户代理。Firebase 用户代理可能包含操作系统版本、设备名称、型号、品牌和形态、应用安装来源，以及应用所使用的 Firebase SDK 名称和版本。FID 用于标识一次应用安装；它不会唯一识别某个人或某台实体设备。Google 在内部使用 Firebase 用户代理来提供、维护和改进 Firebase 服务，不会将其与用户 ID 或设备 ID 关联。Firebase 使用 HTTPS 对这些信息进行传输加密。除此之外，只有在用户使用 Google 账号登录并开启作品广场通知后，FCM 通知令牌才会生成并登记到开发者服务器。已登录时关闭通知，应用会请求服务器删除令牌。退出登录时，应用会关闭 FCM 自动初始化并删除设备上的令牌。退出登录后仍保留在服务器上的令牌记录，会在 FCM 判定令牌无效的发送操作时删除，或在最后一次登记 180 天后自动过期。\n\n【开发者的服务器（Amazon Web Services）】\n用于作品广场、欧泊和Premium购买确认以及保存咨询（第9条第4款）的开发者服务器，运行在Amazon Web Services, Inc.提供的云（日本东京区域）上。\n\n【下载附加字体（GitHub）】\n仅当您在设置界面的“字体管理”中选择下载附加字体时，才会与字体文件的分发方 GitHub（GitHub, Inc.）的服务器进行通信。该通信仅在您选择下载时发生，应用启动时或正常使用过程中不会发生。发送的仅为通信所必需的信息（IP 地址、所请求的字体文件等），不会发送作品数据或可识别您身份的信息。所获取信息的处理遵循 GitHub 的隐私声明（https://docs.github.com/site-policy/privacy-policies/github-privacy-statement）。\n\n【崩溃分析、使用情况分析】\n本应用目前未内置以崩溃分析、使用情况分析为目的的SDK。今后如引入此类服务，将更新本政策并在本应用内进行公告。\n\n\n举报内容及被举报作品的公开信息（标题、说明、标签、缩略图、投稿者名）可能为辅助确认而发送至Meta Platforms, Inc.（美国）的Claude（不发送可识别举报人的信息）。开发者将对受托方进行必要且适当的监督。\n\n\n为发送举报通知邮件、发送咨询及回复咨询，开发者使用Resend, Inc.（美国）的邮件发送服务。开发者将对受托方进行必要且适当的监督。\n\n\n为配信官方网站及联系表单，开发者使用Cloudflare, Inc.（美国）的服务。开发者将对受托方进行必要且适当的监督。';

  @override
  String get privacyPolicyArt4Title => '第4条（关于Cookie等跟踪技术）';

  @override
  String get privacyPolicyArt4Body =>
      '本应用本身不使用Cookie，但第3条所述的广告投放服务（Google AdMob）可能会出于广告投放、效果测量的目的，使用与之类似的识别技术（如广告标识符等）。从设备向外部发送的信息、其发送目的地及使用目的，如第3条及第6条所示。广告标识符可在设备设置中重置，也可停用个性化广告。广告标识符仅在展示广告的环境（如Android版）中使用，Windows版不使用。';

  @override
  String get privacyPolicyArt5Title => '第5条（关于儿童个人信息）';

  @override
  String get privacyPolicyArt5Body =>
      '本应用并非以未满13岁（如所居住的国家或地区的法令规定了高于13岁的标准，则以该标准为准；例如在韩国为未满14岁）的儿童为主要对象而有意收集信息。建议家长在孩子使用本应用时，根据需要通过设备设置停用个性化广告等。如发现已取得13岁以下（居住国家或地区的法令规定更高年龄的，为该年龄以下）儿童的个人信息，开发者将迅速删除。未成年人在使用登录、投稿、购买等涉及提供个人信息的功能时，应取得法定代理人的同意。监护人可通过第9条的窗口请求披露或删除儿童的个人信息。';

  @override
  String get privacyPolicyArt6Title => '第6条（关于信息的跨境转移）';

  @override
  String get privacyPolicyArt6Body =>
      '本应用所使用的以下服务的提供者为日本境外的企业，信息可能会在日本境外的服务器上处理。\n• Google LLC（美国）：Google AdMob、Google Play Billing、使用Google账号登录、YouTube、Firebase Cloud Messaging\n• Microsoft Corporation（美国等）：处理Microsoft Store的购买与计费，以及确认Premium购买状态\n• Amazon Web Services, Inc.（美国）：运营开发者的服务器（服务器位于日本东京区域）\n• GitHub, Inc.（美国）：下载附加字体\n• Meta Platforms, Inc.（美国）：可能会将举报内容和被举报作品的公开信息（标题、说明、标签、缩略图、发布者名称）发送给 Muse 以协助审核（不会发送可识别举报者的信息）\n• Resend, Inc.（美国）：发送举报通知邮件（举报内容和作品的公开信息）以及发送咨询和对咨询的回复\n• Cloudflare, Inc.（美国）：发布官方网站和咨询表单\n美国的个人信息保护制度，可在日本个人信息保护委员会公布的“外国个人信息保护制度等调查”中查阅。各提供者按照其各自的隐私政策处理信息。\n美国没有综合性的联邦个人信息保护法，而是由各领域法令及州法等规制。向外国的第三方提供个人信息时，开发者将依据日本个人信息保护法第28条，提供必要信息并取得本人同意，或持续确保整备符合该法标准的体制等相当措施，并应本人的要求提供有关该措施的信息。';

  @override
  String get privacyPolicyArt7Title => '第7条（作品广场、欧泊及Premium购买确认中的信息处理）';

  @override
  String get privacyPolicyArt7Body =>
      '1. 仅当用户出于自身意愿使用Google账号登录，并使用“作品广场”功能（使用条款第12条）、欧泊（登录奖励、任务、兑换权益）或Premium购买确认时，本应用才会在开发者的服务器上管理以下信息。\n• 用于识别和展示已发布作品的信息（YouTube 视频 ID、标题、统计信息、发布时间、标签等）\n• 向已登录用户发放的 NIARIM User ID（与 Google 账号分开、在本应用内部发放的标识符）\n• 用于保持登录状态的会话记录（会话令牌的 SHA-256 哈希值、发放对象应用的种类（手机版/Windows版），以及发放时间、最后使用时间和到期时间。会话自发放或延长之日起365天后到期，并会随您的使用而延长。会话令牌本身不会保存在服务器上。退出登录或删除账号时，会话将被撤销并删除）\n• 已关联 YouTube 频道的公开信息（频道名称、频道图标的图片 URL）。为展示发布者名称与图标，会复制并保存在开发者的服务器上\n• 使用举报功能时的举报内容以及举报者的 NIARIM User ID\n• 对违反条款的发布所采取措施的记录（被隐藏的作品数、发布停止的状态）\n• 所屏蔽对象的 NIARIM User ID\n• 所关注对象的 NIARIM User ID，以及关注数与粉丝数\n• 已收藏作品的 ID 及收藏时间\n• 已推荐作品的 ID 及推荐时间\n• 作品上的标签（参见第4款）\n• 启用推送通知时的设备令牌（确定通知送达对象的标识符，仅用于发送通知）\n• 用于确认Premium购买的信息（所购商品的ID、确认结果及到期日、验证与确认的时间。在Google Play购买的，为Google Play发放的购买令牌的SHA-256哈希值；在Microsoft Store购买的，不保存Store ID key本身，而保存购买项目标识符的SHA-256哈希值及该购买所绑定的NIARIM账号记录）\n• 欧泊余额及增减记录、登录奖励和任务的达成与领取记录、兑换权益的记录\n• 确认已看完激励广告的记录（Google AdMob发送的奖励确认的交易ID、奖励数量及日期时间）\n• 为判定激励广告的国家单价，仅将从来源 IP 地址导出的国家代码（ISO）保存在奖励接收记录中。IP 地址本身不保存\n2. 已发布的视频文件本身保存在 YouTube 上，不保存在开发者的服务器上。\n3. 前两款所述信息仅在提供本条功能所需的范围内使用（保持登录状态、作品列表展示、排行、搜索、举报处理、发布上限管理、关注、收藏、推荐的体现、通知发送、Premium购买确认、欧泊的发放与兑换以及防止不当发放等）。开发者不会为广告投放目的向第三方提供这些信息。\n4. 标签也可由发布者以外的用户添加或删除（发布者可锁定自己作品的标签以禁止编辑）。标签在作品广场上公开，且不显示由谁添加。\n5. 仅本人可查看关注的用户列表、粉丝列表和已收藏的作品列表。其他用户只能看到关注数和粉丝数。关注、收藏或推荐时，系统不会向对方发送有关该操作的单独通知。\n6. 在YouTube上设为不公开列出的作品也属于排行榜的对象。将已发布作品设为非公开后，或视频在YouTube上被设为非公开或被删除后，该作品将不再显示在作品广场的列表与排行中。确认视频已在YouTube上被删除时，开发者也会从其服务器上删除该作品的记录（为防止同一视频被再次发布，会保留仅含作品ID的记录）。NIARIM账号（NIARIM User ID）可在从应用的设置或官方网站的隐私政策打开的删除页面中，通过Google账号确认本人身份后，由用户自行删除。删除后，将依次删除与该账号相关的作品广场投稿、关注、收藏、推荐、屏蔽、举报，欧泊的余额、记录与权益，以及通知、设备令牌、登录会话、Premium购买确认记录（包括购买令牌与购买项目标识符的哈希值及与所有账号的绑定记录）等，且无法恢复。删除后仅保留以下内容：用于不再接受旧登录、由Google账号标识符生成且无法还原的值（2小时）、用于确认手续完成且不识别个人的代码（24小时）、为防止重复发放广告奖励而去除个人识别信息的接收记录（至原有效期为止），以及为防止已删除作品再次显示而仅含作品ID的记录。故障时临时保存的数据将在7天内、服务器的记录（日志）将在1个月内自动删除。设备中的作品、YouTube上的视频，以及Google Play和Microsoft Store的订阅本身不在本删除范围内，删除账号也不会取消订阅。订阅请在购买的各商店中管理或取消。如希望删除其他记录，请通过第9条的联系方式与我们联系。\n7. 为保护前述各款的信息，开发者对与服务器之间的通信进行加密，并将可处理服务器信息的人员及其权限限制在必要的范围内。\n8. 不使用本条所述功能时，不会发生本条所述的信息处理。（依照第2条的原则，不会向开发者的服务器发送任何内容。但通过官方网站的咨询表单发送的咨询以及直接发送到 support@miranima-studio.com 的邮件，将依照第9条第4款保存在开发者的服务器上。）';

  @override
  String get privacyPolicyArt8Title => '第8条（本政策的变更）';

  @override
  String get privacyPolicyArt8Body =>
      '因法令修订、本应用内容变更或其他开发者认为必要的情形，开发者可能变更本政策。变更本政策时，开发者将事先通过本应用内或其他适当方式，公告变更内容及生效日期。';

  @override
  String get privacyPolicyArt9Title => '第9条（查阅等请求、投诉、咨询）';

  @override
  String get privacyPolicyArt9Body =>
      '1. 用户可就开发者持有的本人个人信息，请求告知使用目的、查阅、更正、补充或删除、停止使用或消除、以及停止向第三方提供。请联系下方窗口。开发者在确认是本人后，将依照法令及时处理。不收取手续费。\n2. 有关本政策及个人信息处理的投诉和咨询，也可通过下方窗口提出。\n3. 居住在欧洲经济区（EEA）、英国、美国部分州等地区的用户，可行使居住地法令规定的权利（查阅、更正、删除、限制处理、数据可携、反对、撤回同意、向监管机构投诉等）。开发者为提供用户所要求的功能（履行合同）以及防止不正当行为（正当利益）而处理第7条的信息。开发者为回应咨询（正当利益）而处理第4款所述的咨询和邮件信息。广告个性化依照用户在第3条所述同意表单中选择的设置。开发者不出售个人信息。\n4. 通过官方网站的咨询表单发送的咨询，将通过电子邮件送达开发者。此外，为处理咨询，对于这些咨询以及直接发送到 support@miranima-studio.com 的邮件，开发者会将姓名、电子邮件地址、咨询的类型和内容（邮件为主题和正文）、受理的日期和时间，以及附件的名称、类型和大小保存在开发者的服务器（日本东京区域）上，但不保存附件本身。保存在服务器上的内容，自受理起满1年后自动删除。\n5. 提出披露等请求时，开发者将确认请求人本人身份（由代理人提出时，确认其代理权）。披露将通过提供电磁记录或法令规定的其他方法进行；不予披露时，将说明理由。亦可请求披露第三方提供记录。\n6. 开发者采取通信加密、访问权限最小化、监督受托方等安全管理措施。\n7. 发生泄漏等事态时，开发者将依据日本个人信息保护法第26条，向个人信息保护委员会报告并通知本人。\n有关本政策的咨询，请通过以下联系方式与我们联系。\nsupport@miranima-studio.com';

  @override
  String get privacyPolicyAdConsentButton => '变更广告同意设置';

  @override
  String get tipsPcDexLayoutTitle => '宽屏环境会自动切换为PC模式（DeX）的专业布局';

  @override
  String get tipsPcDexLayoutDesc =>
      '在Chromebook、平板+键盘、DeX等宽屏环境中使用时，会自动切换为停靠面板式的专业布局。Android版还可在工作区设置中手动固定为始终PC模式或始终手机模式，连接外部显示器作业时也很方便。Windows版始终是PC布局。';

  @override
  String get workspaceTimelineSection => '时间轴显示';

  @override
  String get workspaceTimelineHint =>
      '可以将视频、音频轨道每行的高度分5档调整。用两指捏合手势也能临时放大或缩小时间轴上的帧宽度。';

  @override
  String get workspaceTimelineTrackHeightLabel => '轨道高度';

  @override
  String get workspaceTimelinePreviewLabel => '预览';

  @override
  String get workspaceEndCardSection => '片尾标记';

  @override
  String get workspaceEndCardHint =>
      '片尾标记权益有效且作品没有单独设置时，使用此默认设置。权益到期后仍会保留此设置。GIF 角落的标志也使用相同的设置。';

  @override
  String get workspaceEndCardDefaultHiddenTitle => '默认隐藏片尾标记';

  @override
  String get tipsTransparentColorTitle => '透明色不只是橡皮擦，可以像画笔一样使用';

  @override
  String get tipsTransparentColorDesc =>
      '选择透明色后，可以用画笔、套索、图形等任意喜欢的工具直接擦除。既能利用画笔的笔压和平滑度精细地修圆轮廓，也能用渐变画笔让边界柔和地渐变为透明，这些都是普通橡皮擦工具做不到的细腻表现。';

  @override
  String get tipsQuickToolVariantTitle => '快捷工具不仅能登记不同工具，也能登记不同画笔、不同粗细';

  @override
  String get tipsQuickToolVariantDesc =>
      '快捷工具槽位不仅限于在笔、橡皮擦等不同工具间切换，还可以将同一支笔但不同画笔、或同一个橡皮擦但不同粗细分别登记为独立项目。只精选常用的组合排列好，就能减少每次都要重新打开设置面板调整细节的麻烦。';

  @override
  String get tipsCommonLayerLipSyncTitle => '公共图层不仅能用于背景，也能给人物省容量';

  @override
  String get tipsCommonLayerLipSyncDesc =>
      '不只是背景，将人物图层本身设为公共图层也很有效。只把嘴部、眨眼的眼睛等每帧都会变化的部分保留为普通图层叠加，身体、头发等不动的部分设为公共图层，即使是对口型或眨眼动画，也能大幅削减容量。';

  @override
  String get tipsCommonLayerKeyframeTitle => '公共图层与图层关键帧同样能节省容量';

  @override
  String get tipsCommonLayerKeyframeDesc =>
      '公共图层可以通过图层关键帧移动位置、缩放、旋转。不必逐帧重新绘制，只需将一张图设为公共图层并用关键帧让它动起来，就能在不增加容量的前提下加入简单的动作。';

  @override
  String get tipsTransferCustomizationTitle => '迁移功能让你换设备也能保持一贯的使用体验';

  @override
  String get tipsTransferCustomizationDesc =>
      '迁移（.niatra）功能可以把画笔、主题、工具栏排列、调色板等个性化设置一起转移到其他设备。无论是换机还是多设备协同使用，都无需每次从头重新设置。';

  @override
  String get tipsBlendModeUsageTitle => '根据目的区分使用混合模式会更有效果';

  @override
  String get tipsBlendModeUsageDesc =>
      '想加阴影时用正片叠底，想增添光效或光泽时用滤色或相加（发光），想让阴影更有质感时用叠加或柔光较为合适。即使是同一种颜色，仅改变混合模式印象也会大不相同，建议先切换几个候选项对比看看效果。';

  @override
  String get timelineSaveFailedDialogTitle => '保存失败';

  @override
  String get timelineSaveFailedDialogBody => '保存失败，请重试。';

  @override
  String get licenseSectionIcons => '关于所使用的图标';

  @override
  String get layerPanelMergeAllVisibleTooltip => '合并所有可见图层';

  @override
  String get canvasBrushSliderToggleLabel => '详细';

  @override
  String get canvasFingerRangeLabel => '范围';

  @override
  String get canvasFingerStrengthLabel => '强度';

  @override
  String get helpMeshTransformTitle => '自由变形、网格变形';

  @override
  String get helpMeshTransformDesc =>
      '从画布右上角的设置/编辑菜单打开的、以整个图层为对象的变形工具。与选区变形不同，不需要选区，可以用手指单独拖动角点或网格点做出自由的变形。控制面板的分割数滑块最多可将网格细分为10×10，用两根手指同时捏住不同的点，即可直观地进行旋转、缩放操作。';

  @override
  String get layerPanelBrightnessToAlphaLabel => '按明度透明化';

  @override
  String get layerPanelBrightnessToAlphaHint =>
      '越亮的部分会变得越透明。颜色保持不变但会变成半透明（不是白色背景直接消失，而是整张图都变淡）。';

  @override
  String get layerPanelBrightnessToAlphaColorButton => '彩色';

  @override
  String get layerPanelBrightnessToAlphaGrayButton => '灰色';

  @override
  String get tipsRoughLayerRescueTitle => '不小心把线稿画在了草图图层上？用“按明度透明化”抢救';

  @override
  String get tipsRoughLayerRescueDesc =>
      '即使不小心把线稿画在了草图图层上，也能在不删除任何内容的情况下把线稿单独取出来。①新建一个图层，将其混合模式设为“划分”。②用取色器吸取草图的颜色，将整个“划分”图层填满该颜色（草图会变淡）。③复制该“划分”图层，草图会完全消失。④在图层面板中使用“合并所有可见图层”将其合并为一层。⑤在合并后图层的三点菜单中选择“按明度透明化（灰色）”，白色部分就会变透明，只留下线稿。';

  @override
  String get timelineEffectTypeMonochrome => '单色化滤镜';

  @override
  String get filterNameColorAdjust => '色调调整';

  @override
  String get filterColorAdjustSaturationLabel => '饱和度';

  @override
  String get filterColorAdjustBrightnessLabel => '明度';

  @override
  String get filterColorAdjustContrastLabel => '对比度';

  @override
  String get filterColorAdjustValueLabel => '辉度';

  @override
  String get canvasColorAdjustTitle => '色调调整';

  @override
  String get canvasColorAdjustAddToDrawFilter => '添加到绘图滤镜';

  @override
  String get canvasColorAdjustAddToEffectFilter => '添加到演出滤镜';

  @override
  String canvasColorAdjustDrawFilterAdded(String name) {
    return '已将“$name”添加到绘图滤镜。';
  }

  @override
  String canvasColorAdjustEffectFilterAdded(String name) {
    return '已将“$name”添加到时间轴的演出滤镜。';
  }

  @override
  String get canvasColorAdjustMenuTitle => '色调调整';

  @override
  String get canvasEditMenuReferenceWindow => '参考窗口';

  @override
  String get canvasEditMenuGroupView => '显示';

  @override
  String get canvasEditMenuGroupEdit => '编辑';

  @override
  String get canvasEditMenuGroupAutomation => '自动化与输入';

  @override
  String get canvasEditMenuReferenceWindowSubtitle => '悬浮显示参考图片';

  @override
  String get referenceWindowTitle => '参考窗口';

  @override
  String get referenceWindowSelectImageButton => '选择图片';

  @override
  String get referenceWindowClearImage => '移除图片';

  @override
  String get referenceWindowResetView => '重置视图';

  @override
  String get workspaceDockPanelSection => 'PC模式下默认打开的面板';

  @override
  String get workspaceDockPanelHint =>
      '在PC/DeX模式下，选中的多个面板可以同时展开固定显示（手机版为避免误触总是以全部隐藏开始）。';

  @override
  String get workspaceDockPanelBrush => '画笔';

  @override
  String get workspaceDockPanelColorPicker => '取色器';

  @override
  String get workspaceDockPanelLayer => '图层';

  @override
  String get workspaceDockPanelTone => '网点';

  @override
  String get workspaceDockPanelStamp => '图章';

  @override
  String get workspaceDockPanelPenSubTool => '笔';

  @override
  String get workspaceDockPanelBrushParams => '大小与不透明度';

  @override
  String get workspaceDockPanelOnionSkin => '洋葱皮';

  @override
  String get workspaceDockPanelRuler => '标尺';

  @override
  String get workspaceDockPanelFilter => '滤镜';

  @override
  String get workspaceDockPanelQuickTool => '快捷工具';

  @override
  String get workspaceDockPanelColorAdjust => '色调调整';

  @override
  String get workspaceDockPanelCanvasPreview => '导航器';

  @override
  String get workspaceDockPanelEraser => '橡皮擦';

  @override
  String get workspaceDockPanelFill => '填充';

  @override
  String get workspaceDockPanelSelection => '选区';

  @override
  String get workspaceDockPanelTransform => '变形';

  @override
  String get workspaceDockPanelBlur => '模糊与扭曲';

  @override
  String get workspaceDockPanelShape => '图形';

  @override
  String get workspaceDockPanelText => '文字';

  @override
  String get workspacePcLayoutButton => 'PC布局设置';

  @override
  String get pcWorkspaceResizeGrip => '拖动以调整大小';

  @override
  String get pcWorkspaceLayoutScreenTitle => 'PC布局设置';

  @override
  String get pcWorkspaceLayoutIntroHint =>
      '可调整以PC模式（横屏+连接鼠标/数位板）打开画布界面时，面板的排列顺序和宽度。';

  @override
  String get pcWorkspaceLayoutToolOrderSection => '工具面板顺序';

  @override
  String get pcWorkspaceLayoutRightOrderSection => '图层等面板顺序';

  @override
  String get pcWorkspaceLayoutResetWidthButton => '恢复默认宽度和高度';

  @override
  String get pcWorkspaceLayoutResetOrderButton => '将顺序恢复为默认值';

  @override
  String get pcWorkspaceLayoutResetWorkspaceConfirmBody =>
      '将恢复面板的默认顺序、大小、折叠状态、自动折叠设置及默认打开的面板。';

  @override
  String get pcWorkspaceLayoutResetSizeConfirmBody => '将恢复面板的默认宽度和高度。';

  @override
  String get pcWorkspaceLayoutResetOrderConfirmBody => '将恢复面板的默认顺序。';

  @override
  String get canvasPreviewNavigatorTitle => '导航器';

  @override
  String get canvasEditMenuPreviewNavigator => '导航器';

  @override
  String get canvasEditMenuPreviewNavigatorSubtitle => '缩小显示全图（导航器）';

  @override
  String get filterNamePrism => '棱镜';

  @override
  String get filterNameThreshold => '二值化';

  @override
  String get filterMonochromeColorLabel => '单色化颜色';

  @override
  String get filterThresholdLabel => '阈值';

  @override
  String get filterNameFisheye => '鱼眼镜头';

  @override
  String get filterFisheyeStrength => '扭曲';

  @override
  String get filterNameChromaticAberration => '色差';

  @override
  String get filterChromaticAberrationStrength => '偏移强度';

  @override
  String get filterNameLensDistortion => '眼镜断层';

  @override
  String get filterLensDistortionStrength => '镜片强度（负值为凹透镜，正值为凸透镜）';

  @override
  String get filterLensDistortionOffsetX => '中心位置微调（左右）';

  @override
  String get filterNamePixelate => '像素画';

  @override
  String get filterNameAuroraHologram => '质感变换';

  @override
  String get filterAuroraHologramStrength => '强度';

  @override
  String get filterAuroraHologramBrightness => '明度';

  @override
  String get filterAuroraHologramSaturation => '饱和度';

  @override
  String get filterHologramKeepLines => '保留线稿';

  @override
  String get filterHologramKeepLinesHint =>
      '接近黑色的细线（画在同一图层上的线稿）保持原来的颜色，只给面施加质感。';

  @override
  String get filterHologramAutoRelief => '自动立体';

  @override
  String get filterHologramAutoReliefHint =>
      '关闭时，颜色随原画的明暗变化，阴影保持原样。开启时，会根据形状自动添加立体感和阴影。';

  @override
  String get filterAuroraHologramPresetSilverHologram => '极光全息';

  @override
  String get filterAuroraHologramPresetSilverFoil => '白金银';

  @override
  String get filterAuroraHologramPresetSampledGold => '采样金';

  @override
  String get filterAuroraHologramPresetLuminousPearl => '流光珍珠';

  @override
  String get filterAuroraHologramPresetAuroraPastel => '极光粉彩';

  @override
  String get filterAuroraHologramPresetDarkRainbow => '暗色彩虹';

  @override
  String get filterNameBackgroundBlend => '背景融入';

  @override
  String get filterBackgroundBlendDirection => '阴影与光（联动）的方向';

  @override
  String get filterBackgroundBlendLength => '阴影与光（联动）的长度';

  @override
  String get filterBackgroundBlendBlur => '模糊程度';

  @override
  String get filterPixelateBlockSize => '色块大小';

  @override
  String get filterPixelateDither => '抖动';

  @override
  String get filterPixelateDitherHint => '单用一种颜色与原色相差较远的地方，用可用颜色按规则排列来接近原色';

  @override
  String get filterPixelateModeBlock => '指定色块大小';

  @override
  String get filterPixelateModeDots => '指定点数';

  @override
  String get filterPixelateDotsWide => '横向点数';

  @override
  String get filterPixelateDotsHigh => '纵向点数';

  @override
  String filterPixelateDotsSummary(int wide, int high) {
    return '横$wide×纵$high点';
  }

  @override
  String get filterLensDistortionOffsetY => '中心位置微调（上下）';

  @override
  String get filterLensDistortionNoMaskHint =>
      '请用“画笔”或“填充桶”在画布上涂出要变成镜片的范围（如眼镜镜片部分）。如果有选区或选择图层，会从该范围开始。';

  @override
  String get filterLensMaskTitle => '镜片范围';

  @override
  String get filterLensMaskPen => '画笔';

  @override
  String get filterLensMaskEraser => '橡皮擦';

  @override
  String get filterLensMaskBucket => '填充桶';

  @override
  String get filterLensMaskBrushSize => '画笔粗细';

  @override
  String get filterLensMaskClear => '清除范围';

  @override
  String get filterSelectionOnlyHint => '仅应用于选区内';

  @override
  String get tipsStockingDenierTitle => '丝袜、打底袜网点的旦数越高，颜色越深';

  @override
  String get tipsStockingDenierDesc =>
      '网点列表中，不到50旦的称为丝袜，50旦及以上的称为打底袜。旦数表示纱线的粗细。所有网点的网眼间距都相同，旦数越高纱线越粗，看起来颜色越深、越不透肤。20旦能清楚地透出肤色，80旦则像几乎不透的黑色打底袜。请根据角色的腿部选用。';

  @override
  String get tipsFisheyeChromaticTitle => '用鱼眼镜头、色差滤镜营造镜头般的畸变与色边';

  @override
  String get tipsFisheyeChromaticDesc =>
      '鱼眼镜头滤镜会让画面中心膨胀、边缘压缩，重现广角、鱼眼镜头拍摄般的弯曲效果。色差滤镜会让RGB通道略微错开，重现廉价镜头拍摄时常见的彩色边缘。两者都可以作为绘图滤镜（直接应用于图层）和演出滤镜（在时间轴上指定范围应用）使用。鱼眼镜头的中心也可以拖动画布上的＋来移动。';

  @override
  String get tipsLensDistortionTitle => '用眼镜断层滤镜再现透过眼镜看到的畸变';

  @override
  String get tipsLensDistortionDesc =>
      '选择眼镜断层滤镜，用面板中的“画笔”在画布上涂抹镜片范围（如眼镜镜片部分），或用“填充桶”点击被线条围住的区域，即可只对该范围应用局部畸变。涂出界的部分可以用“橡皮擦”擦掉，涂抹的范围可以通过撤销、重做逐步还原。如果有选区或选择图层，会从该范围开始。镜片强度滑块在负值时呈凹透镜般缩小，在正值时呈凸透镜般放大，中心位置也可微调。也可以涂抹两片镜片并一次性应用效果。涂抹的范围不会出现在导出结果或最终画面中。除了眼镜之外，也可以用来再现透过相机镜头看风景般的畸变效果，建议涂抹背景等较大范围，并使用较弱的强度。';

  @override
  String get tipsSphereShadingTitle => '用球体阴影滤镜一次加上圆润的立体感';

  @override
  String get tipsSphereShadingDesc =>
      '球体阴影滤镜会在椭圆形光的内侧叠加光色、外侧叠加阴影色，而且只加在已绘制的地方。光的位置和大小除了用滑块调整，也可以在画布上拖动＋（位置）和圆形手柄（大小）来改变，再用边界模糊做出像球体一样柔和的阴影。阴影色和光色可分别选择混合模式（例如阴影用正片叠底、光用滤色）；选择“合并为一种”时，会用一种混合模式（如强光）叠加从阴影色到光色的渐变。颜色也可以设为透明，透明的一侧不做任何改变。如果有选区或涂过的选区图层，就只应用在该范围内。';

  @override
  String get tipsBackgroundBlendTitle => '让人物融入背景的步骤';

  @override
  String get tipsBackgroundBlendDesc =>
      '要让画好的人物自然地融入背景照片或画作，先对人物图层使用绘图滤镜“背景融入”。它会把所画颜色的明暗与饱和度收进背景的范围，并一次加上背景的整体色调（叠加）、以背景阴影颜色呈现的光与影（强光）、从下方反上来的光（滤色）以及霓虹灯之类的强光（相加（发光））。想再细化时，先在正片叠底或强光图层上画出大块阴影，再用滤色或相加（发光）图层添加玻璃、金属等各材质的反光和轮廓光。想突出的部分（如脸部）保持明亮鲜艳，并用暗角把周围稍微压暗，主角就会更醒目。最后用色调曲线或色阶统一整体颜色。';

  @override
  String get tipsLineArtExtractionTitle => '组合色调调整、二值化、按明度透明化来提取线稿';

  @override
  String get tipsLineArtExtractionDesc =>
      '先用色调调整提高对比度，让线条更突出，再用二值化滤镜把图像分成纯黑白两色，线条就会和其余部分清晰分离。二值化的阈值可以用滑块自由调整，按喜好控制线条的粗细和虚实程度。最后，在图层的三点菜单中使用“按明度透明化（灰色）”，让白色部分（线条以外）变为透明，就只剩下线稿了。想从照片或草稿中单独提取线稿时非常实用。';

  @override
  String get tipsLineColorUsageTitle => '根据用途分开使用线稿颜色，效果会更好';

  @override
  String get tipsLineColorUsageDesc =>
      '如果想让部位轮廓清楚、但不让线稿过于突出，可将“线稿颜色”设为“颜色描线、与线稿融合”。对于用作阴影或高光的色块，将“线稿颜色”设为“与填色相同”，线稿就会跟随填色颜色，不会像更深的线条一样突出。若有意使用不同的线稿颜色，再选择“指定颜色”。';

  @override
  String get tipsBlushAutofillTitle => '脸颊的红晕也能用自动填色柔和地上色';

  @override
  String get tipsBlushAutofillDesc =>
      '将线稿色设为透明的指定色，填色设为放射：中心→外侧，并指定腮红色与透明色这两种颜色，就能在皮肤上只叠加脸颊的红晕。调整红晕的不透明度和颜色切换位置，可以让边界更自然地融合。';

  @override
  String get autofillPartResetTraceButton => '恢复默认';

  @override
  String get premiumScreenTitle => 'Premium';

  @override
  String get premiumComparisonPremium => 'Premium';

  @override
  String premiumRegisteredDateLabel(String date) {
    return '注册日期：$date';
  }

  @override
  String premiumNextRenewalDateLabel(String date) {
    return '下次续订日期：$date';
  }

  @override
  String get workspaceAppliedSnackbar => '已应用工作区设置。';

  @override
  String get workspaceSaveAsButton => '将工作区命名保存、覆盖保存';

  @override
  String get workspaceShareButton => '共享工作区';

  @override
  String get workspaceShareSelectTitle => '选择要共享的工作区';

  @override
  String workspaceShareFailedSnackbar(String error) {
    return '共享失败：$error';
  }

  @override
  String get workspaceImportFromFileButton => '从外部文件导入';

  @override
  String workspaceImportFailedSnackbar(String error) {
    return '导入失败：$error';
  }

  @override
  String get workspaceNameRequiredError => '请输入名称。';

  @override
  String get workspaceOverwriteSelectTitle => '选择要覆盖的工作区';

  @override
  String get workspaceOverwriteConfirmTitle => '确认覆盖';

  @override
  String workspaceOverwriteConfirmBody(String name) {
    return '将用当前设置覆盖“$name”，原有内容将被删除。是否继续？';
  }

  @override
  String get workspaceOverwriteButton => '覆盖保存';

  @override
  String get splashCommunityButtonTitle => '作品广场';

  @override
  String get splashCommunityButtonSubtitle => '浏览投稿作品';

  @override
  String get splashCreateButton => '制作动画';

  @override
  String get communitySampleBadge => '示例数据';

  @override
  String get communityScreenTitle => '作品广场';

  @override
  String get communityTabNew => '最新';

  @override
  String get communityTabRanking => '排行榜';

  @override
  String get communityTabFavoriteAuthors => '关注';

  @override
  String get communitySearchHint => '按作品标题、投稿者名搜索';

  @override
  String get communitySearchClearTooltip => '清除搜索内容';

  @override
  String get communityEmptyState => '暂无作品';

  @override
  String get communityFilterNoResults => '没有符合筛选条件的作品';

  @override
  String get communityClearFilters => '清除筛选';

  @override
  String get communitySearchPendingHint => '尚未搜索输入的内容。点击“搜索”后结果会更新';

  @override
  String communitySearchNoResults(String query) {
    return '未找到与“$query”匹配的作品';
  }

  @override
  String get communityTagSearchHint => '按标签搜索';

  @override
  String get communityAddTagButton => '添加标签';

  @override
  String get communityAddTagDialogTitle => '添加标签';

  @override
  String get communityAddTagDialogHint => '请输入标签名称';

  @override
  String get communityTagLockTooltip => '锁定该标签（仅限投稿者）';

  @override
  String get communityTagUnlockTooltip => '解除该标签锁定（仅限投稿者）';

  @override
  String get communityRemoveTagTooltip => '删除该标签';

  @override
  String get communityPostButton => '发布';

  @override
  String get communityRankingPeriodAllTime => '累计';

  @override
  String get communityRankingPeriodYearly => '年度';

  @override
  String get communityRankingPeriodMonthly => '月度';

  @override
  String get communityRankingPeriodWeekly => '每周';

  @override
  String get communityRankingPeriodDaily => '每日';

  @override
  String get communityRankingSortBookmarks => '收藏数';

  @override
  String get communityRankingSortAscendingTooltip => '升序（从少到多）';

  @override
  String get communityRankingSortDescendingTooltip => '降序（从多到少）';

  @override
  String communityWorkDetailPostedLabel(String date) {
    return '发布于$date';
  }

  @override
  String get communityWorkDetailViewOnYoutube => '在YouTube上观看';

  @override
  String get communityWorkDetailViewOnYoutubeShort => 'YouTube';

  @override
  String get communityWorkDetailBookmarkAdd => '收藏';

  @override
  String get communityWorkDetailBookmarkAddShort => '收藏';

  @override
  String get communityWorkDetailBookmarkRemove => '已收藏';

  @override
  String get communityWorkDetailBookmarkRemoveShort => '已收藏';

  @override
  String get communityWorkDetailReportButton => '举报';

  @override
  String get communityWorkDetailBlockButton => '屏蔽';

  @override
  String get communityVisibilityCardTitle => '在作品广场的公开状态';

  @override
  String get communityVisibilityPublishedDesc => '公开中：显示在最新和该投稿者的作品列表中。';

  @override
  String get communityVisibilityHiddenDesc =>
      '非公开中：已从最新、排行榜和该投稿者的作品列表中隐藏（这是独立于YouTube端公开设置的设置）。';

  @override
  String get communityVisibilityHiddenBadge => '非公开';

  @override
  String get communityWorkDetailTitle => '作品详情';

  @override
  String get communityWorkHiddenByFilterMessage => '该作品已按显示筛选设置隐藏';

  @override
  String get communityWorkHiddenByMuteMessage => '你已隐藏这位用户，因此不显示此作品';

  @override
  String get communityBookmarkAddedMessage => '已收藏这部作品';

  @override
  String get communityBookmarkRemovedMessage => '已取消收藏这部作品';

  @override
  String get communityRecommendAddedMessage => '已推荐这部作品';

  @override
  String get communityRecommendRemovedMessage => '已取消推荐这部作品';

  @override
  String get communityEditFailed => '无法保存更改。请检查连接后重试。';

  @override
  String get communityEditSignInRequired => '请使用Google账号登录后再进行更改';

  @override
  String get communityFloatingPreviewDetailButton => '详情';

  @override
  String get communityFloatingPreviewResizeTooltip => '调整预览大小';

  @override
  String get communityFloatingPreviewMoveHint => '拖动可移动预览，也可以使用 Alt + 方向键。';

  @override
  String get communityFloatingPreviewCompactHint => '打开详情即可查看此作品。';

  @override
  String communityAuthorWorksCount(int count) {
    return '$count件作品';
  }

  @override
  String communityAuthorFollowerCount(int count) {
    return '$count位粉丝';
  }

  @override
  String communityAuthorFollowingCount(int count) {
    return '关注$count人';
  }

  @override
  String get communityFollowNotificationsTooltip => '通知';

  @override
  String get communityFollowNotificationsEmpty => '暂无通知';

  @override
  String get communityFollowNotificationsSignInRequired =>
      '请使用 Google 账号登录，查看作品广场通知。';

  @override
  String get communityNoWorksMessage => '暂无作品';

  @override
  String get communityFavoriteAuthorFollow => '关注';

  @override
  String get communityFavoriteAuthorFollowing => '已关注';

  @override
  String get communityFavoriteAuthorsEmptyTitle => '暂无关注的作者';

  @override
  String get communityFavoriteAuthorsEmptyBody =>
      '在喜欢的作者页面点击“关注”，即可在此查看该作者的最新作品。';

  @override
  String get communityRepostCount => '推荐';

  @override
  String get communityViewCount => '播放量';

  @override
  String get communityLikeCount => '点赞';

  @override
  String get communityCommentCount => '评论';

  @override
  String get communityCountsFetching => '加载中';

  @override
  String get communityRepostButton => '推荐';

  @override
  String get communityRepostButtonShort => '推荐';

  @override
  String get communityRepostedButton => '已推荐';

  @override
  String get communityRepostedButtonShort => '已推荐';

  @override
  String communityRepostedByBadge(String name) {
    return '$name推荐了';
  }

  @override
  String get communityAuthorSortPosted => '投稿时间';

  @override
  String get communityAuthorTabWorks => '作品';

  @override
  String get communityAuthorTabBookmarks => '收藏';

  @override
  String get communityAuthorTabReposts => '推荐';

  @override
  String get communityBookmarksHiddenMessage => '收藏的作品尚未加载，或目前未公开';

  @override
  String get communityBookmarksEmptyMessage => '暂无收藏的作品';

  @override
  String get communityShortsBadge => '竖屏';

  @override
  String get communityLandscapeBadge => '横屏';

  @override
  String get communityShowPortraitWorks => '查看竖屏作品';

  @override
  String get communityShowLandscapeWorks => '查看横屏作品';

  @override
  String get communityNoPortraitWorksHere => '此列表中没有竖屏作品';

  @override
  String get communityNoLandscapeWorksHere => '此列表中没有横屏作品';

  @override
  String get communityVideoTypeFilterTooltip => '按视频类型筛选';

  @override
  String get communityVideoTypeFilterAll => '综合';

  @override
  String get communityVideoTypeFilterShortOnly => '仅竖屏';

  @override
  String get communityVideoTypeFilterLongOnly => '仅横屏';

  @override
  String get communityShortsModeExitTooltip => '退出竖屏模式';

  @override
  String get communityShortsPrevious => '上一个作品';

  @override
  String get communityShortsNext => '下一个作品';

  @override
  String get pixelColorModeLabel => '配色方式';

  @override
  String get pixelColorModeNone => '不限制颜色';

  @override
  String get pixelColorModePalette => '从调色板选择';

  @override
  String get pixelColorModeExplicit => '指定颜色';

  @override
  String get pixelColorModeCount => '指定颜色数';

  @override
  String get pixelColorChipDeleteTooltip => '删除该颜色';

  @override
  String get pixelColorChipAddButton => '添加颜色';

  @override
  String get pixelArtPaletteNameRequiredError => '请输入调色板名称';

  @override
  String get pixelArtPaletteEditTitle => '编辑调色板';

  @override
  String get pixelArtPaletteAddTitle => '添加调色板';

  @override
  String get pixelArtPaletteNameLabel => '调色板名称';

  @override
  String get pixelArtPalettePickerTitle => '选择调色板';

  @override
  String get pixelArtPalettePickerEmpty => '还没有已保存的调色板。点击“添加”创建一个。';

  @override
  String get pixelArtPalettePickerApplyButton => '应用';

  @override
  String get storageScreenTitle => '释放空间';

  @override
  String get storageDeviceChartTitle => '设备存储空间';

  @override
  String get storageBreakdownChartTitle => 'NIARIM 明细';

  @override
  String get storageActionsTitle => '整理';

  @override
  String get storageCalculating => '正在计算…';

  @override
  String get storageBreakdownLoadFailed => '无法计算明细';

  @override
  String get storageBreakdownIncomplete => '部分数据无法读取，显示的容量可能少于实际用量';

  @override
  String get storageBreakdownEmpty => '还没有数据。创建项目后，这里会显示明细。';

  @override
  String get storageDeviceSpaceUnavailable => '无法获取设备存储空间';

  @override
  String get storageCategoryNiarimTotal => 'NIARIM';

  @override
  String get storageCategoryOtherApps => '其他';

  @override
  String get storageCategoryFree => '剩余空间';

  @override
  String get storageCategoryMaterials => '素材';

  @override
  String get storageCategoryProjectData => '项目数据';

  @override
  String get storageCategoryExports => '已导出文件';

  @override
  String get storageCategoryCustomAssets => '自定义资源和语音模型';

  @override
  String get storageCategoryCache => '缓存';

  @override
  String get storageCategoryTrash => '回收站';

  @override
  String get storageClearCacheButton => '清除缓存';

  @override
  String get storageRemoveUnusedMaterialsButton => '批量删除未使用素材（所有项目）';

  @override
  String storageRemoveUnusedMaterialsConfirmBody(int count, String size) {
    return '要删除 $count 个未使用的素材（$size）吗？此操作无法撤销。';
  }

  @override
  String get storageNoUnusedMaterials => '没有未使用的素材。';

  @override
  String get storageEmptyTrashButton => '清空回收站';

  @override
  String storageEmptyTrashKeptUnreadFolders(String retry) {
    return '未清空回收站。包含无法加载的项目的文件夹在加载之前无法删除。请在主页点击“$retry”重新加载。';
  }

  @override
  String get storageOrganizeProjectsButton => '整理项目';

  @override
  String get storageEraseAllButton => '删除全部数据（初始化）';

  @override
  String storageClearCacheDoneSnackbar(String size) {
    return '已清除 $size 缓存';
  }

  @override
  String fileSizeBytes(String size) {
    return '$size B';
  }

  @override
  String fileSizeKilobytes(String size) {
    return '$size KB';
  }

  @override
  String fileSizeMegabytes(String size) {
    return '$size MB';
  }

  @override
  String fileSizeGigabytes(String size) {
    return '$size GB';
  }

  @override
  String fileSizeTerabytes(String size) {
    return '$size TB';
  }

  @override
  String get storageEraseAllConfirmTitle => '要删除全部数据吗？';

  @override
  String get storageEraseAllConfirmBody =>
      '将NIARIM恢复到刚安装时的状态，并从启动页重新启动。此操作无法撤销。';

  @override
  String get storageEraseAllErasedTitle => '将删除';

  @override
  String get storageEraseAllErasedItems =>
      '项目和素材（包括回收站、存档和自动保存）\n导出的文件\n自制的画笔、网点、图章、调色盘、主题、字体和自动操作\n所有设置（同时退出Google账号）';

  @override
  String get storageEraseAllKeptTitle => '将保留';

  @override
  String get storageEraseAllKeptItems =>
      '欧泊、任务和Premium订阅（保留在Google账号中，使用同一账号登录即可恢复）\n发布到作品广场的作品\n分享到其他应用的文件，以及以前导出到共享文件夹的文件';

  @override
  String get storageEraseAllConfirmWord => '删除';

  @override
  String storageEraseAllConfirmPrompt(String word) {
    return '请输入“$word”以确认';
  }

  @override
  String get storageEraseAllInProgress => '正在删除全部数据…';

  @override
  String get storageEraseAllDoneSnackbar => '已删除全部数据，请重启应用。';

  @override
  String get homeDrawerStorage => '释放空间';

  @override
  String get helpStorageTitle => '释放空间';

  @override
  String get helpStorageDesc =>
      '以饼图查看NIARIM在设备上占用的容量，以及NIARIM内部（项目、素材、已导出文件、自制画笔/网点/图章/字体、缓存、回收站）的详细占比。可以清除缓存、批量删除所有项目中的未使用素材、清空回收站、整理项目，或删除全部数据（初始化）。';

  @override
  String get helpWidgetSettingsTitle => '主屏幕小组件';

  @override
  String get helpWidgetSettingsDesc =>
      '可放置在手机主屏幕上的三种小组件（“启动页”／“创作作品”／“作品广场”）的设置。添加小组件本身需要长按主屏幕进行，应用内没有添加按钮。三种小组件都可以从“跟随应用主题”“选择颜色”“选择作品”中选择外观。“选择颜色”可以指定背景色以及文字与图标颜色。“选择作品”使用与项目标签页相同的排序、显示方式、搜索和星标筛选，选好作品后还可以在带播放控件的预览中选择要显示的具体帧。 主屏幕小部件是Android版功能，Windows版没有。';

  @override
  String get colorPickerImportPaletteTooltip => '导入调色板';

  @override
  String get colorPickerSharePaletteTooltip => '分享';

  @override
  String get colorPickerShareViaFile => '以文件分享';

  @override
  String colorPickerShareFailedSnackbar(String error) {
    return '分享失败：$error';
  }

  @override
  String get colorPickerShareViaQr => '以二维码分享';

  @override
  String get qrShareTooLargeHint => '包含图片或数据量过大的素材无法通过二维码分享，请使用文件分享。';

  @override
  String get colorPickerImportViaFile => '从文件选择';

  @override
  String colorPickerImportFailedSnackbar(String error) {
    return '导入失败：$error';
  }

  @override
  String get colorPickerImportViaQr => '粘贴二维码文本';

  @override
  String get qrImportFailedError => '导入失败，请确认文本是否正确。';

  @override
  String get qrImportHint => '请用标准相机应用扫描对方设备上显示的二维码，然后将复制的文本粘贴到此处。';

  @override
  String get qrImportFieldHint => '粘贴扫描到的文本';

  @override
  String get qrImportPasteButton => '从剪贴板粘贴';

  @override
  String get qrImportSubmitButton => '导入';

  @override
  String get qrShareHint => '用标准相机应用扫描此二维码即可复制文本。请在对方设备上使用“导入”粘贴复制的文本。';

  @override
  String get qrShareCopiedSnackbar => '已复制文本';

  @override
  String get qrShareCopyButton => '复制文本';

  @override
  String get toolbarItemBlur => '高斯模糊';

  @override
  String get toolbarItemMosaic => '马赛克';

  @override
  String get toolbarFingerSubtoolWarp => '弯曲';

  @override
  String get brushSettingsEdgeJitterTitle => '边缘渗色';

  @override
  String get filterNameInkPool => '积墨';

  @override
  String get filterInkPoolColor => '颜色';

  @override
  String get filterInkPoolRange => '范围';

  @override
  String get filterInkPoolCenterWidth => '中央宽度';

  @override
  String get filterInkPoolMaxAngle => '最大角度';

  @override
  String get filterInkPoolMaxAngleHint =>
      '线条以此角度或更小角度相交的夹角内侧会积墨（90°为锐角和直角，180°也包括钝角）。';

  @override
  String filterInkPoolLayerNameSuffix(String name) {
    return '$name（积墨）';
  }

  @override
  String get filterCanvasEyedropperTooltip => '从画布选取颜色';

  @override
  String get filterInkPoolEyedropperHint => '点击画布选择积墨颜色';

  @override
  String get filterOutlineEyedropperHint => '点击画布选择描边颜色';

  @override
  String get filterNameAutoLineart => '自动线稿';

  @override
  String get filterAutoLineartRoughWidth => '草稿线宽';

  @override
  String get filterAutoLineartOutputWidth => '线稿宽度';

  @override
  String get filterAutoLineartTaperLength => '收笔长度';

  @override
  String get filterAutoLineartTaper => '起笔收笔';

  @override
  String get filterAutoLineartSmoothing => '平滑修正';

  @override
  String filterAutoLineartLayerNameSuffix(String name) {
    return '$name（自动线稿）';
  }

  @override
  String get customAutomationTitle => '自动操作';

  @override
  String get customAutomationAdd => '新建自动操作';

  @override
  String get customAutomationNewTitle => '新自动操作';

  @override
  String get customAutomationNameLabel => '名称';

  @override
  String get customAutomationStartRecording => '开始记录操作';

  @override
  String get customAutomationStopRecording => '停止记录';

  @override
  String get customAutomationRunConfirmTitle => '要执行吗？';

  @override
  String get customAutomationCurrentFrame => '在当前帧执行';

  @override
  String get customAutomationAllFrames => '在所有帧执行';

  @override
  String get customAutomationYes => '是';

  @override
  String get customAutomationNo => '否';

  @override
  String get customAutomationRenameTitle => '重命名';

  @override
  String get customAutomationDeleteTitle => '删除此自动操作吗？';

  @override
  String get customAutomationImport => '导入自动操作';

  @override
  String get customAutomationExport => '分享 / 导出自动操作';

  @override
  String get customAutomationRerecord => '重新记录';

  @override
  String get customAutomationImportInvalid => '无法导入此自动操作文件';

  @override
  String get customAutomationEmpty => '没有已记录的自动操作';

  @override
  String customAutomationStepCount(int count) {
    return '$count 个步骤';
  }

  @override
  String get customAutomationStopConfirmTitle => '要停止注册此自动操作吗？';

  @override
  String get customAutomationStopConfirmContinue => '继续';

  @override
  String get customAutomationReviewHint => '保存前可调整顺序或删除步骤';

  @override
  String get customAutomationNoRecordedSteps => '没有记录任何操作';

  @override
  String get customAutomationCanvasStep => '画布操作';

  @override
  String get customAutomationTimelineStep => '时间轴操作';

  @override
  String get customAutomationBackToRecording => '返回记录';

  @override
  String get customAutomationStopConfirmStop => '停止';

  @override
  String get filterNameVhsNoise => 'VHS 噪点';

  @override
  String get filterNameMosaic => '马赛克';

  @override
  String get filterNameGenericNoise => '噪点';

  @override
  String get filterVhsNoiseStrength => '噪点';

  @override
  String get filterVhsScanlineStrength => '扫描线';

  @override
  String get filterVhsColorBleed => '色彩溢出';

  @override
  String get filterVhsTracking => '跟踪抖动';

  @override
  String get timelineEffectTypeVhsNoise => 'VHS 噪点';

  @override
  String get customAutomationSpecifiedFrames => '在指定帧执行';

  @override
  String get customAutomationFrameFrom => '起始帧';

  @override
  String get customAutomationFrameTo => '结束帧';

  @override
  String get customAutomationFrameRangeInvalid => '请输入有效的帧范围。';

  @override
  String get customAutomationRunAction => '运行';

  @override
  String get customAutomationFavoriteAction => '加星标';

  @override
  String get customAutomationUnfavoriteAction => '取消星标';

  @override
  String get brushSettingsStrokeSection => '笔触';

  @override
  String get brushSettingsEffectsSection => '描边、折叠与重复';

  @override
  String get brushSettingsPressureOnSection => '笔压开启';

  @override
  String get brushSettingsPressureOffSection => '笔压关闭';

  @override
  String get brushSettingsWeakPressureLabel => '弱';

  @override
  String get brushSettingsStrongPressureLabel => '强';

  @override
  String get helpCustomAutomationTitle => '自定义自动操作（操作录制）';

  @override
  String get helpCustomAutomationDesc =>
      '将在画布或时间轴上进行的受支持操作录制为命名步骤，以便重复执行。从“自动操作”中新建自动操作并开始录制，停止后可在检查界面中调整步骤顺序或删除步骤，再进行保存。已保存的自动操作可以重命名、重新录制、删除、仅筛选星标项，还能以JSON文件导出和导入。仅包含画布操作且全部录制于同一帧的自动操作，可在执行时选择当前帧、指定帧范围或所有帧。时间轴自动操作以及跨越多帧的录制不会显示帧范围选项。 录制·运行已保存的自动操作需要Premium或有效的自动操作特典。特典到期后，已保存的自动操作仍保留，但再次运行需要有效的特典。';

  @override
  String get tipsOfficialAutomationPresetsTitle => '按自己的需要调整官方自动操作预设';

  @override
  String get tipsOfficialAutomationPresetsDesc =>
      '“线稿制作（数字）”是把从自动线稿到积墨的处理汇总在一起的预设。\n在确认界面中可以调整步骤顺序或删除步骤，重新录制时可以追加操作。\n编辑前先导出设置，就能放心地恢复到原来的状态。\n“线稿提取（模拟）”按色调调整→二值化→按明度透明化的顺序处理。\n“线稿颜色描线”会把下方的填色取到线稿中，再通过模糊、复制、合并和颜色描线调整，让线条融入比相邻填色更深的颜色。 官方预设也是自动操作，运行或编辑需要Premium或有效的自动操作特典。';

  @override
  String get tipsTexturePrismVhsTitle => '在复制图层上尝试质感、棱镜和VHS';

  @override
  String get tipsTexturePrismVhsDesc =>
      '质感变换滤镜可从极光全息、采样金、白金银、流光珍珠、极光粉彩或暗色彩虹开始，再调整亮度和饱和度。棱镜用模糊量和虹彩方向制作光带；VHS噪点将噪点、饱和度、亮度和对比度结合成旧磁带效果。在复制图层上逐个尝试便于比较；给满意的设置加星标可更快复用。质感变换的“自动立体”默认关闭，颜色随原画的明暗变化，阴影保持原样；开启后会根据形状自动添加立体感和阴影。';

  @override
  String get customAutomationExecutionFailed => '无法完成自动操作。请检查设置和目标图层。';

  @override
  String get brushLateralRepeat => '横向重复';

  @override
  String get brushLateralRepeatCount => '重复数量';

  @override
  String get brushLateralRepeatSpacing => '横向间距';

  @override
  String get brushOutline => '描边';

  @override
  String get brushOutlineWidth => '描边宽度';

  @override
  String get brushOutlineColor => '描边颜色';

  @override
  String get brushOutlineColorPicker => '颜色选择器';

  @override
  String get brushOutlineEyedropper => '吸管';

  @override
  String get brushOutlineKeepOverlap => '保持重叠';

  @override
  String get brushOutlineKeepOverlapHelp =>
      '开启时，笔画重叠处也会描边。关闭时，重叠处既不描边也不画折返线，只描整体的外围。';

  @override
  String get brushOutlineAccent => '强弱';

  @override
  String get brushOutlineAccentWidth => '顶点处的描边宽度';

  @override
  String get brushOutlineAccentHelp =>
      '朝笔画中每段曲线的顶点加粗描边：曲线的起点和终点保持描边宽度，到顶点逐渐变为此宽度（压感和起收笔不会改变描边的宽度，因此用它来表现描边的强弱）。抬起笔时生效。';

  @override
  String get brushFold => '折叠模式';

  @override
  String get brushFoldCurveStart => '折返线的弯曲起点';

  @override
  String get brushFoldLength => '折返长度';

  @override
  String get brushFoldMode => '折叠类型';

  @override
  String get brushFoldModeWaveTopView => '波浪俯视';

  @override
  String get brushFoldModeWaveLowAngle => '波浪仰视';

  @override
  String get brushFoldModeCurlRight => '右卷';

  @override
  String get brushFoldModeCurlLeft => '左卷';

  @override
  String get brushFoldModeCrescent => '月牙卷';

  @override
  String get helpBrushFoldTitle => '画笔折返';

  @override
  String get helpBrushFoldDesc =>
      '在画笔设置中开启“描边”后即可使用“折叠模式”。关闭时与普通描边笔的绘制完全相同。开启后，描边笔的线条本身会根据所画笔画的方向和弯曲而折叠、卷曲；它不会自动生成波浪。每个弯曲处都会出现一条从内侧轮廓分出、弯曲后渐渐消失的折返线。若笔画持续朝同一方向转动，每转270°会加入一条较含蓄的折返线。折叠类型有5种。“波浪俯视”让先画的一侧在前，“波浪仰视”让后画的一侧在前。“右卷”按照朝笔画前进方向右侧卷入的方式决定前后，“左卷”则朝左侧；依据的是所画方向而不是屏幕方向。“月牙卷”会沿着所画的C形曲线整理成相连的月牙形。“折返长度”调整折返线的长度（与画笔大小联动），“折返角度”调整跟随笔画弯曲的强度（50%时自然联动），“折返线的弯曲起点”调整材质看起来的厚度（0%时从分叉处立即弯曲）。描边笔的笔压以及入笔与收笔只改变包括描边在内的整体形状，描边线的粗细和颜色都不会改变。关闭“描边”中的“保持重叠”后，重叠的笔画在交界处不描边而连成一体（重叠处也不画折返线），只描整体的外围。开启“描边”中的“强弱”后，描边线会朝笔画中每段曲线的顶点变粗（曲线的起点和终点保持描边宽度，到顶点逐渐变为“顶点处的描边宽度”，抬起笔时生效）。';

  @override
  String get tipsBrushFoldTitle => '选择头发折返时显示在前的部分';

  @override
  String get tipsBrushFoldDesc =>
      '开启描边和折叠模式后，先用初始设置画一条平缓的S形试试。要让先画的一侧在前就选“波浪俯视”，让后画的一侧在前则选“波浪仰视”。表现卷入时，比较朝前进方向右侧卷的“右卷”和朝左侧卷的“左卷”更容易决定。连续画C形曲线时，用“月牙卷”整理月牙的连接。每种类型都使用你所画的弯曲，直线不会自动变成波浪。折返线太短就调高“折返长度”，弯曲不足就调高“折返角度”，想让头发或丝带显得更薄时就调高“折返线的弯曲起点”。关闭折叠模式即可回到普通笔画。';

  @override
  String get tipsFourPanelBrushTitle => '四格漫画画笔×直线标尺快速绘制分格';

  @override
  String get tipsFourPanelBrushDesc =>
      '四格漫画画笔沿笔画排列细线方框。画笔大小同时控制分格大小与间距。打开直线标尺即可绘制水平或垂直的整齐分格。';

  @override
  String get canvasSelectionReferenceWorkingLayer => '仅工作图层';

  @override
  String get canvasSelectionReferenceVisibleLayers => '所有可见图层';

  @override
  String get brushTipSettingsTitle => '笔尖与图像素材';

  @override
  String get brushTipShapeLabel => '笔尖形状';

  @override
  String get brushTipRound => '圆形';

  @override
  String get brushTipSquare => '空心方形';

  @override
  String get brushTipHexagon => '六边形';

  @override
  String get brushTipChain => '链环';

  @override
  String get brushTipBallChain => '珠链';

  @override
  String get brushTipRelativeSpacing => '间距随粗细缩放';

  @override
  String get brushTipSpacingRatio => '间距／粗细';

  @override
  String get brushChainAspect => '链环纵横比';

  @override
  String get brushChainThickness => '链环粗细';

  @override
  String get brushNibFlat => '扁平笔尖';

  @override
  String get brushNibAngle => '笔尖角度';

  @override
  String get brushImagesAdd => '添加图像';

  @override
  String get brushImageInkLabel => '图像绘制区域';

  @override
  String get brushImageInkDark => '深色部分';

  @override
  String get brushImageInkLight => '浅色部分';

  @override
  String get brushImageInkAlpha => '不透明部分';

  @override
  String get brushImageInkHelp => '以当前颜色绘制所选区域。可添加多张图像，每次笔画切换素材。';

  @override
  String get brushImageOrderLabel => '素材切换';

  @override
  String get brushImageOrderRandom => '随机';

  @override
  String get brushImageOrderSequential => '按顺序';

  @override
  String get brushImageOrderRandomPerStamp => '每次落点随机';

  @override
  String get brushImageMoveUp => '上移';

  @override
  String get brushImageMoveDown => '下移';

  @override
  String get brushImageRemove => '移除素材';

  @override
  String get filterNoiseStyle => '噪点类型';

  @override
  String get filterNoiseColor => '彩色噪点';

  @override
  String get filterNoiseSeed => '图案种子';

  @override
  String get communityContentFilterTitle => '显示筛选';

  @override
  String get communityNotificationSettingsTitle => '通知设置';

  @override
  String get communityHideGenerativeAiImageVideo => '隐藏包含生成式 AI 图像或视频的作品';

  @override
  String get communityMutedWords => '隐藏标题关键词';

  @override
  String get communityMutedWordsHint => '隐藏标题中包含这些文字的作品（不检查作者名称和标签）。请逐条添加或编辑。';

  @override
  String get communityMutedTags => '隐藏标签';

  @override
  String get communityMutedTagsHint => '隐藏作品广场中标签匹配的作品。请逐条添加标签，无需输入 #。';

  @override
  String get communityMuteAddNew => '新增';

  @override
  String get communityScrollToTop => '返回顶部';

  @override
  String get communityPostPeriodTitle => '投稿日期';

  @override
  String get communityDurationFilterTitle => '视频时长';

  @override
  String get communitySavedSearches => '已保存的搜索';

  @override
  String get communitySignInPromptTitle => '使用 Google 账号登录';

  @override
  String get communitySignInPromptBody => '发布和管理作品、关注作者、收藏及举报内容需要关联 Google 账号。';

  @override
  String get communitySignInPromptConnect => '关联 Google 账号';

  @override
  String get communitySignInUnavailable => '无法使用 Google 登录，因此无法开始关联。';

  @override
  String get communitySaveSearch => '保存当前搜索';

  @override
  String get communitySavedSearchName => '搜索名称';

  @override
  String get communitySavedSearchLimit => '最多保存10条搜索条件';

  @override
  String get communitySavedSearchEmpty => '暂无保存的搜索';

  @override
  String get communityDurationAny => '不限时长';

  @override
  String get communityDurationUpTo => 'N分钟以内（滑块）';

  @override
  String get communityDurationRange => 'N至N分钟（数字输入）';

  @override
  String communityDurationUpToMinutes(int count) {
    return '$count分钟以内';
  }

  @override
  String get communityDurationMinimum => '最短（分钟）';

  @override
  String get communityDurationMaximum => '最长（分钟）';

  @override
  String get communityTagExactMatch => '搜索词完全匹配（关闭后部分匹配）';

  @override
  String get communityMinimumViews => '观看次数';

  @override
  String get communityMinimumBookmarks => '收藏数';

  @override
  String get communityPostPeriodAll => '全部时间';

  @override
  String get communityPostPeriodToday => '今天';

  @override
  String get communityPostPeriodWeek => '本周';

  @override
  String get communityPostPeriodMonth => '本月';

  @override
  String get communityPostPeriodYear => '今年';

  @override
  String get communityPostPeriodCustom => '自定义日期';

  @override
  String get communityPostPeriodChooseRange => '选择日期范围';

  @override
  String get communityMutedAuthors => '已隐藏的创作者';

  @override
  String get communityMutedAuthorsEmpty => '没有已隐藏的创作者';

  @override
  String get communityUnmuteAuthor => '重新显示此创作者';

  @override
  String get communityMyWorksManagementHeading => '作品管理';

  @override
  String get communityWorkTagsTitle => '作品标签管理';

  @override
  String get communityWorkTagsHint => '可添加、编辑或删除标签。锁定后其他用户无法修改。编辑或删除前请先解锁。';

  @override
  String get communityWorkEditTag => '编辑标签';

  @override
  String get communityWorkTagChangeFailed => '无法更改标签';

  @override
  String get communityWorkTagNgWordsTitle => '标签屏蔽词';

  @override
  String communityWorkTagNgWordsHint(int max) {
    return '包括您本人在内，任何人都不能给这部作品添加包含已登记词语的标签，也不能通过改名变成这样的标签。登记时，已经添加的符合条件的标签（包括已锁定的）也会被移除。列表只对您显示。每部作品最多$max个。';
  }

  @override
  String get communityWorkTagNgWordsEmpty => '没有屏蔽词';

  @override
  String get communityAddTagNgWordButton => '添加屏蔽词';

  @override
  String get communityAddTagNgWordDialogTitle => '添加屏蔽词';

  @override
  String get communityAddTagNgWordDialogHint => '输入不想出现在标签中的词语';

  @override
  String get communityRemoveTagNgWordTooltip => '删除屏蔽词';

  @override
  String get communityRemoveTagNgWordConfirm => '真的要删除这个屏蔽词吗？';

  @override
  String get communityWorkTagNgWordChangeFailed => '无法更改屏蔽词';

  @override
  String get communityErrorTagNgWordBlocked => '这部作品不能使用该标签。请换一个标签。';

  @override
  String get communityErrorOperatorNgBlocked => '其中包含不能使用的表述。请修改内容。';

  @override
  String communityErrorTagNgWordLimitExceeded(int max) {
    return '每部作品最多可设置$max个标签屏蔽词。';
  }

  @override
  String get communityContainsGenerativeAiImageVideo => '包含生成式 AI 图像或视频';

  @override
  String get communityContainsGenerativeAiImageVideoHelp =>
      '作品中的图像或视频使用生成式 AI 制作时请开启。语音合成软件不属于此项范围。';

  @override
  String get communityAiImageVideoUpdateFailed =>
      '无法更改“包含生成式 AI 图像或视频”。请检查连接后重试。';

  @override
  String get communityRetry => '重试';

  @override
  String get communityPlazaLoading => '正在加载作品…';

  @override
  String get communityPlazaLoadFailedTitle => '无法加载作品';

  @override
  String get communityPlazaLoadFailedBody => '请检查网络后重试。';

  @override
  String get communityPlazaEmptyTitle => '还没有作品';

  @override
  String get communityPlazaEmptyBody => '发布用NIARIM制作的动画后，作品会显示在这里。';

  @override
  String get communityReloadTooltip => '刷新';

  @override
  String get communityGoogleSignInNotConfigured => '尚未关联 Google 账号';

  @override
  String get communityGoogleAccountBusy => '正在处理其他Google账号操作，请完成后重试。';

  @override
  String get communityMyWorksTitle => '我的投稿';

  @override
  String get communityMyWorksViewAuthorPage => '查看我的作品列表页';

  @override
  String get communityMyWorksAccountRequired => '请连接 Google 账号后查看作品列表';

  @override
  String get communityMyWorksSettingsTitle => '作品设置';

  @override
  String get communityMyWorksPublishInNiarim => '在作品广场公开';

  @override
  String get communityMyWorksOpenYoutubeStudio => '在 YouTube Studio 中管理视频';

  @override
  String get communityMyWorksYoutubeStudioHelp =>
      'YouTube 的标题、说明、公开范围、缩略图等可在“YouTube 视频设置”中更改。视频的删除和其他设置请在 YouTube Studio 中进行。YouTube 的公开范围与是否在作品广场公开相互独立。但如果在 YouTube 上删除视频或将其设为私享，该作品也会从作品广场中隐藏（在 YouTube Studio 中更改时通常在一天内）。在作品广场公开的作品，在 YouTube 上恢复为公开或不公开列出后，会重新显示在作品广场中。在作品广场公开的作品，如果在 YouTube 上删除其视频，该作品也会在几天内从作品广场中删除，且无法恢复。要将作品从作品广场撤下，请关闭“在作品广场公开”。';

  @override
  String get communityWorkYoutubeSettingsTitle => 'YouTube 视频设置';

  @override
  String get communityWorkYoutubeSettingsRowHelp =>
      '可更改 YouTube 的标题、说明、公开范围、缩略图等。';

  @override
  String get communityWorkYoutubeSettingsNoPermission =>
      '无法更改此视频的设置。请使用发布时的 Google 账号登录，并在 Google 页面上允许编辑 YouTube 视频。';

  @override
  String get communityWorkYoutubeSettingsNotFound =>
      '在 YouTube 上找不到此视频。请确认是否使用发布时的 Google 账号登录。';

  @override
  String get communityWorkYoutubeSettingsRejected =>
      'YouTube 未接受这些设置。请检查标题、说明和发布时间。';

  @override
  String communityWorkYoutubeSettingsQuota(String date, String time) {
    return '今天无法再更改 YouTube 设置。$date $time起可再次更改。';
  }

  @override
  String get communityWorkYoutubeSettingsLoadFailed => '无法从 YouTube 读取视频设置。';

  @override
  String get communityWorkYoutubeSettingsSaveFailed => '无法将设置保存到 YouTube，请重试。';

  @override
  String get communityWorkYoutubeSettingsSaved => '已保存 YouTube 视频设置';

  @override
  String get communityWorkYoutubeSettingsSavedLater =>
      '已保存 YouTube 视频设置。作品广场将在一天内更新。';

  @override
  String get communityWorkYoutubeSettingsThumbnailFailed => '视频设置已保存，但无法更改缩略图。';

  @override
  String get communityWorkYoutubeSettingsScheduleOnlyPrivate =>
      '只有在 YouTube 上从未公开过的私享视频才能指定发布时间。';

  @override
  String get communityWorkYoutubeSettingsThumbnailNote =>
      '保存后，所选图片将成为 YouTube 缩略图。';

  @override
  String get communityMyWorksYoutubeOpenFailed => '无法打开 YouTube Studio';

  @override
  String communityMyWorksOperationFailed(String reason) {
    return '操作失败：$reason';
  }

  @override
  String get communityMyWorksBulkPublish => '批量公开';

  @override
  String get communityMyWorksBulkHide => '批量隐藏';

  @override
  String communityMyWorksBulkResult(int success, int failed) {
    return '完成：$success / 失败：$failed';
  }

  @override
  String get communityMyWorksAccountNotConnected => '未连接Google账号';

  @override
  String get communityMyWorksAddAccount => '关联 Google 账号';

  @override
  String get communityMyWorksSwitchAccount => '切换或添加Google账号';

  @override
  String get communityMyWorksLoading => '正在加载投稿…';

  @override
  String communityMyWorksLoadFailed(String reason) {
    return '无法加载我的投稿。$reason';
  }

  @override
  String communityAccountSwitchFailed(String reason) {
    return '无法切换Google账号。$reason';
  }

  @override
  String communitySignInFailed(String reason) {
    return '无法使用Google账号登录。$reason';
  }

  @override
  String get communityMyWorksDeletedCannotPublish =>
      '已从YouTube删除的视频无法在作品广场重新公开';

  @override
  String get communityMyWorksStatusDeletedOnYoutube => '已从YouTube删除 • 无法重新公开';

  @override
  String get communityMyWorksStatusGoneOnYoutube =>
      '在YouTube上找不到 • 几天后将从作品广场消失';

  @override
  String get communityMyWorksGoneOnYoutubeNotice =>
      '在YouTube上找不到该视频。几天后作品将从作品广场消失。';

  @override
  String get communityMyWorksStatusYoutubePrivate =>
      '在作品广场公开中 • 因YouTube视频设为私享，暂时隐藏';

  @override
  String get communityMyWorksStatusHiddenYoutubePrivate =>
      '在作品广场非公开 • YouTube也设为私享';

  @override
  String get communityVisibilityPublishedBadge => '公开中';

  @override
  String communityYoutubeVideoIdLabel(String videoId) {
    return 'YouTube视频ID：$videoId';
  }

  @override
  String get communityPostTitleLabel => '标题';

  @override
  String get communityPostPickVideo => '选择视频';

  @override
  String get communityPostVideoHint =>
      '可以从导出到作品列表的视频中选择。尚未导出为视频的项目（包括共享项目）可以在这里导出。';

  @override
  String get communityPostChooseVideoTitle => '选择要发布的视频';

  @override
  String get communityPostExportedVideosHeading => '作品列表中的视频';

  @override
  String get communityPostNoExportedVideos =>
      '作品列表中没有视频。使用“将项目导出为视频”导出后，会显示在这里。';

  @override
  String get communityPostExportProject => '将项目导出为视频';

  @override
  String get communityPostExportProjectDesc => '导出的视频也会保留在作品列表中';

  @override
  String get communityPostChooseProjectTitle => '选择要导出的项目';

  @override
  String get communityPostNoProjects => '没有项目';

  @override
  String get exportUseForPost => '用这个视频发布';

  @override
  String get exportForPostNote => '导出的视频可以直接用于发布。GIF无法上传到YouTube，因此这里不能选择。';

  @override
  String get communityPostOrientationDetected => '已根据视频的宽高比自动选择';

  @override
  String get communityOrientationTitle => '画面方向';

  @override
  String get communityOrientationHelp => '选择作品在作品广场的横屏还是竖屏中显示';

  @override
  String get communityPostOrientationDiffers => '与视频的宽高比不同';

  @override
  String get communityErrorOrientationNotSaved => '无法更改画面方向。请稍后重试。';

  @override
  String get communityPostShowInPlaza => '在作品广场公开';

  @override
  String get communityPostShowInPlazaHelp => '在作品广场是否公开，与YouTube上的公开范围分开管理。';

  @override
  String get communityPostUploadedHeading => '已上传到YouTube';

  @override
  String communityPostUploadedAccount(String email) {
    return 'Google账号：$email';
  }

  @override
  String get communityPostNoReupload => '重试时不会重新上传视频。';

  @override
  String get communityPostDiscardPending => '取消在作品广场登记';

  @override
  String get communityPostDiscardPendingConfirm =>
      '待登记的记录和表单内容将被清除，你将无法在此继续登记此视频。已上传的视频会保留在 YouTube 上。';

  @override
  String get communityPostPendingDiscarded => '已取消待处理的作品广场登记。YouTube上的视频并未删除。';

  @override
  String get communityPostYoutubeSyntheticQuestion =>
      '视频是否含有需要向 YouTube 声明的看起来真实的修改或合成内容？';

  @override
  String get communityPostYoutubeSyntheticHelp =>
      '例如，让真人看起来做了自己没有做过的事，或让从未发生过的事件看起来像真的一样。';

  @override
  String get communityPostYoutubeKidsQuestion => 'YouTube 观看对象设置：这是面向儿童制作的视频吗？';

  @override
  String get communityPostYoutubeKidsHelp => '如果儿童是这部视频的目标人群，请选择“是”。';

  @override
  String get communityPostYoutubeDeclarationsRequired =>
      '请回答 YouTube 关于修改或合成内容和目标人群的两个问题。';

  @override
  String get communityPostYoutubeDeclarationsStudio =>
      '你可以在 YouTube Studio 中查看或更改已上传视频的内容声明和观看对象设置。';

  @override
  String get communityPostSubmitUpload => '上传到YouTube并发布';

  @override
  String get communityPostSubmitRetry => '重试作品广场登记';

  @override
  String communityPostErrorLabel(String message) {
    return '错误：$message';
  }

  @override
  String communityPostDoneSnackbar(String videoId) {
    return '已发布（YouTube视频ID：$videoId）';
  }

  @override
  String communityPostRecoveredSnackbar(String videoId) {
    return '已恢复已发布的作品（YouTube视频ID：$videoId）';
  }

  @override
  String get communityPostStatusPendingRestored =>
      '上次已上传到YouTube的视频仍保留。可以只重试作品广场登记。';

  @override
  String get communityPostStatusPendingUnavailable =>
      '待处理的YouTube视频已被删除或无法找到，无法恢复。请选择新的视频。';

  @override
  String get communityPostStatusRecovered => '已恢复已发布的作品';

  @override
  String get communityPostStatusCompleted => '发布完成';

  @override
  String get communityPostStatusCheckingAccount => '正在确认Google账号…';

  @override
  String get communityPostStatusCheckingRegistration => '正在确认作品广场登记状态…';

  @override
  String get communityPostStatusSyncingAiFlag =>
      '正在同步已发布作品的“包含生成式 AI 图像或视频”设置…';

  @override
  String get communityPostStatusSyncingVisibility => '正在同步已发布作品的公开状态…';

  @override
  String get communityPostStatusUploading => '正在上传到YouTube…';

  @override
  String get communityPostCancelUpload => '取消上传';

  @override
  String get communityPostKeepUploading => '继续上传';

  @override
  String get communityPostCancelUploadConfirm => '要取消上传吗？输入的内容将保留在此页面。';

  @override
  String get communityPostStatusUploadCancelled =>
      '已取消上传。如果上传即将完成，请先在 YouTube Studio 中确认视频，再重试。';

  @override
  String get communityPostStatusRegistering => '已上传到YouTube。正在登记到作品广场…';

  @override
  String get communityPostStatusUploadFailed => '上传失败';

  @override
  String get communityPostStatusRegistrationRetryable =>
      '视频已保存在YouTube上。可以只重试作品广场登记。';

  @override
  String get communityPostStatusRegistrationClosed =>
      '此视频无法在作品广场登记。已上传的视频仍保留在YouTube上。取消登记后即可选择新的视频。';

  @override
  String get communityPostErrorNoVideo => '请选择要发布的视频';

  @override
  String get communityPostErrorNoTitle => '请输入标题';

  @override
  String get communityPostErrorServerNotConfigured => '由于未设置作品广场的服务器，无法发布';

  @override
  String get communityPostErrorPendingVideoUnavailable =>
      '找不到YouTube视频。无法重试此视频的作品广场登记。';

  @override
  String communityPostErrorUploadedByAccount(String email) {
    return '此视频是用$email上传的。请切换到该Google账号后，再重试作品广场登记。';
  }

  @override
  String get communityPostErrorUploadedByAnotherAccount =>
      '此视频是用其他Google账号上传的。请切换到该账号后，再重试作品广场登记。';

  @override
  String communityPostErrorAccountChanged(String email) {
    return '处理过程中Google账号发生了切换。请切换回$email后重试。';
  }

  @override
  String get communityPostErrorYoutubePermission => '无法获取发布到YouTube的权限';

  @override
  String get communityPostErrorNoVideoId => '未能从YouTube获取视频ID';

  @override
  String get communityShortsEndBehaviorTooltip => '播放结束时的操作';

  @override
  String get communityShortsEndBehaviorLoop => '循环播放当前视频';

  @override
  String get communityShortsEndBehaviorAutoAdvance => '自动滚动到下一个视频';

  @override
  String get communityErrorNetwork => '无法连接。请检查连接后重试。';

  @override
  String get communityErrorSignInRequired => '需要使用Google账号登录。请重新登录后重试。';

  @override
  String get communityErrorForbidden => '你没有执行此操作的权限。';

  @override
  String get communityErrorNotFound => '未找到对象，可能已被删除。';

  @override
  String get communityErrorRateLimited => '请求过于频繁。请稍候再试。';

  @override
  String get apiErrorTooManyActions => '操作过于频繁。请稍候再试。';

  @override
  String get communityErrorServer => '服务器出现问题。请稍后重试。';

  @override
  String get communityErrorGeneric => '出现问题。请重试。';

  @override
  String get fileFailureReasonAccess => '无法读写文件';

  @override
  String get fileFailureReasonFormat => '文件格式不对或已损坏';

  @override
  String get fileFailureReasonOther => '发生了意外的问题';

  @override
  String get fileFailureReasonEncoding => '此设备不具备编码视频所需的功能';

  @override
  String communityErrorTagLimitExceeded(int max) {
    return '每件作品最多可添加$max个标签。';
  }

  @override
  String get communityErrorTagTooLong => '标签过长。请缩短后重试。';

  @override
  String get communityErrorTagUpdateConflict => '其他人同时修改了标签。请重试。';

  @override
  String get communityErrorWorkChanged => '作品已被其他操作更新。请重试。';

  @override
  String get communityErrorVideoNotFound => '找不到YouTube视频。';

  @override
  String get communityErrorVideoNotRecent => '作品广场只能登记刚上传的视频。';

  @override
  String get communityErrorVideoAgeRestricted =>
      '此视频在 YouTube 上设有年龄限制，因此无法发布到作品广场。';

  @override
  String get communityErrorVideoAlreadyRegistered => '此视频已由其他用户登记到作品广场。';

  @override
  String get communityErrorWorkDeleted => '此视频已从作品广场删除，无法重新登记。';

  @override
  String get communityErrorVideoRegistrationConflict =>
      '另一个请求正在同时登记此视频。请刷新我的投稿后重试。';

  @override
  String communityErrorPostQuotaUntil(String date, String time) {
    return '已达到每日发布上限。$date $time起可再次发布。';
  }

  @override
  String get communityErrorPostingSuspended =>
      '由于多次发布违反使用条款的内容，你在作品广场的发布功能已被停用。如有异议，请通过联系表单或电子邮件（support@miranima-studio.com）与我们联系。';

  @override
  String get communityErrorSignInCanceled => '已取消登录。';

  @override
  String get communityErrorGoogleSignIn => '无法完成Google登录。请重试。';

  @override
  String get communityErrorYoutubeUpload => '上传到YouTube失败。请检查连接后重试。';

  @override
  String get communityErrorYoutubeThumbnail =>
      '无法在YouTube上设置缩略图。请选择其他图片，或使用自动缩略图。';

  @override
  String get communityErrorVideoFile => '无法读取视频文件。请重新选择视频。';

  @override
  String get communityErrorUnsupported => '此设备不支持该操作。';

  @override
  String get canvasLassoSnapToLines => '吸附到线条';

  @override
  String get canvasLassoGapTolerance => '线条间隙容差';

  @override
  String get filterBackToList => '返回滤镜列表';

  @override
  String get filterPanelCollapse => '收起面板';

  @override
  String get filterPanelExpand => '展开面板';

  @override
  String get customAutomationShowAll => '显示全部';

  @override
  String get customAutomationFavoritesOnly => '仅显示星标';

  @override
  String get customAutomationBuiltinDraftToLineart => '线稿制作（数字）';

  @override
  String get customAutomationBuiltinAnalogLineart => '线稿提取（模拟）';

  @override
  String get customAutomationBuiltinLineartColorTrace => '线稿颜色描线';

  @override
  String customAutomationStepFrame(int frame) {
    return '转到第 $frame 帧';
  }

  @override
  String get customAutomationStepAddFrame => '添加帧';

  @override
  String customAutomationStepBrushSize(String size) {
    return '画笔粗细 ${size}px';
  }

  @override
  String customAutomationStepBrushOpacity(int opacity) {
    return '画笔不透明度 $opacity%';
  }

  @override
  String customAutomationStepToolStrength(int value) {
    return '工具强度 $value';
  }

  @override
  String customAutomationStepTool(String tool) {
    return '工具：$tool';
  }

  @override
  String customAutomationStepColor(String color) {
    return '绘图颜色 $color';
  }

  @override
  String customAutomationStepFilter(String name) {
    return '应用滤镜：$name';
  }

  @override
  String get customAutomationStepColorsBelowClipped => '将下方填色剪贴到线稿';

  @override
  String get customAutomationStepDuplicateLayer => '复制图层';

  @override
  String get customAutomationStepMergeDown => '与下方图层合并';

  @override
  String get customAutomationStepColorTraceAdjust => '颜色描线调整';

  @override
  String get customAutomationStepVisibleComposite => '用所有可见图层在顶部新建图层';

  @override
  String get brushFoldAngle => '折返角度';

  @override
  String get brushFoldModeHelp => '选择沿笔画折叠的方式。';

  @override
  String get brushFoldLengthHelp => '调整折叠延伸的长度。与画笔大小联动。';

  @override
  String get brushFoldAngleHelp => '调整折叠相对于笔画弯曲的强度。50%时与笔画弯曲自然联动。';

  @override
  String get brushFoldDepartureAngle => '折返线的出发角度';

  @override
  String get brushFoldDepartureAngleHelp => '0°时沿轮廓方向延伸，正值使线条向内倾斜，负值使线条向外倾斜。';

  @override
  String get brushFoldCurveStartHelp => '调整折返线开始弯曲的位置。0%时从起点弯曲，100%时保持直线。';

  @override
  String get filterAutoLineartAddPointTooltip => '添加控制点';

  @override
  String get filterAutoLineartDeletePointTooltip => '删除控制点';

  @override
  String get filterAutoLineartDeletePointConfirm => '要删除此控制点吗？';

  @override
  String get filterPrismDescription => '将参考图层的不透明区域分成6份着色 → 高斯模糊 → 线性减淡';

  @override
  String get filterPrismBlurAmount => '模糊量';

  @override
  String get filterPrismColorDirection => '色彩方向';

  @override
  String get filterFisheyeRadius => '半径';

  @override
  String get filterNameSphereShading => '球体阴影';

  @override
  String get filterSphereModeSeparate => '阴影和光分开';

  @override
  String get filterSphereModeCombined => '合并为一种';

  @override
  String get filterSphereCombinedHint =>
      '用一种混合模式叠加从阴影色到光色的渐变。使用强光时，比中灰暗的颜色会变暗，比中灰亮的颜色会变亮。';

  @override
  String get filterSphereShadowColor => '阴影色';

  @override
  String get filterSphereLightColor => '光色';

  @override
  String get filterSphereShadowBlend => '阴影的混合模式';

  @override
  String get filterSphereLightBlend => '光的混合模式';

  @override
  String get filterSphereBlend => '混合模式';

  @override
  String get filterSphereLightX => '光的位置 X';

  @override
  String get filterSphereLightY => '光的位置 Y';

  @override
  String get filterSphereLightWidth => '光的大小 X';

  @override
  String get filterSphereLightHeight => '光的大小 Y';

  @override
  String get filterSphereLightBlur => '光侧模糊';

  @override
  String get filterSphereShadowBlur => '阴影侧模糊';

  @override
  String get filterSphereCanvasHint =>
      '拖动画布上的＋可移动光，拖动圆形手柄可改变大小。阴影和光只会加在已绘制的地方。';

  @override
  String get filterNameWatercolorBorder => '水彩边界';

  @override
  String get filterWatercolorBorderRange => '范围';

  @override
  String get filterWatercolorBorderBlur => '模糊宽度';

  @override
  String get filterWatercolorBorderDarken => '边缘浓度';

  @override
  String get filterWatercolorBorderColorEdges => '颜色交界处也添加';

  @override
  String get filterWatercolorBorderHint =>
      '颜色只聚集在涂色区域的边缘并加深，就像干了的水彩（直接绘制在工作图层上，边缘以内保持涂色时的样子）。范围：从边缘向内加深到哪里。边缘浓度：边缘聚集的颜色有多浓。模糊宽度：浓淡过渡有多平滑。';

  @override
  String get filterNameMonitor => '显示器风格';

  @override
  String get filterMonitorSize => '像素大小';

  @override
  String get filterMonitorDistance => '观看距离';

  @override
  String get filterMonitorGlow => '光晕';

  @override
  String get filterMonitorVignette => '暗角';

  @override
  String get filterMonitorFlicker => '闪烁';

  @override
  String get filterMonitorHint =>
      '让画面看起来像隔着显示器观看。像素大小：较小时为电脑显示器或电视的细密像素，较大时为演唱会现场大型LED屏幕的圆形光点。观看距离：近时光点与间隙清晰可见，颜色分成红、绿、蓝；远时光点融为一体，明亮处的光扩散得更广。光晕：明亮处的光扩散的程度。暗角：四角变暗的程度。';

  @override
  String get filterMonitorFlickerHint => '明亮的光带缓缓流过画面，亮度轻微闪动。同一帧的画面始终相同。';

  @override
  String get filterNameValue => '明度对齐';

  @override
  String get filterValueTargetLuminance => '基准辉度';

  @override
  String get filterValueAmount => '应用量';

  @override
  String get filterValueDescription =>
      '尽可能保留色相和色彩，将整幅画的辉度对齐到所设定的基准辉度。降低应用量会保留更多原来的辉度，饱和度可以调整色彩的浓淡。';

  @override
  String get filterFisheyeCanvasHint => '拖动画布上的＋可移动中心，拖动圆上的圆形手柄可改变半径。';

  @override
  String get filterCenterX => '中心 X';

  @override
  String get filterCenterY => '中心 Y';

  @override
  String get filterAxisX => 'X 轴';

  @override
  String get filterAxisY => 'Y 轴';

  @override
  String get filterAxisZ => 'Z 轴';

  @override
  String get filterBgBlendAutoLight => '自动估计光源方向';

  @override
  String get filterBgBlendStrength => '融合强度';

  @override
  String get filterBgBlendLightStrength => '主光源强度';

  @override
  String get filterBgBlendShadowStrength => '阴影强度';

  @override
  String get filterBgBlendAmbient => '环境光';

  @override
  String get filterBgBlendBounce => '下方反射光';

  @override
  String get filterBgBlendColorSpill => '局部串色';

  @override
  String get filterBgBlendSoftness => '光线柔和度';

  @override
  String get filterBgBlendSecondary => '辅助光源';

  @override
  String get filterBgBlendMaterialProtection => '材质保护';

  @override
  String get filterBgBlendToneMatch => '匹配背景的明暗与色调';

  @override
  String get filterBgBlendSamplingBand => '环境采样带';

  @override
  String get canvasAutofillCheckView => '自动上色检查显示';

  @override
  String get canvasAutofillCheckNormal => '正常显示';

  @override
  String get canvasAutofillCheckParts => '检查部件区分';

  @override
  String get canvasAutofillCheckSilhouette => '检查剪影';

  @override
  String get canvasBackgroundColorChoices => '白 / 透明 / 其他颜色';

  @override
  String get canvasBackgroundColorHiddenWhileTransparent =>
      '画布以透明显示时，背景色不会出现在画布上（导出时仍会使用）';

  @override
  String get canvasBackgroundTransparent => '透明';

  @override
  String get backgroundColorOther => '其他颜色';

  @override
  String get canvasTimelineModeTooltip => '时间轴模式';

  @override
  String get startupFailedTitle => '无法启动 NIARIM';

  @override
  String get startupFailedBody => '已保存的作品和设置都完好无损。请重试。如果问题反复出现，请复制详细信息并告知开发者。';

  @override
  String get startupFailedRetry => '重试';

  @override
  String get startupFailedRetrying => '正在启动…';

  @override
  String get startupFailedCopyDetails => '复制详细信息';

  @override
  String get startupFailedDetailsCopied => '已复制详细信息';

  @override
  String get startupFailedDetails => '详细信息';

  @override
  String get errorViewTitle => '显示此部分时出错';

  @override
  String get errorViewBody => '正在编辑的数据已保留。请返回上一个界面后重试。将以下内容告知开发者，有助于查明原因。';

  @override
  String get homeWorksLoadFailed => '无法加载导出的作品';

  @override
  String get newProjectCreating => '正在创建…';

  @override
  String get newProjectCreateFailed => '无法保存项目。请检查存储空间和保存位置，然后重试。';

  @override
  String get communityCreatorLabel => '作者';

  @override
  String get communityThresholdAny => '不限';

  @override
  String communityMinimumViewsOption(String count) {
    return '至少 $count 次观看';
  }

  @override
  String communityMinimumBookmarksOption(String count) {
    return '至少 $count 个收藏';
  }

  @override
  String get communityTileSize => '作品卡片大小';

  @override
  String get communityMutedWordsEmpty => '没有隐藏的关键词';

  @override
  String get communityMutedTagsEmpty => '没有隐藏的标签';

  @override
  String get communityMuteShort => '隐藏';

  @override
  String get communityMuteConfirmTitle => '要隐藏这位用户吗？';

  @override
  String get communityMuteConfirmBody => '将不再显示这位用户的作品。';

  @override
  String get communityMuteConfirmAction => '隐藏';

  @override
  String get communityUnmuteConfirmTitle => '要重新显示这位用户吗？';

  @override
  String get communityUnmuteConfirmAction => '重新显示';

  @override
  String get communityMuteNo => '否';

  @override
  String get communityMuteDone => '已隐藏这位用户';

  @override
  String get communityUnmuteDone => '已重新显示这位用户';

  @override
  String communityFollowerMilestone(String count) {
    return '关注者达到 $count 人';
  }

  @override
  String communityBookmarkMilestone(String title, String count) {
    return '作品《$title》的收藏达到 $count 个';
  }

  @override
  String communityNoticeRankingPlaced(
    String title,
    String period,
    String side,
    int place,
  ) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'daily': '每日',
      'weekly': '每周',
      'monthly': '月度',
      'other': '年度',
    });
    String _temp1 = intl.Intl.selectLogic(side, {
      'portrait': '竖屏',
      'other': '横屏',
    });
    return '作品《$title》在$_temp0排行榜（$_temp1）中获得第$place名';
  }

  @override
  String communityNoticeRankingPlacedNoTitle(
    String period,
    String side,
    int place,
  ) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'daily': '每日',
      'weekly': '每周',
      'monthly': '月度',
      'other': '年度',
    });
    String _temp1 = intl.Intl.selectLogic(side, {
      'portrait': '竖屏',
      'other': '横屏',
    });
    return '你的作品在$_temp0排行榜（$_temp1）中获得第$place名';
  }

  @override
  String get communityNoticeRankingPlacedGeneric => '你的作品已进入排行榜';

  @override
  String get communityPushRankingLabel => '排行榜上榜通知';

  @override
  String get communitySearchHistory => '搜索历史';

  @override
  String get communitySearchHistoryEmpty => '暂无搜索历史';

  @override
  String get communityDeleteSavedSearchConfirm => '删除此保存的搜索条件？';

  @override
  String get communitySortLabel => '排序';

  @override
  String get homeTrashOperationFailed => '无法完成操作。请检查存储空间后重试。';

  @override
  String get homeTrashWorking => '正在处理…';

  @override
  String get commonShowExplanation => '显示说明';

  @override
  String get homeViewModeTooltip => '显示方式和大小';

  @override
  String homeMovedToTrashSnackbar(int count) {
    return '已将$count项移至回收站';
  }

  @override
  String get homeUndoAction => '撤销';

  @override
  String homeTrashMoveUndone(int count) {
    return '已从回收站恢复$count项';
  }

  @override
  String homeCutSnackbar(int count) {
    return '已剪切$count项。打开目标位置后，点按屏幕底部工具栏的粘贴。';
  }

  @override
  String homeCopiedSnackbar(int count) {
    return '已复制$count项。打开要粘贴的位置后，点按屏幕底部工具栏的粘贴。';
  }

  @override
  String homePastedSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已粘贴$count项。',
    );
    return '$_temp0';
  }

  @override
  String homePasteUndoneToTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已撤销粘贴。复制的$count项已移至回收站。',
    );
    return '$_temp0';
  }

  @override
  String homePasteUndoneMovedBack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已撤销粘贴，$count项已移回原位置。',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedIntoSelf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count个文件夹无法移入自身或其子文件夹，已保留为剪切状态。',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count项因原作品或文件夹已不存在（已移至回收站或已删除）而无法粘贴。',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedFavorite(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count项是已加星标的作品或文件夹（或含有它们的文件夹），因此未移至回收站。请先取消星标，再重新粘贴。',
    );
    return '$_temp0';
  }

  @override
  String get homePasteToTrashKeepsFavorites =>
      '以下是已加星标的作品或文件夹（或含有它们的文件夹），因此不会移至回收站：';

  @override
  String get homeTrashFolderHoldsFavorite =>
      '含有已加星标作品或文件夹的文件夹无法移至回收站。请先取消其中项目的星标。';

  @override
  String homePasteSkippedFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count项未能粘贴。请检查存储空间后重试。',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedPartial(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count项只粘贴了一部分。请检查列表后重试。',
    );
    return '$_temp0';
  }

  @override
  String get homeCutPendingHint => '已剪切（等待粘贴）';

  @override
  String projectDuplicateName(String name) {
    return '$name（副本）';
  }

  @override
  String projectDuplicateNameNumbered(String name, int number) {
    return '$name（副本 $number）';
  }

  @override
  String projectDuplicatedSnackbar(String name) {
    return '已创建副本：$name';
  }

  @override
  String get homeSelectionOneAtATime => '在此标签页中，一次只能剪切或复制一项。请只选择一项。';

  @override
  String homeTrashCutUnavailable(String restore) {
    return '回收站中的项目无法剪切。要将项目放回原位置，请点击“$restore”。';
  }

  @override
  String get homeTrashCopyOneAtATime => '在回收站中，一次只能复制一项。请只选择一项。';

  @override
  String get homeShareFileNameTaken => '已有同名的共享文件。请换一个名称。';

  @override
  String get homeShareFileRenameFailed => '无法重命名。请重试。';

  @override
  String get homeWorkFileNameTaken => '已有同名的作品文件。请换一个名称。';

  @override
  String get homeDrawerTutorial => '使用方法';

  @override
  String get themeColorAccentText => '强调文字与图标颜色';

  @override
  String get projectDetailNotFoundBackToList => '前往项目列表';

  @override
  String projectListNoMatchTitle(String query) {
    return '没有与“$query”匹配的作品';
  }

  @override
  String get projectListNoMatchNameHint => '正在所有文件夹中按名称搜索，不区分大小写和全角半角。';

  @override
  String get projectListNoMatchTagHint => '正在所有文件夹中按作品标签搜索。';

  @override
  String get projectListClearSearch => '清除搜索';

  @override
  String get projectListNoFavoritesTitle => '这里没有加星标的作品';

  @override
  String get projectListNoFavoritesHint => '在作品或文件夹的菜单中选择“加星标”，即可显示在这里。';

  @override
  String get projectListShowAll => '显示全部';

  @override
  String get projectListEmptyFolderTitle => '此文件夹为空';

  @override
  String projectListNoFavoriteMatchTitle(String query) {
    return '没有与“$query”匹配的星标项目';
  }

  @override
  String get projectListNoFavoritesInFolderTitle => '此文件夹中没有星标项目';

  @override
  String get projectListNoFavoritesOutsideFoldersTitle => '文件夹外没有星标项目';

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

    return '$dateString 创建';
  }

  @override
  String projectListInFolder(String path) {
    return '位于：$path';
  }

  @override
  String get homeProjectsLoadFailed => '无法加载项目';

  @override
  String get homeOutgoingSharesLoadFailed => '无法加载已创建的共享文件';

  @override
  String get settingsErrorLogTitle => '错误记录';

  @override
  String get settingsErrorLogSubtitle => '报告问题时，可以查看并复制应用中发生的错误';

  @override
  String get errorLogHint => '按从新到旧的顺序显示打开应用后发生的最多20条错误。电子邮件地址和登录信息已隐藏。';

  @override
  String savedListUnreadableNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count个已保存的项目无法读取。原始数据已保留，下次启动时会再次尝试读取。',
    );
    return '$_temp0';
  }

  @override
  String get errorLogEmpty => '没有记录到错误';

  @override
  String get errorLogCopyAll => '全部复制';

  @override
  String get errorLogCopied => '已复制错误记录';

  @override
  String get errorLogClear => '清除记录';

  @override
  String get errorLogCleared => '已清除错误记录';

  @override
  String get tutorialSkip => '跳过';

  @override
  String get tutorialNext => '下一步';

  @override
  String tutorialPageIndicator(int current, int total) {
    return '第$current页，共$total页';
  }

  @override
  String get tutorialPage1Title => '欢迎使用 NIARIM';

  @override
  String get tutorialPage1Step1 => '在“帧”上画一张图。';

  @override
  String get tutorialPage1Step2 => '继续添加帧，每次让画面稍微动一点。';

  @override
  String get tutorialPage1Step3 => '连续播放就成了动画，还可以导出为视频。';

  @override
  String get tutorialPage2Title => '创建项目';

  @override
  String get tutorialPage2Step1 => '按下主页的＋按钮';

  @override
  String get tutorialPage2Step2 => '选择“新建项目”，设置名称和尺寸后点击“创建”。';

  @override
  String get tutorialPage2Step3 => '创建的项目会显示在“项目”中。点击项目，再点击“开始编辑”即可继续绘制。';

  @override
  String get tutorialPage3Title => '在画布上绘画';

  @override
  String get tutorialPage3Step1 => '在工具栏中选择笔、橡皮、填充等工具';

  @override
  String get tutorialPage3Step2 => '点击颜色圆圈即可更改绘画颜色。';

  @override
  String get tutorialPage3Step3 => '用撤销·重做按钮可后退或前进操作';

  @override
  String get tutorialPage4Title => '添加帧让画面动起来';

  @override
  String get tutorialPage4Step1 => '在帧列表中可知道正在绘制哪一帧';

  @override
  String get tutorialPage4Step2 => '点击 + 添加下一帧，稍微移动后再画。';

  @override
  String get tutorialPage4Step3 => '打开「洋葱皮」后，可淡淡叠加看到前一帧';

  @override
  String get tutorialPage5Title => '播放并导出';

  @override
  String get tutorialPage5Step1 => '用时间轴按钮打开时间轴';

  @override
  String get tutorialPage5Step2 => '点击播放按钮确认动作。';

  @override
  String get tutorialPage5Step3 => '通过“导出”保存或分享为视频或 GIF。';

  @override
  String get tutorialPage6Title => '遇到问题时';

  @override
  String get tutorialPage6Step1 => '在主页菜单「使用方法」中的「帮助」里可搜索功能说明';

  @override
  String get tutorialPage6Step2 => '首次使用某项功能时会显示简短说明。';

  @override
  String get tutorialPage6Step3 => '本使用方法可随时从主页菜单「使用方法」中的「查看使用方法」重看';

  @override
  String get helpTutorialSubtitle => '打开图文指南';

  @override
  String get settingsTipsResetTitle => '重新显示功能说明';

  @override
  String get settingsTipsResetSubtitle => '下次使用各功能时再次显示简短说明';

  @override
  String get settingsTipsResetDone => '下次使用各功能时将再次显示说明';

  @override
  String get helpTutorialButton => '查看使用方法';

  @override
  String get projectListTrashFolderConfirmTitle => '要将文件夹移至回收站吗？';

  @override
  String homeFolderMovedToTrashSnackbar(String name) {
    return '已将“$name”移至回收站';
  }

  @override
  String homeRestoredFromTrashSnackbar(String name) {
    return '已将“$name”从回收站恢复';
  }

  @override
  String homeRestoredFromTrashCount(int count) {
    return '已将$count项从回收站恢复';
  }

  @override
  String homeMoveToTrashFolderContents(String contents) {
    return '文件夹中的$contents也将一并移动。';
  }

  @override
  String get homeMoveToTrashUnreadNote => '如果文件夹中有无法加载的项目，加载后会移入回收站中的该文件夹。';

  @override
  String homeTrashFolderPermanentDeleteBody(String name) {
    return '将永久删除“$name”。此操作无法撤销。';
  }

  @override
  String homeFolderContents(int projects, int folders) {
    String _temp0 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: '和$folders个文件夹',
      zero: '',
    );
    String _temp1 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: '$folders个文件夹',
      zero: '空',
    );
    String _temp2 = intl.Intl.pluralLogic(
      projects,
      locale: localeName,
      other: '$projects个项目$_temp0',
      zero: '$_temp1',
    );
    return '$_temp2';
  }

  @override
  String homeTrashFolderPermanentDeleteContents(String contents) {
    return '文件夹中的$contents也将一并删除。';
  }

  @override
  String newProjectNumberRangeError(int min, int max) {
    return '请输入$min到$max之间的数字';
  }

  @override
  String get pcViewFit => '适应窗口';

  @override
  String pcStatusFrame(int current, int total) {
    return '第 $current/$total 帧';
  }

  @override
  String pcStatusFps(int fps) {
    return '$fps fps';
  }

  @override
  String get communityChannelRefreshButton => '更新 YouTube 名称和头像（每天一次）';

  @override
  String get communityChannelRefreshSuccess => 'YouTube 名称和头像已更新';

  @override
  String get communityChannelRefreshNoToken => '需要 YouTube 授权';

  @override
  String get communityChannelRefreshUnavailable => '请先登录并连接服务器';

  @override
  String communityChannelRefreshFailed(String error) {
    return '无法更新 YouTube 频道信息：$error';
  }

  @override
  String get communityPlazaMuteWork => '隐藏此作品';

  @override
  String get communityPlazaUnmuteWork => '重新显示此作品';

  @override
  String get communityPlazaMutedPlaceholder => '此作品已隐藏';

  @override
  String get communityPlazaUnmuteQuestion => '始终重新显示此作品吗？';

  @override
  String get communityPlazaUnmuteAlways => '始终显示';

  @override
  String get communityPlazaUnmuteTemporary => '暂时显示';

  @override
  String get communityPlazaMuteSettings => '隐藏设置';

  @override
  String get communityPlazaPartialHint => '※关闭时为部分匹配搜索';

  @override
  String get communityPlazaDeleteHistory => '删除这条搜索记录吗？';

  @override
  String get communityPlazaLocalData => '设备本地数据';

  @override
  String get communityPlazaExactTitle => '搜索词完全匹配';

  @override
  String get communityPlazaUnavailablePlaceholder => '无法显示此作品';

  @override
  String get communityPlazaUnavailableNote => '原因为删除、设为私享或屏蔽之一';

  @override
  String get communityWorkDetailBlockedReadOnlyNote => '已屏蔽用户的作品。解除屏蔽前只能观看。';

  @override
  String get communityPlazaBlockedPlaceholder => '已屏蔽用户的作品';

  @override
  String get communityPlazaBlockedRevealQuestion => '要显示这件已屏蔽用户的作品吗？';

  @override
  String get communityPlazaBlockedRevealNote => '暂时显示不会解除屏蔽。可以打开作品，但无法收藏、关注等。';

  @override
  String get communityPlazaBlockedRevealTemporary => '暂时显示';

  @override
  String get communityPlazaSearchTab => '搜索';

  @override
  String get communityPlazaMutePrivacyNotice => '※隐藏后不会通知对方。';

  @override
  String get communityPostVisibilityHeading => 'YouTube 公开范围';

  @override
  String get communityPostVisibilityUnlistedTitle =>
      '发布到 NIARIM（YouTube 不公开列出）';

  @override
  String get communityPostVisibilityUnlistedHelp => '※在 YouTube 上将设为“不公开列出”。';

  @override
  String get communityPostVisibilityPublicTitle => '同时公开到 YouTube';

  @override
  String get communityPostVisibilityPublicHelp => '※在 YouTube 上将公开发布。';

  @override
  String get communityPostVisibilityUnlistedDisclosure =>
      '注意：不公开列出不等于私享。知道链接的人也能在 NIARIM 外观看和分享。';

  @override
  String get communityRankingLayoutTitle => '排行榜布局';

  @override
  String get communityRankingLayoutHorizontal => '横向列表';

  @override
  String get communityRankingLayoutLargeThumbnail => '大缩略图';

  @override
  String communityRankingLayoutRankedPlace(int rank) {
    return '第$rank名';
  }

  @override
  String get communityRankingLayoutPeriodBookmarks => '本期收藏';

  @override
  String get communityRankingLayoutPeriodReposts => '本期推荐';

  @override
  String get communityWorkMetadataTitle => '作品标题';

  @override
  String get communityWorkMetadataDescription => '作品简介';

  @override
  String get communityWorkDescriptionReadMore => '展开';

  @override
  String get communityWorkDescriptionShowLess => '收起';

  @override
  String get communityWorkMetadataDescriptionHint => '关于作品（选填）';

  @override
  String get communityWorkMetadataEdit => '编辑标题和简介';

  @override
  String get communityWorkMetadataSaved => '标题和简介已保存';

  @override
  String get communityWorkMetadataInfo => '仅修改 NIARIM 中的信息，不修改 YouTube 视频信息。';

  @override
  String get communityWorkMetadataLoadFailed => '无法加载作品简介';

  @override
  String get communityWorkMetadataYoutubeDescription => 'YouTube 描述（选填）';

  @override
  String get communityWorkMetadataYoutubeDescriptionHint => '与 NIARIM 作品简介分别管理';

  @override
  String get communityWorkMetadataYoutubeDescriptionInvalid =>
      'YouTube 描述不得超过 5,000 字节，也不能包含 < 或 >';

  @override
  String get communityWorkMetadataYoutubeTitle => 'YouTube 标题';

  @override
  String get communityWorkMetadataCopyTitleToYoutube => '复制到 YouTube 标题';

  @override
  String get communityWorkMetadataCopyTitleToNiarim => '复制到 NIARIM 标题';

  @override
  String get communityWorkMetadataCopyDescriptionToYoutube => '复制到 YouTube 描述';

  @override
  String get communityWorkMetadataCopyDescriptionToNiarim => '复制到 NIARIM 简介';

  @override
  String get communityWorkMetadataYoutubeTitleRequired => '请输入 YouTube 标题';

  @override
  String get communityWorkMetadataCopyConfirmTitle => '覆盖目标内容？';

  @override
  String get communityWorkMetadataCopyConfirmMessage =>
      '目标中当前输入的内容将全部被覆盖。是否继续复制？';

  @override
  String get communityWorkMetadataCopyCancel => '取消';

  @override
  String get communityWorkMetadataCopyConfirmAction => '复制并覆盖';

  @override
  String get communityYoutubeCommentHeading => '查看 YouTube 评论';

  @override
  String get communityYoutubeCommentLoadMore => '显示更多';

  @override
  String get communityYoutubeCommentOpenYouTube => '在 YouTube 上查看更多';

  @override
  String get communityYoutubeCommentNoComments => '暂无评论';

  @override
  String get communityYoutubeCommentUnavailable => '无法加载 YouTube 评论';

  @override
  String get communityYoutubeCommentMadeForKids => '此视频面向儿童，因此评论功能已关闭。';

  @override
  String get communityYoutubeCommentRetry => '重试';

  @override
  String communityYoutubeCommentReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条回复',
    );
    return '$_temp0';
  }

  @override
  String get communityYoutubeCommentAttribution => '评论来自 YouTube。不支持发布和回复。';

  @override
  String get creatorMissionTitle => '创作者任务';

  @override
  String get creatorMissionGenericPublished => '发布一件作品';

  @override
  String get creatorMissionDetailsTitle => '达成条件';

  @override
  String get creatorMissionDetailsHint => '每个账户或每件作品的每项任务只能领取一次。';

  @override
  String get creatorMissionNotAchieved => '未达成';

  @override
  String get creatorMissionDetailsTooltip => '查看详情';

  @override
  String get creatorMissionReviewing => '审核中';

  @override
  String get creatorMissionCoinReward => '欧泊奖励';

  @override
  String get creatorMissionClaim => '领取';

  @override
  String get creatorMissionActivityTitle => '通知';

  @override
  String get creatorMissionActivityObserved => '首次确认日期';

  @override
  String get creatorMissionActivityEmpty => '暂无任务达成通知';

  @override
  String get creatorMissionActivitySyncMore => '继续检查成就';

  @override
  String get creatorMissionActivityHistoryMore => '更早的通知';

  @override
  String get creatorMissionActivityError => '无法加载通知';

  @override
  String get creatorMissionActivitySignIn => '登录后查看成就记录';

  @override
  String get creatorMissionDetailsDraftCount => '多作品进度为暂定值，发奖时服务器会再次验证。';

  @override
  String get creatorMissionDetailsPerWorkRule => '每件作品可领取一次；其他作品达标后可另行领取。';

  @override
  String get creatorMissionDetailsAccountRule => '每个账户限领一次。';

  @override
  String get creatorMissionDetailsTemplateRule =>
      '作品达标后会在上方出现包含作品名称的任务。此模板始终显示为未达成。';

  @override
  String get creatorMissionDetailsPending => '正在确认领取。';

  @override
  String get creatorMissionDetailsOffline => '此奖励的领取已暂时停止。';

  @override
  String get creatorMissionDrawerAttention => '有尚未领取的已达成任务';

  @override
  String get creatorMissionAchieved => '已达成';

  @override
  String get creatorMissionClaimReceived => '已领取奖励';

  @override
  String get creatorMissionHoldStarted => '正在确认领取。';

  @override
  String get creatorMissionClaimFailed => '领取失败。请刷新后重试。';

  @override
  String get creatorMissionWorkSection => '按作品显示的成就';

  @override
  String get creatorMissionWorkWarning => '仅显示已达成任务，每件作品的每项任务只能领取一次。';

  @override
  String get creatorMissionNoAchievements => '本页暂无已达成的作品任务。';

  @override
  String get creatorMissionLoadMore => '查看接下来的25件作品';

  @override
  String get creatorMissionWorkListError => '无法加载作品成就。';

  @override
  String get creatorMissionSubtitle => '通过创作和作品广场里程碑获取欧泊';

  @override
  String get creatorMissionPerWork => '每件作品一次';

  @override
  String get creatorMissionClaimed => '已领取';

  @override
  String get creatorMissionPending => '审核中';

  @override
  String get creatorMissionNotClaimed => '未领取';

  @override
  String get creatorMissionUpcoming => '暂停中';

  @override
  String get creatorMissionTemplateClaim => '作品达成后即可领取';

  @override
  String get creatorMissionLogin => '使用 Google 登录以查看任务。';

  @override
  String get creatorMissionOffline => '任务服务器未连接。';

  @override
  String get creatorMissionRetry => '刷新';

  @override
  String get creatorMissionLoading => '正在加载任务…';

  @override
  String get creatorMissionLoadError => '无法加载任务。';

  @override
  String get creatorMissionTimeWarning => '创作时间仅供显示，不计入欧泊奖励。';

  @override
  String get creatorMissionBudget => '每项任务仅可领取一次。';

  @override
  String get loginBonusTitle => '累计登录奖励';

  @override
  String get loginBonusDaily => '今日登录奖励';

  @override
  String get loginBonusClaim => '领取';

  @override
  String get loginBonusClaimed => '已领取';

  @override
  String get loginBonusNotYet => '未达成';

  @override
  String get loginBonusMilestones => '里程碑额外奖励';

  @override
  String get loginBonusUnknown => '无法确认';

  @override
  String get loginBonusUnavailable => '奖励领取已暂时停止';

  @override
  String get loginBonusUtc => '按日本时间(JST)午夜换日，中断不会重置累计。';

  @override
  String get loginBonusRetry => '刷新';

  @override
  String get loginBonusFailed => '无法确认领取';

  @override
  String get loginBonusSuccess => '欧泊已领取';

  @override
  String get loginBonusVisitMissing => '正在确认今日登录';

  @override
  String get loginBonusSignInPrompt => '登录后即可领取登录奖励。';

  @override
  String get loginBonusMenuItem => '登录奖励';

  @override
  String get loginBonusSignInInviteTitle => '使用 Google 账号登录并领取登录奖励吗？';

  @override
  String get loginBonusSignInInviteBody =>
      '登录后，每天进入作品广场时都可领取欧泊。即使不登录，也可以绘画和浏览广场。';

  @override
  String get loginBonusSignInInviteSignIn => '使用 Google 账号登录';

  @override
  String get loginBonusSignInInviteSkip => '暂不登录';

  @override
  String get rewardNavigationExchange => '兑换权益';

  @override
  String get rewardNavigationHub => '欧泊与奖励';

  @override
  String get rewardNavigationEarnTab => '看广告赚欧泊';

  @override
  String get rewardNavigationMissions => '任务';

  @override
  String get rewardNavigationEarn => '免费赚欧泊';

  @override
  String get rewardNavigationMembership => '会员与账号';

  @override
  String get membershipSignOut => '退出登录';

  @override
  String get membershipDeleteAccount => '删除账号（退会）';

  @override
  String get rewardNavigationMembershipDetail => '了解 Premium';

  @override
  String get rewardNavigationMembershipFree => '免费会员';

  @override
  String get rewardNavigationMembershipMonthly => 'Premium 会员（月付）';

  @override
  String get rewardNavigationMembershipYearly => 'Premium 会员（年付）';

  @override
  String get rewardNavigationMembershipPlay => 'Premium 会员';

  @override
  String get rewardNavigationMembershipCoin => '已用欧泊解锁';

  @override
  String get rewardNavigationMembershipBenefit => '当前权益';

  @override
  String get rewardNavigationMembershipNoBenefit => '暂无权益';

  @override
  String get rewardNavigationMembershipUpsell => '了解 Premium 会员的功能和价格后再决定。';

  @override
  String rewardNavigationMembershipExpiresAt(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '有效期至：$expiryString';
  }

  @override
  String rewardNavigationMembershipCoinExpiresAt(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '已用欧泊解锁 · 有效期至：$expiryString';
  }

  @override
  String get rewardNavigationMembershipUnavailable => '无法读取权益';

  @override
  String get rewardNavigationMembershipLogin => '请登录查看权益';

  @override
  String get rewardNavigationPremiumCompare => '了解 Premium 会员';

  @override
  String get rewardNavigationPremiumJoin => '开通 Premium 会员';

  @override
  String get rewardNavigationPremiumPlans => '选择套餐';

  @override
  String get rewardNavigationEarnDescription => '观看广告赚取欧泊';

  @override
  String get rewardNavigationEarnUnavailable => '激励广告已暂时停止';

  @override
  String get rewardUnlockTitle => '奖励';

  @override
  String get rewardUnlockMissionTitle => '任务';

  @override
  String get rewardUnlockMissionSubtitle => '通过发布作品和达成收藏目标获得欧泊';

  @override
  String get rewardUnlockLoading => '正在查询余额…';

  @override
  String get rewardUnlockRedeeming => '正在兑换…';

  @override
  String get rewardUnlockPaused => '已暂停（剩余时间会保留）';

  @override
  String get rewardUnlockActiveUntil => '有效期至';

  @override
  String get rewardUnlockSubscriptionBenefit =>
      '可通过自愿观看广告免费积累欧泊，也可选择月付或年付 Premium 节省时间。';

  @override
  String get rewardUnlockActive => '当前使用中的权益';

  @override
  String get rewardUnlockActivePremium => '已通过 Premium 会员使用全部权益';

  @override
  String get rewardUnlockDuration => '使用期限';

  @override
  String get rewardUnlockChooseDuration => '选择期限';

  @override
  String get rewardUnlockChooseBenefits => '选择权益';

  @override
  String get rewardUnlockNotReady => '无法兑换';

  @override
  String get rewardUnlockTotal => '所需欧泊总数';

  @override
  String get rewardUnlockUnavailable => '选择权益后，将显示所需欧泊的合计';

  @override
  String get rewardUnlockBalanceSignIn => '使用 Google 登录后即可查看欧泊余额';

  @override
  String get rewardUnlockEarnSignIn => '使用 Google 登录后即可赚取欧泊';

  @override
  String get rewardUnlockBalanceLoadFailed => '无法加载欧泊余额';

  @override
  String get rewardUnlockRedeem => '用欧泊兑换';

  @override
  String rewardUnlockOpalsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '再获得$countString欧泊即可兑换';
  }

  @override
  String get rewardUnlockWatchRewardedAd => '观看激励广告获得欧泊';

  @override
  String get rewardUnlockRewardPending => '正在等待验证。Google 确认后欧泊将到账。';

  @override
  String get rewardUnlockRewardUnavailable => '无法播放广告，请稍后重试。';

  @override
  String get rewardedAdLoadingTitle => '正在加载广告';

  @override
  String get rewardedAdLoadingBody => '网络环境不佳或使用广告拦截应用时，广告可能无法播放。';

  @override
  String get rewardUnlockRewardClosedEarly => '广告未看完就关闭了，因此未获得欧泊。';

  @override
  String get rewardUnlockRewardRefresh => '刷新余额';

  @override
  String get rewardUnlockCoinHistory => '欧泊记录';

  @override
  String get rewardUnlockHistoryEmpty => '暂无交易记录';

  @override
  String get rewardUnlockHistoryError => '无法加载记录';

  @override
  String get rewardUnlockHistoryMore => '加载更多';

  @override
  String get rewardUnlockHistoryAd => '激励广告';

  @override
  String get rewardUnlockHistoryMission => '任务';

  @override
  String get rewardUnlockHistoryRedemption => '欧泊兑换';

  @override
  String get rewardUnlockHistoryOther => '其他交易';

  @override
  String get rewardUnlockRewardQuotaReached => '今日奖励已达上限（UTC）';

  @override
  String get rewardUnlockRewardQuotaUncapped => 'NIARIM 不设每日次数上限';

  @override
  String get rewardUnlockRewardQuotaCaution => '广告库存和 AdMob 频次限制可能影响实际播放次数。';

  @override
  String get rewardUnlockRedemptionSuccess => '兑换完成。已从服务器更新到期日。';

  @override
  String get rewardUnlockRedemptionUncertain => '无法确认兑换结果。重试将检查同一笔交易。';

  @override
  String get rewardUnlockFreeOnly => '自愿观看广告赚取免费欧泊';

  @override
  String get rewardUnlockSubscribe => '查看 Premium 月付 / 年付';

  @override
  String get rewardUnlockBestValue => '最划算';

  @override
  String get rewardUnlockBestExplain => '以组合优惠价使用与 Premium 会员相同的功能';

  @override
  String get rewardUnlockEarning => 'Premium 会员也能积攒欧泊';

  @override
  String get rewardUnlockHour => '小时';

  @override
  String get rewardUnlockDay => '天';

  @override
  String get rewardUnlockWeek => '周';

  @override
  String get rewardUnlockMonth => '个月';

  @override
  String get rewardUnlockEndCardEdit => '编辑或移除片尾标记和 GIF 标志（含制作过程视频）';

  @override
  String get rewardUnlockWatermark => '添加和编辑自定义水印';

  @override
  String get rewardUnlockToneCurve => '色调曲线';

  @override
  String get rewardUnlockLevelAdjustment => '色阶校正';

  @override
  String get rewardUnlockUnlimitedDuration => '最长2小时';

  @override
  String get rewardUnlockCustomAutomation => '自定义自动操作（操作录制）';

  @override
  String get rewardUnlockCommunityPostQuota => '作品广场每日1篇→3篇';

  @override
  String get rewardUnlockProjectListAds => '项目列表无广告';

  @override
  String get rewardUnlockCanvasAds => '画布无广告';

  @override
  String get rewardUnlockTimelineAds => '时间轴无广告';

  @override
  String get rewardUnlockProcessingAds => '处理时无广告';

  @override
  String get rewardUnlockAllAds => '移除所有广告';

  @override
  String get rewardUnlockFullPremium => '全功能组合包（与 Premium 会员内容相同）';

  @override
  String get rewardUnlockChoose => '选择';

  @override
  String get sharedArchiveReceived => '收到的';

  @override
  String get sharedArchiveCreated => '创建的';

  @override
  String get sharedArchiveShare => '分享';

  @override
  String get sharedArchiveEmpty => '尚未创建共享文件';

  @override
  String coinAmount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString欧泊';
  }

  @override
  String creatorMissionGenericRepost(int count) {
    return '已发布作品达到$count次推荐';
  }

  @override
  String creatorMissionGenericBookmark(int count) {
    return '已发布作品达到$count个收藏';
  }

  @override
  String creatorMissionNamedRepost(String title, int count) {
    return '$title达到$count次推荐';
  }

  @override
  String creatorMissionNamedBookmark(String title, int count) {
    return '$title 达到$count个收藏';
  }

  @override
  String creatorMissionNamedPublished(String title) {
    return '$title 已发布';
  }

  @override
  String creatorMissionWorksGoal(int works, int count) {
    return '$works件作品分别达到$count个收藏';
  }

  @override
  String creatorMissionWorksPublished(int works) {
    return '发布$works件作品';
  }

  @override
  String creatorMissionActivityPublished(String title) {
    return '已发布$title';
  }

  @override
  String creatorMissionActivityFollowers(int count) {
    return '已达到$count位关注者';
  }

  @override
  String creatorMissionActivityWorkReposts(String title, int count) {
    return '$title达到了$count次推荐';
  }

  @override
  String creatorMissionActivityWorkBookmarks(String title, int count) {
    return '$title达到了$count个收藏';
  }

  @override
  String creatorMissionActivityWorksBookmarks(int works, int count) {
    return '你发布的$works件作品各获得$count个收藏';
  }

  @override
  String creatorMissionActivityWorksPublished(int works) {
    return '你已发布$works件作品';
  }

  @override
  String creatorMissionDetailsRepostProgress(int progress, int goal) {
    return '当前推荐：$progress次（需要：$goal次）';
  }

  @override
  String creatorMissionDetailsWorkProgress(int progress, int goal) {
    return '当前收藏：$progress（需要：$goal）';
  }

  @override
  String creatorMissionDetailsWorksProgress(int progress, int goal) {
    return '符合条件的作品：$progress（需要：$goal）';
  }

  @override
  String creatorMissionDetailsFollowersProgress(int progress, int goal) {
    return '当前关注者：$progress（需要：$goal）';
  }

  @override
  String creatorMissionTime(int hours) {
    return '已验证创作时间$hours小时';
  }

  @override
  String creatorMissionFollowers(int count) {
    return '$count位关注者';
  }

  @override
  String creatorMissionRank(int rank) {
    return 'NIARIM 收藏榜前$rank名';
  }

  @override
  String creatorMissionLocalTime(int hours) {
    return '此设备的创作时间（参考）：$hours小时';
  }

  @override
  String creatorMissionCandidateMinutes(int minutes) {
    return '服务器记录的候选时间：$minutes分钟（待验证）';
  }

  @override
  String get creatorMissionClaimAll => '全部领取';

  @override
  String creatorMissionClaimAllResult(int received, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '，$failed项未能领取',
      zero: '',
    );
    return '批量领取：已完成$received项$_temp0';
  }

  @override
  String get creatorMissionClaimAllLoadFailed => '无法读取领取状态，请重试。';

  @override
  String get creatorMissionRankOne => 'NIARIM 收藏榜第1名';

  @override
  String get creatorMissionDetailsRepostRule =>
      '作品须为本人在 NIARIM 上公开发布的作品。推荐次数按作品统计。';

  @override
  String get creatorMissionDetailsBookmarkRule =>
      '【作品收藏数】仅限本人目前在 NIARIM 公开的作品，收藏数必须达到目标。每件作品独立计算，隐藏或删除的作品不计入。';

  @override
  String get creatorMissionDetailsWorksRule =>
      '【多件作品】本人当前公开的 NIARIM 作品中，至少指定数量的作品须各自达到收藏数要求。收藏目标为0时仅要求公开作品数。服务器会再次检查。';

  @override
  String get creatorMissionDetailsFollowerRule =>
      '【关注者】NIARIM 账号当前关注者数须达到目标，以服务器数据为准，不采信设备上报人数。';

  @override
  String get creatorMissionDetailsTimeRule =>
      '【创作时间】创作时间是在设备上计量的记录，因此不计入欧泊奖励。显示的创作时间仅供参考。';

  @override
  String get creatorMissionDetailsClaimRule =>
      '【领取方式】点击领取时，服务器会验证达成条件。符合条件时立即发放奖励。每项任务按账号或作品仅可领取一次。';

  @override
  String get creatorMissionRankSelectWork => '选择作品后即可查看当前的达成情况';

  @override
  String creatorMissionNamedRank(String title, int rank) {
    String _temp0 = intl.Intl.pluralLogic(
      rank,
      locale: localeName,
      other: '$title 进入 NIARIM 收藏榜前$rank名',
      one: '$title 获得 NIARIM 收藏榜第1名',
    );
    return '$_temp0';
  }

  @override
  String creatorMissionRankWindowDaily(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString的每日排行榜';
  }

  @override
  String creatorMissionRankWindowWeekly(DateTime start, DateTime end) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(localeName);
    final String startString = startDateFormat.format(start);
    final intl.DateFormat endDateFormat = intl.DateFormat.yMMMd(localeName);
    final String endString = endDateFormat.format(end);

    return '$startString至$endString的每周排行榜';
  }

  @override
  String creatorMissionRankWindowMonthly(DateTime month) {
    final intl.DateFormat monthDateFormat = intl.DateFormat.yMMMM(localeName);
    final String monthString = monthDateFormat.format(month);

    return '$monthString的月度排行榜';
  }

  @override
  String creatorMissionRankWindowYearly(DateTime year) {
    final intl.DateFormat yearDateFormat = intl.DateFormat.y(localeName);
    final String yearString = yearDateFormat.format(year);

    return '$yearString的年度排行榜';
  }

  @override
  String creatorMissionRankAchievedIn(String window, int place, int bookmarks) {
    return '达成名次：$window第$place名（期间内收藏$bookmarks个）';
  }

  @override
  String creatorMissionRankBestIn(String window, int place, int bookmarks) {
    return '目前最高名次：$window第$place名（期间内收藏$bookmarks个）';
  }

  @override
  String creatorMissionRankAchievedShort(String period, int place) {
    return '以$period排行榜第$place名达成';
  }

  @override
  String creatorMissionRankBestShort(String period, int place) {
    return '最高名次：$period排行榜第$place名';
  }

  @override
  String get creatorMissionRankNotPlaced => '在已结束的排行榜期间中尚未满足条件。';

  @override
  String get creatorMissionRankNotInRankings =>
      '此作品目前未显示在排行榜中。排行榜显示的是在作品广场公开中的作品。未显示期间不计入名次，也无法领取奖励。';

  @override
  String creatorMissionRankRule(int rank, int bookmarks) {
    String _temp0 = intl.Intl.pluralLogic(
      rank,
      locale: localeName,
      other: '在前$rank名以内',
      one: '为第1名',
    );
    return '【达成条件】在按日本时间划分的每日、每周、月度、年度收藏榜中的任意一个里，期间结束时的名次$_temp0，并且该期间内获得的收藏达到$bookmarks个以上，即为达成。名次与排行榜页面的顺序相同。横屏作品和竖屏作品分别计算，收藏数相同的作品名次相同。名次在期间结束约10分钟后确定。';
  }

  @override
  String get creatorMissionRankClaimRule =>
      '【领取方式】在作品显示于排行榜期间点击领取，服务器会确认达成情况并立即发放奖励。同一作品的同一名次奖励仅可领取一次。';

  @override
  String get creatorMissionRankNotShownButton => '未在排行榜显示';

  @override
  String get creatorMissionEditTimeUnverified =>
      '创作时间是在设备上计量的记录，因此不计入欧泊奖励。显示的时间仅供参考。';

  @override
  String creatorMissionVerifiedMinutes(int minutes) {
    return '经服务器时间验证的创作时间：$minutes分钟';
  }

  @override
  String loginBonusDays(int days) {
    return '累计$days天';
  }

  @override
  String loginBonusDailyCoins(int coins) {
    return '$coins欧泊';
  }

  @override
  String loginBonusMilestone(int days) {
    return '累计登录$days天';
  }

  @override
  String loginBonusActivityMilestone(int days) {
    return '累计登录达到$days天';
  }

  @override
  String rewardUnlockRewardQuotaRemaining(int count) {
    return '今日剩余欧泊奖励：$count次（UTC）';
  }

  @override
  String get rewardUnlockFixedPrice => '最终价格（连接服务器后即可兑换）';

  @override
  String get missionClaimFailed => '领取失败';

  @override
  String get missionClaimUnconfirmed => '无法确认领取';

  @override
  String get missionClaimed => '已领取';

  @override
  String get missionComingSoon => '暂停中';

  @override
  String get missionClaim => '领取';

  @override
  String get missionNotYet => '未达成';

  @override
  String get missionPeriodDaily => '每日';

  @override
  String get missionPeriodWeekly => '每周';

  @override
  String get missionPeriodMonthly => '每月';

  @override
  String get missionRefresh => '刷新';

  @override
  String get missionPayoutPending => '欧泊领取已暂时停止。';

  @override
  String get recurringMissionsPayoutPending => '欧泊领取已暂时停止。';

  @override
  String missionDurationHours(int count) {
    return '$count小时';
  }

  @override
  String missionDurationMinutes(int count) {
    return '$count分钟';
  }

  @override
  String get plazaMissionsTitle => '作品广场停留任务';

  @override
  String get plazaMissionsNote => '无需播放或操作。按日本时间(JST)统计作品广场的打开时长。';

  @override
  String get plazaMissionsUnavailable => '无法读取作品广场任务';

  @override
  String plazaMissionGoal(String duration) {
    return '累计打开作品广场$duration';
  }

  @override
  String get recurringMissionsTitle => '每周·每月任务';

  @override
  String get recurringMissionsNote => '按日本时间统计（每周从周一开始）';

  @override
  String get recurringMissionsUnavailable => '无法获取周期任务';

  @override
  String recurringMissionProgress(int days, int goal) {
    return '$days / $goal天';
  }

  @override
  String get missionDetailsTooltip => '查看达成条件';

  @override
  String get missionDetailsTitle => '达成条件';

  @override
  String get missionDetailsClaimedThisPeriod => '本期奖励已领取。';

  @override
  String get missionDetailsGoalCompleted => '已达成条件。';

  @override
  String get missionDetailsGoalNotCompleted => '尚未满足达成条件。';

  @override
  String get missionDetailsPayoutUnavailable => '欧泊领取已暂时停止。';

  @override
  String plazaMissionDetailsConditions(String period, String duration) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': '同一天',
      'week': '同一周',
      'other': '同一个月',
    });
    return '【达成条件】在$_temp0内，NIARIM 作品广场的累计打开时长达到$duration即可达成。无需播放视频或操作界面。';
  }

  @override
  String get plazaMissionDetailsMeasurement =>
      '时长通过基于服务器时间的定期通信计量，不使用设备上报的秒数。长时间断线或页面关闭期间不计入。';

  @override
  String get plazaMissionDetailsPeriods =>
      '期间按日本时间(JST)划分：每天在午夜0点、每周在周一、每月在1日切换。';

  @override
  String plazaMissionDetailsProgress(String progress, String goal) {
    return '当前打开时长：$progress / $goal';
  }

  @override
  String plazaMissionDetailsClaim(int coins) {
    return '【领取】满足条件后可领取$coins欧泊。每项任务在同一期间内只能领取一次，下个期间可再次挑战。期间结束后无法领取上一期间的奖励。';
  }

  @override
  String recurringMissionGoalWeek(int days) {
    return '每周登录$days天';
  }

  @override
  String recurringMissionGoalMonth(int days) {
    return '每月登录$days天';
  }

  @override
  String recurringMissionDetailsConditionsWeek(int days) {
    return '【达成条件】请在日本时间的同一周（周一至周日）内，于不同日期登录至少$days天。无需连续登录；同一天多次登录只算一天。登录天数由服务器确认。';
  }

  @override
  String recurringMissionDetailsConditionsMonth(int days) {
    return '【达成条件】请在日本时间的同一个月（1日至月末）内，于不同日期登录至少$days天。无需连续登录；同一天多次登录只算一天。登录天数由服务器确认。';
  }

  @override
  String recurringMissionDetailsProgress(int progress, int goal) {
    return '当前达成天数：$progress / $goal天';
  }

  @override
  String recurringMissionDetailsClaim(int coins) {
    return '【领取】满足条件后可领取$coins欧泊。同一期间的同一阶段只能领取一次。进入新的一周或一个月后进度会重置，可再次达成。期间结束后无法领取上一期间的奖励。';
  }

  @override
  String get missionCompletedTitle => '任务达成';

  @override
  String missionCompletedListItem(String title) {
    return '• $title';
  }

  @override
  String get missionCompletedBody => '可在任务页面领取奖励。';

  @override
  String get missionCompletedGoToMissions => '前往任务页面';

  @override
  String plazaMissionCompletedItem(String period, String goal) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': '每日',
      'week': '每周',
      'other': '每月',
    });
    return '$_temp0：$goal';
  }

  @override
  String missionLoginWeek(int days) {
    return '本周登录$days天';
  }

  @override
  String missionLoginMonth(int days) {
    return '本月登录$days天';
  }

  @override
  String missionLoginTotal(int days) {
    return '累计登录$days天';
  }

  @override
  String communityWorkMetadataCopyTooLong(int max) {
    return '超过目标的 $max 字符限制，无法复制';
  }

  @override
  String rewardDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count小时',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count天',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count周',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count个月',
    );
    return '$_temp0';
  }

  @override
  String get rewardUnlockReviewButton => '查看重复与有效期';

  @override
  String get rewardUnlockReviewTitle => '权益重复与有效期确认';

  @override
  String rewardUnlockRedeemExtendNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '你正在使用 Premium 权益。兑换后有效期预计延长至$expiryString。要继续吗？';
  }

  @override
  String rewardUnlockRedeemExpiryNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '兑换后的有效期（参考）：$expiryString';
  }

  @override
  String rewardUnlockReviewPlayPremiumUntil(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '你目前是 Premium 会员（至$expiryString）。';
  }

  @override
  String get rewardUnlockReviewPlayPremiumUnknown =>
      '你目前是 Premium 会员。尚未确认订阅的结束时间。';

  @override
  String rewardUnlockReviewCoinPremiumUntil(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '你正在使用 Premium 权益（至$expiryString）。';
  }

  @override
  String rewardUnlockReviewFullIncludes(String bundle) {
    return '“$bundle”包含各项单项权益。正在使用的单项权益在“$bundle”期间不会减少，结束后继续剩余的时间。';
  }

  @override
  String rewardUnlockReviewAdsOverlap(String bundle) {
    return '“$bundle”包含各位置的去广告。正在使用的位置去广告在“$bundle”期间不会减少，结束后继续剩余的时间。';
  }

  @override
  String rewardUnlockReviewItem(String benefit, DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit：延长后的参考有效期 $expiryString';
  }

  @override
  String rewardUnlockReviewSelectionTogether(String bundle) {
    return '“$bundle”包含的权益不能与其一起兑换。';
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

    return '$benefit：$startString至$expiryString（在正在使用的权益结束后开始）';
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

    return '$benefit：当前有效期 $beforeString → $afterString';
  }

  @override
  String get rewardUnlockReviewIncludedInPlay =>
      '此项已包含在Google Play的Premium中，订阅期间无法兑换。';

  @override
  String rewardUnlockRedeemedUntil(String benefit, DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit：可使用至$expiryString';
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

    return '$benefit：可于$startString至$expiryString使用';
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

    return '$startString至$expiryString';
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

    return '$startString至$expiryString（在正在使用的权益结束后开始）';
  }

  @override
  String get rewardNavigationMembershipPausedByPlay =>
      'Google Play的Premium期间，欧泊权益不会减少，结束后继续剩余的时间。';

  @override
  String premiumEndsDateLabel(String date) {
    return '有效期至：$date（已关闭自动续订）';
  }

  @override
  String premiumCoinPremiumPausesNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '用欧泊兑换的Premium有效期至$expiryString。在Google Play订阅Premium后，订阅期间欧泊的Premium不会减少，结束后继续剩余的时间。';
  }

  @override
  String rewardUnlockReviewFixedTotal(String coins) {
    return '按最终单价计算的合计：$coins。兑换前，服务器会确认正式报价和有效期。';
  }

  @override
  String get rewardUnlockRestoreLast => '恢复上次的组合';

  @override
  String get rewardUnlockRestorePartial => '已恢复上次的组合，当前无法兑换的权益除外。';

  @override
  String get homeTrashKindCreatedProject => '创建的项目';

  @override
  String get homeTrashKindReceivedShare => '收到的共享文件';

  @override
  String get homeTrashKindCreatedShare => '我创建的共享文件';

  @override
  String get homeTrashKindExportedWork => '导出的作品';

  @override
  String get homeSharedReceivedFilter => '收到的文件';

  @override
  String get homeSharedCreatedFilter => '我创建的文件';

  @override
  String get homePasteRestrictionTitle => '无法粘贴到此处';

  @override
  String get homePasteCrossFormatBody =>
      '无法粘贴到格式不同的标签页或分类中。请将作品和文件粘贴回原来的标签页或分类。只有不含文件的文件夹可以粘贴到其他位置。';

  @override
  String get homePasteOutgoingNoFolders => '“共享”中的“我创建的文件”只能存放文件，因此无法粘贴文件夹。';

  @override
  String get homePasteNestedFolders => '此文件夹包含子文件夹。目标位置不支持嵌套文件夹，为保留其结构，已取消粘贴。';

  @override
  String get homePasteFolderUnreadable => '无法确认文件夹中的内容。为保护数据，已取消粘贴。';

  @override
  String get homePasteFolderNotTrashable => '此类文件夹无法移至回收站。';

  @override
  String get homePasteToTrashQuestion => '要将以下作品和文件夹移至回收站吗？';

  @override
  String homeTrashAutoDeleteNotice(int days) {
    return '移至回收站的文件将在$days天后被永久删除。';
  }

  @override
  String get homeTrashAutoDeleteOffNotice => '回收站自动删除已关闭。在手动删除之前会一直保留。';

  @override
  String get homeRestoreFromTrashTitle => '从回收站恢复';

  @override
  String commonBulletItem(String item) {
    return '• $item';
  }

  @override
  String get commonListSeparator => '、';

  @override
  String get commonNameListSeparator => '、';

  @override
  String get commonMetaSeparator => ' · ';

  @override
  String get homeFolderMenuTooltip => '文件夹菜单';

  @override
  String homeClipboardCutStatus(int count) {
    return '已剪切$count项';
  }

  @override
  String homeClipboardCopiedStatus(int count) {
    return '已复制$count项';
  }

  @override
  String get homeTrashPasteElsewhere => '打开原来的标签页，点击“粘贴”即可恢复该项目。';

  @override
  String get homePasteRestoreOriginalQuestion => '要将此项目恢复到原来的位置吗？';

  @override
  String get homePasteRestoredOriginalCollection => '已恢复到原来的列表。';

  @override
  String get homeClipboardClear => '清除';

  @override
  String homeExportedWorkMetadata(DateTime date, String size) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '$dateString · $size';
  }

  @override
  String homeWorkFolderContents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count个作品',
      zero: '空',
    );
    return '$_temp0';
  }

  @override
  String get thumbnailChangeAction => '更换缩略图';

  @override
  String get thumbnailDefaultLatestWork => '默认（最新的作品）';

  @override
  String get thumbnailHide => '不显示缩略图';

  @override
  String get thumbnailChooseWork => '选择用作缩略图的作品';

  @override
  String get thumbnailChooseDeviceImage => '使用设备中的图片';

  @override
  String get thumbnailChooseWorkInFolder => '从文件夹中的作品中选择';

  @override
  String get thumbnailFolderNoWorks => '此文件夹中没有作品';

  @override
  String get thumbnailPickImage => '选择图片';

  @override
  String get thumbnailImageLoadFailed => '无法加载图片';

  @override
  String get thumbnailPreviewFailed => '无法显示预览';

  @override
  String get thumbnailSaveFailed => '无法保存缩略图';

  @override
  String get thumbnailVideoInfoFailed => '无法读取视频信息';

  @override
  String thumbnailCurrentFrame(int current, int total) {
    return '当前帧：$current / $total';
  }

  @override
  String get thumbnailStillImageOneFrame => '静态图片按1帧处理。';

  @override
  String get thumbnailLastSavedFrame => '最后保存的帧';

  @override
  String get thumbnailSelectFrame => '指定帧';

  @override
  String get commonApply => '应用';

  @override
  String get commonShare => '分享';

  @override
  String get shareCardExportMenu => '导出分享卡片';

  @override
  String get shareCardCreatedTitle => '已创建分享卡片';

  @override
  String get shareCardKeepOriginalNote => '请直接保存或分享原始PNG文件。';

  @override
  String get shareCardSaveToDevice => '保存到设备';

  @override
  String get shareCardSaveDialogTitle => '分享卡片的保存位置';

  @override
  String get shareCardSavedSnackbar => '已保存分享卡片';

  @override
  String shareCardSaveFailedSnackbar(String error) {
    return '无法保存分享卡片：$error';
  }

  @override
  String shareCardImportConfirmTitle(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': '要导入此画笔吗？',
      'tone': '要导入此网点吗？',
      'other': '要导入此图章吗？',
    });
    return '$_temp0';
  }

  @override
  String shareCardAddedSnackbar(String kind, String name) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': '已添加画笔“$name”',
      'tone': '已添加网点“$name”',
      'other': '已添加图章“$name”',
    });
    return '$_temp0';
  }

  @override
  String shareCardWrongKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': '这是画笔的分享卡片，请从画笔列表中导入。',
      'tone': '这是网点的分享卡片，请从网点列表中导入。',
      'stamp': '这是图章的分享卡片，请从图章列表中导入。',
      'other': '这张分享卡片不能从此列表导入，请从卡片上所写种类的列表中导入。',
    });
    return '$_temp0';
  }

  @override
  String shareCardImportFailedSnackbar(String error) {
    return '无法导入分享卡片：$error';
  }

  @override
  String get shareCardSampleHeading => '素材示例与使用的图片';

  @override
  String shareCardSourceImageCount(int count) {
    return '原图 $count 张';
  }

  @override
  String shareCardSourceImageCountFirst(int count, int shown) {
    return '原图 $count 张（显示前 $shown 张）';
  }

  @override
  String get shareCardBuiltInPattern => '内置图案 / 由设置生成';

  @override
  String get shareCardNoSourceImages => '未使用外部图片';

  @override
  String get shareCardCompleteTitle => '分享卡片';

  @override
  String shareCardRestoreHint(String button) {
    return '在NIARIM的“$button”中选择此图片，即可恢复设置和使用的图片。';
  }

  @override
  String get shareCardQrNote => '二维码用于识别此卡片';

  @override
  String get shareCardQrCannotRestore => '仅凭二维码无法恢复素材';

  @override
  String get communityUnfollowAction => '取消关注';

  @override
  String get communityUnfollowedLabel => '已取消关注';

  @override
  String get communityFollowersTitle => '关注者';

  @override
  String get communityFollowersEmpty => '暂无关注者';

  @override
  String get communityFollowersLoadMore => '显示更多';

  @override
  String get communityFollowingListEmpty => '还没有关注任何人';

  @override
  String get communityRecentlyUnfollowedHeader => '最近取消关注的用户';

  @override
  String communityMyWorksStatusScheduled(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '定时公开中 • $dateString';
  }

  @override
  String communityMyWorksStatusScheduledHidden(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '定时公开中 • $dateString • 在作品广场非公开';
  }

  @override
  String get communityMyWorksStatusSchedulePassed =>
      '已过预定公开时间 • 正在确认YouTube的公开处理';

  @override
  String get communityWorkDetailYoutubeOpenFailed => '无法打开YouTube视频';

  @override
  String get communityPlayerNotLinked => '未关联YouTube视频';

  @override
  String get communityPlayerPlaybackFailed => '无法播放YouTube视频';

  @override
  String get communityPlayerRuntimeMissing => '缺少播放所需的组件（WebView2 运行时）';

  @override
  String get communityPlayerRuntimeInstall => '安装并播放';

  @override
  String get communityPlayerRuntimeInstalling => '正在安装…';

  @override
  String get communityPlayerRuntimeInstallFailed => '安装失败，请重试';

  @override
  String communityPlayerTooSmall(int size) {
    return '播放视频需要至少$size×${size}px的显示区域';
  }

  @override
  String get communityPlaybackDeletedTitle => '视频已删除';

  @override
  String get communityPlaybackDeletedBody => '此视频已删除，无法播放。';

  @override
  String get communityPlaybackPrivateTitle => '私享视频';

  @override
  String get communityPlaybackPrivateBody => '发布者的隐私设置禁止播放。';

  @override
  String get communityPlaybackUnavailableTitle => '视频不可用';

  @override
  String get communityPlaybackUnavailableBody => '原因为删除、设为私享或屏蔽之一。';

  @override
  String get communityPlaybackUnknownTitle => '无法检查视频';

  @override
  String get communityPlaybackUnknownBody => '连接或服务故障导致检查失败。';

  @override
  String get communityPlaybackCheckingTitle => '正在检查视频';

  @override
  String get communityPlaybackCheckingBody => '正在确认是否可以播放。';

  @override
  String get communityPlaybackRecheck => '重试';

  @override
  String get communityPlaybackLocalVideoMissingTitle => '此设备上已没有原始视频';

  @override
  String get communityPlaybackLocalVideoMissingBody =>
      '这件作品无法在 YouTube 上播放，发布时使用的视频也没有保存在此设备上，因此无法在此播放。';

  @override
  String get communityPostThumbnailHeading => '缩略图';

  @override
  String get communityPostThumbnailUnreadable => '无法加载图片，请重新选择。';

  @override
  String get communityPostThumbnailApplied => '已在YouTube上设置缩略图';

  @override
  String get communityPostThumbnailAutoHint => '如未指定，将使用YouTube自动生成的缩略图。';

  @override
  String get communityPostThumbnailPickImage => '指定图片';

  @override
  String get communityPostThumbnailPickFrame => '指定视频帧';

  @override
  String get communityPostThumbnailUseAuto => '恢复为自动缩略图';

  @override
  String get communityPostThumbnailWrongFormat => '请指定PNG或JPEG图片';

  @override
  String communityPostThumbnailTooLarge(int mb) {
    return '缩略图图片不能超过${mb}MB';
  }

  @override
  String get communityPostThumbnailPickFailed => '无法选择图片。请选择其他图片。';

  @override
  String get communityPostFramePickerTitle => '选择用作缩略图的帧';

  @override
  String get communityPostFramePickerTimeLabel => '位置';

  @override
  String communityPostFramePickerPosition(String current, String total) {
    return '$current / $total秒';
  }

  @override
  String get communityPostFramePickerUse => '使用此帧';

  @override
  String get communityPostVideoLengthUnavailable =>
      '无法读取此视频。文件可能已损坏，请重新导出作品后再选择。';

  @override
  String get communityPostFrameUnavailable => '无法从视频中获取帧';

  @override
  String get communityPostFrameUnsupported => '此环境无法从视频中提取帧，请选择图片。';

  @override
  String get communityPostFrameFailed => '获取帧失败。请选择其他帧或重试。';

  @override
  String communityPostScheduleTooSoon(int minutes) {
    return '请指定距现在至少$minutes分钟之后的时间';
  }

  @override
  String get communityPostVisibilityPrivateTitle => '私享';

  @override
  String get communityPostVisibilityPrivateHelp => '不会在YouTube和作品广场上公开。';

  @override
  String get communityPostVisibilityScheduledTitle => '定时公开';

  @override
  String get communityPostVisibilityScheduledHelp =>
      '在指定时间前于YouTube设为私享，公开后也会显示在作品广场。';

  @override
  String get communityPostScheduleUnset => '尚未设置公开时间';

  @override
  String communityPostScheduleAt(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '预定公开：$dateString';
  }

  @override
  String get communityPostScheduleChoose => '选择时间';

  @override
  String get communityPostScheduleChange => '更改时间';

  @override
  String get fontDownloadNetworkError => '无法连接网络。';

  @override
  String get fontDownloadUnavailable => '无法读取此字体。';

  @override
  String get fontDownloadCorrupted => '字体文件已损坏。';

  @override
  String get fontCategorySansSerif => '黑体';

  @override
  String get fontCategorySerif => '宋体·衬线';

  @override
  String get fontCategoryDisplay => '装饰';

  @override
  String get fontCategoryHandwriting => '手写风';

  @override
  String get fontCategoryMonospace => '等宽';

  @override
  String fontCatalogEntrySubtitle(String category, String license) {
    return '$category · $license';
  }

  @override
  String fontCatalogEntrySubtitleWithSize(
    String category,
    String license,
    String size,
  ) {
    return '$category · $license · $size';
  }

  @override
  String get brushSettingsPaperGrain => '纸纹与颗粒';

  @override
  String get brushSettingsBristleStreaks => '笔毛纹路';

  @override
  String get brushSettingsDryBrush => '干笔';

  @override
  String get colorPickerCurrentColorLabel => '当前颜色';

  @override
  String get helpShortcutSettingsDesc =>
      '可以为键盘或左手设备的按键分配工具（可细到具体画笔和粗细），或撤销、重做、播放、逐帧移动、全选、复制、剪切、粘贴等操作。画布和时间轴中都可以使用。如果要分配的组合键已用于其他操作，会先确认是否替换。';

  @override
  String get themePreviewCardTitle => '界面预览';

  @override
  String get themePreviewCardSubtitle => '项目列表示例';

  @override
  String themePreviewCardViewAll(int count) {
    return '点按查看全部$count个界面';
  }

  @override
  String themePreviewCardViewAllClick(int count) {
    return '点击查看全部$count个界面';
  }

  @override
  String get themePreviewCloseTooltip => '关闭预览';

  @override
  String get themePreviewSampleCaption => '配色示例';

  @override
  String get themePreviewPreviousScreen => '上一个界面';

  @override
  String get themePreviewNextScreen => '下一个界面';

  @override
  String get themePreviewHideControls => '隐藏操作栏';

  @override
  String get themePreviewShowControls => '显示操作栏';

  @override
  String get themePreviewThumbnailSemantics => '用当前主题绘制的项目列表缩略示例';

  @override
  String get themePreviewScreenSplash => '启动页';

  @override
  String get themePreviewScreenProjects => '项目列表';

  @override
  String get themePreviewScreenProjectDetail => '项目详情';

  @override
  String get themePreviewScreenCanvas => '画布模式';

  @override
  String get themePreviewScreenTimeline => '时间轴模式';

  @override
  String get themePreviewScreenExport => '导出作品';

  @override
  String get themePreviewScreenSaves => '存档管理';

  @override
  String get themePreviewScreenWorkDetail => '作品广场：作品详情';

  @override
  String get themePreviewScreenPost => '作品广场：发布作品';

  @override
  String get themePreviewScreenAuthor => '投稿者的作品';

  @override
  String get themePreviewScreenNotifications => '通知';

  @override
  String get themePreviewSampleProjectName => '我的第一部动画';

  @override
  String get themePreviewSampleWorkTitle1 => '雨后的约定';

  @override
  String get themePreviewSampleWorkTitle2 => '黎明的冒险';

  @override
  String get themePreviewSampleWorkTitle3 => '最后的旋律';

  @override
  String get themePreviewSampleArtist => '示例作者';

  @override
  String get themePreviewSampleStudio => '朝风工作室';

  @override
  String get themePreviewSampleDescriptionLabel => '说明';

  @override
  String get themePreviewSampleDescriptionHint => '输入说明';

  @override
  String get workspaceToolbarSizeLabel => '工具显示大小';

  @override
  String get pcLayoutAutoFoldTitle => '自动收起工具窗口';

  @override
  String get pcLayoutAutoFoldHelp =>
      '仅在缩小高度后仍放不下时，暂时收起最近未使用的窗口。正在使用的窗口保持打开，空间恢复后会重新展开。关闭后仅在列内滚动。';

  @override
  String get pcLayoutResetWorkspace => '重置工作区';

  @override
  String get pcLayoutInstruction =>
      '在预览中拖动窗口边缘可调整宽度和高度，长按左上角的手柄可移动窗口或与其他窗口交换。双指缩放可放大。';

  @override
  String get brushNibWidthRatio => '笔尖宽度（相对高度）';

  @override
  String get brushFoldEndTaper => '折叠末端收尖';

  @override
  String get timelineSelectionScenes => '场景';

  @override
  String get timelineSelectionClips => '素材片段';

  @override
  String get helpShowAllTopics => '显示所有主题';

  @override
  String get transferExportFileFailed => '无法创建迁移文件。';

  @override
  String get transferImportFileFailed => '无法读取迁移文件。';

  @override
  String get transferImportInterrupted => '导入未能完成。已导入的项目仍然保留。';

  @override
  String get transferImportStepSettings => '设置、主题和调色板';

  @override
  String get transferImportStepDeviceData => '设备偏好设置和已保存项目';

  @override
  String get transferImportStepProjects => '项目';

  @override
  String get transferImportCompletedSteps => '已完成的步骤';

  @override
  String get transferImportFailedStep => '中断的步骤（可能已应用部分更改）';

  @override
  String get transferImportPendingSteps => '尚未开始的步骤';

  @override
  String get communityChannelRefreshRetry => '无法更新 YouTube 频道信息，请重试。';

  @override
  String get timelineAutofillBatchCancelled => '已取消自动上色。';

  @override
  String timelineAutofillFailedFrames(int count) {
    return '$count 帧未能完成自动上色。';
  }

  @override
  String get timelineAutofillFileError => '无法访问部分文件数据。';

  @override
  String get timelineAutofillProcessingError => '处理绘图数据时出错。';

  @override
  String get timelineAutofillBatchFailed => '自动上色因错误中断。';

  @override
  String get pcBinEmpty => '还没有素材';

  @override
  String pcBinSceneFrames(int count) {
    return '$count 帧';
  }

  @override
  String get pcInspectorHint => '在时间轴上选择素材后，可在此调整位置、大小、不透明度等。';

  @override
  String get pcPaneInspector => '详情';

  @override
  String get pcPaneProgram => '预览';

  @override
  String get pcTimelineZoomIn => '放大时间轴';

  @override
  String get pcTimelineZoomOut => '缩小时间轴';

  @override
  String get communityTagLockedMessage => '此标签已锁定，只有投稿者可以编辑。';

  @override
  String get communityTagEditPrompt => '要编辑此标签吗？';

  @override
  String get communityTagSearchAction => '搜索此标签';

  @override
  String get communityTagDeleteConfirm => '确定删除此标签吗？';

  @override
  String get communityTagLockAction => '锁定';

  @override
  String get communityTagUnlockAction => '解锁';

  @override
  String get communityTagUnlockBeforeDelete => '删除此标签前，发布者必须先解锁。';

  @override
  String get settingsSupportTitle => '帮助与联系';

  @override
  String get settingsSupportEmailCopied => '已复制邮箱地址';

  @override
  String get settingsGroupGeneral => '常规';

  @override
  String get settingsGroupDrawing => '绘画与输入';

  @override
  String get settingsGroupAppearance => '外观与界面';

  @override
  String get settingsGroupDataSupport => '数据与支持';

  @override
  String get settingsSupportForm => '打开联系表单';

  @override
  String get settingsSupportLinkFailed => '无法打开联系表单。';

  @override
  String get settingsRateAppTitle => '评价应用';

  @override
  String get settingsRateAppSubtitle => '在商店中评分或写评价';

  @override
  String get settingsRateAppLinkFailed => '无法打开商店。';

  @override
  String get canvasToolbarToggleTooltip => '展开或收起工具栏';

  @override
  String get canvasFrameStripToggleTooltip => '展开或收起帧列表';

  @override
  String get canvasFirstPanelsHint =>
      '在下方工具栏中，点击“画笔设置”可选择画笔，点击颜色圆圈可选择颜色。如果看不到这些按钮，请横向滚动工具栏。';

  @override
  String get canvasEdgeDoubleTapHint => '双击屏幕边缘可移动到上一帧或下一帧';

  @override
  String get canvasFirstPanelsHintPc => '画笔和颜色面板已打开。可以通过右上角的“PC布局设置”按钮打开或关闭面板。';

  @override
  String get windowHeightRecommendation => '窗口高度不足 800px，部分画面可能显示不全。建议把窗口调高一些。';

  @override
  String get layerPanelToggleFolderTooltip => '展开或收起文件夹';

  @override
  String get layerPanelShowLayerTooltip => '显示图层';

  @override
  String get layerPanelHideLayerTooltip => '隐藏图层';

  @override
  String get layerPanelMergeDownTooltip => '与下方图层合并';

  @override
  String get timelineVideoTrackShowingFrames => '正在显示视频画面（点按切换为声音波形）';

  @override
  String get timelineVideoTrackShowingWaveform => '正在显示声音波形（点按切换为视频画面）';

  @override
  String get timelineVideoSoundFollowsSpeed => '声音也以相同速度播放';

  @override
  String get timelineVideoSoundFollowsSpeedHint =>
      '关闭时，声音从片段开头以正常速度播放，只改变画面的速度。';

  @override
  String get timelinePitchLabel => '音高（半音）';

  @override
  String get timelinePitchHint =>
      '改变速度不会改变音高。可以在这里单独升高或降低音高。点“跟随速度”，音高会像磁带变速一样随速度变化。';

  @override
  String get timelinePitchMatchSpeed => '跟随速度';

  @override
  String get timelinePitchReset => '原始音高';

  @override
  String get timelinePitchInputLabel => '输入半音';

  @override
  String get timelinePitchInvalid => '请输入 -24 到 +24 之间的数（可以有小数）。';

  @override
  String get keyframeRetimeTitle => '关键帧速度';

  @override
  String get keyframeRetimeHint => '按速度改变所选范围内关键帧的间隔。值和缓动保持不变，范围外的关键帧不会移动。';

  @override
  String get keyframeRetimeFrom => '范围的第一个关键帧';

  @override
  String get keyframeRetimeTo => '范围的最后一个关键帧';

  @override
  String get keyframeRetimeClash => '使用此速度会让两个关键帧落在同一帧、超过范围后面的关键帧，或超出场景的结尾。';

  @override
  String keyframeRetimePreview(String before, String after) {
    return '关键帧位置：$before → $after';
  }

  @override
  String get keyframePreviewGestureHint => '拖动预览可移动。双指捏合或旋转可缩放或转动。';

  @override
  String get settingsAccountDeletionTitle => '删除 NIARIM 账号';

  @override
  String get accountDeletionConfirmTitle => '要删除账号吗？';

  @override
  String get accountDeletionConfirmBody =>
      '删除账号后，将无法使用与该账号关联的欧泊、任务和高级会员等内容。此操作无法撤销。确认后，将打开官方网站的手续页面。';

  @override
  String get accountDeletionConfirmButton => '删除账号';

  @override
  String get settingsAccountDeletionSubtitle => '前往官方网站办理';

  @override
  String get settingsAccountDeletionLinkFailed => '无法打开账号删除页面。';

  @override
  String get settingsCommerceDisclosure => '特定商业交易法相关标示';

  @override
  String get settingsCommerceDisclosureLinkFailed => '无法打开特定商业交易法相关标示页面。';

  @override
  String get communitySampleReportUnavailable => '无法举报示例作品或创作者。';

  @override
  String get communityReportAuthor => '举报用户';

  @override
  String get communityReportReason => '举报原因（仅运营方可见）。儿童安全相关问题请在开头加上 [CSAE]。';

  @override
  String get communityReportSend => '发送举报';

  @override
  String get communityReportSent => '已向运营方发送举报';

  @override
  String get communityChildSafetyStandards => '查看儿童安全标准';

  @override
  String get communityModerationSaved => '已保存更改';

  @override
  String get communityModerationFailed => '无法完成操作。请稍后重试。';

  @override
  String get communityBlockAuthor => '屏蔽用户';

  @override
  String get communityUnblockAuthor => '解除屏蔽';

  @override
  String get communityBlockPrivacyNotice =>
      '登录作品广场时，双方都不会看到对方的投稿。双方之间的关注也会取消，即使解除屏蔽也不会恢复。对方不会收到通知。';

  @override
  String get communityBlockedUsers => '已屏蔽的用户';

  @override
  String get communityBlockedUsersEmpty => '你还没有屏蔽任何用户。';

  @override
  String get canvasViewActions => '画布显示';

  @override
  String get canvasViewZoomIn => '放大';

  @override
  String get canvasViewZoomOut => '缩小';

  @override
  String get canvasViewActualPixels => '实际大小';

  @override
  String get canvasViewRotateLeft => '向左旋转';

  @override
  String get canvasViewRotateRight => '向右旋转';

  @override
  String get canvasViewResetRotation => '重置旋转';

  @override
  String get canvasViewFlipHorizontal => '水平翻转显示';

  @override
  String get canvasViewFlipVertical => '垂直翻转显示';

  @override
  String get projectDetailShowPlaybackControls => '显示播放控制';

  @override
  String get projectDetailHidePlaybackControls => '隐藏播放控制';

  @override
  String get filterSaveSettings => '保存此设置';

  @override
  String get filterLoadSettings => '应用已保存的设置';

  @override
  String get filterSettingsName => '设置名称';

  @override
  String get filterSettingsEmpty => '此滤镜暂无已保存的设置。';

  @override
  String get filterSettingsSaved => '已保存滤镜设置';

  @override
  String get filterSettingsOverwriteTitle => '已有同名设置';

  @override
  String filterSettingsOverwriteBody(String name) {
    return '“$name”已经保存。用当前设置覆盖它吗？之前保存的内容将消失。';
  }

  @override
  String get makingRecordProject => '记录此作品的制作过程';

  @override
  String get makingRecordProjectHint =>
      '默认关闭。开启后，每次绘制、撤销或重做时只记录变化的部分。会占用设备存储空间。';

  @override
  String get makingStartFrame => '开始帧';

  @override
  String get makingPlay => '播放制作过程';

  @override
  String get makingTitle => '制作过程';

  @override
  String get makingEmpty => '此作品没有制作记录。请在作品详情中开启记录后继续编辑。';

  @override
  String get makingEmptyRecordingOn => '记录已开启。在画布上绘画后，制作过程会记录在这里。';

  @override
  String get makingLoadFailed => '无法加载制作记录';

  @override
  String get makingStorageLimit => '制作记录已达到2GB上限。自动记录已停止，现有记录会保留。';

  @override
  String get makingExportLength => '视频时长';

  @override
  String makingExportLengthOriginal(String duration) {
    return '原始时长（$duration）';
  }

  @override
  String get makingExportSpeedOriginal => '原速';

  @override
  String makingExportSpeedTimes(int times) {
    return '$times倍速';
  }

  @override
  String makingExportLengthWithSpeed(String duration, String speed) {
    return '$duration（约$speed倍速）';
  }

  @override
  String get makingFormatWebm => 'WebM';

  @override
  String get makingExportLabel => '导出制作过程';

  @override
  String get makingExportComplete => '制作过程视频已导出。';

  @override
  String get makingExportFailed => '无法导出制作过程视频。';

  @override
  String get makingDeleteHistory => '删除制作记录';

  @override
  String get makingDeleteHistoryConfirm => '删除此作品的所有制作快照和记录？此操作无法撤销。';

  @override
  String get makingDeleteFailed => '无法删除制作记录。';

  @override
  String get makingHistoryDeleted => '制作记录已删除。';

  @override
  String makingFrameCounter(int current, int total) {
    return '快照 $current / $total';
  }

  @override
  String get makingSkipToFirst => '跳到第一个快照';

  @override
  String get makingStepBack => '后退一个快照';

  @override
  String get makingStepForward => '前进一个快照';

  @override
  String get makingSkipToLast => '跳到最后一个快照';

  @override
  String get opalGiftPresentBox => '礼物箱';

  @override
  String opalGiftUnclaimedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count份礼物尚未领取',
    );
    return '$_temp0';
  }

  @override
  String get opalGiftPresentEmpty => '没有可领取的礼物';

  @override
  String get opalGiftPresentEmptyHint => '运营方赠送的礼物会送到这里。超过领取期限的礼物不会显示。';

  @override
  String get opalGiftClaim => '领取';

  @override
  String get opalGiftClaimed => '已领取';

  @override
  String opalGiftClaimUntil(DateTime deadline) {
    final intl.DateFormat deadlineDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String deadlineString = deadlineDateFormat.format(deadline);

    return '领取期限：$deadlineString';
  }

  @override
  String opalGiftReceived(String amount) {
    return '已领取$amount';
  }

  @override
  String get opalGiftPresentExpired => '这份礼物已超过领取期限。';

  @override
  String get opalGiftPresentEnded => '这份礼物已无法领取。';

  @override
  String get opalGiftLoadFailed => '无法加载礼物';

  @override
  String get opalGiftReload => '重新加载';

  @override
  String get opalGiftClaimFailed => '领取失败。请检查网络连接后重试。';

  @override
  String get opalGiftSignInRequired => 'Google 账号登录已过期。请重新登录。';

  @override
  String get opalCouponEnter => '输入兑换码';

  @override
  String get opalCouponIntro => '输入在社交媒体等处发放的兑换码，即可领取欧泊。';

  @override
  String get opalCouponOfferTitle => '有兑换码吗？';

  @override
  String get opalCouponOfferBody => '输入兑换码即可领取欧泊。之后也可以在“欧泊与奖励”页面输入。';

  @override
  String get opalCouponField => '兑换码';

  @override
  String get opalCouponFieldHint => '例：ABCD-2345-EFGH';

  @override
  String get opalCouponFieldHelper => '不区分大小写、空格和连字符';

  @override
  String get opalCouponLater => '稍后';

  @override
  String get opalCouponErrorFormat => '兑换码为4～32个英文字母和数字。请检查输入的内容。';

  @override
  String get opalCouponErrorNotFound => '找不到此兑换码。请检查输入的内容。';

  @override
  String get opalCouponErrorEnded => '此兑换码已停止发放。';

  @override
  String get opalCouponErrorExpired => '此兑换码已过期。';

  @override
  String get opalCouponErrorNotYet => '此兑换码尚不能使用。请在发放开始后输入。';

  @override
  String get opalCouponErrorLimit => '此兑换码已达到发放数量上限。';

  @override
  String get opalCouponErrorUsed => '此账号已使用过此兑换码。';

  @override
  String get opalCouponErrorNewOnly => '此兑换码仅限新注册的账号使用。';

  @override
  String get opalCouponErrorNotEligible => '此账号无法使用此兑换码。';

  @override
  String get opalCouponErrorRateLimited => '输入次数过多，已暂停受理。请约1小时后再输入。';

  @override
  String get rewardUnlockHistoryPresent => '礼物';

  @override
  String get rewardUnlockHistoryCoupon => '兑换码';

  @override
  String loginAdDoubleEarned(String amount) {
    return '获得了$amount';
  }

  @override
  String loginAdDoubleOffer(String amount) {
    return '观看广告，可再获得普通广告2倍的$amount';
  }

  @override
  String loginAdDoubleRemaining(int count) {
    return '今天还可以观看$count次双倍奖励广告';
  }

  @override
  String get loginAdDoubleWatch => '观看广告';

  @override
  String get loginAdDoubleCheckAgain => '再次确认';

  @override
  String get loginAdDoubleEnded => '双倍奖励广告已结束。领取下一次登录奖励后即可再次观看。';

  @override
  String get loginAdDoublePaused => '双倍奖励广告暂时停止';

  @override
  String get loginAdDoubleOfferChanged => '广告奖励已变更。请确认新的数量后重试。';

  @override
  String get rewardUnlockHistoryAdDouble => '激励广告（双倍）';

  @override
  String opalEarnedMission(String mission) {
    return '完成任务：$mission';
  }

  @override
  String opalEarnedPeriodicMission(String mission, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': '每日',
      'week': '每周',
      'other': '每月',
    });
    return '完成任务：$mission（$_temp0）';
  }

  @override
  String opalEarnedLoginMilestone(int days) {
    return '累计登录$days天达成奖励';
  }

  @override
  String get opalEarnedLoginDaily => '登录奖励';

  @override
  String opalEarnedPresent(String title) {
    return '礼物：$title';
  }

  @override
  String opalEarnedCoupon(String code) {
    return '兑换码：$code';
  }

  @override
  String get filterSelectionTargetNote =>
      '目标是选区本身。仅显示能改变其形状的滤镜。只改变颜色或绘制到新图层的滤镜对选区不起作用，因此已隐藏。';

  @override
  String get filterNotForSelection => '此滤镜不能用于选区本身。请选择能改变其形状的滤镜，例如模糊、变形或像素画。';

  @override
  String get layerPanelMenuSelectionFromLayer => '从图层创建选区';

  @override
  String get privacyPolicyOnlineLink => '打开在线隐私政策';

  @override
  String get licenseTermsOnlineLink => '打开在线版使用条款';

  @override
  String get unsavedChangesDiscard => '丢弃并返回';

  @override
  String get paletteColorRemoved => '已从调色板中删除该颜色';

  @override
  String paletteColorSemantics(String hex) {
    return '颜色 $hex。点按选择，长按删除';
  }

  @override
  String get communityPlazaMenuTooltip => '菜单';

  @override
  String get communityPlazaMenuSwitchAccount => '切换账号';

  @override
  String get communityPlazaMenuAddAccount => '添加账号';

  @override
  String get communityPlazaMenuInUse => '使用中';

  @override
  String get communityPlazaMenuFreePlan => '免费方案';

  @override
  String get communityPlazaMenuPremiumPlan => '高级版';

  @override
  String communityPlazaMenuTapToSwitch(String plan) {
    return '$plan · 点击切换';
  }

  @override
  String get communityPlazaMenuSwitchNote => '切换后，投稿和蛋白石也会变为该账号的。';

  @override
  String communityPlazaMenuBalance(int amount) {
    return '余额 $amount';
  }

  @override
  String get communityPlazaMenuPremiumCheck => '查看合约状态';

  @override
  String get communityPlazaMenuMuteSettingsSub => '词语、标签和用户';

  @override
  String get autofillReferenceImageTitle => '参考线稿';

  @override
  String get autofillReferenceImageHint =>
      '载入背景透明的线稿，点按每个部件所在的位置。点按的区域会涂上该部件的颜色，旁边会显示部件名称。';

  @override
  String get autofillReferenceImageLoad => '载入参考线稿';

  @override
  String get autofillReferenceImageChange => '更换参考线稿';

  @override
  String get autofillReferenceImageRemove => '移除参考线稿';

  @override
  String get autofillReferenceTapTransparent => '请点按透明部分';

  @override
  String get autofillReferenceZoomIn => '放大';

  @override
  String get autofillReferenceZoomOut => '缩小';

  @override
  String get autofillReferencePan => '移动';

  @override
  String get autofillReferenceOpenColorScreen => '点按指定颜色';

  @override
  String get crossPlatformMissionTitle => '手机×Windows联动任务';

  @override
  String get crossPlatformMissionGoal => '在手机版和Windows版中用同一账号登录';

  @override
  String get crossPlatformMissionMobile => '手机版';

  @override
  String get crossPlatformMissionWindows => 'Windows版';

  @override
  String get crossPlatformMissionUnavailable => '无法加载联动任务';
}

/// The translations for Chinese, using the Han script (`zh_Hant`).
class AppLocalizationsZhHant extends AppLocalizationsZh {
  AppLocalizationsZhHant() : super('zh_Hant');

  @override
  String get brushFoldTriggerDepthRatio => '開始折疊的曲線深度（相對筆寬）';

  @override
  String get homeTabProjects => '專案';

  @override
  String get homeTabShared => '共享';

  @override
  String get homeTabTrash => '垃圾桶';

  @override
  String get homeTabWorks => '作品列表';

  @override
  String get homeTabBookmarked => '已收藏';

  @override
  String get homeBookmarkedEmptyTitle => '沒有可顯示的收藏作品';

  @override
  String get homeBookmarkedEmptyBody => '在作品廣場收藏喜歡的公開作品，即可在這裡查看。';

  @override
  String get homeBookmarkedHiddenTitle => '收藏仍然保留';

  @override
  String get homeBookmarkedHiddenBody =>
      '顯示篩選條件或作品的公開狀態可能使作品無法顯示。可在作品廣場檢查顯示篩選條件。';

  @override
  String get homeBookmarkedLoading => '正在載入收藏…';

  @override
  String get homeBookmarkedLoadFailed => '無法載入收藏';

  @override
  String get homeBookmarkedSignInBody => '請在作品廣場連結 Google 帳戶，以載入已儲存的收藏。';

  @override
  String get homeSearchHint => '依專案名稱搜尋';

  @override
  String get homeSearchHintWorks => '依作品名稱搜尋';

  @override
  String get homeSearchHintShared => '依共享檔案名稱搜尋';

  @override
  String get homeSearchHintTrash => '依名稱搜尋垃圾桶';

  @override
  String get homeBackToSplashTooltip => '返回啟動畫面';

  @override
  String get homeFavoritesOnly => '我的最愛';

  @override
  String get homeAddSheetNewProject => '新增專案';

  @override
  String get homeAddSheetNewFolder => '新增資料夾';

  @override
  String get homeSelectionAllSelect => '全選';

  @override
  String get homeSelectionAllDeselect => '取消全選';

  @override
  String homeSelectionCount(int count) {
    return '已選擇$count項';
  }

  @override
  String get homeMoveToTrash => '移至垃圾桶';

  @override
  String homeMoveToTrashConfirm(int count) {
    return '要將$count項移至垃圾桶嗎？';
  }

  @override
  String get commonMove => '移動';

  @override
  String get homeShareFileDialogTitle => '共享檔案';

  @override
  String homeSharedFileTooLarge(String size) {
    return '共享檔案過大，無法開啟。此裝置可開啟不超過 $size 的檔案。';
  }

  @override
  String homeSharedFileNoSpace(String size) {
    return '裝置的可用空間不足，無法開啟共享檔案。請再釋放至少 $size 的空間後重新開啟。';
  }

  @override
  String get homeSharedFileUnreadable => '無法開啟共享檔案。請重新儲存檔案後再開啟。';

  @override
  String get homeShareFileDialogContent => '要將這個共享檔案中的作品儲存到「共享」中的「收到的檔案」嗎？';

  @override
  String homeMissingFontsSnackbar(String names) {
    return '缺少字型：$names';
  }

  @override
  String get homeSharedImportedSnackbar => '已新增至「共享」中的「收到的檔案」';

  @override
  String get homeSharedImportedWithAutofillSnackbar =>
      '已新增至「共享」中的「收到的檔案」，並匯入了自動上色設定';

  @override
  String homeSharedImportFailedSnackbar(String error) {
    return '讀取共享檔案失敗：$error';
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
  String get homeViewLayoutHeading => '顯示方式';

  @override
  String get homeViewLayoutTiles => '縮圖';

  @override
  String get homeViewSizeHeading => '大小';

  @override
  String get homeSortFieldName => '名稱';

  @override
  String get homeSortFieldUpdated => '更新時間';

  @override
  String get homeSortDirectionAscTooltip => '遞增（點一下切換為遞減）';

  @override
  String get homeSortDirectionDescTooltip => '遞減（點一下切換為遞增）';

  @override
  String get homeSharedEmpty => '沒有共享的專案';

  @override
  String homeProjectMeta(int fps, String duration) {
    return '${fps}fps · $duration秒';
  }

  @override
  String get homeTrashLoadingFiles => '正在載入匯出的作品和我建立的共享檔案…';

  @override
  String get homeTrashEmpty => '垃圾桶是空的';

  @override
  String homeTrashNoMatchTitle(String query) {
    return '垃圾桶中沒有與「$query」相符的項目';
  }

  @override
  String get homeTrashNoKindTitle => '垃圾桶中沒有所選類型的項目';

  @override
  String homeTrashNoKindMatchTitle(String query) {
    return '所選類型中沒有與「$query」相符的項目';
  }

  @override
  String homeTrashDeletedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString 已刪除';
  }

  @override
  String get homePermanentDelete => '永久刪除';

  @override
  String get homePermanentDeleteConfirmTitle => '確定要永久刪除嗎？';

  @override
  String get homePermanentDeleteConfirmBody => '此操作無法復原。';

  @override
  String get homeWorksEmpty => '還沒有匯出的作品';

  @override
  String get homeWorksEmptyHint => '從時間軸匯出影片或 GIF 後，就能在這裡看到。';

  @override
  String get homeWorkFolderEmpty => '此資料夾中沒有匯出的作品';

  @override
  String get homeSharedFolderEmpty => '此資料夾中沒有共享的專案';

  @override
  String homeDeleteFolderKeepContents(String name) {
    return '將刪除資料夾「$name」。其中的項目會回到主清單，不會被刪除。';
  }

  @override
  String get homeShareOpenWith => '分享、用相片App等開啟';

  @override
  String get homePreviewFailed => '無法播放預覽';

  @override
  String get homeFirstLaunchMessage => '你可以製作手繪動畫';

  @override
  String get homeFirstLaunchStart => '開始使用';

  @override
  String get homeFirstLaunchSaveFailed => '無法儲存已看過此提示的記錄。請再次點擊「開始使用」。';

  @override
  String get settingsScreenTitle => '設定';

  @override
  String get settingsBasicTitle => '基本';

  @override
  String get settingsBasicSubtitle => 'FPS、語言、繪圖區域';

  @override
  String get settingsBasicSheetTitle => '基本設定';

  @override
  String get settingsDefaultFps => '預設FPS';

  @override
  String get settingsDefaultFpsSubtitle => '新增專案畫面的初始值';

  @override
  String get settingsLanguage => '語言';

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
  String get settingsSearchHint => '搜尋設定...';

  @override
  String get settingsPerformanceTitle => '效能';

  @override
  String get settingsPerformanceSubtitle => '畫質設定、復原次數、垃圾桶、運作速度';

  @override
  String get settingsGestureTitle => '手勢';

  @override
  String get settingsGestureSubtitle => '雙指點按、長按';

  @override
  String get settingsPenTitle => '筆輸入';

  @override
  String get settingsPenSubtitle => '筆壓、傾斜、筆按鈕';

  @override
  String get settingsWorkspaceTitle => '工作區';

  @override
  String get settingsWorkspaceSubtitle => '工具列編輯、面板配置';

  @override
  String get settingsBucketTitle => '油漆桶填色';

  @override
  String get settingsBucketSubtitle => '容差、擴張、潛入線稿下方';

  @override
  String get settingsThemeTitle => '主題、外觀';

  @override
  String get settingsThemeSubtitle => '主題配色、文字色、背景色';

  @override
  String get settingsNotificationsSubtitle => '此裝置的推播通知、作品投稿與公開';

  @override
  String get settingsWatermarkTitle => '浮水印';

  @override
  String get settingsWatermarkSubtitle => '自訂浮水印';

  @override
  String get settingsTransferTitle => '資料轉移';

  @override
  String get settingsTransferSubtitle => '將設定、素材、筆刷匯出/匯入到其他裝置';

  @override
  String get settingsStorageSubtitle => '查看占用空間的內容、清理或刪除全部資料';

  @override
  String get settingsFontTitle => '字型管理';

  @override
  String get settingsFontSubtitle => '新增、搜尋、刪除TTF/OTF字型';

  @override
  String get settingsNoResults => '找不到相關設定項目';

  @override
  String get settingsTermsLicense => '使用條款、授權';

  @override
  String get settingsDrawingAreaTitle => '繪圖區域初始值';

  @override
  String get settingsDrawingAreaHint => '將作為新增專案時的初始值。';

  @override
  String get settingsDrawingAreaWiden => '擴大繪圖區域';

  @override
  String get settingsDrawingAreaScale => '倍率';

  @override
  String settingsScaleValue(String scale) {
    return '$scale倍';
  }

  @override
  String get commonCancel => '取消';

  @override
  String get commonReset => '重設';

  @override
  String get commonCreate => '建立';

  @override
  String get commonChange => '變更';

  @override
  String get commonDelete => '刪除';

  @override
  String get confirmDeleteGenericBody => '確定要刪除嗎？此操作無法復原。';

  @override
  String confirmDeleteNamedBody(String name) {
    return '要刪除「$name」嗎？此操作無法復原。';
  }

  @override
  String get commonFavoriteDeleteBlocked => '已加入我的最愛的項目無法刪除，請先從我的最愛移除。';

  @override
  String get commonSave => '儲存';

  @override
  String commonSavedAsSnackbar(String name) {
    return '已儲存為「$name」';
  }

  @override
  String get commonRestore => '還原';

  @override
  String get commonClose => '關閉';

  @override
  String get commonRename => '重新命名';

  @override
  String get commonCopy => '複製';

  @override
  String get commonCut => '剪下';

  @override
  String get commonPaste => '貼上';

  @override
  String get commonDuplicate => '建立副本';

  @override
  String commonLabelWithValue(String label, String value) {
    return '$label：$value';
  }

  @override
  String get commonOk => '確定';

  @override
  String get gestureSettingsTitle => '手勢設定';

  @override
  String get gestureTwoFingerTap => '雙指點按';

  @override
  String get gestureThreeFingerTap => '三指點按';

  @override
  String get gestureFourOrMoreFingerTap => '四指以上輕觸';

  @override
  String get gestureTwoFingerSwipe => '雙指左右滑動';

  @override
  String get gestureLongPress => '長按';

  @override
  String get gestureHoldEyedropperSection => '長按取色';

  @override
  String get gestureHoldEyedropperTitle => '長按啟動取色';

  @override
  String get gestureHoldEyedropperHint =>
      '使用畫筆或橡皮擦繪圖時，手指不動按住一段時間即可拾取該處顏色並設為目前顏色。';

  @override
  String get gestureHoldEyedropperDurationLabel => '按住時間';

  @override
  String get gestureTouchSection => '手指操作';

  @override
  String get gestureHoldEyedropperNeedsLongPress => '將上方的「長按」設為「滴管」後即可使用。';

  @override
  String get gestureHoldEyedropperUseLongPress => '將長按設為滴管';

  @override
  String gestureHoldEyedropperSecondsValue(String seconds) {
    return '$seconds秒';
  }

  @override
  String get gestureActionUndo => '復原';

  @override
  String get gestureActionRedo => '取消復原';

  @override
  String get gestureActionEyedropper => '滴管';

  @override
  String get gestureActionPanTool => '手形工具';

  @override
  String get gestureActionEraserToggle => '切換橡皮擦';

  @override
  String get gestureActionBrushToggle => '切換筆刷';

  @override
  String get gestureActionFrameMove => '切換影格';

  @override
  String get gestureActionNextTool => '快速切換工具';

  @override
  String get gestureActionOnionSkinToggle => '洋蔥皮開/關';

  @override
  String get gestureActionNone => '不執行任何動作';

  @override
  String get homeDrawerAppTagline => '手繪動畫製作App';

  @override
  String get homeDrawerAutofillPreset => '自動上色設定';

  @override
  String get homeDrawerSettings => '設定';

  @override
  String get gestureActionNoneShort => '無';

  @override
  String get pressureTryDrawHint => '可以用此設定試畫看看（使用觸控筆時會反映實際筆壓）';

  @override
  String get pressureTryDrawClear => '清除';

  @override
  String get penSettingsStabilizationSection => '防手震';

  @override
  String get penSettingsStabilizationStrength => '強度';

  @override
  String get penSettingsStabilizationHint =>
      '減輕筆尖的細小抖動，讓線條更流暢。強度越高抖動越少，但線條會稍微落後於筆尖。設為0時不進行修正。所有筆刷都使用相同的強度。';

  @override
  String get penSettingsTitle => '筆輸入設定';

  @override
  String get penSettingsPalmRejectionTitle => '防誤觸';

  @override
  String get penSettingsPalmRejectionHint =>
      '使用觸控筆時，防止單指觸控造成誤操作。雙指及以上手勢仍可正常使用。';

  @override
  String get penSettingsCurveSection => '筆壓曲線';

  @override
  String get penSettingsCurveHint => '設定越弱，筆壓的起始越平緩；設定越強，起始越陡峭。';

  @override
  String get penSettingsCurveWeak => '弱';

  @override
  String get penSettingsCurveNormal => '普通';

  @override
  String get penSettingsCurveStrong => '強';

  @override
  String get penSettingsCurveCustom => '自訂';

  @override
  String get penSettingsCustomGraphHint =>
      '點擊圖表空白處新增控制點，拖曳控制點移動，雙擊可刪除（起點和終點無法刪除）。';

  @override
  String get penSettingsGraphAxes => '橫軸：筆壓　縱軸：對線條粗細和濃度的影響';

  @override
  String get penSettingsResetCurveButton => '重設為預設值';

  @override
  String get penSettingsPerBrushNote =>
      '※筆壓「反映到大小/不透明度」的設定為各筆刷個別設定（於筆刷設定面板中變更）。';

  @override
  String get penSettingsButtonSection => '筆按鈕設定';

  @override
  String get penSettingsButton1 => '按鈕1';

  @override
  String get penSettingsButton2 => '按鈕2';

  @override
  String get bucketSettingsTitle => '油漆桶填色設定';

  @override
  String get bucketSettingsToleranceSection => '顏色容差';

  @override
  String get bucketSettingsToleranceHint =>
      '調整與點擊位置顏色的差異在多大範圍內仍視為同一區域。數值越大，即使顏色邊界模糊也更容易擴散填色。';

  @override
  String get bucketSettingsExpandSection => '擴張';

  @override
  String get bucketSettingsExpandHint => '將填色區域向外擴張指定像素數，用於覆蓋與線稿之間的細小縫隙（漏填部分）。';

  @override
  String get bucketSettingsUnderLineTitle => '潛入線稿下方';

  @override
  String get bucketSettingsUnderLineHint =>
      '擴張部分不會直接覆蓋線稿，而是在保持線條外觀的同時，將填色繪製到現有像素的背後，減少線條反鋸齒邊緣處出現的縫隙。';

  @override
  String get bucketSettingsUnderLineDisabledHint => '當「擴張」為0px時無效果。';

  @override
  String fontCatalogSearchHint(int count) {
    return '以字型名稱搜尋...（共$count種字型）';
  }

  @override
  String get fontCatalogCategories => '字型分類';

  @override
  String get fontCatalogAll => '全部';

  @override
  String get fontCatalogNoResults => '找不到相符的字型';

  @override
  String get rulerPanelTitle => '尺規';

  @override
  String get rulerTypeLine => '直線尺';

  @override
  String get rulerTypeEllipse => '橢圓尺';

  @override
  String get rulerTypeRadial => '集中線尺';

  @override
  String get rulerTypeOnePoint => '一點透視';

  @override
  String get rulerTypeTwoPoint => '兩點透視';

  @override
  String get rulerTypeThreePoint => '三點透視';

  @override
  String get rulerTypeFisheye => '魚眼透視';

  @override
  String get rulerTypeCurve => '曲線尺';

  @override
  String get rulerTypeRotational => '旋轉對稱尺';

  @override
  String get rulerTypeRadialMirror => '放射對稱尺';

  @override
  String get rulerTypeMirror => '線對稱尺';

  @override
  String get rulerSnap => '吸附到尺規';

  @override
  String get rulerDivisions => '分割數';

  @override
  String get compositionGuideTitle => '構圖輔助線';

  @override
  String get compositionGuideGoldenSpiral => '黃金螺旋';

  @override
  String get compositionGuidePhiGrid => '黃金比例網格';

  @override
  String get compositionGuideGoldenTriangles => '黃金三角形';

  @override
  String get compositionGuideRuleOfThirds => '三分法';

  @override
  String get compositionGuideDiagonalMethod => '對角線構圖';

  @override
  String get compositionGuideDynamicSymmetry => '動態對稱';

  @override
  String get compositionGuideRotate90 => '旋轉90°';

  @override
  String get compositionGuideFlipHorizontal => '水平翻轉';

  @override
  String get compositionGuideHintLocked => '鎖定黃金比例，可移動、旋轉並等比例調整大小。';

  @override
  String get compositionGuideHintFree => '自由比例，可分別拖動四角調整寬高。';

  @override
  String get transferScreenTitle => '資料轉移（.niatra）';

  @override
  String get transferInstructionHint => '請選擇要轉移到其他裝置的項目。';

  @override
  String get transferItemSettings => '設定';

  @override
  String get transferItemMaterials => '素材';

  @override
  String get transferItemBrush => '筆刷';

  @override
  String get transferItemPresets => '自動上色設定';

  @override
  String get transferItemTheme => '主題';

  @override
  String get transferItemPalette => '調色盤（取色器、像素畫專用）';

  @override
  String get transferProjectsSectionTitle => '製作中的專案（可選）';

  @override
  String get transferProjectsHint => '只需選擇要包含在轉移內容中的專案。所選專案將連同素材與字型一起完整轉移。';

  @override
  String get transferProjectsEmpty => '尚無專案。';

  @override
  String get transferImport => '匯入';

  @override
  String get transferExport => '匯出';

  @override
  String get transferExportSuccessSnackbar => '已匯出.niatra檔案';

  @override
  String get transferImportSuccessSnackbar => '已匯入.niatra檔案';

  @override
  String transferImportAddedCopiesSnackbar(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已匯入.niatra檔案。有$count項與本裝置的內容不同：已保留本裝置的版本，匯入的版本已以「$name」等名稱新增',
      one: '已匯入.niatra檔案。有1項與本裝置的內容不同：已保留本裝置的版本，匯入的版本已新增為「$name」',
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
          '匯入的快捷鍵「$name」（$combo）等$count個未新增，因為本裝置已將相同的按鍵用於其他操作。如需使用，請在快捷鍵設定中以其他按鍵新增',
      one: '匯入的快捷鍵「$name」（$combo）未新增，因為本裝置已將相同的按鍵用於其他操作。如需使用，請在快捷鍵設定中以其他按鍵新增',
    );
    return '$_temp0';
  }

  @override
  String get folderManagementTitle => '資料夾管理';

  @override
  String get folderManagementCreateNew => '新增';

  @override
  String get folderManagementEmpty => '還沒有資料夾';

  @override
  String get folderCreateFailed => '無法建立資料夾。請重試。';

  @override
  String get folderChangesSaveFailed => '無法儲存資料夾變更。請再試一次。';

  @override
  String get folderChangesPartiallySaved => '僅儲存了部分變更。請檢查清單後再試一次。';

  @override
  String get folderNameLabel => '資料夾名稱';

  @override
  String get folderMoveToTitle => '移至資料夾';

  @override
  String folderMoveSheetSemanticsLabel(String name) {
    return '將「$name」移至資料夾';
  }

  @override
  String folderColorOptionSemanticsLabel(String code) {
    return '資料夾顏色 $code';
  }

  @override
  String colorPickerCurrentColorSemanticsLabel(String code) {
    return '所選顏色 $code';
  }

  @override
  String get folderNone => '無資料夾';

  @override
  String folderMovedIntoSnackbar(String folder) {
    return '已移至「$folder」';
  }

  @override
  String get folderMovedOutSnackbar => '已移出資料夾';

  @override
  String creativeFolderDeleteBody(String name) {
    return '要刪除「$name」嗎？其中的素材會移到「無資料夾」。';
  }

  @override
  String get creativeAssetNameLabel => '名稱';

  @override
  String creativeAssetNameEmptyHint(String defaultName) {
    return '留空將以「$defaultName」建立。';
  }

  @override
  String get commonAdd => '新增';

  @override
  String get commonSearch => '搜尋';

  @override
  String get autofillPresetSelectionTitle => '要使用的自動上色設定';

  @override
  String get autofillPresetSelectionHint =>
      '只選擇本專案中使用的自動上色設定，可以讓分配部件時的清單更簡潔、更易於檢視。';

  @override
  String autofillPresetSelectionPartCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count個部件',
    );
    return '$_temp0';
  }

  @override
  String get autofillPresetSelectionButton => '選擇要使用的自動上色設定';

  @override
  String autofillPresetSelectionCountLabel(int count) {
    return '自動上色設定：已選$count個';
  }

  @override
  String get commonEdit => '編輯';

  @override
  String get commonFavoriteToggle => '切換我的最愛';

  @override
  String get commonIncrease => '增加';

  @override
  String get commonDecrease => '減少';

  @override
  String get commonPlay => '播放';

  @override
  String get commonPause => '暫停';

  @override
  String get fontCatalogDownloadTooltip => '下載字型';

  @override
  String get timelineBackToCanvasTooltip => '儲存並返回畫布';

  @override
  String get timelineBackToProjectListTooltip => '返回專案列表';

  @override
  String get timelineBackToProjectListSaveButton => '儲存並返回';

  @override
  String get timelineSkipToStart => '跳到第一個影格';

  @override
  String get timelineStepBack => '後退一個影格';

  @override
  String get timelineStepForward => '前進一個影格';

  @override
  String get timelineSkipToEnd => '跳到最後一個影格';

  @override
  String get timelineLoopOnTooltip => '循環播放：開啟（點一下關閉）';

  @override
  String get timelineLoopOffTooltip => '循環播放：關閉（點一下開啟）';

  @override
  String get quickToolPanelTitle => '快速切換工具設定';

  @override
  String get quickToolBrushUnavailable => '找不到筆刷';

  @override
  String get quickToolEmpty => '尚未登錄任何工具';

  @override
  String get quickToolAddCurrentBrush => '新增目前的筆刷';

  @override
  String get quickToolEraser => '橡皮擦';

  @override
  String get quickToolEyedropper => '滴管';

  @override
  String get quickToolBucket => '油漆桶';

  @override
  String quickToolSizeDialogTitle(String brushName) {
    return '$brushName的大小';
  }

  @override
  String get settingsShortcutTitle => '快捷鍵設定';

  @override
  String get settingsShortcutSubtitle => '為鍵盤、左手裝置分配工具與操作';

  @override
  String get shortcutSettingsTitle => '快捷鍵設定';

  @override
  String get shortcutSettingsHint =>
      '可以為鍵盤或左手裝置的按鍵分配工具（可細到具體畫筆和粗細）或復原/取消復原等操作。畫布模式、時間軸模式皆可使用。';

  @override
  String get shortcutEmpty => '尚未註冊任何快捷鍵';

  @override
  String get shortcutResetButton => '恢復預設快捷鍵';

  @override
  String get shortcutResetConfirmTitle => '要恢復預設快捷鍵嗎？';

  @override
  String get shortcutResetConfirmBody => '新增的快捷鍵將被刪除，變更或刪除過的快捷鍵將恢復為最初的分配。';

  @override
  String get shortcutResetConfirmAction => '恢復';

  @override
  String get shortcutResetDone => '已恢復預設快捷鍵。';

  @override
  String get shortcutCaptureTitle => '請按下按鍵';

  @override
  String get shortcutCaptureHint =>
      '請按下想要設定的按鍵組合（可同時按住Ctrl/Shift/Alt等輔助鍵）。按Esc取消。';

  @override
  String shortcutChooseActionTitle(String combo) {
    return '要為$combo分配什麼？';
  }

  @override
  String get shortcutActionTypeTool => '選擇工具';

  @override
  String get shortcutActionTypeCommand => '主要操作';

  @override
  String get shortcutCommandUndo => '復原';

  @override
  String get shortcutCommandRedo => '取消復原';

  @override
  String get shortcutCommandToggleLayerPanel => '切換圖層面板（畫布）';

  @override
  String get shortcutCommandPlayPause => '播放/暫停（時間軸）';

  @override
  String get shortcutCommandPreviousFrame => '後退1個影格（時間軸）';

  @override
  String get shortcutCommandNextFrame => '前進1個影格（時間軸）';

  @override
  String get shortcutCommandSelectAll => '全選';

  @override
  String get shortcutCommandCopy => '複製';

  @override
  String get shortcutCommandCut => '剪下';

  @override
  String get shortcutCommandPaste => '貼上';

  @override
  String get shortcutConflictTitle => '該按鍵已被分配';

  @override
  String shortcutBindingName(String key, String action) {
    return '$key：$action';
  }

  @override
  String shortcutConflictBody(String combo, String existingLabel) {
    return '$combo已經分配給了「$existingLabel」。要覆蓋嗎？';
  }

  @override
  String get shortcutConflictOverwrite => '覆蓋';

  @override
  String get materialListTitle => '素材管理';

  @override
  String materialRemoveUnused(int count) {
    return '刪除未使用素材（$count）';
  }

  @override
  String get materialEmptyTitle => '沒有素材';

  @override
  String get materialEmptyHint => '從時間軸新增圖片、影片、音訊後，\n將顯示在這裡';

  @override
  String get materialUsedLabel => '使用中';

  @override
  String get materialUnusedLabel => '未使用';

  @override
  String get materialMissingLabel => '缺少';

  @override
  String get materialDeleteTooltipUsed => '使用中，無法刪除';

  @override
  String get materialRemoveOneConfirmTitle => '要刪除該素材嗎？';

  @override
  String get materialRemoveUnusedConfirmTitle => '要批次刪除未使用的素材嗎？';

  @override
  String get materialRemoveUnusedConfirmBody => '將刪除專案中未被任何地方參照的全部素材。此操作無法復原。';

  @override
  String materialRemovedSnackbar(int count) {
    return '已刪除$count個未使用素材';
  }

  @override
  String get watermarkEmptyTitle => '還沒有登錄的浮水印';

  @override
  String get watermarkEmptyHint => '點擊右下角的+新增圖片或文字浮水印';

  @override
  String get watermarkAddFromImage => '從圖片新增';

  @override
  String get watermarkAddText => '輸入文字';

  @override
  String get watermarkImageImportFailed => '無法載入圖片，請重新選擇。';

  @override
  String get watermarkAddedSnackbar => '已新增浮水印';

  @override
  String get watermarkTextDialogTitle => '新增文字浮水印';

  @override
  String get watermarkTextFieldLabel => '要顯示的文字';

  @override
  String get watermarkTextColorLabel => '文字顏色';

  @override
  String get watermarkTextColorTapHint => '點擊選擇顏色';

  @override
  String get watermarkDropShadowLabel => '投影';

  @override
  String get watermarkShadowColorLabel => '陰影顏色';

  @override
  String get watermarkShadowOffsetXLabel => '陰影位置X';

  @override
  String get watermarkShadowOffsetYLabel => '陰影位置Y';

  @override
  String get watermarkShadowBlurLabel => '陰影模糊';

  @override
  String get watermarkOutlineLabel => '描邊';

  @override
  String get watermarkOutlineColorLabel => '描邊顏色';

  @override
  String get watermarkOutlineWidthLabel => '描邊粗細';

  @override
  String get premiumActiveLabel => 'Premium已啟用';

  @override
  String get premiumVsTitle => '免費版 vs Premium';

  @override
  String get premiumHeroTitle => '最長 2 小時，還可隱藏片尾標誌。';

  @override
  String get premiumHeroHighlightDuration => '片長最長2小時';

  @override
  String get premiumHeroHighlightWatermark => '顯示或隱藏官方片尾標記';

  @override
  String get premiumHeroHighlightGrading => '色調曲線 /\n階調調整';

  @override
  String get premiumPlanSectionTitle => '方案';

  @override
  String get premiumCheckoutPending => '正在透過 Google Play 辦理購買手續。';

  @override
  String get premiumCheckoutStartFailed => '無法開啟 Google Play 購買頁面。請重新選擇方案。';

  @override
  String get premiumErrorSignInRequired => '購買前，請使用Google帳戶登入，並連線至確認購買的伺服器。';

  @override
  String get premiumErrorStoreUnavailable => '無法連線至 Google Play。請檢查網路後再試一次。';

  @override
  String get premiumErrorProductUnavailable => '無法取得方案資訊。請稍後再試一次。';

  @override
  String get premiumErrorVerifierUnavailable =>
      '無法連線至確認購買的伺服器，因此無法開始購買。請稍後再試一次。';

  @override
  String get premiumErrorNotConfirmed => '伺服器無法確認此次購買。請透過「恢復購買」重新確認。';

  @override
  String get premiumErrorNoValidPurchase => '無法確認有效的 Google Play 購買。';

  @override
  String get premiumErrorVerificationFailed => '購買確認失敗。請透過「恢復購買」重新確認。';

  @override
  String get premiumErrorPurchaseFailed => '無法完成購買。請再試一次。';

  @override
  String get premiumRestoreFailed => '無法還原購買紀錄，請再試一次。';

  @override
  String get premiumStoreUnavailable => '無法載入商店的購買資訊。請檢查網路連線後再試一次。';

  @override
  String get premiumYearlyTitle => '年繳方案';

  @override
  String get premiumYearlyPrice => '5,500日圓/年';

  @override
  String get premiumYearlyOriginalPrice => '6,600日圓';

  @override
  String get premiumMonthlyTitle => '月繳方案';

  @override
  String premiumYearlyPerMonth(String price) {
    return '每月$price';
  }

  @override
  String premiumYearlySaving(String price) {
    return '比月繳方案12個月省$price';
  }

  @override
  String get premiumRestorePurchases => '恢復購買';

  @override
  String get premiumManageSubscription => '在Google Play中管理訂閱';

  @override
  String get premiumManageSubscriptionFailed => '無法開啟Google Play的訂閱頁面。';

  @override
  String get premiumCheckoutStartFailedMicrosoft =>
      '無法開啟 Microsoft Store 購買頁面。請重新選擇方案。';

  @override
  String get desktopOAuthBrowserSuccess => '已登入 NIARIM。可以關閉此分頁。';

  @override
  String get desktopOAuthBrowserFailure => 'NIARIM 登入未完成。可以關閉此分頁。';

  @override
  String get premiumManageSubscriptionMicrosoft => '在Microsoft帳戶中管理訂閱';

  @override
  String get premiumManageSubscriptionFailedMicrosoft =>
      '無法開啟Microsoft帳戶的訂閱頁面。';

  @override
  String get premiumAutoRenewNoteMicrosoft =>
      '月繳方案及年繳方案在取消之前會自動續訂。可隨時於Microsoft帳戶之「服務與訂閱」中取消。';

  @override
  String get premiumCancelSubscription => '取消訂閱';

  @override
  String get premiumCancelDialogTitle => '要取消訂閱嗎？';

  @override
  String premiumCancelDialogBody(String date) {
    return '取消後將停止自動續訂，之後不會再扣費。您可以繼續使用Premium，直到$date。已支付的目前週期不予退款。';
  }

  @override
  String get premiumCancelDialogConfirm => '取消訂閱';

  @override
  String get premiumCancelDialogBack => '返回';

  @override
  String get premiumCancelCompleted => '已取消訂閱。在目前週期結束前，您可以繼續使用Premium。';

  @override
  String get premiumErrorCancelFailed => '無法取消訂閱。請稍後再試。';

  @override
  String get premiumRestoreNothingFound =>
      '找不到此Google帳戶可恢復的購買。請確認已使用購買時的Google帳戶登入。';

  @override
  String get premiumRestoreSignInRequired => '若要恢復購買，請使用購買時的Google帳戶登入。';

  @override
  String get premiumRestoredSnackbar => '已恢復購買。Premium已啟用。';

  @override
  String get premiumComparisonFeature => '功能';

  @override
  String get premiumComparisonFree => '免費';

  @override
  String get premiumFeatureDrawing => '動畫製作、繪圖功能';

  @override
  String get premiumFeatureTimeline => '時間軸';

  @override
  String get premiumFeatureExport => '影片匯出';

  @override
  String get premiumDurationExportNote =>
      '完整匯出超過90秒的作品需要 Premium 或延長片長權益。你也可以匯出開頭90秒。';

  @override
  String get premiumFeatureMaxDuration => '最長長度';

  @override
  String get premiumFeatureEndLogo => '官方片尾標記';

  @override
  String get premiumFeatureMakingEndLogo => '製作過程影片的官方片尾標記';

  @override
  String get premiumFeatureGifCornerLogo => 'GIF 角落的 NIARIM 標誌';

  @override
  String get premiumFeatureWatermark => '新增和編輯自訂浮水印';

  @override
  String get premiumFeatureToneCurve => '色調曲線';

  @override
  String get premiumFeatureLevelCorrection => '色階校正';

  @override
  String get premiumFeatureAds => '廣告';

  @override
  String get premiumFeatureCommunityUpload => '作品廣場每日投稿數';

  @override
  String get premiumValueYes => '有';

  @override
  String get premiumValueNo => '無';

  @override
  String get premiumValueRemovable => '可刪除';

  @override
  String get premiumValueDuration2Hours => '2小時';

  @override
  String get premiumValueDuration90Sec => '1.5分鐘';

  @override
  String get premiumValueUploadFree => '1個';

  @override
  String get premiumValueUploadPremium => '3個';

  @override
  String get premiumPlanRecommendedBadge => '推薦';

  @override
  String get premiumMonthlyPrice => '550日圓/月';

  @override
  String get toolbarItemPen => '筆';

  @override
  String get toolbarItemEraser => '橡皮擦';

  @override
  String get toolbarItemBucket => '油漆桶';

  @override
  String get toolbarItemEyedropper => '滴管';

  @override
  String get toolbarItemFinger => '手指';

  @override
  String get toolbarItemPan => '手掌';

  @override
  String get toolbarItemSelect => '選取';

  @override
  String get toolbarItemText => '文字';

  @override
  String get toolbarItemShape => '圖形';

  @override
  String get toolbarItemColor => '顏色';

  @override
  String get workspaceScreenTitle => '工作區設定';

  @override
  String get workspaceToolbarEditSection => '工具列編輯';

  @override
  String get workspaceToolbarEditHint => '以核取方塊選擇要顯示的工具，並可拖曳調整順序。';

  @override
  String get workspaceToolbarPcOnlyHint => '僅在橫向畫面時顯示於工具列';

  @override
  String get workspaceToolbarPanDisabledHint => '手機模式下無法使用';

  @override
  String get workspaceResetToolbarDefault => '回復預設';

  @override
  String get workspacePanelLayoutSection => '面板配置';

  @override
  String get workspaceLeftHandedMode => '左手模式';

  @override
  String get workspaceLeftHandedSubtitlePc => '左右互換面板的位置';

  @override
  String get workspaceLeftHandedSubtitleMobile => '僅可於PC/DeX模式下設定';

  @override
  String get workspacePcModeSection => 'PC模式（DeX）';

  @override
  String get workspacePcModeHint =>
      '在橫向畫面且連接了滑鼠、筆或觸控板時，會自動切換為面板固定排列的專業版面配置。若要手動固定，請於此處指定。在寬度小於600px的螢幕上，即使固定為PC模式，也會使用手機模式的版面配置。';

  @override
  String get workspacePcModeAuto => '自動（橫向畫面+連接滑鼠/筆/觸控板時、建議）';

  @override
  String get workspacePcModeAlwaysPc => '永遠使用PC模式';

  @override
  String get workspacePcModeAlwaysMobile => '永遠使用手機模式';

  @override
  String get workspaceSaveSection => '儲存工作區';

  @override
  String get workspaceSaveHint => '可將左手模式、PC模式、工具列、快速切換工具設定命名儲存，之後隨時叫出。';

  @override
  String get workspaceLoadButton => '載入工作區';

  @override
  String workspaceLoadConfirmBody(String name) {
    return '載入「$name」會取代目前的工作區設定。你可以先儲存目前的設定。';
  }

  @override
  String get workspaceEmptyToolbar => '沒有要顯示的工具';

  @override
  String get workspaceSaveDialogTitle => '儲存工作區';

  @override
  String get workspaceSaveDialogLabel => '名稱（例：動畫用、線稿用）';

  @override
  String get workspaceLoadRightHanded => '右手';

  @override
  String get workspaceLoadLeftHanded => '左手';

  @override
  String get helpScreenTitle => '說明';

  @override
  String get helpSearchHint => '搜尋...';

  @override
  String helpSearchResultCount(int count) {
    return '搜尋結果（$count）';
  }

  @override
  String get helpNoResults => '找不到相符的項目';

  @override
  String get helpCategoryTool => '工具';

  @override
  String get helpCategoryLayer => '圖層';

  @override
  String get helpCategoryAnimation => '動畫';

  @override
  String get helpCategoryDrawing => '繪圖';

  @override
  String get helpCategoryBrush => '筆刷';

  @override
  String get helpCategoryPenInput => '筆輸入';

  @override
  String get helpCategorySave => '儲存';

  @override
  String get helpCategoryProjectManagement => '專案管理';

  @override
  String get helpCategoryExport => '匯出';

  @override
  String get helpCategoryPremium => 'Premium';

  @override
  String get helpCategorySettings => '設定';

  @override
  String get helpCategoryCommunity => '社群';

  @override
  String get helpPenToolTitle => '筆工具';

  @override
  String get helpPenToolDesc =>
      '在畫布上畫線的基本工具。長按（或上滑）可切換畫筆、網點、印章、套索填充子工具。畫筆種類在畫筆面板中更改，粗細·不透明度用滑桿，顏色用取色器（雙擊顯示簡要說明）。支援繪圖板·繪圖螢幕的筆壓與傾斜，在設定畫面的「筆輸入」中調整筆壓曲線，可細緻自訂筆壓如何反映到粗細與不透明度。';

  @override
  String get helpEraserToolTitle => '橡皮擦工具';

  @override
  String get helpEraserToolDesc =>
      '與筆工具相對，用來擦除已繪製的內容。與筆刷一樣可以調整粗細與不透明度，淡出、筆畫衰減等筆刷設定也同樣適用。它進行的是「擦除」既有繪製內容，而不是在圖層的透明部分「加畫」，因此下方圖層會透出顯示。';

  @override
  String get helpBucketToolTitle => '油漆桶工具';

  @override
  String get helpBucketToolDesc =>
      '一次性填滿被包圍的區域。在線稿所圍成的區域內點擊，整個區域就會被填滿為目前選擇的顏色（或網點）。若線稿有縫隙，顏色可能會擴散到意料之外的範圍，因此使用前請確認線稿是否已完全封閉。可在設定中切換純色填滿/網點填滿。 詳細設定（容差、擴張px、潛入線稿下方、連接斷開的線條後填色）可在設定畫面的「油漆桶填色」中調整。';

  @override
  String get helpLassoFillTitle => '套索填色';

  @override
  String get helpLassoFillDesc =>
      '用手指沿想要包圍的範圍畫出多邊形區域，然後一次性填滿其內部的工具。與油漆桶不同，即使線稿有未封閉的部分，也可以自行指定要包圍的範圍，因此適合形狀複雜或線條中斷處的上色。開啟「填滿封閉區域」後，會像油漆桶一樣一次填滿套索內所有由線條封閉的區域，無論有多少個（套索與畫之間的空白不會被填滿）。此時可以用「填補線稿與填色之間的縫隙」調整多濃的像素才視為線條，用「連接斷開的線條後填色」先把斷開的線條連起來再填滿。';

  @override
  String get helpEyedropperToolTitle => '滴管工具';

  @override
  String get helpEyedropperToolDesc =>
      '擷取點擊位置的顏色並將其設為繪圖色的工具。它擷取的是畫面上實際顯示的所有圖層合成後的顏色，因此即使在多個圖層重疊的部分，也能準確取得「肉眼所見的顏色」。';

  @override
  String get helpSelectToolTitle => '選取工具';

  @override
  String get helpSelectToolDesc =>
      '選取畫布的一部分範圍，僅對所選範圍進行移動、旋轉、縮放的工具。長按可以從「矩形選取」「套索選取（自由形狀包圍）」「自動選取（魔術棒，自動合併相近顏色的範圍）」三種選取方式中選擇。選取中會在畫布上顯示表示所選範圍的框線，在取消選取之前，所有影格、所有圖層都會固定顯示相同的範圍。在套索選取中開啟「吸附到線條」後，會像油漆桶填色一樣查看線稿劃分出的區域，只選取大部分位於套索內的區域。選取範圍的邊緣會精確沿著線稿的外緣，圍住這些區域的線條和內部的線條也會一併選取（從輪廓向外延伸的線條會在輪廓處截斷）。上色的面也會像油漆桶填色一樣依顏色視為各自的區域，因此在有上色和線條的圖層上也能依畫的形狀選取。線條中不超過「線條間隙容差」寬度的斷口會視為相連。套索內沒有線稿時，按圈出的形狀原樣選取。線稿取自選取參照（「僅工作圖層」／「所有可見圖層」）。';

  @override
  String get helpFingerToolTitle => '手指工具（扭曲工具）';

  @override
  String get helpFingerToolDesc =>
      '沿手指劃動的方向推擠像素使其扭曲，營造出用手指塗抹濕顏料般的效果。相較於精細修正，更常用於將已畫好的線條進行有機的扭曲以增添表現力。';

  @override
  String get helpShapeToolTitle => '圖形工具';

  @override
  String get helpShapeToolDesc =>
      '用拖動繪製直線、四邊形、圓等精確圖形的工具。從起點拖到終點時會即時預覽，鬆開手指即確定。需要徒手難以畫出的直線或正圓時很方便。';

  @override
  String get helpTextToolTitle => '文字工具';

  @override
  String get helpTextToolDesc =>
      '在畫布上放置文字的工具。可選擇字型、大小、顏色、直排/橫排。直排時還支援半形英數字的自動旋轉、縱中橫（數字保持橫向排列的表記）、注音標示（類似日文振假名的讀音標示）。放置的文字在匯出時也會作為像素燒錄進畫面。使用文字工具時，點擊已放置的文字即可編輯，拖曳即可移動。新的文字會沿用上次確定的文字格式。 可新增、搜尋、刪除文字工具可用字型的畫面。除初始內建字型外的其他免費字型，為控制初始安裝容量，需從此處按需下載。';

  @override
  String get helpQuickToolTitle => '快速切換工具';

  @override
  String get helpQuickToolDesc =>
      '預先登記常用的畫筆、工具組合，只需點擊一個按鈕即可依序切換。長按或向上滑動畫布上的快速切換工具按鈕（環形箭頭），即可開啟可以新增、排序、刪除的管理彈出視窗。可透過拖曳改變順序。';

  @override
  String get helpLayerTitle => '圖層';

  @override
  String get helpLayerDesc =>
      '將一塊畫布分成多個透明「圖層」來繪製的機制。將線稿、上色、背景等分別繪製在不同圖層上，之後可以只重做上色，或在不擦除線稿的情況下更換背景。畫面中，疊得越靠上的圖層顯示在越靠前的位置。每個圖層行的圖示可一鍵刪除或與下方圖層合併，圖層面板頂部的圖示還可以一次性合併所有可見圖層。';

  @override
  String get helpClearDrawingTitle => '清除整格或圖層畫面';

  @override
  String get helpClearDrawingDesc =>
      '這是將繪製內容一次清除的功能。「清除此影格的全部繪畫」在電腦版位於頂部列翻轉按鈕旁，在手機版位於編輯選單中。它會清除該格自身繪畫圖層上的全部畫面，包括隱藏圖層；鎖定的圖層、共通圖層、文字和素材會保留。單一圖層的「清除繪製內容」在電腦版是圖層視窗頂部的按鈕，在手機版位於圖層選單中。有選取範圍時只清除範圍內部；共通圖層則會在它出現的所有格中清除；素材圖層則只在該格消失，前後格仍會顯示。兩種操作執行前都會顯示確認，並可復原。';

  @override
  String get helpBlendModeTitle => '混合模式';

  @override
  String get helpBlendModeDesc =>
      '用於變更圖層與下方圖層的合成方式，常用於疊加網點或顏色效果的圖層。\n正常：直接疊加。\n色彩增值：與下方圖層相乘後變暗，是陰影表現的經典手法。\n濾色：疊加亮度後變亮，適合表現光效。\n覆蓋：暗部更暗、亮部更亮，增強對比度。\n相加（發光）：直接相加顏色，適合光效線條等。\n減去：相減顏色，呈現暗沉的效果。\n變暗：取上下兩圖層中較暗的顏色。\n變亮：取上下兩圖層中較亮的顏色。\n加深顏色：使下方顏色變暗並加深發色。\n加亮顏色：使下方顏色變亮並加深發色。\n實光：比覆蓋更強烈的對比效果。\n柔光：比覆蓋更柔和的對比效果，適合柔和的陰影。\n差異化：顯示上下兩色的差異，可用於檢查顏色偏差等。\n色相、飽和度、顏色、明度：分別僅將該圖層的色相、飽和度、色彩或明度反映到下方圖層。\n線性加深：將上下顏色相加後減去基準值，產生更強的變暗效果。\n線性加亮：線性相加上下顏色使其變亮。與「相加（發光）」是不同的混合模式，圖層半透明時「相加（發光）」會更亮。\n強烈光源：依上層顏色在加深與加亮之間切換，產生很強的對比。\n線性光源：依上層顏色線性提高或降低亮度。\n小光源：依上層顏色向較暗或較亮一側替換。\n實色疊印混合：對強烈光源結果套用閾值，形成強烈的原色分離。\n排除：比「差異化」更柔和的反相與差異效果。\n分割：用上層顏色除下層顏色，可用於提亮校正和強調色差。\n在混合模式列表中，每種模式旁會顯示將紅、黃、藍、白、黑疊加在由暗到亮的顏色上的範例（範例下方為半透明疊加時的效果）。';

  @override
  String get helpClippingTitle => '剪裁遮罩';

  @override
  String get helpClippingDesc =>
      '使圖層只顯示在同一資料夾中下方最近的未剪裁繪畫圖層的不透明像素範圍內。例如在底色圖層上方建陰影圖層並啟用剪裁，陰影只會落在底色範圍內。若把放在線稿上方的上色圖層剪裁，顏色只會落在描線本身上，因此防溢出時請把底色放在下方。連續剪裁的圖層會一起對齊其下方的圖層。';

  @override
  String get helpCommonLayerTitle => '共用圖層';

  @override
  String get helpCommonLayerDesc =>
      '一般圖層依每個影格獨立存在，而共用圖層則是在多個影格、場景中共享同一內容的圖層。像背景這類不隨影格變化而移動的元素，無需每格重新繪製，只需畫一次即可。在時間軸上會以專用軌道的形式顯示。 可以把一般圖層轉換為共用圖層（在多個影格中持續顯示相同內容的圖層）的功能。也可以先把目前顯示的圖層合併為一張，再進行共用化。想反覆使用背景等每影格內容相同的部分時，可以省去重新繪製的麻煩。';

  @override
  String get helpAutoFillTitle => '自動上色';

  @override
  String get helpAutoFillDesc =>
      '依據預先製作的「自動上色設定」（各部件的顏色、網點組合），由應用程式自動為用線條圍起來的區域上色的功能。能大幅減少需要反覆繪製同一角色的手繪動畫中的上色工作量。\n為每個部件（皮膚、頭髮、陰影等）各新增一個「自動上色用線稿圖層」，並在圖層三點選單的「部件設定」中指定部件。在該圖層上，只需用沒有缺口的封閉線條圍出想要上色的區域，不必自己上色。線條有缺口的區域不會被上色，除非為該部件開啟「連接斷開的線條後填色」。執行自動上色後，被圍起來的區域會以部件的顏色上色，顏色畫在線稿圖層正下方產生的「自動上色圖層」上。\n在時間軸畫面的三點選單中選擇「執行自動上色」，可以從「僅目前影格」「以場景為單位」「全部影格」「指定影格範圍」中選擇執行範圍。選擇「指定影格範圍」時，輸入數字來指定目前場景的起始影格和結束影格。編號與時間軸上顯示的相同，並會依作品記住上次指定的範圍。所選範圍內的所有自動上色用線稿圖層，無論有沒有更新標記，都會一次性執行自動上色。在自動上色設定中變更部件的顏色後再次執行，該範圍內的填色和線稿都會變為新設定的顏色。如果只想對一個圖層執行，請在圖層面板中從該圖層的三點選單選擇「執行自動上色」。重新繪製線稿或變更部件的顏色後，時間軸和圖層面板會顯示更新標記，提示需要重新執行自動上色。\n自動上色設定的每個部件都有關於如何處理線稿顏色的設定（「指定顏色」「與填色相同」「顏色描線、與線稿融合」）。每次執行自動上色時，線稿都會改為此設定的顏色。選擇「顏色描線、與線稿融合」後，線稿顏色會按HSL偏移以符合填充色，使線條不顯突兀、自然融合。\n設定越積越多，分配部件時顯示的清單就會變長、難以瀏覽。可以在專案設定（或圖層面板的部件分配對話框）中，將清單篩選為只顯示本專案使用的設定，讓清單更簡潔、更易於挑選。\n「填補線稿與填色之間的縫隙」調大後，會填色到線條較淡的邊緣下方，描邊或線稿顏色與填充色相同時可見的線稿與填色之間的縫隙會變小。\n為部件開啟「連接斷開的線條後填色」後，當線條的起點和終點沒有相接，或線條的末端停在另一條線條前面一點時，也會先把線條的末端依原本的方向和彎曲程度延長，連到碰到的地方再上色。斷開的圓會閉合成圓，兩條直線會閉合成尖角。延長後碰不到任何線條時，會用直線把缺口連起來。連接的線與畫好的線條粗細相同。相距較遠的線條不會被連接。連接只用於決定上色範圍，線稿不會改變。\n也可以由畫線稿的人和決定顏色的人分工合作。畫線稿的人在各部件的自動上色用線稿圖層中畫出範圍，勾選「包含自動上色設定」後共享專案。決定顏色的人在收到的專案的自動上色設定中決定部件顏色，執行自動上色後，以相同方式共享回去。如果此裝置上已有相同但內容不同的設定，可以選擇「覆寫並更新」或「新增為另一個設定」。選擇「覆寫並更新」後，部件指定維持不變，下次自動上色會使用收到的顏色。內容相同時會直接使用，不會詢問，因此無論來回多少次，都不必重新指定部件。以.niafill檔案只匯入自動上色設定時，也可以同樣選擇。\n使用「一次分開塗全部部件」時，無需為每個部件單獨準備閉合的線稿圖層，平時畫的線稿即可。執行自動上色時選擇它，在頭髮、皮膚、衣服等部件內部短短描一筆，全部線稿合起來作為邊界來區分上色。被髮束或摺痕線分開的區域仍算同一部件，線條的小缺口在判斷時會被接上。完全沒有畫邊界線的地方可以用「看不見的邊界」隔開（不會出現在成品中）。部件的歸屬會延續到後續影格，不確定的影格會提示檢查；在該格補上標記重新執行，修正會傳到前後影格。\n在自動填色設定中，還可以載入背景透明的參考線稿，點按部件所在的位置來設定部件名稱和顏色。點按的區域會塗上該部件的顏色，並透過引線在圖片旁顯示部件名稱。\n「一次分開塗全部部件」的邊界，在有自動填充用線稿圖層的影格中使用包括隱藏圖層在內的全部線稿合併結果，在沒有的影格中使用顯示中的普通圖層線稿。不塗的地方可描為「背景」指定。沒有放置種子基準影格的場景中的影格會被跳過不塗，請在該場景也放置一次種子並運行。';

  @override
  String get helpOnionSkinTitle => '洋蔥皮';

  @override
  String get helpOnionSkinDesc =>
      '將目前編輯影格前後的影格半透明疊加顯示，以便邊確認動作銜接邊繪製。顯示張數（前後各幾張）在效能設定中調整，顏色·透明度在洋蔥皮面板中調整。';

  @override
  String get helpRulerTitle => '尺規';

  @override
  String get helpRulerDesc =>
      '直線、圓、橢圓、透視尺規（使用消失點的透視圖法專用尺規）等，用於輔助繪製徒手難以畫出的精確線條的功能。放置的尺規會使筆尖自動吸附，即使是沒有尺規就難以繪製的具有縱深感的構圖也會更容易畫出。尺規可以透過操作控制點進行移動、旋轉、調整大小。魚眼透視尺規是五點曲線透視：在鏡頭圓內，橫線和豎線彎成圓弧，縱深方向的線匯聚到中心。筆畫會沿著與開始繪製方向相符的線條，拖曳控制點可移動中心、改變半徑（圓右側的點）和傾斜（圓上方的點）。 線對稱、放射對稱和旋轉對稱尺會複製畫出的線；曲線尺會引導線條。 直線尺即使在遠離尺規的位置也能沿其角度畫平行線，橢圓尺可以以同一中心畫不同大小的橢圓。 集中線尺可畫出向中心匯聚的集中線。';

  @override
  String get helpFadeTitle => '淡出';

  @override
  String get helpFadeDesc =>
      '讓顏色在筆畫起點和終點附近逐漸變透明的筆刷功能。在從起點開始設定的距離內，不透明度從起始值平滑升到100%；在終點前設定的距離內，從100%平滑降到結束值；中間部分以筆刷的不透明度繪製。可以只設定起點、只設定終點，或使用非對稱設定。線條粗細不會改變（要讓線條變細，請使用入筆與收筆）。描邊筆沒有淡出。';

  @override
  String get helpTaperTitle => '入筆與收筆';

  @override
  String get helpTaperDesc =>
      '讓筆畫在起點和終點附近逐漸變細的筆刷功能。在從起點開始設定的距離內，粗細從入筆值平滑增加到100%；在終點前設定的距離內，從100%平滑減到收筆值；中間部分以筆刷的粗細繪製。顏色和不透明度不會改變。即使使用沒有筆壓的滑鼠，也能畫出入筆和收筆都很細的線條。對於粗細隨筆壓變化的筆刷，會讓其粗細進一步變細；描邊筆則會讓包含描邊在內的整體形狀變細。';

  @override
  String get helpStrokeDecayTitle => '筆畫衰減';

  @override
  String get helpStrokeDecayDesc =>
      '與淡出類似，但更接近「墨水逐漸用盡」的表現，繪製越久顏色越淡或越乾澀的效果。可重現毛筆或麥克筆持續書寫時墨水耗盡般的質感。';

  @override
  String get helpColorMixingTitle => '混色';

  @override
  String get helpColorMixingDesc =>
      '用畫筆塗抹時，將同一圖層中畫筆正下方已有的顏色與即將塗抹的所選顏色混合繪製。不會與下方圖層的顏色混合。在畫筆設定的「混色模式」中，可選擇不混合的「數碼」、像顏料般混合並拖拽拾取顏色的「油彩風混色」、疊加所選顏色顏料的「水彩風混色」。水彩風混色中，水分量會改變透感、與下方顏色的融合及暈染程度。';

  @override
  String get helpPressureCurveTitle => '筆壓曲線';

  @override
  String get helpPressureCurveDesc =>
      '筆輸入設定中的功能，可透過圖表自由調整實際筆壓強度與筆刷粗細、不透明度反映方式之間的關係。無論是希望輕壓也能畫出粗線的人，還是相反希望必須用力按壓才會變粗的人，都能依自己的用筆習慣細緻自訂畫感。變更設定後可當場試畫確認效果。';

  @override
  String get helpTimelineTitle => '時間軸';

  @override
  String get helpTimelineDesc =>
      '管理動畫時間軸的畫面。將影格（單張靜止影像）排列並像翻頁動畫一樣播放，就形成了動畫。文字、圖片、影片、音訊素材軌道、共用圖層軌道、攝影機關鍵影格也都在同一條時間軸上管理。文字、圖片、影片與影格插畫之間的前後關係可在「疊放順序」中依整個場景或指定的影格範圍調整。也可以長按項目進行多選，一起移動。';

  @override
  String get helpPlaybackTitle => '播放作品';

  @override
  String get helpPlaybackDesc =>
      '可以在時間軸中播放動畫，確認動作。點擊畫布右上角的時間軸按鈕開啟時間軸，再點擊預覽的播放按鈕即可開始播放，再次點擊會暫停。專案詳情畫面的預覽中也有播放按鈕。\n如需儲存或分享為影片或 GIF，請使用「匯出」。';

  @override
  String get helpSceneTitle => '場景';

  @override
  String get helpSceneDesc =>
      '將一個專案（一段影片）內部按場景（分鏡）劃分管理的功能。資料夾是以專案為單位進行整理，而場景則用於表現一段影片內部的場景轉換。在時間軸的場景標籤中可以新增、複製、刪除、重新命名、重新排序場景。切換到多選模式後，還可以一次性移動、複製或刪除多個場景。';

  @override
  String get helpCameraKeyframeTitle => '攝影機關鍵影格';

  @override
  String get helpCameraKeyframeDesc =>
      '在時間軸上的特定位置記錄攝影機的位置、縮放比例、旋轉角度的功能。關鍵影格之間會自動平滑內插，因此可以輕鬆加入平移（橫向移動）或拉近拉遠等鏡頭運動。';

  @override
  String get helpEffectFilterTitle => '特效濾鏡';

  @override
  String get helpEffectFilterDesc =>
      '可套用於場景或影格的畫面效果（模糊、色調校正、淡入淡出、像素畫等）。在不改變手繪畫面本身的前提下，想以特效調整整個畫面的觀感時使用。繪圖濾鏡中的色調曲線（預設集與強度）、色階、銳化、USM銳化、暗角（顏色、範圍、濃度）、水彩邊界、螢幕風格也收錄在特效濾鏡中，可以一次對多個影格套用相同的效果。螢幕風格的「閃爍」會讓明亮的光帶緩緩流過畫面，亮度輕微閃動（同一影格的畫面始終相同）。像素畫也可以選擇配色方式（不指定顏色、指定顏色、指定顏色數、從調色盤選擇）。限制顏色時，單用一種顏色與原色相差較遠的地方，會用可用顏色中的兩到三種按規則排列（混色抖動）來接近原色；輪廓處不混色，保持清晰。指定顏色數時，會從佔畫面大部分的顏色中選取。混色抖動可以用開關開啟或關閉，關閉後用最接近的一種顏色填色。 特效濾鏡可以疊加套用多個，其套用順序依照時間軸上的排列順序。拖曳濾鏡清單重新排序後，實際反映到畫面上的順序也會隨之改變。 一種特效濾鏡，會逐影格改變類似膠片顆粒感的雜訊。可以用滑桿調整強度、數量（雜訊出現的密度）和顆粒大小。回到同一影格時雜訊形態相同（拖曳時不會閃爍），播放時顆粒則會呈現出跳動的效果。 用來表現畫面中降雨的特效濾鏡。可以用滑桿調整降雨強度（雨滴數量）、速度、雨滴大小和風向角度。每滴雨都會隨著影格數推進以固定速度持續落下，呈現自然的降雨效果。 動態雜訊可以選擇種類（膠片顆粒、電視雪花、彩色雜訊、老電影、故障風）。此外還有一邊變化形狀一邊流動的霧、帶著縱深感飄落的雪·花瓣·彩紙、緩緩上升並閃爍的光點，以及讓畫面搖曳的熱浪。它們的動作由影格編號決定，因此同一影格的畫面始終相同。 使用自訂散布，可以選擇喜歡的圖片，並設定密度、速度、方向、隨機度、明滅、搖擺、大小、旋轉、出現範圍、壽命、重力、風和顏色變化。設定可以命名保存，也可以透過分享卡傳遞。 關閉移動後只會在原地搖擺和明滅。套用時命名儲存後，會加入演出濾鏡列表，下次可以直接選用。 每項設定都可以開啟或關閉，關閉時數值會保留。已儲存的自訂散布可以在列表選單中複製、編輯、重新命名或刪除。色調調整的飽和度、明度、對比度和輝度均為-100～100；輝度調整的是畫面轉為黑白時的明亮程度（輝度），會在保持黑色不變、保留色相的同時變亮或變暗，鮮豔的顏色會一邊向白色靠近一邊提高輝度。 淡入、淡出、色調調整、二值化、質感變換、積墨、VHS雜訊也可作為特效濾鏡選擇。特效濾鏡新增列表中沒有單獨的棕褐色或單色項目。';

  @override
  String get helpEndCardTitle => '片尾標記';

  @override
  String get helpEndCardDesc =>
      'NIARIM 片尾標記是 MP4、WebM 和 AVI 末尾的 5 秒標誌，製作過程影片也會加上。GIF 不會加上片尾標記，而是在角落加入小的 NIARIM 圖示和應用程式名稱。片尾標記權益有效時，可依作品切換顯示。到期後仍保留作品的設定。';

  @override
  String get helpAutoSaveTitle => '自動儲存';

  @override
  String get helpAutoSaveDesc =>
      '編輯時會自動儲存，最多保留 3 個版本。作品檔案損毀時，會自動從最新可讀取的自動儲存復原。在儲存列表中可切換自動儲存與手動儲存（存檔槽或存檔樹），選擇要讀取的版本。';

  @override
  String get saveDataManualTab => '手動儲存';

  @override
  String get saveDataAutosavesEmpty => '此作品還沒有自動儲存版本。';

  @override
  String projectAutosaveRecovered(String time) {
    return '作品檔案已損毀或找不到，因此已從最新的自動儲存（$time）復原。也可以選擇其他儲存資料來讀取。';
  }

  @override
  String get projectAutosaveRecoveredTitle => '無法開啟作品檔案';

  @override
  String get projectAutosaveRecoveredContinue => '以此內容繼續';

  @override
  String get autosaveRecoveryChooseData => '選擇要讀取的資料';

  @override
  String get helpSaveSlotTitle => '存檔槽';

  @override
  String get helpSaveSlotDesc =>
      '在固定數量的存檔槽中，由自己選擇儲存位置進行儲存的方式。存檔槽的數量由設定決定（低畫質5個、中畫質10個）。由於每次都需要自己選擇要覆寫的存檔槽，適合「想保留這個時間點的狀態」這類管理方式。';

  @override
  String get helpSaveTreeTitle => '存檔樹';

  @override
  String get helpSaveTreeDesc =>
      '每次儲存都會建立一個新的儲存點，並可以從過去的儲存點分支出另一段歷史（分叉）的儲存方式。沒有數量上限，適合「想回到那個版本後再嘗試另一種發展」這類用法。畫面上儲存點會以從下往上生長的樹狀圖形式顯示。';

  @override
  String get helpFolderTitle => '資料夾';

  @override
  String get helpFolderDesc =>
      '將專案（作品）分組整理的功能。支援多層級，也可將同一作品的多集或系列一起管理（例如在「作品名」資料夾中排列「第1集」「第2集」…等專案）。想在單個影片內劃分場面時，請使用時間軸畫面場景分頁中的「場景」功能，而不是資料夾。';

  @override
  String get helpTrashTitle => '垃圾桶';

  @override
  String get helpTrashDesc =>
      '已刪除專案暫時移動到的地方。在被永久刪除之前，都可以從這裡還原。可以在設定中指定自動刪除的天數（關閉/30天/60天/90天）。';

  @override
  String get helpShareTitle => '共享（.niashare）';

  @override
  String get helpShareDesc =>
      '用於將專案傳遞給他人（或自己的其他裝置）的專用共享檔案格式。接收方開啟此檔案後，會複製並新增到自己的專案列表中。共享來源的.niashare檔案本身不會被變更。如果專案使用了自動上色設定，建立檔案時勾選「包含自動上色設定」，即可一併傳遞設定。';

  @override
  String get helpTransferTitle => '資料轉移（.niatra）';

  @override
  String get helpTransferDesc =>
      '將設定、素材、筆刷、自動上色設定、主題、調色盤（取色器、像素畫專用）等整個應用程式環境一次性轉移到其他裝置的功能。可以透過核取方塊個別選擇要轉移的項目，還可以選擇性地一併包含製作中的專案（所選專案會連同素材、字型一起完整轉移）。如果只想傳遞單一專案，也可以改用「共享（.niashare）」。';

  @override
  String get helpVideoExportTitle => '影片匯出（MP4/WebM/GIF/AVI）';

  @override
  String get helpVideoExportDesc =>
      '支援匯出 MP4、WebM、GIF 和 AVI。免費版可將作品延長至 90 秒。完整匯出超過90秒的作品需要 Premium 或延長片長權益。你也可以匯出開頭90秒。 變更匯出影格率會保留原播放時間。匯出前可以確認正片長度和是否有片尾標記。時間軸上的音訊和影片素材的聲音會放入 MP4、WebM 和 AVI（GIF 無聲音）。';

  @override
  String get helpTransparentWebmTitle => '透明WebM';

  @override
  String get helpCommunityTitle => '作品廣場';

  @override
  String get helpCommunityDesc =>
      '可以將動畫、插畫作品以YouTube影片的形式發佈到社群，並瀏覽其他使用者的作品。可以切換「最新」「排行榜」「追蹤」「搜尋」「已收藏」五個分頁。在「搜尋」分頁中可以依作品標題或投稿者名稱搜尋，切換到標籤搜尋模式後可依標籤篩選作品。標籤不僅投稿者本人，其他使用者也可以自由新增或刪除（投稿者鎖定的標籤只能由投稿者本人解鎖）。在作品詳情畫面點擊標籤並選擇「搜尋此標籤」，即可找到相同標籤的作品。\n點擊作品卡片會開啟可拖曳、可調整大小的浮動預覽視窗，可以在繼續操作其他畫面的同時觀看。點擊「詳情」按鈕可開啟作品詳情畫面（投稿者、發佈日期、標籤編輯、收藏、推薦等）。點擊投稿者名稱旁的「追蹤」按鈕即可將其加入追蹤清單，「追蹤」分頁會依從新到舊的順序彙整顯示該作者的作品。僅本人可查看追蹤的使用者清單、粉絲清單與已收藏的作品清單。其他使用者僅能看到追蹤數與粉絲數。追蹤、收藏或推薦時，系統不會向對方傳送有關該操作的個別通知。除自己發佈的作品外，都可以用「推薦」按鈕推薦；當追蹤的作者推薦了他人的作品時，該作品也會以「發佈日期」和「推薦日期」中較新的一方為基準，混入「追蹤」分頁中顯示（卡片上會顯示「○○推薦了」）。收藏的作品會彙整顯示在作品廣場的「已收藏」分頁中，也可以在自己的投稿者頁面的「收藏」分頁中查看。你可以檢舉作品和使用者。靜音只影響自己的畫面，封鎖會在雙方登入後隱藏對方的投稿。在分頁下方的切換中選擇「直向」後點按作品，即可從該作品開始以「直向模式」播放，向上捲動切換到上一個作品，向下捲動切換到下一個作品。\n每日可發佈的作品數量有上限，免費會員每天1個，Premium 會員每天3個。點擊清單上方的「顯示篩選」按鈕，可以隱藏「包含生成式 AI 圖像或影片」的作品。在畫面右上角的「隱藏設定」按鈕（帶斜線的眼睛圖示）中，可以透過「新增」逐條登錄只比對作品標題的隱藏標題關鍵字，以及只比對作品廣場標籤的隱藏標籤。可用編輯圖示修改或垃圾桶圖示刪除，無需輸入逗號或 #。這些篩選適用於「最新」「排行榜」「追蹤」（含推薦）、直向模式、投稿者頁面、作品詳情和收藏。「包含生成式 AI 圖像或影片」由投稿者在發佈時自行聲明，發佈後也只有投稿者本人可以變更（可在「我的投稿」或作品詳情畫面中變更）。在 YouTube 上刪除影片或設為私人的作品，也會從作品廣場中隱藏（通常在一天內）。設為私人的影片在 YouTube 上恢復為公開或不公開列出後，作品會重新顯示。刪除了影片的作品會在幾天內從作品廣場中刪除，且無法復原。 發布者可以為自己的每部作品登記標籤封鎖詞，之後任何人都不能新增包含該詞語的標籤（可在作品設定畫面中登記和刪除）。';

  @override
  String get helpRankingPeriodTitle => '排行榜統計期間';

  @override
  String get helpRankingPeriodDesc =>
      '排行榜依每個期間內新增的書籤數或推薦數決定名次。每日為日本時間0時至24時，每週為週一0時至週日24時，每月為1日0時至月末24時，每年為1月1日0時至12月31日24時。期間內每新增一個書籤或推薦，名次都會即時變化，並在期間結束時確定最終名次。任務判定也以這一最終名次為準。累計為全部期間的總數。書籤數和推薦數都可以切換每日、每週、每月、每年和累計。';

  @override
  String get helpGrievanceOfficerTitle => '申訴處理負責人（Grievance Officer）';

  @override
  String get helpGrievanceOfficerDesc =>
      '如對作品廣場中的作品、留言等內容有申訴，請使用應用程式內的檢舉功能，或寄送電子郵件至申訴處理負責人 Mizuki Nakura：support@miranima-studio.com。請寫明作品名稱或URL以及申訴理由。我們將在收到後24小時內確認受理，並在7天內告知處理結果。';

  @override
  String get helpWatermarkEntryTitle => '浮水印';

  @override
  String get helpWatermarkEntryDesc =>
      '可新增自己的簽名或標誌。新增或編輯需要浮水印權益。到期後仍可匯出已放置的浮水印。';

  @override
  String get helpPremiumEntryTitle => 'Premium';

  @override
  String get helpPremiumEntryDesc =>
      'Premium在Android版（Google Play）為每月550日圓、每年5,500日圓（含稅）。Windows版目前不提供Premium購買。在Android版購買的Premium，用同一Google帳號登入Windows版也可使用。最大時長特典有效期間，可製作·匯出最長2小時。到期後作品仍保留，可匯出反映了色彩校正等的前90秒。片尾標記由匯出開始時的特典決定。免費版的MP4·WebM·AVI末尾會附5秒片尾標記，GIF角落會小小放入NIARIM圖示與應用程式名。';

  @override
  String get helpPremiumExpiryTitle => '權益到期後';

  @override
  String get helpPremiumExpiryDesc =>
      '完整匯出超過90秒的作品需要 Premium 或延長片長權益。你也可以匯出開頭90秒。 新增和複製影格時適用 90 秒上限。編輯記錄仍在時，可以透過復原與重做還原已刪除的影格。片尾標記權益到期後，新匯出的 MP4、WebM 和 AVI 末尾會加上 5 秒 NIARIM 標誌。GIF 和已匯出的檔案不受影響。匯出開始時的條件適用到處理結束。已放置的浮水印、已套用的調色和自動操作結果都會保留。再次執行已儲存的自動操作需要有效權益。';

  @override
  String get helpOpalRewardsTitle => '歐泊與獎勵';

  @override
  String get helpOpalRewardsDesc =>
      '完成任務、觀看廣告即可累積歐泊，並用來兌換權益。開啟「歐泊與獎勵」。查看餘額和獲得歐泊需要使用 Google 帳號登入。Premium 會員也能累積歐泊。\n在「任務」分頁中，可透過「領取」或「全部領取」領取已達成任務的獎勵。「累計登入獎勵」可領取每日的歐泊，以及依累計登入天數發放的獎勵。「每週·每月任務」依一週或一個月內的登入天數達成；「作品廣場停留任務」依日本時間統計作品廣場的開啟時長（無需播放或操作）。此外還有發佈作品、收藏、推薦、追蹤者和收藏榜的任務。\n在「看廣告賺歐泊」分頁中，可觀看獎勵廣告累積歐泊。可播放的次數會因廣告庫存等而不同。在「兌換權益」分頁中選擇權益和期間後，會顯示所需歐泊的合計，點擊「用歐泊兌換」即可兌換。也可以選擇「全功能組合包（與Premium會員內容相同）」。兌換前可透過「查看重複與有效期限」確認權益是否重複以及有效期限。獲得和使用的歐泊可在餘額區域的「歐泊紀錄」中查看。\n在「看廣告賺歐泊」和「兌換權益」分頁的餘額區域，可用「重新整理餘額」重新讀取餘額。透過「輸入兌換碼」輸入兌換碼即可領取歐泊（不區分大小寫、空格和連字號）。在「禮物箱」中可以領取營運團隊發放的禮物。\n「手機×Windows聯動任務」中，在手機版和Windows版中用同一帳號登入後，可領取一次歐泊。Windows版沒有獎勵廣告分頁，但任務和權益兌換的使用方式相同。';

  @override
  String get helpPerformanceSettingsTitle => '效能設定';

  @override
  String get helpPerformanceSettingsDesc =>
      '可依裝置效能選擇低畫質、中畫質、高畫質預設集，也可逐項單獨設定（自訂）。除儲存方式、運作速度、洋蔥皮、傾斜偵測外，復原次數、垃圾桶自動刪除等影響App容量與運作負擔的設定也都集中在這裡。';

  @override
  String get helpMaterialClipTitle => '素材片段（文字、圖片、影片、音訊）';

  @override
  String get helpMaterialClipDesc =>
      '放置在時間軸文字、圖片、影片、音訊軌道上的片段。長按左右拖曳片段本身可移動其起始位置，上下拖曳可移到另一列，拖曳兩端的把手可改變使用範圍（長度）。素材每次新增都會放到最下面的一列。上下拖曳列名左側的把手可交換列，點擊名稱右側的筆可更改列名。點擊文字、圖片、影片片段，會在預覽下方開啟編輯面板：可修改文字內容、字型、顏色、描邊，位置、縮放、X軸／Y軸／Z軸旋轉、不透明度（也可在預覽上拖曳，新增關鍵影格即可產生動畫），遮罩（矩形、橢圓、羽化、反轉）以及所在列，也可在此複製或刪除。音訊片段在詳細面板中調整音量和淡入淡出。';

  @override
  String get helpGestureSettingsTitle => '手勢設定';

  @override
  String get helpGestureSettingsDesc =>
      '可以將復原/重做、跳至影格、滴管等操作指派給雙指點擊、三指點擊、雙指滑動或長按。觸控筆按鍵（在支援的觸控筆上）也可以單獨指派操作。想不開啟選單就快速執行常用操作時很方便。 也可分配給四指以上點按。當長按設為滴管時，繪製中手指停住長按即可拾取該處顏色（長按滴管）。';

  @override
  String get helpBucketDetailSettingsTitle => '油漆桶填色詳細設定';

  @override
  String get helpBucketDetailSettingsDesc =>
      '在設定畫面的「油漆桶填色」中可以調整顏色容差（點擊位置的顏色相差多少仍視為同一區域）、擴張px（填色區域向邊界外擴展多少以填補線稿的縫隙）以及潛入線稿下方（不覆蓋線稿本身，而是把擴張部分合成到既有像素的背後，藉此保持線條外觀不變）。開啟「連接斷開的線條後填色」後，當線條的起點和終點沒有相接，或線條的末端停在另一條線條前面一點時，也會先把線條的末端依原本的方向和彎曲程度延長，把缺口連起來再填色。當線稿有細小縫隙或填色感覺不完整時，調整這些設定能讓效果更穩定。';

  @override
  String get helpStampToolTitle => '印章工具';

  @override
  String get helpStampToolDesc =>
      '像筆刷一樣把已登錄的圖像放到畫布上，可重複使用速度線、背景圖樣與小道具而無需重新繪製。像素模式使用與像素畫濾鏡相同的處理，在像素化與減色時維持清晰的透明邊界。馬賽克是獨立效果，不用於印章像素模式。印章面板還可調整旋轉角度與大小。';

  @override
  String get helpToneFillTitle => '網點上色';

  @override
  String get helpToneFillDesc =>
      '在油漆桶工具的設定中把純色填滿切換為網點填滿，就能用選中的網點、線條等網點圖案進行填滿。還提供像素模式專用的方格紋、格子紋網點，可以做出符合像素畫質感的上色效果。荷葉邊、針織紋理、褲襪等手繪起來很費工夫的細緻花紋也能輕鬆畫出。還可以自製原創網點並新增使用，或與其他使用者分享。 網點素材清單將網點、線條、織物與像素圖案分組。像素抖動的名稱會顯示顆粒粗細、矩陣大小與覆蓋率。';

  @override
  String get helpPixelModeTitle => '像素模式';

  @override
  String get helpPixelModeDesc =>
      '筆刷、字型、印章各自都提供的設定，開啟後會去除反鋸齒，呈現清晰的像素畫風輪廓。想刻意做出老遊戲般的質感，或想營造低解析度效果時使用。配色方式可從「不指定顏色」「指定顏色」「指定顏色數」「從調色盤選擇」4種中選擇，也可以使用像素畫專用調色盤。';

  @override
  String get helpHomeScreenTitle => '首頁';

  @override
  String get helpHomeScreenDesc =>
      '啟動應用程式後首先顯示的畫面，可切換專案、作品列表、共享、回收桶各分頁。也可透過搜尋依專案名篩選。在專案分頁中可選擇新建專案或新建資料夾。';

  @override
  String get helpNewProjectTitle => '新增專案';

  @override
  String get helpNewProjectDesc =>
      '在建立專案前，統一設定畫布尺寸、fps、長度（以秒為單位，之後會與時間軸上的影格增減連動）、繪製區域（可以在匯出範圍之外多畫一些的設定）、要使用的自動上色設定等。';

  @override
  String get helpThemeSettingsTitle => '主題設定';

  @override
  String get helpThemeSettingsDesc =>
      '可從28種內建主題預設中選擇應用程式整體配色。預設顏色並非固定：在顏色自訂中，可用取色器自由更改並組合7種基本顏色（強調色、文字、按鈕文字、面板背景、選單背景、更新標記、警告）。在「顏色詳細設定」中還可單獨指定強調文字、選單文字、選取顏色和選取文字。更改後的顏色可儲存為主題，也可透過檔案傳遞。標題·項目名用字型與說明文用字型是分開的，可在保持易讀的同時享受換裝。';

  @override
  String get helpWorkspaceSettingsTitle => '工作區設定';

  @override
  String get helpWorkspaceSettingsDesc =>
      '可集中設定左手模式（左右翻轉停靠面板）、抓手工具顯示條件等。Android版的PC/DeX模式手動切換也在這裡。Windows版始終是PC佈局，沒有切換到手機模式的選項。可依使用裝置與慣用手調整為易於作業的佈局。';

  @override
  String get helpPenSettingsTitle => '畫筆設定';

  @override
  String get helpPenSettingsDesc =>
      '除了數位板、數位螢幕的筆壓曲線外，這個設定畫面還能把切換橡皮擦、滴管等操作指派給支援的觸控筆側邊按鍵。防手震的強度也可以在這裡調整，所有筆刷都使用相同的強度。';

  @override
  String get helpMaterialListTitle => '素材清單';

  @override
  String get helpMaterialListDesc =>
      '可以統一檢視專案中使用的圖片、影片、音訊素材的畫面。放置在時間軸上的素材的原始檔案都彙集在這裡。';

  @override
  String get helpFrameOperationsTitle => '影格操作';

  @override
  String get helpFrameOperationsDesc =>
      '在影格清單中，除了新增、複製、刪除之外，還可以在多選模式下一次移動、複製、刪除多個影格。增加保留格數可以讓同一影格持續顯示多個格子（即所謂的「停格」），從而在動作較少的鏡頭中節省作畫張數。在畫布的影格清單中長按某一影格，即可複製、刪除該影格或變更其保持格數。';

  @override
  String get helpSceneOperationsTitle => '場景操作';

  @override
  String get helpSceneOperationsDesc =>
      '在時間軸的場景標籤頁中，可以新增、複製、刪除、重新命名、重新排序場景。切換到多選模式後，還可以一次移動、複製、刪除多個場景。';

  @override
  String get helpQuickToolManagementTitle => '快速切換工具管理';

  @override
  String get helpQuickToolManagementDesc =>
      '登記一組常用工具組合，只需點一下即可依序切換。長按或向上滑動可開啟管理彈出視窗，編輯已登記的內容和順序。';

  @override
  String get helpTransformSelectionTitle => '變形選取範圍';

  @override
  String get helpTransformSelectionDesc =>
      '用選取工具圈出的範圍，可以在畫布左下方的「移動」「縮放」「旋轉」按鈕中選擇模式，再於選取範圍內拖曳進行變形。適合用來調整誤畫部分的位置，或只放大強調某一部分。按同一列的「全選」會把目前圖層整體變成選取範圍，因此整個圖層的移動、旋轉、縮放也能用同樣的方式完成（原先獨立的「變形工具」已整合到這裡）。若想單獨拖曳各個網格點做出更自由的變形，請使用同一列的「自由變形」「網格變形」。';

  @override
  String get helpGradientAutofillTitle => '漸層上色（自動上色設定）';

  @override
  String get helpGradientAutofillDesc =>
      '自動上色設定的每個部件不僅可以使用單色，還可以設定漸層。可拖曳的對稱控制點讓你直覺地調整漸層的範圍和角度。每個部件還可以設定「用指定顏色描邊」。勾選後，會在填色範圍的最外側（緊貼線稿的部分）畫出指定顏色和粗細的線條。描邊顏色可透過取色器自由選擇，粗細可透過滑桿、±按鈕或點擊數字直接輸入來調整。設定項上方會顯示預覽，可以在實際執行自動上色之前確認顏色和粗細。';

  @override
  String get helpColorPickerTitle => '取色器';

  @override
  String get helpColorPickerDesc =>
      '可在同一畫面中切換HSV與RGB來選色的取色器。調色盤功能可儲存、叫出正在使用的配色組合。調色盤也可以透過檔案匯出或QR code與其他裝置共享。';

  @override
  String get helpUndoSettingsTitle => '復原次數設定';

  @override
  String get helpUndoSettingsDesc =>
      '在效能設定中可以調整復原能回溯的操作次數。次數越多越能放心地反覆嘗試，但也會佔用更多記憶體；在低效能裝置上減少次數可以讓運作更輕快。';

  @override
  String get helpBrushFavoriteTitle => '我的最愛筆刷';

  @override
  String get helpBrushFavoriteDesc =>
      '點擊筆刷清單中筆刷上的星形圖示即可加入或移出我的最愛（與應用程式內其他我的最愛功能——自動上色設定、印章、字型、繪圖濾鏡等——操作方式相同）。清單頂部的星形圖示還可以篩選為僅顯示我的最愛。為避免誤刪，已加入我的最愛的筆刷無法刪除。';

  @override
  String get helpCustomBrushTitle => '自訂筆刷';

  @override
  String get helpCustomBrushDesc =>
      '在筆刷清單中長按內建筆刷並選擇「複製」，即可基於它建立專屬自訂筆刷。複製後的筆刷可以自由編輯粗細、不透明度、硬度、旋轉、密度、散佈、模糊半徑等參數，不需要時也可以刪除（內建筆刷本身無法編輯或刪除）。用畫布上的滑桿調整的粗細和不透明度會依筆刷分別記住，內建筆刷也一樣，並可以從清單的選單恢復為預設值。還可以用資料夾分類，或用星形圖示加入我的最愛。';

  @override
  String get helpLayerFolderTitle => '圖層資料夾';

  @override
  String get helpLayerFolderDesc =>
      '可以把多個圖層整理到資料夾中的功能。即使是部件較多的插畫，也能讓圖層面板保持清晰易看。剪裁無法跨資料夾套用，如果要使用剪裁，建議把相關圖層放在同一個資料夾內。';

  @override
  String get helpSelectionLayerTitle => '選取圖層';

  @override
  String get helpSelectionLayerDesc =>
      '固定在圖層面板最上方的特殊列，是用來繪製選取範圍本身的圖層。可以用畫筆、橡皮擦或油漆桶對選取工具建立的範圍進行補繪或擦除。點選該列右側的按鈕可以使用「重設選取範圍」和「反轉選取範圍」。只能對其套用會改變選取範圍本身形狀的繪製濾鏡（高斯模糊、鏡頭模糊、魚眼鏡頭、眼鏡斷層、像素畫、馬賽克）。無法從新增選單中新增，只會有一個。其他圖層的選單中有「從圖層建立選區」，可根據該圖層上已繪製的部分建立選取範圍。';

  @override
  String get helpLayerMultiSelectTitle => '圖層多選、批次操作';

  @override
  String get helpLayerMultiSelectDesc =>
      '使用圖層面板的選取模式，可以用勾選框一次選取多個圖層進行合併或批次刪除。合併只能在一般圖層、自動上色用線稿、自動上色圖層之間進行（共用圖層、資料夾、時間軸素材不能合併）。';

  @override
  String get helpDrawingAreaTitle => '作畫區域';

  @override
  String get helpDrawingAreaDesc =>
      '可以在比匯出範圍更大的區域內作畫的設定。畫布上會顯示表示匯出範圍的紅色邊框，畫到邊框外的部分不會被匯出，但可以為之後用推拉鏡頭等運鏡方式調整所展示的範圍留出餘地。在新增專案時設定放大倍率。';

  @override
  String get helpCanvasBackgroundTitle => '畫布背景色';

  @override
  String get helpCanvasBackgroundDesc =>
      '可以設定專案畫布的背景色。使用透明匯出（透明WebM）時背景色不會影響匯出結果，但可以改成自己喜歡的顏色，方便作畫時檢視。';

  @override
  String get helpProjectDetailTitle => '專案詳情畫面';

  @override
  String get helpProjectDetailDesc =>
      '可以在一個畫面中集中檢視、編輯專案名稱、縮圖、是否加入我的最愛、要啟用的自動上色設定篩選等專案相關設定。存檔樹的入口也在這裡。';

  @override
  String get helpWatermarkEditTitle => '重新編輯浮水印';

  @override
  String get helpWatermarkEditDesc =>
      '可在時間軸的共用圖層軌道調整角度、大小、不透明度及顯示範圍。到期後，已放置的浮水印仍保留在作品與匯出檔案中。更改設定需要有效權益。';

  @override
  String get helpAudioClipTitle => '音量調整';

  @override
  String get helpAudioClipDesc =>
      '放置在時間軸上的音訊片段，可以在詳細面板中調整音量、淡入、淡出的秒數。可用來調整音效和配樂的音量平衡，或讓曲子的開頭、結尾更加順暢。';

  @override
  String get helpPenSubToolTitle => '畫筆';

  @override
  String get helpPenSubToolDesc =>
      '長按畫筆工具，可以從一般繪圖切換到網點填色或印章放置等子工具。不用每次切換工具，就能用同一支筆在多種作業之間來回操作。';

  @override
  String get helpTiltDetectionTitle => '傾斜偵測';

  @override
  String get helpTiltDetectionDesc =>
      '利用支援的觸控筆的傾斜資訊，在筆尖傾斜放倒時讓線條變粗或變淡，重現更接近實際畫具的書寫手感的設定。可以在效能設定中開關。';

  @override
  String get helpFontImportTitle => '字型讀取';

  @override
  String get helpFontImportDesc =>
      '可以直接讀取裝置內的字型檔案來使用的功能。可在設定畫面字型管理的「讀取」標籤頁中新增。想使用未公開發布的自製字型或已購買的商用字型時可以使用此功能。';

  @override
  String get helpExportScreenTitle => '匯出畫面';

  @override
  String get helpExportScreenDesc =>
      '可選擇形式（MP4·WebM·GIF·AVI）、匯出範圍、大小·畫質。在「預設」中可選擇「標準」「高畫質」「自訂」，「自訂」可調整FPS。還可將影格匯出為連號PNG圖片。匯出影片·圖片時會顯示進度，也可中途取消。所需時間因裝置效能而異。匯出的作品可在主頁「作品列表」中依專案名查找。想儲存到照片應用程式或用其他應用程式打開時請選擇「分享」。';

  @override
  String get helpDrawingFilterTitle => '繪圖濾鏡';

  @override
  String get helpDrawingFilterDesc =>
      '直接套用於所選圖層的濾鏡（特效濾鏡作用於整條時間軸或整個場景，而繪圖濾鏡按圖層生效）。內建28種濾鏡：高斯模糊、鏡頭模糊、動漫風格、色調曲線、色階、描邊、銳化、USM銳化、暗角、復古動漫、老電視、二值化、魚眼鏡頭、色差、眼鏡斷層、像素畫、質感變換、背景融入、積墨、自動線稿、稜鏡、色彩反轉、馬賽克、雜訊、球體陰影、水彩邊界、螢幕風格和明度對齊。水彩邊界只會讓作業圖層上塗色部分的邊緣聚集顏色並加深，就像乾了的水彩（邊緣以內保持塗色時的樣子；開啟「顏色交界處也添加」後，相鄰顏色的交界處也會出現邊緣）。螢幕風格會讓畫面看起來像隔著螢幕觀看。「像素大小」較小時為電腦螢幕或電視的細密像素，較大時為演唱會現場大型LED螢幕的圓形光點。「觀看距離」越近，光點與間隙越清晰；越遠，光點越融為一體，明亮處的光擴散得越廣。動漫風格會減少顏色數，並在相鄰顏色之差達到「顏色差閾值」以上的邊界上，於較暗的一側畫出「邊界線粗細」的線（線稿的線條不會變粗）。稜鏡會把圖層上每個形狀分別塗上彩虹六色（紅、綠、青色、藍、紫、紅）並模糊，再把圖層設為線性加亮。先在單獨的圖層上用深色畫出細小的葉片狀形狀再使用，畫面上就會出現柔和的彩虹光痕（模糊量與一般的高斯模糊採用相同標準）。球體陰影會在橢圓形光的內側疊加光色、外側疊加陰影色，且只加在已繪製的地方（也可以在畫布上拖曳光）。描邊不會改寫原圖層，只會把結果繪製到新圖層。眼鏡斷層只對用面板的「畫筆」「油漆桶」在畫布上塗抹的範圍（可用「橡皮擦」修改）套用類似強力眼鏡鏡片的局部變形（如果有選取範圍或選取圖層，會從該範圍開始）。畫布上有選取範圍時，繪圖濾鏡只套用於選取範圍內。像素畫還可選擇配色方式（不限制、指定顏色、指定顏色數或從調色盤選擇）。限制顏色時，單用一種顏色與原色相差較遠的地方，會用可用顏色中的兩到三種按規則排列（混色抖動），使其更接近原色；輪廓處不混色，保持清晰。指定顏色數時，會從佔畫面大部分的顏色中選取。混色抖動可以用開關開啟或關閉，關閉後用最接近的一種顏色填色。大小可在「指定色塊大小」（1～100共100級）和「指定點數」（橫向、縱向點數滑桿，最左為1，最右為畫布尺寸）之間切換，橫向和縱向會在維持畫面長寬比的同時一起變化，兩種指定方式也會連動。兩種方式下點都維持正方形，不會產生半透明的邊緣。 自動線稿會在畫布上的預覽上疊加顯示暫時向量控制點，可在套用濾鏡前直接編輯。可以一邊縮放、移動、旋轉畫布，一邊微調。拖曳控制點時只移動該點。選擇「套用」右側的「新增控制點」後點擊線條可新增控制點，選擇「刪除控制點」後點擊控制點可將其刪除（兩者都未選擇時點擊控制點，會先確認再刪除）。編輯後的形狀會直接用於最終套用結果，控制點的移動、新增和刪除也可以用濾鏡編輯的復原、重做逐一還原。 色調曲線中，輕點曲線上的空白處可新增點，拖曳點可移動，長按可刪除；R、G、B 各顏色的曲線在 RGB 曲線之後套用。色階也可按 R、G、B 分別調整，伽瑪可改變中間調的亮度。描邊的「向內延伸」可將邊緣擴展到原輪廓內側，描邊的新圖層會放在原圖層的正下方。色差可指定將偏移分配到 X（橫向）、Y（縱向）、Z（從中心向外）各多少。魚眼鏡頭的中心和半徑也可以在畫布上拖曳 ＋ 和圓上的控點來變更。暗角會柔和地壓暗整個畫布的四個角（沒有繪畫的透明處也會有陰影）。可用「範圍」調整從四角向中心壓暗到多遠，用「濃度」調整四角的暗度。眼鏡斷層像真正的高度數眼鏡一樣，讓透過鏡片看到的景物朝鏡片中心均勻縮小（負值，近視用）或放大（正值，遠視用），並在鏡片邊緣使輪廓錯開成台階狀。積墨只積在線條以「最大角度」或更小角度相交處（初始值90°時為銳角和直角：V字、交叉的窄側、T字、方角）的夾角內側，更寬的角不積：在相交點從線條邊緣起為「中央寬度」，再朝「範圍」的末端筆直變細，末端為0px，平滑地收成尖端（即使加大「中央寬度」，也不會鼓出連接兩側積墨末端的直線之外，最寬時中間也是平的）；若線條在範圍內中斷，該線條上的積墨會以中斷處為終點細到0px（每條線的長度可以不同），此時兩處積墨仍會在夾角的正中相接，距兩條線的寬度相同（較長線條的積墨從那裡再細到範圍的末端）。自動線稿沿草稿線條的中心描出細線。靠得很近的線條只要中間有一點空隙，就仍畫成兩條線，只填補線條內部的小白點。兩條線靠攏並貼在一起的地方，不會在中間畫成一條線，而是像草稿一樣兩條線逐漸靠近並合在一起。線條交叉或重疊的地方，也會像草稿一樣讓每條線照原樣延續（不會在交點處折彎，重疊的兩條線也不會融成一條）。以較淺角度斜向交叉的線也會筆直地穿過交叉處，僅相互接觸的線（例如沿著頭部畫的頭髮輪廓）則各自留在自己的一側，仍是分開的線。眼睛之類的點會畫成實心的點。比「草稿線寬」短的分岔不繪製。「起筆收筆」可以用開關開啟或關閉，關閉後線條直到末端都保持相同粗細。背景融入以混合模式「實光」疊加背景的光與影（影子的顏色不是黑色或灰色，而是把背景中陰影部分的顏色壓暗後的顏色）。周圍的顏色以「覆蓋」疊在整幅畫上來統一色彩方向，從下方反上來的光和周圍的反射光以「濾色」加入，霓虹燈之類的強烈有色光以「相加（發光）」加在輪廓上。「匹配背景的明暗與色調」會把比背景過亮或過於鮮豔的顏色拉回背景的範圍，並讓暗部、中間調、亮部分別帶上背景中相同明度的色調（線稿的黑色保持不變）。「模糊程度」是取色前模糊背景的程度。色調調整可以分別以-100～100調節飽和度、明度、對比度和輝度。明度會對包括黑色在內的所有顏色做加減，而輝度調整的是畫面轉為黑白時的明亮程度（輝度），因此黑色仍為黑色，可以在保持色相的同時變亮或變暗（-100為黑色，+100為輝度2倍）。鮮豔的顏色會一邊向白色靠近一邊提高輝度，不會停在上限而繼續變亮。明度對齊會盡可能保留色相與色彩，把整幅畫的輝度對齊到所設定的基準輝度；降低套用量會保留更多原來的輝度，飽和度可以調整色彩的濃淡。質感變換的「自動立體」預設關閉，顏色隨原圖的明暗變化，陰影保持原樣；開啟後會依形狀自動加入立體感與陰影。 色調調整不在這28種列表中，請從畫布的「色調調整」面板和特效濾鏡使用。雜訊中包含膠片顆粒、彩色雜訊、VHS雜訊等種類。';

  @override
  String get helpLayerKeyframeTitle => '圖層關鍵影格（分部件動畫）';

  @override
  String get helpLayerKeyframeDesc =>
      '依影格設定每個圖層的位置、縮放、旋轉，關鍵影格之間會自動內插。攝影機關鍵影格移動的是整個畫面，而這個功能只移動單一圖層。由於自動上色的每個部件都會生成為獨立的圖層，因此可以直接用它來做分部件動畫（只動一隻手臂、只讓嘴巴開合等）。每個關鍵影格還可以單獨設定「等速」「緩入」「緩出」「緩入緩出」「彈跳」這類緩動（與下一個關鍵影格的銜接方式），不僅限於單調的等速移動，還能表現出彈跳般的動作。在時間軸模式的「動畫（關鍵影格）」按鈕中選擇目標圖層來設定。圖層本身的畫面內容不會改變，只是顯示位置改變的非破壞性變形。這個功能只影響時間軸的顯示（預覽、匯出），不會影響畫布模式下的實際作畫。 除位置·縮放·旋轉外，不透明度、錨點、傾斜以及X軸/Y軸旋轉也可用關鍵影格驅動。緩動還包括保持數值到下一關鍵影格再切換的「保持」，以及稍微過衝再返回的種類。';

  @override
  String get helpLayerGroupTitle => '圖層群組（把多個部件一起移動）';

  @override
  String get helpLayerGroupDesc =>
      '用同一組關鍵影格把多個圖層一起移動的功能。例如「手臂」由皮膚、袖子兩個自動上色部件組成時，把這兩個圖層分到同一群組後，只需一次關鍵影格操作就能讓它們一起移動。在圖層面板中多選（勾選框）圖層，再點擊底部工具列的「群組化」圖示即可建立。群組的運動會疊加在每個成員圖層自身的關鍵影格（如果設定了的話）之上，因此可以把群組整體的運動和單一圖層的微調結合起來使用。一個圖層同時只能屬於一個群組。';

  @override
  String get tipsScreenTitle => '使用技巧';

  @override
  String get tipsSearchHint => '搜尋技巧...';

  @override
  String get tipsCategoryVideo => '影片製作技巧';

  @override
  String get tipsCategoryEfficiency => '提高製作效率的技巧';

  @override
  String get tipsCategoryDrawing => '讓作畫更流暢的技巧';

  @override
  String get tipsCategoryEffects => '特效與收尾的技巧';

  @override
  String get tipsCategoryExport => '匯出與操作技巧';

  @override
  String get tipsClipDuplicateTitle => '時間軸上的素材也能複製、移動、刪除';

  @override
  String get tipsClipDuplicateDesc =>
      '點擊圖片、影片或音訊素材可開啟詳細面板。點複製圖示即可複製，點刪除圖示即可刪除。長按素材並拖曳，可以移動它開始出現的位置。反覆使用同一段音效，或把同一張圖片放到其他場景時很方便。';

  @override
  String get tipsTextCaptionTitle => '用文字工具加入字幕';

  @override
  String get tipsTextCaptionDesc =>
      '使用文字工具可以逐格放入字幕或註解文字。將字型切換為像素模式，還能為文字營造出復古遊戲般的質感。';

  @override
  String get tipsAutofillPresetTitle => '按部件預先登記自動上色設定';

  @override
  String get tipsAutofillPresetDesc =>
      '按皮膚、頭髮、衣服等部件預先登記好含陰影的自動上色設定，只需畫好線稿就能自動完成大部分上色。也可以按專案篩選要使用的設定。用「一次分開塗全部部件」，只要在每個部件內部短短描一筆，就能一起區分頭髮、皮膚和衣服上色，無需按部件分開線稿。';

  @override
  String get tipsAutofillBaseCoatTitle => '自動上色也可以只當作一張單色底色圖層來用';

  @override
  String get tipsAutofillBaseCoatDesc =>
      '自動填充本來是按部件分色的功能，但即使不仔細劃分，只用作將整個線稿塗成一色的底塗圖層也很方便。不過未被自動填充用線稿圍住的範圍不會被填充。線條閉合的範圍可一次填充，減少反覆點油漆桶的麻煩。在其上手動疊色，即可不費部件劃分的功夫而得到好處。';

  @override
  String get tipsAutofillManualPartColorTitle => '先手動畫分暫用色塊，實際線稿仍放在一張普通圖層上';

  @override
  String get tipsAutofillManualPartColorDesc =>
      '如果你想先用醒目的暫用色分開各部件，再換成正式顏色，可以使用這個方法。把實際線稿全部畫在一張普通圖層上，並將它放在填色圖層上方。\n每個部件新增一個「自動上色用線稿圖層」，在其三點選單中選擇「部件設定」來連結部件。這個方法中，這些圖層只用來連結設定，可以保持空白；不要在上面畫實際線稿。從同一選單執行一次「執行自動上色」，建立配對的「自動上色圖層」。\n在每個「自動上色圖層」中，手動用醒目的暫用色塗出實心色塊。請直接填滿之後要更換顏色的區域，而不是只畫輪廓線。\n調整好形狀後，從對應的「自動上色用線稿圖層」選單開啟「執行自動上色」，並選擇「保留形狀，只更新顏色」。這樣會保留手動塗出的形狀，並套用「自動上色設定」中的正式顏色。如果希望應用直接根據線稿自動辨識並一次完成各部件上色，請使用另一種方法：把實際線稿畫在「自動上色用線稿圖層」上。';

  @override
  String get tipsBrushFavoriteTitle => '把常用筆刷加入我的最愛，切換時不用再找';

  @override
  String get tipsBrushFavoriteDesc =>
      '點擊清單中常用筆刷的星形圖示，即可加入我的最愛。清單頂端的星形圖示可以篩選為只顯示我的最愛，減少尋找的麻煩。為避免誤刪，已加入我的最愛的筆刷無法刪除。';

  @override
  String get tipsPressureCurveTitle => '把筆壓曲線調整成適合自己的手感';

  @override
  String get tipsPressureCurveDesc =>
      '設定畫面中的筆壓曲線可以自由加入控制點。如果覺得力道反應不太合適，可以依自己的下筆習慣來調整。';

  @override
  String get tipsExportFormatTitle => '依用途選擇匯出格式';

  @override
  String get tipsExportFormatDesc =>
      '想輕鬆發到社群平台時用GIF匯出，想疊加到其他影片上或保留透明背景時用透明WebM，想作為一般影片使用時用MP4匯出。依用途區分使用，更容易在檔案大小與畫質之間取得平衡。';

  @override
  String get tipsGestureShortcutTitle => '用手勢把常用操作變成一觸即達';

  @override
  String get tipsGestureShortcutDesc =>
      '在設定畫面的「手勢」中，可以把復原/重做或滴管指派給雙指點擊、三指點擊或長按。不用切換工具，就不會打亂作畫的節奏。';

  @override
  String get tipsAudioRepeatTitle => '用複製片段×淡入淡出讓音效更有節奏感';

  @override
  String get tipsAudioRepeatDesc =>
      '想反覆使用同一段音效時，複製片段並錯開時間排列，再分別設定淡入淡出，就能做出有節奏感的自然音效連擊。';

  @override
  String get tipsVerticalRubyTitle => '直書×注音打造標題Logo風效果';

  @override
  String get tipsVerticalRubyDesc =>
      '將文字工具的直排與注音（ruby）組合，可做出日式標題標誌或講究的標題效果。英文字母·符號會自動旋轉90°，連續2位半角數字會以縱中橫形式橫排收進一個字的高度內。';

  @override
  String get tipsBrushTrySaveTreeTitle => '複製畫筆來試新的畫筆設定';

  @override
  String get tipsBrushTrySaveTreeDesc =>
      '畫筆設定在整個應用程式中共享，並非按專案儲存。回到儲存樹也不會恢復畫筆粗細、穩定化等設定。想大幅更改試用時，請先在畫筆列表中複製原畫筆再修改；不喜歡時刪掉副本即可繼續用原畫筆。想試畫本身的更改時，儲存到儲存樹即可回到原狀態。';

  @override
  String get tipsEyedropperGestureTitle => '把滴管綁定到雙指點擊，保持配色不跑掉';

  @override
  String get tipsEyedropperGestureDesc =>
      '在手勢設定中把滴管指派給雙指點擊，就能不切換工具、立即吸取附近的顏色。想保持角色配色統一地繼續上色時很方便。';

  @override
  String get tipsRulerOnionTitle => '透視尺×洋蔥皮，重複利用背景';

  @override
  String get tipsRulerOnionDesc =>
      '先用透視尺定好背景的縱深，再一邊用洋蔥皮透視前後影格，一邊只移動角色，就不用每一影格都重新畫背景了。';

  @override
  String get tipsGradientTraceTitle => '漸層自動上色×顏色描線，讓色彩更自然融合';

  @override
  String get tipsGradientTraceDesc =>
      '在自動上色設定中使用漸層時，將線稿顏色設定為「顏色描線、與線稿融合」，線稿顏色就會隨漸層的細微色彩變化而變化，使邊界不易顯得突兀。';

  @override
  String get tipsGradientOutlineHairTitle => '漸層×指定顏色描邊，讓瀏海呈現透明感';

  @override
  String get tipsGradientOutlineHairDesc =>
      '在自動上色設定中建立瀏海部件，將填色設為漸層，選擇髮色和透明色這兩種顏色。將角度改為90度，依喜好調整羽化強度和顏色切換位置後，勾選「用指定顏色描邊」，並從「最近使用的顏色」中選擇與剛才瀏海相同的顏色作為描邊色。不僅瀏海的底色部件，陰影色部件也重複同樣的步驟，就能做出髮梢透亮的透明感頭髮。';

  @override
  String get tipsRainNoiseTitle => '下雨×動態雜訊，營造濕潤的空氣感';

  @override
  String get tipsRainNoiseDesc =>
      '在下雨濾鏡上疊加較弱的動態雜訊濾鏡，除了雨滴本身，還能加上空氣中的顆粒感，營造出濕潤的雨天質感。';

  @override
  String get tipsPartKeyframeGroupTitle => '部件關鍵影格×分組，讓角色一起跳動';

  @override
  String get tipsPartKeyframeGroupDesc =>
      '給自動上色的各個部件加上圖層關鍵影格使其運動，再把相關部件分組讓它們一起跳動，不用重新繪製就能做出隨音樂搖擺的迷你動畫。';

  @override
  String get tipsLowSpecSettingsTitle => '低效能裝置請重新檢查效能設定和復原次數';

  @override
  String get tipsLowSpecSettingsDesc =>
      '如果感覺運作卡頓，可以把效能設定切換為「低畫質」預設集，同時減少復原次數。這樣能降低記憶體佔用，有時能讓運作更輕快。';

  @override
  String get tipsSeriesPresetFolderTitle => '系列作品用自動上色設定篩選×資料夾整理來管理';

  @override
  String get tipsSeriesPresetFolderDesc =>
      '製作同一作品的多集時，用資料夾按集數歸類專案，並為每個專案篩選要使用的自動上色設定，這樣就不會混淆各角色的配色，工作效率也更高。';

  @override
  String get tipsPixelToneRetroTitle => '印章像素模式×網點上色，統一復古感';

  @override
  String get tipsPixelToneRetroDesc =>
      '把像素模式的印章和像素模式專用的方格紋、格子紋網點組合使用，可以讓整個畫面統一呈現像素畫質感。適合復古遊戲風的演出。';

  @override
  String get tipsMagicWandLassoTitle => '魔術棒選取×套索上色，提高分色效率';

  @override
  String get tipsMagicWandLassoDesc =>
      '用選取工具的自動選取（魔術棒）一次選中大致範圍後，溢出或不足的部分請用筆、橡皮、油漆桶在選取圖層上補畫或擦除來調整。直接使用套索選取會替換之前的選取範圍。';

  @override
  String get tipsCommonLayerFolderTitle => '共用圖層×資料夾，跨集數重複使用';

  @override
  String get tipsCommonLayerFolderDesc =>
      '系列作品中每集都用的標誌或演職員表記，可將圖層轉換為「共通圖層」使用。共通圖層是在同一專案內顯示於多影格的，並不會原樣複製到另一集的專案。想在新一集也使用時，請複製專案或用共享檔案傳遞。設定共通圖層的顯示範圍後，可只在需要的影格顯示。在圖層面板中可作為共通圖層與普通圖層區分管理。';

  @override
  String get tipsSelectionLayerTitle => '在選取圖層上重繪選取範圍本身';

  @override
  String get tipsSelectionLayerDesc =>
      '固定在圖層面板最上方的特殊列，是用來繪製選取範圍本身的圖層。可以用畫筆、橡皮擦或油漆桶對選取工具建立的範圍進行補繪或擦除。點選該列右側的按鈕可以使用「重設選取範圍」和「反轉選取範圍」。只能對其套用會改變選取範圍本身形狀的繪製濾鏡（高斯模糊、鏡頭模糊、魚眼鏡頭、眼鏡斷層、像素畫、馬賽克）。無法從新增選單中新增，只會有一個。其他圖層的 ︙ 選單中有「從圖層建立選區」，可根據該圖層上已繪製的部分建立選取範圍。';

  @override
  String get tipsStrokeDecayFadeTitle => '筆觸衰減×淡出，做出毛筆般的表現';

  @override
  String get tipsStrokeDecayFadeDesc =>
      '在筆刷設定中，淡出可以調整筆畫起點和終點的不透明度與距離，入筆與收筆可以調整粗細與距離，兩者分別設定。再搭配筆觸衰減，可以只讓起點變透明、只讓收筆細長地延伸，或讓兩端採用非對稱設定，做出毛筆或墨水筆般富有輕重變化的線條。';

  @override
  String get tipsColorMixingFadeTitle => '混色×淡出，做出類似顏料的融合感';

  @override
  String get tipsColorMixingFadeDesc =>
      '給啟用混色的畫筆再組合淡入淡出，會在與同一圖層下方顏色混合的同時讓線條起終點透出，更接近真實顏料的塗抹感。';

  @override
  String get tipsOutlineAnimeStyleTitle => '描邊×動漫風格，做出賽璐璐動畫質感';

  @override
  String get tipsOutlineAnimeStyleDesc =>
      '先用動漫風格濾鏡減少色數，再用繪圖濾鏡的描邊將輪廓線畫到新圖層，即可做出賽璐璐動畫般清晰的收尾。若在描邊後施加動漫風格，請施加於畫面圖層，而不是描邊圖層。';

  @override
  String get tipsLevelsToneCurveTitle => '色階×色調曲線，打造平面設計風格';

  @override
  String get tipsLevelsToneCurveDesc =>
      '先用色階把明暗對比調得較強，再用色調曲線細緻調整層次，可以做出脫離照片式層次感、類似海報的平面設計風格。';

  @override
  String get tipsMosaicChromaticTitle => '馬賽克×色差，營造老式映像管的粗糙質感';

  @override
  String get tipsMosaicChromaticDesc =>
      '先用馬賽克降低解析度，再疊加色差效果，能營造出像在看老式映像管電視般的粗糙質感，與單獨使用老電視濾鏡的效果又有所不同。';

  @override
  String get tipsEndCardWatermarkTitle => '浮水印是你的簽名，片尾標記是另一回事';

  @override
  String get tipsEndCardWatermarkDesc =>
      '想在影片中加入自己的簽名或標記時，請使用浮水印功能。片尾標記是匯出的 MP4、WebM 和 AVI 影片末尾的 NIARIM 標誌。Premium 會員或片尾標記編輯權益有效時，可以依作品設定顯示或隱藏。GIF 不會加上片尾標記，而是在角落加入小的 NIARIM 圖示和應用程式名稱。如果不想使用片尾標記而想自製專屬的結尾效果，只要新增圖片圖層並搭配淡入淡出，就能自行還原類似的效果。';

  @override
  String get tipsVerticalPixelFontTitle => '實拍影片×手繪作畫，打造「實拍×動畫」';

  @override
  String get tipsVerticalPixelFontDesc =>
      '這款App兼具插畫App和影片剪輯App的雙重身分，所以也能這樣玩。把實拍影片片段放到時間軸上，在其上方圖層用洋蔥皮一邊參考一邊手繪特效線或角色，就能做出實拍畫面疊加手繪動畫的「實拍×動畫」混合媒體影片。';

  @override
  String get tipsTimelineMarkerTitle => '對齊聲音與嘴形的時間點，交給時間戳記';

  @override
  String get tipsTimelineMarkerDesc =>
      '時間戳記可以在影格上留下備註。點一下名稱或影格上方的三角形即可跳到對應影格。長按或用滑鼠按右鍵，可開啟編輯或刪除的選單。';

  @override
  String get tipsCommunityYoutubeTitle => '投稿到作品廣場需要透過YouTube';

  @override
  String get tipsCommunityYoutubeDesc =>
      '投稿到作品廣場後，作品將透過YouTube公開。NIARIM不具備將影片檔案本體傳送、蒐集或保存到開發者伺服器的功能。若在YouTube端將影片設定為「不公開」，該影片就不會出現在YouTube的搜尋結果或頻道的影片清單中，但可以從作品廣場觀看。不過，任何知道連結的人都能觀看不公開的影片。';

  @override
  String get tipsToolbarCustomizeTitle => '重新排列、隱藏工具列，縮短手指移動距離';

  @override
  String get tipsToolbarCustomizeDesc =>
      '在設定畫面的工具列編輯中，可以隱藏不用的工具，把常用工具排到手指容易點到的位置。只是精簡顯示項目、讓介面更清爽，就能減少尋找工具的時間和手指移動距離，提升作畫節奏。';

  @override
  String get tipsAutofillBlendModeTitle => '用自動上色部件的混合模式改變陰影質感';

  @override
  String get tipsAutofillBlendModeDesc =>
      '自動上色設定的每個部件都可以設定混合模式。將陰影部件設為「覆蓋」或「柔光」而不是「色彩增值」，可以做出彷彿透光般的柔和陰影。即使顏色相同，也能改變質感，這是一個隱藏的自由度。';

  @override
  String get tipsStampBlendModeTitle => '印章×混合模式，做出發光特效';

  @override
  String get tipsStampBlendModeDesc =>
      '把放置的印章圖層的混合模式設為「濾色」或「相加（發光）」，光效線條或閃亮特效就能自然融入背景，顯得更加突出。';

  @override
  String get tipsQuickToolPenSubTitle => '快速切換工具×畫筆子工具，打造不間斷的作業流程';

  @override
  String get tipsQuickToolPenSubDesc =>
      '把常用工具登記到快速切換工具，同時善用長按畫筆即可切換到網點填色、印章放置的子工具，就能減少畫面間的來回切換，保持作業節奏。';

  @override
  String get tipsAutofillToneReuseTitle => '利用自動上色的網點設定，只需重畫線稿就能重現上色';

  @override
  String get tipsAutofillToneReuseDesc =>
      '將自動上色設定的每個部件設為「使用網點」，每次重新繪製線稿時都能自動重現含網點的上色效果，省去逐格重新貼網點的麻煩。';

  @override
  String get tipsAutofillMisfillTitle => '了解自動上色的原理就能減少塗錯';

  @override
  String get tipsAutofillMisfillDesc =>
      '自動上色並非使用生成式AI的功能，而是逐圖層油漆桶填色的應用。因此，當同一個部件內部存在被線條圍住的空隙（例如長髮內側）時，那裡也會一起被填滿。建議的對策是：先為每個部件指定一個高飽和度的醒目顏色填一遍。這樣塗錯的地方一眼就能看出來，便於手動修正自動上色圖層；修正之後再設回原本的顏色，以覆蓋的方式重新執行自動上色，塗錯就會大幅減少。';

  @override
  String get tipsHomeWidgetTitle => '用主畫面小工具隨時查看作品';

  @override
  String get tipsHomeWidgetDesc =>
      '在設定的「主畫面小工具」中選擇作品後，選中的那一格會以靜態圖片顯示在手機主畫面上。「選擇作品」畫面可以使用與「專案」分頁相同的排序、搜尋與我的最愛篩選；在選擇影格的畫面中，還能用與時間軸相同的播放與拖曳控制項，找到自己滿意的那一格。同時放置「創作作品」與「作品廣場」小工具，就能從主畫面一鍵進入創作或瀏覽已發布的作品。 主畫面小工具是Android版功能，Windows版沒有。';

  @override
  String get tipsAutofillTransparentFixTitle => '自動上色溢出的部分用透明色油漆桶擦掉';

  @override
  String get tipsAutofillTransparentFixDesc =>
      '當自動上色填到了不該填的地方時，比起用橡皮反覆擦，把繪圖色設為透明色再對該範圍使用油漆桶更為簡便。油漆桶會一次性處理被線條圍住的整個區域，因此輕點一下就能乾淨地只清除溢出的部分。';

  @override
  String get tipsRadialVignetteTitle => '集中線尺×暗角，營造集中線效果';

  @override
  String get tipsRadialVignetteDesc =>
      '用集中線尺一口氣畫出集中線，再疊加繪圖濾鏡的暗角效果，就能做出如漫畫高潮般有魄力的演出。';

  @override
  String get tipsClippingGradientTitle => '剪裁×漸層，讓陰影可以隨時重畫';

  @override
  String get tipsClippingGradientDesc =>
      '把漸層圖層剪裁到角色圖層上，之後只需改變漸層的範圍和角度就能重新調整陰影，不必用筆刷重新描繪陰影形狀。';

  @override
  String get tipsToneCurveSepiaTitle => '色調曲線×色調調整做復古照片風';

  @override
  String get tipsToneCurveSepiaDesc =>
      '特效濾鏡中沒有單獨的棕褐色（sepia）項目。用特效濾鏡的色調曲線調整明暗對比，稍微抬高R曲線、壓低B曲線使其偏棕，再用色調調整降低飽和度，即可做出褪色舊照片的質感。';

  @override
  String get tipsCameraLensBlurTitle => '攝影機關鍵影格×鏡頭模糊，做出變焦拉伸效果';

  @override
  String get tipsCameraLensBlurDesc =>
      '在攝影機關鍵影格推近的瞬間，臨時把鏡頭模糊特效濾鏡調強，就能演繹出如實拍變焦拉伸般的魄力。';

  @override
  String get tipsBlurVignetteBgTitle => '高斯模糊×暗角，做出柔和的背景虛化';

  @override
  String get tipsBlurVignetteBgDesc =>
      '只對背景圖層疊加高斯模糊和暗角繪圖濾鏡，主角就會自然地更加突出，呈現出具有景深感的鏡頭效果。';

  @override
  String get tipsSepiaVignetteTitle => '棕褐色調×暗角做古董照片風影片';

  @override
  String get tipsSepiaVignetteDesc =>
      '特效濾鏡中沒有單獨的棕褐色項目。稍微抬高色調曲線的R、壓低B，並用色調調整降低飽和度做成棕褐色調，再疊加暗角，即可做出四角發暗、褪色的古董照片氛圍影片。';

  @override
  String get tipsVideoTrimReuseTitle => '改變影片片段的使用範圍，重複利用同一素材';

  @override
  String get tipsVideoTrimReuseDesc =>
      '即使是同一個影片素材，只要為每個片段設定不同的使用開始、結束影格，就能當作不同的鏡頭重複使用。不用增加素材也能做出變化。';

  @override
  String get tipsSaveSlotAutoSaveTitle => '區分使用存檔槽和自動儲存';

  @override
  String get tipsSaveSlotAutoSaveDesc =>
      '最多保留 3 個自動儲存版本。重要版本可儲存到存檔槽，之後從儲存列表讀取。';

  @override
  String get tipsQuickToolSwipeTitle => '快速切換工具可以用上滑手勢重新排序';

  @override
  String get tipsQuickToolSwipeDesc =>
      '想更改快速切換工具的登記內容時，除了長按，也可以用向上滑動開啟管理彈出視窗。單手操作時想快速重新排序會很方便。';

  @override
  String get tipsDrawingAreaCameraTitle => '作畫區域留寬×攝影機關鍵影格，安全地推拉與平移';

  @override
  String get tipsDrawingAreaCameraDesc =>
      '把作畫區域設定得比匯出範圍更寬，就不用擔心用攝影機關鍵影格做平移、縮放時畫面邊緣被裁切。在加入較大幅度的運鏡之前先確認一下會比較放心。';

  @override
  String get tipsWebmCommonLayerTitle => '透明WebM×用共用圖層分開管理背景';

  @override
  String get tipsWebmCommonLayerDesc =>
      '將匯出為透明WebM的角色在其他影片編輯軟體中與背景合成時，把背景用共通圖層單獨管理會很方便。但顯示中的共通圖層也會進入匯出，因此匯出透明WebM前請隱藏背景共通圖層，或將其顯示範圍設在匯出範圍之外。';

  @override
  String get tipsLeftHandedWorkspaceTitle => '左手模式×工作區設定，讓操作更順手';

  @override
  String get tipsLeftHandedWorkspaceDesc =>
      '如果是左撇子，打開工作區設定中的左手模式後，停靠面板會左右翻轉，慣用手一側的畫面就不容易被面板遮住。';

  @override
  String get tipsTransferDeviceTitle => '用轉移檔案把製作內容搬到其他裝置';

  @override
  String get tipsTransferDeviceDesc =>
      '想換裝置也保持相同環境繼續繪製時，使用轉移（.niatra）功能，可以把設定、筆刷、網點、印章、調色盤等環境一起搬過去。如果想傳遞正在製作的專案本身，請改用「共享（.niashare）」。';

  @override
  String get fontSettingsTabDownloaded => '已下載';

  @override
  String get fontSettingsTabSearch => '搜尋下載';

  @override
  String get fontSettingsTabImport => '匯入';

  @override
  String get fontDownloadedSearchHint => '以字型名稱搜尋...';

  @override
  String get fontPixelModeTooltip => '像素模式（適用於點陣字型，無抗鋸齒清晰顯示）';

  @override
  String get fontEmptyTitle => '沒有字型';

  @override
  String get fontEmptyHint => '可從「搜尋下載」或「匯入」分頁新增';

  @override
  String fontDeleteUsageCounts(int projects, int watermarks) {
    return '使用中的專案（含垃圾桶）：$projects 個。浮水印設定：$watermarks 個。';
  }

  @override
  String get fontDeleteSavedUsageWarning =>
      '刪除後，使用此字型的文字（包括在先前的存檔中）可能會以其他字型顯示。';

  @override
  String get fontRenameDialogTitle => '變更字型名稱';

  @override
  String get fontImportTitle => '匯入裝置中已儲存的字型';

  @override
  String get fontImportFormats => '支援格式：TTF / OTF';

  @override
  String get fontSelectFileButton => '選擇檔案';

  @override
  String get fontUnsupportedSnackbar => '無法讀取此字型。';

  @override
  String fontAddedSnackbar(String name) {
    return '已新增「$name」（顯示在已下載分頁）';
  }

  @override
  String get fontCorruptedSnackbar => '字型已損毀。';

  @override
  String get licenseScreenTitle => '使用條款、授權';

  @override
  String get licenseSectionTerms => '使用條款';

  @override
  String get licenseCreditBody => '預設內文字型';

  @override
  String get licenseCreditHeading => '標題和按鈕的字型';

  @override
  String get licenseCreditNumbers => 'Android 數字顯示';

  @override
  String get licenseCreditCjkBody => '內建字型子集用於簡體和繁體中文內文以及韓文字元';

  @override
  String get licenseCreditCjkHeading => '內建字型子集用於補充韓文和中文標題';

  @override
  String get licenseCreditFallback => '用於顯示 Kuramubon 中缺少的字元';

  @override
  String get licenseCreditTextTool => '文字工具內建字型';

  @override
  String licenseCreditCatalog(String path) {
    return '可從 $path 下載文字工具的其他字型。';
  }

  @override
  String get licenseCreditCatalogAuthor => '每種字型的設計者可在 Google Fonts 的相應字型頁面查看。';

  @override
  String get licenseCreditCatalogLicense => '每種字型的授權資訊都會顯示在字型目錄中。';

  @override
  String get licenseCreditIcons => '橡皮擦、填色和形狀工具圖示';

  @override
  String get licenseCreditIconLicense =>
      '圖示使用 CC BY 4.0，字型使用 SIL Open Font License 1.1，套件使用 MIT License。';

  @override
  String get licenseSectionFonts => '關於使用的字型';

  @override
  String get licenseSectionOss => '開放原始碼軟體授權';

  @override
  String get licenseOssListTitle => '使用函式庫的授權清單';

  @override
  String get licenseOssListSubtitle => '顯示本App使用的OSS套件授權資訊';

  @override
  String get licenseFfmpegNote =>
      'WebM、AVI匯出以及混合放入MP4的聲音時，使用了FFmpeg（LGPL 3.0，透過ffmpeg_kit_flutter_new_video呼叫）。修改版原始碼取得處：https://github.com/sk3llo/ffmpeg_kit_flutter\nMP4的影片和聲音（AAC）由裝置內建的編碼器產生，不由FFmpeg產生。';

  @override
  String licenseFontCreditMeta(String author, String license) {
    return '作者：$author　授權：$license';
  }

  @override
  String get toolbarPenTooltip => '筆（長按開啟子工具）';

  @override
  String get toolbarPenFirstUseTip => '長按筆工具，可切換筆刷、網點、印章。';

  @override
  String get toolbarBucketTooltip => '油漆桶（長按切換純色/網點填滿）';

  @override
  String get toolbarBucketFirstUseTip => '長按油漆桶，可在純色填滿和網點填滿之間切換。';

  @override
  String get toolbarSelectTooltip => '選取（長按變更類型）';

  @override
  String get toolbarShapeTooltip => '圖形（點擊選擇種類）';

  @override
  String get toolbarTextFirstUseTip => '可自由放置文字，也能變更字型、顏色和外框線。';

  @override
  String get toolbarQuickToolFirstUseTip => '點擊可依序切換已登錄的工具。長按或向上滑動可編輯已登錄的內容。';

  @override
  String get firstUseTipOperationGuideTitle => '基本操作';

  @override
  String get firstUseTipOperationGuideBody =>
      '單擊工具列圖示即可切換到該工具。長按同一圖示或向上滑動，可開啟該工具的詳細設定（筆刷種類、填色方式、選取方式等）。雙擊圖示會顯示該工具的簡短說明。關閉之後，也可以在說明中重新閱讀。';

  @override
  String get focusModeMenuPullDownFirstUseTip =>
      '視窗位於螢幕底部時，將標題繼續向下拖曳可縮小視窗，放開手指即可收合。';

  @override
  String get helpBasicGestureTitle => '基本操作（點擊、長按、上滑）';

  @override
  String get helpBasicMouseTitle => '基本操作（滑鼠、筆、鍵盤）';

  @override
  String get helpBasicGestureDesc =>
      '單擊工具列圖示即可切換到該工具。長按同一圖示或向上滑動，可開啟詳細設定。筆工具可切換筆刷、網點、印章、套索填色，油漆桶可切換純色填色與網點填色，選取工具可切換矩形、套索、自動選取，手指工具可切換模糊與馬賽克，快速切換工具可編輯已登記的內容，這些都在長按或上滑之後。雙擊圖示時，畫面下方會顯示該工具的簡短說明。\n在畫布上，雙指捏合可縮放，雙指拖曳可平移，雙指點擊復原，三指點擊重做。雙擊畫面左右邊緣可移動到前後一格。\n連接滑鼠或繪圖板時，可用滾輪縮放、按住中鍵或右鍵拖曳平移，將游標停留時會顯示與筆刷粗細相同大小的圓。在橫向排列的條帶或滑桿上可用滾輪橫向捲動和調整數值，右鍵單擊列或卡片會開啟與三點按鈕相同的選單。滑鼠上一頁按鈕和Esc鍵（編輯畫面以外）可返回上一畫面。';

  @override
  String get toolbarStampColorLockedSnackbar => '印章保留了自身的顏色資訊，因此無法變更顏色';

  @override
  String get toolbarLayerTooltip => '圖層';

  @override
  String get toolbarQuickToolTooltip => '快速切換工具（長按/向上滑動可編輯）';

  @override
  String get toolbarSaveTooltip => '儲存（存檔樹）';

  @override
  String get toolbarBucketFlatFill => '純色填滿';

  @override
  String get toolbarBucketToneListLabel => '網點清單';

  @override
  String get toolbarSelectRect => '矩形選取';

  @override
  String get toolbarSelectLasso => '套索選取';

  @override
  String get toolbarSelectMagicWand => '自動選取（魔術棒）';

  @override
  String canvasSelectionShapeTooltip(String shape) {
    return '選取類型：$shape';
  }

  @override
  String get creativePanelFavoritesOnlyTooltip => '僅顯示我的最愛';

  @override
  String get creativePanelSearchTooltip => '依名稱搜尋';

  @override
  String get creativePanelSearchModeKeyword => '正在依關鍵字搜尋（點按切換為標籤搜尋）';

  @override
  String get creativePanelSearchModeTag => '正在依標籤搜尋（點按切換為關鍵字搜尋）';

  @override
  String get communitySearchModeKeywordLabel => '關鍵字';

  @override
  String get communitySearchModeTagLabel => '標籤';

  @override
  String get creativePanelTagSearchHint => '依標籤搜尋';

  @override
  String get creativePanelTagNoneYet => '尚未有標籤，可在編輯畫面新增';

  @override
  String get creativePanelTagsLabel => '標籤';

  @override
  String get creativePanelTagsHint => '以逗號或空格分隔輸入';

  @override
  String get assetTagRemoveAllTitle => '移除全部標籤？';

  @override
  String assetTagRemoveAllBody(String name) {
    return '這將移除「$name」的全部標籤。';
  }

  @override
  String get assetTagRemoveAllConfirm => '全部移除';

  @override
  String get creativePanelTagClearFilter => '清除標籤篩選';

  @override
  String get widgetSettingsTitle => '主畫面小工具';

  @override
  String get widgetSettingsDescription =>
      '可在手機主畫面放置三種小工具：「啟動頁」「創作作品」與「作品廣場」。每種小工具都可以從應用程式主題色、自選顏色或所選作品的一格畫面中選擇外觀。新增小工具請長按主畫面。';

  @override
  String get widgetSettingsSubtitle => '要顯示的作品、小工具顏色';

  @override
  String get widgetArtworkPickButton => '選擇作品';

  @override
  String get widgetSectionArtwork => '啟動頁小工具';

  @override
  String get widgetSectionArtworkDesc => '點按即可開啟 NIARIM。';

  @override
  String get widgetSectionCreate => '創作作品小工具';

  @override
  String get widgetSectionCreateDesc => '點按即可開啟「新增專案」頁面。';

  @override
  String get widgetSectionPlaza => '作品廣場小工具';

  @override
  String get widgetSectionPlazaDesc => '點按即可開啟「作品廣場」。';

  @override
  String get widgetArtworkNone => '尚未選擇作品';

  @override
  String get widgetArtworkInTrash => '所選作品在垃圾桶中。還原後會重新顯示。';

  @override
  String widgetArtworkFrameNumberLabel(int n) {
    return '第 $n 格';
  }

  @override
  String get widgetArtworkFramePickerHint => '點按想要顯示的畫面。';

  @override
  String get widgetArtworkFramePickerConfirmButton => '使用此格';

  @override
  String get widgetArtworkNoFrames => '此場景還沒有畫面。';

  @override
  String get widgetColorFollowTheme => '跟隨應用程式主題';

  @override
  String get widgetColorCustom => '選擇顏色';

  @override
  String get widgetColorBase => '背景色';

  @override
  String get widgetColorForeground => '文字與圖示顏色';

  @override
  String get widgetNoProjects => '還沒有作品';

  @override
  String get widgetNoProjectsHint => '創作作品後，即可在這裡選擇並顯示在小工具上。';

  @override
  String get widgetArtworkShowNone => '不顯示作品';

  @override
  String get assetTagLineArt => '線稿';

  @override
  String get assetTagBasic => '基本';

  @override
  String get assetTagMainLine => '主線';

  @override
  String get assetTagPaint => '上色';

  @override
  String get assetTagBlur => '模糊';

  @override
  String get assetTagMixing => '混色';

  @override
  String get assetTagAnalog => '仿手繪';

  @override
  String get assetTagDecoration => '裝飾';

  @override
  String get assetTagRough => '草稿';

  @override
  String get assetTagEffect => '效果';

  @override
  String get assetTagTaper => '起收筆';

  @override
  String get assetTagPixelArt => '像素畫';

  @override
  String get assetTagHalftone => '網點';

  @override
  String get assetTagShadow => '陰影';

  @override
  String get assetTagLine => '線條';

  @override
  String get assetTagGradient => '漸層';

  @override
  String get assetTagTexture => '質感';

  @override
  String get assetTagClothing => '服裝';

  @override
  String get assetTagMesh => '網眼';

  @override
  String get assetTagBackground => '背景';

  @override
  String get assetTagPattern => '圖案';

  @override
  String get assetTagShape => '圖形';

  @override
  String get assetTagSymbol => '符號';

  @override
  String get assetTagManga => '漫畫';

  @override
  String get creativePanelFolderButton => '資料夾';

  @override
  String get creativePanelCreateButton => '新增';

  @override
  String get creativePanelImportButton => '匯入';

  @override
  String get creativePanelFolderAllChip => '全部';

  @override
  String get creativePanelEditAction => '編輯';

  @override
  String get toneTitle => '網點';

  @override
  String get toneEmpty => '沒有網點';

  @override
  String get toneSearchHint => '以網點名稱搜尋';

  @override
  String get toneEditTitle => '編輯網點';

  @override
  String get toneChangeTextureButton => '變更材質圖片';

  @override
  String get toneCreateDialogTitle => '自製網點';

  @override
  String toneImportFailedSnackbar(String error) {
    return '網點讀取失敗：$error';
  }

  @override
  String toneExportFailedSnackbar(String error) {
    return '網點匯出失敗：$error';
  }

  @override
  String get privacyPolicyScreenTitle => '隱私權政策';

  @override
  String get stampTitle => '印章';

  @override
  String get stampSearchHint => '以印章名稱搜尋';

  @override
  String get stampEmpty => '沒有印章';

  @override
  String get stampCreateDialogTitle => '自製印章';

  @override
  String stampExportFailedSnackbar(String error) {
    return '印章匯出失敗：$error';
  }

  @override
  String stampImportFailedSnackbar(String error) {
    return '印章讀取失敗：$error';
  }

  @override
  String get stampEditTitle => '編輯印章';

  @override
  String get stampRotationLabel => '旋轉';

  @override
  String get stampPixelModeLabel => '像素模式';

  @override
  String get stampPixelModeHint => '以像素畫風格（馬賽克＋減少顏色數）繪製';

  @override
  String get stampDensityLabel => '密度';

  @override
  String get stampScatterLabel => '散布';

  @override
  String get stampChangeImageButton => '變更印章圖片';

  @override
  String get themeSettingsTitle => '主題、外觀';

  @override
  String get themeColorCustomizeSection => '顏色自訂';

  @override
  String get themeColorAccent => '強調色';

  @override
  String get themeColorText => '內文及一般文字顏色';

  @override
  String get themeColorButtonText => '有色背景上的文字與圖示顏色';

  @override
  String get themeAdvancedColors => '進階色彩設定';

  @override
  String get themeAdvancedColorsHint => '與基本色相同的色彩會隨基本色一起變更。你也可以個別設定這些色彩。';

  @override
  String get themeColorMenuText => '選單與頂端列文字顏色';

  @override
  String get themeColorSelectionText => '選取項文字與圖示顏色';

  @override
  String get themeColorPanelBg => '面板背景色';

  @override
  String get themeColorMenuBg => '選單背景色';

  @override
  String get themeColorSelection => '選取色';

  @override
  String get themeColorUpdateMark => '更新標記顏色';

  @override
  String get themeColorUpdateMarkHint => '用於更新標記和需要注意的提示。';

  @override
  String get themeColorWarning => '警告顏色';

  @override
  String get themeColorWarningHint => '用於刪除等無法復原的操作，以及無法儲存時的提示。';

  @override
  String get themeResetConfirmTitle => '要重設主題顏色嗎？';

  @override
  String get themeResetConfirmAction => '重設';

  @override
  String get themeUnreadableResetButton => '還原為預設配色';

  @override
  String get themeUnreadableResetDone => '已將主題還原為預設配色。';

  @override
  String get themePresetSection => '主題清單';

  @override
  String get themePresetInUseLabel => '使用中';

  @override
  String themePresetDuplicateName(String name) {
    return '$name（副本）';
  }

  @override
  String get themeDuplicateAction => '建立副本';

  @override
  String themeAdoptColorsSnackbar(String name) {
    return '已將「$name」的配色套用到目前顏色。之後修改顏色不會改動原主題';
  }

  @override
  String themeEditPresetSnackbar(String name) {
    return '已將「$name」設為編輯對象。顏色自訂的修改會儲存到該主題';
  }

  @override
  String get themeExportMenuItem => '匯出 (.niatheme)';

  @override
  String themeExportFailedSnackbar(String error) {
    return '匯出失敗：$error';
  }

  @override
  String get themeImportSuccessSnackbar => '已匯入.niatheme檔案';

  @override
  String get themeImportInvalidFile => '此檔案不是主題檔案，或檔案已損毀。';

  @override
  String get themeImportMissingColors => '主題缺少必要的色彩或設定，或其格式無效。';

  @override
  String get themeImportLowContrast => '已將對比度較低的主題加入清單。介面仍使用目前的配色。';

  @override
  String get themeImportReadFailed => '無法讀取主題檔案。';

  @override
  String get themeSaveAsNewButton => '將目前設定儲存為新主題';

  @override
  String get themeImportButton => '匯入.niatheme';

  @override
  String get themePresetNameDialogTitle => '主題名稱';

  @override
  String get themeDefaultPresetName => '我的主題';

  @override
  String get onionSkinTitle => '洋蔥皮';

  @override
  String get onionSkinPrevFrame => '前一影格';

  @override
  String get onionSkinNextFrame => '後一影格';

  @override
  String get onionSkinFrameInterval => '影格間隔';

  @override
  String get onionSkinFadeByDistance => '越近越深';

  @override
  String get onionSkinColorPickerTitle => '選擇顏色';

  @override
  String get onionSkinOnFixed => '開啟（固定）';

  @override
  String get onionSkinFrameCount => '顯示張數';

  @override
  String onionSkinFrameCountFixed(int count) {
    return '$count張（固定）';
  }

  @override
  String get onionSkinColorLabel => '顏色';

  @override
  String get onionSkinOpacityLabel => '不透明度';

  @override
  String get onionSkinMoreColors => '更多顏色';

  @override
  String get onionSkinFrameCountHint => '在設定的「效能」中將畫質設為「自訂」，即可變更顯示張數。';

  @override
  String get exportScreenTitle => '匯出';

  @override
  String get exportPresetSection => '預設集';

  @override
  String get exportPresetStandard => '標準';

  @override
  String get exportPresetHighQuality => '高畫質';

  @override
  String get exportPresetCustom => '自訂';

  @override
  String get exportAdvancedSettings => '詳細設定';

  @override
  String get exportFpsLabel => 'FPS';

  @override
  String exportFpsDiffersNote(int source, int output) {
    return '作品為 $source fps。以 $output fps 匯出時，會重複或略過影格來保持時長（預覽以 $source fps 播放）。';
  }

  @override
  String exportUseWorkFps(int fps) {
    return '使用作品的 $fps fps';
  }

  @override
  String exportPreviewAtFps(int fps) {
    return '在時間軸上以 $fps fps 預覽';
  }

  @override
  String get exportFormatSection => '格式';

  @override
  String get exportRangeSection => '匯出範圍';

  @override
  String get exportRangeAllScenes => '所有場景';

  @override
  String get exportSizeQualitySection => '尺寸與畫質';

  @override
  String get exportQualitySmall => '檔案更小';

  @override
  String get exportQualityHigh => '畫面更清晰';

  @override
  String get exportSequenceButton => '將影格匯出為編號圖片（PNG）';

  @override
  String exportSequenceFolderName(String name) {
    return '$name（序列）';
  }

  @override
  String exportSequenceDone(int count, String folder) {
    return '已匯出 $count 張編號圖片（作品列表的「$folder」）。';
  }

  @override
  String get exportFormatMp4 => 'MP4';

  @override
  String get exportFormatMp4Subtitle => '發布或分享完成的影片。';

  @override
  String get exportFormatGif => 'GIF';

  @override
  String get exportFormatGifSubtitle => '循環播放一段無聲短動畫。';

  @override
  String get exportFormatWebmSubtitle => '保留透明背景，將動畫疊加到其他影片上。';

  @override
  String get exportFormatAvi => 'AVI';

  @override
  String get exportFormatAviSubtitle => '用於支援 Motion JPEG AVI 的剪輯軟體，背景不透明。';

  @override
  String get exportStartButton => '開始匯出';

  @override
  String get timelineHideEndCard => '隱藏片尾標記';

  @override
  String get timelineShowEndCard => '顯示片尾標記';

  @override
  String get exportCurrentConditions => '依目前條件匯出';

  @override
  String get exportRetryBenefits => '重新確認權益';

  @override
  String get exportBenefitsUnavailable => '暫時無法確認權益。請重試，或依目前顯示的條件匯出。';

  @override
  String get exportBenefitsChecking => '正在確認權益…';

  @override
  String get exportFirst90Seconds => '匯出開頭90秒';

  @override
  String get premiumBannerFullExportTitle => '匯出完整作品';

  @override
  String get premiumBannerEndCardBody =>
      '身為 Premium 會員或使用片尾標記編輯權益時，可以顯示或隱藏官方片尾標記和 GIF 角落的標誌。製作過程影片也使用相同的設定。';

  @override
  String get premiumBannerWatermarkBody => 'Premium 會員或浮水印權益可以新增和編輯自訂浮水印。';

  @override
  String get premiumBannerToneCurveBody =>
      'Premium 會員或色調曲線權益可以在繪圖濾鏡和特效濾鏡中用色調曲線調整亮度和顏色。';

  @override
  String get premiumBannerLevelsBody =>
      'Premium 會員或色階校正權益可以在繪圖濾鏡和特效濾鏡中用色階校正調整明暗範圍。';

  @override
  String get premiumBannerAutomationBody => 'Premium 會員或自動操作權益可以建立、編輯和執行自動操作。';

  @override
  String get premiumBannerMembershipDetails => '了解 Premium 會員詳情';

  @override
  String get premiumBannerBenefitDetails => '了解權益詳情';

  @override
  String get premiumPackHalfPrice => '全功能組合包是單項合計的一半';

  @override
  String get premiumPackPriceBasis => '與相同期限內逐項兌換各項權益的合計相比。';

  @override
  String get exportKeepsPlaybackTime => '變更匯出影格率會保留原播放時間。';

  @override
  String get exportLongProjectNote =>
      '完整匯出超過90秒的作品需要 Premium 或延長片長權益。你也可以匯出開頭90秒。';

  @override
  String exportOutputWithoutEndCard(String duration) {
    return '正片 $duration（無片尾標記）';
  }

  @override
  String exportOutputWithEndCard(String duration) {
    return '正片 $duration  +  NIARIM 片尾標記（5 秒）';
  }

  @override
  String exportOutputWithCornerLogo(String duration) {
    return '正片 $duration（角落帶 NIARIM 標誌）';
  }

  @override
  String get exportProjectNotFoundError => '找不到專案';

  @override
  String get exportFailedTitle => '無法匯出';

  @override
  String exportFailedError(String error) {
    return '匯出失敗：$error';
  }

  @override
  String get exportInProgressTitle => '匯出中';

  @override
  String get exportGifEncoding => '正在編碼 GIF…';

  @override
  String get exportStageFrames => '正在繪製影格…';

  @override
  String get exportStageMixingAudio => '正在混合音訊…';

  @override
  String get exportStageEncodingVideo => '正在編碼影片…';

  @override
  String get exportGifSizeWarningTitle => 'GIF 檔案會很大';

  @override
  String exportGifSizeWarning(String size) {
    return 'GIF 檔案容易變得很大，依目前設定預計約為 $size。縮小尺寸或 FPS 可以讓它更小。';
  }

  @override
  String get exportNoFrames => '沒有可匯出的影格。請先新增影格。';

  @override
  String get exportPostToPlaza => '發佈到廣場';

  @override
  String get projectSaveFailedNotice => '作品未能儲存。請檢查裝置剩餘空間。';

  @override
  String get projectSaveFailedNoSpace => '剩餘空間不足，作品未能儲存。請刪除不需要的檔案以騰出空間。';

  @override
  String get canvasEditMenuExportSubtitle => '匯出為 MP4、GIF 等';

  @override
  String get exportCancelledSnackbar => '已取消匯出';

  @override
  String get exportCancelHint => '正在進行最終處理，完成後將反映取消操作';

  @override
  String get exportOutdatedAutofillTitle => '自動上色不是最新狀態';

  @override
  String get exportOutdatedAutofillBody => '有尚未更新的自動上色圖層。要直接匯出嗎？';

  @override
  String get exportContinueButton => '繼續';

  @override
  String get exportCompleteTitle => '匯出完成';

  @override
  String exportCompleteFramesBody(int count) {
    return '已完成$count影格的匯出。';
  }

  @override
  String exportSoundsLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 段聲音未能放入匯出檔案（素材檔案遺失或無法讀取）。影片已照常匯出。',
    );
    return '$_temp0';
  }

  @override
  String exportVideosLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 段影片素材的畫面未能放入匯出檔案（素材檔案遺失或無法讀取）。該部分未繪製任何內容。',
    );
    return '$_temp0';
  }

  @override
  String get exportSaveLocationHint =>
      '在首頁的「作品列表」可用專案名稱搜尋匯出的檔案。選取「分享」即可存到「照片」或用其他 App 開啟。';

  @override
  String get exportOpenWorks => '開啟作品列表';

  @override
  String get exportBackToProjectsButton => '返回專案列表';

  @override
  String get exportBackToTimelineButton => '返回時間軸';

  @override
  String get exportAnotherButton => '繼續匯出';

  @override
  String get newProjectScreenTitle => '新增專案';

  @override
  String get newProjectDefaultName => '新專案';

  @override
  String get newProjectNameLabel => '專案名稱';

  @override
  String get newProjectSizeLabel => '尺寸';

  @override
  String get newProjectPresetFullHd => 'Full HD（16:9、適合YouTube等橫式影片）';

  @override
  String get newProjectPresetHd => 'HD（16:9、輕量版）';

  @override
  String get newProjectPresetSquare => '1:1 正方形（適合Twitter/Instagram發佈）';

  @override
  String get newProjectPresetVertical => '9:16 直式（適合YouTube Shorts/Reels/限時動態）';

  @override
  String get newProjectPresetPortrait => '4:5 直式（適合Instagram動態消息發佈）';

  @override
  String get newProjectPresetAnalog => '4:3（類比廣播比例）';

  @override
  String get newProjectPresetQvga => 'QVGA（4:3、小尺寸）';

  @override
  String get newProjectPresetLight => '輕量（4:3、最小尺寸）';

  @override
  String get newProjectCustomSize => '自訂';

  @override
  String get newProjectMaxEdgeHint => '長邊最大可設定為1920px';

  @override
  String get newProjectWidthLabel => '寬度(px)';

  @override
  String get newProjectHeightLabel => '高度(px)';

  @override
  String get newProjectWidthShort => '寬';

  @override
  String get newProjectHeightShort => '高';

  @override
  String get newProjectSizePresetManageButton => '尺寸設定';

  @override
  String get newProjectSaveCustomSizeButton => '儲存此尺寸';

  @override
  String get newProjectSaveCustomSizeDialogTitle => '請輸入此尺寸的名稱';

  @override
  String get newProjectSaveCustomSizeNameLabel => '尺寸名稱';

  @override
  String get newProjectSaveCustomSizeSavedSnackbar => '已儲存尺寸';

  @override
  String get canvasSizePresetManageScreenTitle => '尺寸設定';

  @override
  String get canvasSizePresetEmpty => '尚無已儲存的尺寸';

  @override
  String get canvasSizePresetEmptyHint => '在新增專案畫面指定自訂尺寸後，點選「儲存此尺寸」即可新增';

  @override
  String get canvasSizePresetEditDialogTitle => '編輯尺寸';

  @override
  String newProjectDurationLabel(String max) {
    return '長度（最大$max）';
  }

  @override
  String newProjectDurationLabelWithPremiumHint(String max) {
    return '長度（最大$max，Premium 或延長片長權益最長可達2小時）';
  }

  @override
  String newProjectDurationSeconds(int n) {
    return '$n秒';
  }

  @override
  String get newProjectDurationUnit => '秒';

  @override
  String newProjectDurationHms(int h, int m, int s) {
    return '$h小時$m分$s秒';
  }

  @override
  String newProjectDurationHm(int h, int m) {
    return '$h小時$m分';
  }

  @override
  String newProjectDurationH(int h) {
    return '$h小時';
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
  String get newProjectDrawingAreaTitle => '擴大繪圖區域';

  @override
  String get newProjectDrawingAreaSubtitle => '新增可在匯出範圍外繪製的區域';

  @override
  String get newProjectScaleLabel => '倍率';

  @override
  String newProjectScaleValue(String value) {
    return '$value倍';
  }

  @override
  String newProjectDrawableAreaInfo(String width, String scale, String result) {
    return '可繪製範圍：$width×$scale = $result';
  }

  @override
  String newProjectTotalFrames(int count) {
    return '總影格數：$count';
  }

  @override
  String newProjectExportSizeInfo(String size) {
    return '匯出尺寸：$size';
  }

  @override
  String newProjectDrawingAreaInfo(String size) {
    return '繪圖區域：$size';
  }

  @override
  String get colorPickerTitle => '選擇顏色';

  @override
  String get colorPickerWheelTab => '色環';

  @override
  String get colorPickerSlidersTab => '滑桿';

  @override
  String get colorPickerOpacityLabel => '不透明度';

  @override
  String get colorPickerHexCopiedSnackbar => '已複製HEX值';

  @override
  String get colorPickerRecentColorsLabel => '最近使用的顏色';

  @override
  String get colorPickerRecentColorsEmpty => '尚無記錄';

  @override
  String get colorPickerPaletteLabel => '調色盤';

  @override
  String get colorPickerNewPaletteTooltip => '新增調色盤';

  @override
  String get colorPickerManagePaletteTooltip => '調色盤管理';

  @override
  String get colorPickerPaletteEmptyHint => '還沒有顏色。點擊「＋」可新增目前的顏色。';

  @override
  String get colorPickerPaletteLongPressHint => '長按可刪除';

  @override
  String get colorPickerAddCurrentColorButton => '將目前的顏色新增到調色盤';

  @override
  String get colorPickerPaletteNameLabel => '調色盤名稱';

  @override
  String get colorPickerDefaultPaletteName => '我的調色盤';

  @override
  String get colorPickerFavoriteAdd => '加入最愛';

  @override
  String get colorPickerFavoriteRemove => '取消最愛';

  @override
  String get penSubToolTabBrush => '筆刷';

  @override
  String get penSubToolTabTone => '網點';

  @override
  String get penSubToolTabStamp => '印章';

  @override
  String get penSubToolTabLassoFill => '套索填色';

  @override
  String get penSubToolToneTooltipMessage => '選擇網點後，可以用填色桶或筆刷塗上網點紋理。';

  @override
  String get penSubToolStampTooltipMessage => '可以放置固定形狀的印章。長按可設定旋轉、密度等。';

  @override
  String penSubToolBrushSizeOpacity(int size, int opacity) {
    return '${size}px · $opacity%';
  }

  @override
  String get brushSearchHint => '以筆刷名稱搜尋';

  @override
  String get brushEmpty => '沒有筆刷';

  @override
  String get brushCreateDialogTitle => '自製筆刷';

  @override
  String brushExportFailedSnackbar(String error) {
    return '筆刷匯出失敗：$error';
  }

  @override
  String get brushSettingsSizeLabel => '大小';

  @override
  String get brushSettingsOpacityLabel => '不透明度';

  @override
  String get brushSettingsSpacingLabel => '間距';

  @override
  String get brushSettingsBlurRadiusLabel => '模糊半徑';

  @override
  String get brushSettingsPixelModeTitle => '像素模式';

  @override
  String get brushSettingsFadeModeTitle => '淡出';

  @override
  String get brushSettingsFadeOff => '關閉';

  @override
  String get brushSettingsFadeWeak => '弱';

  @override
  String get brushSettingsFadeMedium => '中';

  @override
  String get brushSettingsFadeStrong => '強';

  @override
  String get brushSettingsFadeCustom => '自訂';

  @override
  String get brushSettingsFadeStartValueLabel => '起始值(%)';

  @override
  String get brushSettingsFadeEndValueLabel => '結束值(%)';

  @override
  String get brushSettingsFadeDistanceLabel => '距離(px)';

  @override
  String get brushSettingsTaperModeTitle => '入筆與收筆';

  @override
  String get brushSettingsTaperStartValueLabel => '入筆粗細(%)';

  @override
  String get brushSettingsTaperStartDistanceLabel => '入筆距離(px)';

  @override
  String get brushSettingsTaperEndValueLabel => '收筆粗細(%)';

  @override
  String get brushSettingsTaperEndDistanceLabel => '收筆距離(px)';

  @override
  String get brushSettingsStrokeDecayTitle => '筆畫衰減';

  @override
  String get brushSettingsStrokeDecaySubtitle => '持續繪製不透明度會降低';

  @override
  String get brushSettingsMixingTitle => '混色模式';

  @override
  String get brushSettingsMixingOff => '數位';

  @override
  String get brushSettingsMixingOil => '油畫風混色';

  @override
  String get brushSettingsMixingWatercolor => '水彩風混色';

  @override
  String get brushSettingsMixingBrightnessCorrection => '亮度校正';

  @override
  String get brushSettingsMixingAmount => '混色程度';

  @override
  String get brushSettingsMixingStretch => '顏色延展';

  @override
  String get brushSettingsMixingWater => '水分量';

  @override
  String get brushSettingsMixingPigment => '顏料量';

  @override
  String get brushSettingsMixingBleed => '暈染';

  @override
  String get brushSettingsMixingTexture => '斑駁';

  @override
  String get brushSettingsMixingSoftEdge => '邊界柔化';

  @override
  String get brushSettingsMixingOilHint => '像顏料一樣與下方的顏色混合，並把沾到的顏色沿筆畫拖開。';

  @override
  String get brushSettingsMixingWatercolorHint =>
      '用所選顏色上色，下面已有顏色時會像透明顏料一樣疊加並混合。抬筆後顏料變乾，向筆刷外暈開。水分量越多，顏色越淡越通透，越容易與下面的顏色融合，暈開得越廣。水分量越少，塗出的顏色越清晰，越不易混合，很少暈開。要讓顏色聚集在邊緣，請使用繪圖濾鏡「水彩邊界」。';

  @override
  String get projectDetailNotFoundTitle => '專案';

  @override
  String get projectDetailNotFoundBody => '找不到專案';

  @override
  String get projectDetailFirstFrameTooltip => '第一格';

  @override
  String get projectDetailPrevFrameTooltip => '後退1格';

  @override
  String get projectDetailPauseTooltip => '暫停';

  @override
  String get projectDetailPlayTooltip => '播放';

  @override
  String get projectDetailNextFrameTooltip => '前進1格';

  @override
  String get projectDetailLastFrameTooltip => '最後一格';

  @override
  String get projectDetailFullscreenTooltip => '全螢幕顯示預覽';

  @override
  String get projectDetailFullscreenCloseTooltip => '關閉全螢幕預覽';

  @override
  String get projectDetailStartEditButton => '開始編輯';

  @override
  String get projectDetailTagsQuickAction => '標籤';

  @override
  String get projectDetailShareQuickAction => '分享';

  @override
  String get projectDetailFavoriteRegistered => '已加入我的最愛';

  @override
  String get projectDetailFavoriteUnregistered => '未加入我的最愛';

  @override
  String get projectDetailInfoSectionTitle => '專案資訊';

  @override
  String get projectDetailInfoExportSize => '匯出尺寸';

  @override
  String get projectDetailInfoDrawingArea => '繪圖區域';

  @override
  String projectDetailInfoDrawingAreaValue(String size, String scale) {
    return '$size  ($scale)';
  }

  @override
  String get projectDetailInfoTotalFrames => '總影格數';

  @override
  String get projectDetailInfoWorkTime => '製作時間';

  @override
  String get projectDetailInfoLastSaved => '最近儲存';

  @override
  String get projectDetailInfoSize => '容量';

  @override
  String get projectDetailAddTagHint => '新增標籤';

  @override
  String projectDetailNiashareFailedSnackbar(String error) {
    return '.niashare建立失敗：$error';
  }

  @override
  String projectNiashareSavedNotShared(String reason) {
    return '已建立共享檔案，並儲存在「共享」中的「我建立的檔案」裡。$reason';
  }

  @override
  String get projectDetailTrashMenuItem => '移至垃圾桶';

  @override
  String get commonOff => '關閉';

  @override
  String get perfSettingsScreenTitle => '效能設定';

  @override
  String get perfSettingsQualitySection => '畫質設定';

  @override
  String get perfSettingsQualityLow => '低畫質';

  @override
  String get perfSettingsQualityMedium => '中畫質';

  @override
  String get perfSettingsQualityHigh => '高畫質';

  @override
  String get perfSettingsQualityCustom => '自訂';

  @override
  String get perfSettingsQualityDescLow => '適合想要更輕量運作的裝置（前後各1張洋蔥皮、5個存檔槽）';

  @override
  String get perfSettingsQualityDescMedium => '適合一般裝置（前後各3張洋蔥皮、10個存檔槽）';

  @override
  String get perfSettingsQualityDescHigh => '適合效能較充裕的裝置（前後各5張洋蔥皮、樹狀存檔）';

  @override
  String get perfSettingsQualityDescCustom => '個別設定各項目';

  @override
  String get perfSettingsCapacitySection => '容量與運作相關設定';

  @override
  String get perfSettingsUndoLimitTitle => '復原次數';

  @override
  String get perfSettingsUndoLimitSubtitle => '次數越多越耗費記憶體';

  @override
  String perfSettingsUndoLimitValue(int n) {
    return '$n次';
  }

  @override
  String get perfSettingsTrashAutoDeleteTitle => '垃圾桶自動刪除';

  @override
  String get perfSettingsTrashAutoDeleteSubtitle => '垃圾桶中專案和檔案的保留期限';

  @override
  String perfSettingsTrashApplyConfirm(int count) {
    return '套用此設定將立即永久刪除垃圾桶中 $count 個已到期的項目。刪除的項目無法還原。';
  }

  @override
  String perfSettingsTrashApplied(int count) {
    return '已永久刪除垃圾桶中 $count 個到期項目。';
  }

  @override
  String homeTrashDaysUntilPermanentDelete(int days) {
    return '距自動刪除還有 $days 天';
  }

  @override
  String get perfSettingsTrashAutoDeleteOff => '關閉';

  @override
  String perfSettingsTrashAutoDeleteValue(int n) {
    return '$n天';
  }

  @override
  String get perfSettingsCurrentSettingsSection => '目前設定';

  @override
  String get perfSettingsTiltLabel => '傾斜偵測';

  @override
  String get perfSettingsTiltOn => '開啟';

  @override
  String get perfSettingsTiltOff => '關閉';

  @override
  String get perfSettingsOnionPrevLabel => '洋蔥皮（前）';

  @override
  String get perfSettingsOnionNextLabel => '洋蔥皮（後）';

  @override
  String perfSettingsOnionFrameCountValue(int n) {
    return '$n張';
  }

  @override
  String get perfSettingsSaveModeLabel => '存檔方式';

  @override
  String get perfSettingsSlotCountLabel => '存檔槽數量';

  @override
  String perfSettingsSlotCountValue(int n) {
    return '$n個';
  }

  @override
  String get perfSettingsResetButton => '恢復初始值';

  @override
  String get perfSettingsCopyPresetButton => '從預設集複製';

  @override
  String get perfSettingsTiltSwitchTitle => '將筆的傾斜套用到筆刷';

  @override
  String get perfSettingsShowPrevOnionTitle => '顯示前一格';

  @override
  String get perfSettingsOnionCountPrevLabel => '洋蔥皮張數（前）';

  @override
  String get perfSettingsShowNextOnionTitle => '顯示後一格';

  @override
  String get perfSettingsOnionCountNextLabel => '洋蔥皮張數（後）';

  @override
  String get perfSettingsSaveModeSlot => '存檔槽方式';

  @override
  String get perfSettingsSaveModeTree => '樹狀方式';

  @override
  String get perfSettingsResetDialogTitle => '要將自訂畫質設定恢復為初始值嗎？';

  @override
  String perfSettingsResetDialogBody(String preset) {
    return '初始值將恢復為首次啟動時依裝置效能自動判定的「$preset」設定。';
  }

  @override
  String get perfSettingsResetConfirmButton => '恢復';

  @override
  String get perfSettingsCopyPresetDialogTitle => '選擇要複製的預設集';

  @override
  String get perfSettingsCopyPresetDialogBody => '請選擇要複製到自訂設定的預設集。';

  @override
  String get perfSettingsCopyDescLow => '前後各顯示1張、輕量運作';

  @override
  String get perfSettingsCopyDescMedium => '前後各顯示3張、標準';

  @override
  String get perfSettingsCopyDescHigh => '前後各顯示5張、高畫質';

  @override
  String get filterPanelTitle => '濾鏡';

  @override
  String filterPanelTitleBulk(int count) {
    return '濾鏡（批次套用到$count格）';
  }

  @override
  String get filterSearchClear => '清除搜尋';

  @override
  String get filterSearchHint => '搜尋濾鏡';

  @override
  String get filterNameGaussianBlur => '高斯模糊';

  @override
  String get filterNameLensBlur => '鏡頭模糊';

  @override
  String get filterNameAnimeStyle => '動漫風格';

  @override
  String get filterNameOutline => '描邊';

  @override
  String get filterNameInvert => '色彩反轉';

  @override
  String get filterNameToneCurve => '色調曲線';

  @override
  String get filterNameLevels => '色階';

  @override
  String get filterNameSharpen => '銳化';

  @override
  String get filterNameUnsharpMask => 'USM銳化';

  @override
  String get filterSharpenStrength => '銳化強度';

  @override
  String get filterUnsharpAmount => '強度';

  @override
  String get filterNameVignette => '暗角';

  @override
  String get filterVignetteRange => '範圍';

  @override
  String get filterVignetteDensity => '濃度';

  @override
  String get filterVignetteHint => '範圍：從四角向中心壓暗到多遠。濃度：四角的暗度。';

  @override
  String get filterVignetteColor => '暗角顏色';

  @override
  String get filterNameNoise => '膠片顆粒';

  @override
  String get filterNoiseStrength => '顆粒強度';

  @override
  String get filterNameRetroAnime => '復古動漫';

  @override
  String get filterNameCrt => '老電視';

  @override
  String get filterRetroStrength => '強度';

  @override
  String get filterCrtScreenStrength => '掃描線、螢光體濃度';

  @override
  String get filterCrtAberration => '色偏強度';

  @override
  String get filterCrtBleed => '暈染強度';

  @override
  String filterOutlineLayerNameSuffix(String name) {
    return '$name（描邊）';
  }

  @override
  String get filterStrengthBlurRadius => '強度（模糊半徑）';

  @override
  String get filterColorLevels => '顏色數';

  @override
  String get filterEdgeStrength => '線條濃度';

  @override
  String get filterAnimeBorderWidth => '邊界線粗細';

  @override
  String get filterAnimeBorderThreshold => '顏色差閾值';

  @override
  String get filterAnimeBorderHint => '在顏色差達到此閾值以上的邊界上，於較暗的一側畫線。粗細為0時不畫線。';

  @override
  String get filterOutlineColor => '描邊顏色';

  @override
  String get filterOutlineWidth => '描邊寬度';

  @override
  String get filterOutlineErosion => '向內延伸（0為僅在原輪廓外側）';

  @override
  String get filterToneCurveLinear => '標準';

  @override
  String get filterToneCurveBrighten => '變亮';

  @override
  String get filterToneCurveDarken => '變暗';

  @override
  String get filterToneCurveHighContrast => '高對比度';

  @override
  String get filterToneCurveLowContrast => '低對比度';

  @override
  String get filterToneCurveInvert => '反轉';

  @override
  String get filterToneCurveHint =>
      '輕點曲線上的空白處可新增點，拖曳點可移動它，長按兩端以外的點可將其刪除。R、G、B 是各顏色的曲線，在 RGB 曲線之後套用。';

  @override
  String get filterToneCurveResetChannel => '重設通道';

  @override
  String get filterLevelsInputBlack => '輸入：黑';

  @override
  String get filterLevelsInputWhite => '輸入：白';

  @override
  String get filterLevelsGamma => '伽瑪';

  @override
  String get filterLevelsOutputBlack => '輸出：黑';

  @override
  String get filterLevelsOutputWhite => '輸出：白';

  @override
  String get filterLevelsHint =>
      'R、G、B 分別調整各顏色，在 RGB 調整之後套用。伽瑪改變中間調的亮度（大於 1 變亮，小於 1 變暗）。';

  @override
  String get filterApplied => '已套用濾鏡';

  @override
  String get filterApplyButton => '套用';

  @override
  String filterApplyBulkButton(int count) {
    return '套用到$count格';
  }

  @override
  String get filterEmpty => '沒有濾鏡';

  @override
  String get filterNoMatch => '沒有符合條件的濾鏡';

  @override
  String get filterShowAll => '顯示全部';

  @override
  String get filterReorder => '調整順序';

  @override
  String get filterReorderDone => '完成調整順序';

  @override
  String get filterReorderReset => '恢復初始順序';

  @override
  String get filterReorderHint => '拖曳列右側的把手來調整順序。';

  @override
  String get filterApplyingTitle => '套用濾鏡中';

  @override
  String filterApplyingSubtitle(String name, int count) {
    return '$name　$count格';
  }

  @override
  String get projectListNewFolderTitle => '新增資料夾';

  @override
  String get projectListFolderHint => '也可用來整理同一作品的多話內容或系列作品';

  @override
  String get projectListEmptyTitle => '沒有專案';

  @override
  String get projectListEmptyHint => '點擊「＋」新增';

  @override
  String get projectListOpenAction => '開啟';

  @override
  String get projectListCreateShareAction => '建立.niashare';

  @override
  String get projectListEditFolderAction => '編輯名稱與顏色';

  @override
  String get projectListDeleteFolderConfirmTitle => '要刪除這個資料夾嗎？';

  @override
  String get projectListFolderRootOption => '無資料夾（根目錄）';

  @override
  String get projectListEditFolderTooltip => '編輯資料夾';

  @override
  String get projectListCreateFolderAction => '新增資料夾';

  @override
  String get projectListFolderColorLabel => '資料夾顏色';

  @override
  String get projectListMaterialIncludeTitle => '包含素材';

  @override
  String get projectListMaterialIncludeHint => '若不包含，接收方將看到缺少素材的警告。';

  @override
  String get projectListMaterialImage => '圖片';

  @override
  String get projectListMaterialVideo => '影片';

  @override
  String get projectListMaterialAudio => '音訊';

  @override
  String get projectListShareFontNamesHint =>
      '只分享此專案所用的已新增字型名稱。請在接收裝置上另外安裝這些字型。';

  @override
  String get projectListIncludeAutofillPresets => '包含自動上色設定';

  @override
  String projectListIncludeAutofillPresetsHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '同時傳送本專案使用的$count個自動上色設定。接收方不必重新指定部件，就能決定顏色並執行自動上色。',
    );
    return '$_temp0';
  }

  @override
  String get blendModeNormal => '正常';

  @override
  String get blendModeMultiply => '色彩增值';

  @override
  String get blendModeScreen => '濾色';

  @override
  String get blendModeOverlay => '覆蓋';

  @override
  String get blendModeAddition => '相加（發光）';

  @override
  String get blendModeSubtract => '減去';

  @override
  String get blendModeDarken => '變暗';

  @override
  String get blendModeLighten => '變亮';

  @override
  String get blendModeColorBurn => '加深顏色';

  @override
  String get blendModeColorDodge => '加亮顏色';

  @override
  String get blendModeHardLight => '實光';

  @override
  String get blendModeSoftLight => '柔光';

  @override
  String get blendModeDifference => '差異化';

  @override
  String get blendModeHue => '色相';

  @override
  String get blendModeSaturation => '飽和度';

  @override
  String get blendModeColor => '顏色';

  @override
  String get blendModeLuminosity => '明度';

  @override
  String get blendModeLinearBurn => '線性加深';

  @override
  String get blendModeLinearDodge => '線性加亮';

  @override
  String get blendModeVividLight => '強烈光源';

  @override
  String get blendModeLinearLight => '線性光源';

  @override
  String get blendModePinLight => '小光源';

  @override
  String get blendModeHardMix => '實色疊印混合';

  @override
  String get blendModeExclusion => '排除';

  @override
  String get blendModeDivide => '分割';

  @override
  String get autofillLineColorModeSpecified => '指定顏色';

  @override
  String get autofillLineColorModeSameAsFill => '與填色相同';

  @override
  String get autofillLineColorModeTraceAdjust => '顏色描線、與線稿融合';

  @override
  String get autofillGradientTypeLinear => '直線';

  @override
  String get autofillGradientTypeRadialCenterOut => '放射：中央→外側';

  @override
  String get autofillGradientTypeRadialOutCenter => '放射：外側→中央';

  @override
  String get autofillSampleGray => '灰色底色';

  @override
  String get autofillSampleLead => '主角';

  @override
  String get autofillSampleHeroine => '女主角';

  @override
  String get autofillSamplePartUnderpaint => '底色';

  @override
  String get autofillSamplePartHair => '頭髮';

  @override
  String get autofillSamplePartSkin => '皮膚';

  @override
  String get autofillSamplePartTop => '上衣';

  @override
  String get autofillSamplePartBottom => '下裝';

  @override
  String get autofillSamplePartShoes => '鞋子';

  @override
  String get autofillSamplePartRibbon => '絲帶';

  @override
  String get autofillSamplePartEyeWhite => '眼白';

  @override
  String get autofillSamplePartPupil => '瞳孔';

  @override
  String get autofillSamplePartIris => '虹膜';

  @override
  String get autofillSamplePartCatchlight => '眼睛高光';

  @override
  String autofillSamplePartShadow(String part, int number) {
    return '$part陰影$number';
  }

  @override
  String autofillSamplePartHighlight(String part) {
    return '$part高光';
  }

  @override
  String get autofillPresetScreenTitle => '自動上色設定';

  @override
  String get autofillPresetSearchHint => '搜尋設定';

  @override
  String get autofillPresetEmptyFavorites => '我的最愛中沒有設定';

  @override
  String get autofillPresetEmpty => '沒有設定';

  @override
  String get autofillPresetEmptyHint => '點擊右下角的「＋」建立';

  @override
  String autofillPresetPartsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count個部件',
    );
    return '$_temp0';
  }

  @override
  String get autofillPresetNewDialogTitle => '新增';

  @override
  String get autofillPresetNameLabel => '設定名稱';

  @override
  String get autofillPresetRenameDialogTitle => '重新命名設定';

  @override
  String autofillPresetDeleteConfirmTitle(String name) {
    return '要刪除「$name」嗎？';
  }

  @override
  String get autofillFabImportOption => '匯入';

  @override
  String get autofillPresetExportMenuItem => '匯出 (.niafill)';

  @override
  String autofillPresetImportSuccessSnackbar(int count) {
    return '已匯入$count個自動上色設定';
  }

  @override
  String autofillPresetImportFailedSnackbar(String error) {
    return '匯入失敗：$error';
  }

  @override
  String get autofillShareConflictTitle => '自動上色設定的內容不同';

  @override
  String autofillShareConflictBody(String name) {
    return '此裝置上已有與收到的「$name」相同的自動上色設定，但顏色等內容不同。請選擇處理方式。';
  }

  @override
  String get autofillShareConflictOverwrite => '覆寫並更新';

  @override
  String get autofillShareConflictOverwriteHint =>
      '將此裝置上的設定替換為收到的內容。線稿圖層的部件指定維持不變，下次執行自動上色時會以新顏色上色。收到的設定中沒有的此裝置上的部件不會刪除，會保留下來。';

  @override
  String get autofillShareConflictAddNew => '新增為另一個設定';

  @override
  String get autofillShareConflictAddNewHint => '保留此裝置上的設定不變，將收到的內容新增為新的設定。';

  @override
  String get autofillShareConflictAddNewWorkHint => '收到的專案中的線稿圖層會使用新增的設定中的部件。';

  @override
  String autofillPresetExportFailedSnackbar(String error) {
    return '匯出失敗：$error';
  }

  @override
  String autofillPresetDuplicateName(String name) {
    return '$name（副本）';
  }

  @override
  String get autofillPartSearchHint => '以部件名稱搜尋';

  @override
  String autofillPartUnconfiguredBanner(int count, String names) {
    return '有$count個部件尚未設定：$names（未選擇網點）';
  }

  @override
  String autofillDeleteUsage(int projects, int layers) {
    return '有$projects個作品的$layers個線稿圖層正在使用。對這些圖層執行自動上色前，請指定其他部件。';
  }

  @override
  String get autofillPartEmpty => '沒有部件\n請點擊＋按鈕新增';

  @override
  String get autofillPartToneUnselected => '未選擇網點';

  @override
  String get autofillPartAddDialogTitle => '新增部件';

  @override
  String get autofillPartNameLabel => '部件名稱';

  @override
  String get autofillPartAddButton => '新增';

  @override
  String get autofillPartRenameDialogTitle => '重新命名部件';

  @override
  String autofillPartDetailDialogTitle(String name) {
    return '$name的詳細設定';
  }

  @override
  String get autofillPartFillColorLabel => '填色';

  @override
  String get autofillPartSelectColorButton => '選擇顏色';

  @override
  String get autofillPartOutlineLabel => '用指定顏色描邊';

  @override
  String get autofillPartOutlineWidthName => '描邊粗細';

  @override
  String get autofillPartLineGapName => '填補線稿與填色之間的縫隙';

  @override
  String get autofillPartLineGapHint =>
      '數值越大，越會填色到線條較淡的邊緣下方，線稿與填色之間的縫隙越小（用於調整外框或線稿顏色與填色相同時可見的縫隙）。';

  @override
  String get fillJoinOpenStrokesTitle => '連接斷開的線條後填色';

  @override
  String get fillJoinOpenStrokesHint =>
      '當線條的起點和終點沒有相接，或線條的末端停在另一條線條前面一點時，會先把線條的末端依原本的方向和彎曲程度延長，連到碰到的地方再填色。延長後碰不到任何線條時，會用直線把缺口連起來。相距較遠的線條不會被連接。連接只用於決定填色範圍，畫好的線條不會改變。';

  @override
  String get lassoFillLineGapLabel => '填補線稿與填色之間的縫隙';

  @override
  String get lassoFillLineGapHint => '數值越大，越會填色到線條較淡的邊緣下方。為0時，只要有一點顏色就視為線條。';

  @override
  String get autofillEyedropperFromThumbnailButton => '從圖片取色';

  @override
  String get autofillEyedropperDialogTitle => '從圖片中拾取顏色';

  @override
  String get autofillEyedropperDialogHint => '點擊圖片以選擇顏色';

  @override
  String get autofillEyedropperPickedLabel => '已選顏色';

  @override
  String get autofillEyedropperImageLoadFailedSnackbar => '無法載入圖片。';

  @override
  String get autofillThumbnailMenuItem => '設定縮圖';

  @override
  String get autofillThumbnailLoadButton => '載入圖片';

  @override
  String get autofillThumbnailDeleteButton => '刪除縮圖';

  @override
  String get autofillThumbnailDeleteConfirmTitle => '要刪除縮圖嗎？';

  @override
  String get autofillThumbnailDeleteConfirmBody => '刪除後將恢復為預設的部件顏色顯示（最多4色）。';

  @override
  String get autofillThumbnailCropDialogTitle => '調整縮圖';

  @override
  String get autofillThumbnailCropDialogHint => '拖曳調整位置，雙指縮放，雙指旋轉';

  @override
  String get autofillThumbnailCropLoadFailed => '無法載入圖片，請嘗試其他圖片。';

  @override
  String get autofillThumbnailSetSnackbar => '已設定縮圖';

  @override
  String get autofillPartGradientSetButton => '設定漸層';

  @override
  String get autofillPartGradientEditButton => '編輯漸層';

  @override
  String get autofillPartFillOpacityName => '不透明度（填色圖層）';

  @override
  String get autofillPartLineColorLabel => '線稿顏色';

  @override
  String get autofillPartTraceHueName => '色相';

  @override
  String get autofillPartTraceSaturationName => '飽和度';

  @override
  String get autofillPartTraceLightnessName => '明度';

  @override
  String get autofillPartLineOpacityName => '不透明度（線稿圖層）';

  @override
  String get autofillPartToneLabel => '網點';

  @override
  String get autofillPartUseToneCheckbox => '使用網點';

  @override
  String get autofillPartBlendModeLabel => '混合模式';

  @override
  String get autofillPartApplyButton => '套用';

  @override
  String autofillPartGradientDialogTitle(String name) {
    return '$name的漸層';
  }

  @override
  String get autofillPartGradientTypeLabel => '種類';

  @override
  String get autofillPartGradientTypeInfo =>
      '直線：顏色沿指定角度漸變。放射：中心→外側從中心向外變化，外側→中心則相反。';

  @override
  String get autofillPartGradientFeatherInfo =>
      '設為0%時相鄰顏色的邊界會清晰分明。設為100%時會與相鄰顏色的邊緣完全平滑混合。';

  @override
  String get autofillLineColorModeTraceAdjustInfo =>
      '保留原本的線條顏色，只微調色相、飽和度、明度。想保留線稿的濃淡而不是用單色填滿線條時使用此功能。';

  @override
  String autofillPartGradientAngleLabel(int value) {
    return '角度：$value°';
  }

  @override
  String get autofillPartGradientAngleName => '角度';

  @override
  String get autofillPartGradientColorLabel => '顏色';

  @override
  String get autofillPartGradientAddColorButton => '新增顏色';

  @override
  String get autofillPartGradientRemoveButton => '解除漸層';

  @override
  String get autofillPartGradientFeatherName => '模糊強度';

  @override
  String get autofillPartGradientDragHint => '拖曳右側的把手可調整顏色順序';

  @override
  String autofillPartGradientStopLabel(int value) {
    return '切換位置: $value%';
  }

  @override
  String get autofillPartGradientStopDragHint =>
      '拖曳▲標記可調整各顏色的位置。漸層涵蓋部件的整個填色區域。';

  @override
  String get saveTreeScreenTitleTree => '存檔樹';

  @override
  String get saveTreeScreenTitleSlot => '存檔槽';

  @override
  String get timelineExportMenuItem => '匯出';

  @override
  String get timelineExportFrameMenuItem => '將目前影格匯出為圖片';

  @override
  String get timelineExportFrameDialogTitle => '將目前影格匯出為圖片';

  @override
  String get timelineExportFrameDialogMessage => '將目前顯示的這一影格儲存為靜態圖片。請選擇格式。';

  @override
  String get timelineExportFramePngOption => '儲存為PNG';

  @override
  String get timelineExportFrameJpegOption => '儲存為JPEG';

  @override
  String timelineExportFrameSuccessSnackbar(String fileName) {
    return '已儲存為$fileName（可於作品一覽分頁中確認）';
  }

  @override
  String get timelineExportFrameErrorSnackbar => '影格匯出失敗';

  @override
  String get timelineDurationChangeMenuItem => '變更長度';

  @override
  String get timelineCanvasSizeChangeMenuItem => '變更畫布尺寸';

  @override
  String get timelineDurationFramesLabel => '影格數';

  @override
  String get timelineDurationSecondsLabel => '秒數';

  @override
  String get timelineDurationShrinkConfirmTitle => '確定要縮短嗎？';

  @override
  String get timelineDurationShrinkConfirmBody =>
      '縮短場景會刪除新範圍之外的影格及其中的繪製內容和圖層。要刪除嗎？';

  @override
  String get timelineCanvasSizeDragHint => '拖曳框內可移動位置，拖曳四角可調整大小（接近原始尺寸時會自動吸附）';

  @override
  String get timelineCanvasSizeAngleLabel => '角度';

  @override
  String get saveTreeSaveAsChildHint => '將作為所選存檔的後續儲存。';

  @override
  String get saveTreeSaveAsRootHint => '將作為新的起點儲存在樹的最上方。';

  @override
  String get saveTreeCommentLabel => '備註';

  @override
  String get saveTreeCommentHint => '例：背景完成';

  @override
  String saveTreeSizeWarningSnackbar(String size) {
    return '存檔樹的容量正在變大（約$size）。建議刪除不需要的存檔資料。';
  }

  @override
  String get saveTreeDeleteFailedSnackbar => '存檔資料刪除失敗';

  @override
  String get saveTreeMemoNotSavedSnackbar => '備註儲存失敗。請確認剩餘儲存空間';

  @override
  String saveTreeSaveFailedSnackbar(String error) {
    return '儲存失敗。請確認剩餘儲存空間後再試一次（$error）';
  }

  @override
  String get saveTreeSlotWriteTooltip => '儲存到此存檔槽';

  @override
  String get saveTreeSlotLoadTooltip => '從此存檔槽讀取';

  @override
  String get saveTreeSlotDeleteTooltip => '刪除此存檔槽';

  @override
  String saveTreeSlotSaveDialogTitle(int n) {
    return '儲存到存檔槽$n';
  }

  @override
  String saveTreeSlotOverwriteWarning(String date) {
    return '將覆蓋現有資料（$date）。';
  }

  @override
  String get saveTreeRestoreAction => '讀取';

  @override
  String get saveTreeTimelineActionChoiceBody =>
      '請選擇是用目前內容「覆蓋儲存」這個存檔，還是「從此處繼續作業」。';

  @override
  String get saveTreeOverwriteAction => '覆蓋儲存';

  @override
  String get saveTreeOverwriteConfirmBody => '將以目前作品覆蓋此存檔。先前儲存的內容將會消失，確定嗎？';

  @override
  String get saveTreeProjectDetailResumeBody =>
      '要從這份存檔繼續作業嗎？\n\n目前的進度將被覆蓋。如需保留，請先手動儲存。';

  @override
  String get saveTreeLoadFailedSnackbar => '存檔資料讀取失敗';

  @override
  String saveTreeRestoredSnackbar(String name) {
    return '已讀取存檔資料（$name）';
  }

  @override
  String saveTreeSlotLabel(int n) {
    return '存檔槽$n';
  }

  @override
  String get saveTreeNoDataLabel => '沒有存檔資料';

  @override
  String get saveTreeEmptyTitle => '沒有存檔資料';

  @override
  String get saveTreeEmptyHint => '點擊上方的「儲存」按鈕即可建立第一個節點';

  @override
  String get saveTreeNodeDefaultTitle => '存檔';

  @override
  String saveTreeNodeDatedName(String date) {
    return '$date的存檔';
  }

  @override
  String get saveTreeChangeDataTitle => '變更存檔資料';

  @override
  String saveTreeChangeDataTitleWithProject(String name) {
    return '變更存檔資料（$name）';
  }

  @override
  String get saveTreeChangeExceedMessage =>
      '目前的存檔數量已\n超過新的可存檔數量上限。\n\n請選擇要保留的存檔資料。';

  @override
  String saveTreeKeepableCountLabel(int n) {
    return '可保留的存檔數：$n個';
  }

  @override
  String saveTreeKeepLatestButton(int n) {
    return '保留最新$n個';
  }

  @override
  String get saveTreeSelectDataButton => '選擇存檔資料';

  @override
  String saveTreeSelectedCountLabel(int selected, int limit) {
    return '已選擇：$selected / $limit個';
  }

  @override
  String get saveTreeBackButton => '返回';

  @override
  String get saveTreeNextButton => '下一步';

  @override
  String get saveTreeDiscardDialogTitle => '未選擇的存檔資料';

  @override
  String get saveTreeArchiveOptionTitle => '保留為封存（建議）';

  @override
  String get saveTreeArchiveOptionSubtitle => '切換回存檔樹方式時會自動還原。\n會佔用儲存空間。';

  @override
  String get saveTreeDeleteOptionTitle => '徹底刪除';

  @override
  String saveTreeDeleteOptionSubtitle(int count) {
    return '將徹底刪除未選擇的$count個資料。\n可節省儲存空間。\n※刪除後的資料無法復原。';
  }

  @override
  String get saveTreeApplyChangeButton => '套用變更';

  @override
  String get canvasEditMenuAutofillPresets => '自動上色設定';

  @override
  String get canvasEditMenuAutofillPresetsSubtitle => '編輯各部件的顏色、網點組合';

  @override
  String get canvasEditMenuBackgroundToggle => '切換背景';

  @override
  String get canvasEditMenuBackgroundCurrentColor => '目前：專案背景色（點擊切換為透明）';

  @override
  String get canvasEditMenuBackgroundCurrentTransparent => '目前：透明（點擊切換為專案背景色）';

  @override
  String get canvasEditMenuOnionSkinSubtitle => '以淡淡的方式疊加顯示前後格';

  @override
  String get canvasEditMenuFilterSubtitle => '套用模糊、色調曲線等效果';

  @override
  String get canvasEditMenuFrameMultiSelect => '多選影格';

  @override
  String get canvasEditMenuFrameMultiSelectSubtitle => '用於批次處理（如批次套用濾鏡等）';

  @override
  String get canvasEditMenuPressureCurve => '筆壓曲線·防手震';

  @override
  String get canvasEditMenuPressureCurveSubtitle => '開啟畫筆輸入設定（與設定畫面共用）';

  @override
  String get canvasEditMenuMeshTransform => '自由變形、網格變形';

  @override
  String get canvasEditMenuMeshTransformSubtitle => '無需選取範圍即可變形整個圖層';

  @override
  String get meshTransformPanelTitle => '自由變形、網格變形';

  @override
  String get meshTransformDensityLabel => '網格密度';

  @override
  String get meshTransformRotateLabel => '旋轉';

  @override
  String get meshTransformScaleLabel => '縮放';

  @override
  String get meshTransformApplyButton => '套用';

  @override
  String get meshTransformDiscardConfirmTitle => '要捨棄變形嗎？';

  @override
  String get meshTransformDiscardConfirmBody => '正在編輯的變形將被捨棄。';

  @override
  String get meshTransformDiscardConfirmAction => '捨棄';

  @override
  String get canvasLassoEnclosedLabel => '填滿封閉區域';

  @override
  String get canvasInvertSelectionTooltip => '反轉選取範圍';

  @override
  String get canvasRulerFirstUseTip => '使用尺規可以畫出筆直的線條和整齊的圖形。';

  @override
  String get canvasRulerTooltip => '尺規';

  @override
  String get commonUndo => '復原';

  @override
  String get commonRedo => '取消復原';

  @override
  String get canvasSettingsMenuTooltip => '設定/編輯';

  @override
  String canvasFrameSelectedCount(int selected, int total) {
    return '已選擇 $selected / $total 格';
  }

  @override
  String canvasFramesDeletedNotice(num count) {
    return '已刪除$count格';
  }

  @override
  String get canvasSelectAllButton => '全選';

  @override
  String get canvasDeselectAllButton => '取消全選';

  @override
  String get canvasSelectionFreeTransform => '自由變形';

  @override
  String get canvasSelectionUnifiedTransform => '一體變形';

  @override
  String get canvasSelectionMeshTransform => '網格變形';

  @override
  String get canvasSelectionRevertButton => '取消變形';

  @override
  String get canvasSelectionRevertTooltip => '放棄變形並結束選取工具';

  @override
  String get canvasSelectionApplyButton => '套用變形';

  @override
  String get canvasSelectionApplyTooltip => '保留變形和選取範圍並結束選取工具';

  @override
  String get canvasSelectionSliderMoveX => 'X 移動';

  @override
  String get canvasSelectionSliderMoveY => 'Y 移動';

  @override
  String get canvasSelectionSliderScale => '縮放';

  @override
  String get canvasSelectionSliderRotate => '旋轉';

  @override
  String get canvasApplyFilterButton => '套用濾鏡';

  @override
  String get canvasShapeOff => '關閉（返回一般筆刷）';

  @override
  String get canvasShapeLine => '線條';

  @override
  String get canvasShapeRect => '矩形';

  @override
  String get canvasShapeCircle => '圓形';

  @override
  String get canvasMissingMaterialsSnackbar => '有缺少的素材';

  @override
  String get canvasResearchButton => '重新搜尋';

  @override
  String get canvasTextInputTitle => '輸入文字';

  @override
  String get canvasTextEditTitle => '編輯文字';

  @override
  String get canvasTextInputHint => '請輸入文字';

  @override
  String get canvasTextFontLabel => '字型';

  @override
  String get canvasTextStandardFont => '標準字型';

  @override
  String get textFontBundledNotoSerifJp => 'Noto Serif JP';

  @override
  String get textFontBundledHakkouMincho => 'Hakkou Mincho';

  @override
  String get textFontBundledKuramubon => 'Kuramubon';

  @override
  String get textFontBundledDelaGothicOne => 'Dela Gothic One';

  @override
  String get textFontPickerReady => '可直接使用的字型';

  @override
  String get textFontPickerDownloadable => '可下載的字型';

  @override
  String get textFontPickerDownloadableNote =>
      '皆採用 SIL Open Font License 等授權，可免費用於商業用途。點按即可下載並選用該字型。';

  @override
  String get fontScriptJapanese => '日文';

  @override
  String get fontScriptKorean => '韓文';

  @override
  String get fontScriptChinese => '中文';

  @override
  String get canvasTextBold => '粗體';

  @override
  String get canvasTextItalic => '斜體';

  @override
  String get canvasTextVertical => '直排';

  @override
  String get canvasTypesettingHelpTooltip => '關於排版與注音';

  @override
  String get canvasTextLineHeight => '行距';

  @override
  String get canvasTextLetterSpacing => '字距';

  @override
  String get canvasTextAlign => '對齊';

  @override
  String get canvasTextOutline => '外框';

  @override
  String get canvasOutlineWidthLabel => '粗細';

  @override
  String get canvasHelpRotationTitle => '半形英數字旋轉（僅限直排）';

  @override
  String get canvasHelpRotationBody => '英文字母和符號會自動旋轉90°顯示。';

  @override
  String get canvasHelpTatechuyokoTitle => '縱中橫（僅限直排）';

  @override
  String get canvasHelpTatechuyokoBody =>
      '連續2位半形數字會自動以橫向排列的方式收納在一個字元的高度內（例：12）。';

  @override
  String get canvasHelpRubyTitle => '注音標示（類似日文振假名的讀音標示）';

  @override
  String canvasHelpRubyBody(String example) {
    return '輸入類似「$example」的格式，會在基底文字上方（橫排時）或右側（直排時）顯示小號的讀音標示。直排、橫排皆可使用，但含有注音標示的文字在橫排時將無法自動換行（僅支援手動換行）。';
  }

  @override
  String get canvasHelpRubyExample => '名字|míngzi';

  @override
  String get layerPanelTitle => '圖層';

  @override
  String get layerPanelHelpTooltip => '說明';

  @override
  String get layerPanelSearchHint => '依圖層名稱搜尋';

  @override
  String get layerPanelSelectAll => '全選';

  @override
  String get layerPanelDeselectAll => '取消全選';

  @override
  String get layerPanelNewLayerButton => '一般圖層';

  @override
  String get layerPanelNewFolderButton => '新增資料夾';

  @override
  String get layerPanelImportImageButton => '匯入圖片';

  @override
  String get layerImportFit => '放入整張圖片';

  @override
  String get layerImportFitDesc => '整張圖片都放在畫布內。';

  @override
  String get layerImportFill => '填滿畫布';

  @override
  String get layerImportFillDesc => '超出畫布的部分會被裁掉。';

  @override
  String get layerImportReplace => '替換目前圖層';

  @override
  String get layerImportReplaceDesc => '不新增圖層，把目前圖層的畫替換為圖片。';

  @override
  String get canvasImagePlacementTitle => '放置圖片';

  @override
  String get canvasImagePlacementHint =>
      '拖曳圖片可移動位置，拖曳四角可調整大小，拖曳右上角的圓圈可旋轉。點按「取消」可重新選擇圖片。';

  @override
  String get canvasImagePlacementUnreadable => '無法載入圖片，請選擇其他圖片。';

  @override
  String layerPanelDefaultLayerName(int n) {
    return '圖層$n';
  }

  @override
  String layerPanelDefaultFolderName(int n) {
    return '資料夾$n';
  }

  @override
  String layerPanelDefaultLineartName(int n) {
    return '線稿$n';
  }

  @override
  String layerPanelDefaultAutofillName(int n) {
    return '自動上色$n';
  }

  @override
  String layerPanelDefaultCommonName(int n) {
    return '共用$n';
  }

  @override
  String layerPanelDefaultTextName(int n) {
    return '文字$n';
  }

  @override
  String layerPanelAutofillLineartLayerName(String name) {
    return '$name（線稿）';
  }

  @override
  String layerPanelAutofillFillLayerName(String name) {
    return '$name（自動上色）';
  }

  @override
  String get layerPanelClippingBadge => '剪裁';

  @override
  String get layerPanelAddTooltip => '新增其他';

  @override
  String get layerPanelAutofillMarkTooltip => '線稿已更新。點一下即可將自動上色更新為最新狀態。';

  @override
  String get layerPanelRangeAllFrames => '全部影格';

  @override
  String get layerPanelRangeCurrentScene => '目前場景';

  @override
  String get layerPanelRangeSceneSpecified => '指定場景';

  @override
  String layerPanelRangeFrameSpan(int start, int end) {
    return '$start～$end';
  }

  @override
  String get layerPanelMenuFrameRangeChange => '變更顯示影格範圍';

  @override
  String get layerPanelMenuRangeChange => '變更顯示範圍';

  @override
  String get layerPanelMenuPartAssign => '部件設定';

  @override
  String get layerPanelMenuRunAutofill => '執行自動上色';

  @override
  String get layerPanelMenuOrphanFill => '以最新顏色填色';

  @override
  String get layerPanelMenuOrphanFillSubtitle => '找不到對應的線稿圖層，因此僅執行顏色更新';

  @override
  String get layerPanelMenuReplaceMaterial => '替換素材';

  @override
  String layerPanelDeleteConfirmTitle(String name) {
    return '要刪除$name嗎？';
  }

  @override
  String get layerPanelDeleteConfirmBody => '將從此素材顯示範圍內的所有影格中刪除。';

  @override
  String layerCommonDeleteThisFrameOnly(int n) {
    return '僅從此影格（F$n）移除';
  }

  @override
  String get layerCommonDeleteThisFrameOnlyDesc => '其他影格仍會保留。';

  @override
  String layerCommonDuplicateThisFrameOnly(int n) {
    return '僅複製到此影格（F$n）';
  }

  @override
  String get layerCommonDuplicateThisFrameOnlyDesc => '作為一般圖層，只複製到此影格。';

  @override
  String get layerPanelRangeDialogTitle => '顯示範圍';

  @override
  String get layerPanelRangeStartFrameLabel => '起始影格';

  @override
  String get layerPanelRangeEndFrameLabel => '結束影格';

  @override
  String get rangeSliderStartSide => '開始';

  @override
  String get rangeSliderEndSide => '結束';

  @override
  String get layerPanelRangeTilde => '～';

  @override
  String get layerPanelRangeUseCurrentButton => '從第一個影格到最後一個影格';

  @override
  String layerPanelRangeNumberError(int count) {
    return '請輸入介於 1 和 $count 之間的起始影格與結束影格。';
  }

  @override
  String get layerPanelRangeOrderError => '結束影格不能早於起始影格。';

  @override
  String get layerPanelRangeTargetSceneLabel => '目標場景';

  @override
  String get layerPanelRangeFrameRangeLabel => '指定影格範圍';

  @override
  String get layerPanelMenuNormalLayer => '一般圖層';

  @override
  String get layerPanelMenuCommonLayer => '共用圖層';

  @override
  String get layerPanelMenuLineartLayer => '自動上色用線稿圖層';

  @override
  String get layerPanelMenuAutofillLayer => '自動上色圖層';

  @override
  String get layerPanelOpacityLabel => '不透明度';

  @override
  String get layerPanelLockLabel => '鎖定';

  @override
  String get layerPanelOpacityLockLabel => '鎖定不透明度';

  @override
  String get canvasLayerLockedNotice => '此圖層已鎖定，無法編輯。請在圖層設定中關閉「鎖定」。';

  @override
  String get layerPanelBrightnessToAlphaOpacityLocked =>
      '此圖層的不透明度已鎖定，無法使用「依明度透明化」。請在圖層設定中關閉「鎖定不透明度」。';

  @override
  String get layerPanelSelectionLayerName => '選取圖層';

  @override
  String get layerPanelSelectionReset => '重設選取範圍';

  @override
  String get layerPanelClearPixels => '清除繪製內容';

  @override
  String get layerPanelClearPixelsInSelection => '只清除選取範圍內';

  @override
  String get canvasClearFrame => '清除此影格的全部繪畫';

  @override
  String get canvasClearFrameConfirmTitle => '要清除此影格的全部繪畫嗎？';

  @override
  String get canvasClearFrameConfirmBody =>
      '將清除此影格上繪製的全部內容，包括隱藏圖層。鎖定的圖層、共用圖層、文字和素材不會被清除。即使有選取範圍，也會清除整個影格。可以復原。';

  @override
  String get canvasClearFrameAction => '全部清除';

  @override
  String get canvasClearFrameNothing => '沒有可清除的繪畫。鎖定的圖層、共用圖層、文字和素材不在全部清除的範圍內。';

  @override
  String layerPanelClearConfirmTitle(String name) {
    return '要清除$name的繪畫嗎？';
  }

  @override
  String get layerPanelClearConfirmBody => '將清除此影格中該圖層的全部繪畫。可以復原。';

  @override
  String get layerPanelClearConfirmBodyCommon =>
      '將在它顯示的每個影格中清除該共用圖層的全部繪畫。可以復原。';

  @override
  String get layerPanelClearConfirmBodyMaterial => '素材只在此影格消失，前後影格仍會正常顯示。可以復原。';

  @override
  String get layerPanelClearConfirmBodyInSelection =>
      '只清除該圖層繪畫中位於選取範圍內的部分。可以復原。';

  @override
  String get layerPanelClearConfirmCommonNote => '這是共用圖層，因此會在它顯示的每個影格中都被清除。';

  @override
  String get canvasSelectionLayerNotice =>
      '在選取圖層上，可以用筆、橡皮擦和油漆桶繪製選取範圍。其他操作請先選擇要繪畫的圖層。';

  @override
  String get layerPanelClearOpacityLocked =>
      '此圖層的不透明度已鎖定，無法清除繪製內容。請在圖層設定中關閉「鎖定不透明度」。';

  @override
  String get layerPreviewLoadFailed => '無法顯示此圖層的畫面';

  @override
  String canvasHistoryMovedToScene(String scene, int frame) {
    return '已移至「$scene」的第$frame個影格';
  }

  @override
  String get canvasMaterialLayerNotice =>
      '此圖層是時間軸的素材，無法在畫布上編輯。請在時間軸中編輯素材，並在其他圖層上繪畫。';

  @override
  String get canvasTextLayerNotice =>
      '此圖層是用文字工具放置的文字，無法用畫筆等工具編輯。請用文字工具點按文字進行修改，並在其他圖層上繪畫。';

  @override
  String brushPanelDeleteConfirmTitle(String name) {
    return '要刪除「$name」嗎？';
  }

  @override
  String get brushPanelDeleteConfirmBody => '刪除的筆刷無法復原。';

  @override
  String get brushPanelResetRememberedValues => '將粗細和不透明度恢復為預設值';

  @override
  String numberInputRangeError(String min, String max) {
    return '請輸入$min到$max之間的數字';
  }

  @override
  String get layerPanelClippingDescription => '僅在下方圖層的不透明範圍內繪製';

  @override
  String get layerPanelConvertToCommonLabel => '變更為共用圖層';

  @override
  String get layerPanelConvertOption1Title => '將目前圖層設為共用圖層';

  @override
  String get layerPanelConvertOption1Subtitle => '僅將此圖層設定為共用圖層';

  @override
  String get layerPanelConvertOption2Title => '合併顯示中的圖層後設為共用圖層';

  @override
  String get layerPanelConvertOption2Subtitle => '將目前顯示中所有圖層合併的結果建立為共用圖層';

  @override
  String get layerPanelCommonRangeTitle => '共用圖層範圍';

  @override
  String get layerPanelHelpDialogTitle => '關於圖層';

  @override
  String get layerPanelHelpBlendModeBody =>
      '變更圖層的合成方式，包括色彩增值、濾色、覆蓋等。點按圖塊後，上方的預覽會顯示此影格使用該合成方式的效果，點按「套用」即可確定。';

  @override
  String get layerPanelHelpClippingBody => '僅在下方圖層的不透明像素範圍內繪製。需要控制繪製範圍時請使用此功能。';

  @override
  String get layerPanelCommonLayerLabel => '共用圖層';

  @override
  String get layerPanelHelpCommonLayerBody => '在多個影格之間共用相同內容的圖層。可設定顯示的影格範圍。';

  @override
  String get layerPanelAutofillMethodTitle => '自動上色方式';

  @override
  String get layerPanelAutofillNoLineartSnackbar => '找不到對應的自動上色用線稿圖層。';

  @override
  String get layerPanelAutofillNote1 => '※ 首次執行自動上色時，無論選擇哪種方式都會依線稿建立新的填色。';

  @override
  String get layerPanelAutofillNote2 => '※ 若不存在自動上色圖層，無論選擇哪一項都會從頭判定區域進行自動上色。';

  @override
  String get layerPanelAutofillSmartUpdateTitle => '只更新有變化的形狀';

  @override
  String get layerPanelAutofillSmartUpdateHint =>
      '一般情況建議使用。套用線稿變更，同時盡可能保留既有的手動調整';

  @override
  String get layerPanelAutofillSmartUpdateNote =>
      '※ 新增區域會自動填色，重疊的既有區域保留原有顏色，已從線稿移除的區域會被清除。';

  @override
  String get layerPanelAutofillRepaintTitle => '依線稿更新形狀並上色';

  @override
  String get layerPanelAutofillRepaintHint => '需要讓填色形狀跟隨目前自動上色用線稿時使用';

  @override
  String get layerPanelAutofillRepaintNote =>
      '※ 將依自動上色用線稿重新判定區域。目前的自動上色形狀會被取代。';

  @override
  String get layerPanelAutofillColorUpdateTitle => '保留形狀，只更新顏色';

  @override
  String get layerPanelAutofillColorUpdateHint => '希望保留手動調整過的自動上色形狀時使用';

  @override
  String get layerPanelAutofillColorUpdateNote =>
      '※ 在保留目前不透明區域的同時更新為最新顏色。手動調整的形狀會保留。';

  @override
  String get layerPanelExecuteButton => '執行';

  @override
  String get layerPanelAutofillPartMissingSnackbar => '尚未設定部件。請透過「部件設定」進行設定。';

  @override
  String get layerPanelAutofillPickPartTitle => '選擇要上色的部件';

  @override
  String get layerPanelAutofillPickPartEmptyHint => '在自動上色設定中建立部件後，即可在此選擇。';

  @override
  String get layerPanelAutofillOpenPresets => '開啟自動上色設定';

  @override
  String get layerPanelAutofillAddWithoutPart => '不選擇部件直接新增';

  @override
  String timelineAutofillPartlessLayers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count個自動上色圖層未設定部件，因此沒有上色。請在圖層選單的「部件設定」中設定。',
    );
    return '$_temp0';
  }

  @override
  String get layerPanelAutofillPresetMissingSnackbar => '在自動上色設定中找不到對應的部件。';

  @override
  String get layerPanelOrphanFillSuccessSnackbar => '找不到對應的線稿圖層，已改為以最新顏色填色。';

  @override
  String get layerPanelOrphanFillFailSnackbar => '未設定部件，或沒有填色形狀，因此無法處理。';

  @override
  String get layerPanelAutofillUpdateHelpTitle => '自動上色更新標記';

  @override
  String get layerPanelAutofillUpdateHelpBody => '目前的自動上色並非最新狀態。點一下即可更新。';

  @override
  String layerPanelReplaceMaterialSuccessSnackbar(String name) {
    return '已替換素材：$name';
  }

  @override
  String get layerPanelReplaceMaterialFailedSnackbar => '無法替換素材。請檢查圖片檔案後重試。';

  @override
  String layerPanelImportImageSuccessSnackbar(String name) {
    return '已匯入圖片：$name';
  }

  @override
  String layerPanelCopySuffix(String name) {
    return '$name的副本';
  }

  @override
  String get layerCopiedNotice => '已複製圖層。向下滑動即可貼上';

  @override
  String get layerPastedNotice => '已貼上圖層';

  @override
  String get layerCopyFailedNotice => '無法複製圖層';

  @override
  String get layerPasteEmptyNotice => '沒有可貼上的已複製圖層';

  @override
  String get layerPanelTwoFingerSwipeHint => '用兩根手指在圖層上向上滑動可複製，向下滑動可貼上';

  @override
  String get timelineFullscreenPreviewCloseTooltip => '關閉全螢幕預覽';

  @override
  String get timelineDefaultProjectName => '專案名稱';

  @override
  String get timelinePreviewPlaceholder => '預覽';

  @override
  String get timelinePreviewFullscreenTip => '點一下即可全螢幕顯示預覽，方便確認成品效果。';

  @override
  String get timelineSplitTooltip => '分割';

  @override
  String timelineSplitResultOne(String name, int before, int after) {
    return '將「$name」在F$before與F$after之間分成兩段。';
  }

  @override
  String timelineSplitResultMany(int count, int before, int after) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '將$count個片段在F$before與F$after之間各分成兩段。',
    );
    return '$_temp0';
  }

  @override
  String timelineSplitNoneAtPlayhead(int frame) {
    return '播放位置（F$frame）上沒有片段。請將播放位置移到要分割的地方。';
  }

  @override
  String timelineSplitChosenAway(int frame) {
    return '所選片段不在播放位置（F$frame）上。請移動播放位置，或選擇其他片段。';
  }

  @override
  String get timelineSplitHintAll => '點一下片段來選取，即可只分割選取的片段。';

  @override
  String get timelineSplitHintChosen => '只分割點選的片段。再點一下可取消選擇。';

  @override
  String get timelineSplitApply => '分割';

  @override
  String get timelineSplitClearChoice => '取消選擇';

  @override
  String get timelineClipMoveTip => '長按片段並左右或上下拖曳即可移動。上下拖曳可移到另一列。點按可開啟設定。';

  @override
  String get timelineVideoFrameUnavailable => '無法顯示影片畫面';

  @override
  String get timelineFadeToColor => '淡出';

  @override
  String get timelineFadeFromColor => '淡入';

  @override
  String get timelineEffectTrackFadeIn => '淡入';

  @override
  String get timelineEffectTrackFadeOut => '淡出';

  @override
  String get previewShowCameraView => '依相機視角顯示';

  @override
  String get previewShowWholeCanvas => '顯示整個畫布';

  @override
  String get timelinePreviewFullscreenTooltip => '全螢幕顯示預覽';

  @override
  String get timelineAddVideoTooltip => '+ 影片';

  @override
  String get timelineAddAudioTooltip => '+ 音源';

  @override
  String get timelineEffectFilterLabel => '特效濾鏡';

  @override
  String get timelineAddCameraKfTooltip => '新增相機關鍵影格';

  @override
  String get timelineAddWatermarkTooltip => '+ 浮水印';

  @override
  String get timelineStackScopeRange => '影格範圍';

  @override
  String get timelineStackTargetLabel => '此疊放順序用於';

  @override
  String get timelineStackTargetScenes => '多選場景';

  @override
  String get timelineStackTargetAllFrames => '所有影格';

  @override
  String get timelineStackScenesHint =>
      '所選場景的所有影格使用相同的順序。在這裡調整後，所選的全部場景都會使用該順序。';

  @override
  String get timelineStackAllFramesHint =>
      '所有場景的所有影格使用相同的順序。在這裡調整後，所有場景都會使用該順序。';

  @override
  String get timelineStackRangesTakePriority => '指定了影格範圍的影格優先使用該範圍的順序。';

  @override
  String timelineStackRangeLabel(int start, int end) {
    return 'F$start～F$end';
  }

  @override
  String timelineStackRangeAdd(int n) {
    return '在F$n新增範圍';
  }

  @override
  String get timelineStackRangeHint => '只有指定範圍內的影格使用這裡排列的順序，範圍外使用整個場景的順序。';

  @override
  String get timelineStackRangeEmpty => '還沒有範圍。用上面的按鈕可在目前影格建立。';

  @override
  String timelineStackRangeOrderHint(String range) {
    return '$range的疊放順序（越靠上越在前）。拖曳把手或使用箭頭調整順序。';
  }

  @override
  String get timelineStackRangeDelete => '刪除此範圍';

  @override
  String get timelineAddMaterialTooltip => '新增素材';

  @override
  String get timelineAddSceneTooltip => '新增場景';

  @override
  String sceneDefaultName(int number) {
    return '場景$number';
  }

  @override
  String get timelineMaterialRowLabel => '所在列';

  @override
  String get timelineMaterialNewRow => '新列';

  @override
  String get timelineAddTextTooltip => '+ 文字';

  @override
  String get timelineAddImageTooltip => '+ 圖片';

  @override
  String get timelineStackOrderTitle => '疊放順序';

  @override
  String get timelineMaterialText => '文字';

  @override
  String get timelineAddTextDialogTitle => '新增文字';

  @override
  String get timelineEditSectionText => '文字';

  @override
  String get timelineEditSectionTransform => '位置';

  @override
  String get timelineEditSectionMask => '遮罩';

  @override
  String get timelineEditSectionCrop => '裁切';

  @override
  String get timelineCropHint => '從素材的邊緣裁掉可見的部分。也可以在預覽上拖曳邊框的角和邊。原圖片或影片不會改變。';

  @override
  String get timelineCropLeft => '裁切左側';

  @override
  String get timelineCropRight => '裁切右側';

  @override
  String get timelineCropTop => '裁切頂部';

  @override
  String get timelineCropBottom => '裁切底部';

  @override
  String get timelineCropReset => '重設裁切';

  @override
  String get timelineEditSectionRegion => '選取範圍';

  @override
  String get timelineRegionHint =>
      '在預覽上拖曳圈出一個範圍，然後選擇移動/變形、建立副本或刪除。影片的每個影格都會套用相同的編輯。原圖片或影片不會改變。';

  @override
  String get timelineRegionShapeFreehand => '自由形狀';

  @override
  String get timelineRegionNoSelection => '尚未選取範圍。';

  @override
  String get timelineRegionMove => '移動/變形';

  @override
  String get timelineRegionSelectAll => '全選';

  @override
  String get timelineRegionClearSelection => '取消選取';

  @override
  String timelineRegionLimit(int count) {
    return '最多可新增$count個選取範圍編輯。';
  }

  @override
  String get timelineRegionAdjustHint =>
      '在預覽上拖曳可移動，拖曳角落的圓點可縮放，拖曳邊上的圓點可橫向或縱向拉伸，拖曳上方的圓點可旋轉。也可以用兩指操作。';

  @override
  String get timelineRegionScaleX => '橫向縮放';

  @override
  String get timelineRegionScaleY => '縱向縮放';

  @override
  String get timelineRegionFlipHorizontal => '水平翻轉';

  @override
  String get timelineRegionFlipVertical => '垂直翻轉';

  @override
  String get timelineRegionResetTransform => '恢復原位';

  @override
  String get timelineRegionDone => '完成';

  @override
  String timelineRegionEditsTitle(int count) {
    return '選取範圍編輯（$count）';
  }

  @override
  String timelineRegionEditNumbered(int number, String action) {
    return '$number. $action';
  }

  @override
  String get timelineRegionEditRemove => '移除此編輯';

  @override
  String get timelineRegionRemoveAll => '移除全部選取範圍編輯';

  @override
  String get timelineEditSectionDuration => '長度調整';

  @override
  String get timelineDurationRangeTitle => '時間範圍';

  @override
  String get timelineDurationRangeHint =>
      '片段在時間軸上占用的第一個影格和最後一個影格。也可以在時間軸上拖曳片段的邊緣來變更。';

  @override
  String get timelineDurationStartLabel => '起始影格';

  @override
  String get timelineDurationEndLabel => '結束影格';

  @override
  String timelineDurationLength(int frames, String seconds) {
    return '長度：$frames個影格（$seconds秒）';
  }

  @override
  String timelineDurationInvalid(int max) {
    return '請輸入1到$max之間的整數。起始不能在結束之後。';
  }

  @override
  String get timelineDurationOverlap => '未變更：使用此範圍會與同一列的其他片段重疊。';

  @override
  String get timelineDurationBeforeSource => '未變更：片段不能早於其音訊的開頭。';

  @override
  String get timelineTransformRotationX => 'X軸旋轉';

  @override
  String get timelineTransformRotationY => 'Y軸旋轉';

  @override
  String get timelineTransformRotationZ => 'Z軸旋轉';

  @override
  String get timelineTransformReset => '重設位置';

  @override
  String timelineKeyframeAddHere(int n) {
    return '在F$n新增關鍵影格';
  }

  @override
  String timelineKeyframeRemoveHere(int n) {
    return '刪除F$n的關鍵影格';
  }

  @override
  String get timelineKeyframeWholeHint => '整個素材使用相同的位置。要讓它動起來，請移到其他影格並新增關鍵影格。';

  @override
  String timelineKeyframeAnimHint(int count, int n) {
    return '$count個關鍵影格：修改會記錄在F$n，中間的影格自動補間。';
  }

  @override
  String get timelineGizmoHint => '在預覽上拖曳可移動，拖曳角落的圓點可縮放，拖曳上方的圓點可旋轉。也可以用兩指操作。';

  @override
  String timelineMaterialOutOfRange(int start, int end) {
    return '此影格不顯示（在F$start～F$end顯示）';
  }

  @override
  String get timelineMaskNone => '無';

  @override
  String get timelineMaskRectangle => '矩形';

  @override
  String get timelineMaskEllipse => '橢圓';

  @override
  String get timelineMaskCenterX => '中心 X';

  @override
  String get timelineMaskCenterY => '中心 Y';

  @override
  String get timelineMaskWidth => '寬度';

  @override
  String get timelineMaskHeight => '高度';

  @override
  String get timelineMaskFeather => '羽化';

  @override
  String get timelineMaskInvert => '反轉（隱藏內側）';

  @override
  String get timelineMaskHint => '只顯示遮罩內側。反轉後改為隱藏內側。';

  @override
  String get timelineStackOrderHint => '越靠上越顯示在前面。拖曳把手或使用箭頭調整順序。';

  @override
  String get timelineStackScopeScene => '目前整個場景';

  @override
  String get timelineStackFrameUnit => '影格（插畫）';

  @override
  String get timelineStackResetScene => '恢復預設順序';

  @override
  String get timelineStackFrameMaskTitle => '影格（插畫）遮罩';

  @override
  String get timelineStackFrameMaskHint => '只裁切繪製的畫面，不影響文字、圖片和影片。在畫布上繪製時不會被隱藏。';

  @override
  String get timelineStackMoveUp => '上移一層';

  @override
  String get timelineStackMoveDown => '下移一層';

  @override
  String timelineStackSelectedCount(int count) {
    return '已選擇$count項';
  }

  @override
  String get timelineStackBringToFront => '移到最前';

  @override
  String get timelineStackSendToBack => '移到最後';

  @override
  String get timelineStackDeselectAll => '取消全選';

  @override
  String get timelineStackSelectAll => '全選';

  @override
  String get timelineStackMultiSelectHint =>
      '長按項目即可多選。選取的項目可以用箭頭、拖曳或下方的按鈕一起移動。';

  @override
  String get timelineWatermarkNotRegisteredTitle => '尚未註冊浮水印';

  @override
  String get timelineWatermarkNotRegisteredBody => '請先在設定畫面的「浮水印」中註冊圖片或文字。';

  @override
  String get timelineOpenSettingsButton => '開啟設定';

  @override
  String get timelineWatermarkSelectTitle => '選擇浮水印';

  @override
  String timelineWatermarkAddedSnackbar(String name) {
    return '已新增浮水印（將顯示於全部影格）：$name';
  }

  @override
  String get timelineWatermarkEditTitle => '編輯浮水印';

  @override
  String get timelineWatermarkAngleLabel => '角度';

  @override
  String get timelineWatermarkSizeLabel => '大小';

  @override
  String get timelineWatermarkOpacityLabel => '不透明度';

  @override
  String get timelineWatermarkLoopLabel => '永遠顯示（循環顯示）';

  @override
  String get timelineWatermarkLoopSubtitle => '關閉後僅顯示於目前場景';

  @override
  String get timelineConfirmButton => '確定';

  @override
  String get timelineClipSelectDoneButton => '完成';

  @override
  String get timelineClipOverlapDialogTitle => '與現有片段重疊';

  @override
  String get timelineClipOverlapDialogBody => '貼上位置與現有片段重疊，要如何放置？';

  @override
  String get timelineClipPasteTooLong => '選取的片段組無法放入目標場景。請先延長場景，再貼上。';

  @override
  String get timelineClipOverlapPlaceBefore => '放在前面';

  @override
  String get timelineClipOverlapPlaceAfter => '放在後面';

  @override
  String get timelineClipOverlapPlaceNewRow => '重疊放置（新增一列）';

  @override
  String get timelineSceneRenameTitle => '場景改名';

  @override
  String get timelineSceneDeleteMenuItem => '刪除場景';

  @override
  String get timelineDurationLimitTitle => '已達到長度上限';

  @override
  String get timelineDurationLimitBodyFree =>
      '免費版可將作品延長至 90 秒。延長片長權益可將上限提高到 2 小時。';

  @override
  String get timelineDurationLimitBodyPremium => '延長片長權益可將作品延長至 2 小時。';

  @override
  String timelineSceneDeleteConfirmTitle(String name) {
    return '要刪除「$name」嗎？';
  }

  @override
  String get timelineSceneDeleteConfirmBody =>
      '場景內的全部影格、共用圖層、文字素材、影片素材、圖片素材、浮水印等全部資料都將被刪除。';

  @override
  String timelineSceneMultiDeleteConfirmTitle(int count) {
    return '要刪除已選取的$count個場景嗎？';
  }

  @override
  String get timelineAutofillUpdateHelpBody =>
      '此場景／影格中包含並非最新狀態的自動上色圖層。在圖層面板中點一下目標圖層即可更新。';

  @override
  String get timelineFrameTrackLabel => '影格';

  @override
  String get timelineFrameClipboardStale => '複製的影格已被刪除，無法貼上。';

  @override
  String get timelineCopiedSnackbar => '已複製，可使用貼上按鈕進行貼上。';

  @override
  String get timelineCutSnackbar => '已剪下，可使用貼上按鈕進行貼上。';

  @override
  String get timelineSceneClipboardGone => '複製的場景已被刪除，無法貼上。';

  @override
  String get timelineTrackRowRenameTitle => '重新命名列';

  @override
  String get timelineTrackRowReorderTooltip => '拖曳以將此列上下交換';

  @override
  String get timelineClipRowOverlapRefused => '未更改所在列：片段會與該列的另一個片段重疊。';

  @override
  String get timelineCameraTrackLabel => '相機';

  @override
  String timelineTrackRowName(String kind, int number) {
    return '$kind$number';
  }

  @override
  String get timelineEndCardDefaultLogoLabel => 'NIARIM標誌';

  @override
  String get timelineEndCardHiddenLabel => '隱藏';

  @override
  String get timelineEndCardTrackLabel => '片尾標記軌道';

  @override
  String get timelineMarkerTrackLabel => '時間戳記';

  @override
  String timelineMarkerAddDialogTitle(int n) {
    return '在F$n加入時間戳記';
  }

  @override
  String timelineMarkerEditDialogTitle(int n) {
    return '時間戳記：F$n';
  }

  @override
  String get timelineMarkerCommentHint => '備註（例：這裡對嘴形「啊」）';

  @override
  String timelineAddClipDialogTitle(String trackName) {
    return '新增$trackName片段';
  }

  @override
  String get timelineAddMaterialFailedSnackbar => '無法新增素材。請檢查檔案後重試。';

  @override
  String get timelineClipLabelFieldLabel => '標籤';

  @override
  String get timelineClipStartLabel => '開始：';

  @override
  String get timelineClipLengthLabel => '長度：';

  @override
  String get timelineAutofillNote2 => '※ 若不存在自動上色圖層，無論選擇哪一項都會從頭判定區域進行自動上色。';

  @override
  String get timelineAutofillTargetLabel => '執行對象';

  @override
  String get timelineAutofillScopeCurrentFrame => '僅目前影格';

  @override
  String get timelineAutofillScopeCurrentScene => '以場景為單位（目前場景的全部影格）';

  @override
  String get timelineAutofillScopeAllScenes => '全部影格（整個專案）';

  @override
  String get timelineAutofillScopeFrameRange => '指定影格範圍（目前場景）';

  @override
  String timelineAutofillRangeHint(int count) {
    return '影格編號與時間軸上顯示的相同（1到$count）。會依作品記住上次指定的範圍。';
  }

  @override
  String get timelineAutofillProgressTitle => '正在執行自動上色';

  @override
  String timelineAutofillProgressSubtitle(int count) {
    return '$count影格';
  }

  @override
  String timelineAutofillCompleteSnackbar(int count) {
    return '自動上色已完成（處理了$count項）';
  }

  @override
  String get smartAutofillMethodTraditionalTitle => '傳統自動上色';

  @override
  String get smartAutofillMethodTraditionalHint => '填滿每個部件線稿圖層中圈出的區域';

  @override
  String get smartAutofillMethodTitle => '一次分開塗全部部件';

  @override
  String get smartAutofillMethodHint =>
      '直接用平時畫的線稿區分頭髮、皮膚、衣服等上色，無需為每個部件單獨分開並閉合線條';

  @override
  String get smartAutofillDialogTitle => '一次分開塗全部部件';

  @override
  String get smartAutofillDialogNote =>
      '選擇部件，在其內部短短描一筆。全部線稿合起來作為邊界；被髮束或摺痕線分開的區域仍算同一部件。只有沒有畫邊界線的地方才用「看不見的邊界」隔開（不會出現在成品中）。';

  @override
  String get smartAutofillPresetLabel => '自動上色設定';

  @override
  String get smartAutofillBackground => '背景';

  @override
  String get smartAutofillDivider => '看不見的邊界';

  @override
  String get smartAutofillEraser => '擦除';

  @override
  String get smartAutofillUndoStroke => '復原一筆';

  @override
  String get smartAutofillClearStrokes => '全部清除';

  @override
  String get smartAutofillReferenceLayers => '用作邊界的圖層';

  @override
  String get smartAutofillReferenceNote =>
      '所有自動填色線稿圖層（包括隱藏的）都會合起來作為邊界。只有在沒有自動填色線稿時，才會使用顯示中的普通圖層。';

  @override
  String get smartAutofillReviewLegend => '斜線區域不太確定，請檢查';

  @override
  String get smartAutofillNeedSeed => '請至少在想塗的一個部件內部描一筆';

  @override
  String get smartAutofillRunButton => '按這些標記上色';

  @override
  String get smartAutofillProgressTitle => '正在一次分開塗全部部件';

  @override
  String smartAutofillCompleteSnackbar(int count) {
    return '一次分開塗全部部件已完成（$count影格）';
  }

  @override
  String smartAutofillReviewSnackbar(int count) {
    return '有$count影格需要檢查。補上標記後從其中一格重新執行即可修正';
  }

  @override
  String smartAutofillSkippedSnackbar(int count) {
    return '沒有標記影格的場景中有$count影格未能上色';
  }

  @override
  String get timelineEffectTypeFade => '淡入淡出';

  @override
  String get timelineEffectTypeGaussianBlur => '高斯模糊';

  @override
  String get timelineEffectTypeLensBlur => '鏡頭模糊';

  @override
  String get timelineEffectTypeMosaic => '馬賽克';

  @override
  String get timelineEffectTypeChromaticAberration => '色差';

  @override
  String get timelineEffectTypeNoise => '雜訊';

  @override
  String get timelineEffectTypeSepia => '懷舊棕褐';

  @override
  String get timelineEffectTypeAnimeStyle => '動漫風';

  @override
  String get timelineEffectTypeRetroAnime => '復古動漫';

  @override
  String get timelineEffectTypeCrt => '老電視';

  @override
  String get timelineEffectTypeAnimatedNoise => '動態雜訊';

  @override
  String get timelineEffectTypeRain => '下雨';

  @override
  String get timelineEffectFilterEmptyState => '沒有濾鏡\n請點選＋新增按鈕來新增';

  @override
  String get timelineRangeStartLabel => '開始';

  @override
  String get timelineRangeEndLabel => '結束';

  @override
  String get timelineEffectSizeLabel => '大小';

  @override
  String get timelineEffectStrengthLabel => '強度';

  @override
  String get timelineEffectFadeLengthLabel => '淡入淡出長度';

  @override
  String get timelineEffectAmountLabel => '數量';

  @override
  String get timelineEffectGrainSizeLabel => '顆粒大小';

  @override
  String get timelineEffectRainIntensityLabel => '降雨強度';

  @override
  String get timelineEffectRainSpeedLabel => '速度';

  @override
  String get timelineEffectRainSizeLabel => '雨滴大小';

  @override
  String get timelineEffectWindAngleLabel => '風向角度';

  @override
  String get timelineEffectTypeFog => '霧';

  @override
  String get timelineEffectTypeSnow => '雪·花瓣';

  @override
  String get timelineEffectTypeSparkle => '光點';

  @override
  String get timelineEffectTypeHeatHaze => '熱浪';

  @override
  String get timelineEffectNoiseKindFilmGrain => '膠片顆粒';

  @override
  String get timelineEffectNoiseKindStatic => '電視雪花';

  @override
  String get timelineEffectNoiseKindColor => '彩色雜訊';

  @override
  String get timelineEffectNoiseKindOldFilm => '老電影';

  @override
  String get timelineEffectNoiseKindGlitch => '故障風';

  @override
  String get timelineEffectNoiseHintFilmGrain => '像膠片一樣的細小顆粒，每個影格都會變化。';

  @override
  String get timelineEffectNoiseHintStatic =>
      '像沒有訊號的電視一樣，黑白雪花覆蓋在畫面上，同時一條明亮的光帶緩緩向下移動。';

  @override
  String get timelineEffectNoiseHintColor => '紅、綠、藍三色顆粒，每個影格都會變化。';

  @override
  String get timelineEffectNoiseHintOldFilm => '像老電影一樣出現灰塵、毛髮和垂直刮痕，亮度會輕微閃動。';

  @override
  String get timelineEffectNoiseHintGlitch =>
      '畫面中的橫條向兩側錯開、顏色分離，就像訊號出了故障。有些影格保持平靜。';

  @override
  String get timelineEffectFogDensityLabel => '濃度';

  @override
  String get timelineEffectFogSizeLabel => '霧的大小';

  @override
  String get timelineEffectFlowDirectionLabel => '流動方向';

  @override
  String get timelineEffectFogGroundLabel => '向下聚集';

  @override
  String get timelineEffectFogHint => '霧一邊變化形狀，一邊在畫面上緩緩流動。調高「向下聚集」，霧會聚到畫面下方。';

  @override
  String get timelineEffectFallingSnow => '雪';

  @override
  String get timelineEffectFallingPetals => '花瓣';

  @override
  String get timelineEffectFallingConfetti => '彩紙';

  @override
  String get timelineEffectFallingAmountLabel => '飄落數量';

  @override
  String get timelineEffectSnowHint => '雪、花瓣或彩紙帶著縱深感飄落：越近的越大、落得越快。彩紙的顏色會自動決定。';

  @override
  String get timelineEffectTwinkleLabel => '閃爍';

  @override
  String get timelineEffectSparkleHint => '光點一邊緩緩上升一邊閃爍，可用於表現螢火蟲、魔法或光中飛舞的塵埃。';

  @override
  String get timelineEffectHazeFinenessLabel => '波紋細密度';

  @override
  String get timelineEffectHazeRangeLabel => '從下往上的高度';

  @override
  String get timelineEffectHeatHazeHint =>
      '畫面像隔著熱空氣看到的一樣搖曳。調低「從下往上的高度」，只有畫面下方會搖曳。也可用於表現水中的晃動。';

  @override
  String get timelineEffectTypeCustomScatter => '自訂散布';

  @override
  String get timelineEffectScatterHint =>
      '選擇喜歡的圖片，用喜歡的動作散布。未選擇圖片時散布星星。密度設為1時只有一個。';

  @override
  String get timelineEffectScatterDensity => '密度（數量）';

  @override
  String get timelineEffectScatterRandomness => '動作隨機度';

  @override
  String get timelineEffectScatterTwinkle => '明滅';

  @override
  String get timelineEffectScatterTwinkleSpeed => '明滅速度';

  @override
  String get timelineEffectScatterSway => '搖擺';

  @override
  String get timelineEffectScatterSizeVariation => '大小差異';

  @override
  String get timelineEffectScatterRotation => '旋轉';

  @override
  String get timelineEffectScatterRotationSpeed => '旋轉速度';

  @override
  String get timelineEffectScatterOpacity => '不透明度';

  @override
  String get timelineEffectScatterAreaWidth => '出現範圍寬度';

  @override
  String get timelineEffectScatterAreaHeight => '出現範圍高度';

  @override
  String get timelineEffectScatterAreaCenterX => '出現範圍中心（橫）';

  @override
  String get timelineEffectScatterAreaCenterY => '出現範圍中心（縱）';

  @override
  String get timelineEffectScatterLifetime => '壽命（影格，0為無限）';

  @override
  String get timelineEffectScatterGravity => '重力';

  @override
  String get timelineEffectScatterWind => '風';

  @override
  String get timelineEffectScatterHueShift => '顏色變化';

  @override
  String get timelineEffectScatterColorVariation => '顏色差異';

  @override
  String get timelineEffectScatterFlip => '混入左右翻轉';

  @override
  String get timelineEffectScatterBlendAdd => '像光一樣疊加';

  @override
  String get timelineEffectScatterChooseImage => '選擇圖片';

  @override
  String get timelineEffectScatterClearImage => '恢復星星';

  @override
  String get timelineEffectScatterReshuffle => '重新排列';

  @override
  String get timelineEffectScatterImportCard => '載入分享卡';

  @override
  String get timelineEffectScatterNoPreset => '沒有保存的設定';

  @override
  String get timelineEffectScatterMove => '移動';

  @override
  String get timelineEffectScatterSavePromptTitle => '要儲存這個自訂內容嗎？';

  @override
  String get timelineEffectScatterSavePromptHint => '取個名字後會加入演出濾鏡列表，下次可以直接選用。';

  @override
  String get timelineEffectScatterSaveAndApply => '儲存並套用';

  @override
  String get timelineColorLabel => '顏色';

  @override
  String get timelineColorBlack => '黑';

  @override
  String get timelineColorWhite => '白';

  @override
  String get timelineColorCustom => '自訂';

  @override
  String get timelineFadeColorDialogTitle => '淡入淡出顏色';

  @override
  String get timelineAddFilterDialogTitle => '新增濾鏡';

  @override
  String get timelineClipVolumeLabel => '音量';

  @override
  String get timelineClipFadeInLabel => '淡入';

  @override
  String get timelineClipFadeOutLabel => '淡出';

  @override
  String get timelineClipUseStartLabel => '使用起始影格';

  @override
  String get timelineClipUseEndLabel => '使用結束影格';

  @override
  String get timelineClipSpeedLabel => '速度';

  @override
  String get timelineClipSpeedInvalid => '請輸入 0.01 到 100 之間的數';

  @override
  String get timelineClipSpeedOverlap => '未變更：使用此速度會與同一列的其他片段重疊。';

  @override
  String get timelineClipSpeedPastSceneEnd => '未變更：使用此速度會超出場景的結尾。請先延長場景。';

  @override
  String get timelineClipSpeedKeyframeClash => '無法使用此速度：兩個關鍵影格會落在同一影格上。';

  @override
  String timelineClipSpeedEndPreview(int before, int after) {
    return '結束影格：F$before → F$after';
  }

  @override
  String get timelineClipSpeedSoundNote =>
      '速度越快，聲音越不清楚（預覽和匯出的聲音相同）。如果不需要聲音，可以靜音。';

  @override
  String get timelineClipSpeedMute => '靜音';

  @override
  String get timelinePlaybackSkipNotice => '播放跟不上，正在跳過部分影格（匯出時包含所有影格）。';

  @override
  String timelinePreviewOutputFps(int output, int work) {
    return '正在以匯出的 $output fps 播放（作品為 $work fps）';
  }

  @override
  String timelinePreviewWorkFps(int fps) {
    return '恢復為作品的 $fps fps';
  }

  @override
  String get timelineCameraFrameAlreadyHasKeyframe => '此影格已有相機關鍵影格。';

  @override
  String timelineCameraKfTitle(int n) {
    return '相機關鍵影格：F$n';
  }

  @override
  String get timelineCameraMoveXLabel => 'X 移動';

  @override
  String get timelineCameraMoveYLabel => 'Y 移動';

  @override
  String get timelineCameraZoomLabel => '縮放';

  @override
  String get timelineCameraRotationLabel => '旋轉';

  @override
  String get layerPanelKeyframeLabel => '動畫（關鍵影格）';

  @override
  String layerKeyframeSheetTitle(String name) {
    return '$name 的關鍵影格';
  }

  @override
  String get layerKeyframeSheetDesc =>
      '依影格設定此圖層的位置、縮放、旋轉，關鍵影格之間會自動內插。圖層本身的畫面內容不會改變。';

  @override
  String layerKeyframeAddAtCurrentFrame(int n) {
    return '在目前影格（F$n）加入';
  }

  @override
  String layerKeyframeOverwriteConfirmBody(int n) {
    return 'F$n已有關鍵影格。覆寫後，位置、縮放、旋轉和緩動將取代為新內容。';
  }

  @override
  String get layerKeyframeOverwriteAction => '覆寫';

  @override
  String layerKeyframeDeleteConfirmBody(int n) {
    return '要刪除F$n的關鍵影格嗎？可以透過下方的「復原」恢復。';
  }

  @override
  String layerKeyframeDeletedNotice(int n) {
    return '已刪除F$n的關鍵影格';
  }

  @override
  String get layerKeyframeEmpty => '還沒有關鍵影格，請用上方按鈕加入。';

  @override
  String get layerKeyframeScaleShort => '縮放';

  @override
  String get layerKeyframeRotationShort => '旋轉';

  @override
  String layerKeyframeEditTitle(int n) {
    return '關鍵影格：F$n';
  }

  @override
  String get layerKeyframeFrameLabel => '影格';

  @override
  String get layerKeyframeScaleLabel => '縮放';

  @override
  String get layerKeyframeRotationLabel => '旋轉';

  @override
  String get layerKeyframeOpacityLabel => '不透明度';

  @override
  String get layerKeyframeScaleXLabel => '橫向縮放';

  @override
  String get layerKeyframeScaleYLabel => '縱向縮放';

  @override
  String get layerKeyframeAnchorXLabel => '錨點 X';

  @override
  String get layerKeyframeAnchorYLabel => '錨點 Y';

  @override
  String get layerKeyframePositionXLabel => '位置 X';

  @override
  String get layerKeyframePositionYLabel => '位置 Y';

  @override
  String get layerKeyframeRotationXLabel => '旋轉 X';

  @override
  String get layerKeyframeRotationYLabel => '旋轉 Y';

  @override
  String get layerKeyframeSkewXLabel => '傾斜 X';

  @override
  String get layerKeyframeSkewYLabel => '傾斜 Y';

  @override
  String layerTransformWholeHint(String menu) {
    return '整個圖層使用相同的大小和角度。要讓它動起來，請在時間軸模式的「$menu」中設定。';
  }

  @override
  String get layerKeyframeEasingLabel => '過渡到下一關鍵影格的方式';

  @override
  String get layerKeyframeEasingLinear => '等速';

  @override
  String get layerKeyframeEasingEaseIn => '緩入（開始慢）';

  @override
  String get layerKeyframeEasingEaseOut => '緩出（結束慢）';

  @override
  String get layerKeyframeEasingEaseInOut => '緩入緩出';

  @override
  String get layerKeyframeEasingBounceOut => '彈跳';

  @override
  String get layerKeyframeEasingHold => '保持';

  @override
  String get layerKeyframeEasingEaseOutBack => '超出後返回';

  @override
  String get layerKeyframeEasingEaseInBack => '先退後進';

  @override
  String get keyframeGraphEditor => '圖表';

  @override
  String get keyframeMotionPath => '運動路徑';

  @override
  String get keyframeCopyKeys => '複製';

  @override
  String get keyframePasteKeys => '貼上';

  @override
  String get keyframeReverseKeys => '反轉';

  @override
  String get keyframeLoopKeys => '循環';

  @override
  String get keyframePingPong => '往返';

  @override
  String get keyframeValueGraph => '數值';

  @override
  String get keyframeSpeedGraph => '速度';

  @override
  String get keyframeGraphHint => '拖動點改數值，拖動手柄改曲線';

  @override
  String get layerPanelMenuNullLayer => '空物件圖層（僅控制）';

  @override
  String layerPanelDefaultNullName(int n) {
    return '空物件$n';
  }

  @override
  String get keyframePropertiesLabel => '此關鍵影格控制的內容';

  @override
  String get keyframePropertyPosition => '位置';

  @override
  String get keyframePropertyAnchor => '中心';

  @override
  String get keyframePropertySkew => '傾斜';

  @override
  String get filterKeyframeLabel => '數值關鍵影格';

  @override
  String filterKeyframeAddAtFrame(int n) {
    return '在目前影格（F$n）記錄數值';
  }

  @override
  String get filterKeyframeHint => '記錄之間的數值會自動連接。在已記錄的影格上調整滑桿會更新該記錄。';

  @override
  String get keyframePathHint => '拖動點移動位置';

  @override
  String get layerParentLabel => '父圖層';

  @override
  String get layerParentNone => '無';

  @override
  String get boneSheetTitle => '骨骼';

  @override
  String get boneAddJoint => '新增關節';

  @override
  String get boneDeleteJoint => '刪除關節';

  @override
  String get boneAssignLayer => '要移動的圖層';

  @override
  String get boneNoLayer => '無（控制用）';

  @override
  String get bonePoseKey => '在此影格新增姿勢關鍵影格';

  @override
  String get boneAngleLabel => '關節角度';

  @override
  String get boneIkLabel => 'IK（拖動末端）';

  @override
  String get boneMeshLabel => '網格變形';

  @override
  String get boneStiffnessLabel => '硬度';

  @override
  String get boneHint => '拖動關節放置。新關節成為所選關節的子級';

  @override
  String get boneLengthLabel => '長度';

  @override
  String get layerPanelGroupTooltip => '群組化';

  @override
  String get layerPanelShowSelectedTooltip => '顯示所有選取的圖層';

  @override
  String get layerPanelHideSelectedTooltip => '隱藏所有選取的圖層';

  @override
  String get layerPanelGroupDefaultName => '新增群組';

  @override
  String layerPanelGroupMembershipLabel(String name) {
    return '群組：$name';
  }

  @override
  String get layerPanelGroupLeaveAction => '解除';

  @override
  String frameStripHoldDialogTitle(int n) {
    return 'F$n 保持格數';
  }

  @override
  String get frameStripHoldMenuItem => '保持格數';

  @override
  String get frameStripHoldShiftTitle => '後移後面的影格';

  @override
  String get frameStripHoldShiftSubtitle => '增加時將後面的影格往後移，減少時往前移。作品的長度會改變。';

  @override
  String get frameStripHoldOverwriteTitle => '覆寫後面的影格';

  @override
  String get frameStripHoldOverwriteSubtitle =>
      '增加時以這張圖取代後面的影格。作品的長度不變。減少的部分會變成空白影格。';

  @override
  String frameStripHeldCellLabel(int n) {
    return '保持F$n畫面的格';
  }

  @override
  String get frameStripTimelineModeLabel => '時間軸';

  @override
  String get frameStripBulkAddTitle => '批次新增影格';

  @override
  String get frameStripBulkAddHint => '長按可批次新增';

  @override
  String get frameStripBulkAddUnit => '張';

  @override
  String get progressDialogAdLoading => '廣告載入中…';

  @override
  String get adMockPlaceholderLabel => '廣告橫幅（用於版位試驗的模型）';

  @override
  String get adMediumRectangleMockPlaceholderLabel => '中型矩形廣告（300×250 版位測試模型）';

  @override
  String get houseAdPremiumTitle => 'NIARIM高級版';

  @override
  String get houseAdPremiumSubtitle => '每月¥550起';

  @override
  String get houseAdPremiumCta => '查看特典';

  @override
  String get houseAdPremiumFeatures =>
      '無廣告 · 片尾標誌開關 · 色調曲線 · 最長2小時 · 浮水印 · 自動操作';

  @override
  String get houseAdYoutubeTitle => 'MIRANIMA官方YouTube';

  @override
  String get houseAdYoutubeSubtitle => '@MIRANIMA_App｜作例與官方PV';

  @override
  String get houseAdYoutubeCta => '觀看影片';

  @override
  String get houseAdXTitle => 'MIRANIMA官方X';

  @override
  String get houseAdXSubtitle => '最新資訊與通知';

  @override
  String get houseAdXCta => '查看最新資訊';

  @override
  String get houseAdTiktokTitle => 'MIRANIMA官方TikTok';

  @override
  String get houseAdTiktokSubtitle => '短作例影片';

  @override
  String get houseAdTiktokCta => '查看作品';

  @override
  String get houseAdInstagramTitle => 'MIRANIMA官方Instagram';

  @override
  String get houseAdInstagramSubtitle => '作品與製作過程';

  @override
  String get houseAdInstagramCta => '查看作品';

  @override
  String get houseAdNiarimHpTitle => 'NIARIM官方網站';

  @override
  String get houseAdNiarimHpSubtitle => 'niarim.miranima-studio.com｜功能介紹';

  @override
  String get houseAdHpCta => '前往官方網站';

  @override
  String get houseAdMiranimaHpTitle => 'MIRANIMA官方網站';

  @override
  String get houseAdMiranimaHpSubtitle => 'miranima-studio.com｜關於開發方';

  @override
  String get progressDialogTipLabel => '提示';

  @override
  String get progressDialogPreviousTip => '上一則提示';

  @override
  String get progressDialogNextTip => '下一則提示';

  @override
  String get legalLastUpdated => '最後更新日期：2026年12月17日';

  @override
  String get legalConsentTitle => '使用條款及隱私權政策';

  @override
  String get legalConsentBody =>
      '於購買Premium、使用Google帳戶登入或在作品廣場發布作品之前，請同意使用條款及隱私權政策。所同意之版本及日期時間將記錄於此裝置。';

  @override
  String get legalConsentReadTerms => '閱讀使用條款';

  @override
  String get legalConsentReadPrivacy => '閱讀隱私權政策';

  @override
  String get legalConsentAgree => '同意並繼續';

  @override
  String get premiumAutoRenewNote =>
      '月繳方案及年繳方案在取消之前會自動續訂。可隨時於Google Play之「付款和訂閱」中取消。';

  @override
  String get licenseTermsArt1Title => '第1條（適用範圍）';

  @override
  String get licenseTermsArt1Body =>
      '本使用條款（以下稱「本條款」）規定了本應用程式「NIARIM」（以下稱「本應用程式」）的使用條件。使用者應於同意本條款後方可使用本應用程式。使用本應用程式即視為已同意本條款。此外，於購買Premium功能、使用Google帳戶登入及在作品廣場發布作品之前，本應用程式會確認使用者同意本條款及隱私權政策，並於裝置上記錄所同意之版本及日期時間。';

  @override
  String get licenseTermsArt2Title => '第2條（使用資格、適用環境）';

  @override
  String get licenseTermsArt2Body =>
      '1. 關於支援的作業系統版本及建議操作環境的詳細資訊，請依各發布商店及本應用程式內之顯示內容為準。\n2. 本應用程式力求於各種效能之裝置皆能順暢使用，惟依裝置效能、作業系統版本、可用儲存空間、設定等使用環境之不同，部分功能可能受限或無法正常運作。\n3. 未成年人於使用登入、投稿、使用付費功能等涉及提供個人資訊之功能時，應事先取得法定代理人之同意。\n4. 本應用程式提供Android版（Google Play）和Windows版（Microsoft Store）。是否顯示廣告、推播通知以及購買與取消的方法等可用功能及處理方式可能因平台而異，詳情見本條款和隱私權政策之各條規定。';

  @override
  String get licenseTermsArt3Title => '第3條（禁止事項）';

  @override
  String get licenseTermsArt3Body =>
      '使用者於使用本應用程式時，不得為下列行為：\n• 違反法令或公序良俗之行為\n• 侵害本應用程式、開發者或第三方之著作權、商標權等智慧財產權、肖像權、隱私權或其他權利或利益之行為\n• 以反編譯、反組譯、逆向工程或其他解析為目的之行為（法令允許之情形除外）\n• 對本應用程式進行未經授權之改造、重製或再散布\n• 對本應用程式或其提供基礎設施進行未經授權之存取、施加過度負荷等妨礙其正常提供之行為\n• 其他開發者基於合理理由判斷為不當之行為\n\n於向作品廣場投稿、新增標籤、檢舉或以其他方式使用社群功能時，使用者不得發布下列內容或為下列行為：\n• 構成兒童性剝削或性虐待之內容，或以性方式描繪、引誘兒童之內容、引誘未成年人進行性接觸、見面或提供個人資訊，以及將兒童描繪為性對象之生成式AI內容\n• 露骨之性內容\n• 構成歧視、仇恨、威脅、騷擾、霸凌或誹謗之內容或行為\n• 侵害他人隱私之內容或行為，例如未經本人同意公開其地址、聯絡方式、識別碼或其他個人資訊\n• 過度暴力之內容\n• 鼓勵或引誘自傷、自殺、危險行為或其他違法、有害行為之內容或行為\n• 構成垃圾訊息、詐騙、冒充他人，或與作品內容無關之宣傳、招攬之內容或行為\n對於符合或可能符合上述情形之投稿、標籤等，開發者得依第12條第5款採取隱藏、刪除、停止發布等必要措施。';

  @override
  String get licenseTermsArt4Title => '第4條（創作內容之權利）';

  @override
  String get licenseTermsArt4Body =>
      '1. 使用者利用本應用程式製作之插畫、動畫等內容（包括專案資料、匯出之圖片、影片等，以下稱「創作內容」）所涉及之著作權及其他權利，於法令允許之範圍內，歸屬於就該內容享有權利之使用者或第三方。\n2. 本應用程式未提供將創作內容傳送、蒐集或同步至開發者伺服器之功能。專案資料原則上僅保存於使用者裝置內。（即使向作品廣場投稿，影片檔案本身亦是透過使用者自己的Google帳號傳送至YouTube，不會傳送至開發者之伺服器。開發者伺服器所管理者，是用以識別及顯示已發布作品之資訊（YouTube 影片 ID、標題、統計資訊、檢舉資訊等）以及 NIARIM User ID。詳情請參見第12條。）\n3. 無論使用免費版或Premium版製作，開發者均不會以本應用程式之使用費用或版本為由限制創作內容之商業使用（免費版與Premium版之差異僅限於片尾標記顯示、匯出時長上限等功能面向）。\n4. 縱有前項規定，使用者新增至本應用程式中之字型、圖片、素材等由第三方享有權利之內容，仍應遵守第5條所定各自之使用條件。';

  @override
  String get licenseTermsArt5Title => '第5條（內建字型、新增素材相關規定）';

  @override
  String get licenseTermsArt5Body =>
      '1. 本應用程式內建之字型及其他素材，均依照本畫面「關於使用的字型」所載各授權條款使用。\n2. 關於使用者自行新增登錄或載入本應用程式之字型、圖片、網點、印章等素材之權利關係，應由使用者自行負責，於取得必要權利或授權之前提下合法使用。\n3. 因使用者利用第三方素材而與第三方發生紛爭者，損害賠償依第10條處理。';

  @override
  String get licenseTermsArt6Title => '第6條（Premium功能、付費）';

  @override
  String get licenseTermsArt6Body =>
      '1. 本應用程式除可免費使用之功能外，另提供透過應用程式內購買（月繳方案、年繳方案及其他Premium方案）方可使用之Premium功能。\n2. Premium功能之價格、提供內容、購買方式及其他條件，以購買當下本應用程式內或發布商店之顯示內容為準。（例：月費550日圓（含稅）、年費5,500日圓（含稅）。以購買確認畫面之顯示為準。）\n3. 月繳方案及年繳方案為訂閱。除非使用者取消，訂閱將於每一期間結束時以相同期間自動續訂，並透過發布商店收取續訂當時之價格。\n4. 訂閱應於購買之平台上取消。於Google Play購買者，可隨時於Google Play應用程式之「付款和訂閱」中之「訂閱」取消。於Microsoft Store購買者，可隨時透過Microsoft帳戶之「服務和訂閱」（https://account.microsoft.com/services）取消。無論何種情況，取消後將不再續訂，使用者得繼續使用Premium功能至已付費期間結束為止。刪除（解除安裝）本應用程式並不會取消訂閱。解約期限為下次續訂日期時間之前。購買完成後立即生效。Premium功能與同一NIARIM帳號綁定，而非與購買平台綁定，可於Android版和Windows版中共通使用。購買、取消、退款或到期之反映，視平台和確認時機，可能需要最長7天。\n5. 購買後之取消、退款及其他與付款相關之事項，適用購買平台（於Google Play購買者適用Google Play，於Microsoft Store購買者適用Microsoft Store）之規定及法令。確認退款或到期後，Premium功能將於下次確認時停止，於其他平台上可能保留至反映為止，最長7天。\n6. 開發者得基於法令修訂、技術上之必要性、本應用程式之改善等合理事由變更Premium功能之內容。進行重大變更時，將於合理可行範圍內，透過本應用程式內或其他適當方式事先告知。\n7. 歐泊係透過登入獎勵、任務、觀看指定廣告及開發者規定之其他方法免費發放之權益兌換點數。歐泊不可購買，不屬於貨幣、金錢債權或預付式支付手段，不能兌換現金、退款或與現金等交換。即使顯示參考匯率，亦不保證其現金價值。\n8. 歐泊僅得於獲發帳號中使用，不得轉讓、出借、買賣或設定擔保。於刪除帳號、解除關聯、終止服務，或不正當取得、誤發之情形，歐泊可能失效、被取消或被扣減。\n9. 兌換所需之歐泊數量以及權益之內容與期限，以兌換畫面之顯示為準。兌換完成後，除法令要求或因可歸責於開發者之事由外，不予取消或返還。\n10. 變更發放條件或兌換條件時，開發者將事先公告，並明示已持有歐泊之處理方式。\n有關日本特定商業交易法之標示，請參閱官方網站之「特定商業交易法相關標示」頁面。';

  @override
  String get licenseTermsArt7Title => '第7條（廣告顯示）';

  @override
  String get licenseTermsArt7Body =>
      '1. 免費版中，於顯示廣告之環境（如Android版）下，可能透過第三方廣告投放服務顯示廣告。Windows版目前不顯示廣告。\n2. 廣告投放業者對資訊之取得、使用及其他處理，適用各廣告投放業者各自之隱私權政策。\n3. 將來如於Windows版等目前不顯示廣告之環境中加入廣告，將於加入之前更新隱私權政策等文件，並透過本應用程式內或其他適當方式告知。';

  @override
  String get licenseTermsArt8Title => '第8條（資訊之處理）';

  @override
  String get licenseTermsArt8Body =>
      '1. 本應用程式未提供將使用者製作之插畫、動畫等內容及專案資料傳送或蒐集至開發者伺服器之功能。此等資料原則上僅保存於使用者裝置內；由於開發者本身不具備保存此類內容之功能，因此開發者端不存在所謂之保存期間概念。\n2. 本應用程式內建之第三方服務（廣告投放、應用程式內購買等）所取得之資訊及其他使用者資訊之處理，依另行訂定之《隱私權政策》辦理。\n3. 解除安裝本應用程式後，保存於裝置內之資料（專案、設定、已新增字型等）將被刪除。';

  @override
  String get licenseTermsArt9Title => '第9條（提供之中止、變更、終止）';

  @override
  String get licenseTermsArt9Body =>
      '1. 開發者於對本應用程式進行維護、更新、修正時，或提供基礎設施發生故障時，或有其他不得已之情形時，得暫時中止本應用程式全部或部分之提供。\n2. 開發者得視需要變更本應用程式之內容，或終止本應用程式之提供。\n3. 前二項情形，除緊急情況外，開發者將盡可能於本應用程式內或以其他適當方式事先公告。\n4. 因本條所定變更、中止、終止而致使用者受有損害者，其賠償依第10條處理。';

  @override
  String get licenseTermsArt10Title => '第10條（免責事項）';

  @override
  String get licenseTermsArt10Body =>
      '1. 開發者不保證本應用程式無事實上或法律上之瑕疵（包括安全性、可靠性、正確性、完整性、對特定目的之適用性、無錯誤或故障等）。\n2. 使用者應自負其責使用本應用程式。因裝置故障、誤操作、作業系統更新等因素，資料可能遺失，故建議使用者利用匯出、分享等功能，就製作中之資料定期進行備份。\n3. 因開發者之故意或重大過失致使用者受有損害者，開發者應賠償該損害。\n4. 因開發者之輕過失（指重大過失以外之過失）致使用者受有損害者，開發者僅賠償使用者實際所受之直接且通常之損害。';

  @override
  String get licenseTermsArt11Title => '第11條（本條款之變更）';

  @override
  String get licenseTermsArt11Body =>
      '1. 因法令修正、本應用程式內容變更或其他開發者認有必要之情形，開發者得變更本條款。\n2. 變更本條款時，開發者將事先透過本應用程式內或其他適當方式，公告變更內容及生效日期。\n3. 變更後之本條款，於法令允許之範圍內，自前項所定生效日期起適用。\n4. 本條款之變更，僅於變更符合使用者一般利益，或不違背契約目的且依變更之必要性、變更後內容之相當性及其他與變更相關之情況判斷為合理時進行（日本民法第548條之4）。\n5. 變更內容及生效日期將於生效日期之前透過本應用程式內或其他適當方式告知。於已付費之Premium期間內對使用者不利之變更，將自該期間結束後適用，或提供解約機會。';

  @override
  String get licenseTermsArt12Title => '第12條（作品廣場：社群發布功能）';

  @override
  String get licenseTermsArt12Body =>
      '1. 本應用程式以選用功能之形式提供以下功能：使用者可透過自己的Google帳號，將自己製作之動畫作品發布至YouTube，並於「作品廣場」上公開、瀏覽（以下稱「本社群功能」）。縱使不使用本社群功能，使用者仍可瀏覽及製作作品。\n2. 已發布之影片檔案本身保存於YouTube上，不會保存於開發者之伺服器上。另一方面，用於識別、顯示已發布作品所需之資訊（YouTube影片ID、標題、統計資訊、檢舉資訊等），以及使用者利用發布、檢舉、封鎖功能時核發之NIARIM User ID（與Google帳號不同、由本應用程式內部核發之識別碼），由開發者之伺服器管理。\n3. 本社群功能中之作品發布、檢舉以及封鎖其他使用者，均須透過Google帳號登入。\n4. 可發布之作品數量設有每日上限（免費會員與Premium會員之上限不同）。該上限可能因營運原因而變更。\n5. 若使用者認為其他使用者發布之作品違反法令或公序良俗，或可能符合第3條各款所述情形，得透過本應用程式內之檢舉功能向開發者檢舉。開發者於確認檢舉內容後，得基於合理理由，對相關作品採取自列表中隱藏等必要措施。禁止進行虛偽檢舉或濫用檢舉功能。收到多次檢舉之作品或可能涉及重大違規之作品，得於確認完成前暫時隱藏。對於反覆發布違反本條款內容之使用者，開發者得停止其於作品廣場之發布。對上述措施之異議，得透過聯絡表單或電子郵件（support@miranima-studio.com）提出。\n6. 縱使使用者將發布內容設為非公開，或解除本應用程式與Google帳號之連結，該發布內容所對應之YouTube影片亦不會被刪除。YouTube上影片之刪除等操作，由使用者於YouTube上自行進行。此外，若影片於YouTube端被設為非公開或遭刪除，該作品亦將不再於作品廣場上顯示。\n7. 使用本社群功能時，除本條款外，亦應遵守YouTube之服務條款及社群規範。\n8. 使用者得追蹤其他使用者，並得收藏或推薦其他使用者之作品。僅本人可查看追蹤的使用者清單、粉絲清單與已收藏的作品清單。其他使用者僅能看到追蹤數與粉絲數。追蹤、收藏或推薦時，系統不會向對方傳送有關該操作的個別通知。\n9. 作品上之標籤亦得由發布者以外之使用者新增或刪除。發布者得鎖定自身作品之標籤，以禁止其他使用者編輯。使用者不得新增誹謗他人之標籤、與作品內容無關之標籤或其他不當標籤。開發者得刪除不當標籤。\n10. 開發者於本應用程式之通知清單中，顯示與使用者本人作品之投稿、公開及任務達成等相關之通知。於支援推播通知之環境（如Android版）中，若裝置已允許通知，本應用程式可能傳送推播通知，使用者得於本應用程式或裝置之設定中關閉。Windows版不傳送推播通知。\n11. 使用者不得將本社群功能用於騷擾其他使用者、宣傳、招攬或其他偏離其本來目的（作品之公開與瀏覽）之目的。隱藏（靜音）僅影響使用者本人之顯示。封鎖後，雙方於登入作品廣場期間均不會看到對方之投稿。上述兩項操作均不會通知對方。\n12. 投稿內容之權利歸投稿者或正當權利人所有，不發生轉讓。投稿即視為投稿者授權開發者於作品廣場營運所需之範圍內（顯示、搜尋、排行、推薦、產生縮圖、快取、檢舉處理、內容審核、法令應對，以及為適應顯示形式而調整尺寸等技術性修改）免費、非獨占地使用。以宣傳為目的之使用，原則上應事先取得同意。投稿者亦授權其他使用者瀏覽、收藏、推薦及建立分享連結，但不包括重製、再投稿或販售。投稿者聲明並保證其擁有投稿所需之權利與授權。投稿設為非公開或停止刊載時，授權向將來終止（為法令、檢舉或故障應對而保留者除外）。\n13. 將生成式AI產生之影像、圖片、聲音、音樂、素材等用作主要表現要素時，必須按規定之方法申報，不得虛假申報。對於申報錯誤，開發者得採取更正、追加標示、排除排行、隱藏等措施；對於故意或反覆違反，得採取停止投稿等措施。申報以投稿者本人之申報為準，禁止無依據地斷定他人作品為生成式AI作品之標籤等。模仿他人之聲音、面孔等，使人誤認為本人或官方之投稿亦予禁止。\n14. 禁止冒充（冒充他人、官方或開發者之代理人）、使用他人帳號、轉讓或出借帳號、透過機器人、多帳號、購買等不正當操縱排行、推薦或統計，以及未經許可大量取得作品廣場資料。\n15. 權利侵害等申訴得透過聯絡表單或support@miranima-studio.com受理。開發者可能要求提供對象作品、權利內容、侵害位置、申訴人聯絡方式等。經確認後，開發者將採取隱藏、刪除標籤、停止投稿等措施，並努力原則上於7日內向申訴人通知結果或不採取措施之理由。投稿者得對措施提出異議。此類措施僅涉及作品廣場上之顯示等，並非刪除YouTube本體上之影片。禁止以虛假申訴濫用本程序。\n16. 除依法院命令、法令、公共機構之合法要求或經本人同意外，開發者不揭露傳送者資訊。依資訊流通平台應對法等提出之揭露請求，將依循法令程序並徵詢投稿者意見後判斷。開發者未持有之資訊無法揭露。';

  @override
  String get licenseTermsArt13Title => '第13條（準據法、管轄法院）';

  @override
  String get licenseTermsArt13Body =>
      '1. 本條款之解釋以日本法為準據法。\n2. 因本應用程式發生紛爭時，以管轄開發者所在地之法院或管轄使用者住所地之法院（依訴訟標的額為地方法院或簡易法院）為第一審管轄法院。';

  @override
  String get privacyPolicyArt1Title => '第1條（本政策之定位）';

  @override
  String get privacyPolicyArt1Body =>
      '本隱私權政策（以下稱「本政策」）規定本應用程式「NIARIM」（以下稱「本應用程式」）就資訊之處理方式。本政策所稱「開發者」，係指本應用程式之提供者。開發者為 Mizuki Nakura。如透過第9條所述窗口提出請求，開發者將及時告知其地址。關於本應用程式使用條件之整體內容，請另行參閱「使用條款、授權」畫面。';

  @override
  String get privacyPolicyArt2Title => '第2條（本應用程式不蒐集之資料）';

  @override
  String get privacyPolicyArt2Body =>
      '本應用程式未提供將使用者製作之插畫、動畫等內容（包括專案資料、匯出之圖片、影片等，以下同）傳送、蒐集或保存至開發者伺服器之功能。此等資料原則上僅保存於使用者裝置內（本應用程式未搭載雲端同步功能）。由於開發者本身不具備保存此類內容之功能，因此開發者端不存在所謂之保存期間概念。裝置內保存之資料，可隨時透過本應用程式之刪除功能予以刪除；解除安裝本應用程式後，保存於裝置內之專案、設定、已新增字型等資料亦將一併刪除（即使向作品廣場投稿，影片檔案本身亦是透過使用者自己的Google帳號傳送至YouTube，不會傳送至開發者之伺服器。開發者伺服器所管理者，是用以識別及顯示已發布作品之資訊（YouTube 影片 ID、標題、統計資訊、發布時間、標籤等）以及 NIARIM User ID。詳情請參見第7條及使用條款第12條。）';

  @override
  String get privacyPolicyArt2AiTrainingClause =>
      '開發者不會將使用者創作或發布的內容、專案資料及其他創作資料，用作生成式 AI 模型或其他機器學習模型的訓練資料。';

  @override
  String get privacyPolicyArt3Title => '第3條（第三方服務所取得之資訊）';

  @override
  String get privacyPolicyArt3Body =>
      '本應用程式內建下列第三方服務，各服務提供者可能於提供各自服務所需之範圍內取得資訊。本應用程式之開發者並未實作獨立取得或保存此等資訊之功能（各服務所取得資訊之管理，依各該服務提供者之隱私權政策辦理）。惟為確認Premium購買而保存於開發者伺服器上之資訊，見第7條。\n\n【廣告投放（Google AdMob）】\n本項僅適用於顯示廣告之Android版等。Windows版不顯示廣告，亦不取得廣告識別碼（包括Microsoft Advertising ID）。\n免費版透過Google AdMob投放廣告。基於廣告投放、成效衡量、防止不當行為等目的，Google或其關係企業可能取得並使用廣告識別碼（Advertising ID）等裝置資訊。關於取得及使用之詳情，請參閱Google隱私權政策（https://policies.google.com/privacy）。使用者可透過裝置設定（如Android設定應用程式之「隱私權」等）重設廣告識別碼或停用個人化廣告。若您位於歐洲經濟區（EEA）、英國或瑞士，可於啟動時顯示之同意表單中選擇廣告個人化相關之同意設定，亦可隨時透過本畫面下方之「變更廣告同意設定」按鈕進行修改。\n\nGoogle Mobile Ads SDK 可能會自動收集並分享您的 IP 位址（可能用於估算大約位置）、應用程式互動資訊（例如應用程式啟動、點擊及影片觀看）、運作資訊（例如當機記錄、應用程式啟動時間、無回應比率及耗電量），以及裝置或帳戶識別碼（例如 Advertising ID 和 App Set ID；適用時亦包括與裝置上帳戶相關的其他識別碼）。這些收集及分享用於廣告投放、成效衡量、分析及防止不當廣告行為。這些資訊在傳輸過程中會透過 TLS 加密。廣告個人化設定依照您在上述同意表單中的選擇。\n\n【應用程式內購買（Google Play Billing）】\n本項適用於在Android版等透過Google Play購買Premium功能之情形。\nPremium功能之購買透過Google Play之付款系統進行。開發者不會直接取得或保存信用卡卡號等付款資訊。付款相關資訊之處理依Google Play之規定辦理。\n\n【應用程式內購買（Microsoft Store）】\n於Windows版購買Premium功能時，透過Microsoft Store之付款系統進行，購買與計費相關資訊由Microsoft處理。開發者不會直接取得或持有信用卡號等付款資訊。為確認購買，開發者之伺服器會向Microsoft之服務查詢購買狀態。開發者不保存Microsoft核發之Store ID key本身，僅保存購買項目識別碼之SHA-256雜湊值、商品ID、到期日、驗證與確認之時間，以及該購買所綁定之NIARIM帳號紀錄（第7條）。這些資訊用於確認Premium功能、防止不當使用，以及使Premium可於Android版和Windows版共通使用。Microsoft對資訊之處理，適用Microsoft隱私權聲明（https://privacy.microsoft.com/privacystatement）。\n\n【使用Google帳戶登入（Google Sign-In）】\n僅於使用作品廣場、歐泊或Premium購買確認時，才會使用Google帳戶登入。登入時，Google會向本應用程式提供包含帳戶識別碼、電子郵件地址、顯示名稱等之身分確認資訊。開發者之伺服器僅將此等資訊用於確認身分及核發與核對NIARIM User ID（第7條），不會於伺服器保存顯示名稱。電子郵件地址僅用於透過應用程式內通知及電子郵件向您發送營運相關通知（例如檢舉的確認結果，包括作品被隱藏或發佈被暫停），並會隨帳戶刪除一併刪除。為保持登入狀態，本應用程式會將您上次登入帳戶之識別碼、電子郵件地址及顯示名稱，以及開發者伺服器核發之工作階段權杖，保存於您裝置之安全儲存區域，並於應用程式啟動時恢復登入狀態。登出時，本應用程式會刪除裝置上保存之此等資訊，並使伺服器上之工作階段失效（參見第7條）。\n\n【YouTube（YouTube API服務）】\n作品廣場使用YouTube API服務。發布作品時，本應用程式會使用使用者於Google帳戶所授予之權限，將影片上傳至使用者自己的YouTube頻道，並取得頻道名稱及圖示。發布後於「作品管理」中變更影片設定（標題、說明、公開範圍、公開時間、內容聲明及縮圖）時，本應用程式會使用使用者所授予之權限，讀取並變更該影片之設定。變更後，為反映至作品廣場，開發者之伺服器會使用該授權讀取一次影片之公開狀態（不會保存授權資訊）。所發布之影片依YouTube服務條款（https://www.youtube.com/t/terms）及Google隱私權政策（https://policies.google.com/privacy）處理。使用者得隨時於Google安全性設定頁面（https://security.google.com/settings/security/permissions）撤銷對本應用程式之授權。\n\n【推播通知（Firebase Cloud Messaging）】\n本項僅適用於Android版。Windows版不初始化Firebase Cloud Messaging，亦不核發或登記推播通知識別碼（如通知權杖）。通知可於應用程式內之通知清單中查看。\nFirebase Cloud Messaging（FCM）與 Firebase Installations SDK 可能會在通知設定之外，為提供、維護及改善 Firebase 服務而自動蒐集應用程式版本、為每次應用程式安裝產生 Firebase Installation ID（FID），並傳送 Firebase 使用者代理程式。Firebase 使用者代理程式可能包含作業系統版本、裝置名稱、型號、品牌及外型規格、應用程式安裝來源，以及應用程式所使用的 Firebase SDK 名稱與版本。FID 用於識別一次應用程式安裝；它不會唯一識別某個人或某台實體裝置。Google 於內部使用 Firebase 使用者代理程式以提供、維護及改善 Firebase 服務，不會將其與使用者 ID 或裝置 ID 連結。Firebase 會透過 HTTPS 加密傳輸這些資訊。除此之外，只有在使用者使用 Google 帳戶登入並啟用作品廣場通知後，FCM 通知權杖才會產生並登記至開發者伺服器。已登入時關閉通知，應用程式會要求伺服器刪除權杖。登出時，應用程式會關閉 FCM 自動初始化並刪除裝置上的權杖。登出後仍留在伺服器上的權杖紀錄，會在 FCM 判定權杖無效的傳送操作時刪除，或於最後一次登記 180 天後自動失效。\n\n【開發者之伺服器（Amazon Web Services）】\n用於作品廣場、歐泊及Premium購買確認以及儲存詢問（第9條第4項）之開發者伺服器，運作於Amazon Web Services, Inc.所提供之雲端（日本東京區域）。\n\n【下載附加字型（GitHub）】\n僅當您在設定畫面的「字型管理」中選擇下載附加字型時，才會與字型檔案的散布方 GitHub（GitHub, Inc.）的伺服器進行通訊。該通訊僅在您選擇下載時發生，應用程式啟動時或正常使用過程中不會發生。傳送的僅為通訊所必需的資訊（IP 位址、所請求的字型檔案等），不會傳送作品資料或可識別您身分的資訊。所取得資訊的處理遵循 GitHub 的隱私權聲明（https://docs.github.com/site-policy/privacy-policies/github-privacy-statement）。\n\n【當機分析、使用狀況分析】\n本應用程式目前未內建以當機分析、使用狀況分析為目的之SDK。日後如導入此類服務，將更新本政策並於本應用程式內公告。\n\n\n檢舉內容及被檢舉作品之公開資訊（標題、說明、標籤、縮圖、投稿者名）可能為輔助確認而傳送至Meta Platforms, Inc.（美國）之Claude（不傳送可識別檢舉人之資訊）。開發者將對受託方進行必要且適當之監督。\n\n\n為傳送檢舉通知郵件、傳送諮詢及回覆諮詢，開發者使用Resend, Inc.（美國）之郵件傳送服務。開發者將對受託方進行必要且適當之監督。\n\n\n為配信官方網站及聯絡表單，開發者使用Cloudflare, Inc.（美國）之服務。開發者將對受託方進行必要且適當之監督。';

  @override
  String get privacyPolicyArt4Title => '第4條（關於Cookie等追蹤技術）';

  @override
  String get privacyPolicyArt4Body =>
      '本應用程式本身不使用Cookie，惟第3條所述廣告投放服務（Google AdMob）可能基於廣告投放、成效衡量之目的，使用與之類似之識別技術（如廣告識別碼等）。自裝置向外部傳送之資訊、其傳送目的地及使用目的，如第3條及第6條所示。廣告識別碼得於裝置設定中重置，亦得停用個人化廣告。廣告識別碼僅於顯示廣告之環境（如Android版）中使用，Windows版不使用。';

  @override
  String get privacyPolicyArt5Title => '第5條（關於兒童個人資料）';

  @override
  String get privacyPolicyArt5Body =>
      '本應用程式並非以未滿13歲（如使用者所居住國家或地區之法令訂有高於13歲之標準，則以該標準為準；例如於韓國為未滿14歲）之兒童為主要對象而刻意蒐集資訊。建議家長於子女使用本應用程式時，視需要透過裝置設定停用個人化廣告等。如發現已取得13歲以下（居住國家或地區之法令規定更高年齡者，為該年齡以下）兒童之個人資訊，開發者將迅速刪除。未成年人於使用登入、投稿、購買等涉及提供個人資訊之功能時，應取得法定代理人之同意。監護人得透過第9條之窗口請求揭露或刪除兒童之個人資訊。';

  @override
  String get privacyPolicyArt6Title => '第6條（關於資訊之跨境傳輸）';

  @override
  String get privacyPolicyArt6Body =>
      '本應用程式所使用之下列服務之提供者為日本境外之企業，資訊可能於日本境外之伺服器上處理。\n• Google LLC（美國）：Google AdMob、Google Play Billing、使用Google帳戶登入、YouTube、Firebase Cloud Messaging\n• Microsoft Corporation（美國等）：處理Microsoft Store之購買與計費，以及確認Premium購買狀態\n• Amazon Web Services, Inc.（美國）：營運開發者之伺服器（伺服器位於日本東京區域）\n• GitHub, Inc.（美國）：下載附加字型\n• Meta Platforms, Inc.（美國）：可能會將檢舉內容與被檢舉作品之公開資訊（標題、說明、標籤、縮圖、發布者名稱）傳送予 Muse 以協助審核（不會傳送可識別檢舉者之資訊）\n• Resend, Inc.（美國）：傳送檢舉通知郵件（檢舉內容與作品之公開資訊）以及傳送諮詢與對諮詢之回覆\n• Cloudflare, Inc.（美國）：發布官方網站與聯絡表單\n美國之個人資料保護制度，可於日本個人情報保護委員會所公布之「外國個人資料保護制度等調查」中查閱。各提供者依其各自之隱私權政策處理資訊。\n美國沒有綜合性之聯邦個人資訊保護法，而係由各領域法令及州法等規制。向外國之第三方提供個人資訊時，開發者將依日本個人資訊保護法第28條，提供必要資訊並取得本人同意，或持續確保整備符合該法標準之體制等相當措施，並應本人之要求提供有關該措施之資訊。';

  @override
  String get privacyPolicyArt7Title => '第7條（作品廣場、歐泊及Premium購買確認中之資訊處理）';

  @override
  String get privacyPolicyArt7Body =>
      '1. 僅當使用者出於自身意願使用Google帳戶登入，並使用「作品廣場」功能（使用條款第12條）、歐泊（登入獎勵、任務、兌換權益）或Premium購買確認時，本應用程式才會於開發者之伺服器上管理下列資訊。\n• 用以識別及顯示已發布作品之資訊（YouTube 影片 ID、標題、統計資訊、發布時間、標籤等）\n• 向已登入使用者核發之 NIARIM User ID（與 Google 帳戶分開、於本應用程式內部核發之識別碼）\n• 用以保持登入狀態之工作階段紀錄（工作階段權杖之 SHA-256 雜湊值、核發對象應用程式之種類（手機版/Windows版），以及核發時間、最後使用時間與到期時間。工作階段自核發或延長之日起365天後到期，並會隨您的使用而延長。工作階段權杖本身不會保存於伺服器。登出或刪除帳戶時，工作階段將被撤銷並刪除）\n• 已連結 YouTube 頻道之公開資訊（頻道名稱、頻道圖示之圖片 URL）。為顯示發布者名稱與圖示，將複製並保存於開發者之伺服器\n• 使用檢舉功能時之檢舉內容以及檢舉者之 NIARIM User ID\n• 對違反條款之發布所採取措施之紀錄（被隱藏之作品數、發布停止之狀態）\n• 所封鎖對象之 NIARIM User ID\n• 所追蹤對象之 NIARIM User ID，以及追蹤數與粉絲數\n• 已收藏作品之 ID 及收藏時間\n• 已推薦作品之 ID 及推薦時間\n• 作品上之標籤（參見第4項）\n• 啟用推播通知時之裝置權杖（用以確定通知送達對象之識別碼，僅用於傳送通知）\n• 用於確認Premium購買之資訊（所購商品之ID、確認結果及到期日、驗證與確認之時間。於Google Play購買者，為Google Play核發之購買權杖的SHA-256雜湊值；於Microsoft Store購買者，不保存Store ID key本身，而保存購買項目識別碼之SHA-256雜湊值及該購買所綁定之NIARIM帳號紀錄）\n• 歐泊餘額及增減紀錄、登入獎勵與任務之達成及領取紀錄、兌換權益之紀錄\n• 確認已看完獎勵廣告之紀錄（Google AdMob傳送之獎勵確認之交易ID、獎勵數量及日期時間）\n• 為判定獎勵廣告的國家單價，僅將自來源 IP 位址導出之國家代碼（ISO）保存於獎勵接收紀錄中。IP 位址本身不保存\n2. 已發布之影片檔案本身保存於 YouTube 上，不保存於開發者之伺服器。\n3. 前二項所述資訊僅於提供本條功能所需之範圍內使用（保持登入狀態、作品清單顯示、排行、搜尋、檢舉處理、發布上限管理、追蹤、收藏、推薦之反映、通知傳送、Premium購買確認、歐泊之發放與兌換及防止不當發放等）。開發者不會為廣告投放之目的向第三方提供此等資訊。\n4. 標籤亦得由發布者以外之使用者新增或刪除（發布者得鎖定自身作品之標籤以禁止編輯）。標籤於作品廣場上公開，且不顯示係由何人新增。\n5. 僅本人可查看追蹤的使用者清單、粉絲清單與已收藏的作品清單。其他使用者僅能看到追蹤數與粉絲數。追蹤、收藏或推薦時，系統不會向對方傳送有關該操作的個別通知。\n6. 於YouTube上設為不公開列出之作品亦屬於排行榜之對象。將已發布作品設為非公開後，或影片於YouTube上被設為非公開或遭刪除後，該作品將不再顯示於作品廣場之清單與排行中。確認影片已於YouTube上遭刪除時，開發者亦將自其伺服器刪除該作品之紀錄（為防止同一影片再次被發布，將保留僅含作品ID之紀錄）。NIARIM帳號（NIARIM User ID）可於從應用程式之設定或官方網站之隱私權政策開啟之刪除頁面中，透過Google帳戶確認本人身分後，由使用者自行刪除。刪除後，將依序刪除與該帳號相關之作品廣場投稿、追蹤、收藏、推薦、封鎖、檢舉，歐泊之餘額、紀錄與權益，以及通知、裝置權杖、登入工作階段、Premium購買確認紀錄（包括購買權杖與購買項目識別碼之雜湊值及與所有帳號之綁定紀錄）等，且無法復原。刪除後僅保留以下內容：用於不再接受舊登入、由Google帳戶識別碼產生且無法還原之值（2小時）、用於確認手續完成且不識別個人之代碼（24小時）、為防止重複發放廣告獎勵而去除個人識別資訊之接收紀錄（至原有效期限為止），以及為防止已刪除作品再次顯示而僅含作品ID之紀錄。故障時暫存之資料將於7天內、伺服器之紀錄（日誌）將於1個月內自動刪除。裝置中之作品、YouTube上之影片，以及Google Play和Microsoft Store之訂閱本身不在本刪除範圍內，刪除帳號亦不會取消訂閱。訂閱請於購買之各商店中管理或取消。如欲刪除其他紀錄，請透過第9條之聯絡方式與我們聯繫。\n7. 為保護前述各項之資訊，開發者對與伺服器之間的通訊進行加密，並將可處理伺服器資訊之人員及其權限限於必要範圍。\n8. 未使用本條所述功能時，不會發生本條所述之資訊處理。（依第2條之原則，不會向開發者之伺服器傳送任何內容。但透過官方網站之聯絡表單送出之詢問及直接寄至 support@miranima-studio.com 之電子郵件，將依第9條第4項儲存於開發者之伺服器。）';

  @override
  String get privacyPolicyArt8Title => '第8條（本政策之變更）';

  @override
  String get privacyPolicyArt8Body =>
      '因法令修正、本應用程式內容變更或其他開發者認有必要之情形，開發者得變更本政策。變更本政策時，開發者將事先透過本應用程式內或其他適當方式，公告變更內容及生效日期。';

  @override
  String get privacyPolicyArt9Title => '第9條（查閱等請求、申訴、聯絡方式）';

  @override
  String get privacyPolicyArt9Body =>
      '1. 使用者得就開發者所保有之本人個人資料，請求告知利用目的、查閱、更正、補充或刪除、停止利用或消除，以及停止提供予第三方。請聯絡下列窗口。開發者於確認為本人後，將依法令及時處理。不收取手續費。\n2. 有關本政策及個人資料處理之申訴與諮詢，亦可透過下列窗口提出。\n3. 居住於歐洲經濟區（EEA）、英國、美國部分州等地區之使用者，得行使居住地法令所定之權利（查閱、更正、刪除、限制處理、資料可攜、異議、撤回同意、向監管機關申訴等）。開發者為提供使用者所要求之功能（履行契約）及防止不當行為（正當利益）而處理第7條之資訊。開發者為回應詢問（正當利益）而處理第4項所述之詢問與電子郵件資訊。廣告個人化依使用者於第3條所述同意表單中選擇之設定。開發者不出售個人資料。\n4. 透過官方網站之聯絡表單送出之詢問，將以電子郵件送達開發者。此外，為處理詢問，對於此等詢問及直接寄至 support@miranima-studio.com 之電子郵件，開發者會將姓名、電子郵件地址、詢問之類型與內容（電子郵件為主旨與內文）、受理之日期與時間，以及附件之名稱、類型與大小，儲存於開發者之伺服器（日本東京區域），但不儲存附件本身。儲存於伺服器之內容，自受理起滿1年後自動刪除。\n5. 提出揭露等請求時，開發者將確認請求人本人身分（由代理人提出時，確認其代理權）。揭露將透過提供電磁紀錄或法令規定之其他方法進行；不予揭露時，將說明理由。亦得請求揭露第三方提供紀錄。\n6. 開發者採取通訊加密、存取權限最小化、監督受託方等安全管理措施。\n7. 發生洩漏等事態時，開發者將依日本個人資訊保護法第26條，向個人資訊保護委員會報告並通知本人。\n有關本政策之相關詢問，請透過下列聯絡方式與我們聯繫。\nsupport@miranima-studio.com';

  @override
  String get privacyPolicyAdConsentButton => '變更廣告同意設定';

  @override
  String get tipsPcDexLayoutTitle => '寬螢幕環境會自動切換為PC模式（DeX）的專業版面';

  @override
  String get tipsPcDexLayoutDesc =>
      '在Chromebook、平板+鍵盤、DeX等寬螢幕環境中使用時，會自動切換為停靠面板式的專業佈局。Android版還可在工作區設定中手動固定為始終PC模式或始終手機模式，連接外部顯示器作業時也很方便。Windows版始終是PC佈局。';

  @override
  String get workspaceTimelineSection => '時間軸顯示';

  @override
  String get workspaceTimelineHint =>
      '可將影片、音源軌道每列的高度分5個等級調整。用兩指捏合手勢也能暫時放大或縮小時間軸上的影格寬度。';

  @override
  String get workspaceTimelineTrackHeightLabel => '軌道高度';

  @override
  String get workspaceTimelinePreviewLabel => '預覽';

  @override
  String get workspaceEndCardSection => '片尾標記';

  @override
  String get workspaceEndCardHint =>
      '片尾標記權益有效且作品沒有個別設定時，會套用此預設。權益到期後仍會保留設定。GIF 角落的標誌也使用相同的設定。';

  @override
  String get workspaceEndCardDefaultHiddenTitle => '預設隱藏片尾標記';

  @override
  String get tipsTransparentColorTitle => '透明色不只是橡皮擦，可以像畫筆一樣使用';

  @override
  String get tipsTransparentColorDesc =>
      '選擇透明色後，可以用畫筆、套索、圖形等任意喜歡的工具直接擦除。既能利用畫筆的筆壓和平滑度精細地修圓輪廓，也能用漸層筆刷讓邊界柔和地漸變為透明，這些都是一般橡皮擦工具做不到的細膩表現。';

  @override
  String get tipsQuickToolVariantTitle => '快速切換工具不僅能登記不同工具，也能登記不同筆刷、不同粗細';

  @override
  String get tipsQuickToolVariantDesc =>
      '快速切換工具的槽位不僅限於在筆、橡皮擦等不同工具間切換，還可以將同一支筆但不同筆刷、或同一個橡皮擦但不同粗細分別登記為獨立項目。只精選常用的組合排列好，就能減少每次都要重新開啟設定面板調整細節的麻煩。';

  @override
  String get tipsCommonLayerLipSyncTitle => '共用圖層不僅能用於背景，也能幫人物省容量';

  @override
  String get tipsCommonLayerLipSyncDesc =>
      '不只是背景，將人物圖層本身設為共用圖層也很有效。只把嘴部、眨眼的眼睛等每格都會變化的部分保留為一般圖層疊加，身體、頭髮等不動的部分設為共用圖層，即使是對嘴型或眨眼動畫，也能大幅削減容量。';

  @override
  String get tipsCommonLayerKeyframeTitle => '共用圖層與圖層關鍵影格同樣能節省容量';

  @override
  String get tipsCommonLayerKeyframeDesc =>
      '共用圖層可以透過圖層關鍵影格移動位置、縮放、旋轉。不必逐格重新繪製，只需將一張圖設為共用圖層並用關鍵影格讓它動起來，就能在不增加容量的前提下加入簡單的動作。';

  @override
  String get tipsTransferCustomizationTitle => '轉移功能讓你換裝置也能保持一貫的使用體驗';

  @override
  String get tipsTransferCustomizationDesc =>
      '轉移（.niatra）功能可以把筆刷、主題、工具列排列、調色盤等個人化設定一起轉移到其他裝置。無論是換機還是多裝置協同使用，都無需每次從頭重新設定。';

  @override
  String get tipsBlendModeUsageTitle => '依目的區分使用混合模式會更有效果';

  @override
  String get tipsBlendModeUsageDesc =>
      '想加陰影時用色彩增值，想增添光效或光澤時用濾色或相加（發光），想讓陰影更有質感時用覆蓋或柔光較為合適。即使是同一種顏色，僅改變混合模式印象也會大不相同，建議先切換幾個候選項對比看看效果。';

  @override
  String get timelineSaveFailedDialogTitle => '儲存失敗';

  @override
  String get timelineSaveFailedDialogBody => '儲存失敗，請重試。';

  @override
  String get licenseSectionIcons => '關於所使用的圖示';

  @override
  String get layerPanelMergeAllVisibleTooltip => '合併所有可見圖層';

  @override
  String get canvasBrushSliderToggleLabel => '詳細';

  @override
  String get canvasFingerRangeLabel => '範圍';

  @override
  String get canvasFingerStrengthLabel => '強度';

  @override
  String get helpMeshTransformTitle => '自由變形、網格變形';

  @override
  String get helpMeshTransformDesc =>
      '從畫布右上角的設定/編輯選單開啟的、以整個圖層為對象的變形工具。與選取範圍變形不同，不需要選取範圍，可以用手指單獨拖曳角點或網格點做出自由的變形。控制面板的分割數滑桿最多可將網格細分為10×10，用兩根手指同時捏住不同的點，即可直覺地進行旋轉、縮放操作。';

  @override
  String get layerPanelBrightnessToAlphaLabel => '依明度透明化';

  @override
  String get layerPanelBrightnessToAlphaHint =>
      '越亮的部分會變得越透明。顏色維持不變但會變成半透明（不是白色背景直接消失，而是整張圖都變淡）。';

  @override
  String get layerPanelBrightnessToAlphaColorButton => '彩色';

  @override
  String get layerPanelBrightnessToAlphaGrayButton => '灰色';

  @override
  String get tipsRoughLayerRescueTitle => '不小心把線稿畫在草圖圖層上？用「依明度透明化」搶救';

  @override
  String get tipsRoughLayerRescueDesc =>
      '即使不小心把線稿畫在了草圖圖層上，也能在不刪除任何內容的情況下把線稿單獨取出來。①新增一個圖層，將其混合模式設為「分割」。②用滴管吸取草圖的顏色，將整個分割圖層填滿該顏色（草圖會變淡）。③複製該分割圖層，草圖會完全消失。④在圖層面板中使用「合併所有可見圖層」將其合併為一層。⑤在合併後圖層的三點選單中選擇「依明度透明化（灰色）」，白色部分就會變透明，只留下線稿。';

  @override
  String get timelineEffectTypeMonochrome => '單色化濾鏡';

  @override
  String get filterNameColorAdjust => '色調調整';

  @override
  String get filterColorAdjustSaturationLabel => '飽和度';

  @override
  String get filterColorAdjustBrightnessLabel => '明度';

  @override
  String get filterColorAdjustContrastLabel => '對比度';

  @override
  String get filterColorAdjustValueLabel => '輝度';

  @override
  String get canvasColorAdjustTitle => '色調調整';

  @override
  String get canvasColorAdjustAddToDrawFilter => '新增至繪圖濾鏡';

  @override
  String get canvasColorAdjustAddToEffectFilter => '新增至特效濾鏡';

  @override
  String canvasColorAdjustDrawFilterAdded(String name) {
    return '已將「$name」新增至繪圖濾鏡。';
  }

  @override
  String canvasColorAdjustEffectFilterAdded(String name) {
    return '已將「$name」新增至時間軸的特效濾鏡。';
  }

  @override
  String get canvasColorAdjustMenuTitle => '色調調整';

  @override
  String get canvasEditMenuReferenceWindow => '參考視窗';

  @override
  String get canvasEditMenuGroupView => '顯示';

  @override
  String get canvasEditMenuGroupEdit => '編輯';

  @override
  String get canvasEditMenuGroupAutomation => '自動化與輸入';

  @override
  String get canvasEditMenuReferenceWindowSubtitle => '以浮動視窗顯示參考圖片';

  @override
  String get referenceWindowTitle => '參考視窗';

  @override
  String get referenceWindowSelectImageButton => '選擇圖片';

  @override
  String get referenceWindowClearImage => '移除圖片';

  @override
  String get referenceWindowResetView => '重設檢視';

  @override
  String get workspaceDockPanelSection => 'PC模式下預設開啟的面板';

  @override
  String get workspaceDockPanelHint =>
      '在PC/DeX模式下，選中的多個面板可以同時展開固定顯示（手機版為避免誤觸總是以全部隱藏開始）。';

  @override
  String get workspaceDockPanelBrush => '筆刷';

  @override
  String get workspaceDockPanelColorPicker => '取色器';

  @override
  String get workspaceDockPanelLayer => '圖層';

  @override
  String get workspaceDockPanelTone => '網點';

  @override
  String get workspaceDockPanelStamp => '印章';

  @override
  String get workspaceDockPanelPenSubTool => '畫筆';

  @override
  String get workspaceDockPanelBrushParams => '大小與不透明度';

  @override
  String get workspaceDockPanelOnionSkin => '洋蔥皮';

  @override
  String get workspaceDockPanelRuler => '尺規';

  @override
  String get workspaceDockPanelFilter => '濾鏡';

  @override
  String get workspaceDockPanelQuickTool => '快速切換工具';

  @override
  String get workspaceDockPanelColorAdjust => '色調調整';

  @override
  String get workspaceDockPanelCanvasPreview => '導覽器';

  @override
  String get workspaceDockPanelEraser => '橡皮擦';

  @override
  String get workspaceDockPanelFill => '填色';

  @override
  String get workspaceDockPanelSelection => '選取範圍';

  @override
  String get workspaceDockPanelTransform => '變形';

  @override
  String get workspaceDockPanelBlur => '模糊與扭曲';

  @override
  String get workspaceDockPanelShape => '圖形';

  @override
  String get workspaceDockPanelText => '文字';

  @override
  String get workspacePcLayoutButton => 'PC版面設定';

  @override
  String get pcWorkspaceResizeGrip => '拖曳以調整大小';

  @override
  String get pcWorkspaceLayoutScreenTitle => 'PC版面設定';

  @override
  String get pcWorkspaceLayoutIntroHint =>
      '可調整以PC模式（橫向畫面＋連接滑鼠／繪圖板）開啟畫布畫面時，面板的排列順序與寬度。';

  @override
  String get pcWorkspaceLayoutToolOrderSection => '工具面板順序';

  @override
  String get pcWorkspaceLayoutRightOrderSection => '圖層等面板順序';

  @override
  String get pcWorkspaceLayoutResetWidthButton => '恢復預設寬度和高度';

  @override
  String get pcWorkspaceLayoutResetOrderButton => '將順序重設為預設值';

  @override
  String get pcWorkspaceLayoutResetWorkspaceConfirmBody =>
      '將恢復面板的預設順序、大小、收合狀態、自動收合設定及預設開啟的面板。';

  @override
  String get pcWorkspaceLayoutResetSizeConfirmBody => '將恢復面板的預設寬度和高度。';

  @override
  String get pcWorkspaceLayoutResetOrderConfirmBody => '將恢復面板的預設順序。';

  @override
  String get canvasPreviewNavigatorTitle => '導覽器';

  @override
  String get canvasEditMenuPreviewNavigator => '導覽器';

  @override
  String get canvasEditMenuPreviewNavigatorSubtitle => '顯示縮小的整體概覽（導覽器）';

  @override
  String get filterNamePrism => '稜鏡';

  @override
  String get filterNameThreshold => '二值化';

  @override
  String get filterMonochromeColorLabel => '單色化顏色';

  @override
  String get filterThresholdLabel => '閾值';

  @override
  String get filterNameFisheye => '魚眼鏡頭';

  @override
  String get filterFisheyeStrength => '扭曲';

  @override
  String get filterNameChromaticAberration => '色差';

  @override
  String get filterChromaticAberrationStrength => '偏移強度';

  @override
  String get filterNameLensDistortion => '眼鏡斷層';

  @override
  String get filterLensDistortionStrength => '鏡片強度（負值為凹透鏡，正值為凸透鏡）';

  @override
  String get filterLensDistortionOffsetX => '中心位置微調（左右）';

  @override
  String get filterNamePixelate => '像素畫';

  @override
  String get filterNameAuroraHologram => '質感變換';

  @override
  String get filterAuroraHologramStrength => '強度';

  @override
  String get filterAuroraHologramBrightness => '明度';

  @override
  String get filterAuroraHologramSaturation => '飽和度';

  @override
  String get filterHologramKeepLines => '保留線稿';

  @override
  String get filterHologramKeepLinesHint =>
      '接近黑色的細線（畫在同一圖層上的線稿）保持原本的顏色，只對面套用質感。';

  @override
  String get filterHologramAutoRelief => '自動立體';

  @override
  String get filterHologramAutoReliefHint =>
      '關閉時，顏色隨原圖的明暗變化，陰影保持原樣。開啟時，會依形狀自動加入立體感與陰影。';

  @override
  String get filterAuroraHologramPresetSilverHologram => '極光全息';

  @override
  String get filterAuroraHologramPresetSilverFoil => '鉑金銀';

  @override
  String get filterAuroraHologramPresetSampledGold => '取樣金';

  @override
  String get filterAuroraHologramPresetLuminousPearl => '流光珍珠';

  @override
  String get filterAuroraHologramPresetAuroraPastel => '極光粉彩';

  @override
  String get filterAuroraHologramPresetDarkRainbow => '暗色彩虹';

  @override
  String get filterNameBackgroundBlend => '背景融入';

  @override
  String get filterBackgroundBlendDirection => '陰影與光（連動）的方向';

  @override
  String get filterBackgroundBlendLength => '陰影與光（連動）的長度';

  @override
  String get filterBackgroundBlendBlur => '模糊程度';

  @override
  String get filterPixelateBlockSize => '色塊大小';

  @override
  String get filterPixelateDither => '混色抖動';

  @override
  String get filterPixelateDitherHint => '單用一種顏色與原色相差較遠的地方，用可用顏色按規則排列來接近原色';

  @override
  String get filterPixelateModeBlock => '指定色塊大小';

  @override
  String get filterPixelateModeDots => '指定點數';

  @override
  String get filterPixelateDotsWide => '橫向點數';

  @override
  String get filterPixelateDotsHigh => '縱向點數';

  @override
  String filterPixelateDotsSummary(int wide, int high) {
    return '橫$wide×縱$high點';
  }

  @override
  String get filterLensDistortionOffsetY => '中心位置微調（上下）';

  @override
  String get filterLensDistortionNoMaskHint =>
      '請用「畫筆」或「油漆桶」在畫布上塗出要變成鏡片的範圍（如眼鏡鏡片部分）。如果有選取範圍或選取圖層，會從該範圍開始。';

  @override
  String get filterLensMaskTitle => '鏡片範圍';

  @override
  String get filterLensMaskPen => '畫筆';

  @override
  String get filterLensMaskEraser => '橡皮擦';

  @override
  String get filterLensMaskBucket => '油漆桶';

  @override
  String get filterLensMaskBrushSize => '畫筆粗細';

  @override
  String get filterLensMaskClear => '清除範圍';

  @override
  String get filterSelectionOnlyHint => '僅套用於選取範圍內';

  @override
  String get tipsStockingDenierTitle => '絲襪、褲襪網點的丹數越高，顏色越深';

  @override
  String get tipsStockingDenierDesc =>
      '網點清單中，未滿30丹的稱為絲襪，30丹以上的稱為褲襪。丹數代表紗線的粗細。所有網點的網眼間距都相同，丹數越高紗線越粗，看起來顏色越深、越不透膚。20丹能清楚透出膚色，80丹則像幾乎不透膚的黑色褲襪。請依角色的腿部選用。';

  @override
  String get tipsFisheyeChromaticTitle => '用魚眼鏡頭、色差濾鏡營造鏡頭般的變形與色邊';

  @override
  String get tipsFisheyeChromaticDesc =>
      '魚眼鏡頭濾鏡會讓畫面中心膨脹、邊緣壓縮，重現廣角、魚眼鏡頭拍攝般的彎曲效果。色差濾鏡會讓RGB色版略微錯開，重現廉價鏡頭拍攝時常見的彩色邊緣。兩者都可作為繪圖濾鏡（直接套用於圖層）與特效濾鏡（在時間軸上指定範圍套用）使用。魚眼鏡頭的中心也可以拖曳畫布上的＋來移動。';

  @override
  String get tipsLensDistortionTitle => '用眼鏡斷層濾鏡重現透過眼鏡看到的畸變';

  @override
  String get tipsLensDistortionDesc =>
      '選擇眼鏡斷層濾鏡，用面板中的「畫筆」在畫布上塗抹鏡片範圍（如眼鏡鏡片部分），或用「油漆桶」點擊被線條圍住的區域，即可僅對該範圍套用局部畸變。塗出界的部分可以用「橡皮擦」擦掉，塗抹的範圍可以透過復原、重做逐步還原。如果有選取範圍或選取圖層，會從該範圍開始。鏡片強度滑桿在負值時呈凹透鏡般縮小，在正值時呈凸透鏡般放大，中心位置也可微調。也可以塗抹兩片鏡片並一次套用效果。塗抹的範圍不會出現在匯出結果或最終畫面中。除了眼鏡之外，也可以用來重現透過相機鏡頭看風景般的畸變效果，建議塗抹背景等較大範圍，並套用較弱的強度。';

  @override
  String get tipsSphereShadingTitle => '用球體陰影濾鏡一次加上圓潤的立體感';

  @override
  String get tipsSphereShadingDesc =>
      '球體陰影濾鏡會在橢圓形光的內側疊加光色、外側疊加陰影色，而且只加在已繪製的地方。光的位置和大小除了用滑桿調整，也可以在畫布上拖曳＋（位置）和圓形控點（大小）來改變，再用邊界模糊做出像球體一樣柔和的陰影。陰影色和光色可分別選擇混合模式（例如陰影用色彩增值、光用濾色）；選擇「合併為一種」時，會用一種混合模式（如實光）疊加從陰影色到光色的漸層。顏色也可以設為透明，透明的一側不做任何改變。如果有選取範圍或塗過的選取圖層，就只套用在該範圍內。';

  @override
  String get tipsBackgroundBlendTitle => '讓人物融入背景的步驟';

  @override
  String get tipsBackgroundBlendDesc =>
      '要讓畫好的人物自然地融入背景照片或畫作，先對人物圖層使用繪圖濾鏡「背景融入」。它會把所畫顏色的明暗與飽和度收進背景的範圍，並一次加上背景的整體色調（覆蓋）、以背景陰影顏色呈現的光與影（實光）、從下方反上來的光（濾色）以及霓虹燈之類的強光（相加（發光））。想再細化時，先在色彩增值或實光圖層上畫出大塊陰影，再用濾色或相加（發光）圖層添加玻璃、金屬等各材質的反光和輪廓光。想突出的部分（如臉部）保持明亮鮮豔，並用暗角把周圍稍微壓暗，主角就會更醒目。最後用色調曲線或色階統一整體顏色。';

  @override
  String get tipsLineArtExtractionTitle => '組合色調調整、二值化、依明度透明化來擷取線稿';

  @override
  String get tipsLineArtExtractionDesc =>
      '先用色調調整提高對比度，讓線條更突出，再用二值化濾鏡把影像分成純黑白兩色，線條就會與其餘部分清楚分離。二值化的閾值可以用滑桿自由調整，依喜好控制線條的粗細與虛實程度。最後，在圖層的三點選單中使用「依明度透明化（灰色）」，讓白色部分（線條以外）變成透明，就只剩下線稿了。想從照片或草稿中單獨擷取線稿時非常實用。';

  @override
  String get tipsLineColorUsageTitle => '依用途分開使用線稿顏色，成果會更好';

  @override
  String get tipsLineColorUsageDesc =>
      '如果想讓部件輪廓清楚，但不讓線稿過於突出，可將「線稿顏色」設為「顏色描線、與線稿融合」。對於用作陰影或高光的色塊，將「線稿顏色」設為「與填色相同」，線稿就會跟隨填色顏色，不會像較深的線條一樣突出。若有意使用不同的線稿顏色，再選擇「指定顏色」。';

  @override
  String get tipsBlushAutofillTitle => '臉頰的紅暈也能用自動填色柔和地上色';

  @override
  String get tipsBlushAutofillDesc =>
      '將線稿色設為透明的指定色，填色設為放射：中心→外側，並指定腮紅色與透明色這兩種顏色，就能在皮膚上只疊加臉頰的紅暈。調整紅暈的不透明度與顏色切換位置，可讓邊界更自然地融合。';

  @override
  String get autofillPartResetTraceButton => '恢復預設';

  @override
  String get premiumScreenTitle => 'Premium';

  @override
  String get premiumComparisonPremium => 'Premium';

  @override
  String premiumRegisteredDateLabel(String date) {
    return '註冊日期：$date';
  }

  @override
  String premiumNextRenewalDateLabel(String date) {
    return '下次續訂日期：$date';
  }

  @override
  String get workspaceAppliedSnackbar => '已套用工作區設定。';

  @override
  String get workspaceSaveAsButton => '將工作區命名儲存、覆蓋儲存';

  @override
  String get workspaceShareButton => '共用工作區';

  @override
  String get workspaceShareSelectTitle => '選擇要共用的工作區';

  @override
  String workspaceShareFailedSnackbar(String error) {
    return '共用失敗：$error';
  }

  @override
  String get workspaceImportFromFileButton => '從外部檔案匯入';

  @override
  String workspaceImportFailedSnackbar(String error) {
    return '匯入失敗：$error';
  }

  @override
  String get workspaceNameRequiredError => '請輸入名稱。';

  @override
  String get workspaceOverwriteSelectTitle => '選擇要覆蓋的工作區';

  @override
  String get workspaceOverwriteConfirmTitle => '確認覆蓋';

  @override
  String workspaceOverwriteConfirmBody(String name) {
    return '將用目前設定覆蓋「$name」，原有內容將被刪除。是否繼續？';
  }

  @override
  String get workspaceOverwriteButton => '覆蓋儲存';

  @override
  String get splashCommunityButtonTitle => '作品廣場';

  @override
  String get splashCommunityButtonSubtitle => '瀏覽投稿作品';

  @override
  String get splashCreateButton => '製作動畫';

  @override
  String get communitySampleBadge => '範例資料';

  @override
  String get communityScreenTitle => '作品廣場';

  @override
  String get communityTabNew => '最新';

  @override
  String get communityTabRanking => '排行榜';

  @override
  String get communityTabFavoriteAuthors => '追蹤';

  @override
  String get communitySearchHint => '依作品標題、投稿者名稱搜尋';

  @override
  String get communitySearchClearTooltip => '清除搜尋內容';

  @override
  String get communityEmptyState => '目前沒有作品';

  @override
  String get communityFilterNoResults => '沒有符合篩選條件的作品';

  @override
  String get communityClearFilters => '清除篩選';

  @override
  String get communitySearchPendingHint => '尚未搜尋輸入的內容。點擊「搜尋」後結果會更新';

  @override
  String communitySearchNoResults(String query) {
    return '找不到符合「$query」的作品';
  }

  @override
  String get communityTagSearchHint => '依標籤搜尋';

  @override
  String get communityAddTagButton => '新增標籤';

  @override
  String get communityAddTagDialogTitle => '新增標籤';

  @override
  String get communityAddTagDialogHint => '請輸入標籤名稱';

  @override
  String get communityTagLockTooltip => '鎖定此標籤（僅限投稿者）';

  @override
  String get communityTagUnlockTooltip => '解除此標籤鎖定（僅限投稿者）';

  @override
  String get communityRemoveTagTooltip => '刪除此標籤';

  @override
  String get communityPostButton => '發佈';

  @override
  String get communityRankingPeriodAllTime => '累計';

  @override
  String get communityRankingPeriodYearly => '年度';

  @override
  String get communityRankingPeriodMonthly => '月度';

  @override
  String get communityRankingPeriodWeekly => '每週';

  @override
  String get communityRankingPeriodDaily => '每日';

  @override
  String get communityRankingSortBookmarks => '收藏數';

  @override
  String get communityRankingSortAscendingTooltip => '遞增（由少到多）';

  @override
  String get communityRankingSortDescendingTooltip => '遞減（由多到少）';

  @override
  String communityWorkDetailPostedLabel(String date) {
    return '發佈於$date';
  }

  @override
  String get communityWorkDetailViewOnYoutube => '在YouTube上觀看';

  @override
  String get communityWorkDetailViewOnYoutubeShort => 'YouTube';

  @override
  String get communityWorkDetailBookmarkAdd => '收藏';

  @override
  String get communityWorkDetailBookmarkAddShort => '收藏';

  @override
  String get communityWorkDetailBookmarkRemove => '已收藏';

  @override
  String get communityWorkDetailBookmarkRemoveShort => '已收藏';

  @override
  String get communityWorkDetailReportButton => '檢舉';

  @override
  String get communityWorkDetailBlockButton => '封鎖';

  @override
  String get communityVisibilityCardTitle => '在作品廣場的公開狀態';

  @override
  String get communityVisibilityPublishedDesc => '公開中：顯示在新作和該投稿者的作品清單中。';

  @override
  String get communityVisibilityHiddenDesc =>
      '非公開中：已從新作、排行榜和該投稿者的作品清單中隱藏（這是獨立於YouTube端公開設定的設定）。';

  @override
  String get communityVisibilityHiddenBadge => '非公開';

  @override
  String get communityWorkDetailTitle => '作品詳情';

  @override
  String get communityWorkHiddenByFilterMessage => '該作品已依顯示篩選設定隱藏';

  @override
  String get communityWorkHiddenByMuteMessage => '你已隱藏這位使用者，因此不顯示此作品';

  @override
  String get communityBookmarkAddedMessage => '已收藏這部作品';

  @override
  String get communityBookmarkRemovedMessage => '已取消收藏這部作品';

  @override
  String get communityRecommendAddedMessage => '已推薦這部作品';

  @override
  String get communityRecommendRemovedMessage => '已取消推薦這部作品';

  @override
  String get communityEditFailed => '無法儲存變更。請檢查網路連線後再試一次。';

  @override
  String get communityEditSignInRequired => '請使用Google帳號登入後再進行變更';

  @override
  String get communityFloatingPreviewDetailButton => '詳情';

  @override
  String get communityFloatingPreviewResizeTooltip => '調整預覽大小';

  @override
  String get communityFloatingPreviewMoveHint => '拖曳可移動預覽，也可以使用 Alt + 方向鍵。';

  @override
  String get communityFloatingPreviewCompactHint => '開啟詳情即可查看此作品。';

  @override
  String communityAuthorWorksCount(int count) {
    return '$count件作品';
  }

  @override
  String communityAuthorFollowerCount(int count) {
    return '$count位粉絲';
  }

  @override
  String communityAuthorFollowingCount(int count) {
    return '追蹤中$count人';
  }

  @override
  String get communityFollowNotificationsTooltip => '通知';

  @override
  String get communityFollowNotificationsEmpty => '尚無通知';

  @override
  String get communityFollowNotificationsSignInRequired =>
      '請使用 Google 帳戶登入，查看作品廣場通知。';

  @override
  String get communityNoWorksMessage => '尚無作品';

  @override
  String get communityFavoriteAuthorFollow => '追蹤';

  @override
  String get communityFavoriteAuthorFollowing => '追蹤中';

  @override
  String get communityFavoriteAuthorsEmptyTitle => '尚無追蹤的作者';

  @override
  String get communityFavoriteAuthorsEmptyBody =>
      '在喜歡的作者頁面點選「追蹤」，即可在此查看該作者的最新作品。';

  @override
  String get communityRepostCount => '推薦';

  @override
  String get communityViewCount => '播放次數';

  @override
  String get communityLikeCount => '讚';

  @override
  String get communityCommentCount => '留言';

  @override
  String get communityCountsFetching => '載入中';

  @override
  String get communityRepostButton => '推薦';

  @override
  String get communityRepostButtonShort => '推薦';

  @override
  String get communityRepostedButton => '已推薦';

  @override
  String get communityRepostedButtonShort => '已推薦';

  @override
  String communityRepostedByBadge(String name) {
    return '$name推薦了';
  }

  @override
  String get communityAuthorSortPosted => '投稿時間';

  @override
  String get communityAuthorTabWorks => '作品';

  @override
  String get communityAuthorTabBookmarks => '收藏';

  @override
  String get communityAuthorTabReposts => '推薦';

  @override
  String get communityBookmarksHiddenMessage => '收藏的作品尚未載入，或目前未公開';

  @override
  String get communityBookmarksEmptyMessage => '尚無收藏的作品';

  @override
  String get communityShortsBadge => '直向';

  @override
  String get communityLandscapeBadge => '橫向';

  @override
  String get communityShowPortraitWorks => '查看直向作品';

  @override
  String get communityShowLandscapeWorks => '查看橫向作品';

  @override
  String get communityNoPortraitWorksHere => '此列表中沒有直向作品';

  @override
  String get communityNoLandscapeWorksHere => '此列表中沒有橫向作品';

  @override
  String get communityVideoTypeFilterTooltip => '依影片類型篩選';

  @override
  String get communityVideoTypeFilterAll => '綜合';

  @override
  String get communityVideoTypeFilterShortOnly => '僅直向';

  @override
  String get communityVideoTypeFilterLongOnly => '僅橫向';

  @override
  String get communityShortsModeExitTooltip => '結束直向模式';

  @override
  String get communityShortsPrevious => '上一個作品';

  @override
  String get communityShortsNext => '下一個作品';

  @override
  String get pixelColorModeLabel => '配色方式';

  @override
  String get pixelColorModeNone => '不限制顏色';

  @override
  String get pixelColorModePalette => '從調色盤選擇';

  @override
  String get pixelColorModeExplicit => '指定顏色';

  @override
  String get pixelColorModeCount => '指定顏色數';

  @override
  String get pixelColorChipDeleteTooltip => '刪除此顏色';

  @override
  String get pixelColorChipAddButton => '新增顏色';

  @override
  String get pixelArtPaletteNameRequiredError => '請輸入調色盤名稱';

  @override
  String get pixelArtPaletteEditTitle => '編輯調色盤';

  @override
  String get pixelArtPaletteAddTitle => '新增調色盤';

  @override
  String get pixelArtPaletteNameLabel => '調色盤名稱';

  @override
  String get pixelArtPalettePickerTitle => '選擇調色盤';

  @override
  String get pixelArtPalettePickerEmpty => '尚無已儲存的調色盤，點擊「新增」建立一個。';

  @override
  String get pixelArtPalettePickerApplyButton => '套用';

  @override
  String get storageScreenTitle => '釋放空間';

  @override
  String get storageDeviceChartTitle => '裝置儲存空間';

  @override
  String get storageBreakdownChartTitle => 'NIARIM 明細';

  @override
  String get storageActionsTitle => '整理';

  @override
  String get storageCalculating => '正在計算…';

  @override
  String get storageBreakdownLoadFailed => '無法計算明細';

  @override
  String get storageBreakdownIncomplete => '部分資料無法讀取，顯示的容量可能少於實際用量';

  @override
  String get storageBreakdownEmpty => '還沒有資料。建立專案後，這裡會顯示明細。';

  @override
  String get storageDeviceSpaceUnavailable => '無法取得裝置儲存空間';

  @override
  String get storageCategoryNiarimTotal => 'NIARIM';

  @override
  String get storageCategoryOtherApps => '其他';

  @override
  String get storageCategoryFree => '剩餘空間';

  @override
  String get storageCategoryMaterials => '素材';

  @override
  String get storageCategoryProjectData => '專案資料';

  @override
  String get storageCategoryExports => '已匯出檔案';

  @override
  String get storageCategoryCustomAssets => '自製素材與語音模型';

  @override
  String get storageCategoryCache => '快取';

  @override
  String get storageCategoryTrash => '垃圾桶';

  @override
  String get storageClearCacheButton => '清除快取';

  @override
  String get storageRemoveUnusedMaterialsButton => '批次刪除未使用素材（所有專案）';

  @override
  String storageRemoveUnusedMaterialsConfirmBody(int count, String size) {
    return '要刪除 $count 個未使用的素材（$size）嗎？此操作無法復原。';
  }

  @override
  String get storageNoUnusedMaterials => '沒有未使用的素材。';

  @override
  String get storageEmptyTrashButton => '清空垃圾桶';

  @override
  String storageEmptyTrashKeptUnreadFolders(String retry) {
    return '未清空垃圾桶。包含無法載入之專案的資料夾在載入前無法刪除。請在首頁點擊「$retry」重新載入。';
  }

  @override
  String get storageOrganizeProjectsButton => '整理專案';

  @override
  String get storageEraseAllButton => '刪除全部資料（初始化）';

  @override
  String storageClearCacheDoneSnackbar(String size) {
    return '已清除 $size 快取';
  }

  @override
  String fileSizeBytes(String size) {
    return '$size B';
  }

  @override
  String fileSizeKilobytes(String size) {
    return '$size KB';
  }

  @override
  String fileSizeMegabytes(String size) {
    return '$size MB';
  }

  @override
  String fileSizeGigabytes(String size) {
    return '$size GB';
  }

  @override
  String fileSizeTerabytes(String size) {
    return '$size TB';
  }

  @override
  String get storageEraseAllConfirmTitle => '要刪除全部資料嗎？';

  @override
  String get storageEraseAllConfirmBody =>
      '將NIARIM恢復到剛安裝時的狀態，並從啟動畫面重新啟動。此操作無法復原。';

  @override
  String get storageEraseAllErasedTitle => '將刪除';

  @override
  String get storageEraseAllErasedItems =>
      '專案和素材（包括垃圾桶、存檔和自動儲存）\n匯出的檔案\n自製的筆刷、網點、印章、調色盤、主題、字型和自動操作\n所有設定（同時登出Google帳號）';

  @override
  String get storageEraseAllKeptTitle => '將保留';

  @override
  String get storageEraseAllKeptItems =>
      '歐泊、任務和Premium訂閱（保留在Google帳號中，使用同一帳號登入即可恢復）\n發布到作品廣場的作品\n分享到其他應用程式的檔案，以及先前匯出到共用資料夾的檔案';

  @override
  String get storageEraseAllConfirmWord => '刪除';

  @override
  String storageEraseAllConfirmPrompt(String word) {
    return '請輸入「$word」以確認';
  }

  @override
  String get storageEraseAllInProgress => '正在刪除全部資料…';

  @override
  String get storageEraseAllDoneSnackbar => '已刪除全部資料，請重新啟動應用程式。';

  @override
  String get homeDrawerStorage => '釋放空間';

  @override
  String get helpStorageTitle => '釋放空間';

  @override
  String get helpStorageDesc =>
      '以圓餅圖查看NIARIM在裝置上占用的容量，以及NIARIM內部（專案、素材、已匯出檔案、自製筆刷/網點/印章/字型、快取、垃圾桶）的詳細佔比。可以清除快取、批次刪除所有專案中的未使用素材、清空垃圾桶、整理專案，或刪除全部資料（初始化）。';

  @override
  String get helpWidgetSettingsTitle => '主畫面小工具';

  @override
  String get helpWidgetSettingsDesc =>
      '可放在手機主畫面上的三種小工具（「啟動頁」／「創作作品」／「作品廣場」）設定。小工具本身需要長按主畫面才能加入，App 內沒有加入按鈕。三種小工具都可以從「跟隨應用程式主題」「選擇顏色」「選擇作品」中選擇外觀。「選擇顏色」可以指定背景色以及文字與圖示顏色。「選擇作品」會使用與「專案」分頁相同的排序、顯示方式、搜尋與我的最愛篩選，選好作品後還能在附播放控制項的預覽中選擇要顯示的確切影格。 主畫面小工具是Android版功能，Windows版沒有。';

  @override
  String get colorPickerImportPaletteTooltip => '匯入調色盤';

  @override
  String get colorPickerSharePaletteTooltip => '分享';

  @override
  String get colorPickerShareViaFile => '以檔案分享';

  @override
  String colorPickerShareFailedSnackbar(String error) {
    return '分享失敗：$error';
  }

  @override
  String get colorPickerShareViaQr => '以QR碼分享';

  @override
  String get qrShareTooLargeHint => '包含圖片或資料量過大的素材無法透過 QR 碼分享，請使用檔案分享。';

  @override
  String get colorPickerImportViaFile => '從檔案選擇';

  @override
  String colorPickerImportFailedSnackbar(String error) {
    return '匯入失敗：$error';
  }

  @override
  String get colorPickerImportViaQr => '貼上QR碼文字';

  @override
  String get qrImportFailedError => '匯入失敗，請確認文字是否正確。';

  @override
  String get qrImportHint => '請用標準相機應用程式掃描對方裝置上顯示的QR碼，然後將複製的文字貼到這裡。';

  @override
  String get qrImportFieldHint => '貼上掃描到的文字';

  @override
  String get qrImportPasteButton => '從剪貼簿貼上';

  @override
  String get qrImportSubmitButton => '匯入';

  @override
  String get qrShareHint => '用標準相機應用程式掃描此QR碼即可複製文字。請在對方裝置上使用「匯入」貼上複製的文字。';

  @override
  String get qrShareCopiedSnackbar => '已複製文字';

  @override
  String get qrShareCopyButton => '複製文字';

  @override
  String get toolbarItemBlur => '高斯模糊';

  @override
  String get toolbarItemMosaic => '馬賽克';

  @override
  String get toolbarFingerSubtoolWarp => '彎曲';

  @override
  String get brushSettingsEdgeJitterTitle => '邊緣暈染';

  @override
  String get filterNameInkPool => '積墨';

  @override
  String get filterInkPoolColor => '顏色';

  @override
  String get filterInkPoolRange => '範圍';

  @override
  String get filterInkPoolCenterWidth => '中央寬度';

  @override
  String get filterInkPoolMaxAngle => '最大角度';

  @override
  String get filterInkPoolMaxAngleHint =>
      '線條以此角度或更小角度相交的夾角內側會積墨（90°為銳角和直角，180°也包括鈍角）。';

  @override
  String filterInkPoolLayerNameSuffix(String name) {
    return '$name（積墨）';
  }

  @override
  String get filterCanvasEyedropperTooltip => '從畫布選取顏色';

  @override
  String get filterInkPoolEyedropperHint => '點擊畫布選擇積墨顏色';

  @override
  String get filterOutlineEyedropperHint => '點擊畫布選擇描邊顏色';

  @override
  String get filterNameAutoLineart => '自動線稿';

  @override
  String get filterAutoLineartRoughWidth => '草稿線寬';

  @override
  String get filterAutoLineartOutputWidth => '線稿寬度';

  @override
  String get filterAutoLineartTaperLength => '收筆長度';

  @override
  String get filterAutoLineartTaper => '起筆收筆';

  @override
  String get filterAutoLineartSmoothing => '平滑修正';

  @override
  String filterAutoLineartLayerNameSuffix(String name) {
    return '$name（自動線稿）';
  }

  @override
  String get customAutomationTitle => '自動操作';

  @override
  String get customAutomationAdd => '新增自動操作';

  @override
  String get customAutomationNewTitle => '新自動操作';

  @override
  String get customAutomationNameLabel => '名稱';

  @override
  String get customAutomationStartRecording => '開始記錄操作';

  @override
  String get customAutomationStopRecording => '停止記錄';

  @override
  String get customAutomationRunConfirmTitle => '要執行嗎？';

  @override
  String get customAutomationCurrentFrame => '在目前影格執行';

  @override
  String get customAutomationAllFrames => '在所有影格執行';

  @override
  String get customAutomationYes => '是';

  @override
  String get customAutomationNo => '否';

  @override
  String get customAutomationRenameTitle => '重新命名';

  @override
  String get customAutomationDeleteTitle => '刪除此自動操作嗎？';

  @override
  String get customAutomationImport => '匯入自動操作';

  @override
  String get customAutomationExport => '分享 / 匯出自動操作';

  @override
  String get customAutomationRerecord => '重新記錄';

  @override
  String get customAutomationImportInvalid => '無法匯入此自動操作檔案';

  @override
  String get customAutomationEmpty => '沒有已記錄的自動操作';

  @override
  String customAutomationStepCount(int count) {
    return '$count 個步驟';
  }

  @override
  String get customAutomationStopConfirmTitle => '要停止登錄此自動操作嗎？';

  @override
  String get customAutomationStopConfirmContinue => '繼續';

  @override
  String get customAutomationReviewHint => '儲存前可調整順序或刪除步驟';

  @override
  String get customAutomationNoRecordedSteps => '沒有記錄任何操作';

  @override
  String get customAutomationCanvasStep => '畫布操作';

  @override
  String get customAutomationTimelineStep => '時間軸操作';

  @override
  String get customAutomationBackToRecording => '返回記錄';

  @override
  String get customAutomationStopConfirmStop => '停止';

  @override
  String get filterNameVhsNoise => 'VHS 雜訊';

  @override
  String get filterNameMosaic => '馬賽克';

  @override
  String get filterNameGenericNoise => '雜訊';

  @override
  String get filterVhsNoiseStrength => '雜訊';

  @override
  String get filterVhsScanlineStrength => '掃描線';

  @override
  String get filterVhsColorBleed => '色彩溢出';

  @override
  String get filterVhsTracking => '追蹤抖動';

  @override
  String get timelineEffectTypeVhsNoise => 'VHS 雜訊';

  @override
  String get customAutomationSpecifiedFrames => '在指定影格執行';

  @override
  String get customAutomationFrameFrom => '開始影格';

  @override
  String get customAutomationFrameTo => '結束影格';

  @override
  String get customAutomationFrameRangeInvalid => '請輸入有效的影格範圍。';

  @override
  String get customAutomationRunAction => '執行';

  @override
  String get customAutomationFavoriteAction => '加入我的最愛';

  @override
  String get customAutomationUnfavoriteAction => '從我的最愛移除';

  @override
  String get brushSettingsStrokeSection => '筆觸';

  @override
  String get brushSettingsEffectsSection => '描邊、折疊與重複';

  @override
  String get brushSettingsPressureOnSection => '筆壓開啟';

  @override
  String get brushSettingsPressureOffSection => '筆壓關閉';

  @override
  String get brushSettingsWeakPressureLabel => '弱';

  @override
  String get brushSettingsStrongPressureLabel => '強';

  @override
  String get helpCustomAutomationTitle => '自訂自動操作（操作錄製）';

  @override
  String get helpCustomAutomationDesc =>
      '將在畫布或時間軸上進行的支援操作錄製為命名步驟，以便重複執行。從「自動操作」新增項目開始錄製，停止後可在檢查畫面調整步驟順序或刪除步驟，再進行儲存。已儲存的自動操作可以重新命名、重新錄製、刪除、僅篩選我的最愛，還能以JSON檔案匯出和匯入。僅包含畫布操作且全部錄製於同一影格的自動操作，可在執行時選擇目前影格、指定影格範圍或所有影格。時間軸自動操作以及跨越多個影格的錄製不會顯示影格範圍選項。 錄製·運行已儲存的自動操作需要Premium或有效的自動操作特典。特典到期後，已儲存的自動操作仍保留，但再次運行需要有效的特典。';

  @override
  String get tipsOfficialAutomationPresetsTitle => '依自己的畫面調整官方自動操作預設集';

  @override
  String get tipsOfficialAutomationPresetsDesc =>
      '「線稿製作（數位）」是將自動線稿到積墨的處理整合在一起的預設集。\n在確認畫面中可以調整步驟順序或刪除步驟，重新錄製時可以追加操作。\n編輯前先匯出設定，就能放心地恢復原始狀態。\n「線稿擷取（類比）」會依色調調整→二值化→依明度透明化的順序處理。\n「線稿顏色描線」會把下方的填色取到線稿中，再透過模糊、複製、合併和顏色描線調整，讓線條融入比相鄰填色更深的顏色。 官方預設也是自動操作，運行或編輯需要Premium或有效的自動操作特典。';

  @override
  String get tipsTexturePrismVhsTitle => '在複製圖層上嘗試質感、稜鏡和VHS';

  @override
  String get tipsTexturePrismVhsDesc =>
      '質感變換濾鏡可從極光全息、取樣金、鉑金銀、流光珍珠、極光粉彩或暗色彩虹開始，再調整亮度和飽和度。稜鏡用模糊量和虹彩方向製作光帶；VHS雜訊將雜訊、飽和度、亮度和對比度結合成舊磁帶效果。在複製圖層上逐一嘗試便於比較；將滿意的設定加入我的最愛可更快重複使用。質感變換的「自動立體」預設關閉，顏色隨原圖的明暗變化，陰影保持原樣；開啟後會依形狀自動加入立體感與陰影。';

  @override
  String get customAutomationExecutionFailed => '無法完成自動操作。請檢查設定與目標圖層。';

  @override
  String get brushLateralRepeat => '橫向重複';

  @override
  String get brushLateralRepeatCount => '重複數量';

  @override
  String get brushLateralRepeatSpacing => '橫向間距';

  @override
  String get brushOutline => '描邊';

  @override
  String get brushOutlineWidth => '描邊寬度';

  @override
  String get brushOutlineColor => '描邊顏色';

  @override
  String get brushOutlineColorPicker => '顏色選擇器';

  @override
  String get brushOutlineEyedropper => '滴管';

  @override
  String get brushOutlineKeepOverlap => '保持重疊';

  @override
  String get brushOutlineKeepOverlapHelp =>
      '開啟時，筆畫重疊處也會描邊。關閉時，重疊處既不描邊也不畫折返線，只描整體的外圍。';

  @override
  String get brushOutlineAccent => '強弱';

  @override
  String get brushOutlineAccentWidth => '頂點處的描邊寬度';

  @override
  String get brushOutlineAccentHelp =>
      '朝筆畫中每段曲線的頂點加粗描邊：曲線的起點和終點保持描邊寬度，到頂點逐漸變為此寬度（壓感和起收筆不會改變描邊的寬度，因此用它來表現描邊的強弱）。抬起筆時生效。';

  @override
  String get brushFold => '折疊模式';

  @override
  String get brushFoldCurveStart => '折返線的彎曲起點';

  @override
  String get brushFoldLength => '折返長度';

  @override
  String get brushFoldMode => '折疊類型';

  @override
  String get brushFoldModeWaveTopView => '波浪俯視';

  @override
  String get brushFoldModeWaveLowAngle => '波浪仰視';

  @override
  String get brushFoldModeCurlRight => '右捲';

  @override
  String get brushFoldModeCurlLeft => '左捲';

  @override
  String get brushFoldModeCrescent => '月牙捲';

  @override
  String get helpBrushFoldTitle => '筆刷折返';

  @override
  String get helpBrushFoldDesc =>
      '在筆刷設定中開啟「描邊」後即可使用「折疊模式」。關閉時與一般描邊筆的繪製完全相同。開啟後，描邊筆的線條本身會依照所畫筆畫的方向與彎曲而折疊、捲曲；它不會自動產生波浪。每個彎曲處都會出現一條從內側輪廓分出、彎曲後漸漸消失的折返線。若筆畫持續朝同一方向轉動，每轉270°會加入一條較含蓄的折返線。折疊類型有5種。「波浪俯視」讓先畫的一側在前，「波浪仰視」讓後畫的一側在前。「右捲」依照朝筆畫前進方向右側捲入的方式決定前後，「左捲」則朝左側；依據的是所畫方向而不是螢幕方向。「月牙捲」會沿著所畫的C形曲線整理成相連的月牙形。「折返長度」調整折返線的長度（與筆刷大小連動），「折返角度」調整跟隨筆畫彎曲的強度（50%時自然連動），「折返線的彎曲起點」調整材質看起來的厚度（0%時從分岔處立即彎曲）。描邊筆的筆壓以及入筆與收筆只改變包含描邊在內的整體形狀，描邊線的粗細與顏色都不會改變。關閉「描邊」中的「保持重疊」後，重疊的筆畫在交界處不描邊而連成一體（重疊處也不畫折返線），只描整體的外圍。開啟「描邊」中的「強弱」後，描邊線會朝筆畫中每段曲線的頂點變粗（曲線的起點和終點保持描邊寬度，到頂點逐漸變為「頂點處的描邊寬度」，抬起筆時生效）。';

  @override
  String get tipsBrushFoldTitle => '選擇頭髮折返時顯示在前的部分';

  @override
  String get tipsBrushFoldDesc =>
      '開啟描邊與折疊模式後，先用初始設定畫一條平緩的S形試試。要讓先畫的一側在前就選「波浪俯視」，讓後畫的一側在前則選「波浪仰視」。表現捲入時，比較朝前進方向右側捲的「右捲」與朝左側捲的「左捲」更容易決定。連續畫C形曲線時，用「月牙捲」整理月牙的連接。每種類型都使用你所畫的彎曲，直線不會自動變成波浪。折返線太短就調高「折返長度」，彎曲不足就調高「折返角度」，想讓頭髮或緞帶顯得更薄時就調高「折返線的彎曲起點」。關閉折疊模式即可回到一般筆畫。';

  @override
  String get tipsFourPanelBrushTitle => '四格漫畫筆刷×直線尺快速繪製分格';

  @override
  String get tipsFourPanelBrushDesc =>
      '四格漫畫筆刷沿筆畫排列細線方框。筆刷大小同時控制分格大小與間距。開啟直線尺即可畫出水平或垂直的整齊分格。';

  @override
  String get canvasSelectionReferenceWorkingLayer => '僅工作圖層';

  @override
  String get canvasSelectionReferenceVisibleLayers => '所有可見圖層';

  @override
  String get brushTipSettingsTitle => '筆尖與影像素材';

  @override
  String get brushTipShapeLabel => '筆尖形狀';

  @override
  String get brushTipRound => '圓形';

  @override
  String get brushTipSquare => '空心方形';

  @override
  String get brushTipHexagon => '六邊形';

  @override
  String get brushTipChain => '鏈環';

  @override
  String get brushTipBallChain => '珠鏈';

  @override
  String get brushTipRelativeSpacing => '間距隨粗細縮放';

  @override
  String get brushTipSpacingRatio => '間距／粗細';

  @override
  String get brushChainAspect => '鏈環縱橫比';

  @override
  String get brushChainThickness => '鏈環粗細';

  @override
  String get brushNibFlat => '扁平筆尖';

  @override
  String get brushNibAngle => '筆尖角度';

  @override
  String get brushImagesAdd => '新增影像';

  @override
  String get brushImageInkLabel => '影像繪製區域';

  @override
  String get brushImageInkDark => '深色部分';

  @override
  String get brushImageInkLight => '淺色部分';

  @override
  String get brushImageInkAlpha => '不透明部分';

  @override
  String get brushImageInkHelp => '以目前顏色繪製所選區域。可新增多張影像，每次筆畫切換素材。';

  @override
  String get brushImageOrderLabel => '素材切換';

  @override
  String get brushImageOrderRandom => '隨機';

  @override
  String get brushImageOrderSequential => '依順序';

  @override
  String get brushImageOrderRandomPerStamp => '每次落點隨機';

  @override
  String get brushImageMoveUp => '上移';

  @override
  String get brushImageMoveDown => '下移';

  @override
  String get brushImageRemove => '移除素材';

  @override
  String get filterNoiseStyle => '雜訊類型';

  @override
  String get filterNoiseColor => '彩色雜訊';

  @override
  String get filterNoiseSeed => '圖案種子';

  @override
  String get communityContentFilterTitle => '顯示篩選';

  @override
  String get communityNotificationSettingsTitle => '通知設定';

  @override
  String get communityHideGenerativeAiImageVideo => '隱藏包含生成式 AI 圖像或影片的作品';

  @override
  String get communityMutedWords => '隱藏標題關鍵字';

  @override
  String get communityMutedWordsHint => '隱藏標題中包含這些文字的作品（不檢查作者名稱和標籤）。請逐條新增或編輯。';

  @override
  String get communityMutedTags => '隱藏標籤';

  @override
  String get communityMutedTagsHint => '隱藏作品廣場中標籤相符的作品。請逐條新增標籤，無需輸入 #。';

  @override
  String get communityMuteAddNew => '新增';

  @override
  String get communityScrollToTop => '返回頂部';

  @override
  String get communityPostPeriodTitle => '投稿日期';

  @override
  String get communityDurationFilterTitle => '影片長度';

  @override
  String get communitySavedSearches => '已儲存的搜尋';

  @override
  String get communitySignInPromptTitle => '使用 Google 帳號登入';

  @override
  String get communitySignInPromptBody =>
      '發布和管理作品、追蹤創作者、收藏及檢舉內容需要連結 Google 帳號。';

  @override
  String get communitySignInPromptConnect => '連結 Google 帳號';

  @override
  String get communitySignInUnavailable => '無法使用 Google 登入，因此無法開始連結。';

  @override
  String get communitySaveSearch => '儲存目前搜尋';

  @override
  String get communitySavedSearchName => '搜尋名稱';

  @override
  String get communitySavedSearchLimit => '最多儲存10筆搜尋條件';

  @override
  String get communitySavedSearchEmpty => '沒有儲存的搜尋';

  @override
  String get communityDurationAny => '不限長度';

  @override
  String get communityDurationUpTo => 'N分鐘以內（滑桿）';

  @override
  String get communityDurationRange => 'N至N分鐘（數字輸入）';

  @override
  String communityDurationUpToMinutes(int count) {
    return '$count分鐘以內';
  }

  @override
  String get communityDurationMinimum => '最短（分鐘）';

  @override
  String get communityDurationMaximum => '最長（分鐘）';

  @override
  String get communityTagExactMatch => '搜尋詞完全相符（關閉後部分相符）';

  @override
  String get communityMinimumViews => '觀看次數';

  @override
  String get communityMinimumBookmarks => '收藏數';

  @override
  String get communityPostPeriodAll => '所有時間';

  @override
  String get communityPostPeriodToday => '今天';

  @override
  String get communityPostPeriodWeek => '本週';

  @override
  String get communityPostPeriodMonth => '本月';

  @override
  String get communityPostPeriodYear => '今年';

  @override
  String get communityPostPeriodCustom => '自訂日期';

  @override
  String get communityPostPeriodChooseRange => '選擇日期範圍';

  @override
  String get communityMutedAuthors => '已隱藏的創作者';

  @override
  String get communityMutedAuthorsEmpty => '沒有已隱藏的創作者';

  @override
  String get communityUnmuteAuthor => '重新顯示此創作者';

  @override
  String get communityMyWorksManagementHeading => '作品管理';

  @override
  String get communityWorkTagsTitle => '作品標籤管理';

  @override
  String get communityWorkTagsHint => '可新增、編輯或刪除標籤。鎖定後其他使用者無法修改。編輯或刪除前請先解鎖。';

  @override
  String get communityWorkEditTag => '編輯標籤';

  @override
  String get communityWorkTagChangeFailed => '無法變更標籤';

  @override
  String get communityWorkTagNgWordsTitle => '標籤封鎖詞';

  @override
  String communityWorkTagNgWordsHint(int max) {
    return '包括您本人在內，任何人都不能給這部作品新增包含已登記詞語的標籤，也不能透過改名變成這樣的標籤。登記時，已經新增的符合條件的標籤（包括已鎖定的）也會被移除。清單只對您顯示。每部作品最多$max個。';
  }

  @override
  String get communityWorkTagNgWordsEmpty => '沒有封鎖詞';

  @override
  String get communityAddTagNgWordButton => '新增封鎖詞';

  @override
  String get communityAddTagNgWordDialogTitle => '新增封鎖詞';

  @override
  String get communityAddTagNgWordDialogHint => '輸入不想出現在標籤中的詞語';

  @override
  String get communityRemoveTagNgWordTooltip => '刪除封鎖詞';

  @override
  String get communityRemoveTagNgWordConfirm => '真的要刪除這個封鎖詞嗎？';

  @override
  String get communityWorkTagNgWordChangeFailed => '無法變更封鎖詞';

  @override
  String get communityErrorTagNgWordBlocked => '這部作品不能使用該標籤。請換一個標籤。';

  @override
  String get communityErrorOperatorNgBlocked => '其中包含不能使用的表述。請修改內容。';

  @override
  String communityErrorTagNgWordLimitExceeded(int max) {
    return '每部作品最多可設定$max個標籤封鎖詞。';
  }

  @override
  String get communityContainsGenerativeAiImageVideo => '包含生成式 AI 圖像或影片';

  @override
  String get communityContainsGenerativeAiImageVideoHelp =>
      '作品中的圖像或影片使用生成式 AI 製作時請開啟。語音合成軟體不屬於此項範圍。';

  @override
  String get communityAiImageVideoUpdateFailed =>
      '無法變更「包含生成式 AI 圖像或影片」。請檢查網路連線後再試一次。';

  @override
  String get communityRetry => '重試';

  @override
  String get communityPlazaLoading => '正在載入作品…';

  @override
  String get communityPlazaLoadFailedTitle => '無法載入作品';

  @override
  String get communityPlazaLoadFailedBody => '請檢查網路後再試一次。';

  @override
  String get communityPlazaEmptyTitle => '還沒有作品';

  @override
  String get communityPlazaEmptyBody => '發佈用NIARIM製作的動畫後，作品會顯示在這裡。';

  @override
  String get communityReloadTooltip => '重新整理';

  @override
  String get communityGoogleSignInNotConfigured => '尚未連結 Google 帳號';

  @override
  String get communityGoogleAccountBusy => '正在處理其他Google帳號操作，請完成後再試一次。';

  @override
  String get communityMyWorksTitle => '我的投稿';

  @override
  String get communityMyWorksViewAuthorPage => '查看我的作品列表頁';

  @override
  String get communityMyWorksAccountRequired => '請連結 Google 帳戶後查看作品列表';

  @override
  String get communityMyWorksSettingsTitle => '作品設定';

  @override
  String get communityMyWorksPublishInNiarim => '在作品廣場公開';

  @override
  String get communityMyWorksOpenYoutubeStudio => '在 YouTube Studio 中管理影片';

  @override
  String get communityMyWorksYoutubeStudioHelp =>
      'YouTube 的標題、說明、公開範圍、縮圖等可在「YouTube 影片設定」中變更。影片的刪除與其他設定請在 YouTube Studio 中進行。YouTube 的公開範圍與是否在作品廣場公開相互獨立。但若在 YouTube 上刪除影片或將其設為私人，該作品也會從作品廣場中隱藏（在 YouTube Studio 中變更時通常在一天內）。在作品廣場公開的作品，在 YouTube 上恢復為公開或不公開列出後，會重新顯示在作品廣場中。在作品廣場公開的作品，若在 YouTube 上刪除其影片，該作品也會在幾天內從作品廣場中刪除，且無法復原。要將作品從作品廣場撤下，請關閉「在作品廣場公開」。';

  @override
  String get communityWorkYoutubeSettingsTitle => 'YouTube 影片設定';

  @override
  String get communityWorkYoutubeSettingsRowHelp =>
      '可變更 YouTube 的標題、說明、公開範圍、縮圖等。';

  @override
  String get communityWorkYoutubeSettingsNoPermission =>
      '無法變更此影片的設定。請使用發佈時的 Google 帳號登入，並在 Google 畫面上允許編輯 YouTube 影片。';

  @override
  String get communityWorkYoutubeSettingsNotFound =>
      '在 YouTube 上找不到此影片。請確認是否使用發佈時的 Google 帳號登入。';

  @override
  String get communityWorkYoutubeSettingsRejected =>
      'YouTube 未接受這些設定。請檢查標題、說明與發佈時間。';

  @override
  String communityWorkYoutubeSettingsQuota(String date, String time) {
    return '今天無法再變更 YouTube 設定。$date $time起可再次變更。';
  }

  @override
  String get communityWorkYoutubeSettingsLoadFailed => '無法從 YouTube 讀取影片設定。';

  @override
  String get communityWorkYoutubeSettingsSaveFailed => '無法將設定儲存到 YouTube，請重試。';

  @override
  String get communityWorkYoutubeSettingsSaved => '已儲存 YouTube 影片設定';

  @override
  String get communityWorkYoutubeSettingsSavedLater =>
      '已儲存 YouTube 影片設定。作品廣場將在一天內更新。';

  @override
  String get communityWorkYoutubeSettingsThumbnailFailed => '影片設定已儲存，但無法變更縮圖。';

  @override
  String get communityWorkYoutubeSettingsScheduleOnlyPrivate =>
      '只有在 YouTube 上從未公開過的私人影片才能指定發佈時間。';

  @override
  String get communityWorkYoutubeSettingsThumbnailNote =>
      '儲存後，所選圖片將成為 YouTube 縮圖。';

  @override
  String get communityMyWorksYoutubeOpenFailed => '無法開啟 YouTube Studio';

  @override
  String communityMyWorksOperationFailed(String reason) {
    return '操作失敗：$reason';
  }

  @override
  String get communityMyWorksBulkPublish => '批次公開';

  @override
  String get communityMyWorksBulkHide => '批次隱藏';

  @override
  String communityMyWorksBulkResult(int success, int failed) {
    return '完成：$success / 失敗：$failed';
  }

  @override
  String get communityMyWorksAccountNotConnected => '未連結Google帳號';

  @override
  String get communityMyWorksAddAccount => '連結 Google 帳號';

  @override
  String get communityMyWorksSwitchAccount => '切換或新增Google帳號';

  @override
  String get communityMyWorksLoading => '正在載入投稿…';

  @override
  String communityMyWorksLoadFailed(String reason) {
    return '無法載入我的投稿。$reason';
  }

  @override
  String communityAccountSwitchFailed(String reason) {
    return '無法切換Google帳號。$reason';
  }

  @override
  String communitySignInFailed(String reason) {
    return '無法使用Google帳號登入。$reason';
  }

  @override
  String get communityMyWorksDeletedCannotPublish =>
      '已從YouTube刪除的影片無法在作品廣場重新公開';

  @override
  String get communityMyWorksStatusDeletedOnYoutube => '已從YouTube刪除 • 無法重新公開';

  @override
  String get communityMyWorksStatusGoneOnYoutube =>
      '在YouTube上找不到 • 幾天後將從作品廣場消失';

  @override
  String get communityMyWorksGoneOnYoutubeNotice =>
      '在YouTube上找不到該影片。幾天後作品將從作品廣場消失。';

  @override
  String get communityMyWorksStatusYoutubePrivate =>
      '在作品廣場公開中 • 因YouTube影片設為私人，暫時隱藏';

  @override
  String get communityMyWorksStatusHiddenYoutubePrivate =>
      '在作品廣場非公開 • YouTube也設為私人';

  @override
  String get communityVisibilityPublishedBadge => '公開中';

  @override
  String communityYoutubeVideoIdLabel(String videoId) {
    return 'YouTube影片ID：$videoId';
  }

  @override
  String get communityPostTitleLabel => '標題';

  @override
  String get communityPostPickVideo => '選擇影片';

  @override
  String get communityPostVideoHint =>
      '可以從匯出到作品列表的影片中選擇。尚未匯出為影片的專案（包括共享專案）可以在這裡匯出。';

  @override
  String get communityPostChooseVideoTitle => '選擇要發佈的影片';

  @override
  String get communityPostExportedVideosHeading => '作品列表中的影片';

  @override
  String get communityPostNoExportedVideos =>
      '作品列表中沒有影片。使用「將專案匯出為影片」匯出後，會顯示在這裡。';

  @override
  String get communityPostExportProject => '將專案匯出為影片';

  @override
  String get communityPostExportProjectDesc => '匯出的影片也會保留在作品列表中';

  @override
  String get communityPostChooseProjectTitle => '選擇要匯出的專案';

  @override
  String get communityPostNoProjects => '沒有專案';

  @override
  String get exportUseForPost => '用這部影片發佈';

  @override
  String get exportForPostNote => '匯出的影片可以直接用於發佈。GIF無法上傳到YouTube，因此這裡無法選擇。';

  @override
  String get communityPostOrientationDetected => '已依影片的長寬比自動選擇';

  @override
  String get communityOrientationTitle => '畫面方向';

  @override
  String get communityOrientationHelp => '選擇作品在作品廣場的橫向或直向中顯示';

  @override
  String get communityPostOrientationDiffers => '與影片的長寬比不同';

  @override
  String get communityErrorOrientationNotSaved => '無法變更畫面方向。請稍後再試一次。';

  @override
  String get communityPostShowInPlaza => '在作品廣場公開';

  @override
  String get communityPostShowInPlazaHelp => '是否在作品廣場公開，與YouTube上的公開範圍分開管理。';

  @override
  String get communityPostUploadedHeading => '已上傳到YouTube';

  @override
  String communityPostUploadedAccount(String email) {
    return 'Google帳號：$email';
  }

  @override
  String get communityPostNoReupload => '重試時不會重新上傳影片。';

  @override
  String get communityPostDiscardPending => '取消在作品廣場登錄';

  @override
  String get communityPostDiscardPendingConfirm =>
      '待登錄的記錄和表單內容將被清除，你將無法在此繼續登錄此影片。已上傳的影片會保留在 YouTube 上。';

  @override
  String get communityPostPendingDiscarded => '已取消待處理的作品廣場登錄。YouTube上的影片並未刪除。';

  @override
  String get communityPostYoutubeSyntheticQuestion =>
      '影片是否含有需要向 YouTube 聲明的變造或合成內容，且看起來像真的一樣？';

  @override
  String get communityPostYoutubeSyntheticHelp =>
      '例如，讓真人看起來做了自己沒做過的事，或讓從未發生過的事件看起來像真的一樣。';

  @override
  String get communityPostYoutubeKidsQuestion => 'YouTube 觀看對象設定：這部影片是為兒童製作的嗎？';

  @override
  String get communityPostYoutubeKidsHelp => '如果兒童是這部影片的目標對象，請選擇「是」。';

  @override
  String get communityPostYoutubeDeclarationsRequired =>
      '請回答 YouTube 關於變造或合成內容及目標對象的兩個問題。';

  @override
  String get communityPostYoutubeDeclarationsStudio =>
      '你可以在 YouTube Studio 查看或變更已上傳影片的內容聲明和觀看對象設定。';

  @override
  String get communityPostSubmitUpload => '上傳到YouTube並發佈';

  @override
  String get communityPostSubmitRetry => '重試作品廣場登錄';

  @override
  String communityPostErrorLabel(String message) {
    return '錯誤：$message';
  }

  @override
  String communityPostDoneSnackbar(String videoId) {
    return '已發佈（YouTube影片ID：$videoId）';
  }

  @override
  String communityPostRecoveredSnackbar(String videoId) {
    return '已復原已發佈的作品（YouTube影片ID：$videoId）';
  }

  @override
  String get communityPostStatusPendingRestored =>
      '上次已上傳到YouTube的影片仍保留。可以只重試作品廣場登錄。';

  @override
  String get communityPostStatusPendingUnavailable =>
      '待處理的YouTube影片已被刪除或找不到，無法復原。請選擇新的影片。';

  @override
  String get communityPostStatusRecovered => '已復原已發佈的作品';

  @override
  String get communityPostStatusCompleted => '發佈完成';

  @override
  String get communityPostStatusCheckingAccount => '正在確認Google帳號…';

  @override
  String get communityPostStatusCheckingRegistration => '正在確認作品廣場登錄狀態…';

  @override
  String get communityPostStatusSyncingAiFlag =>
      '正在同步已發佈作品的「包含生成式 AI 圖像或影片」設定…';

  @override
  String get communityPostStatusSyncingVisibility => '正在同步已發佈作品的公開狀態…';

  @override
  String get communityPostStatusUploading => '正在上傳到YouTube…';

  @override
  String get communityPostCancelUpload => '取消上傳';

  @override
  String get communityPostKeepUploading => '繼續上傳';

  @override
  String get communityPostCancelUploadConfirm => '要取消上傳嗎？輸入的內容會保留在此畫面。';

  @override
  String get communityPostStatusUploadCancelled =>
      '已取消上傳。如果上傳即將完成，請先在 YouTube Studio 中確認影片，再重試。';

  @override
  String get communityPostStatusRegistering => '已上傳到YouTube。正在登錄到作品廣場…';

  @override
  String get communityPostStatusUploadFailed => '上傳失敗';

  @override
  String get communityPostStatusRegistrationRetryable =>
      '影片已保存在YouTube上。可以只重試作品廣場登錄。';

  @override
  String get communityPostStatusRegistrationClosed =>
      '此影片無法在作品廣場登錄。已上傳的影片仍保留在YouTube上。取消登錄後即可選擇新的影片。';

  @override
  String get communityPostErrorNoVideo => '請選擇要發佈的影片';

  @override
  String get communityPostErrorNoTitle => '請輸入標題';

  @override
  String get communityPostErrorServerNotConfigured => '由於未設定作品廣場的伺服器，無法發佈';

  @override
  String get communityPostErrorPendingVideoUnavailable =>
      '找不到YouTube影片。無法重試此影片的作品廣場登錄。';

  @override
  String communityPostErrorUploadedByAccount(String email) {
    return '此影片是以$email上傳的。請切換到該Google帳號後，再重試作品廣場登錄。';
  }

  @override
  String get communityPostErrorUploadedByAnotherAccount =>
      '此影片是以其他Google帳號上傳的。請切換到該帳號後，再重試作品廣場登錄。';

  @override
  String communityPostErrorAccountChanged(String email) {
    return '處理過程中Google帳號已切換。請切換回$email後再試一次。';
  }

  @override
  String get communityPostErrorYoutubePermission => '無法取得發佈到YouTube的權限';

  @override
  String get communityPostErrorNoVideoId => '未能從YouTube取得影片ID';

  @override
  String get communityShortsEndBehaviorTooltip => '播放結束時的操作';

  @override
  String get communityShortsEndBehaviorLoop => '循環播放目前的影片';

  @override
  String get communityShortsEndBehaviorAutoAdvance => '自動捲動到下一部影片';

  @override
  String get communityErrorNetwork => '無法連線。請檢查網路連線後再試一次。';

  @override
  String get communityErrorSignInRequired => '需要使用Google帳號登入。請重新登入後再試一次。';

  @override
  String get communityErrorForbidden => '你沒有執行此操作的權限。';

  @override
  String get communityErrorNotFound => '找不到對象，可能已被刪除。';

  @override
  String get communityErrorRateLimited => '請求過於頻繁。請稍候再試一次。';

  @override
  String get apiErrorTooManyActions => '操作過於頻繁。請稍候再試一次。';

  @override
  String get communityErrorServer => '伺服器發生問題。請稍後再試一次。';

  @override
  String get communityErrorGeneric => '發生問題。請再試一次。';

  @override
  String get fileFailureReasonAccess => '無法讀寫檔案';

  @override
  String get fileFailureReasonFormat => '檔案格式不對或已損壞';

  @override
  String get fileFailureReasonOther => '發生了意外的問題';

  @override
  String get fileFailureReasonEncoding => '此裝置不具備編碼影片所需的功能';

  @override
  String communityErrorTagLimitExceeded(int max) {
    return '每件作品最多可新增$max個標籤。';
  }

  @override
  String get communityErrorTagTooLong => '標籤過長。請縮短後再試一次。';

  @override
  String get communityErrorTagUpdateConflict => '其他人同時變更了標籤。請再試一次。';

  @override
  String get communityErrorWorkChanged => '作品已被其他操作更新。請再試一次。';

  @override
  String get communityErrorVideoNotFound => '找不到YouTube影片。';

  @override
  String get communityErrorVideoNotRecent => '作品廣場只能登錄剛上傳的影片。';

  @override
  String get communityErrorVideoAgeRestricted =>
      '這部影片在 YouTube 上設有年齡限制，因此無法發佈到作品廣場。';

  @override
  String get communityErrorVideoAlreadyRegistered => '此影片已由其他使用者登錄到作品廣場。';

  @override
  String get communityErrorWorkDeleted => '此影片已從作品廣場刪除，無法重新登錄。';

  @override
  String get communityErrorVideoRegistrationConflict =>
      '另一個請求正在同時登錄此影片。請重新整理我的投稿後再試一次。';

  @override
  String communityErrorPostQuotaUntil(String date, String time) {
    return '已達到每日發佈上限。$date $time起可再次發佈。';
  }

  @override
  String get communityErrorPostingSuspended =>
      '由於多次發布違反使用條款的內容，你在作品廣場的發布功能已被停用。如有異議，請透過聯絡表單或電子郵件（support@miranima-studio.com）與我們聯繫。';

  @override
  String get communityErrorSignInCanceled => '已取消登入。';

  @override
  String get communityErrorGoogleSignIn => '無法完成Google登入。請再試一次。';

  @override
  String get communityErrorYoutubeUpload => '上傳到YouTube失敗。請檢查網路連線後再試一次。';

  @override
  String get communityErrorYoutubeThumbnail =>
      '無法在YouTube上設定縮圖。請選擇其他圖片，或使用自動縮圖。';

  @override
  String get communityErrorVideoFile => '無法讀取影片檔案。請重新選擇影片。';

  @override
  String get communityErrorUnsupported => '此裝置不支援該操作。';

  @override
  String get canvasLassoSnapToLines => '吸附到線條';

  @override
  String get canvasLassoGapTolerance => '線條間隙容差';

  @override
  String get filterBackToList => '返回濾鏡列表';

  @override
  String get filterPanelCollapse => '收合面板';

  @override
  String get filterPanelExpand => '展開面板';

  @override
  String get customAutomationShowAll => '顯示全部';

  @override
  String get customAutomationFavoritesOnly => '僅顯示我的最愛';

  @override
  String get customAutomationBuiltinDraftToLineart => '線稿製作（數位）';

  @override
  String get customAutomationBuiltinAnalogLineart => '線稿擷取（類比）';

  @override
  String get customAutomationBuiltinLineartColorTrace => '線稿顏色描線';

  @override
  String customAutomationStepFrame(int frame) {
    return '移至第 $frame 影格';
  }

  @override
  String get customAutomationStepAddFrame => '新增影格';

  @override
  String customAutomationStepBrushSize(String size) {
    return '筆刷粗細 ${size}px';
  }

  @override
  String customAutomationStepBrushOpacity(int opacity) {
    return '筆刷不透明度 $opacity%';
  }

  @override
  String customAutomationStepToolStrength(int value) {
    return '工具強度 $value';
  }

  @override
  String customAutomationStepTool(String tool) {
    return '工具：$tool';
  }

  @override
  String customAutomationStepColor(String color) {
    return '繪圖顏色 $color';
  }

  @override
  String customAutomationStepFilter(String name) {
    return '套用濾鏡：$name';
  }

  @override
  String get customAutomationStepColorsBelowClipped => '將下方填色剪裁到線稿';

  @override
  String get customAutomationStepDuplicateLayer => '複製圖層';

  @override
  String get customAutomationStepMergeDown => '與下方圖層合併';

  @override
  String get customAutomationStepColorTraceAdjust => '顏色描線調整';

  @override
  String get customAutomationStepVisibleComposite => '以所有可見圖層在頂部新增圖層';

  @override
  String get brushFoldAngle => '折返角度';

  @override
  String get brushFoldModeHelp => '選擇沿筆畫折疊的方式。';

  @override
  String get brushFoldLengthHelp => '調整折疊延伸的長度。與筆刷大小連動。';

  @override
  String get brushFoldAngleHelp => '調整折疊相對於筆畫彎曲的強度。50%時與筆畫彎曲自然連動。';

  @override
  String get brushFoldDepartureAngle => '折返線的出發角度';

  @override
  String get brushFoldDepartureAngleHelp => '0°時沿輪廓方向延伸，正值使線條向內傾斜，負值使線條向外傾斜。';

  @override
  String get brushFoldCurveStartHelp => '調整折返線開始彎曲的位置。0%時從起點彎曲，100%時保持直線。';

  @override
  String get filterAutoLineartAddPointTooltip => '新增控制點';

  @override
  String get filterAutoLineartDeletePointTooltip => '刪除控制點';

  @override
  String get filterAutoLineartDeletePointConfirm => '要刪除此控制點嗎？';

  @override
  String get filterPrismDescription => '將參考圖層的不透明區域分成6份著色 → 高斯模糊 → 線性加亮';

  @override
  String get filterPrismBlurAmount => '模糊量';

  @override
  String get filterPrismColorDirection => '色彩方向';

  @override
  String get filterFisheyeRadius => '半徑';

  @override
  String get filterNameSphereShading => '球體陰影';

  @override
  String get filterSphereModeSeparate => '陰影和光分開';

  @override
  String get filterSphereModeCombined => '合併為一種';

  @override
  String get filterSphereCombinedHint =>
      '用一種混合模式疊加從陰影色到光色的漸層。使用實光時，比中灰暗的顏色會變暗，比中灰亮的顏色會變亮。';

  @override
  String get filterSphereShadowColor => '陰影色';

  @override
  String get filterSphereLightColor => '光色';

  @override
  String get filterSphereShadowBlend => '陰影的混合模式';

  @override
  String get filterSphereLightBlend => '光的混合模式';

  @override
  String get filterSphereBlend => '混合模式';

  @override
  String get filterSphereLightX => '光的位置 X';

  @override
  String get filterSphereLightY => '光的位置 Y';

  @override
  String get filterSphereLightWidth => '光的大小 X';

  @override
  String get filterSphereLightHeight => '光的大小 Y';

  @override
  String get filterSphereLightBlur => '光側模糊';

  @override
  String get filterSphereShadowBlur => '陰影側模糊';

  @override
  String get filterSphereCanvasHint =>
      '拖曳畫布上的＋可移動光，拖曳圓形控點可改變大小。陰影和光只會加在已繪製的地方。';

  @override
  String get filterNameWatercolorBorder => '水彩邊界';

  @override
  String get filterWatercolorBorderRange => '範圍';

  @override
  String get filterWatercolorBorderBlur => '模糊寬度';

  @override
  String get filterWatercolorBorderDarken => '邊緣濃度';

  @override
  String get filterWatercolorBorderColorEdges => '顏色交界處也添加';

  @override
  String get filterWatercolorBorderHint =>
      '顏色只聚集在塗色區域的邊緣並加深，就像乾了的水彩（直接繪製在作業圖層上，邊緣以內保持塗色時的樣子）。範圍：從邊緣向內加深到哪裡。邊緣濃度：邊緣聚集的顏色有多濃。模糊寬度：濃淡過渡有多平滑。';

  @override
  String get filterNameMonitor => '螢幕風格';

  @override
  String get filterMonitorSize => '像素大小';

  @override
  String get filterMonitorDistance => '觀看距離';

  @override
  String get filterMonitorGlow => '光暈';

  @override
  String get filterMonitorVignette => '暗角';

  @override
  String get filterMonitorFlicker => '閃爍';

  @override
  String get filterMonitorHint =>
      '讓畫面看起來像隔著螢幕觀看。像素大小：較小時為電腦螢幕或電視的細密像素，較大時為演唱會現場大型LED螢幕的圓形光點。觀看距離：近時光點與間隙清晰可見，顏色分成紅、綠、藍；遠時光點融為一體，明亮處的光擴散得更廣。光暈：明亮處的光擴散的程度。暗角：四角變暗的程度。';

  @override
  String get filterMonitorFlickerHint => '明亮的光帶緩緩流過畫面，亮度輕微閃動。同一影格的畫面始終相同。';

  @override
  String get filterNameValue => '明度對齊';

  @override
  String get filterValueTargetLuminance => '基準輝度';

  @override
  String get filterValueAmount => '套用量';

  @override
  String get filterValueDescription =>
      '盡可能保留色相與色彩，將整幅畫的輝度對齊至所設定的基準輝度。降低套用量會保留更多原來的輝度，飽和度可以調整色彩的濃淡。';

  @override
  String get filterFisheyeCanvasHint => '拖曳畫布上的＋可移動中心，拖曳圓上的圓形控點可改變半徑。';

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
  String get filterBgBlendAutoLight => '自動估計光源方向';

  @override
  String get filterBgBlendStrength => '融合強度';

  @override
  String get filterBgBlendLightStrength => '主光源強度';

  @override
  String get filterBgBlendShadowStrength => '陰影強度';

  @override
  String get filterBgBlendAmbient => '環境光';

  @override
  String get filterBgBlendBounce => '下方反射光';

  @override
  String get filterBgBlendColorSpill => '局部串色';

  @override
  String get filterBgBlendSoftness => '光線柔和度';

  @override
  String get filterBgBlendSecondary => '輔助光源';

  @override
  String get filterBgBlendMaterialProtection => '材質保護';

  @override
  String get filterBgBlendToneMatch => '匹配背景的明暗與色調';

  @override
  String get filterBgBlendSamplingBand => '環境取樣帶';

  @override
  String get canvasAutofillCheckView => '自動上色檢查顯示';

  @override
  String get canvasAutofillCheckNormal => '正常顯示';

  @override
  String get canvasAutofillCheckParts => '檢查部件區分';

  @override
  String get canvasAutofillCheckSilhouette => '檢查剪影';

  @override
  String get canvasBackgroundColorChoices => '白 / 透明 / 其他顏色';

  @override
  String get canvasBackgroundColorHiddenWhileTransparent =>
      '畫布以透明顯示時，背景色不會出現在畫布上（匯出時仍會使用）';

  @override
  String get canvasBackgroundTransparent => '透明';

  @override
  String get backgroundColorOther => '其他顏色';

  @override
  String get canvasTimelineModeTooltip => '時間軸模式';

  @override
  String get startupFailedTitle => '無法啟動 NIARIM';

  @override
  String get startupFailedBody =>
      '已儲存的作品和設定都完好無缺。請再試一次。如果問題持續發生，請複製詳細資訊並告知開發者。';

  @override
  String get startupFailedRetry => '再試一次';

  @override
  String get startupFailedRetrying => '正在啟動…';

  @override
  String get startupFailedCopyDetails => '複製詳細資訊';

  @override
  String get startupFailedDetailsCopied => '已複製詳細資訊';

  @override
  String get startupFailedDetails => '詳細資訊';

  @override
  String get errorViewTitle => '顯示此部分時發生錯誤';

  @override
  String get errorViewBody => '編輯中的資料已保留。請返回上一個畫面後再試一次。將以下內容告知開發者，有助於找出原因。';

  @override
  String get homeWorksLoadFailed => '無法載入匯出的作品';

  @override
  String get newProjectCreating => '正在建立…';

  @override
  String get newProjectCreateFailed => '無法儲存專案。請檢查儲存空間與儲存位置，然後再試一次。';

  @override
  String get communityCreatorLabel => '作者';

  @override
  String get communityThresholdAny => '不限';

  @override
  String communityMinimumViewsOption(String count) {
    return '至少 $count 次觀看';
  }

  @override
  String communityMinimumBookmarksOption(String count) {
    return '至少 $count 個收藏';
  }

  @override
  String get communityTileSize => '作品卡片大小';

  @override
  String get communityMutedWordsEmpty => '沒有隱藏的關鍵字';

  @override
  String get communityMutedTagsEmpty => '沒有隱藏的標籤';

  @override
  String get communityMuteShort => '隱藏';

  @override
  String get communityMuteConfirmTitle => '要隱藏這位使用者嗎？';

  @override
  String get communityMuteConfirmBody => '將不再顯示這位使用者的作品。';

  @override
  String get communityMuteConfirmAction => '隱藏';

  @override
  String get communityUnmuteConfirmTitle => '要重新顯示這位使用者嗎？';

  @override
  String get communityUnmuteConfirmAction => '重新顯示';

  @override
  String get communityMuteNo => '否';

  @override
  String get communityMuteDone => '已隱藏這位使用者';

  @override
  String get communityUnmuteDone => '已重新顯示這位使用者';

  @override
  String communityFollowerMilestone(String count) {
    return '追蹤者達到 $count 人';
  }

  @override
  String communityBookmarkMilestone(String title, String count) {
    return '作品《$title》的收藏達到 $count 個';
  }

  @override
  String communityNoticeRankingPlaced(
    String title,
    String period,
    String side,
    int place,
  ) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'daily': '每日',
      'weekly': '每週',
      'monthly': '月度',
      'other': '年度',
    });
    String _temp1 = intl.Intl.selectLogic(side, {
      'portrait': '直向',
      'other': '橫向',
    });
    return '作品《$title》在$_temp0排行榜（$_temp1）中獲得第$place名';
  }

  @override
  String communityNoticeRankingPlacedNoTitle(
    String period,
    String side,
    int place,
  ) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'daily': '每日',
      'weekly': '每週',
      'monthly': '月度',
      'other': '年度',
    });
    String _temp1 = intl.Intl.selectLogic(side, {
      'portrait': '直向',
      'other': '橫向',
    });
    return '你的作品在$_temp0排行榜（$_temp1）中獲得第$place名';
  }

  @override
  String get communityNoticeRankingPlacedGeneric => '你的作品已進入排行榜';

  @override
  String get communityPushRankingLabel => '排行榜上榜通知';

  @override
  String get communitySearchHistory => '搜尋紀錄';

  @override
  String get communitySearchHistoryEmpty => '尚無搜尋紀錄';

  @override
  String get communityDeleteSavedSearchConfirm => '要刪除這個已儲存的搜尋條件嗎？';

  @override
  String get communitySortLabel => '排序';

  @override
  String get homeTrashOperationFailed => '無法完成操作。請檢查儲存空間後重試。';

  @override
  String get homeTrashWorking => '處理中…';

  @override
  String get commonShowExplanation => '顯示說明';

  @override
  String get homeViewModeTooltip => '顯示方式和大小';

  @override
  String homeMovedToTrashSnackbar(int count) {
    return '已將$count項移至垃圾桶';
  }

  @override
  String get homeUndoAction => '復原';

  @override
  String homeTrashMoveUndone(int count) {
    return '已從垃圾桶還原$count項';
  }

  @override
  String homeCutSnackbar(int count) {
    return '已剪下$count項。開啟目標位置後，點按畫面底部工具列的貼上。';
  }

  @override
  String homeCopiedSnackbar(int count) {
    return '已複製$count項。開啟要貼上的位置後，點按畫面底部工具列的貼上。';
  }

  @override
  String homePastedSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已貼上$count項。',
    );
    return '$_temp0';
  }

  @override
  String homePasteUndoneToTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已復原貼上。複製的$count項已移至垃圾桶。',
    );
    return '$_temp0';
  }

  @override
  String homePasteUndoneMovedBack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已復原貼上，$count項已移回原位置。',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedIntoSelf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count個資料夾無法移入自身或其子資料夾，已保留為剪下狀態。',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count項因原作品或資料夾已不存在（已移至垃圾桶或已刪除）而無法貼上。',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedFavorite(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count項是我的最愛中的作品或資料夾（或含有它們的資料夾），因此未移至垃圾桶。請先從我的最愛中移除，再重新貼上。',
    );
    return '$_temp0';
  }

  @override
  String get homePasteToTrashKeepsFavorites =>
      '以下是我的最愛中的作品或資料夾（或含有它們的資料夾），因此不會移至垃圾桶：';

  @override
  String get homeTrashFolderHoldsFavorite =>
      '含有我的最愛中作品或資料夾的資料夾無法移至垃圾桶。請先將其中的項目從我的最愛中移除。';

  @override
  String homePasteSkippedFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count項未能貼上。請檢查儲存空間後重試。',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedPartial(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count項只貼上了一部分。請檢查清單後再試一次。',
    );
    return '$_temp0';
  }

  @override
  String get homeCutPendingHint => '已剪下（等待貼上）';

  @override
  String projectDuplicateName(String name) {
    return '$name（副本）';
  }

  @override
  String projectDuplicateNameNumbered(String name, int number) {
    return '$name（副本 $number）';
  }

  @override
  String projectDuplicatedSnackbar(String name) {
    return '已建立副本：$name';
  }

  @override
  String get homeSelectionOneAtATime => '在此分頁中，一次只能剪下或複製一項。請只選擇一項。';

  @override
  String homeTrashCutUnavailable(String restore) {
    return '垃圾桶中的項目無法剪下。要將項目放回原位置，請點擊「$restore」。';
  }

  @override
  String get homeTrashCopyOneAtATime => '在垃圾桶中，一次只能複製一項。請只選擇一項。';

  @override
  String get homeShareFileNameTaken => '已有同名的共享檔案。請換一個名稱。';

  @override
  String get homeShareFileRenameFailed => '無法重新命名。請再試一次。';

  @override
  String get homeWorkFileNameTaken => '已有同名的作品檔案。請換一個名稱。';

  @override
  String get homeDrawerTutorial => '使用方法';

  @override
  String get themeColorAccentText => '強調文字與圖示顏色';

  @override
  String get projectDetailNotFoundBackToList => '前往專案列表';

  @override
  String projectListNoMatchTitle(String query) {
    return '沒有與「$query」相符的作品';
  }

  @override
  String get projectListNoMatchNameHint => '正在所有資料夾中依名稱搜尋，不區分大小寫與全形半形。';

  @override
  String get projectListNoMatchTagHint => '正在所有資料夾中依作品標籤搜尋。';

  @override
  String get projectListClearSearch => '清除搜尋';

  @override
  String get projectListNoFavoritesTitle => '這裡沒有我的最愛';

  @override
  String get projectListNoFavoritesHint => '在作品或資料夾的選單中選擇「加入最愛」，即可顯示在這裡。';

  @override
  String get projectListShowAll => '顯示全部';

  @override
  String get projectListEmptyFolderTitle => '此資料夾是空的';

  @override
  String projectListNoFavoriteMatchTitle(String query) {
    return '我的最愛中沒有與「$query」相符的項目';
  }

  @override
  String get projectListNoFavoritesInFolderTitle => '此資料夾中沒有我的最愛';

  @override
  String get projectListNoFavoritesOutsideFoldersTitle => '資料夾外沒有我的最愛';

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

    return '$dateString 建立';
  }

  @override
  String projectListInFolder(String path) {
    return '位於：$path';
  }

  @override
  String get homeProjectsLoadFailed => '無法載入專案';

  @override
  String get homeOutgoingSharesLoadFailed => '無法載入已建立的共享檔案';

  @override
  String get settingsErrorLogTitle => '錯誤記錄';

  @override
  String get settingsErrorLogSubtitle => '回報問題時，可以查看並複製應用程式中發生的錯誤';

  @override
  String get errorLogHint => '依新到舊的順序顯示開啟應用程式後發生的最多20筆錯誤。電子郵件地址與登入資訊已隱藏。';

  @override
  String savedListUnreadableNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count個已儲存的項目無法讀取。原始資料已保留，下次啟動時會再次嘗試讀取。',
    );
    return '$_temp0';
  }

  @override
  String get errorLogEmpty => '沒有記錄到錯誤';

  @override
  String get errorLogCopyAll => '全部複製';

  @override
  String get errorLogCopied => '已複製錯誤記錄';

  @override
  String get errorLogClear => '清除記錄';

  @override
  String get errorLogCleared => '已清除錯誤記錄';

  @override
  String get tutorialSkip => '略過';

  @override
  String get tutorialNext => '下一步';

  @override
  String tutorialPageIndicator(int current, int total) {
    return '第$current頁，共$total頁';
  }

  @override
  String get tutorialPage1Title => '歡迎使用 NIARIM';

  @override
  String get tutorialPage1Step1 => '在「影格」上畫一張圖。';

  @override
  String get tutorialPage1Step2 => '繼續新增影格，每次讓畫面稍微動一點。';

  @override
  String get tutorialPage1Step3 => '連續播放就成了動畫，還可以匯出為影片。';

  @override
  String get tutorialPage2Title => '建立專案';

  @override
  String get tutorialPage2Step1 => '按下主頁的＋按鈕';

  @override
  String get tutorialPage2Step2 => '選擇「新增專案」，設定名稱和尺寸後點選「建立」。';

  @override
  String get tutorialPage2Step3 => '建立的專案會顯示在「專案」中。點選專案，再點選「開始編輯」即可繼續繪製。';

  @override
  String get tutorialPage3Title => '在畫布上繪畫';

  @override
  String get tutorialPage3Step1 => '在工具列中選擇筆、橡皮、填充等工具';

  @override
  String get tutorialPage3Step2 => '點選顏色圓圈即可變更繪畫顏色。';

  @override
  String get tutorialPage3Step3 => '用復原·重做按鈕可後退或前進操作';

  @override
  String get tutorialPage4Title => '新增影格讓畫面動起來';

  @override
  String get tutorialPage4Step1 => '在影格列表中可知道正在繪製哪一影格';

  @override
  String get tutorialPage4Step2 => '點選 + 新增下一個影格，稍微移動後再畫。';

  @override
  String get tutorialPage4Step3 => '打開「洋蔥皮」後，可淡淡疊加看到前一影格';

  @override
  String get tutorialPage5Title => '播放並匯出';

  @override
  String get tutorialPage5Step1 => '用時間軸按鈕打開時間軸';

  @override
  String get tutorialPage5Step2 => '點選播放按鈕確認動作。';

  @override
  String get tutorialPage5Step3 => '透過「匯出」儲存或分享為影片或 GIF。';

  @override
  String get tutorialPage6Title => '遇到問題時';

  @override
  String get tutorialPage6Step1 => '在主頁選單「使用方法」中的「說明」裡可搜尋功能說明';

  @override
  String get tutorialPage6Step2 => '第一次使用某項功能時會顯示簡短說明。';

  @override
  String get tutorialPage6Step3 => '本使用方法可隨時從主頁選單「使用方法」中的「查看使用方法」重看';

  @override
  String get helpTutorialSubtitle => '開啟圖文指南';

  @override
  String get settingsTipsResetTitle => '重新顯示功能說明';

  @override
  String get settingsTipsResetSubtitle => '下次使用各功能時再次顯示簡短說明';

  @override
  String get settingsTipsResetDone => '下次使用各功能時將再次顯示說明';

  @override
  String get helpTutorialButton => '查看使用方法';

  @override
  String get projectListTrashFolderConfirmTitle => '要將資料夾移至垃圾桶嗎？';

  @override
  String homeFolderMovedToTrashSnackbar(String name) {
    return '已將「$name」移至垃圾桶';
  }

  @override
  String homeRestoredFromTrashSnackbar(String name) {
    return '已將「$name」從垃圾桶還原';
  }

  @override
  String homeRestoredFromTrashCount(int count) {
    return '已將$count項從垃圾桶還原';
  }

  @override
  String homeMoveToTrashFolderContents(String contents) {
    return '資料夾中的$contents也會一併移動。';
  }

  @override
  String get homeMoveToTrashUnreadNote => '如果資料夾中有無法載入的專案，載入後會移入垃圾桶中的該資料夾。';

  @override
  String homeTrashFolderPermanentDeleteBody(String name) {
    return '將永久刪除「$name」。此操作無法復原。';
  }

  @override
  String homeFolderContents(int projects, int folders) {
    String _temp0 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: '和$folders個資料夾',
      zero: '',
    );
    String _temp1 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: '$folders個資料夾',
      zero: '空',
    );
    String _temp2 = intl.Intl.pluralLogic(
      projects,
      locale: localeName,
      other: '$projects個專案$_temp0',
      zero: '$_temp1',
    );
    return '$_temp2';
  }

  @override
  String homeTrashFolderPermanentDeleteContents(String contents) {
    return '資料夾中的$contents也會一併刪除。';
  }

  @override
  String newProjectNumberRangeError(int min, int max) {
    return '請輸入$min到$max之間的數字';
  }

  @override
  String get pcViewFit => '符合視窗';

  @override
  String pcStatusFrame(int current, int total) {
    return '影格 $current/$total';
  }

  @override
  String pcStatusFps(int fps) {
    return '$fps fps';
  }

  @override
  String get communityChannelRefreshButton => '更新 YouTube 名稱和頭像（每日一次）';

  @override
  String get communityChannelRefreshSuccess => 'YouTube 名稱和頭像已更新';

  @override
  String get communityChannelRefreshNoToken => '需要 YouTube 授權';

  @override
  String get communityChannelRefreshUnavailable => '請先登入並連線伺服器';

  @override
  String communityChannelRefreshFailed(String error) {
    return '無法更新 YouTube 頻道資訊：$error';
  }

  @override
  String get communityPlazaMuteWork => '隱藏此作品';

  @override
  String get communityPlazaUnmuteWork => '重新顯示此作品';

  @override
  String get communityPlazaMutedPlaceholder => '此作品已隱藏';

  @override
  String get communityPlazaUnmuteQuestion => '要永久重新顯示此作品嗎？';

  @override
  String get communityPlazaUnmuteAlways => '永久顯示';

  @override
  String get communityPlazaUnmuteTemporary => '暫時顯示';

  @override
  String get communityPlazaMuteSettings => '隱藏設定';

  @override
  String get communityPlazaPartialHint => '※關閉時使用部分相符搜尋';

  @override
  String get communityPlazaDeleteHistory => '要刪除這筆搜尋紀錄嗎？';

  @override
  String get communityPlazaLocalData => '裝置本機資料';

  @override
  String get communityPlazaExactTitle => '搜尋詞完全相符';

  @override
  String get communityPlazaUnavailablePlaceholder => '無法顯示此作品';

  @override
  String get communityPlazaUnavailableNote => '原因為刪除、設為私人或封鎖之一';

  @override
  String get communityWorkDetailBlockedReadOnlyNote => '已封鎖使用者的作品。解除封鎖前只能觀看。';

  @override
  String get communityPlazaBlockedPlaceholder => '已封鎖使用者的作品';

  @override
  String get communityPlazaBlockedRevealQuestion => '要顯示這件已封鎖使用者的作品嗎？';

  @override
  String get communityPlazaBlockedRevealNote => '暫時顯示不會解除封鎖。可以開啟作品，但無法收藏、追蹤等。';

  @override
  String get communityPlazaBlockedRevealTemporary => '暫時顯示';

  @override
  String get communityPlazaSearchTab => '搜尋';

  @override
  String get communityPlazaMutePrivacyNotice => '※隱藏後不會通知對方。';

  @override
  String get communityPostVisibilityHeading => 'YouTube 公開範圍';

  @override
  String get communityPostVisibilityUnlistedTitle =>
      '發佈至 NIARIM（YouTube 不公開列出）';

  @override
  String get communityPostVisibilityUnlistedHelp => '※在 YouTube 上會設為「不公開列出」。';

  @override
  String get communityPostVisibilityPublicTitle => '同時公開至 YouTube';

  @override
  String get communityPostVisibilityPublicHelp => '※在 YouTube 上會公開發布。';

  @override
  String get communityPostVisibilityUnlistedDisclosure =>
      '注意：不公開列出不等於私人。知道連結的人也能在 NIARIM 以外觀看和分享。';

  @override
  String get communityRankingLayoutTitle => '排行榜版面';

  @override
  String get communityRankingLayoutHorizontal => '橫向清單';

  @override
  String get communityRankingLayoutLargeThumbnail => '大縮圖';

  @override
  String communityRankingLayoutRankedPlace(int rank) {
    return '第$rank名';
  }

  @override
  String get communityRankingLayoutPeriodBookmarks => '本期收藏';

  @override
  String get communityRankingLayoutPeriodReposts => '本期推薦';

  @override
  String get communityWorkMetadataTitle => '作品標題';

  @override
  String get communityWorkMetadataDescription => '作品簡介';

  @override
  String get communityWorkDescriptionReadMore => '展開';

  @override
  String get communityWorkDescriptionShowLess => '收起';

  @override
  String get communityWorkMetadataDescriptionHint => '關於作品（選填）';

  @override
  String get communityWorkMetadataEdit => '編輯標題與簡介';

  @override
  String get communityWorkMetadataSaved => '標題與簡介已儲存';

  @override
  String get communityWorkMetadataInfo => '僅修改 NIARIM 的資訊，不修改 YouTube 影片資訊。';

  @override
  String get communityWorkMetadataLoadFailed => '無法載入作品簡介';

  @override
  String get communityWorkMetadataYoutubeDescription => 'YouTube 說明（選填）';

  @override
  String get communityWorkMetadataYoutubeDescriptionHint => '與 NIARIM 作品簡介分開管理';

  @override
  String get communityWorkMetadataYoutubeDescriptionInvalid =>
      'YouTube 說明不得超過 5,000 位元組，也不可包含 < 或 >';

  @override
  String get communityWorkMetadataYoutubeTitle => 'YouTube 標題';

  @override
  String get communityWorkMetadataCopyTitleToYoutube => '複製到 YouTube 標題';

  @override
  String get communityWorkMetadataCopyTitleToNiarim => '複製到 NIARIM 標題';

  @override
  String get communityWorkMetadataCopyDescriptionToYoutube => '複製到 YouTube 說明';

  @override
  String get communityWorkMetadataCopyDescriptionToNiarim => '複製到 NIARIM 簡介';

  @override
  String get communityWorkMetadataYoutubeTitleRequired => '請輸入 YouTube 標題';

  @override
  String get communityWorkMetadataCopyConfirmTitle => '覆蓋目標內容？';

  @override
  String get communityWorkMetadataCopyConfirmMessage =>
      '目標中目前輸入的內容將全部被覆蓋。是否繼續複製？';

  @override
  String get communityWorkMetadataCopyCancel => '取消';

  @override
  String get communityWorkMetadataCopyConfirmAction => '複製並覆蓋';

  @override
  String get communityYoutubeCommentHeading => '查看 YouTube 留言';

  @override
  String get communityYoutubeCommentLoadMore => '顯示更多';

  @override
  String get communityYoutubeCommentOpenYouTube => '在 YouTube 上查看更多';

  @override
  String get communityYoutubeCommentNoComments => '尚無留言';

  @override
  String get communityYoutubeCommentUnavailable => '無法載入 YouTube 留言';

  @override
  String get communityYoutubeCommentMadeForKids => '這部影片是兒童取向內容，因此留言功能已關閉。';

  @override
  String get communityYoutubeCommentRetry => '重試';

  @override
  String communityYoutubeCommentReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 則回覆',
    );
    return '$_temp0';
  }

  @override
  String get communityYoutubeCommentAttribution => '留言來自 YouTube。不支援發佈與回覆。';

  @override
  String get creatorMissionTitle => '創作者任務';

  @override
  String get creatorMissionGenericPublished => '發佈一件作品';

  @override
  String get creatorMissionDetailsTitle => '達成條件';

  @override
  String get creatorMissionDetailsHint => '每個帳戶或每件作品的每項任務只能領取一次。';

  @override
  String get creatorMissionNotAchieved => '未達成';

  @override
  String get creatorMissionDetailsTooltip => '查看詳情';

  @override
  String get creatorMissionReviewing => '審核中';

  @override
  String get creatorMissionCoinReward => '歐泊獎勵';

  @override
  String get creatorMissionClaim => '領取';

  @override
  String get creatorMissionActivityTitle => '通知';

  @override
  String get creatorMissionActivityObserved => '首次確認日期';

  @override
  String get creatorMissionActivityEmpty => '暫無任務達成通知';

  @override
  String get creatorMissionActivitySyncMore => '繼續檢查成就';

  @override
  String get creatorMissionActivityHistoryMore => '更早的通知';

  @override
  String get creatorMissionActivityError => '無法載入通知';

  @override
  String get creatorMissionActivitySignIn => '登入後查看成就紀錄';

  @override
  String get creatorMissionDetailsDraftCount => '多作品進度為暫定值，發獎時伺服器會再次驗證。';

  @override
  String get creatorMissionDetailsPerWorkRule => '每件作品可領取一次，其他作品達標後可另行領取。';

  @override
  String get creatorMissionDetailsAccountRule => '每個帳戶限領一次。';

  @override
  String get creatorMissionDetailsTemplateRule =>
      '作品達標後會在上方出現包含作品名稱的任務。此範本始終顯示為未達成。';

  @override
  String get creatorMissionDetailsPending => '正在確認領取。';

  @override
  String get creatorMissionDetailsOffline => '此獎勵的領取已暫時停止。';

  @override
  String get creatorMissionDrawerAttention => '有尚未領取的已達成任務';

  @override
  String get creatorMissionAchieved => '已達成';

  @override
  String get creatorMissionClaimReceived => '獎勵已領取';

  @override
  String get creatorMissionHoldStarted => '正在確認領取。';

  @override
  String get creatorMissionClaimFailed => '領取失敗，請重新整理後再試。';

  @override
  String get creatorMissionWorkSection => '按作品顯示的成就';

  @override
  String get creatorMissionWorkWarning => '僅顯示已達成任務，每件作品的每項任務只能領取一次。';

  @override
  String get creatorMissionNoAchievements => '此頁沒有已達成的作品任務。';

  @override
  String get creatorMissionLoadMore => '查看接下來25件作品';

  @override
  String get creatorMissionWorkListError => '無法載入作品成就。';

  @override
  String get creatorMissionSubtitle => '透過創作和作品廣場里程碑獲得歐泊';

  @override
  String get creatorMissionPerWork => '每件作品一次';

  @override
  String get creatorMissionClaimed => '已領取';

  @override
  String get creatorMissionPending => '審核中';

  @override
  String get creatorMissionNotClaimed => '未領取';

  @override
  String get creatorMissionUpcoming => '暫停中';

  @override
  String get creatorMissionTemplateClaim => '作品達成後即可領取';

  @override
  String get creatorMissionLogin => '使用 Google 登入以查看任務。';

  @override
  String get creatorMissionOffline => '任務伺服器未連線。';

  @override
  String get creatorMissionRetry => '重新整理';

  @override
  String get creatorMissionLoading => '正在載入任務…';

  @override
  String get creatorMissionLoadError => '無法載入任務。';

  @override
  String get creatorMissionTimeWarning => '創作時間僅供顯示，不計入歐泊獎勵。';

  @override
  String get creatorMissionBudget => '每項任務僅可領取一次。';

  @override
  String get loginBonusTitle => '累計登入獎勵';

  @override
  String get loginBonusDaily => '今日登入獎勵';

  @override
  String get loginBonusClaim => '領取';

  @override
  String get loginBonusClaimed => '已領取';

  @override
  String get loginBonusNotYet => '未達成';

  @override
  String get loginBonusMilestones => '里程碑額外獎勵';

  @override
  String get loginBonusUnknown => '無法確認';

  @override
  String get loginBonusUnavailable => '獎勵領取已暫時停止';

  @override
  String get loginBonusUtc => '按日本時間(JST)午夜換日，中斷不會重設累計。';

  @override
  String get loginBonusRetry => '重新整理';

  @override
  String get loginBonusFailed => '無法確認領取';

  @override
  String get loginBonusSuccess => '歐泊已領取';

  @override
  String get loginBonusVisitMissing => '正在確認今日登入';

  @override
  String get loginBonusSignInPrompt => '登入後即可領取登入獎勵。';

  @override
  String get loginBonusMenuItem => '登入獎勵';

  @override
  String get loginBonusSignInInviteTitle => '使用 Google 帳號登入並領取登入獎勵嗎？';

  @override
  String get loginBonusSignInInviteBody =>
      '登入後，每天進入作品廣場時都可領取歐泊。即使不登入，也可以繪畫和瀏覽廣場。';

  @override
  String get loginBonusSignInInviteSignIn => '使用 Google 帳號登入';

  @override
  String get loginBonusSignInInviteSkip => '暫不登入';

  @override
  String get rewardNavigationExchange => '兌換權益';

  @override
  String get rewardNavigationHub => '歐泊與獎勵';

  @override
  String get rewardNavigationEarnTab => '看廣告賺歐泊';

  @override
  String get rewardNavigationMissions => '任務';

  @override
  String get rewardNavigationEarn => '免費賺歐泊';

  @override
  String get rewardNavigationMembership => '會員與帳號';

  @override
  String get membershipSignOut => '登出';

  @override
  String get membershipDeleteAccount => '刪除帳號（退會）';

  @override
  String get rewardNavigationMembershipDetail => '了解 Premium';

  @override
  String get rewardNavigationMembershipFree => '免費會員';

  @override
  String get rewardNavigationMembershipMonthly => 'Premium 會員（月付）';

  @override
  String get rewardNavigationMembershipYearly => 'Premium 會員（年付）';

  @override
  String get rewardNavigationMembershipPlay => 'Premium 會員';

  @override
  String get rewardNavigationMembershipCoin => '已用歐泊解鎖';

  @override
  String get rewardNavigationMembershipBenefit => '目前權益';

  @override
  String get rewardNavigationMembershipNoBenefit => '暫無權益';

  @override
  String get rewardNavigationMembershipUpsell => '了解 Premium 的功能和價格後再決定。';

  @override
  String rewardNavigationMembershipExpiresAt(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '有效期限：$expiryString';
  }

  @override
  String rewardNavigationMembershipCoinExpiresAt(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '已用歐泊解鎖 · 有效期限：$expiryString';
  }

  @override
  String get rewardNavigationMembershipUnavailable => '無法讀取權益';

  @override
  String get rewardNavigationMembershipLogin => '請登入查看權益';

  @override
  String get rewardNavigationPremiumCompare => '了解 Premium 會員';

  @override
  String get rewardNavigationPremiumJoin => '加入 Premium 會員';

  @override
  String get rewardNavigationPremiumPlans => '選擇方案';

  @override
  String get rewardNavigationEarnDescription => '觀看廣告賺取歐泊';

  @override
  String get rewardNavigationEarnUnavailable => '獎勵廣告已暫時停止';

  @override
  String get rewardUnlockTitle => '獎勵';

  @override
  String get rewardUnlockMissionTitle => '任務';

  @override
  String get rewardUnlockMissionSubtitle => '透過發佈作品和達成收藏目標獲得歐泊';

  @override
  String get rewardUnlockLoading => '正在查詢餘額…';

  @override
  String get rewardUnlockRedeeming => '正在兌換…';

  @override
  String get rewardUnlockPaused => '已暫停（剩餘時間會保留）';

  @override
  String get rewardUnlockActiveUntil => '有效期限';

  @override
  String get rewardUnlockSubscriptionBenefit =>
      '可透過自願觀看廣告免費累積歐泊，也可選擇月付或年付 Premium 節省時間。';

  @override
  String get rewardUnlockActive => '目前使用中的權益';

  @override
  String get rewardUnlockActivePremium => '已透過 Premium 會員使用全部權益';

  @override
  String get rewardUnlockDuration => '使用期限';

  @override
  String get rewardUnlockChooseDuration => '選擇期限';

  @override
  String get rewardUnlockChooseBenefits => '選擇權益';

  @override
  String get rewardUnlockNotReady => '無法兌換';

  @override
  String get rewardUnlockTotal => '所需歐泊總數';

  @override
  String get rewardUnlockUnavailable => '選擇權益後，將顯示所需歐泊的合計';

  @override
  String get rewardUnlockBalanceSignIn => '使用 Google 登入後即可查看歐泊餘額';

  @override
  String get rewardUnlockEarnSignIn => '使用 Google 登入後即可賺取歐泊';

  @override
  String get rewardUnlockBalanceLoadFailed => '無法載入歐泊餘額';

  @override
  String get rewardUnlockRedeem => '用歐泊兌換';

  @override
  String rewardUnlockOpalsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '再獲得$countString歐泊即可兌換';
  }

  @override
  String get rewardUnlockWatchRewardedAd => '觀看獎勵廣告獲得歐泊';

  @override
  String get rewardUnlockRewardPending => '等待驗證中。Google 確認後歐泊才會入帳。';

  @override
  String get rewardUnlockRewardUnavailable => '無法播放廣告，請稍後再試。';

  @override
  String get rewardedAdLoadingTitle => '正在載入廣告';

  @override
  String get rewardedAdLoadingBody => '網路環境不佳或使用廣告攔截應用程式時，廣告可能無法播放。';

  @override
  String get rewardUnlockRewardClosedEarly => '廣告未看完就關閉了，因此未獲得歐泊。';

  @override
  String get rewardUnlockRewardRefresh => '重新整理餘額';

  @override
  String get rewardUnlockCoinHistory => '歐泊紀錄';

  @override
  String get rewardUnlockHistoryEmpty => '尚無交易紀錄';

  @override
  String get rewardUnlockHistoryError => '無法載入紀錄';

  @override
  String get rewardUnlockHistoryMore => '載入更多';

  @override
  String get rewardUnlockHistoryAd => '獎勵廣告';

  @override
  String get rewardUnlockHistoryMission => '任務';

  @override
  String get rewardUnlockHistoryRedemption => '歐泊兌換';

  @override
  String get rewardUnlockHistoryOther => '其他交易';

  @override
  String get rewardUnlockRewardQuotaReached => '今日獎勵已達上限（UTC）';

  @override
  String get rewardUnlockRewardQuotaUncapped => 'NIARIM 不設每日次數上限';

  @override
  String get rewardUnlockRewardQuotaCaution => '廣告庫存和 AdMob 頻率上限可能影響實際播放次數。';

  @override
  String get rewardUnlockRedemptionSuccess => '兌換完成。已從伺服器更新到期日。';

  @override
  String get rewardUnlockRedemptionUncertain => '無法確認兌換結果。重試將檢查同一筆交易。';

  @override
  String get rewardUnlockFreeOnly => '自願觀看廣告賺取免費歐泊';

  @override
  String get rewardUnlockSubscribe => '查看 Premium 月付 / 年付';

  @override
  String get rewardUnlockBestValue => '最划算';

  @override
  String get rewardUnlockBestExplain => '以組合優惠價使用與 Premium 會員相同的功能';

  @override
  String get rewardUnlockEarning => 'Premium 會員也能累積歐泊';

  @override
  String get rewardUnlockHour => '小時';

  @override
  String get rewardUnlockDay => '天';

  @override
  String get rewardUnlockWeek => '週';

  @override
  String get rewardUnlockMonth => '個月';

  @override
  String get rewardUnlockEndCardEdit => '編輯或移除片尾標記和 GIF 標誌（含製作過程影片）';

  @override
  String get rewardUnlockWatermark => '新增和編輯自訂浮水印';

  @override
  String get rewardUnlockToneCurve => '色調曲線';

  @override
  String get rewardUnlockLevelAdjustment => '色階校正';

  @override
  String get rewardUnlockUnlimitedDuration => '最長2小時';

  @override
  String get rewardUnlockCustomAutomation => '自訂自動操作（操作錄製）';

  @override
  String get rewardUnlockCommunityPostQuota => '作品廣場投稿上限（每日1件→3件）';

  @override
  String get rewardUnlockProjectListAds => '專案列表無廣告';

  @override
  String get rewardUnlockCanvasAds => '畫布無廣告';

  @override
  String get rewardUnlockTimelineAds => '時間軸無廣告';

  @override
  String get rewardUnlockProcessingAds => '處理時無廣告';

  @override
  String get rewardUnlockAllAds => '移除所有廣告';

  @override
  String get rewardUnlockFullPremium => '全功能組合包（與Premium會員內容相同）';

  @override
  String get rewardUnlockChoose => '選擇';

  @override
  String get sharedArchiveReceived => '收到的';

  @override
  String get sharedArchiveCreated => '建立的';

  @override
  String get sharedArchiveShare => '分享';

  @override
  String get sharedArchiveEmpty => '尚未建立共享檔案';

  @override
  String coinAmount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString歐泊';
  }

  @override
  String creatorMissionGenericRepost(int count) {
    return '已發布作品達到$count次推薦';
  }

  @override
  String creatorMissionGenericBookmark(int count) {
    return '已發佈作品達到$count個收藏';
  }

  @override
  String creatorMissionNamedRepost(String title, int count) {
    return '$title達到$count次推薦';
  }

  @override
  String creatorMissionNamedBookmark(String title, int count) {
    return '$title 達到$count個收藏';
  }

  @override
  String creatorMissionNamedPublished(String title) {
    return '$title 已發佈';
  }

  @override
  String creatorMissionWorksGoal(int works, int count) {
    return '$works件作品各達到$count個收藏';
  }

  @override
  String creatorMissionWorksPublished(int works) {
    return '發佈$works件作品';
  }

  @override
  String creatorMissionActivityPublished(String title) {
    return '已發佈$title';
  }

  @override
  String creatorMissionActivityFollowers(int count) {
    return '已達到$count位追蹤者';
  }

  @override
  String creatorMissionActivityWorkReposts(String title, int count) {
    return '$title達到了$count次推薦';
  }

  @override
  String creatorMissionActivityWorkBookmarks(String title, int count) {
    return '$title達到了$count個收藏';
  }

  @override
  String creatorMissionActivityWorksBookmarks(int works, int count) {
    return '你發佈的$works件作品各獲得$count個收藏';
  }

  @override
  String creatorMissionActivityWorksPublished(int works) {
    return '你已發佈$works件作品';
  }

  @override
  String creatorMissionDetailsRepostProgress(int progress, int goal) {
    return '目前推薦：$progress次（需要：$goal次）';
  }

  @override
  String creatorMissionDetailsWorkProgress(int progress, int goal) {
    return '目前收藏：$progress（需要：$goal）';
  }

  @override
  String creatorMissionDetailsWorksProgress(int progress, int goal) {
    return '符合條件的作品：$progress（需要：$goal）';
  }

  @override
  String creatorMissionDetailsFollowersProgress(int progress, int goal) {
    return '目前追蹤者：$progress（需要：$goal）';
  }

  @override
  String creatorMissionTime(int hours) {
    return '已驗證創作時間$hours小時';
  }

  @override
  String creatorMissionFollowers(int count) {
    return '$count位追蹤者';
  }

  @override
  String creatorMissionRank(int rank) {
    return 'NIARIM 收藏榜前$rank名';
  }

  @override
  String creatorMissionLocalTime(int hours) {
    return '此裝置的創作時間（參考）：$hours小時';
  }

  @override
  String creatorMissionCandidateMinutes(int minutes) {
    return '伺服器記錄的候選時間：$minutes分鐘（待驗證）';
  }

  @override
  String get creatorMissionClaimAll => '全部領取';

  @override
  String creatorMissionClaimAllResult(int received, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '，$failed項未能領取',
      zero: '',
    );
    return '批次領取：已完成$received項$_temp0';
  }

  @override
  String get creatorMissionClaimAllLoadFailed => '無法讀取領取狀態，請再試一次。';

  @override
  String get creatorMissionRankOne => 'NIARIM 收藏榜第1名';

  @override
  String get creatorMissionDetailsRepostRule =>
      '作品須為本人在 NIARIM 上公開發布的作品。推薦次數按作品統計。';

  @override
  String get creatorMissionDetailsBookmarkRule =>
      '【作品收藏數】僅限本人目前在 NIARIM 公開的作品，收藏數必須達到目標。每件作品獨立計算，隱藏或刪除的作品不計入。';

  @override
  String get creatorMissionDetailsWorksRule =>
      '【多件作品】本人目前公開的 NIARIM 作品中，至少指定數量的作品須各自達到收藏數要求。收藏目標為0時僅要求公開作品數。伺服器會再次確認。';

  @override
  String get creatorMissionDetailsFollowerRule =>
      '【追蹤者】NIARIM 帳號目前追蹤者數須達到目標，以伺服器資料為準，不採信裝置上報人數。';

  @override
  String get creatorMissionDetailsTimeRule =>
      '【創作時間】創作時間是在裝置上計量的紀錄，因此不計入歐泊獎勵。顯示的創作時間僅供參考。';

  @override
  String get creatorMissionDetailsClaimRule =>
      '【領取方式】點擊領取時，伺服器會驗證達成條件。符合條件時立即發放獎勵。每項任務按帳號或作品僅可領取一次。';

  @override
  String get creatorMissionRankSelectWork => '選擇作品後即可查看目前的達成情況';

  @override
  String creatorMissionNamedRank(String title, int rank) {
    String _temp0 = intl.Intl.pluralLogic(
      rank,
      locale: localeName,
      other: '$title 進入 NIARIM 收藏榜前$rank名',
      one: '$title 獲得 NIARIM 收藏榜第1名',
    );
    return '$_temp0';
  }

  @override
  String creatorMissionRankWindowDaily(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString的每日排行榜';
  }

  @override
  String creatorMissionRankWindowWeekly(DateTime start, DateTime end) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(localeName);
    final String startString = startDateFormat.format(start);
    final intl.DateFormat endDateFormat = intl.DateFormat.yMMMd(localeName);
    final String endString = endDateFormat.format(end);

    return '$startString至$endString的每週排行榜';
  }

  @override
  String creatorMissionRankWindowMonthly(DateTime month) {
    final intl.DateFormat monthDateFormat = intl.DateFormat.yMMMM(localeName);
    final String monthString = monthDateFormat.format(month);

    return '$monthString的月度排行榜';
  }

  @override
  String creatorMissionRankWindowYearly(DateTime year) {
    final intl.DateFormat yearDateFormat = intl.DateFormat.y(localeName);
    final String yearString = yearDateFormat.format(year);

    return '$yearString的年度排行榜';
  }

  @override
  String creatorMissionRankAchievedIn(String window, int place, int bookmarks) {
    return '達成名次：$window第$place名（期間內收藏$bookmarks個）';
  }

  @override
  String creatorMissionRankBestIn(String window, int place, int bookmarks) {
    return '目前最高名次：$window第$place名（期間內收藏$bookmarks個）';
  }

  @override
  String creatorMissionRankAchievedShort(String period, int place) {
    return '以$period排行榜第$place名達成';
  }

  @override
  String creatorMissionRankBestShort(String period, int place) {
    return '最高名次：$period排行榜第$place名';
  }

  @override
  String get creatorMissionRankNotPlaced => '在已結束的排行榜期間中尚未滿足條件。';

  @override
  String get creatorMissionRankNotInRankings =>
      '此作品目前未顯示在排行榜中。排行榜顯示的是在作品廣場公開中的作品。未顯示期間不計入名次，也無法領取獎勵。';

  @override
  String creatorMissionRankRule(int rank, int bookmarks) {
    String _temp0 = intl.Intl.pluralLogic(
      rank,
      locale: localeName,
      other: '在前$rank名以內',
      one: '為第1名',
    );
    return '【達成條件】在按日本時間劃分的每日、每週、月度、年度收藏榜中的任意一個裡，期間結束時的名次$_temp0，並且該期間內獲得的收藏達到$bookmarks個以上，即為達成。名次與排行榜頁面的順序相同。橫向作品和直向作品分別計算，收藏數相同的作品名次相同。名次在期間結束約10分鐘後確定。';
  }

  @override
  String get creatorMissionRankClaimRule =>
      '【領取方式】在作品顯示於排行榜期間點擊領取，伺服器會確認達成情況並立即發放獎勵。同一作品的同一名次獎勵僅可領取一次。';

  @override
  String get creatorMissionRankNotShownButton => '未在排行榜顯示';

  @override
  String get creatorMissionEditTimeUnverified =>
      '創作時間是在裝置上計量的紀錄，因此不計入歐泊獎勵。顯示的時間僅供參考。';

  @override
  String creatorMissionVerifiedMinutes(int minutes) {
    return '經伺服器時間驗證的創作時間：$minutes分鐘';
  }

  @override
  String loginBonusDays(int days) {
    return '累計$days天';
  }

  @override
  String loginBonusDailyCoins(int coins) {
    return '$coins歐泊';
  }

  @override
  String loginBonusMilestone(int days) {
    return '累計登入$days天';
  }

  @override
  String loginBonusActivityMilestone(int days) {
    return '累計登入達到$days天';
  }

  @override
  String rewardUnlockRewardQuotaRemaining(int count) {
    return '今日剩餘歐泊獎勵：$count次（UTC）';
  }

  @override
  String get rewardUnlockFixedPrice => '最終價格（連線伺服器後即可兌換）';

  @override
  String get missionClaimFailed => '領取失敗';

  @override
  String get missionClaimUnconfirmed => '無法確認領取';

  @override
  String get missionClaimed => '已領取';

  @override
  String get missionComingSoon => '暫停中';

  @override
  String get missionClaim => '領取';

  @override
  String get missionNotYet => '未達成';

  @override
  String get missionPeriodDaily => '每日';

  @override
  String get missionPeriodWeekly => '每週';

  @override
  String get missionPeriodMonthly => '每月';

  @override
  String get missionRefresh => '重新整理';

  @override
  String get missionPayoutPending => '歐泊領取已暫時停止。';

  @override
  String get recurringMissionsPayoutPending => '歐泊領取已暫時停止。';

  @override
  String missionDurationHours(int count) {
    return '$count小時';
  }

  @override
  String missionDurationMinutes(int count) {
    return '$count分鐘';
  }

  @override
  String get plazaMissionsTitle => '作品廣場停留任務';

  @override
  String get plazaMissionsNote => '無需播放或操作。按日本時間(JST)統計作品廣場的開啟時長。';

  @override
  String get plazaMissionsUnavailable => '無法讀取作品廣場任務';

  @override
  String plazaMissionGoal(String duration) {
    return '累計開啟作品廣場$duration';
  }

  @override
  String get recurringMissionsTitle => '每週·每月任務';

  @override
  String get recurringMissionsNote => '按日本時間統計（每週從週一開始）';

  @override
  String get recurringMissionsUnavailable => '無法取得週期任務';

  @override
  String recurringMissionProgress(int days, int goal) {
    return '$days / $goal天';
  }

  @override
  String get missionDetailsTooltip => '查看達成條件';

  @override
  String get missionDetailsTitle => '達成條件';

  @override
  String get missionDetailsClaimedThisPeriod => '本期獎勵已領取。';

  @override
  String get missionDetailsGoalCompleted => '已達成條件。';

  @override
  String get missionDetailsGoalNotCompleted => '尚未滿足達成條件。';

  @override
  String get missionDetailsPayoutUnavailable => '歐泊領取已暫時停止。';

  @override
  String plazaMissionDetailsConditions(String period, String duration) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': '同一天',
      'week': '同一週',
      'other': '同一個月',
    });
    return '【達成條件】在$_temp0內，NIARIM 作品廣場的累計開啟時長達到$duration即可達成。無需播放影片或操作畫面。';
  }

  @override
  String get plazaMissionDetailsMeasurement =>
      '時長透過基於伺服器時間的定期通訊計量，不使用裝置回報的秒數。長時間斷線或頁面關閉期間不計入。';

  @override
  String get plazaMissionDetailsPeriods =>
      '期間按日本時間(JST)劃分：每天在午夜0點、每週在週一、每月在1日切換。';

  @override
  String plazaMissionDetailsProgress(String progress, String goal) {
    return '目前開啟時長：$progress / $goal';
  }

  @override
  String plazaMissionDetailsClaim(int coins) {
    return '【領取】滿足條件後可領取$coins歐泊。每項任務在同一期間內只能領取一次，下個期間可再次挑戰。期間結束後無法領取上一期間的獎勵。';
  }

  @override
  String recurringMissionGoalWeek(int days) {
    return '每週登入$days天';
  }

  @override
  String recurringMissionGoalMonth(int days) {
    return '每月登入$days天';
  }

  @override
  String recurringMissionDetailsConditionsWeek(int days) {
    return '【達成條件】請在日本時間的同一週（週一至週日）內，於不同日期登入至少$days天。無需連續登入；同一天多次登入只算一天。登入天數由伺服器確認。';
  }

  @override
  String recurringMissionDetailsConditionsMonth(int days) {
    return '【達成條件】請在日本時間的同一個月（1日至月底）內，於不同日期登入至少$days天。無需連續登入；同一天多次登入只算一天。登入天數由伺服器確認。';
  }

  @override
  String recurringMissionDetailsProgress(int progress, int goal) {
    return '目前達成天數：$progress / $goal天';
  }

  @override
  String recurringMissionDetailsClaim(int coins) {
    return '【領取】滿足條件後可領取$coins歐泊。同一期間的同一階段只能領取一次。進入新的一週或一個月後進度會重置，可再次達成。期間結束後無法領取上一期間的獎勵。';
  }

  @override
  String get missionCompletedTitle => '任務達成';

  @override
  String missionCompletedListItem(String title) {
    return '• $title';
  }

  @override
  String get missionCompletedBody => '可在任務頁面領取獎勵。';

  @override
  String get missionCompletedGoToMissions => '前往任務頁面';

  @override
  String plazaMissionCompletedItem(String period, String goal) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': '每日',
      'week': '每週',
      'other': '每月',
    });
    return '$_temp0：$goal';
  }

  @override
  String missionLoginWeek(int days) {
    return '本週登入$days天';
  }

  @override
  String missionLoginMonth(int days) {
    return '本月登入$days天';
  }

  @override
  String missionLoginTotal(int days) {
    return '累計登入$days天';
  }

  @override
  String communityWorkMetadataCopyTooLong(int max) {
    return '超過目標的 $max 字元限制，無法複製';
  }

  @override
  String rewardDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count小時',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count天',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count週',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count個月',
    );
    return '$_temp0';
  }

  @override
  String get rewardUnlockReviewButton => '查看重複與有效期限';

  @override
  String get rewardUnlockReviewTitle => '權益重複與有效期限確認';

  @override
  String rewardUnlockRedeemExtendNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '你正在使用 Premium 權益。兌換後有效期限預計延長至$expiryString。要繼續嗎？';
  }

  @override
  String rewardUnlockRedeemExpiryNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '兌換後的有效期限（參考）：$expiryString';
  }

  @override
  String rewardUnlockReviewPlayPremiumUntil(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '你目前是 Premium 會員（至$expiryString）。';
  }

  @override
  String get rewardUnlockReviewPlayPremiumUnknown =>
      '你目前是 Premium 會員。尚未確認訂閱的結束時間。';

  @override
  String rewardUnlockReviewCoinPremiumUntil(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '你正在使用 Premium 權益（至$expiryString）。';
  }

  @override
  String rewardUnlockReviewFullIncludes(String bundle) {
    return '「$bundle」包含各項單項權益。正在使用的單項權益在「$bundle」期間不會減少，結束後繼續剩餘的時間。';
  }

  @override
  String rewardUnlockReviewAdsOverlap(String bundle) {
    return '「$bundle」包含各位置的去廣告。正在使用的位置去廣告在「$bundle」期間不會減少，結束後繼續剩餘的時間。';
  }

  @override
  String rewardUnlockReviewItem(String benefit, DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit：延長後的參考有效期限 $expiryString';
  }

  @override
  String rewardUnlockReviewSelectionTogether(String bundle) {
    return '「$bundle」包含的權益不能與其一起兌換。';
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

    return '$benefit：$startString至$expiryString（在正在使用的權益結束後開始）';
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

    return '$benefit：目前有效期 $beforeString → $afterString';
  }

  @override
  String get rewardUnlockReviewIncludedInPlay =>
      '此項已包含在Google Play的Premium中，訂閱期間無法兌換。';

  @override
  String rewardUnlockRedeemedUntil(String benefit, DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit：可使用至$expiryString';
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

    return '$benefit：可於$startString至$expiryString使用';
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

    return '$startString至$expiryString';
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

    return '$startString至$expiryString（在正在使用的權益結束後開始）';
  }

  @override
  String get rewardNavigationMembershipPausedByPlay =>
      'Google Play的Premium期間，歐泊權益不會減少，結束後繼續剩餘的時間。';

  @override
  String premiumEndsDateLabel(String date) {
    return '有效期至：$date（已關閉自動續訂）';
  }

  @override
  String premiumCoinPremiumPausesNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '用歐泊兌換的Premium有效期至$expiryString。在Google Play訂閱Premium後，訂閱期間歐泊的Premium不會減少，結束後繼續剩餘的時間。';
  }

  @override
  String rewardUnlockReviewFixedTotal(String coins) {
    return '按最終單價計算的合計：$coins。兌換前，伺服器會確認正式報價與有效期限。';
  }

  @override
  String get rewardUnlockRestoreLast => '還原上次的組合';

  @override
  String get rewardUnlockRestorePartial => '已還原上次的組合，目前無法兌換的權益除外。';

  @override
  String get homeTrashKindCreatedProject => '建立的專案';

  @override
  String get homeTrashKindReceivedShare => '收到的共享檔案';

  @override
  String get homeTrashKindCreatedShare => '我建立的共享檔案';

  @override
  String get homeTrashKindExportedWork => '匯出的作品';

  @override
  String get homeSharedReceivedFilter => '收到的檔案';

  @override
  String get homeSharedCreatedFilter => '我建立的檔案';

  @override
  String get homePasteRestrictionTitle => '無法在此貼上';

  @override
  String get homePasteCrossFormatBody =>
      '無法貼到格式不同的分頁或分類中。請將作品和檔案貼回原本的分頁或分類。只有不含檔案的資料夾可以貼到其他位置。';

  @override
  String get homePasteOutgoingNoFolders => '「共享」中的「我建立的檔案」只能存放檔案，因此無法貼上資料夾。';

  @override
  String get homePasteNestedFolders => '此資料夾包含子資料夾。目標位置不支援巢狀資料夾，為保留其結構，已取消貼上。';

  @override
  String get homePasteFolderUnreadable => '無法確認資料夾中的內容。為保護資料，已取消貼上。';

  @override
  String get homePasteFolderNotTrashable => '此類資料夾無法移至垃圾桶。';

  @override
  String get homePasteToTrashQuestion => '要將以下作品和資料夾移至垃圾桶嗎？';

  @override
  String homeTrashAutoDeleteNotice(int days) {
    return '移至垃圾桶的檔案將在$days天後永久刪除。';
  }

  @override
  String get homeTrashAutoDeleteOffNotice => '垃圾桶自動刪除已關閉。在手動刪除之前會一直保留。';

  @override
  String get homeRestoreFromTrashTitle => '從垃圾桶還原';

  @override
  String commonBulletItem(String item) {
    return '• $item';
  }

  @override
  String get commonListSeparator => '、';

  @override
  String get commonNameListSeparator => '、';

  @override
  String get commonMetaSeparator => ' · ';

  @override
  String get homeFolderMenuTooltip => '資料夾選單';

  @override
  String homeClipboardCutStatus(int count) {
    return '已剪下$count項';
  }

  @override
  String homeClipboardCopiedStatus(int count) {
    return '已複製$count項';
  }

  @override
  String get homeTrashPasteElsewhere => '開啟原來的分頁，點選「貼上」即可還原此項目。';

  @override
  String get homePasteRestoreOriginalQuestion => '要將此項目還原到原來的位置嗎？';

  @override
  String get homePasteRestoredOriginalCollection => '已還原到原來的清單。';

  @override
  String get homeClipboardClear => '清除';

  @override
  String homeExportedWorkMetadata(DateTime date, String size) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '$dateString · $size';
  }

  @override
  String homeWorkFolderContents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count個作品',
      zero: '空',
    );
    return '$_temp0';
  }

  @override
  String get thumbnailChangeAction => '更換縮圖';

  @override
  String get thumbnailDefaultLatestWork => '預設（最新的作品）';

  @override
  String get thumbnailHide => '不顯示縮圖';

  @override
  String get thumbnailChooseWork => '選擇用作縮圖的作品';

  @override
  String get thumbnailChooseDeviceImage => '使用裝置中的圖片';

  @override
  String get thumbnailChooseWorkInFolder => '從資料夾中的作品中選擇';

  @override
  String get thumbnailFolderNoWorks => '此資料夾中沒有作品';

  @override
  String get thumbnailPickImage => '選擇圖片';

  @override
  String get thumbnailImageLoadFailed => '無法載入圖片';

  @override
  String get thumbnailPreviewFailed => '無法顯示預覽';

  @override
  String get thumbnailSaveFailed => '無法儲存縮圖';

  @override
  String get thumbnailVideoInfoFailed => '無法讀取影片資訊';

  @override
  String thumbnailCurrentFrame(int current, int total) {
    return '目前影格：$current / $total';
  }

  @override
  String get thumbnailStillImageOneFrame => '靜態圖片視為1個影格。';

  @override
  String get thumbnailLastSavedFrame => '最後儲存的影格';

  @override
  String get thumbnailSelectFrame => '指定影格';

  @override
  String get commonApply => '套用';

  @override
  String get commonShare => '分享';

  @override
  String get shareCardExportMenu => '匯出分享卡片';

  @override
  String get shareCardCreatedTitle => '已建立分享卡片';

  @override
  String get shareCardKeepOriginalNote => '請直接儲存或分享原始PNG檔案。';

  @override
  String get shareCardSaveToDevice => '儲存到裝置';

  @override
  String get shareCardSaveDialogTitle => '分享卡片的儲存位置';

  @override
  String get shareCardSavedSnackbar => '已儲存分享卡片';

  @override
  String shareCardSaveFailedSnackbar(String error) {
    return '無法儲存分享卡片：$error';
  }

  @override
  String shareCardImportConfirmTitle(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': '要匯入此筆刷嗎？',
      'tone': '要匯入此網點嗎？',
      'other': '要匯入此印章嗎？',
    });
    return '$_temp0';
  }

  @override
  String shareCardAddedSnackbar(String kind, String name) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': '已新增筆刷「$name」',
      'tone': '已新增網點「$name」',
      'other': '已新增印章「$name」',
    });
    return '$_temp0';
  }

  @override
  String shareCardWrongKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': '這是筆刷的分享卡片，請從筆刷列表中匯入。',
      'tone': '這是網點的分享卡片，請從網點列表中匯入。',
      'stamp': '這是印章的分享卡片，請從印章列表中匯入。',
      'other': '這張分享卡片不能從此列表匯入，請從卡片上所寫種類的列表中匯入。',
    });
    return '$_temp0';
  }

  @override
  String shareCardImportFailedSnackbar(String error) {
    return '無法匯入分享卡片：$error';
  }

  @override
  String get shareCardSampleHeading => '素材範例與使用的圖片';

  @override
  String shareCardSourceImageCount(int count) {
    return '原圖 $count 張';
  }

  @override
  String shareCardSourceImageCountFirst(int count, int shown) {
    return '原圖 $count 張（顯示前 $shown 張）';
  }

  @override
  String get shareCardBuiltInPattern => '內建圖案 / 由設定產生';

  @override
  String get shareCardNoSourceImages => '未使用外部圖片';

  @override
  String get shareCardCompleteTitle => '分享卡片';

  @override
  String shareCardRestoreHint(String button) {
    return '在NIARIM的「$button」中選擇此圖片，即可還原設定和使用的圖片。';
  }

  @override
  String get shareCardQrNote => 'QR碼用於識別此卡片';

  @override
  String get shareCardQrCannotRestore => '僅憑QR碼無法還原素材';

  @override
  String get communityUnfollowAction => '取消追蹤';

  @override
  String get communityUnfollowedLabel => '已取消追蹤';

  @override
  String get communityFollowersTitle => '追蹤者';

  @override
  String get communityFollowersEmpty => '目前沒有追蹤者';

  @override
  String get communityFollowersLoadMore => '顯示更多';

  @override
  String get communityFollowingListEmpty => '還沒有追蹤任何人';

  @override
  String get communityRecentlyUnfollowedHeader => '最近取消追蹤的使用者';

  @override
  String communityMyWorksStatusScheduled(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '排定公開中 • $dateString';
  }

  @override
  String communityMyWorksStatusScheduledHidden(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '排定公開中 • $dateString • 在作品廣場非公開';
  }

  @override
  String get communityMyWorksStatusSchedulePassed =>
      '已過排定公開時間 • 正在確認YouTube的公開處理';

  @override
  String get communityWorkDetailYoutubeOpenFailed => '無法開啟YouTube影片';

  @override
  String get communityPlayerNotLinked => '未連結YouTube影片';

  @override
  String get communityPlayerPlaybackFailed => '無法播放YouTube影片';

  @override
  String get communityPlayerRuntimeMissing => '缺少播放所需的元件（WebView2 執行階段）';

  @override
  String get communityPlayerRuntimeInstall => '安裝並播放';

  @override
  String get communityPlayerRuntimeInstalling => '正在安裝…';

  @override
  String get communityPlayerRuntimeInstallFailed => '安裝失敗，請再試一次';

  @override
  String communityPlayerTooSmall(int size) {
    return '播放影片需要至少$size×${size}px的顯示區域';
  }

  @override
  String get communityPlaybackDeletedTitle => '影片已刪除';

  @override
  String get communityPlaybackDeletedBody => '此影片已刪除，無法播放。';

  @override
  String get communityPlaybackPrivateTitle => '私人影片';

  @override
  String get communityPlaybackPrivateBody => '發佈者的隱私設定禁止播放。';

  @override
  String get communityPlaybackUnavailableTitle => '影片無法使用';

  @override
  String get communityPlaybackUnavailableBody => '原因為刪除、設為私人或封鎖之一。';

  @override
  String get communityPlaybackUnknownTitle => '無法檢查影片';

  @override
  String get communityPlaybackUnknownBody => '連線或服務問題導致檢查失敗。';

  @override
  String get communityPlaybackCheckingTitle => '正在檢查影片';

  @override
  String get communityPlaybackCheckingBody => '正在確認是否可以播放。';

  @override
  String get communityPlaybackRecheck => '重試';

  @override
  String get communityPlaybackLocalVideoMissingTitle => '此裝置上已沒有原始影片';

  @override
  String get communityPlaybackLocalVideoMissingBody =>
      '這件作品無法在 YouTube 上播放，發布時使用的影片也沒有保存在此裝置上，因此無法在此播放。';

  @override
  String get communityPostThumbnailHeading => '縮圖';

  @override
  String get communityPostThumbnailUnreadable => '無法載入圖片，請重新選擇。';

  @override
  String get communityPostThumbnailApplied => '已在YouTube上設定縮圖';

  @override
  String get communityPostThumbnailAutoHint => '如未指定，將使用YouTube自動產生的縮圖。';

  @override
  String get communityPostThumbnailPickImage => '指定圖片';

  @override
  String get communityPostThumbnailPickFrame => '指定影片影格';

  @override
  String get communityPostThumbnailUseAuto => '恢復為自動縮圖';

  @override
  String get communityPostThumbnailWrongFormat => '請指定PNG或JPEG圖片';

  @override
  String communityPostThumbnailTooLarge(int mb) {
    return '縮圖圖片不能超過${mb}MB';
  }

  @override
  String get communityPostThumbnailPickFailed => '無法選擇圖片。請選擇其他圖片。';

  @override
  String get communityPostFramePickerTitle => '選擇用作縮圖的影格';

  @override
  String get communityPostFramePickerTimeLabel => '位置';

  @override
  String communityPostFramePickerPosition(String current, String total) {
    return '$current / $total秒';
  }

  @override
  String get communityPostFramePickerUse => '使用此影格';

  @override
  String get communityPostVideoLengthUnavailable =>
      '無法讀取此影片。檔案可能已損壞，請重新匯出作品後再選擇。';

  @override
  String get communityPostFrameUnavailable => '無法從影片中取得影格';

  @override
  String get communityPostFrameUnsupported => '此環境無法從影片中擷取影格，請選擇圖片。';

  @override
  String get communityPostFrameFailed => '取得影格失敗。請選擇其他影格或重試。';

  @override
  String communityPostScheduleTooSoon(int minutes) {
    return '請指定距現在至少$minutes分鐘之後的時間';
  }

  @override
  String get communityPostVisibilityPrivateTitle => '私人';

  @override
  String get communityPostVisibilityPrivateHelp => '不會在YouTube與作品廣場上公開。';

  @override
  String get communityPostVisibilityScheduledTitle => '排定公開時間';

  @override
  String get communityPostVisibilityScheduledHelp =>
      '在指定時間前於YouTube設為私人，公開後也會顯示在作品廣場。';

  @override
  String get communityPostScheduleUnset => '尚未設定公開時間';

  @override
  String communityPostScheduleAt(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '預定公開：$dateString';
  }

  @override
  String get communityPostScheduleChoose => '選擇時間';

  @override
  String get communityPostScheduleChange => '變更時間';

  @override
  String get fontDownloadNetworkError => '無法連線至網路。';

  @override
  String get fontDownloadUnavailable => '無法讀取此字型。';

  @override
  String get fontDownloadCorrupted => '字型檔案已損毀。';

  @override
  String get fontCategorySansSerif => '黑體';

  @override
  String get fontCategorySerif => '明體·襯線';

  @override
  String get fontCategoryDisplay => '裝飾';

  @override
  String get fontCategoryHandwriting => '手寫風';

  @override
  String get fontCategoryMonospace => '等寬';

  @override
  String fontCatalogEntrySubtitle(String category, String license) {
    return '$category · $license';
  }

  @override
  String fontCatalogEntrySubtitleWithSize(
    String category,
    String license,
    String size,
  ) {
    return '$category · $license · $size';
  }

  @override
  String get brushSettingsPaperGrain => '紙紋與顆粒';

  @override
  String get brushSettingsBristleStreaks => '筆毛紋路';

  @override
  String get brushSettingsDryBrush => '乾筆';

  @override
  String get colorPickerCurrentColorLabel => '目前的顏色';

  @override
  String get helpShortcutSettingsDesc =>
      '可以為鍵盤或左手裝置的按鍵分配工具（可細到具體筆刷和粗細），或復原、取消復原、播放、逐格移動、全選、複製、剪下、貼上等操作。畫布和時間軸中都可以使用。如果要分配的組合鍵已用於其他操作，會先確認是否替換。';

  @override
  String get themePreviewCardTitle => '畫面預覽';

  @override
  String get themePreviewCardSubtitle => '專案列表範例';

  @override
  String themePreviewCardViewAll(int count) {
    return '點按查看全部$count個畫面';
  }

  @override
  String themePreviewCardViewAllClick(int count) {
    return '點擊查看全部$count個畫面';
  }

  @override
  String get themePreviewCloseTooltip => '關閉預覽';

  @override
  String get themePreviewSampleCaption => '配色範例';

  @override
  String get themePreviewPreviousScreen => '上一個畫面';

  @override
  String get themePreviewNextScreen => '下一個畫面';

  @override
  String get themePreviewHideControls => '隱藏操作列';

  @override
  String get themePreviewShowControls => '顯示操作列';

  @override
  String get themePreviewThumbnailSemantics => '以目前主題繪製的專案列表縮圖範例';

  @override
  String get themePreviewScreenSplash => '啟動畫面';

  @override
  String get themePreviewScreenProjects => '專案列表';

  @override
  String get themePreviewScreenProjectDetail => '專案詳情';

  @override
  String get themePreviewScreenCanvas => '畫布模式';

  @override
  String get themePreviewScreenTimeline => '時間軸模式';

  @override
  String get themePreviewScreenExport => '匯出作品';

  @override
  String get themePreviewScreenSaves => '存檔管理';

  @override
  String get themePreviewScreenWorkDetail => '作品廣場：作品詳情';

  @override
  String get themePreviewScreenPost => '作品廣場：發佈作品';

  @override
  String get themePreviewScreenAuthor => '投稿者的作品';

  @override
  String get themePreviewScreenNotifications => '通知';

  @override
  String get themePreviewSampleProjectName => '我的第一部動畫';

  @override
  String get themePreviewSampleWorkTitle1 => '雨後的約定';

  @override
  String get themePreviewSampleWorkTitle2 => '黎明的冒險';

  @override
  String get themePreviewSampleWorkTitle3 => '最後的旋律';

  @override
  String get themePreviewSampleArtist => '範例作者';

  @override
  String get themePreviewSampleStudio => '朝風工作室';

  @override
  String get themePreviewSampleDescriptionLabel => '說明';

  @override
  String get themePreviewSampleDescriptionHint => '輸入說明';

  @override
  String get workspaceToolbarSizeLabel => '工具顯示大小';

  @override
  String get pcLayoutAutoFoldTitle => '自動收起工具視窗';

  @override
  String get pcLayoutAutoFoldHelp =>
      '僅在縮小高度後仍放不下時，暫時收起最近未使用的視窗。正在使用的視窗保持開啟，空間恢復後會重新展開。關閉後僅在欄內捲動。';

  @override
  String get pcLayoutResetWorkspace => '重設工作區';

  @override
  String get pcLayoutInstruction =>
      '在預覽中拖曳視窗邊緣可調整寬度和高度，長按左上角的控點可移動視窗或與其他視窗交換。雙指縮放可放大。';

  @override
  String get brushNibWidthRatio => '筆尖寬度（相對高度）';

  @override
  String get brushFoldEndTaper => '折返線末端收尖';

  @override
  String get timelineSelectionScenes => '場景';

  @override
  String get timelineSelectionClips => '素材片段';

  @override
  String get helpShowAllTopics => '顯示所有主題';

  @override
  String get transferExportFileFailed => '無法建立轉移檔案。';

  @override
  String get transferImportFileFailed => '無法讀取轉移檔案。';

  @override
  String get transferImportInterrupted => '匯入未能完成。已匯入的項目仍然保留。';

  @override
  String get transferImportStepSettings => '設定、主題和調色盤';

  @override
  String get transferImportStepDeviceData => '裝置偏好設定和已儲存的項目';

  @override
  String get transferImportStepProjects => '專案';

  @override
  String get transferImportCompletedSteps => '已完成的步驟';

  @override
  String get transferImportFailedStep => '中斷的步驟（可能已套用部分變更）';

  @override
  String get transferImportPendingSteps => '尚未開始的步驟';

  @override
  String get communityChannelRefreshRetry => '無法更新 YouTube 頻道資訊，請重試。';

  @override
  String get timelineAutofillBatchCancelled => '已取消自動上色。';

  @override
  String timelineAutofillFailedFrames(int count) {
    return '$count 格未能完成自動上色。';
  }

  @override
  String get timelineAutofillFileError => '無法存取部分檔案資料。';

  @override
  String get timelineAutofillProcessingError => '處理繪圖資料時發生錯誤。';

  @override
  String get timelineAutofillBatchFailed => '自動上色因錯誤中斷。';

  @override
  String get pcBinEmpty => '還沒有素材';

  @override
  String pcBinSceneFrames(int count) {
    return '$count 影格';
  }

  @override
  String get pcInspectorHint => '在時間軸上選擇素材後，可在此調整位置、大小、不透明度等。';

  @override
  String get pcPaneInspector => '詳情';

  @override
  String get pcPaneProgram => '預覽';

  @override
  String get pcTimelineZoomIn => '放大時間軸';

  @override
  String get pcTimelineZoomOut => '縮小時間軸';

  @override
  String get communityTagLockedMessage => '此標籤已鎖定，只有投稿者可以編輯。';

  @override
  String get communityTagEditPrompt => '要編輯此標籤嗎？';

  @override
  String get communityTagSearchAction => '搜尋此標籤';

  @override
  String get communityTagDeleteConfirm => '確定刪除此標籤嗎？';

  @override
  String get communityTagLockAction => '鎖定';

  @override
  String get communityTagUnlockAction => '解鎖';

  @override
  String get communityTagUnlockBeforeDelete => '刪除此標籤前，發布者必須先解鎖。';

  @override
  String get settingsSupportTitle => '說明與聯絡';

  @override
  String get settingsSupportEmailCopied => '已複製電子郵件地址';

  @override
  String get settingsGroupGeneral => '一般';

  @override
  String get settingsGroupDrawing => '繪畫與輸入';

  @override
  String get settingsGroupAppearance => '外觀與介面';

  @override
  String get settingsGroupDataSupport => '資料與支援';

  @override
  String get settingsSupportForm => '開啟聯絡表單';

  @override
  String get settingsSupportLinkFailed => '無法開啟聯絡表單。';

  @override
  String get settingsRateAppTitle => '評價應用程式';

  @override
  String get settingsRateAppSubtitle => '在商店評分或寫評價';

  @override
  String get settingsRateAppLinkFailed => '無法開啟商店。';

  @override
  String get canvasToolbarToggleTooltip => '展開或收合工具列';

  @override
  String get canvasFrameStripToggleTooltip => '展開或收合影格列表';

  @override
  String get canvasFirstPanelsHint =>
      '在下方工具列中，點選「筆刷設定」可選擇筆刷，點選顏色圓圈可選擇顏色。如果看不到這些按鈕，請橫向捲動工具列。';

  @override
  String get canvasEdgeDoubleTapHint => '點兩下螢幕邊緣可移至上一格或下一格';

  @override
  String get canvasFirstPanelsHintPc => '畫筆和顏色面板已開啟。可以透過右上角的「PC版面設定」按鈕開啟或關閉面板。';

  @override
  String get windowHeightRecommendation => '視窗高度不足 800px，部分畫面可能顯示不全。建議把視窗調高一些。';

  @override
  String get layerPanelToggleFolderTooltip => '展開或收合資料夾';

  @override
  String get layerPanelShowLayerTooltip => '顯示圖層';

  @override
  String get layerPanelHideLayerTooltip => '隱藏圖層';

  @override
  String get layerPanelMergeDownTooltip => '與下方圖層合併';

  @override
  String get timelineVideoTrackShowingFrames => '正在顯示影片畫面（點按切換為聲音波形）';

  @override
  String get timelineVideoTrackShowingWaveform => '正在顯示聲音波形（點按切換為影片畫面）';

  @override
  String get timelineVideoSoundFollowsSpeed => '聲音也以相同速度播放';

  @override
  String get timelineVideoSoundFollowsSpeedHint =>
      '關閉時，聲音從片段開頭以正常速度播放，只改變畫面的速度。';

  @override
  String get timelinePitchLabel => '音高（半音）';

  @override
  String get timelinePitchHint =>
      '改變速度不會改變音高。可以在這裡單獨升高或降低音高。點「跟隨速度」，音高會像磁帶變速一樣隨速度變化。';

  @override
  String get timelinePitchMatchSpeed => '跟隨速度';

  @override
  String get timelinePitchReset => '原始音高';

  @override
  String get timelinePitchInputLabel => '輸入半音';

  @override
  String get timelinePitchInvalid => '請輸入 -24 到 +24 之間的數（可以有小數）。';

  @override
  String get keyframeRetimeTitle => '關鍵影格速度';

  @override
  String get keyframeRetimeHint => '依速度改變所選範圍內關鍵影格的間隔。值和緩動保持不變，範圍外的關鍵影格不會移動。';

  @override
  String get keyframeRetimeFrom => '範圍的第一個關鍵影格';

  @override
  String get keyframeRetimeTo => '範圍的最後一個關鍵影格';

  @override
  String get keyframeRetimeClash => '使用此速度會讓兩個關鍵影格落在同一影格、超過範圍後面的關鍵影格，或超出場景的結尾。';

  @override
  String keyframeRetimePreview(String before, String after) {
    return '關鍵影格位置：$before → $after';
  }

  @override
  String get keyframePreviewGestureHint => '拖曳預覽可移動。用雙指捏合或旋轉就能縮放或轉動。';

  @override
  String get settingsAccountDeletionTitle => '刪除 NIARIM 帳號';

  @override
  String get accountDeletionConfirmTitle => '要刪除帳號嗎？';

  @override
  String get accountDeletionConfirmBody =>
      '刪除帳號後，將無法使用與該帳號關聯的歐泊、任務和高級會員等內容。此操作無法復原。確認後，將開啟官方網站的手續頁面。';

  @override
  String get accountDeletionConfirmButton => '刪除帳號';

  @override
  String get settingsAccountDeletionSubtitle => '前往官方網站辦理';

  @override
  String get settingsAccountDeletionLinkFailed => '無法開啟帳號刪除頁面。';

  @override
  String get settingsCommerceDisclosure => '特定商業交易法規定之標示';

  @override
  String get settingsCommerceDisclosureLinkFailed => '無法開啟特定商業交易法規定之標示頁面。';

  @override
  String get communitySampleReportUnavailable => '無法檢舉範例作品或創作者。';

  @override
  String get communityReportAuthor => '檢舉使用者';

  @override
  String get communityReportReason => '檢舉原因（僅營運方可見）。兒童安全相關疑慮請在開頭加上 [CSAE]。';

  @override
  String get communityReportSend => '送出檢舉';

  @override
  String get communityReportSent => '已向營運方送出檢舉';

  @override
  String get communityChildSafetyStandards => '查看兒童安全標準';

  @override
  String get communityModerationSaved => '已儲存變更';

  @override
  String get communityModerationFailed => '無法完成操作。請稍後再試。';

  @override
  String get communityBlockAuthor => '封鎖使用者';

  @override
  String get communityUnblockAuthor => '解除封鎖';

  @override
  String get communityBlockPrivacyNotice =>
      '登入作品廣場時，雙方都不會看到對方的投稿。雙方之間的追蹤也會取消，即使解除封鎖也不會恢復。對方不會收到通知。';

  @override
  String get communityBlockedUsers => '已封鎖的使用者';

  @override
  String get communityBlockedUsersEmpty => '你還沒有封鎖任何使用者。';

  @override
  String get canvasViewActions => '畫布顯示';

  @override
  String get canvasViewZoomIn => '放大';

  @override
  String get canvasViewZoomOut => '縮小';

  @override
  String get canvasViewActualPixels => '實際大小';

  @override
  String get canvasViewRotateLeft => '向左旋轉';

  @override
  String get canvasViewRotateRight => '向右旋轉';

  @override
  String get canvasViewResetRotation => '重設旋轉';

  @override
  String get canvasViewFlipHorizontal => '水平翻轉顯示';

  @override
  String get canvasViewFlipVertical => '垂直翻轉顯示';

  @override
  String get projectDetailShowPlaybackControls => '顯示播放控制';

  @override
  String get projectDetailHidePlaybackControls => '隱藏播放控制';

  @override
  String get filterSaveSettings => '儲存此設定';

  @override
  String get filterLoadSettings => '套用已儲存的設定';

  @override
  String get filterSettingsName => '設定名稱';

  @override
  String get filterSettingsEmpty => '此濾鏡沒有已儲存的設定。';

  @override
  String get filterSettingsSaved => '已儲存濾鏡設定';

  @override
  String get filterSettingsOverwriteTitle => '已有同名設定';

  @override
  String filterSettingsOverwriteBody(String name) {
    return '「$name」已經儲存。用目前的設定覆寫它嗎？之前儲存的內容將消失。';
  }

  @override
  String get makingRecordProject => '記錄此作品的製作過程';

  @override
  String get makingRecordProjectHint =>
      '預設關閉。開啟後，每次繪製、復原或取消復原時只記錄變化的部分。會佔用裝置儲存空間。';

  @override
  String get makingStartFrame => '開始影格';

  @override
  String get makingPlay => '播放製作過程';

  @override
  String get makingTitle => '製作過程';

  @override
  String get makingEmpty => '此作品沒有製作記錄。請在作品詳細資訊中開啟記錄後繼續編輯。';

  @override
  String get makingEmptyRecordingOn => '記錄已開啟。在畫布上繪畫後，製作過程會記錄在這裡。';

  @override
  String get makingLoadFailed => '無法載入製作記錄';

  @override
  String get makingStorageLimit => '製作記錄已達到2GB上限。自動記錄已停止，現有記錄會保留。';

  @override
  String get makingExportLength => '影片長度';

  @override
  String makingExportLengthOriginal(String duration) {
    return '原始長度（$duration）';
  }

  @override
  String get makingExportSpeedOriginal => '原速';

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
  String get makingExportLabel => '匯出製作過程';

  @override
  String get makingExportComplete => '製作過程影片已匯出。';

  @override
  String get makingExportFailed => '無法匯出製作過程影片。';

  @override
  String get makingDeleteHistory => '刪除製作記錄';

  @override
  String get makingDeleteHistoryConfirm => '刪除此作品的所有製作快照與記錄？此操作無法復原。';

  @override
  String get makingDeleteFailed => '無法刪除製作記錄。';

  @override
  String get makingHistoryDeleted => '製作記錄已刪除。';

  @override
  String makingFrameCounter(int current, int total) {
    return '快照 $current / $total';
  }

  @override
  String get makingSkipToFirst => '跳到第一個快照';

  @override
  String get makingStepBack => '後退一個快照';

  @override
  String get makingStepForward => '前進一個快照';

  @override
  String get makingSkipToLast => '跳到最後一個快照';

  @override
  String get opalGiftPresentBox => '禮物箱';

  @override
  String opalGiftUnclaimedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有$count份禮物尚未領取',
    );
    return '$_temp0';
  }

  @override
  String get opalGiftPresentEmpty => '沒有可領取的禮物';

  @override
  String get opalGiftPresentEmptyHint => '營運團隊贈送的禮物會送到這裡。超過領取期限的禮物不會顯示。';

  @override
  String get opalGiftClaim => '領取';

  @override
  String get opalGiftClaimed => '已領取';

  @override
  String opalGiftClaimUntil(DateTime deadline) {
    final intl.DateFormat deadlineDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String deadlineString = deadlineDateFormat.format(deadline);

    return '領取期限：$deadlineString';
  }

  @override
  String opalGiftReceived(String amount) {
    return '已領取$amount';
  }

  @override
  String get opalGiftPresentExpired => '這份禮物已超過領取期限。';

  @override
  String get opalGiftPresentEnded => '這份禮物已無法領取。';

  @override
  String get opalGiftLoadFailed => '無法載入禮物';

  @override
  String get opalGiftReload => '重新載入';

  @override
  String get opalGiftClaimFailed => '領取失敗。請檢查網路連線後重試。';

  @override
  String get opalGiftSignInRequired => 'Google 帳號登入已過期。請重新登入。';

  @override
  String get opalCouponEnter => '輸入兌換碼';

  @override
  String get opalCouponIntro => '輸入在社群媒體等處發放的兌換碼，即可領取歐泊。';

  @override
  String get opalCouponOfferTitle => '有兌換碼嗎？';

  @override
  String get opalCouponOfferBody => '輸入兌換碼即可領取歐泊。之後也可以在「歐泊與獎勵」頁面輸入。';

  @override
  String get opalCouponField => '兌換碼';

  @override
  String get opalCouponFieldHint => '例：ABCD-2345-EFGH';

  @override
  String get opalCouponFieldHelper => '不區分大小寫、空格和連字號';

  @override
  String get opalCouponLater => '稍後';

  @override
  String get opalCouponErrorFormat => '兌換碼為4～32個英文字母和數字。請檢查輸入的內容。';

  @override
  String get opalCouponErrorNotFound => '找不到此兌換碼。請檢查輸入的內容。';

  @override
  String get opalCouponErrorEnded => '此兌換碼已停止發放。';

  @override
  String get opalCouponErrorExpired => '此兌換碼已過期。';

  @override
  String get opalCouponErrorNotYet => '此兌換碼尚不能使用。請在發放開始後輸入。';

  @override
  String get opalCouponErrorLimit => '此兌換碼已達到發放數量上限。';

  @override
  String get opalCouponErrorUsed => '此帳號已使用過此兌換碼。';

  @override
  String get opalCouponErrorNewOnly => '此兌換碼僅限新註冊的帳號使用。';

  @override
  String get opalCouponErrorNotEligible => '此帳號無法使用此兌換碼。';

  @override
  String get opalCouponErrorRateLimited => '輸入次數過多，已暫停受理。請約1小時後再輸入。';

  @override
  String get rewardUnlockHistoryPresent => '禮物';

  @override
  String get rewardUnlockHistoryCoupon => '兌換碼';

  @override
  String loginAdDoubleEarned(String amount) {
    return '獲得了$amount';
  }

  @override
  String loginAdDoubleOffer(String amount) {
    return '觀看廣告，可再獲得一般廣告2倍的$amount';
  }

  @override
  String loginAdDoubleRemaining(int count) {
    return '今天還可以觀看$count次雙倍獎勵廣告';
  }

  @override
  String get loginAdDoubleWatch => '觀看廣告';

  @override
  String get loginAdDoubleCheckAgain => '再次確認';

  @override
  String get loginAdDoubleEnded => '雙倍獎勵廣告已結束。領取下一次登入獎勵後即可再次觀看。';

  @override
  String get loginAdDoublePaused => '雙倍獎勵廣告暫時停止';

  @override
  String get loginAdDoubleOfferChanged => '廣告獎勵已變更。請確認新的數量後再試一次。';

  @override
  String get rewardUnlockHistoryAdDouble => '獎勵廣告（雙倍）';

  @override
  String opalEarnedMission(String mission) {
    return '完成任務：$mission';
  }

  @override
  String opalEarnedPeriodicMission(String mission, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': '每日',
      'week': '每週',
      'other': '每月',
    });
    return '完成任務：$mission（$_temp0）';
  }

  @override
  String opalEarnedLoginMilestone(int days) {
    return '累計登入$days天達成獎勵';
  }

  @override
  String get opalEarnedLoginDaily => '登入獎勵';

  @override
  String opalEarnedPresent(String title) {
    return '禮物：$title';
  }

  @override
  String opalEarnedCoupon(String code) {
    return '兌換碼：$code';
  }

  @override
  String get filterSelectionTargetNote =>
      '目標是選取範圍本身。僅顯示能改變其形狀的濾鏡。只改變顏色或繪製到新圖層的濾鏡對選取範圍不起作用，因此已隱藏。';

  @override
  String get filterNotForSelection => '此濾鏡不能用於選取範圍本身。請選擇能改變其形狀的濾鏡，例如模糊、變形或像素畫。';

  @override
  String get layerPanelMenuSelectionFromLayer => '從圖層建立選區';

  @override
  String get privacyPolicyOnlineLink => '開啟線上私隱政策';

  @override
  String get licenseTermsOnlineLink => '開啟線上版使用條款';

  @override
  String get unsavedChangesDiscard => '捨棄並返回';

  @override
  String get paletteColorRemoved => '已從色票中刪除該顏色';

  @override
  String paletteColorSemantics(String hex) {
    return '顏色 $hex。點按選擇，長按刪除';
  }

  @override
  String get communityPlazaMenuTooltip => '選單';

  @override
  String get communityPlazaMenuSwitchAccount => '切換帳號';

  @override
  String get communityPlazaMenuAddAccount => '新增帳號';

  @override
  String get communityPlazaMenuInUse => '使用中';

  @override
  String get communityPlazaMenuFreePlan => '免費方案';

  @override
  String get communityPlazaMenuPremiumPlan => '進階版';

  @override
  String communityPlazaMenuTapToSwitch(String plan) {
    return '$plan · 點按切換';
  }

  @override
  String get communityPlazaMenuSwitchNote => '切換後，投稿和蛋白石也會變為該帳號的。';

  @override
  String communityPlazaMenuBalance(int amount) {
    return '餘額 $amount';
  }

  @override
  String get communityPlazaMenuPremiumCheck => '查看合約狀態';

  @override
  String get communityPlazaMenuMuteSettingsSub => '詞語、標籤和使用者';

  @override
  String get autofillReferenceImageTitle => '參考線稿';

  @override
  String get autofillReferenceImageHint =>
      '載入背景透明的線稿，點按每個部件所在的位置。點按的區域會塗上該部件的顏色，旁邊會顯示部件名稱。';

  @override
  String get autofillReferenceImageLoad => '載入參考線稿';

  @override
  String get autofillReferenceImageChange => '更換參考線稿';

  @override
  String get autofillReferenceImageRemove => '移除參考線稿';

  @override
  String get autofillReferenceTapTransparent => '請點按透明部分';

  @override
  String get autofillReferenceZoomIn => '放大';

  @override
  String get autofillReferenceZoomOut => '縮小';

  @override
  String get autofillReferencePan => '移動';

  @override
  String get autofillReferenceOpenColorScreen => '點按指定顏色';

  @override
  String get crossPlatformMissionTitle => '手機×Windows聯動任務';

  @override
  String get crossPlatformMissionGoal => '在手機版和Windows版中用同一帳號登入';

  @override
  String get crossPlatformMissionMobile => '手機版';

  @override
  String get crossPlatformMissionWindows => 'Windows版';

  @override
  String get crossPlatformMissionUnavailable => '無法載入聯動任務';
}
