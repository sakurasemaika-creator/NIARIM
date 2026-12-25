// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get brushFoldTriggerDepthRatio =>
      'Curve depth to start folding (× pen width)';

  @override
  String get homeTabProjects => 'Projects';

  @override
  String get homeTabShared => 'Shared';

  @override
  String get homeTabTrash => 'Trash';

  @override
  String get homeTabWorks => 'Works';

  @override
  String get homeTabBookmarked => 'Bookmarked';

  @override
  String get homeBookmarkedEmptyTitle => 'No bookmarked works to display';

  @override
  String get homeBookmarkedEmptyBody =>
      'Bookmark public works you like in Work Plaza to find them here.';

  @override
  String get homeBookmarkedHiddenTitle => 'Your bookmarks are still saved';

  @override
  String get homeBookmarkedHiddenBody =>
      'Display filters or changes to a work’s public availability may hide it. Review your display filters in Work Plaza.';

  @override
  String get homeBookmarkedLoading => 'Loading your bookmarks…';

  @override
  String get homeBookmarkedLoadFailed => 'Couldn’t load your bookmarks';

  @override
  String get homeBookmarkedSignInBody =>
      'Connect your Google account in Work Plaza to load saved bookmarks.';

  @override
  String get homeSearchHint => 'Search by project name';

  @override
  String get homeSearchHintWorks => 'Search by work name';

  @override
  String get homeSearchHintShared => 'Search by shared file name';

  @override
  String get homeSearchHintTrash => 'Search the trash by name';

  @override
  String get homeBackToSplashTooltip => 'Back to launch screen';

  @override
  String get homeFavoritesOnly => 'Favorites';

  @override
  String get homeAddSheetNewProject => 'New Project';

  @override
  String get homeAddSheetNewFolder => 'New Folder';

  @override
  String get homeSelectionAllSelect => 'Select All';

  @override
  String get homeSelectionAllDeselect => 'Deselect All';

  @override
  String homeSelectionCount(int count) {
    return '$count selected';
  }

  @override
  String get homeMoveToTrash => 'Move to Trash';

  @override
  String homeMoveToTrashConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Move $count items to the trash?',
      one: 'Move $count item to the trash?',
    );
    return '$_temp0';
  }

  @override
  String get commonMove => 'Move';

  @override
  String get homeShareFileDialogTitle => 'Shared File';

  @override
  String homeSharedFileTooLarge(String size) {
    return 'The shared file is too large to open. This device can open files up to $size.';
  }

  @override
  String homeSharedFileNoSpace(String size) {
    return 'There isn’t enough free space on this device to open the shared file. Free up at least $size more, then open it again.';
  }

  @override
  String get homeSharedFileUnreadable =>
      'Couldn’t open the shared file. Save the file again and try opening it.';

  @override
  String get homeShareFileDialogContent =>
      'Save the work in this shared file to “Received” in Shared?';

  @override
  String homeMissingFontsSnackbar(String names) {
    return 'Missing fonts: $names';
  }

  @override
  String get homeSharedImportedSnackbar => 'Added to “Received” in Shared';

  @override
  String get homeSharedImportedWithAutofillSnackbar =>
      'Added to “Received” in Shared, along with its autofill settings';

  @override
  String homeSharedImportFailedSnackbar(String error) {
    return 'Failed to load the shared file: $error';
  }

  @override
  String get homeViewModeLarge => 'Large';

  @override
  String get homeViewModeMedium => 'Medium';

  @override
  String get homeViewModeSmall => 'Small';

  @override
  String get homeViewModeDetail => 'Detail';

  @override
  String get homeViewLayoutHeading => 'Layout';

  @override
  String get homeViewLayoutTiles => 'Tiles';

  @override
  String get homeViewSizeHeading => 'Size';

  @override
  String get homeSortFieldName => 'Name';

  @override
  String get homeSortFieldUpdated => 'Updated';

  @override
  String get homeSortDirectionAscTooltip =>
      'Ascending (tap to switch to descending)';

  @override
  String get homeSortDirectionDescTooltip =>
      'Descending (tap to switch to ascending)';

  @override
  String get homeSharedEmpty => 'No shared projects';

  @override
  String homeProjectMeta(int fps, String duration) {
    return '${fps}fps · ${duration}s';
  }

  @override
  String get homeTrashLoadingFiles =>
      'Loading exported works and shared files you created…';

  @override
  String get homeTrashEmpty => 'Trash is empty';

  @override
  String homeTrashNoMatchTitle(String query) {
    return 'Nothing in the Trash matches “$query”';
  }

  @override
  String get homeTrashNoKindTitle =>
      'Nothing of the selected types is in the Trash';

  @override
  String homeTrashNoKindMatchTitle(String query) {
    return 'Nothing of the selected types matches “$query”';
  }

  @override
  String homeTrashDeletedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Deleted $dateString';
  }

  @override
  String get homePermanentDelete => 'Delete Permanently';

  @override
  String get homePermanentDeleteConfirmTitle => 'Delete permanently?';

  @override
  String get homePermanentDeleteConfirmBody => 'This cannot be undone.';

  @override
  String get homeWorksEmpty => 'No exported works yet';

  @override
  String get homeWorksEmptyHint =>
      'Export a video or GIF from the timeline to see it here.';

  @override
  String get homeWorkFolderEmpty => 'No exported works in this folder';

  @override
  String get homeSharedFolderEmpty => 'No shared projects in this folder';

  @override
  String homeDeleteFolderKeepContents(String name) {
    return '“$name” will be deleted. Its contents will return to the main list and will not be deleted.';
  }

  @override
  String get homeShareOpenWith => 'Share / Open with…';

  @override
  String get homePreviewFailed => 'Unable to play preview';

  @override
  String get homeFirstLaunchMessage => 'You can create hand-drawn animations';

  @override
  String get homeFirstLaunchStart => 'Get Started';

  @override
  String get homeFirstLaunchSaveFailed =>
      'Couldn’t save that you’ve seen this welcome message. Press “Get Started” to try again.';

  @override
  String get settingsScreenTitle => 'Settings';

  @override
  String get settingsBasicTitle => 'Basic';

  @override
  String get settingsBasicSubtitle => 'FPS, language, drawing area';

  @override
  String get settingsBasicSheetTitle => 'Basic Settings';

  @override
  String get settingsDefaultFps => 'Default FPS';

  @override
  String get settingsDefaultFpsSubtitle => 'Initial value for new projects';

  @override
  String get settingsLanguage => 'Language';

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
  String get settingsSearchHint => 'Search settings...';

  @override
  String get settingsPerformanceTitle => 'Performance';

  @override
  String get settingsPerformanceSubtitle =>
      'Quality settings, undo history, trash, performance';

  @override
  String get settingsGestureTitle => 'Gestures';

  @override
  String get settingsGestureSubtitle => 'Two-finger tap, long press';

  @override
  String get settingsPenTitle => 'Pen Input';

  @override
  String get settingsPenSubtitle => 'Pressure, tilt, pen buttons';

  @override
  String get settingsWorkspaceTitle => 'Workspace';

  @override
  String get settingsWorkspaceSubtitle => 'Toolbar editing, panel layout';

  @override
  String get settingsBucketTitle => 'Bucket Fill';

  @override
  String get settingsBucketSubtitle => 'Tolerance, expand, fill under lines';

  @override
  String get settingsThemeTitle => 'Theme & Appearance';

  @override
  String get settingsThemeSubtitle => 'Theme colors, text and background';

  @override
  String get settingsNotificationsSubtitle =>
      'Push notifications on this device, work posts and publications';

  @override
  String get settingsWatermarkTitle => 'Watermark';

  @override
  String get settingsWatermarkSubtitle => 'Custom watermark';

  @override
  String get settingsTransferTitle => 'Transfer';

  @override
  String get settingsTransferSubtitle =>
      'Export/import settings, materials, and brushes to another device';

  @override
  String get settingsStorageSubtitle =>
      'See what uses space, clean up, or erase all data';

  @override
  String get settingsFontTitle => 'Font Management';

  @override
  String get settingsFontSubtitle => 'Add, search, and remove TTF/OTF fonts';

  @override
  String get settingsNoResults => 'No matching settings found';

  @override
  String get settingsTermsLicense => 'Terms & Licenses';

  @override
  String get settingsDrawingAreaTitle => 'Default Drawing Area';

  @override
  String get settingsDrawingAreaHint =>
      'Used as the initial value when creating a new project.';

  @override
  String get settingsDrawingAreaWiden => 'Expand drawing area';

  @override
  String get settingsDrawingAreaScale => 'Scale';

  @override
  String settingsScaleValue(String scale) {
    return '$scale×';
  }

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonReset => 'Reset';

  @override
  String get commonCreate => 'Create';

  @override
  String get commonChange => 'Change';

  @override
  String get commonDelete => 'Delete';

  @override
  String get confirmDeleteGenericBody =>
      'Are you sure you want to delete this? This can’t be undone.';

  @override
  String confirmDeleteNamedBody(String name) {
    return 'Delete “$name”? This can’t be undone.';
  }

  @override
  String get commonFavoriteDeleteBlocked =>
      'Can’t delete a favorited item. Remove it from favorites first.';

  @override
  String get commonSave => 'Save';

  @override
  String commonSavedAsSnackbar(String name) {
    return 'Saved as “$name”';
  }

  @override
  String get commonRestore => 'Restore';

  @override
  String get commonClose => 'Close';

  @override
  String get commonRename => 'Rename';

  @override
  String get commonCopy => 'Copy';

  @override
  String get commonCut => 'Cut';

  @override
  String get commonPaste => 'Paste';

  @override
  String get commonDuplicate => 'Duplicate';

  @override
  String commonLabelWithValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get commonOk => 'OK';

  @override
  String get gestureSettingsTitle => 'Gesture Settings';

  @override
  String get gestureTwoFingerTap => 'Two-Finger Tap';

  @override
  String get gestureThreeFingerTap => 'Three-Finger Tap';

  @override
  String get gestureFourOrMoreFingerTap => 'Four-or-More-Finger Tap';

  @override
  String get gestureTwoFingerSwipe => 'Two-Finger Swipe Left/Right';

  @override
  String get gestureLongPress => 'Long Press';

  @override
  String get gestureHoldEyedropperSection => 'Hold to sample color';

  @override
  String get gestureHoldEyedropperTitle => 'Sample color on hold';

  @override
  String get gestureHoldEyedropperHint =>
      'While drawing with the pen or eraser, holding still for a moment picks up the color under your finger as the current color.';

  @override
  String get gestureHoldEyedropperDurationLabel => 'Hold duration';

  @override
  String get gestureTouchSection => 'Finger gestures';

  @override
  String get gestureHoldEyedropperNeedsLongPress =>
      'Available when “Long Press” above is set to “Eyedropper”.';

  @override
  String get gestureHoldEyedropperUseLongPress =>
      'Set Long Press to Eyedropper';

  @override
  String gestureHoldEyedropperSecondsValue(String seconds) {
    return '${seconds}s';
  }

  @override
  String get gestureActionUndo => 'Undo';

  @override
  String get gestureActionRedo => 'Redo';

  @override
  String get gestureActionEyedropper => 'Eyedropper';

  @override
  String get gestureActionPanTool => 'Pan Tool';

  @override
  String get gestureActionEraserToggle => 'Toggle Eraser';

  @override
  String get gestureActionBrushToggle => 'Toggle Brush';

  @override
  String get gestureActionFrameMove => 'Move Frame';

  @override
  String get gestureActionNextTool => 'Quick Tool Switch';

  @override
  String get gestureActionOnionSkinToggle => 'Onion Skin On/Off';

  @override
  String get gestureActionNone => 'Do Nothing';

  @override
  String get homeDrawerAppTagline => 'Hand-drawn animation app';

  @override
  String get homeDrawerAutofillPreset => 'Autofill Settings';

  @override
  String get homeDrawerSettings => 'Settings';

  @override
  String get gestureActionNoneShort => 'None';

  @override
  String get pressureTryDrawHint =>
      'Try drawing with this setting (with a stylus, actual pressure is reflected)';

  @override
  String get pressureTryDrawClear => 'Clear';

  @override
  String get penSettingsStabilizationSection => 'Stabilization';

  @override
  String get penSettingsStabilizationStrength => 'Strength';

  @override
  String get penSettingsStabilizationHint =>
      'Smooths out small shakes of the pen tip so lines come out smooth. The stronger it is, the less shake remains, but the line trails slightly behind the pen tip. At 0 there is no smoothing. The same strength applies to every brush.';

  @override
  String get penSettingsTitle => 'Pen Input Settings';

  @override
  String get penSettingsPalmRejectionTitle => 'Palm rejection';

  @override
  String get penSettingsPalmRejectionHint =>
      'Prevents accidental input from single-finger touches while using a stylus. Gestures with two or more fingers remain available.';

  @override
  String get penSettingsCurveSection => 'Pressure Curve';

  @override
  String get penSettingsCurveHint =>
      'A weaker setting ramps up gradually with pressure; a stronger setting ramps up sharply.';

  @override
  String get penSettingsCurveWeak => 'Weak';

  @override
  String get penSettingsCurveNormal => 'Normal';

  @override
  String get penSettingsCurveStrong => 'Strong';

  @override
  String get penSettingsCurveCustom => 'Custom';

  @override
  String get penSettingsCustomGraphHint =>
      'Tap an empty spot on the graph to add a point, drag a point to move it, or double-tap a point to remove it (the start and end points can’t be removed).';

  @override
  String get penSettingsGraphAxes =>
      'Horizontal: pen pressure. Vertical: effect on line width and opacity.';

  @override
  String get penSettingsResetCurveButton => 'Reset to default';

  @override
  String get penSettingsPerBrushNote =>
      '* The “Apply to size/opacity” pressure setting is per-brush (change it in the brush settings panel).';

  @override
  String get penSettingsButtonSection => 'Pen Button Settings';

  @override
  String get penSettingsButton1 => 'Button 1';

  @override
  String get penSettingsButton2 => 'Button 2';

  @override
  String get bucketSettingsTitle => 'Bucket Fill Settings';

  @override
  String get bucketSettingsToleranceSection => 'Color tolerance';

  @override
  String get bucketSettingsToleranceHint =>
      'Adjusts how much color difference from the tapped pixel is still treated as the same area. Higher values let fills spread further across blurry color boundaries.';

  @override
  String get bucketSettingsExpandSection => 'Expand';

  @override
  String get bucketSettingsExpandHint =>
      'Expands the filled area outward by the given number of pixels, covering small gaps left near the line art.';

  @override
  String get bucketSettingsUnderLineTitle => 'Fill under lines';

  @override
  String get bucketSettingsUnderLineHint =>
      'Instead of painting over the line art directly, the expanded fill blends in behind existing pixels, keeping the line’s appearance while closing gaps in its anti-aliased edges.';

  @override
  String get bucketSettingsUnderLineDisabledHint =>
      'Has no effect while “Expand” is 0px.';

  @override
  String fontCatalogSearchHint(int count) {
    return 'Search by font name... ($count fonts)';
  }

  @override
  String get fontCatalogCategories => 'Font categories';

  @override
  String get fontCatalogAll => 'All';

  @override
  String get fontCatalogNoResults => 'No matching fonts found';

  @override
  String get rulerPanelTitle => 'Ruler';

  @override
  String get rulerTypeLine => 'Straight Ruler';

  @override
  String get rulerTypeEllipse => 'Ellipse Ruler';

  @override
  String get rulerTypeRadial => 'Radial Ruler';

  @override
  String get rulerTypeOnePoint => 'One-Point Perspective';

  @override
  String get rulerTypeTwoPoint => 'Two-Point Perspective';

  @override
  String get rulerTypeThreePoint => 'Three-Point Perspective';

  @override
  String get rulerTypeFisheye => 'Fisheye Perspective';

  @override
  String get rulerTypeCurve => 'Curve ruler';

  @override
  String get rulerTypeRotational => 'Rotational symmetry ruler';

  @override
  String get rulerTypeRadialMirror => 'Radial mirror ruler';

  @override
  String get rulerTypeMirror => 'Mirror ruler';

  @override
  String get rulerSnap => 'Snap to ruler';

  @override
  String get rulerDivisions => 'Divisions';

  @override
  String get compositionGuideTitle => 'Composition guides';

  @override
  String get compositionGuideGoldenSpiral => 'Golden spiral';

  @override
  String get compositionGuidePhiGrid => 'Phi grid';

  @override
  String get compositionGuideGoldenTriangles => 'Golden triangles';

  @override
  String get compositionGuideRuleOfThirds => 'Rule of thirds';

  @override
  String get compositionGuideDiagonalMethod => 'Diagonal method';

  @override
  String get compositionGuideDynamicSymmetry => 'Dynamic symmetry';

  @override
  String get compositionGuideRotate90 => 'Rotate 90°';

  @override
  String get compositionGuideFlipHorizontal => 'Flip horizontally';

  @override
  String get compositionGuideHintLocked =>
      'Golden ratio locked. Move, rotate and resize without distortion.';

  @override
  String get compositionGuideHintFree =>
      'Free aspect ratio. Drag each corner to adjust width and height.';

  @override
  String get transferScreenTitle => 'Transfer (.niatra)';

  @override
  String get transferInstructionHint =>
      'Select the items to transfer to another device.';

  @override
  String get transferItemSettings => 'Settings';

  @override
  String get transferItemMaterials => 'Materials';

  @override
  String get transferItemBrush => 'Brushes';

  @override
  String get transferItemPresets => 'Autofill Settings';

  @override
  String get transferItemTheme => 'Theme';

  @override
  String get transferItemPalette => 'Palettes (color picker & pixel art)';

  @override
  String get transferProjectsSectionTitle => 'Projects in progress (optional)';

  @override
  String get transferProjectsHint =>
      'Select only the projects you need to include in the transfer. Selected projects are transferred in full, including their materials and fonts.';

  @override
  String get transferProjectsEmpty => 'No projects yet.';

  @override
  String get transferImport => 'Import';

  @override
  String get transferExport => 'Export';

  @override
  String get transferExportSuccessSnackbar => 'Exported the .niatra file';

  @override
  String get transferImportSuccessSnackbar => 'Imported the .niatra file';

  @override
  String transferImportAddedCopiesSnackbar(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Imported the .niatra file. $count items were different on this device, so this device’s versions were kept and the imported ones were added under names such as “$name”',
      one:
          'Imported the .niatra file. 1 item was different on this device, so this device’s version was kept and the imported one was added as “$name”',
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
          '$count imported shortcuts, such as “$name” ($combo), were not added because this device uses the same keys for other actions. To use them, add them with other keys in the Shortcuts settings',
      one:
          'The imported shortcut “$name” ($combo) was not added because this device uses the same keys for another action. To use it, add it with other keys in the Shortcuts settings',
    );
    return '$_temp0';
  }

  @override
  String get folderManagementTitle => 'Folder Management';

  @override
  String get folderManagementCreateNew => 'New';

  @override
  String get folderManagementEmpty => 'No folders yet';

  @override
  String get folderCreateFailed => 'Couldn’t create the folder. Try again.';

  @override
  String get folderChangesSaveFailed =>
      'Couldn’t save the folder changes. Try again.';

  @override
  String get folderChangesPartiallySaved =>
      'Only some changes were saved. Check the list and try again.';

  @override
  String get folderNameLabel => 'Folder Name';

  @override
  String get folderMoveToTitle => 'Move to Folder';

  @override
  String folderMoveSheetSemanticsLabel(String name) {
    return 'Move “$name” to a folder';
  }

  @override
  String folderColorOptionSemanticsLabel(String code) {
    return 'Folder color $code';
  }

  @override
  String colorPickerCurrentColorSemanticsLabel(String code) {
    return 'Selected color $code';
  }

  @override
  String get folderNone => 'No Folder';

  @override
  String folderMovedIntoSnackbar(String folder) {
    return 'Moved to “$folder”';
  }

  @override
  String get folderMovedOutSnackbar => 'Moved out of the folder';

  @override
  String creativeFolderDeleteBody(String name) {
    return 'Delete “$name”? Its items will move to “No Folder”.';
  }

  @override
  String get creativeAssetNameLabel => 'Name';

  @override
  String creativeAssetNameEmptyHint(String defaultName) {
    return 'If left empty, it will be created as “$defaultName”.';
  }

  @override
  String get commonAdd => 'Add';

  @override
  String get commonSearch => 'Search';

  @override
  String get autofillPresetSelectionTitle => 'Autofill settings to use';

  @override
  String get autofillPresetSelectionHint =>
      'Choosing only the autofill settings used in this project keeps the part-assignment list shorter and easier to browse.';

  @override
  String autofillPresetSelectionPartCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count parts',
      one: '$count part',
    );
    return '$_temp0';
  }

  @override
  String get autofillPresetSelectionButton => 'Select autofill settings to use';

  @override
  String autofillPresetSelectionCountLabel(int count) {
    return 'Autofill settings: $count selected';
  }

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonFavoriteToggle => 'Toggle favorite';

  @override
  String get commonIncrease => 'Increase';

  @override
  String get commonDecrease => 'Decrease';

  @override
  String get commonPlay => 'Play';

  @override
  String get commonPause => 'Pause';

  @override
  String get fontCatalogDownloadTooltip => 'Download font';

  @override
  String get timelineBackToCanvasTooltip => 'Save and return to canvas';

  @override
  String get timelineBackToProjectListTooltip => 'Back to project list';

  @override
  String get timelineBackToProjectListSaveButton => 'Save and go back';

  @override
  String get timelineSkipToStart => 'Skip to first frame';

  @override
  String get timelineStepBack => 'Step back one frame';

  @override
  String get timelineStepForward => 'Step forward one frame';

  @override
  String get timelineSkipToEnd => 'Skip to last frame';

  @override
  String get timelineLoopOnTooltip => 'Loop playback: ON (tap to turn off)';

  @override
  String get timelineLoopOffTooltip => 'Loop playback: OFF (tap to turn on)';

  @override
  String get quickToolPanelTitle => 'Quick Tool Settings';

  @override
  String get quickToolBrushUnavailable => 'Brush unavailable';

  @override
  String get quickToolEmpty => 'No tools added yet';

  @override
  String get quickToolAddCurrentBrush => 'Add Current Brush';

  @override
  String get quickToolEraser => 'Eraser';

  @override
  String get quickToolEyedropper => 'Dropper';

  @override
  String get quickToolBucket => 'Bucket';

  @override
  String quickToolSizeDialogTitle(String brushName) {
    return '$brushName Size';
  }

  @override
  String get settingsShortcutTitle => 'Shortcuts';

  @override
  String get settingsShortcutSubtitle =>
      'Assign tools and actions to a keyboard or shortcut device';

  @override
  String get shortcutSettingsTitle => 'Shortcuts';

  @override
  String get shortcutSettingsHint =>
      'Assign keys on a keyboard or shortcut device (such as a left-hand keypad) to tools (down to a specific brush and size) or actions like Undo/Redo. Works in both Canvas and Timeline mode.';

  @override
  String get shortcutEmpty => 'No shortcuts registered';

  @override
  String get shortcutResetButton => 'Restore default shortcuts';

  @override
  String get shortcutResetConfirmTitle => 'Restore the default shortcuts?';

  @override
  String get shortcutResetConfirmBody =>
      'Shortcuts you added will be removed, and the ones you changed or deleted will go back to their original keys.';

  @override
  String get shortcutResetConfirmAction => 'Restore';

  @override
  String get shortcutResetDone => 'Default shortcuts restored.';

  @override
  String get shortcutCaptureTitle => 'Press a key';

  @override
  String get shortcutCaptureHint =>
      'Press the key combination you want to assign (you can hold Ctrl/Shift/Alt etc. at the same time). Press Esc to cancel.';

  @override
  String shortcutChooseActionTitle(String combo) {
    return 'What should $combo do?';
  }

  @override
  String get shortcutActionTypeTool => 'Select a tool';

  @override
  String get shortcutActionTypeCommand => 'Main action';

  @override
  String get shortcutCommandUndo => 'Undo';

  @override
  String get shortcutCommandRedo => 'Redo';

  @override
  String get shortcutCommandToggleLayerPanel => 'Toggle Layer Panel (Canvas)';

  @override
  String get shortcutCommandPlayPause => 'Play/Pause (Timeline)';

  @override
  String get shortcutCommandPreviousFrame => 'Previous Frame (Timeline)';

  @override
  String get shortcutCommandNextFrame => 'Next Frame (Timeline)';

  @override
  String get shortcutCommandSelectAll => 'Select All';

  @override
  String get shortcutCommandCopy => 'Copy';

  @override
  String get shortcutCommandCut => 'Cut';

  @override
  String get shortcutCommandPaste => 'Paste';

  @override
  String get shortcutConflictTitle => 'Already assigned';

  @override
  String shortcutBindingName(String key, String action) {
    return '$key: $action';
  }

  @override
  String shortcutConflictBody(String combo, String existingLabel) {
    return '$combo is already assigned to “$existingLabel”. Overwrite it?';
  }

  @override
  String get shortcutConflictOverwrite => 'Overwrite';

  @override
  String get materialListTitle => 'Materials';

  @override
  String materialRemoveUnused(int count) {
    return 'Remove Unused ($count)';
  }

  @override
  String get materialEmptyTitle => 'No materials';

  @override
  String get materialEmptyHint =>
      'Add images, videos, or audio from the timeline and they will appear here';

  @override
  String get materialUsedLabel => 'In use';

  @override
  String get materialUnusedLabel => 'Unused';

  @override
  String get materialMissingLabel => 'Missing';

  @override
  String get materialDeleteTooltipUsed => 'Cannot delete while in use';

  @override
  String get materialRemoveOneConfirmTitle => 'Delete this material?';

  @override
  String get materialRemoveUnusedConfirmTitle => 'Delete all unused materials?';

  @override
  String get materialRemoveUnusedConfirmBody =>
      'This will delete all materials not referenced anywhere in the project. This cannot be undone.';

  @override
  String materialRemovedSnackbar(int count) {
    return 'Removed $count unused material(s)';
  }

  @override
  String get watermarkEmptyTitle => 'No watermarks yet';

  @override
  String get watermarkEmptyHint =>
      'Tap the + button to add an image or text watermark';

  @override
  String get watermarkAddFromImage => 'Add from Image';

  @override
  String get watermarkAddText => 'Enter Text';

  @override
  String get watermarkImageImportFailed =>
      'Couldn’t load the image. Please choose another one.';

  @override
  String get watermarkAddedSnackbar => 'Watermark added';

  @override
  String get watermarkTextDialogTitle => 'Add Text Watermark';

  @override
  String get watermarkTextFieldLabel => 'Text to display';

  @override
  String get watermarkTextColorLabel => 'Text Color';

  @override
  String get watermarkTextColorTapHint => 'Tap to choose a color';

  @override
  String get watermarkDropShadowLabel => 'Drop shadow';

  @override
  String get watermarkShadowColorLabel => 'Shadow color';

  @override
  String get watermarkShadowOffsetXLabel => 'Shadow offset X';

  @override
  String get watermarkShadowOffsetYLabel => 'Shadow offset Y';

  @override
  String get watermarkShadowBlurLabel => 'Shadow blur';

  @override
  String get watermarkOutlineLabel => 'Outline';

  @override
  String get watermarkOutlineColorLabel => 'Outline color';

  @override
  String get watermarkOutlineWidthLabel => 'Outline width';

  @override
  String get premiumActiveLabel => 'Premium Active';

  @override
  String get premiumVsTitle => 'Free vs Premium';

  @override
  String get premiumHeroTitle => 'Up to 2 hours. Hide the end card.';

  @override
  String get premiumHeroHighlightDuration => 'Up to 2 hours';

  @override
  String get premiumHeroHighlightWatermark =>
      'Show or hide the official end mark';

  @override
  String get premiumHeroHighlightGrading => 'Tone curve /\nlevels';

  @override
  String get premiumPlanSectionTitle => 'Plans';

  @override
  String get premiumCheckoutPending => 'Google Play checkout is in progress.';

  @override
  String get premiumCheckoutStartFailed =>
      'Google Play checkout could not open. Select a plan to try again.';

  @override
  String get premiumErrorSignInRequired =>
      'To purchase, sign in with your Google account and connect to the server that confirms purchases.';

  @override
  String get premiumErrorStoreUnavailable =>
      'Cannot connect to Google Play. Check your connection and try again.';

  @override
  String get premiumErrorProductUnavailable =>
      'Plan details could not be loaded. Please try again later.';

  @override
  String get premiumErrorVerifierUnavailable =>
      'Purchases cannot start because the server that confirms them is unavailable. Please try again later.';

  @override
  String get premiumErrorNotConfirmed =>
      'The purchase could not be confirmed with the server. Use “Restore Purchases” to check again.';

  @override
  String get premiumErrorNoValidPurchase =>
      'No valid Google Play purchase was found.';

  @override
  String get premiumErrorVerificationFailed =>
      'The purchase could not be confirmed. Use “Restore Purchases” to check again.';

  @override
  String get premiumErrorPurchaseFailed =>
      'The purchase could not be completed. Please try again.';

  @override
  String get premiumRestoreFailed =>
      'Purchases could not be restored. Please try again.';

  @override
  String get premiumStoreUnavailable =>
      'Could not load purchase information from the store. Check your connection and try again.';

  @override
  String get premiumYearlyTitle => 'Yearly Plan';

  @override
  String get premiumYearlyPrice => '¥5,500/year';

  @override
  String get premiumYearlyOriginalPrice => '¥6,600';

  @override
  String get premiumMonthlyTitle => 'Monthly Plan';

  @override
  String premiumYearlyPerMonth(String price) {
    return '$price per month';
  }

  @override
  String premiumYearlySaving(String price) {
    return 'Save $price compared with 12 months of the Monthly Plan';
  }

  @override
  String get premiumRestorePurchases => 'Restore Purchases';

  @override
  String get premiumManageSubscription => 'Manage subscription in Google Play';

  @override
  String get premiumManageSubscriptionFailed =>
      'Couldn’t open the subscriptions page in Google Play.';

  @override
  String get premiumCheckoutStartFailedMicrosoft =>
      'Microsoft Store checkout could not open. Select a plan to try again.';

  @override
  String get desktopOAuthBrowserSuccess =>
      'You’re signed in to NIARIM. You can close this tab.';

  @override
  String get desktopOAuthBrowserFailure =>
      'Sign-in to NIARIM didn’t complete. You can close this tab.';

  @override
  String get premiumManageSubscriptionMicrosoft =>
      'Manage subscription in your Microsoft account';

  @override
  String get premiumManageSubscriptionFailedMicrosoft =>
      'Couldn’t open the subscriptions page in your Microsoft account.';

  @override
  String get premiumAutoRenewNoteMicrosoft =>
      'Monthly and annual plans renew automatically until you cancel. You can cancel at any time in your Microsoft account under “Services & subscriptions”.';

  @override
  String get premiumCancelSubscription => 'Cancel subscription';

  @override
  String get premiumCancelDialogTitle => 'Cancel your subscription?';

  @override
  String premiumCancelDialogBody(String date) {
    return 'Cancelling stops auto-renewal, so you won’t be charged again. You can keep using Premium until $date. The period you already paid for isn’t refunded.';
  }

  @override
  String get premiumCancelDialogConfirm => 'Cancel subscription';

  @override
  String get premiumCancelDialogBack => 'Back';

  @override
  String get premiumCancelCompleted =>
      'Cancelled. You can keep using Premium until the end of the current period.';

  @override
  String get premiumErrorCancelFailed =>
      'Couldn’t cancel the subscription. Please try again later.';

  @override
  String get premiumRestoreNothingFound =>
      'No purchase to restore was found for this Google account. Check that you’re signed in with the Google account you used to buy.';

  @override
  String get premiumRestoreSignInRequired =>
      'To restore purchases, sign in with the Google account you used to buy.';

  @override
  String get premiumRestoredSnackbar =>
      'Your purchase was restored. Premium is active.';

  @override
  String get premiumComparisonFeature => 'Feature';

  @override
  String get premiumComparisonFree => 'Free';

  @override
  String get premiumFeatureDrawing => 'Drawing & Animation';

  @override
  String get premiumFeatureTimeline => 'Timeline';

  @override
  String get premiumFeatureExport => 'Video Export';

  @override
  String get premiumDurationExportNote =>
      'Exporting all of a project longer than 90 seconds requires Premium or the extended duration benefit. You can export the first 90 seconds.';

  @override
  String get premiumFeatureMaxDuration => 'Max Duration';

  @override
  String get premiumFeatureEndLogo => 'Official End Mark';

  @override
  String get premiumFeatureMakingEndLogo =>
      'Official End Mark on Making-of Videos';

  @override
  String get premiumFeatureGifCornerLogo => 'NIARIM Logo in the Corner of GIFs';

  @override
  String get premiumFeatureWatermark => 'Add and Edit Your Own Watermark';

  @override
  String get premiumFeatureToneCurve => 'Tone Curve';

  @override
  String get premiumFeatureLevelCorrection => 'Levels';

  @override
  String get premiumFeatureAds => 'Ads';

  @override
  String get premiumFeatureCommunityUpload => 'Work Plaza Uploads per Day';

  @override
  String get premiumValueYes => 'Yes';

  @override
  String get premiumValueNo => 'No';

  @override
  String get premiumValueRemovable => 'Removable';

  @override
  String get premiumValueDuration2Hours => '2 hours';

  @override
  String get premiumValueDuration90Sec => '1.5 min';

  @override
  String get premiumValueUploadFree => '1 work';

  @override
  String get premiumValueUploadPremium => '3 works';

  @override
  String get premiumPlanRecommendedBadge => 'Recommended';

  @override
  String get premiumMonthlyPrice => '¥550/month';

  @override
  String get toolbarItemPen => 'Pen';

  @override
  String get toolbarItemEraser => 'Eraser';

  @override
  String get toolbarItemBucket => 'Bucket';

  @override
  String get toolbarItemEyedropper => 'Eyedropper';

  @override
  String get toolbarItemFinger => 'Finger';

  @override
  String get toolbarItemPan => 'Hand';

  @override
  String get toolbarItemSelect => 'Select';

  @override
  String get toolbarItemText => 'Text';

  @override
  String get toolbarItemShape => 'Shape';

  @override
  String get toolbarItemColor => 'Color';

  @override
  String get workspaceScreenTitle => 'Workspace Settings';

  @override
  String get workspaceToolbarEditSection => 'Toolbar Editing';

  @override
  String get workspaceToolbarEditHint =>
      'Select which tools to show with the checkboxes, and drag to reorder them.';

  @override
  String get workspaceToolbarPcOnlyHint =>
      'Only shown in the toolbar in landscape orientation';

  @override
  String get workspaceToolbarPanDisabledHint =>
      'Not available in smartphone mode';

  @override
  String get workspaceResetToolbarDefault => 'Reset to Default';

  @override
  String get workspacePanelLayoutSection => 'Panel Layout';

  @override
  String get workspaceLeftHandedMode => 'Left-Handed Mode';

  @override
  String get workspaceLeftHandedSubtitlePc =>
      'Swap the panels between left and right';

  @override
  String get workspaceLeftHandedSubtitleMobile =>
      'Only available in PC/DeX mode';

  @override
  String get workspacePcModeSection => 'PC Mode (DeX)';

  @override
  String get workspacePcModeHint =>
      'In landscape with a mouse, pen, or trackpad connected, the app switches automatically to the pro layout with panels docked in place. Set it manually here if you want to force it. Screens narrower than 600 px use the mobile layout even when PC mode is fixed.';

  @override
  String get workspacePcModeAuto =>
      'Automatic (landscape with mouse/pen/trackpad, recommended)';

  @override
  String get workspacePcModeAlwaysPc => 'Always PC Mode';

  @override
  String get workspacePcModeAlwaysMobile => 'Always Mobile Mode';

  @override
  String get workspaceSaveSection => 'Save Workspace';

  @override
  String get workspaceSaveHint =>
      'Save your left-handed mode, PC mode, toolbar, and quick tool settings under a name so you can load them again later.';

  @override
  String get workspaceLoadButton => 'Load Workspace';

  @override
  String workspaceLoadConfirmBody(String name) {
    return 'Loading “$name” will replace your current workspace settings. You can save your current settings first.';
  }

  @override
  String get workspaceEmptyToolbar => 'No tools to display';

  @override
  String get workspaceSaveDialogTitle => 'Save Workspace';

  @override
  String get workspaceSaveDialogLabel => 'Name (e.g. Animation, Line Art)';

  @override
  String get workspaceLoadRightHanded => 'Right-Handed';

  @override
  String get workspaceLoadLeftHanded => 'Left-Handed';

  @override
  String get helpScreenTitle => 'Help';

  @override
  String get helpSearchHint => 'Search...';

  @override
  String helpSearchResultCount(int count) {
    return 'Results ($count)';
  }

  @override
  String get helpNoResults => 'No matching items found';

  @override
  String get helpCategoryTool => 'Tools';

  @override
  String get helpCategoryLayer => 'Layers';

  @override
  String get helpCategoryAnimation => 'Animation';

  @override
  String get helpCategoryDrawing => 'Drawing';

  @override
  String get helpCategoryBrush => 'Brush';

  @override
  String get helpCategoryPenInput => 'Pen Input';

  @override
  String get helpCategorySave => 'Save';

  @override
  String get helpCategoryProjectManagement => 'Project Management';

  @override
  String get helpCategoryExport => 'Export';

  @override
  String get helpCategoryPremium => 'Premium';

  @override
  String get helpCategorySettings => 'Settings';

  @override
  String get helpCategoryCommunity => 'Community';

  @override
  String get helpPenToolTitle => 'Pen Tool';

  @override
  String get helpPenToolDesc =>
      'The basic tool for drawing lines on the canvas. Long-press (or swipe up) to switch between the brush, screentone, stamp, and lasso-fill sub-tools. Change the brush type in the brush panel, size and opacity with the sliders, and color with the color picker (double-tap shows a quick summary). It supports pressure and tilt from stylus/tablet devices, and adjusting the pressure curve under Settings > Pen Input lets you finely customize how pressure translates into size and opacity changes.';

  @override
  String get helpEraserToolTitle => 'Eraser Tool';

  @override
  String get helpEraserToolDesc =>
      'The counterpart to the pen tool, used to erase what you’ve drawn. Like a brush, you can adjust its size and opacity, and brush settings such as fade and stroke decay apply to it as well. Rather than “adding” to the transparent parts of a layer, it “removes” existing drawing, so the layer below becomes visible through it.';

  @override
  String get helpBucketToolTitle => 'Bucket Tool';

  @override
  String get helpBucketToolDesc =>
      'Fills an enclosed area all at once. Tap inside an area enclosed by line art and the whole area is filled with the selected color (or screentone). If there are gaps in the line art, the fill can spread into unintended areas, so it helps to make sure the line art is properly closed before using it. You can switch between flat fill and screentone fill in the settings. Detailed settings (tolerance, expand px, fill under lines, join open lines and fill) can be adjusted from the “Bucket Fill” section in Settings.';

  @override
  String get helpLassoFillTitle => 'Lasso Fill';

  @override
  String get helpLassoFillDesc =>
      'Trace with your finger to form a polygonal area, then fill the inside all at once. Unlike the bucket tool, you can define the area yourself even where the line art isn’t closed, making it well suited for complex shapes or areas with gaps in the lines. With “Fill enclosed area” on, every area closed by lines inside your lasso is filled at once, however many there are, as with the bucket (the space between the lasso and the drawing is left as it is). In this mode, “Close the gap between lines and fill” sets how faint a pixel can be before it no longer counts as a line, and “Join open lines and fill” closes the gaps in open lines before filling.';

  @override
  String get helpEyedropperToolTitle => 'Eyedropper Tool';

  @override
  String get helpEyedropperToolDesc =>
      'Picks up the color at the tapped position and sets it as the drawing color. It samples the composited look of all layers as actually displayed on screen, so it accurately picks up the “color as seen” even where multiple layers overlap.';

  @override
  String get helpSelectToolTitle => 'Select Tool';

  @override
  String get helpSelectToolDesc =>
      'Selects part of the canvas so you can move, rotate, or scale just that area. Long-press to choose from three selection methods: “Rectangle Select,” “Lasso Select” (freeform enclosure), or “Auto Select” (magic wand — automatically groups areas of similar color). While a selection is active, an outline marks the selected area on the canvas, and the same area stays fixed across all frames and layers until you deselect. In Lasso Select, turning on “Snap to lines” looks at the areas the line art divides the canvas into, the way a bucket fill does, and selects only the areas lying mostly inside your lasso. The edge of the selection runs exactly along the outer edge of the line art: the lines around those areas and inside them are selected with them (a line running on out of the outline is cut where it leaves it). Filled colors count as areas of their own, as for a bucket fill, so a layer with fills and lines is selected along the shape of the drawing too. Breaks in a line up to the “Gap tolerance” width are treated as closed. If there is no line art inside the lasso, the lasso is selected as drawn. The lines are taken from the selection reference (“Working layer only” / “All visible layers”).';

  @override
  String get helpFingerToolTitle => 'Finger Tool (Warp Tool)';

  @override
  String get helpFingerToolDesc =>
      'Warps pixels by pushing them in the direction you drag your finger, like smearing wet paint with a finger. It’s used less for fine corrections and more when you want to organically warp lines you’ve already drawn to give them more expression.';

  @override
  String get helpShapeToolTitle => 'Shape Tool';

  @override
  String get helpShapeToolDesc =>
      'Draws precise shapes such as lines, rectangles, and circles by dragging. Dragging from the start point to the end point previews the shape live, and it is finalized when you lift your finger. Handy when you need straight lines or perfect circles that are hard to draw freehand.';

  @override
  String get helpTextToolTitle => 'Text Tool';

  @override
  String get helpTextToolDesc =>
      'Places text on the canvas. You can choose the font, size, color, and vertical/horizontal writing direction. Vertical writing supports automatic rotation of half-width alphanumerics, tate-chu-yoko (keeping numbers horizontal within vertical text), and ruby (furigana). Placed text is baked in as pixels when exported as well. With the text tool, tap placed text to edit it, or drag it to move it. New text starts with the format of the last text you confirmed. A screen where you can add, search, and remove fonts available in the text tool. Additional free fonts beyond the bundled defaults are downloaded on demand from here, in order to keep the initial install size down.';

  @override
  String get helpQuickToolTitle => 'Quick Tool';

  @override
  String get helpQuickToolDesc =>
      'Register combinations of brushes and tools you use often, and cycle through them with a single button tap. Long-press or swipe up on the Quick Tool button (circular arrows) on the canvas to open a management popup where you can add, reorder, and remove entries. Drag to change their order.';

  @override
  String get helpLayerTitle => 'Layers';

  @override
  String get helpLayerDesc =>
      'A system that lets you draw on a single canvas across multiple transparent “layers.” By drawing line art, coloring, and backgrounds on separate layers, you can redo just the coloring later or swap out the background without erasing the line art. Layers stacked higher appear in front on screen. Each layer row has one-tap buttons to delete it or merge it with the layer below, and a button at the top of the layer panel lets you merge all visible layers at once.';

  @override
  String get helpClearDrawingTitle => 'Clearing a frame or layer';

  @override
  String get helpClearDrawingDesc =>
      'These actions erase drawn artwork all at once. “Clear this frame’s drawing” is next to the flip buttons in the top bar on PC, and in the edit menu on phones. It erases the artwork on that frame’s own drawing layers, including hidden layers, while locked layers, common layers, text, and materials remain. “Clear drawing” for a single layer is a button at the top of the layer window on PC, and in the layer menu on phones. If a selection is active, only the inside of the selection is erased; for a common layer, the artwork is erased in every frame where it appears; for a material layer, the material is removed from that one frame only and still shows before and after. Both actions ask for confirmation first and can be undone.';

  @override
  String get helpBlendModeTitle => 'Blend Mode';

  @override
  String get helpBlendModeDesc =>
      'Changes how a layer is composited with the layers below it. Often used when layering screentones or color effects.\nNormal: Layers as-is.\nMultiply: Darkens by multiplying with the layer below. The standard choice for shadows.\nScreen: Brightens by adding light. Good for glow effects.\nOverlay: Darkens dark areas and brightens light areas, increasing contrast.\nAddition (Glow): Simply adds colors together. Good for light streak effects.\nSubtract: Subtracts colors, producing a dark, sunken look.\nDarken: Keeps whichever color is darker between the two layers.\nLighten: Keeps whichever color is lighter between the two layers.\nColor Burn: Darkens and saturates the color below.\nColor Dodge: Brightens and saturates the color below.\nHard Light: A stronger version of Overlay contrast.\nSoft Light: A gentler version of Overlay contrast. Good for soft shading.\nDifference: Shows the difference between the two colors. Useful for checking color misalignment.\nHue / Saturation / Color / Luminosity: Applies only that one property (hue, saturation, color, or brightness) from this layer onto the one below.\nLinear Burn: Adds the two colors then subtracts the baseline, producing a strong darkening effect.\nLinear Dodge: Linearly adds the two colors to brighten. This is a separate blend mode from Addition (Glow): when the layer is semi-transparent, Addition (Glow) comes out brighter.\nVivid Light: Switches between burn and dodge based on the upper color for very strong contrast.\nLinear Light: Linearly raises or lowers brightness based on the upper color.\nPin Light: Replaces toward the darker or lighter side depending on the upper color.\nHard Mix: Thresholds the Vivid Light result for hard, primary-color separation.\nExclusion: A softer inversion/difference effect than Difference.\nDivide: Divides the lower color by the upper color, useful for bright correction and emphasizing color differences.\nIn the blend mode list, each mode shows a sample of red, yellow, blue, white and black laid over colors from dark to light (the lower part of the sample shows them half transparent).';

  @override
  String get helpClippingTitle => 'Clipping';

  @override
  String get helpClippingDesc =>
      'Restricts display to the opaque pixels of the nearest non-clipped drawing layer below it in the same folder. For example, put a shadow layer above a base-color layer and enable clipping, and the shadow stays inside the base color. If you clip a coloring layer placed above line art, the color lands only on the lines themselves, so put the base color underneath to prevent spill. Consecutive clipped layers all follow the layer below them.';

  @override
  String get helpCommonLayerTitle => 'Common Layer';

  @override
  String get helpCommonLayerDesc =>
      'Ordinary layers are independent per frame, but a common layer shares the same content across multiple frames and scenes. Elements that don’t move between frames, like backgrounds, can be drawn once instead of redrawn for every frame. It’s shown as a dedicated track on the timeline. Converts a normal layer into a common layer (one that keeps showing the same content across multiple frames). You can also merge the currently visible layers into one before converting. Saves you redrawing something like a background that stays the same every frame.';

  @override
  String get helpAutoFillTitle => 'Autofill';

  @override
  String get helpAutoFillDesc =>
      'Automatically fills the areas you outline with lines, based on a pre-made “autofill setting” (a combination of colors and screentones per part). It greatly reduces coloring work in hand-drawn animation, where the same character is drawn over and over.\nAdd one “Autofill lineart layer” for each part (skin, hair, shadow, and so on), and assign its part with “Assign part” in the layer’s three-dot menu. On that layer, you only outline each area you want filled with closed lines that have no gaps; you don’t color anything yourself. An area whose outline has a gap isn’t filled unless you turn on “Join open lines and fill” for the part. When you run autofill, the enclosed areas are filled with the part’s color. The fill goes on the “Autofill layer” created directly below the lineart layer.\nChoosing “Run autofill” from the timeline screen’s three-dot menu lets you pick the range of frames: “Current frame only”, “Current scene”, “All frames”, or “Frame range”. With “Frame range”, set the first and last frame of the current scene by typing the numbers. The numbers are the ones shown on the timeline, and the range you last chose is remembered for each project. Autofill then runs on every autofill lineart layer in that range, whether or not it has an update mark. After you change a part’s color in the autofill settings, running it again recolors all the fills and lineart in that range to the new settings. To run it on a single layer, choose “Run autofill” from that layer’s three-dot menu in the layer panel. When you redraw the lineart or change a part’s color, an update mark appears on the timeline and layer panel to let you know the autofill needs to be run again.\nEach part in an autofill setting has a setting for how to handle the lineart color — a specified color, matching the fill color, or color tracing. Every time autofill runs, the lineart is recolored to this setting’s color. Choosing color tracing shifts the lineart color’s HSL to match the fill color, so the line doesn’t stand out and blends in naturally.\nAs settings pile up, the list shown when assigning parts gets long and harder to browse. From project settings (or the part-assignment dialog in the layer panel), you can narrow it down to only the settings used in this project, keeping the list tidy and easy to pick from.\nRaising “Close the gap between lines and fill” fills further under the soft edge of the lines, narrowing the gap between line art and fill that shows with an outline or a line color matching the fill.\nWith “Join open lines and fill” on for a part, a gap where a stroke’s start and end don’t meet, or where a line stops just short of another line, is closed before filling: the line’s end is extended at its own angle and curve until it runs into a line or the other extended end. A broken circle closes as a circle, and two straight lines close at a sharp corner. Where the extended ends run into nothing, the gap is closed with a straight line. The joins are as thick as the lines you drew. Lines far apart are never joined. The joins only decide the area to fill; the lineart itself doesn’t change.\nYou can also split the work between the person who draws the lineart and the person who chooses the colors. The person drawing outlines the areas on each part’s Autofill lineart layer, then shares the project with “Include autofill settings” selected. The person choosing colors sets the part colors in the received project’s autofill settings, runs autofill, and shares the project back the same way. If this device already has the same setting with different content, you can choose “Overwrite and update” or “Add as a separate setting”. With “Overwrite and update”, part assignments stay as they are, and the next autofill uses the received colors. If the content is the same, it’s used as is without asking, so you never have to reassign parts, however many times the project goes back and forth. You can choose the same way when you import only autofill settings from a .niafill file.\nWith “Fill all parts at once”, you do not need a separate closed outline layer per part: line art drawn as usual is enough. Choose it when running autofill, trace a short mark inside each part such as hair, skin and clothes, and all the line art together forms the boundaries. Areas split by hair-bundle or fold lines still count as the same part, and small gaps in the lines are bridged when deciding. Where no boundary line is drawn at all, an “invisible boundary” can separate the parts (it never appears in the finished picture). Part assignments carry over to the following frames, uncertain frames are reported for checking, and adding marks on such a frame and running again spreads the correction to its neighbours.\nIn the autofill settings you can also load reference line art with a transparent background and tap where each part is to set its name and colour. The tapped area is painted in that part’s colour, with the part name beside the image on a leader line.\nFor “Fill all parts at once”, the boundaries come from all autofill lineart layers combined, hidden ones included, on frames that have them, and from the visible normal layers on frames that do not. Mark places not to fill by tracing them as “Background”. Frames in a scene with no seeded anchor frame are skipped without filling, so place marks and run it once in that scene too.';

  @override
  String get helpOnionSkinTitle => 'Onion Skin';

  @override
  String get helpOnionSkinDesc =>
      'Overlays the frames before and after the one you are editing at partial transparency, so you can draw while checking how the motion connects. Set how many frames are shown (before and after) in Performance settings, and their color and opacity in the onion skin panel.';

  @override
  String get helpRulerTitle => 'Ruler';

  @override
  String get helpRulerDesc =>
      'A guide for drawing precise lines that are hard to achieve freehand, including straight, circle, ellipse, and perspective rulers (using vanishing points for perspective drawing). The pen tip automatically snaps to the placed ruler, making even compositions with challenging depth easier to draw than without a ruler. Rulers can be moved, rotated, and resized using their handles. The fisheye perspective ruler is a curvilinear (five-point) perspective: horizontal and vertical lines bend into arcs within the lens circle and depth lines meet at the center. Each stroke follows the line that matches the direction you start drawing in; drag the handles to move the center, change the radius (the dot on the right of the circle) and tilt it (the dot at the top). Mirror, radial mirror and rotational symmetry rulers duplicate your strokes; the curve ruler guides them. The straight ruler draws parallel lines at its angle even away from the guide, and the ellipse ruler draws ellipses of different sizes around the same center. The radial (concentration line) ruler draws lines converging on a center.';

  @override
  String get helpFadeTitle => 'Fade';

  @override
  String get helpFadeDesc =>
      'A brush feature that makes the color fade out towards the start and end of a stroke. Over the distance you set from the start, the opacity rises smoothly from the start value to 100%; over the distance you set before the end, it falls smoothly from 100% to the end value; in between, the stroke is drawn at the brush opacity. You can fade only the start, only the end, or both asymmetrically. The thickness of the stroke does not change (Taper narrows it). The outline pen has no fade.';

  @override
  String get helpTaperTitle => 'Taper';

  @override
  String get helpTaperDesc =>
      'A brush feature that narrows the stroke towards its start and end. Over the distance you set from the start, the width grows smoothly from the entry value to 100%; over the distance you set before the end, it narrows smoothly from 100% to the exit value; in between, the stroke is drawn at the width of the brush. The color and opacity do not change. Even with a mouse, without pen pressure, you can draw lines with thin entries and exits. On brushes whose width follows pen pressure, it narrows that width further; on the outline pen, it narrows the whole shape, outline included.';

  @override
  String get helpStrokeDecayTitle => 'Stroke Decay';

  @override
  String get helpStrokeDecayDesc =>
      'Similar to fade, but closer to the effect of “ink running out” — the color fades or gets patchy the longer you keep drawing. It reproduces the texture of a brush or marker running dry as you keep using it.';

  @override
  String get helpColorMixingTitle => 'Color Mixing';

  @override
  String get helpColorMixingDesc =>
      'While painting with a brush, blends the color already under the brush on the same layer with the color you are about to apply. It does not mix with colors on layers below. In the brush settings’ mixing mode, choose Digital to paint without mixing, Oil-style mixing to mix like paint and drag the picked-up color along, or Watercolor-style mixing to lay washes of the chosen color. With watercolor-style mixing, the water amount changes how see-through the wash is, how readily it blends into the colors underneath and how far it bleeds.';

  @override
  String get helpPressureCurveTitle => 'Pressure Curve';

  @override
  String get helpPressureCurveDesc =>
      'A feature in the pen input settings that lets you freely adjust, via a graph, the relationship between actual pen pressure and how it affects brush size and opacity. Whether you want thick lines even with light pressure, or the opposite — needing firm pressure to get thick lines — you can finely customize the feel to match your habits. You can try drawing right there to check the effect after changing the settings.';

  @override
  String get helpTimelineTitle => 'Timeline';

  @override
  String get helpTimelineDesc =>
      'The screen for managing the time axis of your animation. Arranging frames (individual still images) and playing them back like a flipbook creates the animation. Text, image, video and audio material tracks, common layer tracks and camera keyframes are all managed on the same timeline. Which of the texts, images, videos and the frame’s drawing is in front is set in “Stacking order”, for the whole scene or for a range of frames. You can also long-press an item to select several and move them together.';

  @override
  String get helpPlaybackTitle => 'Playing your animation';

  @override
  String get helpPlaybackDesc =>
      'Play your animation on the timeline to check the motion. Open the timeline with the timeline button at the top right of the canvas, then press the preview’s Play button to start playback; press it again to pause. The preview on the Project details screen also has a Play button.\nTo save or share it as a video or GIF, use “Export”.';

  @override
  String get helpSceneTitle => 'Scene';

  @override
  String get helpSceneDesc =>
      'Splits the inside of a single project (one video) into scenes (cuts) to manage them separately. While folders organize things at the project level, scenes represent scene changes within a single video. In the timeline’s scene tab you can add, duplicate, delete, rename, and reorder scenes. Switching to multi-select mode lets you move, duplicate, or delete multiple scenes at once.';

  @override
  String get helpCameraKeyframeTitle => 'Camera Keyframe';

  @override
  String get helpCameraKeyframeDesc =>
      'Records the camera’s position, zoom level, and rotation at a specific point on the timeline. Since the values are automatically interpolated smoothly between keyframes, you can easily add camera work such as panning or zooming in/out.';

  @override
  String get helpEffectFilterTitle => 'Effect Filter';

  @override
  String get helpEffectFilterDesc =>
      'A visual effect (blur, color correction, fade in/out, pixel art, etc.) you can apply to a scene or frame. Use it when you want to adjust the overall look of the screen as a directorial touch, without changing the hand-drawn artwork itself. Of the draw filters, Tone Curve (a preset and its strength), Levels, Sharpen, Unsharp Mask, Vignette (color, range and density), Watercolor Edge and Monitor Screen are effect filters too, so the same effect can be applied to many frames at once. With Monitor Screen’s “Flicker”, a bright band rolls slowly down the screen and the brightness flickers slightly (the same frame always looks the same). Pixel art also lets you choose a color mode (no limit, specify colors, specify color count, or choose from a palette). When colors are limited, areas no single allowed color comes close to are made of two or three allowed colors laid out in a regular pattern (dithering) that looks closer to the original; edges stay crisp. With a color count, the colors are taken from what most of the picture is made of. Dithering can be switched off, to fill each dot with the nearest single color. Multiple effect filters can be stacked, and they’re applied in the order they appear on the timeline. Dragging to reorder the filter list also changes the order they’re actually applied on screen. An effect filter that applies film-grain-like noise, changing it frame by frame. Strength, amount (how dense the noise is), and grain size can all be adjusted with sliders. Returning to the same frame reproduces the same grain (no flicker while scrubbing), while playback makes the grain appear to move. An effect filter that renders rain falling across the screen. Intensity (drop count), speed, drop size, and wind angle can all be adjusted with sliders. Each drop keeps falling at a steady speed as the frame advances, giving natural-looking rain motion. Animated Noise comes in several kinds (film grain, TV static, color noise, old film and glitch). There are also fog that drifts and changes shape, snow, petals or confetti falling with depth, sparkles that float up and twinkle, and heat haze that makes the picture waver. Their movement is set by the frame number, so the same frame always looks the same. With Custom scatter you pick any picture and scatter it, setting density, speed, direction, randomness, twinkle, sway, size, spin, spawn area, lifetime, gravity, wind and colour change. Settings can be saved by name and passed on as share cards. Turn Move off to keep copies in place with only sway and twinkle. Saving under a name when you apply adds it to the effect filter list for next time. Each setting can be switched on or off, and its value is kept while off. Saved custom scatter entries can be duplicated, edited, renamed or deleted from their menu in the list. Color Adjust’s Saturation, Brightness, Contrast and Luminance each run from -100 to 100; Luminance adjusts how bright the picture is in black and white (its luminance), keeping black black and preserving the hue, and vivid colors move toward white as their luminance rises. Fade In, Fade Out, Color Adjust, Threshold, Texture, Ink Pooling, and VHS Noise can also be chosen as effect filters. There is no standalone sepia or monochrome item in the effect filter add list.';

  @override
  String get helpEndCardTitle => 'End Mark';

  @override
  String get helpEndCardDesc =>
      'The NIARIM end mark is a five-second logo appended to MP4, WebM, and AVI exports, including making-of videos. GIFs get a small NIARIM icon and app name in a corner instead. While the end mark editing benefit is active, you can show or hide them per project. Your project settings stay saved after the benefit expires.';

  @override
  String get helpAutoSaveTitle => 'Auto Save';

  @override
  String get helpAutoSaveDesc =>
      'NIARIM keeps up to 3 autosaves while you edit. If the project file is damaged, NIARIM automatically recovers it from the newest readable autosave. In the save list, switch between autosaves and manual saves (save slots or the save tree) to choose which version to load.';

  @override
  String get saveDataManualTab => 'Manual saves';

  @override
  String get saveDataAutosavesEmpty =>
      'There are no autosaves for this project yet.';

  @override
  String projectAutosaveRecovered(String time) {
    return 'The project file was damaged or missing, so it was restored from the latest autosave ($time). You can also choose other saved data to load.';
  }

  @override
  String get projectAutosaveRecoveredTitle => 'Couldn’t open the project file';

  @override
  String get projectAutosaveRecoveredContinue => 'Continue with this version';

  @override
  String get autosaveRecoveryChooseData => 'Choose data to load';

  @override
  String get helpSaveSlotTitle => 'Save Slot';

  @override
  String get helpSaveSlotDesc =>
      'A method of saving into a fixed number of save slots, where you choose which slot to save to each time. The number of slots is determined by the settings (5 for low quality, 10 for medium quality). Since you choose which slot to overwrite every time, it’s an easy way to manage keeping a particular moment’s state.';

  @override
  String get helpSaveTreeTitle => 'Save Tree';

  @override
  String get helpSaveTreeDesc =>
      'A save method where a new save point is created every time you save, and you can branch off from a past save point to create a different history. There’s no limit on the number of saves, making it well suited for use cases like “I want to go back to that version and try a different direction.” On screen, save points are shown as a tree diagram growing from bottom to top.';

  @override
  String get helpFolderTitle => 'Folder';

  @override
  String get helpFolderDesc =>
      'A feature for grouping and organizing your projects (works). It supports multiple levels of nesting, so you can manage multiple episodes or a series together (for example, arranging “Episode 1,” “Episode 2,” and so on inside a folder named after the work). To divide a single video into scenes, use the Scene feature on the scene tabs of the timeline screen instead of folders.';

  @override
  String get helpTrashTitle => 'Trash';

  @override
  String get helpTrashDesc =>
      'The place where deleted projects are temporarily moved. You can restore them from here until they’re permanently deleted. You can set the number of days until automatic deletion (OFF/30/60/90 days) in the settings.';

  @override
  String get helpShareTitle => 'Share (.niashare)';

  @override
  String get helpShareDesc =>
      'A dedicated file format for handing a project to someone else (or to another device of your own). When the recipient opens this file, it’s duplicated and added to their own project list. The original .niashare file itself is not changed. If the project uses autofill settings, select “Include autofill settings” when you create the file to hand them over too.';

  @override
  String get helpTransferTitle => 'Transfer (.niatra)';

  @override
  String get helpTransferDesc =>
      'A feature for transferring your entire app environment — settings, materials, brushes, autofill settings, theme, palettes (color picker and pixel-art), and more — to another device all at once. You can choose individual items to transfer with checkboxes, and optionally include in-progress projects too (selected projects are transferred whole, including their materials and fonts). If you just want to hand over a single project, you can also use “Share (.niashare)”.';

  @override
  String get helpVideoExportTitle => 'Video Export (MP4, WebM, GIF, AVI)';

  @override
  String get helpVideoExportDesc =>
      'Export in MP4, WebM, GIF, or AVI. Exporting all of a project longer than 90 seconds requires Premium or the extended duration benefit. You can export the first 90 seconds. Changing the export FPS preserves the original play time. Check the main video duration and end mark before exporting. Sounds on the timeline and the sound of video materials go into MP4, WebM and AVI (GIF has no sound).';

  @override
  String get helpTransparentWebmTitle => 'Transparent WebM';

  @override
  String get helpCommunityTitle => 'Work Plaza';

  @override
  String get helpCommunityDesc =>
      'Post your animations and illustrations to the community as YouTube videos, and browse works by other users. Switch the list with five tabs: “New”, “Ranking”, “Following”, “Search” and “Bookmarked”. On the “Search” tab, search by work title or creator name, or switch to tag search mode to filter works by tag. Anyone (not just the creator) can add or remove tags, though a tag the creator has locked can only be removed by the creator. On a work’s detail screen, press a tag and choose “Search this tag” to find works with the same tag.\nTapping a work card opens a draggable, resizable floating preview window, so you can keep browsing other screens while it plays. The “Details” button opens the work’s detail screen (creator, post date, tag editing, bookmarking, recommending, and more). Tap the “Follow” button next to a creator’s name to follow them — the “Following” tab then gathers just that creator’s posts, newest first. Only you can view the lists of users you follow, your followers, and works you have bookmarked. Other users see only your following and follower counts. Following, bookmarking, or recommending does not send the other user an individual notification about that action. You can recommend anyone else’s work (except your own) with the “Recommend” button; when a creator you follow recommends someone else’s work, that work also appears in your “Following” tab, sorted by whichever is more recent — its original post date or its recommendation date (the card shows “Recommended by …”). Bookmarked works appear together under the “Bookmarked” tab of Work Plaza, and also under the “Bookmarks” tab on your own creator page. You can report posts and creators. Muting affects your view only. Blocking hides each person’s posts from the other while signed in. Choose “Portrait” in the switch under the tabs and tap a work to watch it in “Portrait mode”: scroll up for the previous work and down for the next.\nThere is a daily limit on how many works you can post: 1 per day for free members, 3 per day for Premium members. The “Display filters” button above the list lets you hide works marked “Contains generative-AI images or video”. With the “Visibility filters” button at the top right (the eye icon with a slash), you can add hidden-title keywords (matched against work titles only) and hidden tags (matched only against Work Plaza tags), one entry at a time using “Add new”. Edit with the pencil or delete with the trash icon; no commas or # needed. These filters apply to New, Ranking, Following (including recommendations), portrait mode, creator pages, work details, and bookmarks. “Contains generative-AI images or video” is declared by the poster when posting, and only the poster can change it afterwards (from “My Posts” or the work’s detail screen). Works whose video you delete or make private on YouTube also stop appearing in the Work Plaza (usually within a day). If you set a private video back to public or unlisted on YouTube, its work appears again. A work whose video you deleted is deleted from the Work Plaza within a few days and cannot be restored. Posters can register blocked tag words for each of their works; tags containing those words can then no longer be added by anyone (register or remove them from the work settings screen).';

  @override
  String get helpRankingPeriodTitle => 'How ranking periods work';

  @override
  String get helpRankingPeriodDesc =>
      'Rankings are based on the number of new bookmarks or recommendations added during each period. Daily runs from 00:00 to 24:00 Japan time, weekly from Monday 00:00 to Sunday 24:00, monthly from 00:00 on the 1st to 24:00 on the last day of the month, and yearly from 00:00 on January 1 to 24:00 on December 31. Rankings update in real time as bookmarks and recommendations are added, and are finalized at the end of each period. Missions are judged using these finalized rankings. All-time is the total ever received. Both bookmark counts and recommendation counts can be switched between daily, weekly, monthly, yearly, and all-time.';

  @override
  String get helpGrievanceOfficerTitle => 'Grievance Officer';

  @override
  String get helpGrievanceOfficerDesc =>
      'For complaints about works, comments, or other content in the Work Plaza, use the in-app report feature or email the Grievance Officer, Mizuki Nakura, at support@miranima-studio.com. Please include the title or URL of the work and the reason for your complaint. We will acknowledge receipt within 24 hours and let you know the outcome within 7 days.';

  @override
  String get helpWatermarkEntryTitle => 'Watermark';

  @override
  String get helpWatermarkEntryDesc =>
      'Add your own signature or logo with text or an image. Adding or editing a watermark requires the benefit. Placed watermarks can still be exported after expiry.';

  @override
  String get helpPremiumEntryTitle => 'Premium';

  @override
  String get helpPremiumEntryDesc =>
      'Premium is ¥550/month or ¥5,500/year (tax included) on Android (Google Play). Premium purchase is not currently offered in the Windows version. Premium bought on Android also works in the Windows version when signed in with the same Google account. While the extended duration benefit is active, you can create and export up to two hours. After it expires, your project remains and you can export its first 90 seconds with applied corrections. The end mark depends on the benefit active when export starts. In the free version, MP4, WebM, and AVI get a 5-second end mark, and GIFs get a small NIARIM icon and app name in the corner.';

  @override
  String get helpPremiumExpiryTitle => 'When benefits expire';

  @override
  String get helpPremiumExpiryDesc =>
      'Exporting all of a project longer than 90 seconds requires Premium or the extended duration benefit. You can export the first 90 seconds. Adding or duplicating frames is limited to 90 seconds. While edit history is available, Undo and Redo can restore deleted frames. Once the end mark benefit expires, new MP4, WebM, and AVI exports include a five-second NIARIM logo at the end. GIFs and previously exported files are unaffected. The conditions at the start of an export apply until it finishes. Placed watermarks, applied color corrections, and the results of automations remain. Running a saved automation again requires an active benefit.';

  @override
  String get helpOpalRewardsTitle => 'Opals & rewards';

  @override
  String get helpOpalRewardsDesc =>
      'Collect Opals by completing missions and watching ads, then exchange them for benefits. Open “Opals & rewards”. To see your balance and earn Opals, sign in with your Google account. Premium members can also earn Opals.\nOn the “Missions” tab, claim completed missions with “Claim” or “Claim all”. “Cumulative login bonuses” give you Opals every day and bonuses based on your total login days. “Weekly & monthly missions” are completed by the number of days you sign in during a week or month, and “Work Plaza open-time missions” count the time Work Plaza is open, in Japan time (no need to play videos or touch the screen). There are also missions for posting works, bookmarks, recommendations, followers and the bookmark ranking.\nOn the “Watch ads for Opals” tab, watch rewarded ads to earn Opals. How many ads can be played depends on ad availability and other factors. On the “Redeem benefits” tab, choose benefits and a duration to see the total Opals required, then exchange with “Redeem Opals”. You can also choose the “Complete Benefits Pack (same as Premium membership)”. Before redeeming, “Check overlaps and expiry” lets you check overlapping benefits and expiry dates. “Opal history” in the balance area shows the Opals you received and spent.\nIn the balance area of the “Watch ads for Opals” and “Redeem benefits” tabs, “Refresh balance” reloads your balance. Use “Enter a coupon code” to enter a coupon code and receive Opals (case, spaces and hyphens do not matter). In the “Present box”, you can receive presents from the NIARIM team.\nThe “Phone × Windows link mission” pays Opals once when you sign in with the same account on both the phone app and the Windows app. The Windows app has no rewarded-ad tab, but missions and the benefit exchange work the same way.';

  @override
  String get helpPerformanceSettingsTitle => 'Performance Settings';

  @override
  String get helpPerformanceSettingsDesc =>
      'Choose from low, medium, or high quality presets based on your device’s capability, or configure each item individually (custom). In addition to save method, performance, onion skin, and tilt detection, settings that affect app size and how heavy it runs — such as undo history length and automatic trash deletion — are also gathered here.';

  @override
  String get helpMaterialClipTitle =>
      'Material clips (text / image / video / audio)';

  @override
  String get helpMaterialClipDesc =>
      'Clips placed on the timeline’s text, image, video and audio tracks. Long-press-drag a clip’s body sideways to move its start position or up and down to move it to another row, or drag the handles at either end to change how much of it is used. Each material you add goes on a new row at the bottom. Drag the handle left of a row’s name up or down to swap rows, and use the pen right of the name to rename the row. Tapping a text, image or video clip opens its edit panel below the preview: the text, font, color and outline; the position, scale, X/Y/Z-axis rotation and opacity (you can also drag it on the preview, and adding keyframes makes it move); its mask (rectangle or ellipse, feathered, inverted); and the row it sits on. It can be duplicated or deleted there too. An audio clip’s volume and fades are set in its detail sheet.';

  @override
  String get helpGestureSettingsTitle => 'Gesture settings';

  @override
  String get helpGestureSettingsDesc =>
      'Lets you assign actions — undo/redo, frame move, eyedropper, and more — to a two-finger tap, three-finger tap, two-finger swipe, or long press. Pen buttons (on supported styluses) can also be assigned separately. Handy when you want to trigger frequently used actions right away, without opening a menu. Actions can also be assigned to a tap with four or more fingers. When long press is set to the eyedropper, hold-to-pick also lets you pick the color under your finger by holding still while drawing.';

  @override
  String get helpBucketDetailSettingsTitle => 'Bucket fill detail settings';

  @override
  String get helpBucketDetailSettingsDesc =>
      'From the “Bucket Fill” section in settings, you can adjust tolerance (how much color difference from the clicked pixel still counts as the same region), expand px (how far the filled area extends past the boundary to cover gaps in the lineart), and fill under line (composites the expanded fill behind existing pixels instead of painting over the lineart, keeping the line’s look intact). With “Join open lines and fill” on, a gap where a stroke’s start and end don’t meet, or where a line stops just short of another line, is closed before filling by extending the line’s end at its own angle and curve. Adjusting these helps when the lineart has small gaps or fills feel incomplete.';

  @override
  String get helpStampToolTitle => 'Stamp tool';

  @override
  String get helpStampToolDesc =>
      'Places a pre-registered image onto the canvas like a brush, so speed lines, background patterns, and small props can be reused without redrawing them. In pixel mode, stamps use the same Pixel Art processing as the pixel-art filter, preserving hard transparency edges while pixelizing and reducing colors. Mosaic is a separate effect and is not used for stamp pixel mode. The stamp panel also lets you adjust rotation and size.';

  @override
  String get helpToneFillTitle => 'Screentone fill';

  @override
  String get helpToneFillDesc =>
      'Switching the bucket tool’s setting from solid fill to screentone fill lets you fill with a chosen halftone or line-pattern screentone. Pixel-mode-only checker and grid patterns are also available, for fills that fit a pixel-art texture. Great for frills, knitwear, tights, and other fine patterns that are tedious to draw by hand. You can also create and add your own custom screentones, or share them with other users. The tone list groups halftones, lines, fabric patterns, and pixel patterns. Pixel dither names show the grain size, matrix size, and coverage.';

  @override
  String get helpPixelModeTitle => 'Pixel mode';

  @override
  String get helpPixelModeDesc =>
      'A setting available on brushes, fonts, and stamps individually. Turning it on strips anti-aliasing for crisp, pixel-art-style edges. Use it when you want a deliberately old-game feel or a low-resolution look. You can choose from four color modes — no color limit, specify colors, specify color count, or choose from a palette — including a dedicated pixel-art palette.';

  @override
  String get helpHomeScreenTitle => 'Home screen';

  @override
  String get helpHomeScreenDesc =>
      'The first screen shown when you launch the app, with Projects, Works, Shared, and Trash tabs. You can also search to filter projects by name. On the Projects tab, you can choose between creating a new project or a new folder.';

  @override
  String get helpNewProjectTitle => 'New project';

  @override
  String get helpNewProjectDesc =>
      'Set canvas size, fps, duration (in seconds — later kept in sync with frame changes made in the timeline), drawing area (lets you draw beyond the export bounds), and which autofill settings to use, all before creating the project.';

  @override
  String get helpThemeSettingsTitle => 'Theme settings';

  @override
  String get helpThemeSettingsDesc =>
      'Choose the app’s overall color scheme from 28 built-in theme presets. The preset colors are not fixed: in Color customization you can freely change and combine the seven basic colors (accent, text, button text, panel background, menu background, update mark, and warning) with the color picker. Under Advanced color settings you can also set accent text, menu text, selection color, and selection text separately. You can save your colors as a theme or pass them on as a file. Headings/labels and body text use separate fonts, so you can enjoy re-skinning the app while keeping it readable.';

  @override
  String get helpWorkspaceSettingsTitle => 'Workspace settings';

  @override
  String get helpWorkspaceSettingsDesc =>
      'Gathers settings such as left-handed mode (mirrors the docked panels) and when the pan tool is shown. On Android, manually switching PC/DeX mode is here too. The Windows version always uses the PC layout, with no switch to mobile mode. Adjust the layout to suit your device and dominant hand.';

  @override
  String get helpPenSettingsTitle => 'Pen settings';

  @override
  String get helpPenSettingsDesc =>
      'Along with the pressure curve for tablets and pen displays, this screen lets you assign actions — such as toggling the eraser or the eyedropper — to the side buttons of a supported stylus. You can also set the stabilization strength here; the same strength applies to every brush.';

  @override
  String get helpMaterialListTitle => 'Materials list';

  @override
  String get helpMaterialListDesc =>
      'A screen that gathers the image, video, and audio materials used in a project. It collects the source files for anything placed on the timeline.';

  @override
  String get helpFrameOperationsTitle => 'Frame operations';

  @override
  String get helpFrameOperationsDesc =>
      'In the frame list, you can add, duplicate, and delete frames, and in multi-select mode move, duplicate, or delete several frames at once. Increasing the hold count keeps a single frame displayed across several cells (a “hold”), saving you drawing time on cuts with little motion. In the canvas frame list, long-press a frame to duplicate it, delete it, or change its hold cells.';

  @override
  String get helpSceneOperationsTitle => 'Scene operations';

  @override
  String get helpSceneOperationsDesc =>
      'The timeline’s scene tab lets you add, duplicate, delete, rename, and reorder scenes. Multi-select mode lets you move, duplicate, or delete several scenes at once.';

  @override
  String get helpQuickToolManagementTitle => 'Quick tool management';

  @override
  String get helpQuickToolManagementDesc =>
      'Register a set of frequently used tools to cycle through with a single tap. Open the management popup with a long press or an upward swipe to edit the registered tools and their order.';

  @override
  String get helpTransformSelectionTitle => 'Transforming a selection';

  @override
  String get helpTransformSelectionDesc =>
      'A region enclosed with the select tool can be transformed by picking Move, Scale, or Rotate from the buttons at the bottom left of the canvas and then dragging inside the selection. Handy for repositioning a mistakenly drawn part, or enlarging just one area to emphasize it. Tapping Select All on the same bar selects the entire current layer, so you can move, rotate, and scale a whole layer the same way (the separate Transform tool has been merged into this). To warp more freely by dragging individual grid points, use Free transform or Mesh warp on the same bar.';

  @override
  String get helpGradientAutofillTitle => 'Gradient fill (autofill settings)';

  @override
  String get helpGradientAutofillDesc =>
      'Each part in an autofill setting can use a gradient instead of a solid color. Symmetric handles you can drag let you intuitively adjust the gradient’s extent and angle. Each part can also enable “Outline with specified color”. When checked, a line of the chosen color and width is drawn around the very outer edge of the filled area (right up against the lineart). The outline color can be freely chosen from the color picker, and the width can be adjusted via the slider, the ± buttons, or by tapping the number to type it directly. A preview appears just above the settings, so you can check the color and width before actually running autofill.';

  @override
  String get helpColorPickerTitle => 'Color picker';

  @override
  String get helpColorPickerDesc =>
      'A color picker that lets you switch between HSV and RGB on one screen. The palette feature lets you save and recall the color set you are using. Palettes can also be shared with other devices via file export or QR code.';

  @override
  String get helpUndoSettingsTitle => 'Undo history length';

  @override
  String get helpUndoSettingsDesc =>
      'In performance settings, you can adjust how many actions undo can step back through. A larger number gives you more freedom to experiment, but also uses more memory — lower it on low-spec devices to keep things running smoothly.';

  @override
  String get helpBrushFavoriteTitle => 'Favorite brushes';

  @override
  String get helpBrushFavoriteDesc =>
      'Tap the star icon on a brush in the brush list to favorite or unfavorite it (the same interaction used for favorites throughout the app — autofill settings, stamps, fonts, draw filters, and more). The star icon at the top of the list also lets you filter down to favorites only. Favorited brushes can’t be deleted by accident.';

  @override
  String get helpCustomBrushTitle => 'Custom Brushes';

  @override
  String get helpCustomBrushDesc =>
      'Long-press a pre-installed brush in the brush list and choose “Duplicate” to create your own custom brush based on it. Duplicated brushes can be freely edited — thickness, opacity, hardness, rotation, density, scatter, blur radius, and more — and deleted once you no longer need them (the pre-installed brushes themselves can’t be edited or deleted). The thickness and opacity you set with the canvas sliders are remembered for each brush, including pre-installed ones, which you can return to their default values from the brush’s menu in the list. You can also sort them into folders and mark favorites with the star icon.';

  @override
  String get helpLayerFolderTitle => 'Layer folders';

  @override
  String get helpLayerFolderDesc =>
      'Lets you organize several layers into a folder. Keeps the layer panel manageable even in illustrations with many parts. Clipping can’t cross folder boundaries, so if you use clipping, keep the relevant layers in the same folder.';

  @override
  String get helpSelectionLayerTitle => 'Selection layer';

  @override
  String get helpSelectionLayerDesc =>
      'The special row pinned to the top of the layer panel — a layer that holds the selection itself. Refine a range made with the selection tools by drawing or erasing it with the pen, eraser, or bucket. The buttons at the right of the row offer “Reset selection” and “Invert selection”. Only draw filters that reshape the selection itself can be applied to it (Gaussian Blur, Lens Blur, Fisheye, Lens Distortion, Pixel Art, and Mosaic). It can’t be added from the add menu — there is only one. Another layer’s menu has “Make selection from layer”, which builds a selection from that layer’s painted pixels.';

  @override
  String get helpLayerMultiSelectTitle =>
      'Multi-selecting and bulk layer actions';

  @override
  String get helpLayerMultiSelectDesc =>
      'Selection mode in the layer panel lets you check off several layers at once to merge or bulk-delete them. Merging only works between normal, autofill-lineart, and autofill layers (common layers, folders, and timeline materials can’t be merged).';

  @override
  String get helpDrawingAreaTitle => 'Drawing area';

  @override
  String get helpDrawingAreaDesc =>
      'Lets you draw beyond the export bounds. A red frame on the canvas marks the export area — anything drawn outside it isn’t exported, but it leaves room to adjust what’s shown later with camera moves like panning and zooming. Set the scale when creating a new project.';

  @override
  String get helpCanvasBackgroundTitle => 'Canvas background color';

  @override
  String get helpCanvasBackgroundDesc =>
      'Lets you set the project’s canvas background color. It has no effect on transparent exports (transparent WebM), but you can change it to whatever’s easiest to work against.';

  @override
  String get helpProjectDetailTitle => 'Project details screen';

  @override
  String get helpProjectDetailDesc =>
      'A screen for checking and editing per-project settings all in one place — name, thumbnail, favorite status, and which autofill settings are enabled. The entry point to the save tree is also here.';

  @override
  String get helpWatermarkEditTitle => 'Re-editing a watermark';

  @override
  String get helpWatermarkEditDesc =>
      'Adjust angle, size, opacity, and display range from the common layer track in the timeline. Placed watermarks stay in projects and exports after expiry. An active benefit is required to change these settings.';

  @override
  String get helpAudioClipTitle => 'Volume';

  @override
  String get helpAudioClipDesc =>
      'An audio clip placed on the timeline can have its volume, fade-in, and fade-out durations adjusted from its detail sheet. Use it to balance sound effect and BGM volume, or smooth out a track’s start and end.';

  @override
  String get helpPenSubToolTitle => 'Pen';

  @override
  String get helpPenSubToolDesc =>
      'Long-pressing the pen tool switches it from regular drawing to the screentone-fill or stamp-placement sub-tools. Lets you move between several tasks from the same pen without constantly switching tools.';

  @override
  String get helpTiltDetectionTitle => 'Tilt detection';

  @override
  String get helpTiltDetectionDesc =>
      'A setting that uses tilt data from a supported stylus to thicken or thin the line as you lay the pen tip down, recreating a feel closer to a real drawing tool. Toggle it on/off from performance settings.';

  @override
  String get helpFontImportTitle => 'Font import';

  @override
  String get helpFontImportDesc =>
      'Lets you load a font file straight from your device’s storage. Add it from the “Import” tab in font management, in settings. Handy when you want to use a custom-made font that isn’t distributed anywhere, or a commercial font you’ve purchased.';

  @override
  String get helpExportScreenTitle => 'Export screen';

  @override
  String get helpExportScreenDesc =>
      'Choose the format (MP4, WebM, GIF, AVI), the range to export, and size/quality. Under “Preset”, choose “Standard”, “High Quality”, or “Custom”; with “Custom” you can adjust the FPS. You can also export frames as a numbered PNG sequence. Progress is shown while exporting a video or image, and you can cancel partway through. How long it takes depends on your device’s performance. Find your export by its project name in Works on the home screen. Choose Share to save it to a photo app or open it in another app.';

  @override
  String get helpDrawingFilterTitle => 'Draw filters';

  @override
  String get helpDrawingFilterDesc =>
      'Filters applied directly to the selected layer (as opposed to effect filters, which apply across the whole timeline or a scene, draw filters work per layer). The 28 included filters are Gaussian Blur, Lens Blur, Anime Style, Tone Curve, Levels, Outline, Sharpen, Unsharp Mask, Vignette, Retro Anime, CRT, Threshold, Fisheye Lens, Chromatic Aberration, Lens Distortion, Pixel Art, Texture, Background Blend, Ink Pooling, Auto Line Art, Prism, Invert colors, Mosaic, Noise, Sphere Shading, Watercolor Edge, Monitor Screen, and Value Alignment. Watercolor Edge only adds color gathered along the edges of what is painted on the working layer, deepening them like dried watercolor (inside the edges the paint stays as it was painted; with “Also at color borders”, borders between neighboring colors get an edge too). Monitor Screen makes the picture look as if seen on a screen. A small “Pixel size” gives the fine pixels of a PC monitor or TV, a large one the round dots of a giant LED screen at a live venue. The nearer the “Viewing distance”, the sharper the dots and the gaps between them; the farther, the more the dots blend together and the wider the light of bright areas spreads. Anime Style reduces the colors and draws a line of the “Border width” on the darker side of every border where neighboring colors differ by at least the “Color difference threshold” (line art doesn’t get thicker). Prism paints each shape on the layer with the six rainbow colors (red, green, cyan, blue, purple, red), blurs it and sets the layer to Linear Dodge. Draw small, slender leaf-like shapes in a dark color on their own layer first, and you get soft rainbow streaks of light over your picture (Blur amount is measured like an ordinary Gaussian blur). Sphere Shading lays a light color inside an elliptical light and a shadow color outside it, only where something is drawn (the light’s position and size can also be dragged on the canvas). Outline does not rewrite the original layer — it draws just the outlined result onto a new layer. Lens Distortion applies a localized warp, like looking through a strong eyeglass lens, only to the area painted on the canvas with the panel’s “Pen” and “Bucket” (corrected with “Eraser”; it starts from the selection or Selection layer if there is one). When the canvas has a selection, draw filters apply only inside it. Pixel Art also lets you choose a color mode (no limit, specify colors, specify color count, or choose from a palette). When colors are limited, areas no single allowed color comes close to are made of two or three allowed colors laid out in a regular pattern (dithering) that looks closer to the original; edges stay crisp. With a color count, the colors are taken from what most of the picture is made of. Dithering can be switched off, to fill each dot with the nearest single color. Its size can be set with the block size (100 steps, 1 to 100) or with sliders for the dots across and down (1 at the left end, the canvas size at the right); moving one moves the other, keeping the picture’s proportions, and the two ways of setting it stay in step. Either way the dots stay square, with no semi-transparent edge. Auto Line Art shows temporary vector control points over the preview on the canvas, where you can edit them directly before applying the filter, zooming, panning and rotating the canvas as you fine-tune. Drag a point to move only that point. Choose “Add control point” next to Apply and tap a line to add a point, or choose “Delete control point” and tap a point to delete it (with neither chosen, tapping a point asks before deleting it). The edited geometry is used directly for the applied result, and moving, adding or deleting points can be undone and redone one at a time with the filter editor’s Undo and Redo. On the Tone Curve, tap an empty spot to add a point, drag a point to move it and long-press it to delete it; the R, G and B curves apply after the RGB curve. Levels can also be set for R, G and B on their own, and Gamma changes the midtones. The Outline’s “Reach inside” widens the edge into the original shape, and the outline’s new layer is placed right below the original layer. Chromatic Aberration lets you share the shift between X (sideways), Y (up and down) and Z (outward from the center). The Fisheye’s center and radius can also be dragged on the canvas, with the + and the knob on the circle. Vignette softly darkens the four corners of the whole canvas (transparent, undrawn areas get the shadow too). “Range” sets how far in from the corners it reaches, and “Density” how dark the corners get. Lens Distortion works like real strong glasses: what is seen through the lens shrinks evenly towards the lens center (negative values, for nearsightedness) or grows (positive values, for farsightedness), and the outline steps out of line at the lens rim. Ink Pooling collects only inside corners where lines meet at the “Max angle” or less (at the default 90°, acute and right angles: a V, the narrow side of a crossing, a T-junction, a square corner), never in wider ones: at the meeting point it is the “Center width” beyond the line’s edge, and it thins in a straight slope to nothing, a smooth point, at the end of the “Range” (however large the “Center width”, it never bulges past the straight line between the two pools’ ends: at its widest the middle is flat); where a line ends sooner, the pool along that line thins to nothing where the line ends, so each line can have its own length, and the two pools still meet in the middle of the corner, as thick from either line (the longer line’s pool thins on from there to the end of the range). Auto line art traces the center of the rough lines and draws them thin. Lines running close together stay separate lines as long as any gap shows between them; only tiny specks of paper inside a stroke are filled. Where two lines run into each other, they come together gradually as in the rough, rather than turning into one line down the middle. Where lines cross or lie over each other, each line carries on as drawn in the rough (it does not bend into the crossing, and two overlapping lines do not melt into one). Lines crossing at a shallow slant carry straight on through the crossing, and lines that only touch (such as a hair outline drawn along the head) stay separate lines, each on its own side. Dots such as eyes stay filled dots. Branches shorter than the “Rough line width” are left out. “Taper the ends” can be switched on or off; when off, lines keep the same width right to their ends. Background Blend lays the background’s light and shadow over the picture in the “Hard Light” blend mode (the shadow color is not black or gray but the color of the background’s own shadows, darkened). The surroundings’ color goes over the whole picture in “Overlay” to set its overall color, light bouncing up from below and reflected from around goes on in “Screen”, and a strong colored light such as neon glows along the outline in “Addition (Glow)”. “Match the background’s tones” brings colors brighter or more vivid than the background back into its range, and gives the dark, middle and light tones the color cast of the background’s tones of the same brightness (black line art stays as it is). “Blur amount” is how much the background is blurred before its colors are taken. Color Adjust lets you set Saturation, Brightness, Contrast and Luminance, each from -100 to 100. Brightness adds to or subtracts from every color including black, while Luminance adjusts how bright the picture is in black and white (its luminance), so black stays black and the hue is kept while the picture gets brighter or darker (-100 makes it black, +100 doubles the luminance). Vivid colors move toward white as their luminance rises, so they keep getting brighter instead of stopping at their strongest channel. Value Alignment aligns the luminance of the whole picture to the target luminance you set, keeping hue and colour as far as possible; lowering the amount keeps more of the original luminance, and Saturation adjusts how strong the colours are. Texture’s Auto relief is off by default, so colors follow the drawing’s own light and dark and its shading stays as drawn; turn it on to add relief and shading automatically to match the shapes. Color Adjust is not in this list of 28; use it from the canvas Color Adjust panel and as an effect filter. Noise includes film grain, color noise, and VHS noise kinds.';

  @override
  String get helpLayerKeyframeTitle => 'Layer keyframes (per-part animation)';

  @override
  String get helpLayerKeyframeDesc =>
      'Set each layer’s position, scale, and rotation per frame, with the keyframes interpolated automatically. Where camera keyframes move the whole screen, this moves an individual layer only. Since each autofill part is generated as its own separate layer, this works directly for per-part animation — moving just an arm, opening and closing just a mouth, and so on. Each keyframe can also be given its own easing — Linear, Ease in, Ease out, Ease in and out, or Bounce — controlling how it transitions into the next keyframe, so motion doesn’t have to stay at a flat, constant speed. Set it up from the “Animation (keyframes)” button in timeline mode, choosing the layer there. The layer’s artwork itself doesn’t change — it’s a non-destructive transform of where it’s displayed. This only affects the timeline’s display (preview / export) and has no effect on actual drawing in canvas mode. Besides position, scale, and rotation, opacity, anchor, skew, and X/Y-axis rotation can also be keyframed. Easings also include Hold, which keeps the value and switches at the next key, and kinds that overshoot a little and come back.';

  @override
  String get helpLayerGroupTitle =>
      'Layer groups (moving multiple parts together)';

  @override
  String get helpLayerGroupDesc =>
      'Moves several layers together with a single keyframe stream. For example, if an “arm” is made up of two autofill parts — skin and sleeve — grouping them lets you move both with one keyframe operation. Create a group by multi-selecting layers (checkboxes) in the layer panel and tapping the “Group” icon in the bottom bar. A group’s motion is layered on top of each member layer’s own keyframes (if set), so you can combine the group’s overall movement with per-layer fine adjustments. A layer can belong to only one group at a time.';

  @override
  String get tipsScreenTitle => 'Tips';

  @override
  String get tipsSearchHint => 'Search tips...';

  @override
  String get tipsCategoryVideo => 'Video-making tips';

  @override
  String get tipsCategoryEfficiency => 'Tips to work faster';

  @override
  String get tipsCategoryDrawing => 'Tips for smoother drawing';

  @override
  String get tipsCategoryEffects => 'Tips for styling and polish';

  @override
  String get tipsCategoryExport => 'Export & workflow tips';

  @override
  String get tipsClipDuplicateTitle =>
      'Timeline clips can be duplicated, moved, and deleted';

  @override
  String get tipsClipDuplicateDesc =>
      'Tap an image, video, or audio clip to open its details. Use the copy icon to duplicate it and the delete icon to remove it. Long-press a clip and drag it to move where it starts. Handy for repeating a sound effect or placing the same image in another scene.';

  @override
  String get tipsTextCaptionTitle => 'Add captions with the text tool';

  @override
  String get tipsTextCaptionDesc =>
      'Use the text tool to place captions or comments frame by frame. Switching the font to pixel mode can also give the text a retro, old-game look.';

  @override
  String get tipsAutofillPresetTitle =>
      'Register an autofill setting for each part';

  @override
  String get tipsAutofillPresetDesc =>
      'Registering a setting per part — skin, hair, clothes — with shading included lets you automate most of the coloring just by drawing the lineart. You can also narrow down which settings are used in each project.With “Fill all parts at once”, a short mark inside each part colors hair, skin and clothes together, without splitting the line art per part.';

  @override
  String get tipsAutofillBaseCoatTitle =>
      'Autofill works fine as a single base-coat layer too';

  @override
  String get tipsAutofillBaseCoatDesc =>
      'Autofill is meant for coloring part by part, but you do not have to divide everything carefully — using it as a single, one-color base-coat layer over the whole lineart is handy on its own. Areas not enclosed by the autofill lineart are not filled, though. Enclosed areas fill in one pass, saving repeated bucket taps. Paint your colors by hand on top of that, and you get the benefit without the part-splitting work.';

  @override
  String get tipsAutofillManualPartColorTitle =>
      'Separate temporary fill colors by hand; keep the real lineart on one normal layer';

  @override
  String get tipsAutofillManualPartColorDesc =>
      'Use this workflow when you want to separate parts with bright temporary colors first, then replace them with their final colors. Draw all real lineart on one normal layer and keep it above the fill layers.\nFor each part, add an “Autofill lineart layer” and use its three-dot menu > “Assign part” to link the part. These are helper layers for this workflow, so leave them empty—do not draw the real lineart on them. From the same menu, choose “Run autofill” once to create the paired “Autofill layer”.\nOn each “Autofill layer”, manually paint a solid area for the matching part using an easy-to-see temporary color. Paint the area to be recolored, not just its outline.\nWhen the shapes are right, open “Run autofill” from the corresponding “Autofill lineart layer” menu and select “Update color while keeping shape”. This keeps your hand-painted shapes and applies the final colors from “Autofill Settings”. If you want the app to detect the parts from the lineart and color them automatically in one pass, use a different workflow: draw the actual lineart on the “Autofill lineart layers”.';

  @override
  String get tipsBrushFavoriteTitle =>
      'Favorite your go-to brushes to switch without hunting';

  @override
  String get tipsBrushFavoriteDesc =>
      'Tap the star icon on the brushes you use most to favorite them. The star icon at the top of the list lets you filter down to favorites only, cutting down on how long it takes to find one. Favorited brushes can’t be deleted by accident.';

  @override
  String get tipsPressureCurveTitle =>
      'Tune the pressure curve to match your hand';

  @override
  String get tipsPressureCurveDesc =>
      'The pressure curve in settings lets you place control points freely. If the strength response doesn’t feel right, adjust it to match your own pressure habits.';

  @override
  String get tipsExportFormatTitle =>
      'Pick the export format that fits your purpose';

  @override
  String get tipsExportFormatDesc =>
      'GIF export is great for casual posting to social media, transparent WebM is for layering over other video or keeping the background transparent, and MP4 is for a regular video file. Choosing per use case makes it easier to balance file size against quality.';

  @override
  String get tipsGestureShortcutTitle => 'Bind frequent actions to a gesture';

  @override
  String get tipsGestureShortcutDesc =>
      'From “Gestures” in settings, you can assign undo/redo or the eyedropper to a two-finger tap, three-finger tap, or long press. Since you don’t have to switch tools, it keeps your drawing rhythm from breaking.';

  @override
  String get tipsAudioRepeatTitle =>
      'Keep sound effects on rhythm with duplicated clips + fades';

  @override
  String get tipsAudioRepeatDesc =>
      'To reuse the same sound effect repeatedly, duplicate the clip and line up copies at offset timings, giving each one its own fade-in/fade-out. That produces a natural, rhythmic repeat of the effect.';

  @override
  String get tipsVerticalRubyTitle =>
      'Vertical text + ruby for a title-logo look';

  @override
  String get tipsVerticalRubyDesc =>
      'Combining vertical writing with ruby (furigana) in the text tool gives you a Japanese-style title logo or a distinctive heading. Letters and symbols rotate 90° automatically, and two consecutive half-width digits are set horizontally within one character’s height (tate-chu-yoko).';

  @override
  String get tipsBrushTrySaveTreeTitle =>
      'Try new brush settings on a duplicated brush';

  @override
  String get tipsBrushTrySaveTreeDesc =>
      'Brush settings are shared across the whole app, not stored per project. Going back in the save tree does not restore brush size, stabilization, or other brush settings. To try a big change, duplicate the brush in the brush list first and edit the copy; if you do not like it, delete the copy and keep using the original. Use the save tree to try changes to the drawing itself.';

  @override
  String get tipsEyedropperGestureTitle =>
      'Bind the eyedropper to a two-finger tap to keep your palette consistent';

  @override
  String get tipsEyedropperGestureDesc =>
      'Assigning the eyedropper to a two-finger tap in gesture settings lets you grab a nearby color instantly without switching tools. Handy for coloring while staying true to a character’s palette.';

  @override
  String get tipsRulerOnionTitle =>
      'Perspective ruler + onion skin to reuse a background';

  @override
  String get tipsRulerOnionDesc =>
      'Lay out a background’s depth with the perspective ruler, then move just the character while checking neighboring frames through onion skin — no need to redraw the background every frame.';

  @override
  String get tipsGradientTraceTitle =>
      'Gradient autofill + color tracing for a natural blend';

  @override
  String get tipsGradientTraceDesc =>
      'When using a gradient in an autofill setting, set the lineart color mode to color tracing so the line’s color shifts along with the gradient’s subtle color changes, keeping the boundary from standing out.';

  @override
  String get tipsGradientOutlineHairTitle =>
      'Gradient × specified-color outline for translucent hair';

  @override
  String get tipsGradientOutlineHairDesc =>
      'Create a front-hair part in your autofill setting and set the fill to a gradient with your hair color and transparent as the two colors. Set the angle to 90°, adjust the feather strength and color-switch position to taste, then check “Outline with specified color” and pick the outline color from Recently Used Colors, choosing the same color you just used for the hair. Repeat the same steps for the shadow-color part as well as the base hair part for hair with a translucent, see-through feel.';

  @override
  String get tipsRainNoiseTitle =>
      'Rain + animated noise for a damp atmosphere';

  @override
  String get tipsRainNoiseDesc =>
      'Layering a light animated noise filter over the rain filter adds a sense of particles in the air on top of the raindrops themselves, for a damp, rainy-day texture.';

  @override
  String get tipsPartKeyframeGroupTitle =>
      'Bounce a character with part keyframes + grouping';

  @override
  String get tipsPartKeyframeGroupDesc =>
      'Animate each autofill part with layer keyframes, then group the related parts to bounce them together — you can create a mini animation that sways to music without redrawing a thing.';

  @override
  String get tipsLowSpecSettingsTitle =>
      'On low-spec devices, revisit performance settings and undo history';

  @override
  String get tipsLowSpecSettingsDesc =>
      'If things feel heavy, try switching performance settings to the “low quality” preset and lowering the undo history length too. That reduces memory use and can make things run more smoothly.';

  @override
  String get tipsSeriesPresetFolderTitle =>
      'Manage a series with autofill-setting filtering + folder organization';

  @override
  String get tipsSeriesPresetFolderDesc =>
      'When making multiple episodes of the same work, group the projects by episode in a folder, and narrow down which autofill settings each project uses. That keeps each character’s palette from getting mixed up and keeps work efficient.';

  @override
  String get tipsPixelToneRetroTitle =>
      'Pixel-mode stamps + screentone fill for a unified retro look';

  @override
  String get tipsPixelToneRetroDesc =>
      'Combining pixel-mode stamps with the checker and grid screentones exclusive to pixel mode lets you unify the whole screen with a pixel-art texture. Great for a retro-game feel.';

  @override
  String get tipsMagicWandLassoTitle =>
      'Magic wand + lasso fill for faster color separation';

  @override
  String get tipsMagicWandLassoDesc =>
      'Select a broad area at once with the select tool’s magic wand, then adjust overflow or missing parts by drawing on or erasing the Selection layer with the pen, eraser, or bucket. Using lasso selection as-is replaces the previous selection.';

  @override
  String get tipsCommonLayerFolderTitle =>
      'Common layers + folders to reuse across episodes';

  @override
  String get tipsCommonLayerFolderDesc =>
      'For a logo or credit text used in every episode of a series, turn it into a common layer. A common layer shows across frames within the same project; it is not copied as-is into another episode’s project. To reuse it in a new episode, duplicate the project or pass it on with a share file. Set the common layer’s visible range to show it only on the frames you need. In the layer panel it is managed separately from normal layers as a common layer.';

  @override
  String get tipsSelectionLayerTitle =>
      'Redraw the selection itself on the selection layer';

  @override
  String get tipsSelectionLayerDesc =>
      'The special row pinned to the top of the layer panel — a layer that holds the selection itself. Refine a range made with the selection tools by drawing or erasing it with the pen, eraser, or bucket. The buttons at the right of the row offer “Reset selection” and “Invert selection”. Only draw filters that reshape the selection itself can be applied to it (Gaussian Blur, Lens Blur, Fisheye, Lens Distortion, Pixel Art, and Mosaic). It can’t be added from the add menu — there is only one. Another layer’s ︙ menu has “Make selection from layer”, which builds a selection from that layer’s painted pixels.';

  @override
  String get tipsStrokeDecayFadeTitle =>
      'Stroke decay + fade for a brush-pen feel';

  @override
  String get tipsStrokeDecayFadeDesc =>
      'In the brush settings, Fade sets the opacity and distance at the start and end of a stroke, and Taper (entry and exit) sets the width and distance there, each separately. Combine them with stroke decay to fade only the start, draw out only a long thin exit, or make the two ends asymmetric for expressive calligraphy- and ink-brush strokes.';

  @override
  String get tipsColorMixingFadeTitle =>
      'Color mixing + fade for a paint-like blend';

  @override
  String get tipsColorMixingFadeDesc =>
      'Adding fade to a brush that has color mixing enabled makes it blend with the color underneath on the same layer while the stroke turns translucent towards its start and end — much closer to how real paint behaves.';

  @override
  String get tipsOutlineAnimeStyleTitle =>
      'Outline + anime style for a cel-animation finish';

  @override
  String get tipsOutlineAnimeStyleDesc =>
      'First reduce the color count with the anime-style filter, then draw the outline onto a new layer with the Outline draw filter, for a crisp, cel-animation-like finish. If you apply anime style after outlining, apply it to the artwork layer, not the outline layer.';

  @override
  String get tipsLevelsToneCurveTitle =>
      'Levels + tone curve for a graphic-design look';

  @override
  String get tipsLevelsToneCurveDesc =>
      'Push the contrast hard with levels first, then sculpt the gradation with the tone curve, for a poster-like graphic look that departs from photographic tonality.';

  @override
  String get tipsMosaicChromaticTitle =>
      'Mosaic + chromatic aberration for a rough CRT texture';

  @override
  String get tipsMosaicChromaticDesc =>
      'Lower the resolution with mosaic, then layer chromatic aberration on top, for a rough texture like watching an old CRT TV — a different flavor from the CRT filter on its own.';

  @override
  String get tipsEndCardWatermarkTitle =>
      'Watermark is for your signature, End Mark is separate';

  @override
  String get tipsEndCardWatermarkDesc =>
      'Use the watermark feature when you want to add your own signature or mark to a video. The end mark is the NIARIM logo added to the end of MP4, WebM, and AVI exports. Premium membership or the end mark editing benefit lets you show or hide it per project. GIFs get a small NIARIM icon and app name in a corner instead. If you want a custom closing without using the end mark, you can recreate a similar effect yourself by adding an image layer with a fade in/out.';

  @override
  String get tipsVerticalPixelFontTitle =>
      'Mix live-action footage with hand-drawn art for “live-action × anime”';

  @override
  String get tipsVerticalPixelFontDesc =>
      'Since this app is both an illustration app and a video editor, you can also try something like this. Place a live-action video clip on the timeline, then use onion skin on a layer above it to hand-draw speed lines or a character over the footage — creating a mixed-media video where hand-drawn animation overlays live action.';

  @override
  String get tipsTimelineMarkerTitle =>
      'Use timestamps to line up sound and mouth flaps';

  @override
  String get tipsTimelineMarkerDesc =>
      'A timestamp attaches a note to a frame. Tap its name or the triangle above the frame to jump to that frame. Press and hold it, or right-click it with a mouse, to open the menu for editing or deleting it.';

  @override
  String get tipsCommunityYoutubeTitle =>
      'Posting to the Work Plaza goes through YouTube';

  @override
  String get tipsCommunityYoutubeDesc =>
      'When you post to the Work Plaza, your work is published through YouTube. NIARIM does not transmit, collect, or store the video file itself on the developer’s servers. If you set the video to “Unlisted” on the YouTube side, it won’t appear in YouTube search results or in your channel’s video list, but it can still be viewed from the Work Plaza. Note, however, that anyone with the link can watch an unlisted video.';

  @override
  String get tipsToolbarCustomizeTitle =>
      'Reorder or hide toolbar tools to cut down finger travel';

  @override
  String get tipsToolbarCustomizeDesc =>
      'From toolbar editing in settings, you can hide tools you never use and reorder the ones you do to sit somewhere your finger reaches easily. Trimming the list down keeps you from hunting for a tool and shortens finger travel, picking up your drawing rhythm.';

  @override
  String get tipsAutofillBlendModeTitle =>
      'Change shading texture with an autofill part’s blend mode';

  @override
  String get tipsAutofillBlendModeDesc =>
      'Each part in an autofill setting can have its own blend mode. Set a shadow part to “overlay” or “soft light” instead of “multiply” for softer shading that feels like light passing through — a hidden degree of freedom that lets you change the texture of shading without changing the color.';

  @override
  String get tipsStampBlendModeTitle =>
      'Stamps + blend mode for a light effect';

  @override
  String get tipsStampBlendModeDesc =>
      'Setting a placed stamp layer’s blend mode to “screen” or “addition” makes glow lines or sparkle effects blend naturally into the background and really stand out.';

  @override
  String get tipsQuickToolPenSubTitle =>
      'Quick tool + pen sub-tools for a workflow that never stops';

  @override
  String get tipsQuickToolPenSubDesc =>
      'Register your most-used tools to the quick tool, and also make use of the pen sub-tools (long-press the pen to switch to screentone fill or stamp placement) — you’ll cut down how often you jump between panels and keep your rhythm going.';

  @override
  String get tipsAutofillToneReuseTitle =>
      'Reuse a screentone fill just by redrawing the lineart, via autofill’s screentone setting';

  @override
  String get tipsAutofillToneReuseDesc =>
      'Setting each part in an autofill setting to “use screentone” reproduces the screentone fill automatically every time you redraw the lineart — no need to reapply the screentone frame by frame.';

  @override
  String get tipsAutofillMisfillTitle =>
      'Knowing how autofill works cuts down on fill mistakes';

  @override
  String get tipsAutofillMisfillDesc =>
      'Autofill is not a generative-AI feature — it is an application of per-layer bucket fill. So when a single part has a gap enclosed by lines, such as inside long hair, that gap gets filled too. A good countermeasure is to first assign each part a bright, highly saturated color and run one pass. Mistakes stand out immediately, making the autofill layer easy to correct by hand; once you have fixed it, set the real colors and run autofill again to overwrite, and misfills drop sharply.';

  @override
  String get tipsHomeWidgetTitle =>
      'Keep a work in view with a home screen widget';

  @override
  String get tipsHomeWidgetDesc =>
      'Pick a work from Settings → Home screen widgets, and a single frame from it appears as a static image on your phone’s home screen. The “Choose a work” screen shares the same sort, search, and favorites filter as the project list tab, and the frame picker gives you the same playback and seek controls as the timeline so you can find just the right frame. Add the New work and Plaza widgets alongside it for one-tap access to drawing and browsing posted works from your home screen. Home screen widgets are an Android feature and are not available in the Windows version.';

  @override
  String get tipsAutofillTransparentFixTitle =>
      'Erase autofill overflow with a transparent-color bucket fill';

  @override
  String get tipsAutofillTransparentFixDesc =>
      'When autofill spills into an area you did not want filled, a bucket fill with the drawing color set to transparent is easier than scrubbing with the eraser. Bucket fill processes a whole line-enclosed region at once, so a single tap wipes out just the overflow cleanly.';

  @override
  String get tipsRadialVignetteTitle =>
      'Radial ruler + vignette for speed-line impact';

  @override
  String get tipsRadialVignetteDesc =>
      'Draw a burst of speed lines all at once with the radial ruler, then layer the vignette draw filter on top for a manga-climax kind of punch.';

  @override
  String get tipsClippingGradientTitle =>
      'Clipping + gradient to keep shading re-editable';

  @override
  String get tipsClippingGradientDesc =>
      'Clip a gradient layer onto a character layer, and you can re-adjust the shading just by changing the gradient’s extent and angle — no need to redraw its shape with a brush.';

  @override
  String get tipsToneCurveSepiaTitle =>
      'Tone curve + color adjust for a retro-photo feel';

  @override
  String get tipsToneCurveSepiaDesc =>
      'There is no standalone sepia item among the effect filters. Adjust the light/dark contrast with the tone curve effect filter, raise the R curve a little and lower the B curve a little to shift it brown, then lower Saturation in Color Adjust for a faded old-photograph texture.';

  @override
  String get tipsCameraLensBlurTitle =>
      'Camera keyframes + lens blur for a zoom-blur effect';

  @override
  String get tipsCameraLensBlurDesc =>
      'Timing a stronger lens blur effect filter to the moment a camera keyframe zooms in gives it the punch of a live-action zoom blur.';

  @override
  String get tipsBlurVignetteBgTitle =>
      'Gaussian blur + vignette for a soft background bokeh';

  @override
  String get tipsBlurVignetteBgDesc =>
      'Layer the Gaussian blur and vignette draw filters onto just the background layer, and your main character naturally stands out, giving a camera-like depth-of-field finish.';

  @override
  String get tipsSepiaVignetteTitle =>
      'Sepia-like tones + vignette for an antique-photo video';

  @override
  String get tipsSepiaVignetteDesc =>
      'There is no standalone sepia item among the effect filters. Raise the tone curve’s R a little, lower B a little, and lower Saturation in Color Adjust for sepia-like tones, then add Vignette for the darkened corners and faded look of an antique photograph.';

  @override
  String get tipsVideoTrimReuseTitle =>
      'Reuse the same video file by changing each clip’s trim range';

  @override
  String get tipsVideoTrimReuseDesc =>
      'Even the same video file can be placed as a different-feeling cut each time by changing its start/end trim per clip. Gives you variety without adding more source material.';

  @override
  String get tipsSaveSlotAutoSaveTitle =>
      'Use save slots and autosave for different jobs';

  @override
  String get tipsSaveSlotAutoSaveDesc =>
      'NIARIM keeps up to 3 autosaves. Use a save slot to keep an important version and load it later from the save list.';

  @override
  String get tipsQuickToolSwipeTitle =>
      'Swipe up on the quick tool to reorder it';

  @override
  String get tipsQuickToolSwipeDesc =>
      'To change what’s registered in the quick tool, you can open the management popup with an upward swipe, not just a long press. Handy for reordering fast while operating one-handed.';

  @override
  String get tipsDrawingAreaCameraTitle =>
      'A wider drawing area + camera keyframes for safe panning and zooming';

  @override
  String get tipsDrawingAreaCameraDesc =>
      'Setting the drawing area wider than the export bounds means panning or zooming with camera keyframes won’t risk cutting off the edge of the screen. Worth checking before adding a big camera move.';

  @override
  String get tipsWebmCommonLayerTitle =>
      'Transparent WebM + a common layer to keep the background separate';

  @override
  String get tipsWebmCommonLayerDesc =>
      'If you are compositing a character exported as transparent WebM over a background in other video software, keeping the background on its own common layer is handy. A visible common layer is included in the export, though, so hide the background common layer, or set its visible range outside the export range, before exporting the transparent WebM.';

  @override
  String get tipsLeftHandedWorkspaceTitle =>
      'Left-handed mode + workspace settings for an easier setup';

  @override
  String get tipsLeftHandedWorkspaceDesc =>
      'If you’re left-handed, turning on left-handed mode in workspace settings mirrors the docked panels, so they’re less likely to sit under your drawing hand.';

  @override
  String get tipsTransferDeviceTitle =>
      'Move your work to another device with a transfer file';

  @override
  String get tipsTransferDeviceDesc =>
      'If you want to switch devices and keep drawing in the same environment, the transfer (.niatra) feature moves your settings, brushes, screentones, stamps, palettes, and more all together. To hand over a project you’re working on, use “Share (.niashare)” instead.';

  @override
  String get fontSettingsTabDownloaded => 'Downloaded';

  @override
  String get fontSettingsTabSearch => 'Find & Download';

  @override
  String get fontSettingsTabImport => 'Import';

  @override
  String get fontDownloadedSearchHint => 'Search by font name...';

  @override
  String get fontPixelModeTooltip =>
      'Pixel mode (for dot fonts. Renders crisply without anti-aliasing)';

  @override
  String get fontEmptyTitle => 'No fonts';

  @override
  String get fontEmptyHint =>
      'Add fonts from the “Find & Download” or “Import” tabs';

  @override
  String fontDeleteUsageCounts(int projects, int watermarks) {
    return 'Projects and trash: $projects. Watermark presets: $watermarks.';
  }

  @override
  String get fontDeleteSavedUsageWarning =>
      'Text that uses this font, including in earlier saves, may appear in a different font after deletion.';

  @override
  String get fontRenameDialogTitle => 'Rename Font';

  @override
  String get fontImportTitle => 'Import a font saved on this device';

  @override
  String get fontImportFormats => 'Supported formats: TTF / OTF';

  @override
  String get fontSelectFileButton => 'Select File';

  @override
  String get fontUnsupportedSnackbar => 'This font could not be loaded.';

  @override
  String fontAddedSnackbar(String name) {
    return 'Added “$name” (shown in the Downloaded tab)';
  }

  @override
  String get fontCorruptedSnackbar => 'The font is corrupted.';

  @override
  String get licenseScreenTitle => 'Terms & Licenses';

  @override
  String get licenseSectionTerms => 'Terms of Service';

  @override
  String get licenseCreditBody => 'Default body text';

  @override
  String get licenseCreditHeading => 'Headings, titles and buttons';

  @override
  String get licenseCreditNumbers => 'Numbers on Android';

  @override
  String get licenseCreditCjkBody =>
      'Bundled subsets for Simplified and Traditional Chinese body text and Korean characters';

  @override
  String get licenseCreditCjkHeading =>
      'Bundled fallback subsets for Korean and Chinese headings';

  @override
  String get licenseCreditFallback =>
      'Fallback for characters missing from Kuramubon';

  @override
  String get licenseCreditTextTool => 'Bundled text tool font';

  @override
  String licenseCreditCatalog(String path) {
    return 'Download additional text tool fonts from $path.';
  }

  @override
  String get licenseCreditCatalogAuthor =>
      'See the font’s page on Google Fonts for its designers.';

  @override
  String get licenseCreditCatalogLicense =>
      'Find the license for each font in the font catalog.';

  @override
  String get licenseCreditIcons => 'Eraser, fill and shape tool icons';

  @override
  String get licenseCreditIconLicense =>
      'Icons use CC BY 4.0, the font uses SIL Open Font License 1.1 and the package uses the MIT License.';

  @override
  String get licenseSectionFonts => 'Fonts Used';

  @override
  String get licenseSectionOss => 'Open Source Software Licenses';

  @override
  String get licenseOssListTitle => 'List of Library Licenses';

  @override
  String get licenseOssListSubtitle =>
      'Shows the licenses of the OSS packages used by this app';

  @override
  String get licenseFfmpegNote =>
      'WebM and AVI export, and mixing the sound put into MP4, use FFmpeg (LGPL 3.0, via ffmpeg_kit_flutter_new_video). Source for the modified version: https://github.com/sk3llo/ffmpeg_kit_flutter\nMP4 video and its AAC sound are made by the device’s built-in encoders, not by FFmpeg.';

  @override
  String licenseFontCreditMeta(String author, String license) {
    return 'Author: $author   License: $license';
  }

  @override
  String get toolbarPenTooltip => 'Pen (long-press for sub-tools)';

  @override
  String get toolbarPenFirstUseTip =>
      'Long-press the pen to switch between brush, screentone, and stamp.';

  @override
  String get toolbarBucketTooltip =>
      'Bucket (long-press to switch flat/screentone fill)';

  @override
  String get toolbarBucketFirstUseTip =>
      'Long-press the bucket to switch between flat fill and screentone fill.';

  @override
  String get toolbarSelectTooltip => 'Select (long-press to change type)';

  @override
  String get toolbarShapeTooltip => 'Shape (tap to choose type)';

  @override
  String get toolbarTextFirstUseTip =>
      'Freely place text. You can also change the font, color, and outline.';

  @override
  String get toolbarQuickToolFirstUseTip =>
      'Tap to cycle through your registered tools in order. Long-press or swipe up to edit your registered tools.';

  @override
  String get firstUseTipOperationGuideTitle => 'Basic controls';

  @override
  String get firstUseTipOperationGuideBody =>
      'A single tap on a toolbar icon switches to that tool. Long-press the same icon, or swipe up on it, to open that tool’s detailed settings (brush type, fill mode, selection mode and so on). Double-tap an icon for a short description of the tool. You can read all of this again in Help.';

  @override
  String get focusModeMenuPullDownFirstUseTip =>
      'When the window is at the bottom of the screen, pulling the title further down shrinks the window, and lifting your finger collapses it.';

  @override
  String get helpBasicGestureTitle => 'Basic controls (tap, long-press, swipe)';

  @override
  String get helpBasicMouseTitle => 'Basic controls (mouse, pen, keyboard)';

  @override
  String get helpBasicGestureDesc =>
      'A single tap on a toolbar icon switches to that tool. Long-press the same icon, or swipe up on it, to open its detailed settings. Behind that long-press or swipe you will find: brush / screentone / stamp / lasso fill for the pen, solid vs. screentone for the bucket, rectangle / lasso / magic wand for the selection tool, blur vs. mosaic for the finger tool, and the registered tool list for the quick-swap tool. Double-tapping an icon shows a short description at the bottom of the screen.\nOn the canvas, pinch with two fingers to zoom, drag with two fingers to pan, tap with two fingers to undo and with three fingers to redo. Double-tap the left or right edge of the screen to move to the previous or next frame.\nWith a mouse or pen tablet connected, the wheel zooms and dragging with the middle or right button pans, and hovering shows a circle the size of the brush. The wheel scrolls horizontal strips sideways and adjusts sliders, and right-clicking a row or card opens the same menu as its three-dot button. The mouse back button and the Esc key (outside the editing screens) return to the previous screen.';

  @override
  String get toolbarStampColorLockedSnackbar =>
      'Stamps carry their own color, so the color can’t be changed';

  @override
  String get toolbarLayerTooltip => 'Layers';

  @override
  String get toolbarQuickToolTooltip =>
      'Quick Tool (long-press/swipe up to edit)';

  @override
  String get toolbarSaveTooltip => 'Save (Save Tree)';

  @override
  String get toolbarBucketFlatFill => 'Flat Fill';

  @override
  String get toolbarBucketToneListLabel => 'Screentones';

  @override
  String get toolbarSelectRect => 'Rectangle Select';

  @override
  String get toolbarSelectLasso => 'Lasso Select';

  @override
  String get toolbarSelectMagicWand => 'Auto Select (Magic Wand)';

  @override
  String canvasSelectionShapeTooltip(String shape) {
    return 'Selection type: $shape';
  }

  @override
  String get creativePanelFavoritesOnlyTooltip => 'Show Favorites Only';

  @override
  String get creativePanelSearchTooltip => 'Search by Name';

  @override
  String get creativePanelSearchModeKeyword =>
      'Searching by keyword (tap for tag search)';

  @override
  String get creativePanelSearchModeTag =>
      'Searching by tag (tap for keyword search)';

  @override
  String get communitySearchModeKeywordLabel => 'Keyword';

  @override
  String get communitySearchModeTagLabel => 'Tag';

  @override
  String get creativePanelTagSearchHint => 'Search by tag';

  @override
  String get creativePanelTagNoneYet =>
      'No tags yet — add them from the edit screen';

  @override
  String get creativePanelTagsLabel => 'Tags';

  @override
  String get creativePanelTagsHint => 'Separate with commas or spaces';

  @override
  String get assetTagRemoveAllTitle => 'Remove all tags?';

  @override
  String assetTagRemoveAllBody(String name) {
    return 'This will remove all tags from “$name”.';
  }

  @override
  String get assetTagRemoveAllConfirm => 'Remove all';

  @override
  String get creativePanelTagClearFilter => 'Clear tag filter';

  @override
  String get widgetSettingsTitle => 'Home screen widgets';

  @override
  String get widgetSettingsDescription =>
      'Place three widgets on your home screen: “Launch screen”, “Create an Animation”, and “Work Plaza”. For each one, choose the app’s theme colors, colors you pick, or a single frame from one of your works. Add them by long-pressing your home screen.';

  @override
  String get widgetSettingsSubtitle => 'Work to display, widget color';

  @override
  String get widgetArtworkPickButton => 'Choose a work';

  @override
  String get widgetSectionArtwork => 'Launch screen widget';

  @override
  String get widgetSectionArtworkDesc => 'Tapping it opens NIARIM.';

  @override
  String get widgetSectionCreate => 'Create an Animation widget';

  @override
  String get widgetSectionCreateDesc =>
      'Tapping it opens the “New Project” screen.';

  @override
  String get widgetSectionPlaza => 'Work Plaza widget';

  @override
  String get widgetSectionPlazaDesc => 'Tapping it opens the Work Plaza.';

  @override
  String get widgetArtworkNone => 'No work selected';

  @override
  String get widgetArtworkInTrash =>
      'The selected work is in the trash. Restore it to display it again.';

  @override
  String widgetArtworkFrameNumberLabel(int n) {
    return 'Frame $n';
  }

  @override
  String get widgetArtworkFramePickerHint =>
      'Tap the frame you want to display.';

  @override
  String get widgetArtworkFramePickerConfirmButton => 'Use this frame';

  @override
  String get widgetArtworkNoFrames => 'This scene doesn’t have any frames yet.';

  @override
  String get widgetColorFollowTheme => 'Match the app theme';

  @override
  String get widgetColorCustom => 'Pick a color';

  @override
  String get widgetColorBase => 'Background color';

  @override
  String get widgetColorForeground => 'Text and icon color';

  @override
  String get widgetNoProjects => 'No works yet';

  @override
  String get widgetNoProjectsHint =>
      'Once you create a work, you can choose it here to show on the widget.';

  @override
  String get widgetArtworkShowNone => 'Don’t show a work';

  @override
  String get assetTagLineArt => 'Line art';

  @override
  String get assetTagBasic => 'Basic';

  @override
  String get assetTagMainLine => 'Main line';

  @override
  String get assetTagPaint => 'Painting';

  @override
  String get assetTagBlur => 'Blur';

  @override
  String get assetTagMixing => 'Blending';

  @override
  String get assetTagAnalog => 'Analog';

  @override
  String get assetTagDecoration => 'Decoration';

  @override
  String get assetTagRough => 'Rough';

  @override
  String get assetTagEffect => 'Effects';

  @override
  String get assetTagTaper => 'Taper';

  @override
  String get assetTagPixelArt => 'Pixel art';

  @override
  String get assetTagHalftone => 'Halftone';

  @override
  String get assetTagShadow => 'Shadow';

  @override
  String get assetTagLine => 'Lines';

  @override
  String get assetTagGradient => 'Gradient';

  @override
  String get assetTagTexture => 'Texture';

  @override
  String get assetTagClothing => 'Clothing';

  @override
  String get assetTagMesh => 'Mesh';

  @override
  String get assetTagBackground => 'Background';

  @override
  String get assetTagPattern => 'Pattern';

  @override
  String get assetTagShape => 'Shapes';

  @override
  String get assetTagSymbol => 'Symbols';

  @override
  String get assetTagManga => 'Manga';

  @override
  String get creativePanelFolderButton => 'Folder';

  @override
  String get creativePanelCreateButton => 'New';

  @override
  String get creativePanelImportButton => 'Import';

  @override
  String get creativePanelFolderAllChip => 'All';

  @override
  String get creativePanelEditAction => 'Edit';

  @override
  String get toneTitle => 'Screentones';

  @override
  String get toneEmpty => 'No screentones';

  @override
  String get toneSearchHint => 'Search by screentone name';

  @override
  String get toneEditTitle => 'Edit Screentone';

  @override
  String get toneChangeTextureButton => 'Change Texture Image';

  @override
  String get toneCreateDialogTitle => 'Custom Screentone';

  @override
  String toneImportFailedSnackbar(String error) {
    return 'Failed to load the screentone: $error';
  }

  @override
  String toneExportFailedSnackbar(String error) {
    return 'Failed to export the screentone: $error';
  }

  @override
  String get privacyPolicyScreenTitle => 'Privacy Policy';

  @override
  String get stampTitle => 'Stamps';

  @override
  String get stampSearchHint => 'Search by stamp name';

  @override
  String get stampEmpty => 'No stamps';

  @override
  String get stampCreateDialogTitle => 'Custom Stamp';

  @override
  String stampExportFailedSnackbar(String error) {
    return 'Failed to export the stamp: $error';
  }

  @override
  String stampImportFailedSnackbar(String error) {
    return 'Failed to load the stamp: $error';
  }

  @override
  String get stampEditTitle => 'Edit Stamp';

  @override
  String get stampRotationLabel => 'Rotation';

  @override
  String get stampPixelModeLabel => 'Pixel mode';

  @override
  String get stampPixelModeHint =>
      'Renders as pixel art (mosaic + reduced colors)';

  @override
  String get stampDensityLabel => 'Density';

  @override
  String get stampScatterLabel => 'Scatter';

  @override
  String get stampChangeImageButton => 'Change Stamp Image';

  @override
  String get themeSettingsTitle => 'Theme & Appearance';

  @override
  String get themeColorCustomizeSection => 'Color Customization';

  @override
  String get themeColorAccent => 'Accent Color';

  @override
  String get themeColorText => 'Body & regular text color';

  @override
  String get themeColorButtonText => 'Text & icon color on colored surfaces';

  @override
  String get themeAdvancedColors => 'Advanced color settings';

  @override
  String get themeAdvancedColorsHint =>
      'Colors that match a basic color change along with it. You can also set them individually.';

  @override
  String get themeColorMenuText => 'Menu & app bar text color';

  @override
  String get themeColorSelectionText => 'Selected text & icon color';

  @override
  String get themeColorPanelBg => 'Panel Background Color';

  @override
  String get themeColorMenuBg => 'Menu Background Color';

  @override
  String get themeColorSelection => 'Selection Color';

  @override
  String get themeColorUpdateMark => 'Update Mark Color';

  @override
  String get themeColorUpdateMarkHint =>
      'Used for update marks and for notices that need your attention.';

  @override
  String get themeColorWarning => 'Warning Color';

  @override
  String get themeColorWarningHint =>
      'Used for actions that can’t be undone, such as deleting, and for notices when something couldn’t be saved.';

  @override
  String get themeResetConfirmTitle => 'Reset the theme colors?';

  @override
  String get themeResetConfirmAction => 'Reset';

  @override
  String get themeUnreadableResetButton => 'Restore default colors';

  @override
  String get themeUnreadableResetDone =>
      'The theme has been reset to the default colors.';

  @override
  String get themePresetSection => 'Themes';

  @override
  String get themePresetInUseLabel => 'In use';

  @override
  String themePresetDuplicateName(String name) {
    return '$name (Copy)';
  }

  @override
  String get themeDuplicateAction => 'Duplicate';

  @override
  String themeAdoptColorsSnackbar(String name) {
    return 'Applied the colors of “$name” to your current colors. Editing them will not change the original theme.';
  }

  @override
  String themeEditPresetSnackbar(String name) {
    return 'Now editing “$name”. Changes in Color customization are saved to this theme.';
  }

  @override
  String get themeExportMenuItem => 'Export (.niatheme)';

  @override
  String themeExportFailedSnackbar(String error) {
    return 'Export failed: $error';
  }

  @override
  String get themeImportSuccessSnackbar => 'Imported the .niatheme file';

  @override
  String get themeImportInvalidFile =>
      'This file is not a theme or is damaged.';

  @override
  String get themeImportMissingColors =>
      'The theme is missing required colors or settings, or their format is invalid.';

  @override
  String get themeImportLowContrast =>
      'The imported theme has low contrast. It was added to the list and your current colors are still active.';

  @override
  String get themeImportReadFailed => 'The theme file could not be read.';

  @override
  String get themeSaveAsNewButton => 'Save Current Settings as New Theme';

  @override
  String get themeImportButton => 'Import .niatheme';

  @override
  String get themePresetNameDialogTitle => 'Theme Name';

  @override
  String get themeDefaultPresetName => 'My Theme';

  @override
  String get onionSkinTitle => 'Onion Skin';

  @override
  String get onionSkinPrevFrame => 'Previous Frame';

  @override
  String get onionSkinNextFrame => 'Next Frame';

  @override
  String get onionSkinFrameInterval => 'Frame Interval';

  @override
  String get onionSkinFadeByDistance => 'Darker When Closer';

  @override
  String get onionSkinColorPickerTitle => 'Choose a Color';

  @override
  String get onionSkinOnFixed => 'ON (Fixed)';

  @override
  String get onionSkinFrameCount => 'Frame Count';

  @override
  String onionSkinFrameCountFixed(int count) {
    return '$count frame(s) (Fixed)';
  }

  @override
  String get onionSkinColorLabel => 'Color';

  @override
  String get onionSkinOpacityLabel => 'Opacity';

  @override
  String get onionSkinMoreColors => 'More colors';

  @override
  String get onionSkinFrameCountHint =>
      'To change the frame count, choose “Custom” quality in Performance settings.';

  @override
  String get exportScreenTitle => 'Export';

  @override
  String get exportPresetSection => 'Preset';

  @override
  String get exportPresetStandard => 'Standard';

  @override
  String get exportPresetHighQuality => 'High Quality';

  @override
  String get exportPresetCustom => 'Custom';

  @override
  String get exportAdvancedSettings => 'Advanced Settings';

  @override
  String get exportFpsLabel => 'FPS';

  @override
  String exportFpsDiffersNote(int source, int output) {
    return 'The work runs at $source fps. Exporting at $output fps keeps its length by repeating or skipping frames (the preview plays at $source fps).';
  }

  @override
  String exportUseWorkFps(int fps) {
    return 'Use the work’s $fps fps';
  }

  @override
  String exportPreviewAtFps(int fps) {
    return 'Preview at $fps fps on the timeline';
  }

  @override
  String get exportFormatSection => 'Format';

  @override
  String get exportRangeSection => 'What to export';

  @override
  String get exportRangeAllScenes => 'All scenes';

  @override
  String get exportSizeQualitySection => 'Size and quality';

  @override
  String get exportQualitySmall => 'Smaller file';

  @override
  String get exportQualityHigh => 'Cleaner picture';

  @override
  String get exportSequenceButton =>
      'Export the frames as numbered pictures (PNG)';

  @override
  String exportSequenceFolderName(String name) {
    return '$name (frames)';
  }

  @override
  String exportSequenceDone(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Exported $count numbered pictures',
      one: 'Exported 1 numbered picture',
    );
    return '$_temp0 (in “$folder” in Works).';
  }

  @override
  String get exportFormatMp4 => 'MP4';

  @override
  String get exportFormatMp4Subtitle => 'Share or post a finished video.';

  @override
  String get exportFormatGif => 'GIF';

  @override
  String get exportFormatGifSubtitle => 'Loop a short animation without sound.';

  @override
  String get exportFormatWebmSubtitle =>
      'Layer the animation over another video with a transparent background.';

  @override
  String get exportFormatAvi => 'AVI';

  @override
  String get exportFormatAviSubtitle =>
      'Use in an editor that accepts Motion JPEG AVI. The background is opaque.';

  @override
  String get exportStartButton => 'Start Export';

  @override
  String get timelineHideEndCard => 'Hide end mark';

  @override
  String get timelineShowEndCard => 'Show end mark';

  @override
  String get exportCurrentConditions => 'Export with current conditions';

  @override
  String get exportRetryBenefits => 'Check benefits again';

  @override
  String get exportBenefitsUnavailable =>
      'Benefits could not be verified. Retry or export with the conditions shown.';

  @override
  String get exportBenefitsChecking => 'Checking benefits…';

  @override
  String get exportFirst90Seconds => 'Export first 90 seconds';

  @override
  String get premiumBannerFullExportTitle => 'Export the full project';

  @override
  String get premiumBannerEndCardBody =>
      'Premium membership or the end mark editing benefit lets you show or hide the official end mark and the GIF corner logo. Making-of videos use the same setting.';

  @override
  String get premiumBannerWatermarkBody =>
      'Premium membership or the watermark benefit lets you add and edit your own watermark.';

  @override
  String get premiumBannerToneCurveBody =>
      'Adjust brightness and colors with Tone Curve in draw and effect filters using Premium membership or the Tone Curve benefit.';

  @override
  String get premiumBannerLevelsBody =>
      'Adjust the tonal range with Levels in draw and effect filters using Premium membership or the Levels benefit.';

  @override
  String get premiumBannerAutomationBody =>
      'Create, edit, and run automations with Premium membership or the automation benefit.';

  @override
  String get premiumBannerMembershipDetails => 'Learn about Premium membership';

  @override
  String get premiumBannerBenefitDetails => 'Learn about benefits';

  @override
  String get premiumPackHalfPrice =>
      'Complete Pack for half the individual total';

  @override
  String get premiumPackPriceBasis =>
      'Compared with redeeming each benefit separately for the same period.';

  @override
  String get exportKeepsPlaybackTime =>
      'Changing the export FPS preserves the original play time.';

  @override
  String get exportLongProjectNote =>
      'Exporting all of a project longer than 90 seconds requires Premium or the extended duration benefit. You can export the first 90 seconds.';

  @override
  String exportOutputWithoutEndCard(String duration) {
    return 'Main video $duration (no end mark)';
  }

  @override
  String exportOutputWithEndCard(String duration) {
    return 'Main video $duration + NIARIM end mark (5 seconds)';
  }

  @override
  String exportOutputWithCornerLogo(String duration) {
    return 'Main video $duration (NIARIM logo in a corner)';
  }

  @override
  String get exportProjectNotFoundError => 'Project not found';

  @override
  String get exportFailedTitle => 'Couldn’t export';

  @override
  String exportFailedError(String error) {
    return 'Export failed: $error';
  }

  @override
  String get exportInProgressTitle => 'Exporting';

  @override
  String get exportGifEncoding => 'Encoding GIF…';

  @override
  String get exportStageFrames => 'Drawing frames…';

  @override
  String get exportStageMixingAudio => 'Mixing audio…';

  @override
  String get exportStageEncodingVideo => 'Encoding video…';

  @override
  String get exportGifSizeWarningTitle => 'This GIF will be large';

  @override
  String exportGifSizeWarning(String size) {
    return 'GIF files grow quickly; at these settings this one will be about $size. A smaller size or frame rate makes it smaller.';
  }

  @override
  String get exportNoFrames =>
      'There are no frames to export. Add a frame first.';

  @override
  String get exportPostToPlaza => 'Post to the plaza';

  @override
  String get projectSaveFailedNotice =>
      'Your work could not be saved. Please check the free space on this device.';

  @override
  String get projectSaveFailedNoSpace =>
      'There is not enough free space to save your work. Delete files you no longer need to make room.';

  @override
  String get canvasEditMenuExportSubtitle => 'Export as MP4, GIF and more';

  @override
  String get exportCancelledSnackbar => 'Export cancelled';

  @override
  String get exportCancelHint =>
      'Finishing the final step — cancellation will apply once it’s done';

  @override
  String get exportOutdatedAutofillTitle => 'Autofill is not up to date';

  @override
  String get exportOutdatedAutofillBody =>
      'Some autofill layers haven’t been updated. Export anyway?';

  @override
  String get exportContinueButton => 'Continue';

  @override
  String get exportCompleteTitle => 'Export Complete';

  @override
  String exportCompleteFramesBody(int count) {
    return 'Exported $count frame(s).';
  }

  @override
  String exportSoundsLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count sounds could not be put in the export (their material files are missing or unreadable). The video was exported without them.',
      one:
          '$count sound could not be put in the export (its material file is missing or unreadable). The video was exported without it.',
    );
    return '$_temp0';
  }

  @override
  String exportVideosLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count video materials could not be shown in the export (their material files are missing or unreadable). Nothing was drawn in their place.',
      one:
          '$count video material could not be shown in the export (its material file is missing or unreadable). Nothing was drawn in its place.',
    );
    return '$_temp0';
  }

  @override
  String get exportSaveLocationHint =>
      'Find your export by its project name in Works on the home screen. Choose Share to save it to a photo app or open it in another app.';

  @override
  String get exportOpenWorks => 'Open Works';

  @override
  String get exportBackToProjectsButton => 'Back to Projects';

  @override
  String get exportBackToTimelineButton => 'Back to Timeline';

  @override
  String get exportAnotherButton => 'Export Again';

  @override
  String get newProjectScreenTitle => 'New Project';

  @override
  String get newProjectDefaultName => 'New Project';

  @override
  String get newProjectNameLabel => 'Project name';

  @override
  String get newProjectSizeLabel => 'Size';

  @override
  String get newProjectPresetFullHd =>
      'Full HD (16:9 – for YouTube and other landscape videos)';

  @override
  String get newProjectPresetHd => 'HD (16:9 – lightweight)';

  @override
  String get newProjectPresetSquare =>
      '1:1 Square (for Twitter/Instagram posts)';

  @override
  String get newProjectPresetVertical =>
      '9:16 Vertical (for YouTube Shorts/Reels/Stories)';

  @override
  String get newProjectPresetPortrait =>
      '4:5 Portrait (for Instagram feed posts)';

  @override
  String get newProjectPresetAnalog => '4:3 (classic broadcast ratio)';

  @override
  String get newProjectPresetQvga => 'QVGA (4:3 – small size)';

  @override
  String get newProjectPresetLight => 'Light (4:3 – smallest size)';

  @override
  String get newProjectCustomSize => 'Custom';

  @override
  String get newProjectMaxEdgeHint => 'The longer side can be set up to 1920px';

  @override
  String get newProjectWidthLabel => 'Width (px)';

  @override
  String get newProjectHeightLabel => 'Height (px)';

  @override
  String get newProjectWidthShort => 'Width';

  @override
  String get newProjectHeightShort => 'Height';

  @override
  String get newProjectSizePresetManageButton => 'Size settings';

  @override
  String get newProjectSaveCustomSizeButton => 'Save this size';

  @override
  String get newProjectSaveCustomSizeDialogTitle =>
      'Enter a name for this size';

  @override
  String get newProjectSaveCustomSizeNameLabel => 'Size name';

  @override
  String get newProjectSaveCustomSizeSavedSnackbar => 'Size saved';

  @override
  String get canvasSizePresetManageScreenTitle => 'Size settings';

  @override
  String get canvasSizePresetEmpty => 'No saved sizes yet';

  @override
  String get canvasSizePresetEmptyHint =>
      'Specify a custom size on the new project screen and tap “Save this size” to add one';

  @override
  String get canvasSizePresetEditDialogTitle => 'Edit size';

  @override
  String newProjectDurationLabel(String max) {
    return 'Length (max $max)';
  }

  @override
  String newProjectDurationLabelWithPremiumHint(String max) {
    return 'Length (max $max; up to 2 hours with Premium or the extended duration benefit)';
  }

  @override
  String newProjectDurationSeconds(int n) {
    return '${n}s';
  }

  @override
  String get newProjectDurationUnit => 's';

  @override
  String newProjectDurationHms(int h, int m, int s) {
    return '${h}h ${m}m ${s}s';
  }

  @override
  String newProjectDurationHm(int h, int m) {
    return '${h}h ${m}m';
  }

  @override
  String newProjectDurationH(int h) {
    return '${h}h';
  }

  @override
  String newProjectDurationMs(int m, int s) {
    return '${m}m ${s}s';
  }

  @override
  String newProjectDurationM(int m) {
    return '${m}m';
  }

  @override
  String get newProjectBackgroundColorLabel => 'Background color';

  @override
  String get newProjectDrawingAreaTitle => 'Expand drawing area';

  @override
  String get newProjectDrawingAreaSubtitle =>
      'Adds space you can draw on outside the export frame';

  @override
  String get newProjectScaleLabel => 'Scale';

  @override
  String newProjectScaleValue(String value) {
    return '$value×';
  }

  @override
  String newProjectDrawableAreaInfo(String width, String scale, String result) {
    return 'Drawable area: $width×$scale = $result';
  }

  @override
  String newProjectTotalFrames(int count) {
    return 'Total frames: $count';
  }

  @override
  String newProjectExportSizeInfo(String size) {
    return 'Export size: $size';
  }

  @override
  String newProjectDrawingAreaInfo(String size) {
    return 'Drawing area: $size';
  }

  @override
  String get colorPickerTitle => 'Color picker';

  @override
  String get colorPickerWheelTab => 'Color wheel';

  @override
  String get colorPickerSlidersTab => 'Sliders';

  @override
  String get colorPickerOpacityLabel => 'Opacity';

  @override
  String get colorPickerHexCopiedSnackbar => 'Copied HEX code';

  @override
  String get colorPickerRecentColorsLabel => 'Recent colors';

  @override
  String get colorPickerRecentColorsEmpty => 'None yet';

  @override
  String get colorPickerPaletteLabel => 'Palette';

  @override
  String get colorPickerNewPaletteTooltip => 'New palette';

  @override
  String get colorPickerManagePaletteTooltip => 'Manage palette';

  @override
  String get colorPickerPaletteEmptyHint =>
      'No colors yet. Tap “+” to add the current color.';

  @override
  String get colorPickerPaletteLongPressHint => 'Long-press to remove';

  @override
  String get colorPickerAddCurrentColorButton => 'Add current color to palette';

  @override
  String get colorPickerPaletteNameLabel => 'Palette name';

  @override
  String get colorPickerDefaultPaletteName => 'My Palette';

  @override
  String get colorPickerFavoriteAdd => 'Add to favorites';

  @override
  String get colorPickerFavoriteRemove => 'Remove from favorites';

  @override
  String get penSubToolTabBrush => 'Brush';

  @override
  String get penSubToolTabTone => 'Screentone';

  @override
  String get penSubToolTabStamp => 'Stamp';

  @override
  String get penSubToolTabLassoFill => 'Lasso fill';

  @override
  String get penSubToolToneTooltipMessage =>
      'Choose a screentone to paint screentone patterns with the bucket or pen.';

  @override
  String get penSubToolStampTooltipMessage =>
      'Place stamps of a fixed shape. Long-press to set rotation, density, and more.';

  @override
  String penSubToolBrushSizeOpacity(int size, int opacity) {
    return '${size}px · $opacity%';
  }

  @override
  String get brushSearchHint => 'Search by brush name';

  @override
  String get brushEmpty => 'No brushes';

  @override
  String get brushCreateDialogTitle => 'Custom brush';

  @override
  String brushExportFailedSnackbar(String error) {
    return 'Failed to export brush: $error';
  }

  @override
  String get brushSettingsSizeLabel => 'Size';

  @override
  String get brushSettingsOpacityLabel => 'Opacity';

  @override
  String get brushSettingsSpacingLabel => 'Spacing';

  @override
  String get brushSettingsBlurRadiusLabel => 'Blur radius';

  @override
  String get brushSettingsPixelModeTitle => 'Pixel mode';

  @override
  String get brushSettingsFadeModeTitle => 'Fade';

  @override
  String get brushSettingsFadeOff => 'OFF';

  @override
  String get brushSettingsFadeWeak => 'Weak';

  @override
  String get brushSettingsFadeMedium => 'Medium';

  @override
  String get brushSettingsFadeStrong => 'Strong';

  @override
  String get brushSettingsFadeCustom => 'Custom';

  @override
  String get brushSettingsFadeStartValueLabel => 'Start value (%)';

  @override
  String get brushSettingsFadeEndValueLabel => 'End value (%)';

  @override
  String get brushSettingsFadeDistanceLabel => 'Distance (px)';

  @override
  String get brushSettingsTaperModeTitle => 'Taper';

  @override
  String get brushSettingsTaperStartValueLabel => 'Entry width (%)';

  @override
  String get brushSettingsTaperStartDistanceLabel => 'Entry distance (px)';

  @override
  String get brushSettingsTaperEndValueLabel => 'Exit width (%)';

  @override
  String get brushSettingsTaperEndDistanceLabel => 'Exit distance (px)';

  @override
  String get brushSettingsStrokeDecayTitle => 'Stroke decay';

  @override
  String get brushSettingsStrokeDecaySubtitle =>
      'Opacity decreases the longer you keep drawing';

  @override
  String get brushSettingsMixingTitle => 'Mixing mode';

  @override
  String get brushSettingsMixingOff => 'Digital';

  @override
  String get brushSettingsMixingOil => 'Oil-style mixing';

  @override
  String get brushSettingsMixingWatercolor => 'Watercolor-style mixing';

  @override
  String get brushSettingsMixingBrightnessCorrection => 'Brightness correction';

  @override
  String get brushSettingsMixingAmount => 'Mixing amount';

  @override
  String get brushSettingsMixingStretch => 'Color stretch';

  @override
  String get brushSettingsMixingWater => 'Water';

  @override
  String get brushSettingsMixingPigment => 'Pigment';

  @override
  String get brushSettingsMixingBleed => 'Bleed';

  @override
  String get brushSettingsMixingTexture => 'Texture';

  @override
  String get brushSettingsMixingSoftEdge => 'Soft edge';

  @override
  String get brushSettingsMixingOilHint =>
      'Mixes with the colors below like paint and drags the picked-up color along the stroke.';

  @override
  String get brushSettingsMixingWatercolorHint =>
      'Paints in the chosen color; over other paint it layers like transparent paint and mixes with it. When you lift the pen the wash dries and bleeds past the brush. More water makes it paler and more see-through, blends it into the colors underneath and spreads it further. Less water paints crisply, mixes little and hardly spreads. To pool color at the edge, apply the Watercolor Edge draw filter.';

  @override
  String get projectDetailNotFoundTitle => 'Project';

  @override
  String get projectDetailNotFoundBody => 'Project not found';

  @override
  String get projectDetailFirstFrameTooltip => 'First frame';

  @override
  String get projectDetailPrevFrameTooltip => 'Back 1 frame';

  @override
  String get projectDetailPauseTooltip => 'Pause';

  @override
  String get projectDetailPlayTooltip => 'Play';

  @override
  String get projectDetailNextFrameTooltip => 'Forward 1 frame';

  @override
  String get projectDetailLastFrameTooltip => 'Last frame';

  @override
  String get projectDetailFullscreenTooltip => 'Show preview fullscreen';

  @override
  String get projectDetailFullscreenCloseTooltip => 'Close fullscreen preview';

  @override
  String get projectDetailStartEditButton => 'Start editing';

  @override
  String get projectDetailTagsQuickAction => 'Tags';

  @override
  String get projectDetailShareQuickAction => 'Share';

  @override
  String get projectDetailFavoriteRegistered => 'Favorited';

  @override
  String get projectDetailFavoriteUnregistered => 'Not favorited';

  @override
  String get projectDetailInfoSectionTitle => 'Project info';

  @override
  String get projectDetailInfoExportSize => 'Export size';

  @override
  String get projectDetailInfoDrawingArea => 'Drawing area';

  @override
  String projectDetailInfoDrawingAreaValue(String size, String scale) {
    return '$size  ($scale)';
  }

  @override
  String get projectDetailInfoTotalFrames => 'Total frames';

  @override
  String get projectDetailInfoWorkTime => 'Work time';

  @override
  String get projectDetailInfoLastSaved => 'Last saved';

  @override
  String get projectDetailInfoSize => 'Size';

  @override
  String get projectDetailAddTagHint => 'Add a tag';

  @override
  String projectDetailNiashareFailedSnackbar(String error) {
    return 'Failed to create .niashare: $error';
  }

  @override
  String projectNiashareSavedNotShared(String reason) {
    return 'The share file was created and saved in “Created by me” in Shared. $reason';
  }

  @override
  String get projectDetailTrashMenuItem => 'Move to Trash';

  @override
  String get commonOff => 'OFF';

  @override
  String get perfSettingsScreenTitle => 'Performance Settings';

  @override
  String get perfSettingsQualitySection => 'Quality settings';

  @override
  String get perfSettingsQualityLow => 'Low';

  @override
  String get perfSettingsQualityMedium => 'Medium';

  @override
  String get perfSettingsQualityHigh => 'High';

  @override
  String get perfSettingsQualityCustom => 'Custom';

  @override
  String get perfSettingsQualityDescLow =>
      'For devices where you want lighter performance (1 onion skin frame each way, 5 save slots)';

  @override
  String get perfSettingsQualityDescMedium =>
      'For a typical device (3 onion skin frames each way, 10 save slots)';

  @override
  String get perfSettingsQualityDescHigh =>
      'For a device with performance to spare (5 onion skin frames each way, tree-based saves)';

  @override
  String get perfSettingsQualityDescCustom => 'Set each item individually';

  @override
  String get perfSettingsCapacitySection => 'Storage & performance settings';

  @override
  String get perfSettingsUndoLimitTitle => 'Undo steps';

  @override
  String get perfSettingsUndoLimitSubtitle => 'More steps use more memory';

  @override
  String perfSettingsUndoLimitValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n steps',
      one: '$n step',
    );
    return '$_temp0';
  }

  @override
  String get perfSettingsTrashAutoDeleteTitle => 'Auto-delete trash';

  @override
  String get perfSettingsTrashAutoDeleteSubtitle =>
      'How long projects and files stay in Trash';

  @override
  String perfSettingsTrashApplyConfirm(int count) {
    return 'Applying this setting will permanently delete $count expired Trash items now.';
  }

  @override
  String perfSettingsTrashApplied(int count) {
    return 'Permanently deleted $count expired Trash items.';
  }

  @override
  String homeTrashDaysUntilPermanentDelete(int days) {
    return 'Auto-delete in $days d';
  }

  @override
  String get perfSettingsTrashAutoDeleteOff => 'OFF';

  @override
  String perfSettingsTrashAutoDeleteValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days',
      one: '$n day',
    );
    return '$_temp0';
  }

  @override
  String get perfSettingsCurrentSettingsSection => 'Current settings';

  @override
  String get perfSettingsTiltLabel => 'Tilt detection';

  @override
  String get perfSettingsTiltOn => 'ON';

  @override
  String get perfSettingsTiltOff => 'OFF';

  @override
  String get perfSettingsOnionPrevLabel => 'Onion skin (previous)';

  @override
  String get perfSettingsOnionNextLabel => 'Onion skin (next)';

  @override
  String perfSettingsOnionFrameCountValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n frames',
      one: '$n frame',
    );
    return '$_temp0';
  }

  @override
  String get perfSettingsSaveModeLabel => 'Save mode';

  @override
  String get perfSettingsSlotCountLabel => 'Slot count';

  @override
  String perfSettingsSlotCountValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n slots',
      one: '$n slot',
    );
    return '$_temp0';
  }

  @override
  String get perfSettingsResetButton => 'Reset to default';

  @override
  String get perfSettingsCopyPresetButton => 'Copy from preset';

  @override
  String get perfSettingsTiltSwitchTitle => 'Apply pen tilt to brush';

  @override
  String get perfSettingsShowPrevOnionTitle => 'Show previous frame';

  @override
  String get perfSettingsOnionCountPrevLabel =>
      'Onion skin frame count (previous)';

  @override
  String get perfSettingsShowNextOnionTitle => 'Show next frame';

  @override
  String get perfSettingsOnionCountNextLabel => 'Onion skin frame count (next)';

  @override
  String get perfSettingsSaveModeSlot => 'Slot-based';

  @override
  String get perfSettingsSaveModeTree => 'Tree-based';

  @override
  String get perfSettingsResetDialogTitle =>
      'Reset custom quality settings to default?';

  @override
  String perfSettingsResetDialogBody(String preset) {
    return 'The default restores the “$preset” settings that were automatically chosen from your device’s performance at first launch.';
  }

  @override
  String get perfSettingsResetConfirmButton => 'Reset';

  @override
  String get perfSettingsCopyPresetDialogTitle => 'Choose a preset to copy';

  @override
  String get perfSettingsCopyPresetDialogBody =>
      'Choose a preset to copy into your custom settings.';

  @override
  String get perfSettingsCopyDescLow => 'Shows 1 frame each way · lightweight';

  @override
  String get perfSettingsCopyDescMedium => 'Shows 3 frames each way · standard';

  @override
  String get perfSettingsCopyDescHigh =>
      'Shows 5 frames each way · high quality';

  @override
  String get filterPanelTitle => 'Filter';

  @override
  String filterPanelTitleBulk(int count) {
    return 'Filter (applying to $count frames)';
  }

  @override
  String get filterSearchClear => 'Clear search';

  @override
  String get filterSearchHint => 'Search filters';

  @override
  String get filterNameGaussianBlur => 'Gaussian Blur';

  @override
  String get filterNameLensBlur => 'Lens Blur';

  @override
  String get filterNameAnimeStyle => 'Anime Style';

  @override
  String get filterNameOutline => 'Outline';

  @override
  String get filterNameInvert => 'Invert colors';

  @override
  String get filterNameToneCurve => 'Tone Curve';

  @override
  String get filterNameLevels => 'Levels';

  @override
  String get filterNameSharpen => 'Sharpen';

  @override
  String get filterNameUnsharpMask => 'Unsharp Mask';

  @override
  String get filterSharpenStrength => 'Sharpen strength';

  @override
  String get filterUnsharpAmount => 'Amount';

  @override
  String get filterNameVignette => 'Vignette';

  @override
  String get filterVignetteRange => 'Range';

  @override
  String get filterVignetteDensity => 'Density';

  @override
  String get filterVignetteHint =>
      'Range: how far in from the corners the shading reaches. Density: how dark the corners get.';

  @override
  String get filterVignetteColor => 'Vignette color';

  @override
  String get filterNameNoise => 'Film Grain';

  @override
  String get filterNoiseStrength => 'Grain strength';

  @override
  String get filterNameRetroAnime => 'Retro Anime';

  @override
  String get filterNameCrt => 'CRT';

  @override
  String get filterRetroStrength => 'Strength';

  @override
  String get filterCrtScreenStrength => 'Scanlines & phosphor';

  @override
  String get filterCrtAberration => 'Color misregistration';

  @override
  String get filterCrtBleed => 'Beam bleed';

  @override
  String filterOutlineLayerNameSuffix(String name) {
    return '$name (Outline)';
  }

  @override
  String get filterStrengthBlurRadius => 'Strength (blur radius)';

  @override
  String get filterColorLevels => 'Color levels';

  @override
  String get filterEdgeStrength => 'Line darkness';

  @override
  String get filterAnimeBorderWidth => 'Border width';

  @override
  String get filterAnimeBorderThreshold => 'Color difference threshold';

  @override
  String get filterAnimeBorderHint =>
      'Lines are drawn on the darker side of every border where colors differ by at least this threshold. A width of 0 draws none.';

  @override
  String get filterOutlineColor => 'Outline color';

  @override
  String get filterOutlineWidth => 'Outline width';

  @override
  String get filterOutlineErosion =>
      'Reach inside (0 = only outside the original edge)';

  @override
  String get filterToneCurveLinear => 'Standard';

  @override
  String get filterToneCurveBrighten => 'Brighten';

  @override
  String get filterToneCurveDarken => 'Darken';

  @override
  String get filterToneCurveHighContrast => 'High contrast';

  @override
  String get filterToneCurveLowContrast => 'Low contrast';

  @override
  String get filterToneCurveInvert => 'Invert';

  @override
  String get filterToneCurveHint =>
      'Tap an empty spot on the curve to add a point, drag a point to move it, and long-press any point except the two ends to delete it. R, G and B are curves for each color, applied after the RGB curve.';

  @override
  String get filterToneCurveResetChannel => 'Reset channel';

  @override
  String get filterLevelsInputBlack => 'Input: Black';

  @override
  String get filterLevelsInputWhite => 'Input: White';

  @override
  String get filterLevelsGamma => 'Gamma';

  @override
  String get filterLevelsOutputBlack => 'Output: Black';

  @override
  String get filterLevelsOutputWhite => 'Output: White';

  @override
  String get filterLevelsHint =>
      'R, G and B adjust each color on its own, after the RGB settings. Gamma changes the midtones (above 1 brightens, below 1 darkens).';

  @override
  String get filterApplied => 'Filter applied';

  @override
  String get filterApplyButton => 'Apply';

  @override
  String filterApplyBulkButton(int count) {
    return 'Apply to $count frames';
  }

  @override
  String get filterEmpty => 'No filters';

  @override
  String get filterNoMatch => 'No filters match';

  @override
  String get filterShowAll => 'Show all';

  @override
  String get filterReorder => 'Reorder';

  @override
  String get filterReorderDone => 'Finish reordering';

  @override
  String get filterReorderReset => 'Back to the original order';

  @override
  String get filterReorderHint =>
      'Drag the handle on the right of a row to reorder.';

  @override
  String get filterApplyingTitle => 'Applying filter';

  @override
  String filterApplyingSubtitle(String name, int count) {
    return '$name　$count frames';
  }

  @override
  String get projectListNewFolderTitle => 'New folder';

  @override
  String get projectListFolderHint =>
      'You can also use this to group multiple episodes or a series of the same work';

  @override
  String get projectListEmptyTitle => 'No projects';

  @override
  String get projectListEmptyHint => 'Tap + to create a new one';

  @override
  String get projectListOpenAction => 'Open';

  @override
  String get projectListCreateShareAction => 'Create .niashare';

  @override
  String get projectListEditFolderAction => 'Edit name & color';

  @override
  String get projectListDeleteFolderConfirmTitle => 'Delete this folder?';

  @override
  String get projectListFolderRootOption => 'No folder (root)';

  @override
  String get projectListEditFolderTooltip => 'Edit folder';

  @override
  String get projectListCreateFolderAction => 'Create new folder';

  @override
  String get projectListFolderColorLabel => 'Folder color';

  @override
  String get projectListMaterialIncludeTitle => 'Include materials';

  @override
  String get projectListMaterialIncludeHint =>
      'If not included, the recipient will see a warning about missing materials.';

  @override
  String get projectListMaterialImage => 'Images';

  @override
  String get projectListMaterialVideo => 'Videos';

  @override
  String get projectListMaterialAudio => 'Audio';

  @override
  String get projectListShareFontNamesHint =>
      'Only the names of added fonts used in this project are shared. Install them separately on the receiving device.';

  @override
  String get projectListIncludeAutofillPresets => 'Include autofill settings';

  @override
  String projectListIncludeAutofillPresetsHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Also sends the $count autofill settings this project uses. The recipient can choose colors and run autofill without reassigning parts.',
      one:
          'Also sends the autofill setting this project uses. The recipient can choose colors and run autofill without reassigning parts.',
    );
    return '$_temp0';
  }

  @override
  String get blendModeNormal => 'Normal';

  @override
  String get blendModeMultiply => 'Multiply';

  @override
  String get blendModeScreen => 'Screen';

  @override
  String get blendModeOverlay => 'Overlay';

  @override
  String get blendModeAddition => 'Addition (Glow)';

  @override
  String get blendModeSubtract => 'Subtract';

  @override
  String get blendModeDarken => 'Darken';

  @override
  String get blendModeLighten => 'Lighten';

  @override
  String get blendModeColorBurn => 'Color Burn';

  @override
  String get blendModeColorDodge => 'Color Dodge';

  @override
  String get blendModeHardLight => 'Hard Light';

  @override
  String get blendModeSoftLight => 'Soft Light';

  @override
  String get blendModeDifference => 'Difference';

  @override
  String get blendModeHue => 'Hue';

  @override
  String get blendModeSaturation => 'Saturation';

  @override
  String get blendModeColor => 'Color';

  @override
  String get blendModeLuminosity => 'Luminosity';

  @override
  String get blendModeLinearBurn => 'Linear Burn';

  @override
  String get blendModeLinearDodge => 'Linear Dodge';

  @override
  String get blendModeVividLight => 'Vivid Light';

  @override
  String get blendModeLinearLight => 'Linear Light';

  @override
  String get blendModePinLight => 'Pin Light';

  @override
  String get blendModeHardMix => 'Hard Mix';

  @override
  String get blendModeExclusion => 'Exclusion';

  @override
  String get blendModeDivide => 'Divide';

  @override
  String get autofillLineColorModeSpecified => 'Specified color';

  @override
  String get autofillLineColorModeSameAsFill => 'Same as fill';

  @override
  String get autofillLineColorModeTraceAdjust =>
      'Color trace / blend with lines';

  @override
  String get autofillGradientTypeLinear => 'Linear';

  @override
  String get autofillGradientTypeRadialCenterOut => 'Radial: center → outward';

  @override
  String get autofillGradientTypeRadialOutCenter => 'Radial: outward → center';

  @override
  String get autofillSampleGray => 'Grayscale underpainting';

  @override
  String get autofillSampleLead => 'Protagonist';

  @override
  String get autofillSampleHeroine => 'Heroine';

  @override
  String get autofillSamplePartUnderpaint => 'Underpainting';

  @override
  String get autofillSamplePartHair => 'Hair';

  @override
  String get autofillSamplePartSkin => 'Skin';

  @override
  String get autofillSamplePartTop => 'Top';

  @override
  String get autofillSamplePartBottom => 'Bottoms';

  @override
  String get autofillSamplePartShoes => 'Shoes';

  @override
  String get autofillSamplePartRibbon => 'Ribbon';

  @override
  String get autofillSamplePartEyeWhite => 'Eye white';

  @override
  String get autofillSamplePartPupil => 'Pupil';

  @override
  String get autofillSamplePartIris => 'Iris';

  @override
  String get autofillSamplePartCatchlight => 'Eye catchlight';

  @override
  String autofillSamplePartShadow(String part, int number) {
    return '$part shadow $number';
  }

  @override
  String autofillSamplePartHighlight(String part) {
    return '$part highlight';
  }

  @override
  String get autofillPresetScreenTitle => 'Autofill Settings';

  @override
  String get autofillPresetSearchHint => 'Search settings';

  @override
  String get autofillPresetEmptyFavorites => 'No favorite settings';

  @override
  String get autofillPresetEmpty => 'No settings yet';

  @override
  String get autofillPresetEmptyHint =>
      'Tap + in the bottom right to create one';

  @override
  String autofillPresetPartsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count parts',
      one: '$count part',
    );
    return '$_temp0';
  }

  @override
  String get autofillPresetNewDialogTitle => 'New';

  @override
  String get autofillPresetNameLabel => 'Setting name';

  @override
  String get autofillPresetRenameDialogTitle => 'Rename setting';

  @override
  String autofillPresetDeleteConfirmTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get autofillFabImportOption => 'Import';

  @override
  String get autofillPresetExportMenuItem => 'Export (.niafill)';

  @override
  String autofillPresetImportSuccessSnackbar(int count) {
    return 'Imported $count preset(s)';
  }

  @override
  String autofillPresetImportFailedSnackbar(String error) {
    return 'Import failed: $error';
  }

  @override
  String get autofillShareConflictTitle => 'Autofill setting differs';

  @override
  String autofillShareConflictBody(String name) {
    return 'This device already has the same autofill setting as the “$name” you received, but its colors or other content differ. Choose what to do.';
  }

  @override
  String get autofillShareConflictOverwrite => 'Overwrite and update';

  @override
  String get autofillShareConflictOverwriteHint =>
      'Replaces the setting on this device with the content you received. Lineart layers keep their part assignments, and the next time you run autofill, they’re filled with the new colors. Parts on this device that the received setting lacks are kept.';

  @override
  String get autofillShareConflictAddNew => 'Add as a separate setting';

  @override
  String get autofillShareConflictAddNewHint =>
      'Keeps the setting on this device as it is and adds the received content as a new setting.';

  @override
  String get autofillShareConflictAddNewWorkHint =>
      'The lineart layers in the received project use the parts of the added setting.';

  @override
  String autofillPresetExportFailedSnackbar(String error) {
    return 'Export failed: $error';
  }

  @override
  String autofillPresetDuplicateName(String name) {
    return '$name (Copy)';
  }

  @override
  String get autofillPartSearchHint => 'Search by part name';

  @override
  String autofillPartUnconfiguredBanner(int count, String names) {
    return '$count part(s) are not yet set up: $names (no screentone selected)';
  }

  @override
  String autofillDeleteUsage(int projects, int layers) {
    String _temp0 = intl.Intl.pluralLogic(
      projects,
      locale: localeName,
      other: '$projects projects',
      one: '1 project',
    );
    String _temp1 = intl.Intl.pluralLogic(
      layers,
      locale: localeName,
      other: '$layers lineart layers',
      one: '1 lineart layer',
    );
    return 'This affects $_temp0 and $_temp1. Assign another part before running autofill on those layers.';
  }

  @override
  String get autofillPartEmpty => 'No parts\nTap + to add one';

  @override
  String get autofillPartToneUnselected => 'No screentone selected';

  @override
  String get autofillPartAddDialogTitle => 'Add part';

  @override
  String get autofillPartNameLabel => 'Part name';

  @override
  String get autofillPartAddButton => 'Add';

  @override
  String get autofillPartRenameDialogTitle => 'Rename part';

  @override
  String autofillPartDetailDialogTitle(String name) {
    return '$name details';
  }

  @override
  String get autofillPartFillColorLabel => 'Fill color';

  @override
  String get autofillPartSelectColorButton => 'Choose color';

  @override
  String get autofillPartOutlineLabel => 'Outline with specified color';

  @override
  String get autofillPartOutlineWidthName => 'Outline width';

  @override
  String get autofillPartLineGapName => 'Close the gap between lines and fill';

  @override
  String get autofillPartLineGapHint =>
      'Higher values fill further under the soft edge of the lines, narrowing the gap between line art and fill (useful when an outline, or a line color matching the fill, makes the gap visible).';

  @override
  String get fillJoinOpenStrokesTitle => 'Join open lines and fill';

  @override
  String get fillJoinOpenStrokesHint =>
      'When a stroke’s start and end don’t meet, or a line stops just short of another line, the line’s end is extended at its own angle and curve until it runs into a line or the other extended end, and the gap is closed there before filling. Where the extended ends run into nothing, the gap is closed with a straight line. Lines far apart are never joined. The joins only decide the area to fill; the lines you drew stay as they are.';

  @override
  String get lassoFillLineGapLabel => 'Close the gap between lines and fill';

  @override
  String get lassoFillLineGapHint =>
      'Higher values fill further under the soft edge of the lines. At 0, anything with a trace of color counts as a line.';

  @override
  String get autofillEyedropperFromThumbnailButton => 'Pick from image';

  @override
  String get autofillEyedropperDialogTitle => 'Pick a color from the image';

  @override
  String get autofillEyedropperDialogHint => 'Tap the image to pick a color';

  @override
  String get autofillEyedropperPickedLabel => 'Picked color';

  @override
  String get autofillEyedropperImageLoadFailedSnackbar =>
      'Couldn’t load the image.';

  @override
  String get autofillThumbnailMenuItem => 'Set thumbnail image';

  @override
  String get autofillThumbnailLoadButton => 'Load image';

  @override
  String get autofillThumbnailDeleteButton => 'Delete thumbnail image';

  @override
  String get autofillThumbnailDeleteConfirmTitle =>
      'Delete the thumbnail image?';

  @override
  String get autofillThumbnailDeleteConfirmBody =>
      'This reverts to the default part-color display (up to 4 colors).';

  @override
  String get autofillThumbnailCropDialogTitle => 'Adjust the thumbnail image';

  @override
  String get autofillThumbnailCropDialogHint =>
      'Drag to move, pinch to zoom, twist with two fingers to rotate';

  @override
  String get autofillThumbnailCropLoadFailed =>
      'Couldn’t load the image. Please try a different one.';

  @override
  String get autofillThumbnailSetSnackbar => 'Thumbnail image set';

  @override
  String get autofillPartGradientSetButton => 'Set gradient';

  @override
  String get autofillPartGradientEditButton => 'Edit gradient';

  @override
  String get autofillPartFillOpacityName => 'Opacity (fill layer)';

  @override
  String get autofillPartLineColorLabel => 'Line color';

  @override
  String get autofillPartTraceHueName => 'Hue';

  @override
  String get autofillPartTraceSaturationName => 'Saturation';

  @override
  String get autofillPartTraceLightnessName => 'Lightness';

  @override
  String get autofillPartLineOpacityName => 'Opacity (line layer)';

  @override
  String get autofillPartToneLabel => 'Screentone';

  @override
  String get autofillPartUseToneCheckbox => 'Use screentone';

  @override
  String get autofillPartBlendModeLabel => 'Blend mode';

  @override
  String get autofillPartApplyButton => 'Apply';

  @override
  String autofillPartGradientDialogTitle(String name) {
    return '$name gradient';
  }

  @override
  String get autofillPartGradientTypeLabel => 'Type';

  @override
  String get autofillPartGradientTypeInfo =>
      'Linear: the color changes along the angle you set. Radial center→out: colors change from the center outward. Radial out→center: colors change from the outside inward.';

  @override
  String get autofillPartGradientFeatherInfo =>
      'At 0%, the boundary between adjacent colors is sharp. At 100%, colors blend completely and smoothly all the way to the edge of the next color.';

  @override
  String get autofillLineColorModeTraceAdjustInfo =>
      'Keeps the original line color but shifts its hue, saturation, and lightness slightly. Use this when you want to keep the line art’s shading instead of filling lines with a flat color.';

  @override
  String autofillPartGradientAngleLabel(int value) {
    return 'Angle: $value°';
  }

  @override
  String get autofillPartGradientAngleName => 'Angle';

  @override
  String get autofillPartGradientColorLabel => 'Colors';

  @override
  String get autofillPartGradientAddColorButton => 'Add color';

  @override
  String get autofillPartGradientRemoveButton => 'Remove gradient';

  @override
  String get autofillPartGradientFeatherName => 'Blur strength';

  @override
  String get autofillPartGradientDragHint =>
      'Drag the handle on the right to reorder colors';

  @override
  String autofillPartGradientStopLabel(int value) {
    return 'Position: $value%';
  }

  @override
  String get autofillPartGradientStopDragHint =>
      'Drag the ▲ markers to adjust the color stops. The gradient spans the full bounds of the part’s fill.';

  @override
  String get saveTreeScreenTitleTree => 'Save Tree';

  @override
  String get saveTreeScreenTitleSlot => 'Save Slots';

  @override
  String get timelineExportMenuItem => 'Export';

  @override
  String get timelineExportFrameMenuItem => 'Export frame as image';

  @override
  String get timelineExportFrameDialogTitle => 'Export frame as image';

  @override
  String get timelineExportFrameDialogMessage =>
      'Save the currently displayed frame as a still image. Choose a format.';

  @override
  String get timelineExportFramePngOption => 'Save as PNG';

  @override
  String get timelineExportFrameJpegOption => 'Save as JPEG';

  @override
  String timelineExportFrameSuccessSnackbar(String fileName) {
    return 'Saved as $fileName (you can find it in the Works tab)';
  }

  @override
  String get timelineExportFrameErrorSnackbar => 'Failed to export the frame';

  @override
  String get timelineDurationChangeMenuItem => 'Change duration';

  @override
  String get timelineCanvasSizeChangeMenuItem => 'Change canvas size';

  @override
  String get timelineDurationFramesLabel => 'Frames';

  @override
  String get timelineDurationSecondsLabel => 'Seconds';

  @override
  String get timelineDurationShrinkConfirmTitle => 'Shorten anyway?';

  @override
  String get timelineDurationShrinkConfirmBody =>
      'Shortening the scene will remove frames outside the new range, including their drawings and layers. Remove them?';

  @override
  String get timelineCanvasSizeDragHint =>
      'Drag inside the frame to move it, or drag a corner to resize it (snaps near the original size)';

  @override
  String get timelineCanvasSizeAngleLabel => 'Angle';

  @override
  String get saveTreeSaveAsChildHint =>
      'This will be saved as a continuation of the selected save.';

  @override
  String get saveTreeSaveAsRootHint =>
      'This will be saved at the top of the tree, as a new starting point.';

  @override
  String get saveTreeCommentLabel => 'Memo';

  @override
  String get saveTreeCommentHint => 'e.g. Background done';

  @override
  String saveTreeSizeWarningSnackbar(String size) {
    return 'Your save tree is getting large (about $size). We recommend deleting saves you no longer need.';
  }

  @override
  String get saveTreeDeleteFailedSnackbar => 'Couldn’t delete the save data';

  @override
  String get saveTreeMemoNotSavedSnackbar =>
      'Couldn’t save the memo. Check your free storage';

  @override
  String saveTreeSaveFailedSnackbar(String error) {
    return 'Save failed. Check your free storage and try again ($error)';
  }

  @override
  String get saveTreeSlotWriteTooltip => 'Save to this slot';

  @override
  String get saveTreeSlotLoadTooltip => 'Load from this slot';

  @override
  String get saveTreeSlotDeleteTooltip => 'Delete this slot';

  @override
  String saveTreeSlotSaveDialogTitle(int n) {
    return 'Save to slot $n';
  }

  @override
  String saveTreeSlotOverwriteWarning(String date) {
    return 'This will overwrite the existing data ($date).';
  }

  @override
  String get saveTreeRestoreAction => 'Load';

  @override
  String get saveTreeTimelineActionChoiceBody =>
      'Choose whether to overwrite this save with the current content, or resume work from here.';

  @override
  String get saveTreeOverwriteAction => 'Overwrite';

  @override
  String get saveTreeOverwriteConfirmBody =>
      'This save will be replaced with the current project. What was saved before will be lost. Are you sure?';

  @override
  String get saveTreeProjectDetailResumeBody =>
      'Resume work from this save?\n\nYour current work will be replaced. To keep it, save it manually first.';

  @override
  String get saveTreeLoadFailedSnackbar => 'Failed to load the save data';

  @override
  String saveTreeRestoredSnackbar(String name) {
    return 'Save data loaded ($name)';
  }

  @override
  String saveTreeSlotLabel(int n) {
    return 'Slot $n';
  }

  @override
  String get saveTreeNoDataLabel => 'No save data';

  @override
  String get saveTreeEmptyTitle => 'No save data';

  @override
  String get saveTreeEmptyHint =>
      'Tap the “Save” button at the top to create the first node';

  @override
  String get saveTreeNodeDefaultTitle => 'Save';

  @override
  String saveTreeNodeDatedName(String date) {
    return 'Save from $date';
  }

  @override
  String get saveTreeChangeDataTitle => 'Change Save Data';

  @override
  String saveTreeChangeDataTitleWithProject(String name) {
    return 'Change Save Data ($name)';
  }

  @override
  String get saveTreeChangeExceedMessage =>
      'Your current save count exceeds\nthe new save limit.\n\nPlease choose which saves to keep.';

  @override
  String saveTreeKeepableCountLabel(int n) {
    return 'Saves you can keep: $n';
  }

  @override
  String saveTreeKeepLatestButton(int n) {
    return 'Keep the latest $n';
  }

  @override
  String get saveTreeSelectDataButton => 'Choose save data';

  @override
  String saveTreeSelectedCountLabel(int selected, int limit) {
    return 'Selected: $selected / $limit';
  }

  @override
  String get saveTreeBackButton => 'Back';

  @override
  String get saveTreeNextButton => 'Next';

  @override
  String get saveTreeDiscardDialogTitle => 'Unselected save data';

  @override
  String get saveTreeArchiveOptionTitle => 'Keep as archive (recommended)';

  @override
  String get saveTreeArchiveOptionSubtitle =>
      'Automatically restored if you switch back to tree-based saving.\nUses storage space.';

  @override
  String get saveTreeDeleteOptionTitle => 'Delete permanently';

  @override
  String saveTreeDeleteOptionSubtitle(int count) {
    return 'Permanently deletes the $count unselected item(s).\nFrees up storage space.\nNote: Deleted data cannot be recovered.';
  }

  @override
  String get saveTreeApplyChangeButton => 'Apply change';

  @override
  String get canvasEditMenuAutofillPresets => 'Autofill settings';

  @override
  String get canvasEditMenuAutofillPresetsSubtitle =>
      'Edit the color/screentone combinations for each part';

  @override
  String get canvasEditMenuBackgroundToggle => 'Switch background';

  @override
  String get canvasEditMenuBackgroundCurrentColor =>
      'Current: project background color (tap for transparent)';

  @override
  String get canvasEditMenuBackgroundCurrentTransparent =>
      'Current: transparent (tap for project background color)';

  @override
  String get canvasEditMenuOnionSkinSubtitle =>
      'Overlay faint previous/next frames';

  @override
  String get canvasEditMenuFilterSubtitle =>
      'Apply blur, tone curves, and more';

  @override
  String get canvasEditMenuFrameMultiSelect => 'Select multiple frames';

  @override
  String get canvasEditMenuFrameMultiSelectSubtitle =>
      'For bulk operations (e.g. applying a filter to many frames)';

  @override
  String get canvasEditMenuPressureCurve => 'Pressure Curve & Stabilization';

  @override
  String get canvasEditMenuPressureCurveSubtitle =>
      'Open pen input settings (shared with Settings)';

  @override
  String get canvasEditMenuMeshTransform => 'Free Transform / Mesh Warp';

  @override
  String get canvasEditMenuMeshTransformSubtitle =>
      'Transform the whole layer without selecting';

  @override
  String get meshTransformPanelTitle => 'Free Transform / Mesh Warp';

  @override
  String get meshTransformDensityLabel => 'Grid density';

  @override
  String get meshTransformRotateLabel => 'Rotate';

  @override
  String get meshTransformScaleLabel => 'Scale';

  @override
  String get meshTransformApplyButton => 'Apply';

  @override
  String get meshTransformDiscardConfirmTitle => 'Discard the transform?';

  @override
  String get meshTransformDiscardConfirmBody =>
      'The transform you’re editing will be discarded.';

  @override
  String get meshTransformDiscardConfirmAction => 'Discard';

  @override
  String get canvasLassoEnclosedLabel => 'Fill enclosed area';

  @override
  String get canvasInvertSelectionTooltip => 'Invert selection';

  @override
  String get canvasRulerFirstUseTip =>
      'Use the ruler to draw straight lines and clean shapes.';

  @override
  String get canvasRulerTooltip => 'Ruler';

  @override
  String get commonUndo => 'Undo';

  @override
  String get commonRedo => 'Redo';

  @override
  String get canvasSettingsMenuTooltip => 'Settings/Edit';

  @override
  String canvasFrameSelectedCount(int selected, int total) {
    return '$selected / $total frames selected';
  }

  @override
  String canvasFramesDeletedNotice(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted $count frames',
      one: 'Deleted 1 frame',
    );
    return '$_temp0';
  }

  @override
  String get canvasSelectAllButton => 'Select all';

  @override
  String get canvasDeselectAllButton => 'Deselect all';

  @override
  String get canvasSelectionFreeTransform => 'Free transform';

  @override
  String get canvasSelectionUnifiedTransform => 'Unified transform';

  @override
  String get canvasSelectionMeshTransform => 'Mesh warp';

  @override
  String get canvasSelectionRevertButton => 'Cancel';

  @override
  String get canvasSelectionRevertTooltip =>
      'Discard the transform and leave the select tool';

  @override
  String get canvasSelectionApplyButton => 'Apply';

  @override
  String get canvasSelectionApplyTooltip =>
      'Keep the transform and the selection, and leave the select tool';

  @override
  String get canvasSelectionSliderMoveX => 'Move X';

  @override
  String get canvasSelectionSliderMoveY => 'Move Y';

  @override
  String get canvasSelectionSliderScale => 'Scale';

  @override
  String get canvasSelectionSliderRotate => 'Rotate';

  @override
  String get canvasApplyFilterButton => 'Apply filter';

  @override
  String get canvasShapeOff => 'OFF (back to normal brush)';

  @override
  String get canvasShapeLine => 'Line';

  @override
  String get canvasShapeRect => 'Rectangle';

  @override
  String get canvasShapeCircle => 'Circle';

  @override
  String get canvasMissingMaterialsSnackbar => 'Some materials are missing';

  @override
  String get canvasResearchButton => 'Search again';

  @override
  String get canvasTextInputTitle => 'Enter Text';

  @override
  String get canvasTextEditTitle => 'Edit Text';

  @override
  String get canvasTextInputHint => 'Enter your text';

  @override
  String get canvasTextFontLabel => 'Font';

  @override
  String get canvasTextStandardFont => 'Standard font';

  @override
  String get textFontBundledNotoSerifJp => 'Noto Serif JP';

  @override
  String get textFontBundledHakkouMincho => 'Hakkou Mincho';

  @override
  String get textFontBundledKuramubon => 'Kuramubon';

  @override
  String get textFontBundledDelaGothicOne => 'Dela Gothic One';

  @override
  String get textFontPickerReady => 'Ready to use';

  @override
  String get textFontPickerDownloadable => 'Fonts to download';

  @override
  String get textFontPickerDownloadableNote =>
      'All of them are free to use, including commercially, under licenses such as the SIL Open Font License. Tap one to download it and use it.';

  @override
  String get fontScriptJapanese => 'Japanese';

  @override
  String get fontScriptKorean => 'Korean';

  @override
  String get fontScriptChinese => 'Chinese';

  @override
  String get canvasTextBold => 'Bold';

  @override
  String get canvasTextItalic => 'Italic';

  @override
  String get canvasTextVertical => 'Vertical';

  @override
  String get canvasTypesettingHelpTooltip => 'About typesetting & ruby text';

  @override
  String get canvasTextLineHeight => 'Line height';

  @override
  String get canvasTextLetterSpacing => 'Letter spacing';

  @override
  String get canvasTextAlign => 'Align';

  @override
  String get canvasTextOutline => 'Outline';

  @override
  String get canvasOutlineWidthLabel => 'Width';

  @override
  String get canvasHelpRotationTitle =>
      'Half-width alphanumeric rotation (vertical only)';

  @override
  String get canvasHelpRotationBody =>
      'Letters and symbols are automatically rotated 90° when displayed.';

  @override
  String get canvasHelpTatechuyokoTitle => 'Tate-chu-yoko (vertical only)';

  @override
  String get canvasHelpTatechuyokoBody =>
      'Two consecutive half-width digits automatically fit side by side within the height of one character (e.g. 12).';

  @override
  String get canvasHelpRubyTitle => 'Ruby text (furigana)';

  @override
  String canvasHelpRubyBody(String example) {
    return 'Typing something like “$example” shows small reading annotations above the base characters (in horizontal text) or to their right (in vertical text). It works in both directions, but text containing ruby text won’t auto-wrap in horizontal mode (manual line breaks only).';
  }

  @override
  String get canvasHelpRubyExample => '漢字|kanji';

  @override
  String get layerPanelTitle => 'Layers';

  @override
  String get layerPanelHelpTooltip => 'Help';

  @override
  String get layerPanelSearchHint => 'Search by layer name';

  @override
  String get layerPanelSelectAll => 'Select all';

  @override
  String get layerPanelDeselectAll => 'Deselect all';

  @override
  String get layerPanelNewLayerButton => 'Normal layer';

  @override
  String get layerPanelNewFolderButton => 'New folder';

  @override
  String get layerPanelImportImageButton => 'Import image';

  @override
  String get layerImportFit => 'Fit the whole image';

  @override
  String get layerImportFitDesc => 'The whole image fits on the canvas.';

  @override
  String get layerImportFill => 'Fill the canvas';

  @override
  String get layerImportFillDesc => 'Parts outside the canvas are cut off.';

  @override
  String get layerImportReplace => 'Replace the current layer';

  @override
  String get layerImportReplaceDesc =>
      'Puts the image on the current layer instead of a new one.';

  @override
  String get canvasImagePlacementTitle => 'Place image';

  @override
  String get canvasImagePlacementHint =>
      'Drag the image to move it, a corner to resize it, or the circle at the top right to rotate it. Tap “Cancel” to choose a different image.';

  @override
  String get canvasImagePlacementUnreadable =>
      'Couldn’t load the image. Please choose a different one.';

  @override
  String layerPanelDefaultLayerName(int n) {
    return 'Layer $n';
  }

  @override
  String layerPanelDefaultFolderName(int n) {
    return 'Folder$n';
  }

  @override
  String layerPanelDefaultLineartName(int n) {
    return 'Lineart$n';
  }

  @override
  String layerPanelDefaultAutofillName(int n) {
    return 'Autofill$n';
  }

  @override
  String layerPanelDefaultCommonName(int n) {
    return 'Common$n';
  }

  @override
  String layerPanelDefaultTextName(int n) {
    return 'Text $n';
  }

  @override
  String layerPanelAutofillLineartLayerName(String name) {
    return '$name (Lineart)';
  }

  @override
  String layerPanelAutofillFillLayerName(String name) {
    return '$name (Autofill)';
  }

  @override
  String get layerPanelClippingBadge => 'Clipping';

  @override
  String get layerPanelAddTooltip => 'Add other';

  @override
  String get layerPanelAutofillMarkTooltip =>
      'The lineart was updated. Tap to bring the autofill up to date.';

  @override
  String get layerPanelRangeAllFrames => 'All frames';

  @override
  String get layerPanelRangeCurrentScene => 'Current scene';

  @override
  String get layerPanelRangeSceneSpecified => 'Specific scene';

  @override
  String layerPanelRangeFrameSpan(int start, int end) {
    return '$start–$end';
  }

  @override
  String get layerPanelMenuFrameRangeChange => 'Change frame range';

  @override
  String get layerPanelMenuRangeChange => 'Change display range';

  @override
  String get layerPanelMenuPartAssign => 'Assign part';

  @override
  String get layerPanelMenuRunAutofill => 'Run autofill';

  @override
  String get layerPanelMenuOrphanFill => 'Fill with the latest color';

  @override
  String get layerPanelMenuOrphanFillSubtitle =>
      'No matching lineart layer was found, so only the color will be updated';

  @override
  String get layerPanelMenuReplaceMaterial => 'Replace material';

  @override
  String layerPanelDeleteConfirmTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get layerPanelDeleteConfirmBody =>
      'This material will be removed from every frame within its display range.';

  @override
  String layerCommonDeleteThisFrameOnly(int n) {
    return 'Remove from this frame (F$n) only';
  }

  @override
  String get layerCommonDeleteThisFrameOnlyDesc => 'The other frames keep it.';

  @override
  String layerCommonDuplicateThisFrameOnly(int n) {
    return 'Duplicate into this frame (F$n) only';
  }

  @override
  String get layerCommonDuplicateThisFrameOnlyDesc =>
      'Copies it into this frame only, as a normal layer.';

  @override
  String get layerPanelRangeDialogTitle => 'Display range';

  @override
  String get layerPanelRangeStartFrameLabel => 'Start frame';

  @override
  String get layerPanelRangeEndFrameLabel => 'End frame';

  @override
  String get rangeSliderStartSide => 'Start';

  @override
  String get rangeSliderEndSide => 'End';

  @override
  String get layerPanelRangeTilde => '–';

  @override
  String get layerPanelRangeUseCurrentButton => 'First to last frame';

  @override
  String layerPanelRangeNumberError(int count) {
    return 'Enter a start and end frame between 1 and $count.';
  }

  @override
  String get layerPanelRangeOrderError =>
      'The end frame must be at or after the start frame.';

  @override
  String get layerPanelRangeTargetSceneLabel => 'Target scene';

  @override
  String get layerPanelRangeFrameRangeLabel => 'Specific frame range';

  @override
  String get layerPanelMenuNormalLayer => 'Normal layer';

  @override
  String get layerPanelMenuCommonLayer => 'Common layer';

  @override
  String get layerPanelMenuLineartLayer => 'Autofill lineart layer';

  @override
  String get layerPanelMenuAutofillLayer => 'Autofill layer';

  @override
  String get layerPanelOpacityLabel => 'Opacity';

  @override
  String get layerPanelLockLabel => 'Lock';

  @override
  String get layerPanelOpacityLockLabel => 'Lock opacity';

  @override
  String get canvasLayerLockedNotice =>
      'This layer is locked, so you can’t edit it. Turn off “Lock” in the layer settings.';

  @override
  String get layerPanelBrightnessToAlphaOpacityLocked =>
      'This layer’s opacity is locked, so you can’t use “Transparency from Brightness”. Turn off “Lock opacity” in the layer settings.';

  @override
  String get layerPanelSelectionLayerName => 'Selection layer';

  @override
  String get layerPanelSelectionReset => 'Reset selection';

  @override
  String get layerPanelClearPixels => 'Clear drawing';

  @override
  String get layerPanelClearPixelsInSelection =>
      'Clears only inside the selection';

  @override
  String get canvasClearFrame => 'Clear this frame’s drawing';

  @override
  String get canvasClearFrameConfirmTitle => 'Clear this frame’s drawing?';

  @override
  String get canvasClearFrameConfirmBody =>
      'This clears everything drawn on this frame, including hidden layers. Locked layers, common layers, text and materials are kept. The whole frame is cleared even if there is a selection. You can undo this.';

  @override
  String get canvasClearFrameAction => 'Clear all';

  @override
  String get canvasClearFrameNothing =>
      'There is no drawing to clear. Locked layers, common layers, text and materials are not cleared.';

  @override
  String layerPanelClearConfirmTitle(String name) {
    return 'Clear the drawing on $name?';
  }

  @override
  String get layerPanelClearConfirmBody =>
      'This clears the whole drawing on this layer in this frame. You can undo this.';

  @override
  String get layerPanelClearConfirmBodyCommon =>
      'This clears the whole drawing on this common layer in every frame where it is shown. You can undo this.';

  @override
  String get layerPanelClearConfirmBodyMaterial =>
      'The material is removed from this frame only. It still shows in the frames before and after. You can undo this.';

  @override
  String get layerPanelClearConfirmBodyInSelection =>
      'This clears only the part of this layer’s drawing inside the selection. You can undo this.';

  @override
  String get layerPanelClearConfirmCommonNote =>
      'This is a common layer, so it is cleared in every frame where it is shown.';

  @override
  String get canvasSelectionLayerNotice =>
      'On the selection layer, the Pen, Eraser and Bucket draw the selection. For anything else, choose a drawing layer first.';

  @override
  String get layerPanelClearOpacityLocked =>
      'This layer’s opacity is locked, so you can’t clear its drawing. Turn off “Lock opacity” in the layer settings.';

  @override
  String get layerPreviewLoadFailed => 'Couldn’t show this layer’s picture';

  @override
  String canvasHistoryMovedToScene(String scene, int frame) {
    return 'Moved to frame $frame of “$scene”';
  }

  @override
  String get canvasMaterialLayerNotice =>
      'This layer is timeline material, so you can’t edit it on the canvas. Edit the material in the timeline, and draw on another layer.';

  @override
  String get canvasTextLayerNotice =>
      'This layer is text placed with the Text Tool, so you can’t edit it with the pen or other tools. Tap the text with the Text Tool to change it, and draw on another layer.';

  @override
  String brushPanelDeleteConfirmTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get brushPanelDeleteConfirmBody =>
      'A deleted brush can’t be restored.';

  @override
  String get brushPanelResetRememberedValues =>
      'Reset thickness and opacity to default';

  @override
  String numberInputRangeError(String min, String max) {
    return 'Enter a number from $min to $max';
  }

  @override
  String get layerPanelClippingDescription =>
      'Draw only within the opaque area of the layer below';

  @override
  String get layerPanelConvertToCommonLabel => 'Change to common layer';

  @override
  String get layerPanelConvertOption1Title => 'Make the current layer common';

  @override
  String get layerPanelConvertOption1Subtitle =>
      'Sets only this layer as a common layer';

  @override
  String get layerPanelConvertOption2Title =>
      'Merge the visible layers into a common layer';

  @override
  String get layerPanelConvertOption2Subtitle =>
      'Creates a common layer from the merged result of all currently visible layers';

  @override
  String get layerPanelCommonRangeTitle => 'Common layer range';

  @override
  String get layerPanelHelpDialogTitle => 'About layers';

  @override
  String get layerPanelHelpBlendModeBody =>
      'Changes how the layer is composited, such as Multiply, Screen, or Overlay. Tap a tile to see this frame in that mode in the preview above, then tap Apply to set it.';

  @override
  String get layerPanelHelpClippingBody =>
      'Draws only within the opaque pixel area of the layer below. Use this to control the drawing area.';

  @override
  String get layerPanelCommonLayerLabel => 'Common layer';

  @override
  String get layerPanelHelpCommonLayerBody =>
      'A layer whose content is shared across multiple frames. You can set which frame range it appears in.';

  @override
  String get layerPanelAutofillMethodTitle => 'Autofill method';

  @override
  String get layerPanelAutofillNoLineartSnackbar =>
      'No matching autofill lineart layer was found.';

  @override
  String get layerPanelAutofillNote1 =>
      'Note: On the first autofill, every method creates a new fill from the lineart.';

  @override
  String get layerPanelAutofillNote2 =>
      'Note: If no autofill layer exists yet, the area will be judged from scratch either way.';

  @override
  String get layerPanelAutofillSmartUpdateTitle => 'Update changed shape only';

  @override
  String get layerPanelAutofillSmartUpdateHint =>
      'Recommended for normal use. Applies lineart changes while preserving existing manual edits where possible';

  @override
  String get layerPanelAutofillSmartUpdateNote =>
      'Note: New areas are filled automatically, colors in overlapping existing areas are preserved, and areas removed from the lineart are cleared.';

  @override
  String get layerPanelAutofillRepaintTitle =>
      'Update shape from lineart and fill';

  @override
  String get layerPanelAutofillRepaintHint =>
      'Use when the fill should follow the current autofill lineart';

  @override
  String get layerPanelAutofillRepaintNote =>
      'Note: Re-detects the region from the autofill lineart. The current autofill shape will be replaced.';

  @override
  String get layerPanelAutofillColorUpdateTitle =>
      'Update color while keeping shape';

  @override
  String get layerPanelAutofillColorUpdateHint =>
      'Use when you want to keep a manually adjusted autofill shape';

  @override
  String get layerPanelAutofillColorUpdateNote =>
      'Note: Updates to the latest color inside the current opaque region. Manual shape adjustments are preserved.';

  @override
  String get layerPanelExecuteButton => 'Run';

  @override
  String get layerPanelAutofillPartMissingSnackbar =>
      'No part is assigned. Assign one from “Assign part”.';

  @override
  String get layerPanelAutofillPickPartTitle => 'Choose the part to fill';

  @override
  String get layerPanelAutofillPickPartEmptyHint =>
      'Make parts in Autofill Settings to choose one here.';

  @override
  String get layerPanelAutofillOpenPresets => 'Open Autofill Settings';

  @override
  String get layerPanelAutofillAddWithoutPart => 'Add without a part';

  @override
  String timelineAutofillPartlessLayers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count autofill layers have no part, so they weren’t filled. Choose one with “Assign part” in each layer’s menu.',
      one:
          '1 autofill layer has no part, so it wasn’t filled. Choose one with “Assign part” in the layer’s menu.',
    );
    return '$_temp0';
  }

  @override
  String get layerPanelAutofillPresetMissingSnackbar =>
      'No matching part was found in the autofill setting.';

  @override
  String get layerPanelOrphanFillSuccessSnackbar =>
      'No matching lineart layer was found, so it was filled with the latest color instead.';

  @override
  String get layerPanelOrphanFillFailSnackbar =>
      'Couldn’t process this: no part is assigned, or there’s no fill shape.';

  @override
  String get layerPanelAutofillUpdateHelpTitle => 'Autofill update mark';

  @override
  String get layerPanelAutofillUpdateHelpBody =>
      'The current autofill is out of date. Tap it to update.';

  @override
  String layerPanelReplaceMaterialSuccessSnackbar(String name) {
    return 'Material replaced: $name';
  }

  @override
  String get layerPanelReplaceMaterialFailedSnackbar =>
      'The material could not be replaced. Check the image file and try again.';

  @override
  String layerPanelImportImageSuccessSnackbar(String name) {
    return 'Image imported: $name';
  }

  @override
  String layerPanelCopySuffix(String name) {
    return '$name copy';
  }

  @override
  String get layerCopiedNotice => 'Layer copied. Swipe down to paste it';

  @override
  String get layerPastedNotice => 'Layer pasted';

  @override
  String get layerCopyFailedNotice => 'Couldn’t copy the layer';

  @override
  String get layerPasteEmptyNotice => 'No copied layer to paste';

  @override
  String get layerPanelTwoFingerSwipeHint =>
      'Swipe a layer up with two fingers to copy it, down to paste it';

  @override
  String get timelineFullscreenPreviewCloseTooltip =>
      'Close fullscreen preview';

  @override
  String get timelineDefaultProjectName => 'Project name';

  @override
  String get timelinePreviewPlaceholder => 'Preview';

  @override
  String get timelinePreviewFullscreenTip =>
      'Tap to show the preview fullscreen. Handy for checking the finished result.';

  @override
  String get timelineSplitTooltip => 'Split';

  @override
  String timelineSplitResultOne(String name, int before, int after) {
    return 'Splits “$name” in two between F$before and F$after.';
  }

  @override
  String timelineSplitResultMany(int count, int before, int after) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Splits each of the $count clips in two between F$before and F$after.',
      one: 'Splits $count clip in two between F$before and F$after.',
    );
    return '$_temp0';
  }

  @override
  String timelineSplitNoneAtPlayhead(int frame) {
    return 'No clip is at the playback position (F$frame). Move the playback position to where you want to split.';
  }

  @override
  String timelineSplitChosenAway(int frame) {
    return 'The clips you chose are not at the playback position (F$frame). Move the playback position or choose other clips.';
  }

  @override
  String get timelineSplitHintAll =>
      'Tap clips to choose them and split only those.';

  @override
  String get timelineSplitHintChosen =>
      'Only the clips you tapped are split. Tap a clip again to deselect it.';

  @override
  String get timelineSplitApply => 'Split';

  @override
  String get timelineSplitClearChoice => 'Clear selection';

  @override
  String get timelineClipMoveTip =>
      'Long-press a clip and drag it sideways or up and down to move it. Up and down moves it to another row. Tap it to open its settings.';

  @override
  String get timelineVideoFrameUnavailable =>
      'The video’s picture cannot be shown';

  @override
  String get timelineFadeToColor => 'Fade out';

  @override
  String get timelineFadeFromColor => 'Fade in';

  @override
  String get timelineEffectTrackFadeIn => 'Fade in';

  @override
  String get timelineEffectTrackFadeOut => 'Fade out';

  @override
  String get previewShowCameraView => 'Show the camera view';

  @override
  String get previewShowWholeCanvas => 'Show the whole canvas';

  @override
  String get timelinePreviewFullscreenTooltip => 'Show preview fullscreen';

  @override
  String get timelineAddVideoTooltip => '+ Video';

  @override
  String get timelineAddAudioTooltip => '+ Audio';

  @override
  String get timelineEffectFilterLabel => 'Effect filters';

  @override
  String get timelineAddCameraKfTooltip => 'Add camera keyframe';

  @override
  String get timelineAddWatermarkTooltip => '+ Watermark';

  @override
  String get timelineStackScopeRange => 'Frame range';

  @override
  String get timelineStackTargetLabel => 'Use this order for';

  @override
  String get timelineStackTargetScenes => 'Choose scenes';

  @override
  String get timelineStackTargetAllFrames => 'All frames';

  @override
  String get timelineStackScenesHint =>
      'Every frame of the chosen scenes uses the same order. Reordering here sets it in all the chosen scenes.';

  @override
  String get timelineStackAllFramesHint =>
      'Every frame of every scene uses the same order. Reordering here sets it in all scenes.';

  @override
  String get timelineStackRangesTakePriority =>
      'Frames in a frame range keep that range’s order.';

  @override
  String timelineStackRangeLabel(int start, int end) {
    return 'F$start–F$end';
  }

  @override
  String timelineStackRangeAdd(int n) {
    return 'Add a range at F$n';
  }

  @override
  String get timelineStackRangeHint =>
      'Only the frames in a range use the order set here; outside the ranges, the whole scene’s order is used.';

  @override
  String get timelineStackRangeEmpty =>
      'No ranges yet. Use the button above to make one at the current frame.';

  @override
  String timelineStackRangeOrderHint(String range) {
    return 'Stacking order for $range (higher is in front). Drag a handle or use the arrows to reorder.';
  }

  @override
  String get timelineStackRangeDelete => 'Delete this range';

  @override
  String get timelineAddMaterialTooltip => 'Add material';

  @override
  String get timelineAddSceneTooltip => 'Add scene';

  @override
  String sceneDefaultName(int number) {
    return 'Scene $number';
  }

  @override
  String get timelineMaterialRowLabel => 'Row';

  @override
  String get timelineMaterialNewRow => 'New row';

  @override
  String get timelineAddTextTooltip => '+ Text';

  @override
  String get timelineAddImageTooltip => '+ Image';

  @override
  String get timelineStackOrderTitle => 'Stacking order';

  @override
  String get timelineMaterialText => 'Text';

  @override
  String get timelineAddTextDialogTitle => 'Add text';

  @override
  String get timelineEditSectionText => 'Text';

  @override
  String get timelineEditSectionTransform => 'Position';

  @override
  String get timelineEditSectionMask => 'Mask';

  @override
  String get timelineEditSectionCrop => 'Crop';

  @override
  String get timelineCropHint =>
      'Trims what shows from the edges of the material. You can also drag the corners and edges of the frame on the preview. The original image or video is not changed.';

  @override
  String get timelineCropLeft => 'Cut from left';

  @override
  String get timelineCropRight => 'Cut from right';

  @override
  String get timelineCropTop => 'Cut from top';

  @override
  String get timelineCropBottom => 'Cut from bottom';

  @override
  String get timelineCropReset => 'Reset crop';

  @override
  String get timelineEditSectionRegion => 'Selection';

  @override
  String get timelineRegionHint =>
      'Drag on the preview to outline a part, then choose Move/transform, Duplicate or Delete. A video gets the same edit on every frame. The original image or video is not changed.';

  @override
  String get timelineRegionShapeFreehand => 'Freehand';

  @override
  String get timelineRegionNoSelection => 'No part is selected yet.';

  @override
  String get timelineRegionMove => 'Move/transform';

  @override
  String get timelineRegionSelectAll => 'Select all';

  @override
  String get timelineRegionClearSelection => 'Clear selection';

  @override
  String timelineRegionLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Up to $count selection edits can be added.',
      one: 'Up to $count selection edit can be added.',
    );
    return '$_temp0';
  }

  @override
  String get timelineRegionAdjustHint =>
      'Drag on the preview to move it, a corner dot to resize, a side dot to stretch and the top dot to rotate. Two fingers work too.';

  @override
  String get timelineRegionScaleX => 'Width scale';

  @override
  String get timelineRegionScaleY => 'Height scale';

  @override
  String get timelineRegionFlipHorizontal => 'Flip horizontally';

  @override
  String get timelineRegionFlipVertical => 'Flip vertically';

  @override
  String get timelineRegionResetTransform => 'Reset position';

  @override
  String get timelineRegionDone => 'Done';

  @override
  String timelineRegionEditsTitle(int count) {
    return 'Selection edits ($count)';
  }

  @override
  String timelineRegionEditNumbered(int number, String action) {
    return '$number. $action';
  }

  @override
  String get timelineRegionEditRemove => 'Remove this edit';

  @override
  String get timelineRegionRemoveAll => 'Remove all selection edits';

  @override
  String get timelineEditSectionDuration => 'Duration';

  @override
  String get timelineDurationRangeTitle => 'Time range';

  @override
  String get timelineDurationRangeHint =>
      'The first and last frames the clip covers on the timeline. You can also drag the clip’s edges on the timeline.';

  @override
  String get timelineDurationStartLabel => 'Start frame';

  @override
  String get timelineDurationEndLabel => 'End frame';

  @override
  String timelineDurationLength(int frames, String seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      frames,
      locale: localeName,
      other: 'Length: $frames frames ($seconds s)',
      one: 'Length: $frames frame ($seconds s)',
    );
    return '$_temp0';
  }

  @override
  String timelineDurationInvalid(int max) {
    return 'Enter a whole number from 1 to $max. The start cannot come after the end.';
  }

  @override
  String get timelineDurationOverlap =>
      'Not changed: with this range the clip would overlap another clip in the same row.';

  @override
  String get timelineDurationBeforeSource =>
      'Not changed: the clip cannot start before the beginning of its sound.';

  @override
  String get timelineTransformRotationX => 'X-axis rotation';

  @override
  String get timelineTransformRotationY => 'Y-axis rotation';

  @override
  String get timelineTransformRotationZ => 'Z-axis rotation';

  @override
  String get timelineTransformReset => 'Reset position';

  @override
  String timelineKeyframeAddHere(int n) {
    return 'Add keyframe at F$n';
  }

  @override
  String timelineKeyframeRemoveHere(int n) {
    return 'Remove keyframe at F$n';
  }

  @override
  String get timelineKeyframeWholeHint =>
      'The same position is used throughout. To animate it, go to another frame and add a keyframe.';

  @override
  String timelineKeyframeAnimHint(int count, int n) {
    return '$count keyframes: changes are recorded at F$n, and the frames in between are filled in automatically.';
  }

  @override
  String get timelineGizmoHint =>
      'Drag on the preview to move it, a corner dot to resize and the top dot to rotate. Two fingers work too.';

  @override
  String timelineMaterialOutOfRange(int start, int end) {
    return 'Not shown at this frame (shown from F$start to F$end)';
  }

  @override
  String get timelineMaskNone => 'None';

  @override
  String get timelineMaskRectangle => 'Rectangle';

  @override
  String get timelineMaskEllipse => 'Ellipse';

  @override
  String get timelineMaskCenterX => 'Center X';

  @override
  String get timelineMaskCenterY => 'Center Y';

  @override
  String get timelineMaskWidth => 'Width';

  @override
  String get timelineMaskHeight => 'Height';

  @override
  String get timelineMaskFeather => 'Feather';

  @override
  String get timelineMaskInvert => 'Invert (hide the inside)';

  @override
  String get timelineMaskHint =>
      'Shows only what is inside the mask. Invert it to hide the inside instead.';

  @override
  String get timelineStackOrderHint =>
      'Items higher in the list appear in front. Drag a handle or use the arrows to reorder.';

  @override
  String get timelineStackScopeScene => 'The whole current scene';

  @override
  String get timelineStackFrameUnit => 'Frame (drawing)';

  @override
  String get timelineStackResetScene => 'Back to the default order';

  @override
  String get timelineStackFrameMaskTitle => 'Frame (drawing) mask';

  @override
  String get timelineStackFrameMaskHint =>
      'Crops only the drawing; text, images and video are not affected. The drawing is not hidden while you draw on the canvas.';

  @override
  String get timelineStackMoveUp => 'Bring forward';

  @override
  String get timelineStackMoveDown => 'Send backward';

  @override
  String timelineStackSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String get timelineStackBringToFront => 'Bring to front';

  @override
  String get timelineStackSendToBack => 'Send to back';

  @override
  String get timelineStackDeselectAll => 'Deselect all';

  @override
  String get timelineStackSelectAll => 'Select all';

  @override
  String get timelineStackMultiSelectHint =>
      'Long-press an item to select several. The selected items move together with the arrows, by dragging or with the buttons below.';

  @override
  String get timelineWatermarkNotRegisteredTitle => 'No watermark registered';

  @override
  String get timelineWatermarkNotRegisteredBody =>
      'Register an image or text watermark in advance from “Watermark” in Settings.';

  @override
  String get timelineOpenSettingsButton => 'Open settings';

  @override
  String get timelineWatermarkSelectTitle => 'Select a watermark';

  @override
  String timelineWatermarkAddedSnackbar(String name) {
    return 'Watermark added (shown on every frame): $name';
  }

  @override
  String get timelineWatermarkEditTitle => 'Edit watermark';

  @override
  String get timelineWatermarkAngleLabel => 'Angle';

  @override
  String get timelineWatermarkSizeLabel => 'Size';

  @override
  String get timelineWatermarkOpacityLabel => 'Opacity';

  @override
  String get timelineWatermarkLoopLabel => 'Always show (loop)';

  @override
  String get timelineWatermarkLoopSubtitle =>
      'When off, shown only on the current scene';

  @override
  String get timelineConfirmButton => 'Confirm';

  @override
  String get timelineClipSelectDoneButton => 'Done';

  @override
  String get timelineClipOverlapDialogTitle => 'Overlaps an existing clip';

  @override
  String get timelineClipOverlapDialogBody =>
      'The paste target overlaps an existing clip. How would you like to place it?';

  @override
  String get timelineClipPasteTooLong =>
      'These clips do not fit within the target scene. Lengthen the scene before pasting them.';

  @override
  String get timelineClipOverlapPlaceBefore => 'Place before';

  @override
  String get timelineClipOverlapPlaceAfter => 'Place after';

  @override
  String get timelineClipOverlapPlaceNewRow => 'Overlap it (add a new row)';

  @override
  String get timelineSceneRenameTitle => 'Rename scene';

  @override
  String get timelineSceneDeleteMenuItem => 'Delete scene';

  @override
  String get timelineDurationLimitTitle => 'Length limit reached';

  @override
  String get timelineDurationLimitBodyFree =>
      'The free plan lets you extend a project up to 90 seconds. The extended duration benefit raises the limit to two hours.';

  @override
  String get timelineDurationLimitBodyPremium =>
      'The extended duration benefit lets you extend a project up to two hours.';

  @override
  String timelineSceneDeleteConfirmTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get timelineSceneDeleteConfirmBody =>
      'All data in the scene will be deleted, including every frame, common layers, text, video and image materials, and watermarks.';

  @override
  String timelineSceneMultiDeleteConfirmTitle(int count) {
    return 'Delete the $count selected scenes?';
  }

  @override
  String get timelineAutofillUpdateHelpBody =>
      'This scene/frame contains an autofill layer that isn’t up to date. Tap the layer in the layer panel to update it.';

  @override
  String get timelineFrameTrackLabel => 'Frame';

  @override
  String get timelineFrameClipboardStale =>
      'A copied frame has been deleted, so the copy can’t be pasted.';

  @override
  String get timelineCopiedSnackbar =>
      'Copied. Use the paste button to paste it.';

  @override
  String get timelineCutSnackbar => 'Cut. Use the paste button to paste it.';

  @override
  String get timelineSceneClipboardGone =>
      'A copied scene has been deleted, so the copy can’t be pasted.';

  @override
  String get timelineTrackRowRenameTitle => 'Rename row';

  @override
  String get timelineTrackRowReorderTooltip =>
      'Drag to swap this row up or down';

  @override
  String get timelineClipRowOverlapRefused =>
      'The row was not changed: the clip would overlap another clip in that row.';

  @override
  String get timelineCameraTrackLabel => 'Camera';

  @override
  String timelineTrackRowName(String kind, int number) {
    return '$kind $number';
  }

  @override
  String get timelineEndCardDefaultLogoLabel => 'NIARIM logo';

  @override
  String get timelineEndCardHiddenLabel => 'Hidden';

  @override
  String get timelineEndCardTrackLabel => 'End Mark Track';

  @override
  String get timelineMarkerTrackLabel => 'Timestamps';

  @override
  String timelineMarkerAddDialogTitle(int n) {
    return 'Add timestamp at F$n';
  }

  @override
  String timelineMarkerEditDialogTitle(int n) {
    return 'Timestamp: F$n';
  }

  @override
  String get timelineMarkerCommentHint => 'Comment (e.g. mouth flap “ah” here)';

  @override
  String timelineAddClipDialogTitle(String trackName) {
    return 'Add $trackName clip';
  }

  @override
  String get timelineAddMaterialFailedSnackbar =>
      'The material could not be added. Check the file and try again.';

  @override
  String get timelineClipLabelFieldLabel => 'Label';

  @override
  String get timelineClipStartLabel => 'Start:';

  @override
  String get timelineClipLengthLabel => 'Length:';

  @override
  String get timelineAutofillNote2 =>
      'Note: If no autofill layer exists yet, the area will be judged from scratch either way.';

  @override
  String get timelineAutofillTargetLabel => 'Target';

  @override
  String get timelineAutofillScopeCurrentFrame => 'Current frame only';

  @override
  String get timelineAutofillScopeCurrentScene =>
      'Current scene (all frames in this scene)';

  @override
  String get timelineAutofillScopeAllScenes => 'All frames (entire project)';

  @override
  String get timelineAutofillScopeFrameRange => 'Frame range (current scene)';

  @override
  String timelineAutofillRangeHint(int count) {
    return 'Frame numbers are the ones shown on the timeline (1 to $count). The range you last chose is remembered for each project.';
  }

  @override
  String get timelineAutofillProgressTitle => 'Running autofill';

  @override
  String timelineAutofillProgressSubtitle(int count) {
    return '$count frames';
  }

  @override
  String timelineAutofillCompleteSnackbar(int count) {
    return 'Autofill complete ($count processed)';
  }

  @override
  String get smartAutofillMethodTraditionalTitle => 'Classic autofill';

  @override
  String get smartAutofillMethodTraditionalHint =>
      'Fills the areas outlined on each part’s line-art layer';

  @override
  String get smartAutofillMethodTitle => 'Fill all parts at once';

  @override
  String get smartAutofillMethodHint =>
      'Colors hair, skin, clothes and more from line art drawn as usual. No need to split and close each part’s outline';

  @override
  String get smartAutofillDialogTitle => 'Fill all parts at once';

  @override
  String get smartAutofillDialogNote =>
      'Pick a part and trace a short stroke inside it. All the line art together forms the boundaries, and areas split by bundle or fold lines still count as the same part. Use “Invisible boundary” only where no boundary line is drawn (it never appears in the finished picture).';

  @override
  String get smartAutofillPresetLabel => 'Autofill setting';

  @override
  String get smartAutofillBackground => 'Background';

  @override
  String get smartAutofillDivider => 'Invisible boundary';

  @override
  String get smartAutofillEraser => 'Erase';

  @override
  String get smartAutofillUndoStroke => 'Undo stroke';

  @override
  String get smartAutofillClearStrokes => 'Clear all';

  @override
  String get smartAutofillReferenceLayers => 'Layers used as boundaries';

  @override
  String get smartAutofillReferenceNote =>
      'All autofill line-art layers, including hidden ones, are combined into the boundaries. Visible normal layers are used only when there is no autofill line art.';

  @override
  String get smartAutofillReviewLegend =>
      'Hatched areas are uncertain — please check them';

  @override
  String get smartAutofillNeedSeed =>
      'Trace inside at least one part you want filled';

  @override
  String get smartAutofillRunButton => 'Fill with these marks';

  @override
  String get smartAutofillProgressTitle => 'Filling all parts';

  @override
  String smartAutofillCompleteSnackbar(int count) {
    return 'Fill all parts finished ($count frames)';
  }

  @override
  String smartAutofillReviewSnackbar(int count) {
    return '$count frames need checking. Add marks and run again from one of those frames to fix them';
  }

  @override
  String smartAutofillSkippedSnackbar(int count) {
    return '$count frames in scenes without a marked frame could not be filled';
  }

  @override
  String get timelineEffectTypeFade => 'Fade';

  @override
  String get timelineEffectTypeGaussianBlur => 'Gaussian blur';

  @override
  String get timelineEffectTypeLensBlur => 'Lens blur';

  @override
  String get timelineEffectTypeMosaic => 'Mosaic';

  @override
  String get timelineEffectTypeChromaticAberration => 'Chromatic aberration';

  @override
  String get timelineEffectTypeNoise => 'Noise';

  @override
  String get timelineEffectTypeSepia => 'Sepia';

  @override
  String get timelineEffectTypeAnimeStyle => 'Anime Style';

  @override
  String get timelineEffectTypeRetroAnime => 'Retro Anime';

  @override
  String get timelineEffectTypeCrt => 'CRT';

  @override
  String get timelineEffectTypeAnimatedNoise => 'Animated Noise';

  @override
  String get timelineEffectTypeRain => 'Rain';

  @override
  String get timelineEffectFilterEmptyState =>
      'No filters yet\nTap + Add to add one';

  @override
  String get timelineRangeStartLabel => 'Start';

  @override
  String get timelineRangeEndLabel => 'End';

  @override
  String get timelineEffectSizeLabel => 'Size';

  @override
  String get timelineEffectStrengthLabel => 'Strength';

  @override
  String get timelineEffectFadeLengthLabel => 'Fade length';

  @override
  String get timelineEffectAmountLabel => 'Amount';

  @override
  String get timelineEffectGrainSizeLabel => 'Grain size';

  @override
  String get timelineEffectRainIntensityLabel => 'Intensity';

  @override
  String get timelineEffectRainSpeedLabel => 'Speed';

  @override
  String get timelineEffectRainSizeLabel => 'Drop size';

  @override
  String get timelineEffectWindAngleLabel => 'Wind angle';

  @override
  String get timelineEffectTypeFog => 'Fog';

  @override
  String get timelineEffectTypeSnow => 'Snow & petals';

  @override
  String get timelineEffectTypeSparkle => 'Sparkles';

  @override
  String get timelineEffectTypeHeatHaze => 'Heat haze';

  @override
  String get timelineEffectNoiseKindFilmGrain => 'Film grain';

  @override
  String get timelineEffectNoiseKindStatic => 'TV static';

  @override
  String get timelineEffectNoiseKindColor => 'Color noise';

  @override
  String get timelineEffectNoiseKindOldFilm => 'Old film';

  @override
  String get timelineEffectNoiseKindGlitch => 'Glitch';

  @override
  String get timelineEffectNoiseHintFilmGrain =>
      'Fine film-like grain that changes every frame.';

  @override
  String get timelineEffectNoiseHintStatic =>
      'Black-and-white static, like a TV with no signal, lies over the picture while a bright band slowly rolls down.';

  @override
  String get timelineEffectNoiseHintColor =>
      'Red, green and blue grains that change every frame.';

  @override
  String get timelineEffectNoiseHintOldFilm =>
      'Dust, hairs and vertical scratches appear as on old film, and the brightness flickers slightly.';

  @override
  String get timelineEffectNoiseHintGlitch =>
      'Horizontal bands of the picture slide sideways and the colors split, as if the signal broke up. Some frames stay calm.';

  @override
  String get timelineEffectFogDensityLabel => 'Density';

  @override
  String get timelineEffectFogSizeLabel => 'Fog size';

  @override
  String get timelineEffectFlowDirectionLabel => 'Flow direction';

  @override
  String get timelineEffectFogGroundLabel => 'Settle low';

  @override
  String get timelineEffectFogHint =>
      'Fog drifts slowly over the picture, changing shape as it goes. Raise “Settle low” to gather the fog near the bottom of the frame.';

  @override
  String get timelineEffectFallingSnow => 'Snow';

  @override
  String get timelineEffectFallingPetals => 'Petals';

  @override
  String get timelineEffectFallingConfetti => 'Confetti';

  @override
  String get timelineEffectFallingAmountLabel => 'Amount';

  @override
  String get timelineEffectSnowHint =>
      'Snow, petals or confetti fall with depth: nearer pieces are larger and fall faster. Confetti picks its own colors.';

  @override
  String get timelineEffectTwinkleLabel => 'Twinkle';

  @override
  String get timelineEffectSparkleHint =>
      'Points of light float slowly upward and twinkle. Use them for fireflies, magic, or dust drifting in the light.';

  @override
  String get timelineEffectHazeFinenessLabel => 'Ripple fineness';

  @override
  String get timelineEffectHazeRangeLabel => 'Height from bottom';

  @override
  String get timelineEffectHeatHazeHint =>
      'The picture wavers as if seen through hot air. Lower “Height from bottom” to make only the lower part of the frame waver. It also works for shimmering under water.';

  @override
  String get timelineEffectTypeCustomScatter => 'Custom scatter';

  @override
  String get timelineEffectScatterHint =>
      'Pick any picture and scatter it with a motion of your choosing. Until you pick one, stars are scattered. Set density to 1 for a single copy.';

  @override
  String get timelineEffectScatterDensity => 'Density (count)';

  @override
  String get timelineEffectScatterRandomness => 'Motion randomness';

  @override
  String get timelineEffectScatterTwinkle => 'Twinkle';

  @override
  String get timelineEffectScatterTwinkleSpeed => 'Twinkle speed';

  @override
  String get timelineEffectScatterSway => 'Sway';

  @override
  String get timelineEffectScatterSizeVariation => 'Size variation';

  @override
  String get timelineEffectScatterRotation => 'Rotation';

  @override
  String get timelineEffectScatterRotationSpeed => 'Spin speed';

  @override
  String get timelineEffectScatterOpacity => 'Opacity';

  @override
  String get timelineEffectScatterAreaWidth => 'Spawn area width';

  @override
  String get timelineEffectScatterAreaHeight => 'Spawn area height';

  @override
  String get timelineEffectScatterAreaCenterX => 'Spawn centre (across)';

  @override
  String get timelineEffectScatterAreaCenterY => 'Spawn centre (down)';

  @override
  String get timelineEffectScatterLifetime => 'Lifetime (frames, 0 = endless)';

  @override
  String get timelineEffectScatterGravity => 'Gravity';

  @override
  String get timelineEffectScatterWind => 'Wind';

  @override
  String get timelineEffectScatterHueShift => 'Colour change';

  @override
  String get timelineEffectScatterColorVariation => 'Colour variation';

  @override
  String get timelineEffectScatterFlip => 'Mix mirrored copies';

  @override
  String get timelineEffectScatterBlendAdd => 'Blend like light';

  @override
  String get timelineEffectScatterChooseImage => 'Choose a picture';

  @override
  String get timelineEffectScatterClearImage => 'Back to stars';

  @override
  String get timelineEffectScatterReshuffle => 'Reshuffle';

  @override
  String get timelineEffectScatterImportCard => 'Load a share card';

  @override
  String get timelineEffectScatterNoPreset => 'No saved settings yet';

  @override
  String get timelineEffectScatterMove => 'Move';

  @override
  String get timelineEffectScatterSavePromptTitle =>
      'Save this custom scatter?';

  @override
  String get timelineEffectScatterSavePromptHint =>
      'Give it a name and it joins the effect filter list, ready to pick next time.';

  @override
  String get timelineEffectScatterSaveAndApply => 'Save and apply';

  @override
  String get timelineColorLabel => 'Color';

  @override
  String get timelineColorBlack => 'Black';

  @override
  String get timelineColorWhite => 'White';

  @override
  String get timelineColorCustom => 'Custom';

  @override
  String get timelineFadeColorDialogTitle => 'Fade color';

  @override
  String get timelineAddFilterDialogTitle => 'Add filter';

  @override
  String get timelineClipVolumeLabel => 'Volume';

  @override
  String get timelineClipFadeInLabel => 'Fade in';

  @override
  String get timelineClipFadeOutLabel => 'Fade out';

  @override
  String get timelineClipUseStartLabel => 'Trim start F';

  @override
  String get timelineClipUseEndLabel => 'Trim end F';

  @override
  String get timelineClipSpeedLabel => 'Speed';

  @override
  String get timelineClipSpeedInvalid => 'Enter a number from 0.01 to 100';

  @override
  String get timelineClipSpeedOverlap =>
      'Not changed: at this speed the clip would overlap another clip in the same row.';

  @override
  String get timelineClipSpeedPastSceneEnd =>
      'Not changed: at this speed the clip would run past the end of the scene. Lengthen the scene first.';

  @override
  String get timelineClipSpeedKeyframeClash =>
      'This speed is not possible: two keyframes would land on the same frame.';

  @override
  String timelineClipSpeedEndPreview(int before, int after) {
    return 'End frame: F$before → F$after';
  }

  @override
  String get timelineClipSpeedSoundNote =>
      'Sound gets hard to follow at high speeds (the preview and the export sound the same). You can mute it if you do not need it.';

  @override
  String get timelineClipSpeedMute => 'Mute the sound';

  @override
  String get timelinePlaybackSkipNotice =>
      'Playback can’t keep up, so some frames are skipped (the export has every frame).';

  @override
  String timelinePreviewOutputFps(int output, int work) {
    return 'Playing at the export’s $output fps (the work is $work fps)';
  }

  @override
  String timelinePreviewWorkFps(int fps) {
    return 'Back to the work’s $fps fps';
  }

  @override
  String get timelineCameraFrameAlreadyHasKeyframe =>
      'This frame already has a camera keyframe.';

  @override
  String timelineCameraKfTitle(int n) {
    return 'Camera KF: F$n';
  }

  @override
  String get timelineCameraMoveXLabel => 'X move';

  @override
  String get timelineCameraMoveYLabel => 'Y move';

  @override
  String get timelineCameraZoomLabel => 'Zoom';

  @override
  String get timelineCameraRotationLabel => 'Rotation';

  @override
  String get layerPanelKeyframeLabel => 'Animation (keyframes)';

  @override
  String layerKeyframeSheetTitle(String name) {
    return 'Keyframes for $name';
  }

  @override
  String get layerKeyframeSheetDesc =>
      'Set this layer’s position, scale, and rotation per frame; the keyframes are interpolated automatically. The layer’s artwork itself doesn’t change.';

  @override
  String layerKeyframeAddAtCurrentFrame(int n) {
    return 'Add at current frame (F$n)';
  }

  @override
  String layerKeyframeOverwriteConfirmBody(int n) {
    return 'F$n already has a keyframe. Overwriting replaces its position, scale, rotation and easing with the new values.';
  }

  @override
  String get layerKeyframeOverwriteAction => 'Overwrite';

  @override
  String layerKeyframeDeleteConfirmBody(int n) {
    return 'Delete the keyframe at F$n? You can restore it with Undo below.';
  }

  @override
  String layerKeyframeDeletedNotice(int n) {
    return 'Deleted the keyframe at F$n';
  }

  @override
  String get layerKeyframeEmpty =>
      'No keyframes yet. Add one with the button above.';

  @override
  String get layerKeyframeScaleShort => 'Scale';

  @override
  String get layerKeyframeRotationShort => 'Rot';

  @override
  String layerKeyframeEditTitle(int n) {
    return 'Keyframe: F$n';
  }

  @override
  String get layerKeyframeFrameLabel => 'Frame';

  @override
  String get layerKeyframeScaleLabel => 'Scale';

  @override
  String get layerKeyframeRotationLabel => 'Rotation';

  @override
  String get layerKeyframeOpacityLabel => 'Opacity';

  @override
  String get layerKeyframeScaleXLabel => 'Scale X';

  @override
  String get layerKeyframeScaleYLabel => 'Scale Y';

  @override
  String get layerKeyframeAnchorXLabel => 'Anchor X';

  @override
  String get layerKeyframeAnchorYLabel => 'Anchor Y';

  @override
  String get layerKeyframePositionXLabel => 'Position X';

  @override
  String get layerKeyframePositionYLabel => 'Position Y';

  @override
  String get layerKeyframeRotationXLabel => 'Rotation X';

  @override
  String get layerKeyframeRotationYLabel => 'Rotation Y';

  @override
  String get layerKeyframeSkewXLabel => 'Skew X';

  @override
  String get layerKeyframeSkewYLabel => 'Skew Y';

  @override
  String layerTransformWholeHint(String menu) {
    return 'The same size and angle are used for the whole layer. To animate it, use “$menu” in timeline mode.';
  }

  @override
  String get layerKeyframeEasingLabel => 'Transition to next keyframe';

  @override
  String get layerKeyframeEasingLinear => 'Linear';

  @override
  String get layerKeyframeEasingEaseIn => 'Ease in (starts slow)';

  @override
  String get layerKeyframeEasingEaseOut => 'Ease out (ends slow)';

  @override
  String get layerKeyframeEasingEaseInOut => 'Ease in and out';

  @override
  String get layerKeyframeEasingBounceOut => 'Bounce';

  @override
  String get layerKeyframeEasingHold => 'Hold';

  @override
  String get layerKeyframeEasingEaseOutBack => 'Overshoot out';

  @override
  String get layerKeyframeEasingEaseInBack => 'Pull back in';

  @override
  String get keyframeGraphEditor => 'Graph';

  @override
  String get keyframeMotionPath => 'Motion path';

  @override
  String get keyframeCopyKeys => 'Copy';

  @override
  String get keyframePasteKeys => 'Paste';

  @override
  String get keyframeReverseKeys => 'Reverse';

  @override
  String get keyframeLoopKeys => 'Loop';

  @override
  String get keyframePingPong => 'Ping-pong';

  @override
  String get keyframeValueGraph => 'Value';

  @override
  String get keyframeSpeedGraph => 'Speed';

  @override
  String get keyframeGraphHint =>
      'Drag points for values, handles for the curve';

  @override
  String get layerPanelMenuNullLayer => 'Null layer (control only)';

  @override
  String layerPanelDefaultNullName(int n) {
    return 'Null $n';
  }

  @override
  String get keyframePropertiesLabel => 'What this key moves';

  @override
  String get keyframePropertyPosition => 'Position';

  @override
  String get keyframePropertyAnchor => 'Center';

  @override
  String get keyframePropertySkew => 'Skew';

  @override
  String get filterKeyframeLabel => 'Value keyframes';

  @override
  String filterKeyframeAddAtFrame(int n) {
    return 'Record values at current frame (F$n)';
  }

  @override
  String get filterKeyframeHint =>
      'Values between records are connected automatically. Changing a slider on a recorded frame updates that record.';

  @override
  String get keyframePathHint => 'Drag points to move them';

  @override
  String get layerParentLabel => 'Parent layer';

  @override
  String get layerParentNone => 'None';

  @override
  String get boneSheetTitle => 'Bones';

  @override
  String get boneAddJoint => 'Add joint';

  @override
  String get boneDeleteJoint => 'Delete joint';

  @override
  String get boneAssignLayer => 'Layer to move';

  @override
  String get boneNoLayer => 'None (control)';

  @override
  String get bonePoseKey => 'Pose key at this frame';

  @override
  String get boneAngleLabel => 'Joint angle';

  @override
  String get boneIkLabel => 'IK (drag the tip)';

  @override
  String get boneMeshLabel => 'Mesh deform';

  @override
  String get boneStiffnessLabel => 'Stiffness';

  @override
  String get boneHint =>
      'Drag joints to place them. New joints become children of the selected one';

  @override
  String get boneLengthLabel => 'Length';

  @override
  String get layerPanelGroupTooltip => 'Group';

  @override
  String get layerPanelShowSelectedTooltip => 'Show all selected layers';

  @override
  String get layerPanelHideSelectedTooltip => 'Hide all selected layers';

  @override
  String get layerPanelGroupDefaultName => 'New Group';

  @override
  String layerPanelGroupMembershipLabel(String name) {
    return 'Group: $name';
  }

  @override
  String get layerPanelGroupLeaveAction => 'Leave';

  @override
  String frameStripHoldDialogTitle(int n) {
    return 'F$n hold cells';
  }

  @override
  String get frameStripHoldMenuItem => 'Hold cells';

  @override
  String get frameStripHoldShiftTitle => 'Shift the frames after it';

  @override
  String get frameStripHoldShiftSubtitle =>
      'Adding cells moves the frames after it later; removing cells moves them earlier. The work gets longer or shorter.';

  @override
  String get frameStripHoldOverwriteTitle => 'Overwrite the frames after it';

  @override
  String get frameStripHoldOverwriteSubtitle =>
      'Adding cells replaces the frames after it with this drawing. The work keeps its length. Removed cells become empty frames.';

  @override
  String frameStripHeldCellLabel(int n) {
    return 'Cell holding the drawing of F$n';
  }

  @override
  String get frameStripTimelineModeLabel => 'Timeline';

  @override
  String get frameStripBulkAddTitle => 'Add Frames in Bulk';

  @override
  String get frameStripBulkAddHint => 'Long-press to add several';

  @override
  String get frameStripBulkAddUnit => 'frames';

  @override
  String get progressDialogAdLoading => 'Loading ad…';

  @override
  String get adMockPlaceholderLabel => 'Ad banner (placement trial mock)';

  @override
  String get adMediumRectangleMockPlaceholderLabel =>
      'Medium rectangle ad (300×250 placement mock)';

  @override
  String get houseAdPremiumTitle => 'NIARIM Premium';

  @override
  String get houseAdPremiumSubtitle => 'From ¥550/month';

  @override
  String get houseAdPremiumCta => 'See benefits';

  @override
  String get houseAdPremiumFeatures =>
      'No ads · End mark on/off · Tone curve · Up to 2-hour videos · Watermark · Automation';

  @override
  String get houseAdYoutubeTitle => 'MIRANIMA Official YouTube';

  @override
  String get houseAdYoutubeSubtitle => '@MIRANIMA_App | Examples & official PV';

  @override
  String get houseAdYoutubeCta => 'Watch videos';

  @override
  String get houseAdXTitle => 'MIRANIMA Official X';

  @override
  String get houseAdXSubtitle => 'News and announcements';

  @override
  String get houseAdXCta => 'See the latest';

  @override
  String get houseAdTiktokTitle => 'MIRANIMA Official TikTok';

  @override
  String get houseAdTiktokSubtitle => 'Short example videos';

  @override
  String get houseAdTiktokCta => 'See works';

  @override
  String get houseAdInstagramTitle => 'MIRANIMA Official Instagram';

  @override
  String get houseAdInstagramSubtitle => 'Works and behind the scenes';

  @override
  String get houseAdInstagramCta => 'See works';

  @override
  String get houseAdNiarimHpTitle => 'NIARIM Official Site';

  @override
  String get houseAdNiarimHpSubtitle => 'niarim.miranima-studio.com | Features';

  @override
  String get houseAdHpCta => 'Visit site';

  @override
  String get houseAdMiranimaHpTitle => 'MIRANIMA Official Site';

  @override
  String get houseAdMiranimaHpSubtitle =>
      'miranima-studio.com | About the developer';

  @override
  String get progressDialogTipLabel => 'Tip';

  @override
  String get progressDialogPreviousTip => 'Previous tip';

  @override
  String get progressDialogNextTip => 'Next tip';

  @override
  String get legalLastUpdated => 'Last updated: December 17, 2026';

  @override
  String get legalConsentTitle => 'Terms of Service and Privacy Policy';

  @override
  String get legalConsentBody =>
      'Before you purchase Premium, sign in with a Google account, or post to the Work Plaza, please agree to the Terms of Service and the Privacy Policy. The version you agree to and the date and time are recorded on this device.';

  @override
  String get legalConsentReadTerms => 'Read the Terms of Service';

  @override
  String get legalConsentReadPrivacy => 'Read the Privacy Policy';

  @override
  String get legalConsentAgree => 'Agree and continue';

  @override
  String get premiumAutoRenewNote =>
      'Monthly and annual plans renew automatically until you cancel. You can cancel at any time in Google Play under “Payments & subscriptions”.';

  @override
  String get licenseTermsArt1Title => 'Article 1 (Application)';

  @override
  String get licenseTermsArt1Body =>
      'These Terms of Service (the “Terms”) set forth the conditions of use for the app “NIARIM” (the “App”). You must agree to these Terms before using the App. Use of the App constitutes agreement to these Terms. Before you purchase premium features, sign in with a Google account, or post to the Work Plaza, the App asks you to agree to these Terms and the Privacy Policy and records the version you agreed to and the date and time on your device.';

  @override
  String get licenseTermsArt2Title =>
      'Article 2 (Eligibility to Use / Supported Environment)';

  @override
  String get licenseTermsArt2Body =>
      '1. For details on the App’s supported OS versions and recommended operating environments, please refer to the relevant distribution store and the information displayed within the App.\n2. The App aims to run comfortably on devices with a wide range of performance levels; however, depending on your device’s performance, OS version, available storage, settings, and other conditions of use, some features may be limited or may not function correctly.\n3. Minors must obtain the consent of a parent or other legal guardian before using features that involve providing personal information, such as signing in, posting, or using paid features.\n4. The App is provided for Android (Google Play) and Windows (Microsoft Store). Available features and how they are handled — such as whether advertisements are shown, push notifications, and how to purchase or cancel — may differ by platform, as set out in the relevant provisions of these Terms and the Privacy Policy.';

  @override
  String get licenseTermsArt3Title => 'Article 3 (Prohibited Acts)';

  @override
  String get licenseTermsArt3Body =>
      'When using the App, users must not engage in any of the following acts:\n・Acts that violate laws, regulations, or public order and morals\n・Acts that infringe the copyrights, trademark rights, or other intellectual property rights, portrait rights, privacy, or other rights or interests of the App, the developer, or third parties\n・Decompiling, disassembling, reverse engineering, or otherwise analyzing the App (except where permitted by law)\n・Unauthorized modification, duplication, or redistribution of the App\n・Unauthorized access to the App or the platform on which it is provided, imposing excessive load, or otherwise interfering with its normal operation\n・Any other act that the developer reasonably determines to be inappropriate\n\nWhen posting to the Work Plaza, adding tags, reporting content, or otherwise using the Community Feature, users must not post the following content or engage in the following acts:\n・Content that constitutes child sexual exploitation or abuse, or that depicts or solicits a child in a sexual manner, soliciting sexual contact, meetings, or the provision of personal information from minors, or generative-AI content that depicts a child as a sexual object\n・Sexually explicit content\n・Content or acts that constitute discrimination, hatred, threats, harassment, bullying, or defamation\n・Content or acts that infringe another person’s privacy, such as disclosing their address, contact details, identifiers, or other personal information without their consent\n・Excessively violent content\n・Content or acts that encourage or solicit self-harm, suicide, dangerous acts, or other unlawful or harmful acts\n・Content or acts that constitute spam, fraud, impersonation, or advertising or solicitation unrelated to the work\nThe developer may, under Article 12, paragraph 5, hide, remove, suspend posting of, or take other necessary measures regarding posts, tags, or other content that falls, or may fall, under any of the above.';

  @override
  String get licenseTermsArt4Title => 'Article 4 (Rights to Created Content)';

  @override
  String get licenseTermsArt4Body =>
      '1. Copyright and other rights relating to illustrations, animations, and other content created by users using the App (including project data, exported images, videos, etc.; hereinafter “Created Content”) belong, to the extent permitted by law, to the user or third party who holds rights in such content.\n2. The App does not provide any function to transmit, collect, or synchronize Created Content to the developer’s servers. Project data is, in principle, stored only on the user’s device. (Even when posting to the Work Plaza, the video file itself is sent to YouTube via the user’s own Google account and is not sent to the developer’s servers. What is managed on the developer’s servers is the information needed to identify and display a posted work (YouTube video ID, title, statistics, report information, etc.) and the NIARIM User ID. For details, see Article 12.)\n3. Regardless of whether the free version or the premium version is used to create it, the developer will not restrict commercial use of Created Content based on the App’s usage fee or edition (the differences between the free and premium versions are limited to functional aspects such as the display of the end mark and the upper limit on export time).\n4. Notwithstanding the preceding paragraph, fonts, images, materials, and other items that users add to the App and for which third parties hold rights are subject to the respective terms of use described in Article 5.';

  @override
  String get licenseTermsArt5Title =>
      'Article 5 (Bundled Fonts and Added Materials)';

  @override
  String get licenseTermsArt5Body =>
      '1. The fonts and other materials bundled with the App are used in accordance with the license terms listed on this screen under “Fonts Used.”\n2. Regarding the rights relating to fonts, images, screentones, stamps, and other materials that a user has additionally registered or loaded into the App, the user is responsible for obtaining any necessary rights or permissions and using them lawfully.\n3. If a dispute arises with a third party arising from a user’s use of third-party materials, compensation for damages shall be governed by Article 10.';

  @override
  String get licenseTermsArt6Title => 'Article 6 (Premium Features / Billing)';

  @override
  String get licenseTermsArt6Body =>
      '1. In addition to features available free of charge, the App offers premium features that become available through in-app purchases (a monthly plan, an annual plan, or other premium plans).\n2. The price, content, purchase method, and other conditions of the premium features are as displayed within the App or on the distribution store at the time of purchase. (For example, ¥550 per month (tax included) and ¥5,500 per year (tax included). The display on the purchase confirmation screen takes precedence.)\n3. The monthly plan and the annual plan are subscriptions. Unless the user cancels, a subscription renews automatically for the same period at the end of each period, and the price in effect at the time of renewal is charged through the distribution store.\n4. Cancel a subscription on the platform where you purchased it. If you purchased on Google Play, you can cancel at any time in the Google Play app under “Payments & subscriptions” > “Subscriptions”. If you purchased on the Microsoft Store, you can cancel at any time from “Services & subscriptions” in your Microsoft account (https://account.microsoft.com/services). In either case, after cancellation the subscription does not renew, and the premium features remain available until the end of the period already paid for. Uninstalling the App does not cancel a subscription. You may cancel at any time up to the next renewal date and time. Premium features become available immediately upon completion of purchase. Premium features are tied to the same NIARIM account, not to the platform of purchase, and can be used on both Android and Windows. A purchase, cancellation, refund or expiry may take up to 7 days to be reflected, depending on the platform and when it is next verified.\n5. Cancellations, refunds, and other matters relating to payment after purchase are governed by the rules of the platform where you purchased (Google Play for Google Play purchases, and the Microsoft Store for Microsoft Store purchases) and by applicable law. When a refund or expiry is confirmed, the premium features stop at the next verification and may remain available on another platform for up to 7 days until the change is reflected.\n6. The developer may change the content of the premium features for reasonable grounds, such as changes in law, technical necessity, or improvements to the App. Where a significant change is made, the developer will provide advance notice within the App or by other appropriate means whenever reasonably possible.\n7. Opals are points for exchanging for benefits, granted free of charge through login bonuses, missions, viewing eligible advertisements, and other methods determined by the developer. Opals cannot be purchased and are not currency, monetary claims, or prepaid payment instruments; they cannot be converted into cash, refunded, or exchanged for cash or the like. Even where a reference rate is displayed, no cash value is guaranteed.\n8. Opals may be used only in the account to which they were granted and may not be transferred, lent, sold, or pledged as collateral. Opals may expire, be cancelled, or be deducted upon account deletion, unlinking of the account, termination of the service, or in cases of fraudulent acquisition or erroneous granting.\n9. The number of Opals required for an exchange and the content and period of the benefit are as displayed on the exchange screen. Once an exchange is completed, it will not be cancelled and Opals will not be returned, except where required by law or where there is a cause attributable to the developer.\n10. If the conditions for granting or exchanging Opals are changed, the developer will give advance notice and clearly state how Opals already held will be treated.\nFor disclosures under Japan’s Act on Specified Commercial Transactions, please see the “Notice under the Specified Commercial Transactions Act” page on the official website.';

  @override
  String get licenseTermsArt7Title => 'Article 7 (Advertising)';

  @override
  String get licenseTermsArt7Body =>
      '1. In the free version, advertisements may be displayed through third-party advertising delivery services in environments where advertisements are shown (such as Android). No advertisements are currently shown in the Windows version.\n2. The acquisition, use, and other handling of information by advertising providers is governed by the privacy policy of each respective advertising provider.\n3. If advertisements are added in the future to an environment where they are not currently shown, such as Windows, the Privacy Policy and related documents will be updated and notice will be given within the App or by other appropriate means before the addition.';

  @override
  String get licenseTermsArt8Title => 'Article 8 (Handling of Information)';

  @override
  String get licenseTermsArt8Body =>
      '1. The App does not provide any function to transmit or collect to the developer’s servers the illustrations, animations, and other content, or project data, created by users. These are, in principle, stored only on the user’s device, and because the developer has no function to store this content on its own, there is no concept of a retention period on the developer’s side.\n2. The handling of user information — including information collected by third-party services incorporated into the App (such as advertising delivery and in-app purchases) — is governed by the separately established Privacy Policy.\n3. If you uninstall the App, data stored on your device (projects, settings, added fonts, etc.) will be deleted.';

  @override
  String get licenseTermsArt9Title =>
      'Article 9 (Suspension, Modification, and Termination of Provision)';

  @override
  String get licenseTermsArt9Body =>
      '1. The developer may temporarily suspend the provision of all or part of the App when performing maintenance, updates, or corrections to the App, when a failure occurs in the provision infrastructure, or for other unavoidable reasons.\n2. The developer may change the content of the App or terminate its provision as necessary.\n3. In the cases described in the preceding two paragraphs, the developer will give notice in advance, where possible, within the App or by other appropriate means, except in urgent cases.\n4. Compensation for damage incurred by users as a result of changes, suspension, or termination under this Article shall be governed by Article 10.';

  @override
  String get licenseTermsArt10Title => 'Article 10 (Disclaimer)';

  @override
  String get licenseTermsArt10Body =>
      '1. The developer does not warrant that the App is free of factual or legal defects (including safety, reliability, accuracy, completeness, fitness for a particular purpose, and the absence of bugs or malfunctions).\n2. Users shall use the App at their own responsibility. Data may be lost due to device malfunction, misoperation, OS updates, or other circumstances; users are therefore recommended to make regular backups of work in progress using the export and share functions, among others.\n3. If damage is caused to a user by the developer’s willful misconduct or gross negligence, the developer shall compensate for that damage.\n4. If damage is caused to a user by the developer’s minor negligence (negligence other than gross negligence), the developer shall compensate only for the direct and ordinary damage actually incurred by the user.';

  @override
  String get licenseTermsArt11Title => 'Article 11 (Amendment of These Terms)';

  @override
  String get licenseTermsArt11Body =>
      '1. The developer may amend these Terms in the event of a change in applicable laws, a change in the content of the App, or other circumstances the developer deems necessary.\n2. When amending these Terms, the developer will give advance notice of the content of the amendment and its effective date, within the App or by other appropriate means.\n3. The amended Terms will apply from the effective date referred to in the preceding paragraph, to the extent permitted by law.\n4. Amendments to these Terms will be made where the amendment conforms to the general interests of users, or where it does not contravene the purpose of the contract and is reasonable in light of the necessity of the amendment, the appropriateness of the amended content, and other circumstances relating to the amendment (Article 548-4 of the Civil Code of Japan).\n5. The content of the amendment and its effective date will be made known, within the App or by other appropriate means, before the effective date. An amendment that disadvantages users during a premium period already paid for will apply only after that period ends, or an opportunity to cancel will be provided.';

  @override
  String get licenseTermsArt12Title =>
      'Article 12 (Work Plaza: Community Posting Feature)';

  @override
  String get licenseTermsArt12Body =>
      '1. The App optionally provides a feature that lets users post animation works they have created, via their own Google account, to YouTube, and publish and browse them on “the Work Plaza” (the “Community Feature”). Browsing and creating works is possible without using the Community Feature.\n2. The video files themselves are stored on YouTube, not on the developer’s servers. However, the information needed to identify and display posted works (YouTube video ID, title, statistics, report information, etc.) and the NIARIM User ID issued for use of the posting, reporting, and blocking features (an identifier issued within the App, separate from the Google account) are managed on the developer’s servers.\n3. Posting works, reporting, and blocking other users under the Community Feature require the user to be signed in with a Google account.\n4. There is a daily limit on the number of works that can be posted (the limit differs between free members and Premium members). This limit may be changed for operational reasons.\n5. If a user believes another user’s posted work violates the law or public order and morals, or may fall under any item of Article 3, the user may report it to the developer through the App’s reporting feature. After reviewing a report, the developer may take necessary measures, such as hiding the work from listings, for reasonable cause. False reports and abuse of the reporting feature are prohibited. Works that receive several reports or that may involve a serious violation may be hidden temporarily until they are reviewed. The developer may suspend posting to the Work Plaza for users who repeatedly post content that violates these Terms. Objections to these measures can be sent through the contact form or by email (support@miranima-studio.com).\n6. Even if a user makes a post private, or disconnects their Google account from the App, the corresponding YouTube video will not be deleted. Deleting the video, or taking any similar action, shall be done by the user on YouTube. If a video is made private or deleted on YouTube’s side, the work will also stop being displayed on the Work Plaza.\n7. Use of the Community Feature is subject to YouTube’s Terms of Service and Community Guidelines, in addition to these Terms.\n8. Users may follow other users and may bookmark or recommend other users’ works. Only you can view the lists of users you follow, your followers, and works you have bookmarked. Other users see only your following and follower counts. Following, bookmarking, or recommending does not send the other user an individual notification about that action.\n9. Tags attached to a work may be added or removed by users other than the poster. A poster may lock the tags on their own work to prohibit editing by other users. Users must not attach tags that defame others, tags unrelated to the content of the work, or otherwise inappropriate tags. The developer may remove inappropriate tags.\n10. The developer displays notices about your own work submissions, publications, mission achievements, and similar events in the App’s notification list. In environments that support push notifications (such as Android), if your device allows notifications, the App may send push notifications, which can be disabled in the App or device settings. No push notifications are sent in the Windows version.\n11. Users must not use the Community Feature to harass other users, for advertising or solicitation, or for any other purpose outside its intended purpose (publishing and viewing works). Muting changes only what you see. Blocking hides each account’s posts from the other while they are signed in to the Work Plaza. Neither action sends a notification to the other user.\n12. Rights in posted content belong to the poster or the legitimate rights holder and are not transferred. By posting, the poster grants the developer a free, non-exclusive license to use the content to the extent necessary to operate the Work Plaza (display, search, rankings, recommendations, thumbnail generation, caching, handling reports, moderation, legal compliance, and technical modifications such as resizing to fit display formats). Use for promotional purposes will, in principle, require prior consent. The poster also licenses other users to view, bookmark, and recommend the work and to create share links, but this does not include reproduction, reposting, or sale. The poster represents and warrants that they hold the rights and permissions necessary for the post. When a post is made private or its listing ends, the license terminates prospectively (except for retention for legal, report-handling, or incident-response purposes).\n13. If video, images, audio, music, materials, or the like generated by generative AI are used as a principal expressive element, the poster must declare this by the prescribed method and must not make a false declaration. For errors in a declaration, the developer may take measures such as correction, adding a notice, exclusion from rankings, or hiding the work; for intentional or repeated violations, measures such as suspension of posting may be taken. Declarations are based on the poster’s own declaration, and tags or the like that assert without basis that another person’s work is a generative-AI work are prohibited. Posts that imitate another person’s voice, face, or the like so as to cause confusion with that person or an official account are also prohibited.\n14. Impersonation (pretending to be another person, an official account, or an agent of the developer), use of another person’s account, transfer or lending of accounts, manipulation of rankings, recommendations, or statistics by bots, multiple accounts, purchases, or the like, and unauthorized bulk acquisition of Work Plaza data are prohibited.\n15. Claims of rights infringement or the like are accepted via the contact form or at support@miranima-studio.com. The developer may ask for the work concerned, the content of the rights, the location of the infringement, the claimant’s contact details, and the like. After review, the developer will take measures such as hiding the work, removing tags, or suspending posting, and will endeavor to notify the claimant, in principle within 7 days, of the result or the reason for not taking measures. The poster may object to a measure. These measures concern display and the like on the Work Plaza and do not delete the video on YouTube itself. Abuse through false claims is prohibited.\n16. Sender information will not be disclosed except where required by law, under a court order, in response to a lawful request from a public authority, or with the consent of the person concerned. Disclosure requests under the Act on Measures against Harmful Information on Specified Telecommunications Services (the Information Distribution Platform Act) or the like will be decided in accordance with legal procedures and after seeking the poster’s views. Information that the developer does not hold cannot be disclosed.';

  @override
  String get licenseTermsArt13Title =>
      'Article 13 (Governing Law / Jurisdiction)';

  @override
  String get licenseTermsArt13Body =>
      '1. These Terms shall be governed by and construed in accordance with the laws of Japan.\n2. In the event a dispute arises in connection with the App, the court having jurisdiction over the developer’s place of business or the court having jurisdiction over the user’s domicile (the district court or the summary court, depending on the amount in dispute) shall be the court of first instance.';

  @override
  String get privacyPolicyArt1Title => 'Article 1 (Purpose of This Policy)';

  @override
  String get privacyPolicyArt1Body =>
      'This Privacy Policy (the “Policy”) sets out how information is handled in the app “NIARIM” (the “App”). In this Policy, the “developer” means the provider of the App. The developer is Mizuki Nakura. Upon request to the contact point in Article 9, the developer will promptly provide its address. For the general terms of use of the App, please refer separately to the “Terms & Licenses” screen.';

  @override
  String get privacyPolicyArt2Title =>
      'Article 2 (Data the App Does Not Collect)';

  @override
  String get privacyPolicyArt2Body =>
      'The App does not provide any function to transmit, collect, or store on the developer’s servers the illustrations, animations, and other content created by users (including project data, exported images, videos, etc.; the same applies hereinafter). This data is, in principle, stored only on the user’s device (the App does not include a cloud sync feature). Because the developer has no function to store this content on its own, there is no concept of a retention period on the developer’s side. Data stored on your device can be deleted at any time using the App’s deletion features, and if you uninstall the App, data stored on your device — including projects, settings, and added fonts — will also be deleted (Even when posting to the Work Plaza, the video file itself is sent to YouTube via the user’s own Google account and is not sent to the developer’s servers. What is managed on the developer’s servers is the information needed to identify and display a posted work (YouTube video ID, title, statistics, posting date and time, tags, etc.) and the NIARIM User ID. For details, see Article 7 and Article 12 of the Terms of Service.)';

  @override
  String get privacyPolicyArt2AiTrainingClause =>
      'The developer does not use content created or published by users, project data, or other creation data as training data for generative AI models or other machine-learning models.';

  @override
  String get privacyPolicyArt3Title =>
      'Article 3 (Information Collected by Third-Party Services)';

  @override
  String get privacyPolicyArt3Body =>
      'The App incorporates the following third-party services, and each service provider may collect information to the extent necessary to provide its respective service. The developer of the App has not implemented any function to independently acquire or store this information (the handling of information collected by each service is governed by that service provider’s own privacy policy). Information stored on the developer’s servers to verify premium purchases is described in Article 7.\n\n[Advertising Delivery (Google AdMob)]\nThis section applies only to Android and other versions where advertisements are shown. The Windows version shows no advertisements and does not obtain an advertising identifier (including a Microsoft Advertising ID).\nIn the free version, advertisements are delivered through Google AdMob. For purposes such as ad delivery, effectiveness measurement, and fraud prevention, the Advertising ID and other device information may be collected and used by Google or its affiliated companies. For details on the collection and use of this information, please refer to Google’s Privacy Policy (https://policies.google.com/privacy). You can reset your Advertising ID or disable personalized ads from your device settings (e.g., “Privacy” in the Android Settings app). If you live in the European Economic Area (EEA), the United Kingdom, or Switzerland, you can choose your ad personalization consent settings via a consent form shown when the App starts or at other times, and change this choice at any time using the “Manage ad consent settings” button at the bottom of this screen.\n\nThe Google Mobile Ads SDK may automatically collect and share your IP address (which may be used to estimate your approximate location), app interactions (such as app launches, taps and video views), diagnostic information (such as crash logs, app launch time, app hang rate and energy usage), and device or account identifiers (such as the Advertising ID and App Set ID and, where applicable, other identifiers associated with accounts on the device). This collection and sharing supports advertising, measurement, analytics and fraud prevention. The information is encrypted in transit using TLS. Ad personalization follows the choices you make in the consent form described above.\n\n[In-App Purchases (Google Play Billing)]\nThis section applies when premium features are purchased from Google Play on Android or a similar version.\nPurchases of premium features are made through Google Play’s payment system. The developer does not directly acquire or hold payment information such as credit card numbers. The handling of payment-related information is governed by Google Play’s rules.\n\n[In-App Purchases (Microsoft Store)]\nWhen premium features are purchased in the Windows version, the purchase is made through the Microsoft Store payment system, and Microsoft processes the purchase and billing information. The developer does not directly obtain or retain payment information such as credit card numbers. To verify a purchase, the developer’s servers query Microsoft’s services for the purchase status. The developer does not store the Store ID key issued by Microsoft itself; it stores only the SHA-256 hash of the purchased item identifier, the product ID, the expiry date, the times of verification and confirmation, and a record of the NIARIM account the purchase is tied to (Article 7). These are used to verify premium features, prevent misuse, and make premium available across Android and Windows. Microsoft’s handling of information is governed by the Microsoft Privacy Statement (https://privacy.microsoft.com/privacystatement).\n\n[Sign-In with a Google Account (Google Sign-In)]\nYou sign in with a Google account only when you use the Work Plaza, Opals or the verification of premium purchases. When you sign in, Google passes the App identity information that includes your account identifier, email address and display name. The developer’s servers use this information only to confirm your identity and to issue and match your NIARIM User ID (Article 7), and do not store your display name on their servers. Your email address is stored only to send you moderation notices (such as the outcome of a report review, including a work being hidden or posting being suspended) in the app and by email, and is deleted together with your account. To keep you signed in, the App stores the identifier, email address and display name of the account you last signed in with, together with a session token issued by the developer’s servers, in secure storage on your device, and restores your signed-in state when the App starts. When you sign out, the App erases this information from your device and revokes the session on the servers (see Article 7).\n\n[YouTube (YouTube API Services)]\nThe Work Plaza uses YouTube API Services. When you post a work, the App uses the permission you grant on your Google account to upload the video to your own YouTube channel and to obtain the channel name and icon. When you change a posted video’s settings (title, description, visibility, publication time, disclosures and thumbnail) in “Manage works”, the App uses the permission you grant to read and change that video’s settings. After the change, to reflect it on the Work Plaza, the developer’s server uses that permission to read the video’s visibility status once (the permission information is not stored). Posted videos are handled in accordance with the YouTube Terms of Service (https://www.youtube.com/t/terms) and the Google Privacy Policy (https://policies.google.com/privacy). You can revoke the App’s access at any time on the Google security settings page (https://security.google.com/settings/security/permissions).\n\n[Push Notifications (Firebase Cloud Messaging)]\nThis section applies only to the Android version. The Windows version does not initialize Firebase Cloud Messaging and does not issue or register a push-notification identifier (such as a notification token). Notices can be checked in the in-app notification list.\nThe Firebase Cloud Messaging (FCM) and Firebase Installations SDKs may automatically collect the app version, create a Firebase Installation ID (FID) for each app installation, and send a Firebase user agent to provide, maintain and improve Firebase services, regardless of the notification setting. The Firebase user agent may include the OS version, device name, model, brand and form factor, the app installation source, and the names and versions of Firebase SDKs used by the app. The FID identifies an app installation; it does not uniquely identify a person or a physical device. Google uses the Firebase user agent internally to provide, maintain and improve Firebase services and does not link it to a user ID or device ID. Firebase encrypts this information in transit using HTTPS. Separately, an FCM notification token is generated and registered with the developer’s server only after you sign in with a Google account and enable Work Plaza notifications. If you turn off notifications while signed in, the App asks the server to remove the token. If you sign out, the App disables FCM auto-initialization and deletes the token on the device. Any server-side token record remaining after sign-out is removed when FCM identifies the token as invalid or automatically expires 180 days after its last registration.\n\n[The Developer’s Servers (Amazon Web Services)]\nThe developer’s servers used for the Work Plaza, Opals and the verification of premium purchases, and for storing inquiries (Article 9, paragraph 4), run on the cloud provided by Amazon Web Services, Inc. (Tokyo region, Japan).\n\n[Downloading Additional Fonts (GitHub)]\nCommunication with GitHub (GitHub, Inc.), the distributor of the font files, occurs only when you choose to download an additional font from “Font Management” in the settings screen. It does not occur when the app starts or during normal use. Only information required for the request (such as your IP address and which font file is requested) is sent; no artwork data or information identifying you is sent. Handling of the information obtained is governed by the GitHub Privacy Statement (https://docs.github.com/site-policy/privacy-policies/github-privacy-statement).\n\n[Crash Analytics / Usage Analytics]\nThe App does not currently incorporate any SDK for crash analytics or usage analytics. If such services are introduced in the future, this Policy will be updated and announced within the App.\n\n[Assistance in Reviewing Reports (Meta)]\nThe content of a report and the public information of the reported work (title, description, tags, thumbnail, and poster name) may be sent to Muse, provided by Meta Platforms, Inc. (United States), to assist in reviewing the report (information identifying the person who reported is not sent). The developer supervises its contractors as necessary and appropriate.\n\n[Sending Email (Resend)]\nThe developer uses the email sending service of Resend, Inc. (United States) to send report notification emails, to send inquiries, and to reply to inquiries. The developer supervises its contractors as necessary and appropriate.\n\n[Delivery of the Official Website (Cloudflare)]\nThe developer uses the services of Cloudflare, Inc. (United States) to deliver the official website and the contact form. The developer supervises its contractors as necessary and appropriate.';

  @override
  String get privacyPolicyArt4Title =>
      'Article 4 (Cookies and Other Tracking Technologies)';

  @override
  String get privacyPolicyArt4Body =>
      'The App itself does not use cookies, but the advertising delivery service referred to in Article 3 (Google AdMob) may use similar identification technologies (such as the Advertising ID) for ad delivery and effectiveness measurement. The information transmitted externally from your device, its recipients, and the purposes of use are as set out in Articles 3 and 6. You can reset your Advertising ID or disable personalized ads from your device settings. An advertising identifier is used only in environments where advertisements are shown (such as Android) and is not used in the Windows version.';

  @override
  String get privacyPolicyArt5Title =>
      'Article 5 (Children’s Personal Information)';

  @override
  String get privacyPolicyArt5Body =>
      'The App is not intentionally designed to collect information primarily targeting children under the age of 13 (or, if the laws of your country or region set a higher age, under that age; for example, under 14 in South Korea). Parents and guardians should consider disabling personalized ads from their device settings as needed when their children use the App. If the developer becomes aware that it has collected personal information of a child under 13 (or under any higher age specified by the laws of the country or region where you live), it will delete that information promptly. Minors must obtain the consent of a legal guardian before using features that involve providing personal information, such as signing in, posting, or making purchases. A parent or guardian may request disclosure or deletion of their child’s personal information through the contact point in Article 9.';

  @override
  String get privacyPolicyArt6Title =>
      'Article 6 (Cross-Border Transfer of Information)';

  @override
  String get privacyPolicyArt6Body =>
      'The providers of the following services used by the App are businesses outside Japan, and information may be processed on servers outside Japan.\n・Google LLC (United States): Google AdMob, Google Play Billing, sign-in with a Google account, YouTube, Firebase Cloud Messaging\n・Microsoft Corporation (United States and other countries): processing of Microsoft Store purchases and billing, and verification of premium purchase status\n・Amazon Web Services, Inc. (United States): operation of the developer’s servers (the servers are located in the Tokyo region, Japan)\n・GitHub, Inc. (United States): downloading additional fonts\n・Meta Platforms, Inc. (United States): the content of a report and the public information of the reported work (title, description, tags, thumbnail and the poster’s name) may be sent to Muse to help review it (no information identifying the reporter is sent)\n・Resend, Inc. (United States): sending report notification emails (the content of the report and the public information of the work) and sending inquiries and replies to inquiries\n・Cloudflare, Inc. (United States): delivery of the official website and the contact form\nThe personal information protection system of the United States can be checked in the “Survey of personal information protection systems in foreign countries” published by Japan’s Personal Information Protection Commission. Each provider handles information in accordance with its own privacy policy.\nThe United States has no comprehensive federal personal information protection law; personal information there is regulated by sector-specific laws, state laws, and the like. When providing personal information to a third party in a foreign country, the developer, pursuant to Article 28 of Japan’s Act on the Protection of Personal Information, will provide the necessary information and obtain the individual’s consent, or continuously ensure equivalent measures such as establishing a system conforming to the standards of that Act, and will provide information about those measures at the individual’s request.';

  @override
  String get privacyPolicyArt7Title =>
      'Article 7 (Handling of Information in the Work Plaza, Opals and Verification of Premium Purchases)';

  @override
  String get privacyPolicyArt7Body =>
      '1. Only when a user chooses, of their own accord, to sign in with a Google account and use the “Work Plaza” feature (Article 12 of the Terms of Service), Opals (login bonuses, missions and exchanges for rewards) or the verification of premium purchases, the developer manages the following information on its servers:\n・Information needed to identify and display a posted work (YouTube video ID, title, statistics, posting date and time, tags, etc.)\n・The NIARIM User ID issued to a signed-in user (an identifier issued within the App, separate from the Google account)\n・Session records used to keep you signed in (the SHA-256 hash of the session token, which app it was issued to (the phone app or the Windows app), and the dates and times it was issued and last used and when it expires. A session expires 365 days after it is issued or extended, and is extended as you use the App. The session token itself is not stored on the servers. Sessions are revoked and deleted when you sign out or delete your account)\n・Public information about the linked YouTube channel (channel name and channel icon image URL). This is copied to and retained on the developer’s servers in order to display the poster’s name and icon\n・The content of any report submitted using the reporting feature, and the reporting user’s NIARIM User ID\n・Records of actions taken against posts that violate the Terms (the number of works hidden and whether posting is suspended)\n・The NIARIM User ID of any user you block\n・The NIARIM User ID of any user you follow, and your following and follower counts\n・The IDs of works you bookmark and the date and time of each bookmark\n・The IDs of works you recommend and the date and time of each recommendation\n・Tags attached to a work (see paragraph 4)\n・If you enable push notifications, your device token (an identifier for determining where notifications are delivered; used solely to send notifications)\n・Information for verifying premium purchases (the ID of the purchased product, the verification result and expiry date, and the times of verification and confirmation; for Google Play purchases, the SHA-256 hash of the purchase token issued by Google Play, and for Microsoft Store purchases, not the Store ID key itself but the SHA-256 hash of the purchased item identifier and a record of the NIARIM account the purchase is tied to)\n・Opal balances and the history of increases and decreases, records of login bonuses and missions achieved and claimed, and records of exchanges for rewards\n・Records confirming that a rewarded ad was watched to the end (the transaction ID, reward amount, and date and time of the reward confirmation sent by Google AdMob)\n・Only the country code (ISO) derived from the source IP address is stored in the reward receipt record, to determine the country-specific rate for rewarded ads. The IP address itself is not stored\n2. The video file itself is stored on YouTube, not on the developer’s servers.\n3. The information described in the preceding two paragraphs is used only for the purposes of providing the features in this Article (keeping you signed in, displaying listings, rankings and search results, responding to reports, managing posting limits, reflecting follows, bookmarks and recommendations, sending notifications, verifying premium purchases, granting and exchanging Opals and preventing improper grants, etc.). The developer does not provide this information to third parties for advertising purposes.\n4. Tags may be added or removed by users other than the poster (a poster may lock the tags on their own work to prohibit editing). Tags are public on the Work Plaza, and the identity of the user who added a tag is not displayed.\n5. Only you can view the lists of users you follow, your followers, and works you have bookmarked. Other users see only your following and follower counts. Following, bookmarking, or recommending does not send the other user an individual notification about that action.\n6. Works that are unlisted on YouTube are also included in the rankings. If you make a posted work private, or if its video is made private or deleted on YouTube, that work will no longer appear in the Work Plaza listings or rankings. If the developer confirms that the video has been deleted on YouTube, that work’s records are also deleted from the developer’s servers (a record containing only the work’s ID is kept so that the same video cannot be posted again). You can delete your NIARIM account (NIARIM User ID) yourself on the deletion page, which opens from the app’s settings or from the privacy policy on the official website, after confirming your identity with your Google account. Deleting the account erases, in turn, the Work Plaza posts, follows, bookmarks, recommendations, blocks, and reports linked to it, your Opal balance, history, and benefits, and your notifications, device tokens, sign-in sessions, and premium purchase verification records (including the hashes of purchase tokens and purchased item identifiers and the records tying them to the owning account), among other data; this cannot be undone. After the deletion, the developer keeps only the following: a hash of your Google account identifier to reject old sign-ins (2 hours), a code that does not identify you to confirm that the request is complete (24 hours), ad reward receipt records with identifying information removed to prevent duplicate rewards (until their existing expiry), and records containing only the IDs of deleted works so that they do not reappear. Data saved aside during outages is deleted automatically within 7 days, and server logs within 1 month. Works on your device, videos on YouTube, and Google Play and Microsoft Store subscriptions themselves are not covered by this deletion, and deleting the account does not cancel a subscription. Please manage or cancel a subscription in the store where you purchased it. To request deletion of any other records, please contact us using the channel described in Article 9.\n7. To protect the information in the preceding paragraphs, the developer encrypts communication with its servers and limits who can handle the information on its servers, and with what permissions, to what is necessary.\n8. If a user does not use the features in this Article, no handling of information under this Article occurs. (In line with the principle in Article 2, nothing is transmitted to the developer’s servers. However, inquiries sent through the contact form on the official website and emails sent directly to support@miranima-studio.com are stored on the developer’s servers as described in Article 9, paragraph 4.)';

  @override
  String get privacyPolicyArt8Title => 'Article 8 (Changes to This Policy)';

  @override
  String get privacyPolicyArt8Body =>
      'The developer may change this Policy in the event of a change in applicable laws, a change in the content of the App, or other circumstances the developer deems necessary. When changing this Policy, the developer will give advance notice of the content of the change and its effective date, within the App or by other appropriate means.';

  @override
  String get privacyPolicyArt9Title =>
      'Article 9 (Requests for Disclosure, Complaints and Contact)';

  @override
  String get privacyPolicyArt9Body =>
      '1. Users may request, regarding their own personal information held by the developer, notification of the purpose of use, disclosure, correction, addition or deletion, suspension of use or erasure, and suspension of provision to third parties. Please contact the contact point below. After confirming your identity, the developer will respond without delay in accordance with the law. No fee is charged.\n2. Complaints and questions about this Policy and the handling of personal information are also accepted at the contact point below.\n3. If you live in the European Economic Area (EEA), the United Kingdom, or certain US states, you can exercise the rights given by the laws where you live (access, correction, deletion, restriction of processing, data portability, objection, withdrawal of consent, lodging a complaint with a supervisory authority, etc.). The developer processes the information in Article 7 to provide the features you request (performance of a contract) and to prevent fraud (legitimate interests). The developer processes the information in the inquiries and emails under paragraph 4 to respond to them (legitimate interests). Personalization of ads follows the settings you choose in the consent form described in Article 3. The developer does not sell personal information.\n4. Inquiries sent through the contact form on the official website reach the developer by email. In addition, to handle them, for these inquiries and for emails sent directly to support@miranima-studio.com, the developer stores on the developer’s servers (Tokyo region, Japan) your name, your email address, the type and content of the inquiry (for emails, the subject and body), the date and time it was received, and the names, types and sizes of any attached files. The attached files themselves are not stored. The information stored on the servers is deleted automatically once one year has passed since the inquiry or email was received.\n5. When a request for disclosure or the like is made, the developer will verify the identity of the individual (or, for a request by an agent, the agent’s authority). Disclosure will be made by providing electromagnetic records or by another method prescribed by law; if disclosure is not made, the reason will be explained. Disclosure of records of provision to third parties may also be requested.\n6. The developer implements security measures such as encryption of communications, minimization of access privileges, and supervision of contractors.\n7. In the event of a leakage or similar incident, the developer will report to the Personal Information Protection Commission and notify the individuals concerned, pursuant to Article 26 of Japan’s Act on the Protection of Personal Information.\nIf you have any inquiries regarding this Policy, please contact us using the information below:\nsupport@miranima-studio.com';

  @override
  String get privacyPolicyAdConsentButton => 'Manage ad consent settings';

  @override
  String get tipsPcDexLayoutTitle =>
      'Wide screens auto-switch to the full PC Mode (DeX) layout';

  @override
  String get tipsPcDexLayoutDesc =>
      'On a Chromebook, a tablet with a keyboard, Samsung DeX, or any wide-screen setup, the app automatically switches to a professional docked-panel layout. On Android you can also force Always PC Mode or Always Mobile Mode from Workspace Settings, which is handy when connecting to an external display. The Windows version always uses the PC layout.';

  @override
  String get workspaceTimelineSection => 'Timeline display';

  @override
  String get workspaceTimelineHint =>
      'Adjust the height of each video/audio track row in 5 steps. You can also pinch to temporarily zoom the frame width on the timeline.';

  @override
  String get workspaceTimelineTrackHeightLabel => 'Track height';

  @override
  String get workspaceTimelinePreviewLabel => 'Preview';

  @override
  String get workspaceEndCardSection => 'End Mark';

  @override
  String get workspaceEndCardHint =>
      'This default applies while the end mark benefit is active, for projects without their own setting. Your preference is kept after the benefit expires. GIF corner logos follow the same setting.';

  @override
  String get workspaceEndCardDefaultHiddenTitle =>
      'Hide the end mark by default';

  @override
  String get tipsTransparentColorTitle =>
      'Transparent is not just an eraser: use it like a regular pen color';

  @override
  String get tipsTransparentColorDesc =>
      'Selecting transparent lets you erase with any tool: brush, lasso, shapes, whatever you like. Use your brush pressure and smoothing to round off edges precisely, or use a gradient brush to fade an edge softly into transparency, subtle effects the eraser tool alone cannot achieve.';

  @override
  String get tipsQuickToolVariantTitle =>
      'The quick-tool slot can hold brush or size variants, not just different tools';

  @override
  String get tipsQuickToolVariantDesc =>
      'The quick-tool slot is not limited to switching between tools like pen and eraser; you can register the same pen with a different brush, or the same eraser at a different size, as separate entries. Curating just the combinations you actually use often means fewer trips back to the settings panel.';

  @override
  String get tipsCommonLayerLipSyncTitle =>
      'Common layers cut file size for characters too, not just backgrounds';

  @override
  String get tipsCommonLayerLipSyncDesc =>
      'It is not just backgrounds: turning a character layer itself into a common layer works well too. Keep only the parts that change frame to frame, like the mouth or blinking eyes, as regular layers, and make the rest (body, hair) a common layer. This can shrink file size dramatically even for lip-sync or blinking animation.';

  @override
  String get tipsCommonLayerKeyframeTitle =>
      'Common layers plus layer keyframes also save space';

  @override
  String get tipsCommonLayerKeyframeDesc =>
      'Common layers can be moved, scaled, and rotated with layer keyframes. Instead of redrawing each frame, turn a single drawing into a common layer and animate it with keyframes; you get simple motion without growing your file size.';

  @override
  String get tipsTransferCustomizationTitle =>
      'Transfer keeps your personalized setup on any device';

  @override
  String get tipsTransferCustomizationDesc =>
      'The transfer (.niatra) feature carries over your customized settings — brushes, theme, toolbar layout, palettes, and more — all together to another device. Switch devices or work across several, and you never have to set everything up from scratch again.';

  @override
  String get tipsBlendModeUsageTitle =>
      'Pick a blend mode based on what you are going for';

  @override
  String get tipsBlendModeUsageDesc =>
      'Use Multiply for shadows, Screen or Addition (Glow) for light and glow, and Overlay or Soft Light when you want shading with a bit of texture. The same color can look completely different depending on the blend mode, so it is worth flipping through a few candidates and comparing.';

  @override
  String get timelineSaveFailedDialogTitle => 'Save Failed';

  @override
  String get timelineSaveFailedDialogBody =>
      'Failed to save. Please try again.';

  @override
  String get licenseSectionIcons => 'About the Icons Used';

  @override
  String get layerPanelMergeAllVisibleTooltip => 'Merge all visible layers';

  @override
  String get canvasBrushSliderToggleLabel => 'Details';

  @override
  String get canvasFingerRangeLabel => 'Range';

  @override
  String get canvasFingerStrengthLabel => 'Strength';

  @override
  String get helpMeshTransformTitle => 'Free Transform / Mesh Warp';

  @override
  String get helpMeshTransformDesc =>
      'A transform tool for the whole layer, opened from the Settings/Edit menu in the top-right of the canvas. Unlike transforming a selection, no selection is needed — drag corners or individual grid points with your finger for a freeform result. The control panel’s density slider can subdivide the mesh up to 10×10, and pinching two different points with two fingers at once gives an intuitive way to rotate or scale.';

  @override
  String get layerPanelBrightnessToAlphaLabel => 'Transparency from Brightness';

  @override
  String get layerPanelBrightnessToAlphaHint =>
      'Makes lighter areas more transparent. Colors stay the same but become translucent (the whole picture gets lighter, rather than the white background simply disappearing).';

  @override
  String get layerPanelBrightnessToAlphaColorButton => 'Color';

  @override
  String get layerPanelBrightnessToAlphaGrayButton => 'Gray';

  @override
  String get tipsRoughLayerRescueTitle =>
      'Drew line art on your rough sketch layer? Rescue it with “Transparency from Brightness”';

  @override
  String get tipsRoughLayerRescueDesc =>
      'Even if you accidentally drew your line art on top of your rough sketch layer, you can pull the line art back out without deleting anything. 1) Add a new layer and set its blend mode to Divide. 2) Pick up the sketch’s color with the eyedropper and fill that whole Divide layer with it (this fades the sketch). 3) Duplicate the Divide layer and the sketch disappears completely. 4) Use “Merge all visible layers” in the layer panel to flatten everything into one layer. 5) From that merged layer’s three-dot menu, choose “Transparency from Brightness (Gray)” — the white areas become transparent, leaving just the line art.';

  @override
  String get timelineEffectTypeMonochrome => 'Monochrome Filter';

  @override
  String get filterNameColorAdjust => 'Color Adjust';

  @override
  String get filterColorAdjustSaturationLabel => 'Saturation';

  @override
  String get filterColorAdjustBrightnessLabel => 'Brightness';

  @override
  String get filterColorAdjustContrastLabel => 'Contrast';

  @override
  String get filterColorAdjustValueLabel => 'Luminance';

  @override
  String get canvasColorAdjustTitle => 'Color Adjust';

  @override
  String get canvasColorAdjustAddToDrawFilter => 'Add to draw filters';

  @override
  String get canvasColorAdjustAddToEffectFilter => 'Add to effect filters';

  @override
  String canvasColorAdjustDrawFilterAdded(String name) {
    return 'Added “$name” to draw filters.';
  }

  @override
  String canvasColorAdjustEffectFilterAdded(String name) {
    return 'Added “$name” to effect filters on the timeline.';
  }

  @override
  String get canvasColorAdjustMenuTitle => 'Color Adjust';

  @override
  String get canvasEditMenuReferenceWindow => 'Reference Window';

  @override
  String get canvasEditMenuGroupView => 'View';

  @override
  String get canvasEditMenuGroupEdit => 'Edit';

  @override
  String get canvasEditMenuGroupAutomation => 'Automation and input';

  @override
  String get canvasEditMenuReferenceWindowSubtitle =>
      'Keep a reference image floating on top';

  @override
  String get referenceWindowTitle => 'Reference Window';

  @override
  String get referenceWindowSelectImageButton => 'Choose Image';

  @override
  String get referenceWindowClearImage => 'Remove image';

  @override
  String get referenceWindowResetView => 'Reset view';

  @override
  String get workspaceDockPanelSection => 'Panels open by default in PC Mode';

  @override
  String get workspaceDockPanelHint =>
      'In PC/DeX mode, checked panels can all be docked and shown at once (mobile always starts with all panels hidden to avoid accidental taps).';

  @override
  String get workspaceDockPanelBrush => 'Brush';

  @override
  String get workspaceDockPanelColorPicker => 'Color Picker';

  @override
  String get workspaceDockPanelLayer => 'Layers';

  @override
  String get workspaceDockPanelTone => 'Screentone';

  @override
  String get workspaceDockPanelStamp => 'Stamp';

  @override
  String get workspaceDockPanelPenSubTool => 'Pen';

  @override
  String get workspaceDockPanelBrushParams => 'Size & Opacity';

  @override
  String get workspaceDockPanelOnionSkin => 'Onion Skin';

  @override
  String get workspaceDockPanelRuler => 'Ruler';

  @override
  String get workspaceDockPanelFilter => 'Filter';

  @override
  String get workspaceDockPanelQuickTool => 'Quick Tool';

  @override
  String get workspaceDockPanelColorAdjust => 'Color Adjustment';

  @override
  String get workspaceDockPanelCanvasPreview => 'Navigator';

  @override
  String get workspaceDockPanelEraser => 'Eraser';

  @override
  String get workspaceDockPanelFill => 'Fill';

  @override
  String get workspaceDockPanelSelection => 'Selection';

  @override
  String get workspaceDockPanelTransform => 'Transform';

  @override
  String get workspaceDockPanelBlur => 'Blur & warp';

  @override
  String get workspaceDockPanelShape => 'Shape';

  @override
  String get workspaceDockPanelText => 'Text';

  @override
  String get workspacePcLayoutButton => 'PC layout settings';

  @override
  String get pcWorkspaceResizeGrip => 'Drag to resize';

  @override
  String get pcWorkspaceLayoutScreenTitle => 'PC layout settings';

  @override
  String get pcWorkspaceLayoutIntroHint =>
      'Adjust the order and width of panels when the canvas screen opens in PC mode (landscape + mouse/pen tablet connected).';

  @override
  String get pcWorkspaceLayoutToolOrderSection => 'Tool panel order';

  @override
  String get pcWorkspaceLayoutRightOrderSection => 'Layer panel etc. order';

  @override
  String get pcWorkspaceLayoutResetWidthButton => 'Reset width and height';

  @override
  String get pcWorkspaceLayoutResetOrderButton => 'Reset order to default';

  @override
  String get pcWorkspaceLayoutResetWorkspaceConfirmBody =>
      'This restores the default panel order, sizes, collapse settings, and panels that open by default.';

  @override
  String get pcWorkspaceLayoutResetSizeConfirmBody =>
      'This restores the default panel widths and heights.';

  @override
  String get pcWorkspaceLayoutResetOrderConfirmBody =>
      'This restores the default panel order.';

  @override
  String get canvasPreviewNavigatorTitle => 'Navigator';

  @override
  String get canvasEditMenuPreviewNavigator => 'Navigator';

  @override
  String get canvasEditMenuPreviewNavigatorSubtitle =>
      'Show a scaled-down overview (navigator)';

  @override
  String get filterNamePrism => 'Prism';

  @override
  String get filterNameThreshold => 'Threshold';

  @override
  String get filterMonochromeColorLabel => 'Monochrome color';

  @override
  String get filterThresholdLabel => 'Threshold';

  @override
  String get filterNameFisheye => 'Fisheye';

  @override
  String get filterFisheyeStrength => 'Distortion';

  @override
  String get filterNameChromaticAberration => 'Chromatic Aberration';

  @override
  String get filterChromaticAberrationStrength => 'Shift strength';

  @override
  String get filterNameLensDistortion => 'Lens Distortion';

  @override
  String get filterLensDistortionStrength =>
      'Lens strength (negative = concave, positive = convex)';

  @override
  String get filterLensDistortionOffsetX => 'Center fine-tune (horizontal)';

  @override
  String get filterNamePixelate => 'Pixel Art';

  @override
  String get filterNameAuroraHologram => 'Texture';

  @override
  String get filterAuroraHologramStrength => 'Strength';

  @override
  String get filterAuroraHologramBrightness => 'Brightness';

  @override
  String get filterAuroraHologramSaturation => 'Saturation';

  @override
  String get filterHologramKeepLines => 'Keep line art';

  @override
  String get filterHologramKeepLinesHint =>
      'Thin, near-black lines (line art drawn on the same layer) keep their color; only the surfaces take the texture.';

  @override
  String get filterHologramAutoRelief => 'Auto relief';

  @override
  String get filterHologramAutoReliefHint =>
      'Off: colors follow the drawing’s own light and dark, keeping its shading as it is. On: adds relief and shading automatically to match the shapes.';

  @override
  String get filterAuroraHologramPresetSilverHologram => 'Aurora Hologram';

  @override
  String get filterAuroraHologramPresetSilverFoil => 'Platinum Silver';

  @override
  String get filterAuroraHologramPresetSampledGold => 'Sampled Gold';

  @override
  String get filterAuroraHologramPresetLuminousPearl => 'Luminous Pearl';

  @override
  String get filterAuroraHologramPresetAuroraPastel => 'Aurora Pastel';

  @override
  String get filterAuroraHologramPresetDarkRainbow => 'Dark Rainbow';

  @override
  String get filterNameBackgroundBlend => 'Background Blend';

  @override
  String get filterBackgroundBlendDirection =>
      'Shadow/light direction (linked)';

  @override
  String get filterBackgroundBlendLength => 'Shadow/light length (linked)';

  @override
  String get filterBackgroundBlendBlur => 'Blur amount';

  @override
  String get filterPixelateBlockSize => 'Block size';

  @override
  String get filterPixelateDither => 'Dithering';

  @override
  String get filterPixelateDitherHint =>
      'Where no single color comes close, lays the allowed colors out in a regular pattern to look closer';

  @override
  String get filterPixelateModeBlock => 'Set block size';

  @override
  String get filterPixelateModeDots => 'Set dot count';

  @override
  String get filterPixelateDotsWide => 'Dots across';

  @override
  String get filterPixelateDotsHigh => 'Dots down';

  @override
  String filterPixelateDotsSummary(int wide, int high) {
    return '$wide × $high dots';
  }

  @override
  String get filterLensDistortionOffsetY => 'Center fine-tune (vertical)';

  @override
  String get filterLensDistortionNoMaskHint =>
      'Paint the area to turn into a lens (such as the lenses of a pair of glasses) on the canvas with “Pen” or “Bucket”. If there is a selection or a Selection layer, it starts from that area.';

  @override
  String get filterLensMaskTitle => 'Lens area';

  @override
  String get filterLensMaskPen => 'Pen';

  @override
  String get filterLensMaskEraser => 'Eraser';

  @override
  String get filterLensMaskBucket => 'Bucket';

  @override
  String get filterLensMaskBrushSize => 'Pen size';

  @override
  String get filterLensMaskClear => 'Clear area';

  @override
  String get filterSelectionOnlyHint => 'Applies only inside the selection';

  @override
  String get tipsStockingDenierTitle =>
      'Pantyhose and tights screentones get darker as the denier goes up';

  @override
  String get tipsStockingDenierDesc =>
      'In the screentone list, styles under 40 denier are called pantyhose and those of 40 denier or more are called tights. Denier is the thickness of the yarn. Every one has the same mesh spacing; a higher denier means thicker yarn, so the tone looks darker and shows less skin. At 20 denier the skin clearly shows through, while 80 denier looks like nearly opaque black tights. Pick the one that suits the character’s legs.';

  @override
  String get tipsFisheyeChromaticTitle =>
      'Use the fisheye and chromatic aberration filters for a lens-like distortion and fringing';

  @override
  String get tipsFisheyeChromaticDesc =>
      'The fisheye filter bulges the center of the frame and compresses the edges, recreating the curvature of a wide-angle or fisheye lens shot. The chromatic aberration filter shifts the RGB channels slightly to recreate the color fringing you’d get from a cheap lens. Both are available as draw filters (applied directly to a layer) and as effect filters (applied to a range on the timeline). The fisheye center can also be moved by dragging the + on the canvas.';

  @override
  String get tipsLensDistortionTitle =>
      'Recreate the distortion seen through glasses with the Lens Distortion filter';

  @override
  String get tipsLensDistortionDesc =>
      'Choose the Lens Distortion filter and paint the lens area (such as the lenses of a pair of glasses) on the canvas with the panel’s “Pen”, or tap an area enclosed by lines with “Bucket” — the filter’s local warp then applies only to that area. Remove overflow with “Eraser”; each stroke can be undone and redone one at a time. If there is a selection or a Selection layer, the area starts from it. The lens strength slider shrinks the area like a concave lens for negative values and magnifies it like a convex lens for positive values, and you can also fine-tune the center position. You can paint both lenses and apply the effect to both together. The painted area never appears in exports or the final artwork. It’s also handy for reproducing the look of scenery seen through a camera lens — try painting a wide area, such as the background, and using a mild strength.';

  @override
  String get tipsSphereShadingTitle =>
      'Give a round, solid look in one go with Sphere Shading';

  @override
  String get tipsSphereShadingDesc =>
      'The Sphere Shading filter lays the light color inside an elliptical light and the shadow color outside it, only where something is drawn. Move and resize the light with the sliders or by dragging the + (position) and the round handles (size) on the canvas, and soften the edge with Edge blur for a rounded, sphere-like shade. Each color has its own blend mode (for example Multiply for the shadow and Screen for the light); with “Both in one blend” a gradient from the shadow color to the light color goes on in a single blend mode such as Hard Light. A color can be transparent, which leaves that side as it is. If there is a selection or a painted selection layer, the shading goes only there.';

  @override
  String get tipsBackgroundBlendTitle =>
      'Fitting a character into a background';

  @override
  String get tipsBackgroundBlendDesc =>
      'To make a character you drew sit naturally in a background photo or painting, first apply the draw filter “Background Blend” to the character’s layer. It brings your colors within the background’s brightness and saturation and adds, in one go, the background’s overall color (Overlay), its light plus shadows in the color of the background’s own shadows (Hard Light), light bouncing up from below (Screen) and strong lights such as neon (Addition (Glow)). To go further, paint the large shadows first on a Multiply or Hard Light layer, and add reflections for each material (glass, metal) and light along the outline on Screen or Addition (Glow) layers. Keep the part you want seen (such as the face) bright and vivid and darken the surroundings a little with Vignette so it stands out. Finish by adjusting the overall color with Tone Curve or Levels.';

  @override
  String get tipsLineArtExtractionTitle =>
      'Extract line art by combining color adjust, threshold, and transparency from brightness';

  @override
  String get tipsLineArtExtractionDesc =>
      'Boost contrast with color adjust to make the lines stand out, then use the threshold filter to split the image into pure black and white — the lines separate cleanly from everything else. The threshold slider lets you fine-tune the line thickness and how faint or bold it looks. Finally, use “Transparency from Brightness (Gray)” from the layer’s three-dot menu to make the white areas (everything but the lines) transparent, leaving just the line art. Handy for pulling clean line art out of a photo or rough sketch.';

  @override
  String get tipsLineColorUsageTitle =>
      'Pick line-color mode by purpose for a better finish';

  @override
  String get tipsLineColorUsageDesc =>
      'To keep a part’s outline clear without making the line stand out, set “Line color” to “Color trace / blend with lines”. For parts used for shadows or highlights, choose “Same as fill”: the line follows the fill color instead of standing out as a darker line. Choose “Specified color” when you intentionally want a different line color.';

  @override
  String get tipsBlushAutofillTitle => 'Even soft blush can be autofilled';

  @override
  String get tipsBlushAutofillDesc =>
      'Set the line color to a specified, transparent color, and set the fill to a Radial (center→outer) gradient with the blush pink and transparent as its two colors — that layers just the cheek blush softly onto the skin. Adjust the blush’s opacity and its color-stop position to blend it in even more naturally.';

  @override
  String get autofillPartResetTraceButton => 'Reset to default';

  @override
  String get premiumScreenTitle => 'Premium';

  @override
  String get premiumComparisonPremium => 'Premium';

  @override
  String premiumRegisteredDateLabel(String date) {
    return 'Registered: $date';
  }

  @override
  String premiumNextRenewalDateLabel(String date) {
    return 'Next renewal: $date';
  }

  @override
  String get workspaceAppliedSnackbar => 'Workspace settings applied.';

  @override
  String get workspaceSaveAsButton => 'Save Workspace As / Overwrite';

  @override
  String get workspaceShareButton => 'Share Workspace';

  @override
  String get workspaceShareSelectTitle => 'Select a workspace to share';

  @override
  String workspaceShareFailedSnackbar(String error) {
    return 'Failed to share: $error';
  }

  @override
  String get workspaceImportFromFileButton => 'Import from file';

  @override
  String workspaceImportFailedSnackbar(String error) {
    return 'Failed to import: $error';
  }

  @override
  String get workspaceNameRequiredError => 'Please enter a name.';

  @override
  String get workspaceOverwriteSelectTitle => 'Select a workspace to overwrite';

  @override
  String get workspaceOverwriteConfirmTitle => 'Confirm overwrite';

  @override
  String workspaceOverwriteConfirmBody(String name) {
    return 'This will overwrite “$name” with the current settings. Its previous contents will be lost. Continue?';
  }

  @override
  String get workspaceOverwriteButton => 'Overwrite';

  @override
  String get splashCommunityButtonTitle => 'Work Plaza';

  @override
  String get splashCommunityButtonSubtitle => 'Browse posted works';

  @override
  String get splashCreateButton => 'Create an Animation';

  @override
  String get communitySampleBadge => 'Sample data';

  @override
  String get communityScreenTitle => 'Work Plaza';

  @override
  String get communityTabNew => 'New';

  @override
  String get communityTabRanking => 'Ranking';

  @override
  String get communityTabFavoriteAuthors => 'Following';

  @override
  String get communitySearchHint => 'Search by title or username';

  @override
  String get communitySearchClearTooltip => 'Clear search';

  @override
  String get communityEmptyState => 'No works to show';

  @override
  String get communityFilterNoResults => 'No works match your filters';

  @override
  String get communityClearFilters => 'Clear filters';

  @override
  String get communitySearchPendingHint =>
      'You haven’t searched for this yet. Press Search to update the results';

  @override
  String communitySearchNoResults(String query) {
    return 'No works matched “$query”';
  }

  @override
  String get communityTagSearchHint => 'Search by tag';

  @override
  String get communityAddTagButton => 'Add tag';

  @override
  String get communityAddTagDialogTitle => 'Add tag';

  @override
  String get communityAddTagDialogHint => 'Enter a tag name';

  @override
  String get communityTagLockTooltip => 'Lock this tag (creator only)';

  @override
  String get communityTagUnlockTooltip => 'Unlock this tag (creator only)';

  @override
  String get communityRemoveTagTooltip => 'Remove this tag';

  @override
  String get communityPostButton => 'Post';

  @override
  String get communityRankingPeriodAllTime => 'All-time';

  @override
  String get communityRankingPeriodYearly => 'Yearly';

  @override
  String get communityRankingPeriodMonthly => 'Monthly';

  @override
  String get communityRankingPeriodWeekly => 'Weekly';

  @override
  String get communityRankingPeriodDaily => 'Daily';

  @override
  String get communityRankingSortBookmarks => 'Bookmarks';

  @override
  String get communityRankingSortAscendingTooltip => 'Ascending (lowest first)';

  @override
  String get communityRankingSortDescendingTooltip =>
      'Descending (highest first)';

  @override
  String communityWorkDetailPostedLabel(String date) {
    return 'Posted $date';
  }

  @override
  String get communityWorkDetailViewOnYoutube => 'Watch on YouTube';

  @override
  String get communityWorkDetailViewOnYoutubeShort => 'YouTube';

  @override
  String get communityWorkDetailBookmarkAdd => 'Bookmark';

  @override
  String get communityWorkDetailBookmarkAddShort => 'Bookmark';

  @override
  String get communityWorkDetailBookmarkRemove => 'Bookmarked';

  @override
  String get communityWorkDetailBookmarkRemoveShort => 'Bookmarked';

  @override
  String get communityWorkDetailReportButton => 'Report';

  @override
  String get communityWorkDetailBlockButton => 'Block';

  @override
  String get communityVisibilityCardTitle => 'Visibility in the Work Plaza';

  @override
  String get communityVisibilityPublishedDesc =>
      'Visible: shown in the New tab and in this creator’s work list.';

  @override
  String get communityVisibilityHiddenDesc =>
      'Hidden: removed from the New and Ranking tabs and from this creator’s work list (independent of the YouTube-side visibility setting).';

  @override
  String get communityVisibilityHiddenBadge => 'Hidden';

  @override
  String get communityWorkDetailTitle => 'Work Details';

  @override
  String get communityWorkHiddenByFilterMessage =>
      'This work is hidden by your display filters';

  @override
  String get communityWorkHiddenByMuteMessage =>
      'This work is hidden because you muted this creator';

  @override
  String get communityBookmarkAddedMessage => 'You bookmarked this work';

  @override
  String get communityBookmarkRemovedMessage =>
      'You removed this work from your bookmarks';

  @override
  String get communityRecommendAddedMessage => 'You recommended this work';

  @override
  String get communityRecommendRemovedMessage =>
      'You removed your recommendation';

  @override
  String get communityEditFailed =>
      'Couldn’t save the change. Check your connection and try again.';

  @override
  String get communityEditSignInRequired =>
      'Sign in with your Google account to make this change';

  @override
  String get communityFloatingPreviewDetailButton => 'Details';

  @override
  String get communityFloatingPreviewResizeTooltip => 'Resize preview';

  @override
  String get communityFloatingPreviewMoveHint =>
      'Drag to move. Alt + arrow keys also move the preview.';

  @override
  String get communityFloatingPreviewCompactHint =>
      'Open Details to view this work.';

  @override
  String communityAuthorWorksCount(int count) {
    return '$count works';
  }

  @override
  String communityAuthorFollowerCount(int count) {
    return '$count followers';
  }

  @override
  String communityAuthorFollowingCount(int count) {
    return '$count following';
  }

  @override
  String get communityFollowNotificationsTooltip => 'Notifications';

  @override
  String get communityFollowNotificationsEmpty => 'No notifications';

  @override
  String get communityFollowNotificationsSignInRequired =>
      'Sign in with Google to see your Work Plaza notifications.';

  @override
  String get communityNoWorksMessage => 'No works';

  @override
  String get communityFavoriteAuthorFollow => 'Follow';

  @override
  String get communityFavoriteAuthorFollowing => 'Following';

  @override
  String get communityFavoriteAuthorsEmptyTitle =>
      'You’re not following any creators yet';

  @override
  String get communityFavoriteAuthorsEmptyBody =>
      'Follow a creator from their page to see their latest works here.';

  @override
  String get communityRepostCount => 'Recommendations';

  @override
  String get communityViewCount => 'Views';

  @override
  String get communityLikeCount => 'Likes';

  @override
  String get communityCommentCount => 'Comments';

  @override
  String get communityCountsFetching => 'Loading';

  @override
  String get communityRepostButton => 'Recommend';

  @override
  String get communityRepostButtonShort => 'Recommend';

  @override
  String get communityRepostedButton => 'Recommended';

  @override
  String get communityRepostedButtonShort => 'Recommended';

  @override
  String communityRepostedByBadge(String name) {
    return 'Recommended by $name';
  }

  @override
  String get communityAuthorSortPosted => 'Date posted';

  @override
  String get communityAuthorTabWorks => 'Works';

  @override
  String get communityAuthorTabBookmarks => 'Bookmarks';

  @override
  String get communityAuthorTabReposts => 'Recommendations';

  @override
  String get communityBookmarksHiddenMessage =>
      'Your bookmarked works have not loaded yet or are no longer public';

  @override
  String get communityBookmarksEmptyMessage => 'No bookmarked works';

  @override
  String get communityShortsBadge => 'Portrait';

  @override
  String get communityLandscapeBadge => 'Landscape';

  @override
  String get communityShowPortraitWorks => 'See portrait works';

  @override
  String get communityShowLandscapeWorks => 'See landscape works';

  @override
  String get communityNoPortraitWorksHere => 'No portrait works in this list';

  @override
  String get communityNoLandscapeWorksHere => 'No landscape works in this list';

  @override
  String get communityVideoTypeFilterTooltip => 'Filter by video type';

  @override
  String get communityVideoTypeFilterAll => 'All';

  @override
  String get communityVideoTypeFilterShortOnly => 'Portrait only';

  @override
  String get communityVideoTypeFilterLongOnly => 'Landscape only';

  @override
  String get communityShortsModeExitTooltip => 'Exit portrait mode';

  @override
  String get communityShortsPrevious => 'Previous work';

  @override
  String get communityShortsNext => 'Next work';

  @override
  String get pixelColorModeLabel => 'Color mode';

  @override
  String get pixelColorModeNone => 'Don’t limit colors';

  @override
  String get pixelColorModePalette => 'Choose from palette';

  @override
  String get pixelColorModeExplicit => 'Specify colors';

  @override
  String get pixelColorModeCount => 'Specify color count';

  @override
  String get pixelColorChipDeleteTooltip => 'Remove this color';

  @override
  String get pixelColorChipAddButton => 'Add color';

  @override
  String get pixelArtPaletteNameRequiredError => 'Please enter a palette name';

  @override
  String get pixelArtPaletteEditTitle => 'Edit palette';

  @override
  String get pixelArtPaletteAddTitle => 'Add palette';

  @override
  String get pixelArtPaletteNameLabel => 'Palette name';

  @override
  String get pixelArtPalettePickerTitle => 'Choose a palette';

  @override
  String get pixelArtPalettePickerEmpty =>
      'No saved palettes yet. Tap “Add” to create one.';

  @override
  String get pixelArtPalettePickerApplyButton => 'Apply';

  @override
  String get storageScreenTitle => 'Free up space';

  @override
  String get storageDeviceChartTitle => 'Device storage';

  @override
  String get storageBreakdownChartTitle => 'NIARIM breakdown';

  @override
  String get storageActionsTitle => 'Clean up';

  @override
  String get storageCalculating => 'Calculating…';

  @override
  String get storageBreakdownLoadFailed => 'Could not calculate the breakdown';

  @override
  String get storageBreakdownIncomplete =>
      'Some data could not be read, so the totals may be lower than the actual usage';

  @override
  String get storageBreakdownEmpty =>
      'No data yet. When you create a project, the breakdown appears here.';

  @override
  String get storageDeviceSpaceUnavailable => 'Could not check device storage';

  @override
  String get storageCategoryNiarimTotal => 'NIARIM';

  @override
  String get storageCategoryOtherApps => 'Other';

  @override
  String get storageCategoryFree => 'Free space';

  @override
  String get storageCategoryMaterials => 'Materials';

  @override
  String get storageCategoryProjectData => 'Project data';

  @override
  String get storageCategoryExports => 'Exported files';

  @override
  String get storageCategoryCustomAssets => 'Custom assets and voice models';

  @override
  String get storageCategoryCache => 'Cache';

  @override
  String get storageCategoryTrash => 'Trash';

  @override
  String get storageClearCacheButton => 'Clear cache';

  @override
  String get storageRemoveUnusedMaterialsButton =>
      'Remove unused materials (all projects)';

  @override
  String storageRemoveUnusedMaterialsConfirmBody(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unused materials',
      one: '$count unused material',
    );
    return 'Delete $_temp0 ($size)? This can’t be undone.';
  }

  @override
  String get storageNoUnusedMaterials => 'There are no unused materials.';

  @override
  String get storageEmptyTrashButton => 'Empty trash';

  @override
  String storageEmptyTrashKeptUnreadFolders(String retry) {
    return 'The trash was not emptied. Folders with projects that could not be loaded can’t be deleted until they load. Press “$retry” on Home to load them again.';
  }

  @override
  String get storageOrganizeProjectsButton => 'Organize projects';

  @override
  String get storageEraseAllButton => 'Erase all data (reset)';

  @override
  String storageClearCacheDoneSnackbar(String size) {
    return 'Cleared $size of cache';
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
  String get storageEraseAllConfirmTitle => 'Erase all data?';

  @override
  String get storageEraseAllConfirmBody =>
      'NIARIM returns to how it was when first installed and restarts from the start screen. This cannot be undone.';

  @override
  String get storageEraseAllErasedTitle => 'Erased';

  @override
  String get storageEraseAllErasedItems =>
      'Projects and materials (including Trash, saves and autosaves)\nExported files\nYour brushes, screentones, stamps, palettes, themes, fonts and automations\nAll settings (you are also signed out of Google)';

  @override
  String get storageEraseAllKeptTitle => 'Kept';

  @override
  String get storageEraseAllKeptItems =>
      'Opals, missions and your Premium plan (kept with your Google account; sign in with the same account to get them back)\nWorks posted to the Work Plaza\nFiles shared to other apps, and older exports in shared folders';

  @override
  String get storageEraseAllConfirmWord => 'DELETE';

  @override
  String storageEraseAllConfirmPrompt(String word) {
    return 'To confirm, type $word';
  }

  @override
  String get storageEraseAllInProgress => 'Erasing all data…';

  @override
  String get storageEraseAllDoneSnackbar =>
      'All data erased. Please restart the app.';

  @override
  String get homeDrawerStorage => 'Free up space';

  @override
  String get helpStorageTitle => 'Free up space';

  @override
  String get helpStorageDesc =>
      'See how much storage NIARIM is using on your device, and a breakdown of what’s inside NIARIM (projects, materials, exported files, custom brushes/screentones/stamps/fonts, cache, and trash) as pie charts. Clear the cache, bulk-remove unused materials across all projects, empty the trash, organize projects, or erase all data (reset).';

  @override
  String get helpWidgetSettingsTitle => 'Home screen widgets';

  @override
  String get helpWidgetSettingsDesc =>
      'Settings for the three widget types you can place on your phone’s home screen: Launch screen, Create an Animation, and Work Plaza. Widgets themselves are added by long-pressing the home screen, not from inside the app. For each widget, choose its look: “Match the app theme”, “Pick a color”, or “Choose a work”. “Pick a color” lets you set the background color and the text and icon color. “Choose a work” uses the same sort, display mode, search, and favorites filter as the project list tab, then lets you pick the exact frame to show in a preview with playback controls. Home screen widgets are an Android feature and are not available in the Windows version.';

  @override
  String get colorPickerImportPaletteTooltip => 'Import palette';

  @override
  String get colorPickerSharePaletteTooltip => 'Share';

  @override
  String get colorPickerShareViaFile => 'Share as file';

  @override
  String colorPickerShareFailedSnackbar(String error) {
    return 'Failed to share: $error';
  }

  @override
  String get colorPickerShareViaQr => 'Share as QR code';

  @override
  String get qrShareTooLargeHint =>
      'Assets with images or settings too large for a QR code must be shared as files.';

  @override
  String get colorPickerImportViaFile => 'Choose a file';

  @override
  String colorPickerImportFailedSnackbar(String error) {
    return 'Failed to import: $error';
  }

  @override
  String get colorPickerImportViaQr => 'Paste QR code text';

  @override
  String get qrImportFailedError =>
      'Failed to import. Please check that the text is correct.';

  @override
  String get qrImportHint =>
      'Scan the QR code shown on the other device with a standard camera app, then paste the copied text here.';

  @override
  String get qrImportFieldHint => 'Paste the scanned text';

  @override
  String get qrImportPasteButton => 'Paste from clipboard';

  @override
  String get qrImportSubmitButton => 'Import';

  @override
  String get qrShareHint =>
      'Scan this QR code with a standard camera app to copy the text. On the other device, use “Import” to paste the copied text.';

  @override
  String get qrShareCopiedSnackbar => 'Text copied';

  @override
  String get qrShareCopyButton => 'Copy text';

  @override
  String get toolbarItemBlur => 'Gaussian blur';

  @override
  String get toolbarItemMosaic => 'Mosaic';

  @override
  String get toolbarFingerSubtoolWarp => 'Warp';

  @override
  String get brushSettingsEdgeJitterTitle => 'Edge jitter';

  @override
  String get filterNameInkPool => 'Ink Pooling';

  @override
  String get filterInkPoolColor => 'Color';

  @override
  String get filterInkPoolRange => 'Range';

  @override
  String get filterInkPoolCenterWidth => 'Center width';

  @override
  String get filterInkPoolMaxAngle => 'Max angle';

  @override
  String get filterInkPoolMaxAngleHint =>
      'Ink pools inside corners where lines meet at this angle or less (90° takes acute and right angles; 180° takes obtuse ones too).';

  @override
  String filterInkPoolLayerNameSuffix(String name) {
    return '$name (Ink Pooling)';
  }

  @override
  String get filterCanvasEyedropperTooltip => 'Pick color from canvas';

  @override
  String get filterInkPoolEyedropperHint =>
      'Tap the canvas to choose the ink pooling color';

  @override
  String get filterOutlineEyedropperHint =>
      'Tap the canvas to choose the outline color';

  @override
  String get filterNameAutoLineart => 'Auto line art';

  @override
  String get filterAutoLineartRoughWidth => 'Rough line width';

  @override
  String get filterAutoLineartOutputWidth => 'Line art width';

  @override
  String get filterAutoLineartTaperLength => 'Taper length';

  @override
  String get filterAutoLineartTaper => 'Taper the ends';

  @override
  String get filterAutoLineartSmoothing => 'Smoothing';

  @override
  String filterAutoLineartLayerNameSuffix(String name) {
    return '$name (Auto line art)';
  }

  @override
  String get customAutomationTitle => 'Automations';

  @override
  String get customAutomationAdd => 'Add automation';

  @override
  String get customAutomationNewTitle => 'New automation';

  @override
  String get customAutomationNameLabel => 'Name';

  @override
  String get customAutomationStartRecording => 'Start recording';

  @override
  String get customAutomationStopRecording => 'Stop recording';

  @override
  String get customAutomationRunConfirmTitle => 'Run this automation?';

  @override
  String get customAutomationCurrentFrame => 'Run on the current frame';

  @override
  String get customAutomationAllFrames => 'Run on all frames';

  @override
  String get customAutomationYes => 'Yes';

  @override
  String get customAutomationNo => 'No';

  @override
  String get customAutomationRenameTitle => 'Rename';

  @override
  String get customAutomationDeleteTitle => 'Delete this automation?';

  @override
  String get customAutomationImport => 'Import automation';

  @override
  String get customAutomationExport => 'Share / export automation';

  @override
  String get customAutomationRerecord => 'Re-record';

  @override
  String get customAutomationImportInvalid =>
      'This automation file cannot be imported';

  @override
  String get customAutomationEmpty => 'No recorded automations';

  @override
  String customAutomationStepCount(int count) {
    return '$count steps';
  }

  @override
  String get customAutomationStopConfirmTitle =>
      'Stop registering this automation?';

  @override
  String get customAutomationStopConfirmContinue => 'Continue';

  @override
  String get customAutomationReviewHint =>
      'Reorder or delete steps before saving';

  @override
  String get customAutomationNoRecordedSteps => 'No actions were recorded';

  @override
  String get customAutomationCanvasStep => 'Canvas action';

  @override
  String get customAutomationTimelineStep => 'Timeline action';

  @override
  String get customAutomationBackToRecording => 'Back to recording';

  @override
  String get customAutomationStopConfirmStop => 'Stop';

  @override
  String get filterNameVhsNoise => 'VHS Noise';

  @override
  String get filterNameMosaic => 'Mosaic';

  @override
  String get filterNameGenericNoise => 'Noise';

  @override
  String get filterVhsNoiseStrength => 'Noise';

  @override
  String get filterVhsScanlineStrength => 'Scanlines';

  @override
  String get filterVhsColorBleed => 'Color bleed';

  @override
  String get filterVhsTracking => 'Tracking';

  @override
  String get timelineEffectTypeVhsNoise => 'VHS Noise';

  @override
  String get customAutomationSpecifiedFrames => 'Run on specified frames';

  @override
  String get customAutomationFrameFrom => 'From frame';

  @override
  String get customAutomationFrameTo => 'To frame';

  @override
  String get customAutomationFrameRangeInvalid => 'Enter a valid frame range.';

  @override
  String get customAutomationRunAction => 'Run';

  @override
  String get customAutomationFavoriteAction => 'Add to favorites';

  @override
  String get customAutomationUnfavoriteAction => 'Remove from favorites';

  @override
  String get brushSettingsStrokeSection => 'Stroke feel';

  @override
  String get brushSettingsEffectsSection => 'Outline, fold and repeat';

  @override
  String get brushSettingsPressureOnSection => 'Pressure ON';

  @override
  String get brushSettingsPressureOffSection => 'Pressure OFF';

  @override
  String get brushSettingsWeakPressureLabel => 'Weak';

  @override
  String get brushSettingsStrongPressureLabel => 'Strong';

  @override
  String get helpCustomAutomationTitle =>
      'Custom Automations (Action Recording)';

  @override
  String get helpCustomAutomationDesc =>
      'Record supported actions on the canvas or timeline as a named sequence that you can run again. Add a new item from Automations to start recording, then reorder or remove steps on the review screen before saving. You can rename, re-record, delete, filter to favorites, export, and import saved automations as JSON files. For a canvas-only automation recorded entirely within one frame, you can run it on the current frame, a specified frame range, or all frames. Frame-range choices are not shown for timeline automations or recordings that span multiple frames. Recording and running a saved automation require Premium or an active automation benefit. When the benefit expires, saved automations remain, but running them again requires an active benefit.';

  @override
  String get tipsOfficialAutomationPresetsTitle =>
      'Tune the official automation presets to your artwork';

  @override
  String get tipsOfficialAutomationPresetsDesc =>
      'The official presets are “Line Art (Digital)”, which runs everything from Auto Line Art to Ink Pooling; “Line Art Extraction (Analog)”, which runs Color Adjust → Threshold → Transparency from Brightness in that order; and “Line Art Color Trace”, which brings the fill colors beneath the line art into the lines, then uses blur, duplicate, merge and a color-trace adjustment to blend each line into a color deeper than the fill next to it. In the review screen, you can reorder or remove steps, and re-recording a preset lets you add actions. Export its settings before editing so you can safely return to the original state. The official presets are automations too, so running or editing them requires Premium or an active automation benefit.';

  @override
  String get tipsTexturePrismVhsTitle =>
      'Try Texture, Prism, and VHS on duplicate layers';

  @override
  String get tipsTexturePrismVhsDesc =>
      'Texture Filter starts from Aurora Hologram, Sampled Gold, Platinum Silver, Luminous Pearl, Aurora Pastel, or Dark Rainbow, then lets you tune brightness and saturation. Prism creates a band of light with blur and rainbow direction, while VHS Noise combines noise, saturation, brightness, and contrast for an aged-tape look. Trying each on a duplicate layer makes comparison easy; favorite the settings you like for faster reuse. Texture’s Auto relief is off by default, so colors follow the drawing’s own light and dark and its shading stays as drawn; turn it on to add relief and shading automatically to match the shapes.';

  @override
  String get customAutomationExecutionFailed =>
      'Automation could not finish. Check its settings and target layer.';

  @override
  String get brushLateralRepeat => 'Lateral repeat';

  @override
  String get brushLateralRepeatCount => 'Repeat count';

  @override
  String get brushLateralRepeatSpacing => 'Lateral spacing';

  @override
  String get brushOutline => 'Outline';

  @override
  String get brushOutlineWidth => 'Outline width';

  @override
  String get brushOutlineColor => 'Outline color';

  @override
  String get brushOutlineColorPicker => 'Color picker';

  @override
  String get brushOutlineEyedropper => 'Eyedropper';

  @override
  String get brushOutlineKeepOverlap => 'Keep overlaps';

  @override
  String get brushOutlineKeepOverlapHelp =>
      'On: outlines are drawn where strokes overlap, too. Off: overlapping strokes merge; where they overlap, neither outlines nor fold lines are drawn, and only the outside of the combined shape is outlined.';

  @override
  String get brushOutlineAccent => 'Weight variation';

  @override
  String get brushOutlineAccentWidth => 'Outline width at the apex';

  @override
  String get brushOutlineAccentHelp =>
      'Thickens the outline toward the apex of each curve in the stroke: it keeps the outline width where the curve begins and ends, and gradually reaches this width at the apex (pressure and taper never change the outline’s width, so this is how the outline gets its own variation). Applied when you lift the pen.';

  @override
  String get brushFold => 'Fold mode';

  @override
  String get brushFoldCurveStart => 'Fold line curve start';

  @override
  String get brushFoldLength => 'Fold length';

  @override
  String get brushFoldMode => 'Fold type';

  @override
  String get brushFoldModeWaveTopView => 'Wave (top view)';

  @override
  String get brushFoldModeWaveLowAngle => 'Wave (low angle)';

  @override
  String get brushFoldModeCurlRight => 'Right curl';

  @override
  String get brushFoldModeCurlLeft => 'Left curl';

  @override
  String get brushFoldModeCrescent => 'Crescent curl';

  @override
  String get helpBrushFoldTitle => 'Brush folds';

  @override
  String get helpBrushFoldDesc =>
      'Turn on Outline in the brush settings to use Fold mode. With it off, the brush draws exactly like the normal outline pen. With it on, the outline pen’s own line folds and curls along the direction and bends of the stroke you draw; it does not generate waves automatically. At each bend, a fold line branches from the inner edge, curves and fades out. A stroke that keeps turning the same way gets a subtler fold line every 270°. There are five fold types. Wave (top view) brings the earlier part of the stroke forward, and Wave (low angle) the later part. Right curl decides front and back as if rolling to the right of the drawing direction, and Left curl to the left; they follow the stroke, not the screen. Crescent curl follows the C-shaped curves you draw to form connected crescents. Fold length sets the length of the fold line (it scales with the brush size), Fold angle sets how strongly it follows the stroke’s curve (50% follows it naturally), and Fold line curve start sets how thick the material looks (at 0% it curves right from where it branches). On the outline pen, pressure and Taper (entry and exit) change only the overall shape, outline included; the outline keeps its width and the color never gets lighter. Turn off Keep overlaps under Outline to merge overlapping strokes: their joins are not outlined and no fold lines are drawn where they overlap, only the outside of the combined shape is outlined. Turn on Weight variation under Outline to thicken the outline toward the apex of each curve: it keeps the outline width where the curve begins and ends and gradually reaches the Outline width at the apex (applied when you lift the pen).';

  @override
  String get tipsBrushFoldTitle =>
      'Choose which part of a hair fold appears in front';

  @override
  String get tipsBrushFoldDesc =>
      'Turn on Outline and Fold mode, then try a gentle S-shaped stroke with the default settings. Choose Wave (top view) to bring the earlier part of the stroke forward, or Wave (low angle) for the later part. To show a strand rolling in, compare Right curl, which rolls to the right of the drawing direction, with Left curl, which rolls to the left. When drawing a series of C-shaped curves, use Crescent curl to shape their connected crescents. Every type uses the bends you draw; a straight stroke does not become a wave automatically. If the fold lines are too short, raise Fold length; if they do not bend enough, raise Fold angle; to make hair or ribbon look thinner, raise Fold line curve start. Turn Fold mode off to return to a normal stroke.';

  @override
  String get tipsFourPanelBrushTitle =>
      'Use the Four-panel Manga brush with the Line Ruler';

  @override
  String get tipsFourPanelBrushDesc =>
      'The Four-panel Manga brush places thin square frames along the stroke. Brush size controls both the frame size and the gap. Turn on the Line Ruler to draw straight horizontal or vertical rows.';

  @override
  String get canvasSelectionReferenceWorkingLayer => 'Working layer only';

  @override
  String get canvasSelectionReferenceVisibleLayers => 'All visible layers';

  @override
  String get brushTipSettingsTitle => 'Brush tip and images';

  @override
  String get brushTipShapeLabel => 'Tip shape';

  @override
  String get brushTipRound => 'Round';

  @override
  String get brushTipSquare => 'Hollow square';

  @override
  String get brushTipHexagon => 'Hexagon';

  @override
  String get brushTipChain => 'Chain link';

  @override
  String get brushTipBallChain => 'Ball chain';

  @override
  String get brushTipRelativeSpacing => 'Scale spacing with size';

  @override
  String get brushTipSpacingRatio => 'Spacing / size';

  @override
  String get brushChainAspect => 'Link aspect ratio';

  @override
  String get brushChainThickness => 'Link thickness';

  @override
  String get brushNibFlat => 'Flat nib';

  @override
  String get brushNibAngle => 'Nib angle';

  @override
  String get brushImagesAdd => 'Add images';

  @override
  String get brushImageInkLabel => 'Image ink source';

  @override
  String get brushImageInkDark => 'Dark pixels';

  @override
  String get brushImageInkLight => 'Light pixels';

  @override
  String get brushImageInkAlpha => 'Opaque pixels';

  @override
  String get brushImageInkHelp =>
      'Draw the selected image regions in the current color. Add multiple images to switch the tip between strokes.';

  @override
  String get brushImageOrderLabel => 'Image selection';

  @override
  String get brushImageOrderRandom => 'Random';

  @override
  String get brushImageOrderSequential => 'In order';

  @override
  String get brushImageOrderRandomPerStamp => 'Random for each dab';

  @override
  String get brushImageMoveUp => 'Move up';

  @override
  String get brushImageMoveDown => 'Move down';

  @override
  String get brushImageRemove => 'Remove image';

  @override
  String get filterNoiseStyle => 'Noise style';

  @override
  String get filterNoiseColor => 'Color noise';

  @override
  String get filterNoiseSeed => 'Pattern seed';

  @override
  String get communityContentFilterTitle => 'Display filters';

  @override
  String get communityNotificationSettingsTitle => 'Notification settings';

  @override
  String get communityHideGenerativeAiImageVideo =>
      'Hide works containing generative-AI images or video';

  @override
  String get communityMutedWords => 'Hidden title words';

  @override
  String get communityMutedWordsHint =>
      'Hides works whose titles contain these words (not creator names or tags). Add and edit each word separately.';

  @override
  String get communityMutedTags => 'Hidden tags';

  @override
  String get communityMutedTagsHint =>
      'Hides works with matching Work Plaza tags. Add each tag separately; no # is needed.';

  @override
  String get communityMuteAddNew => 'Add new';

  @override
  String get communityScrollToTop => 'Scroll to top';

  @override
  String get communityPostPeriodTitle => 'Date posted';

  @override
  String get communityDurationFilterTitle => 'Video duration';

  @override
  String get communitySavedSearches => 'Saved searches';

  @override
  String get communitySignInPromptTitle => 'Sign in with Google';

  @override
  String get communitySignInPromptBody =>
      'A linked Google account is required to post and manage works, follow creators, bookmark works, and report content.';

  @override
  String get communitySignInPromptConnect => 'Connect Google account';

  @override
  String get communitySignInUnavailable =>
      'Google sign-in isn’t available, so linking can’t start.';

  @override
  String get communitySaveSearch => 'Save current search';

  @override
  String get communitySavedSearchName => 'Search name';

  @override
  String get communitySavedSearchLimit => 'You can save up to 10 searches';

  @override
  String get communitySavedSearchEmpty => 'No saved searches';

  @override
  String get communityDurationAny => 'Any duration';

  @override
  String get communityDurationUpTo => 'Up to N minutes (slider)';

  @override
  String get communityDurationRange => 'Between N and N minutes (numbers)';

  @override
  String communityDurationUpToMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes or less',
      one: '$count minute or less',
    );
    return '$_temp0';
  }

  @override
  String get communityDurationMinimum => 'Min. minutes';

  @override
  String get communityDurationMaximum => 'Max. minutes';

  @override
  String get communityTagExactMatch =>
      'Exact match for search terms (off for partial match)';

  @override
  String get communityMinimumViews => 'Views';

  @override
  String get communityMinimumBookmarks => 'Bookmarks';

  @override
  String get communityPostPeriodAll => 'Any time';

  @override
  String get communityPostPeriodToday => 'Today';

  @override
  String get communityPostPeriodWeek => 'This week';

  @override
  String get communityPostPeriodMonth => 'This month';

  @override
  String get communityPostPeriodYear => 'This year';

  @override
  String get communityPostPeriodCustom => 'Custom range';

  @override
  String get communityPostPeriodChooseRange => 'Select date range';

  @override
  String get communityMutedAuthors => 'Muted creators';

  @override
  String get communityMutedAuthorsEmpty => 'No muted creators';

  @override
  String get communityUnmuteAuthor => 'Unmute creator';

  @override
  String get communityMyWorksManagementHeading => 'Manage works';

  @override
  String get communityWorkTagsTitle => 'Work tags';

  @override
  String get communityWorkTagsHint =>
      'Add, edit, or remove tags. Locking prevents others from changing a tag. Unlock before editing or removing it.';

  @override
  String get communityWorkEditTag => 'Edit tag';

  @override
  String get communityWorkTagChangeFailed => 'The tag could not be changed';

  @override
  String get communityWorkTagNgWordsTitle => 'Blocked tag words';

  @override
  String communityWorkTagNgWordsHint(int max) {
    return 'No one, including you, can add a tag containing a registered word to this work, or rename a tag into one. Registering a word also removes matching tags already on the work, locked ones included. Only you can see this list. Up to $max words per work.';
  }

  @override
  String get communityWorkTagNgWordsEmpty => 'No blocked words';

  @override
  String get communityAddTagNgWordButton => 'Add a blocked word';

  @override
  String get communityAddTagNgWordDialogTitle => 'Add a blocked word';

  @override
  String get communityAddTagNgWordDialogHint =>
      'Enter a word you do not want in tags';

  @override
  String get communityRemoveTagNgWordTooltip => 'Remove blocked word';

  @override
  String get communityRemoveTagNgWordConfirm => 'Remove this blocked word?';

  @override
  String get communityWorkTagNgWordChangeFailed =>
      'The blocked word could not be changed';

  @override
  String get communityErrorTagNgWordBlocked =>
      'That tag cannot be used on this work. Please choose a different tag.';

  @override
  String get communityErrorOperatorNgBlocked =>
      'This contains wording that cannot be used. Please change it.';

  @override
  String communityErrorTagNgWordLimitExceeded(int max) {
    return 'A work can have up to $max blocked tag words.';
  }

  @override
  String get communityContainsGenerativeAiImageVideo =>
      'Contains generative-AI images or video';

  @override
  String get communityContainsGenerativeAiImageVideoHelp =>
      'Turn this on when generative AI was used to create images or video in the work. Voice-synthesis software is not covered by this setting.';

  @override
  String get communityAiImageVideoUpdateFailed =>
      'Couldn’t change “Contains generative-AI images or video”. Check your connection and try again.';

  @override
  String get communityRetry => 'Retry';

  @override
  String get communityPlazaLoading => 'Loading works…';

  @override
  String get communityPlazaLoadFailedTitle => 'Could not load works';

  @override
  String get communityPlazaLoadFailedBody =>
      'Check your connection and try again.';

  @override
  String get communityPlazaEmptyTitle => 'No works yet';

  @override
  String get communityPlazaEmptyBody =>
      'Animations made with NIARIM appear here once they are posted.';

  @override
  String get communityReloadTooltip => 'Reload';

  @override
  String get communityGoogleSignInNotConfigured =>
      'No Google account is connected';

  @override
  String get communityGoogleAccountBusy =>
      'Another Google account action is in progress. Try again when it finishes.';

  @override
  String get communityMyWorksTitle => 'My Posts';

  @override
  String get communityMyWorksViewAuthorPage => 'View my public works page';

  @override
  String get communityMyWorksAccountRequired =>
      'Connect your Google account to view your works page';

  @override
  String get communityMyWorksSettingsTitle => 'Work settings';

  @override
  String get communityMyWorksPublishInNiarim => 'Show in the Work Plaza';

  @override
  String get communityMyWorksOpenYoutubeStudio =>
      'Manage video in YouTube Studio';

  @override
  String get communityMyWorksYoutubeStudioHelp =>
      'Change the YouTube title, description, visibility, thumbnail and more in “YouTube video settings”. Delete the video or change other settings in YouTube Studio. YouTube visibility is separate from visibility in the Work Plaza. However, if you delete the video or make it private on YouTube, the work also stops appearing in the Work Plaza (usually within a day when changed in YouTube Studio). A work that is visible in the Work Plaza appears there again once you set the video back to public or unlisted on YouTube. If you delete on YouTube the video of a work that is visible in the Work Plaza, the work is also deleted from the Work Plaza within a few days. Deleted works cannot be restored. To take a work off the Work Plaza, turn off “Show in the Work Plaza”.';

  @override
  String get communityWorkYoutubeSettingsTitle => 'YouTube video settings';

  @override
  String get communityWorkYoutubeSettingsRowHelp =>
      'Change the YouTube title, description, visibility, thumbnail and more.';

  @override
  String get communityWorkYoutubeSettingsNoPermission =>
      'You can’t change this video’s settings. Sign in with the Google account you posted with, and allow editing of YouTube videos on Google’s screen.';

  @override
  String get communityWorkYoutubeSettingsNotFound =>
      'This video can’t be found on YouTube. Check that you’re signed in with the Google account you posted with.';

  @override
  String get communityWorkYoutubeSettingsRejected =>
      'YouTube didn’t accept these settings. Check the title, description and release time.';

  @override
  String communityWorkYoutubeSettingsQuota(String date, String time) {
    return 'You can’t change YouTube settings any more today. You can change them again from $time on $date.';
  }

  @override
  String get communityWorkYoutubeSettingsLoadFailed =>
      'The video’s settings couldn’t be loaded from YouTube.';

  @override
  String get communityWorkYoutubeSettingsSaveFailed =>
      'The settings couldn’t be saved to YouTube. Try again.';

  @override
  String get communityWorkYoutubeSettingsSaved =>
      'YouTube video settings saved';

  @override
  String get communityWorkYoutubeSettingsSavedLater =>
      'YouTube video settings saved. The Work Plaza will reflect them within a day.';

  @override
  String get communityWorkYoutubeSettingsThumbnailFailed =>
      'The video settings were saved, but the thumbnail couldn’t be changed.';

  @override
  String get communityWorkYoutubeSettingsScheduleOnlyPrivate =>
      'A release time can be set only for a private video that has never been published on YouTube.';

  @override
  String get communityWorkYoutubeSettingsThumbnailNote =>
      'When you save, the chosen image becomes the YouTube thumbnail.';

  @override
  String get communityMyWorksYoutubeOpenFailed =>
      'Could not open YouTube Studio';

  @override
  String communityMyWorksOperationFailed(String reason) {
    return 'Operation failed: $reason';
  }

  @override
  String get communityMyWorksBulkPublish => 'Show selected';

  @override
  String get communityMyWorksBulkHide => 'Hide selected';

  @override
  String communityMyWorksBulkResult(int success, int failed) {
    return 'Changed: $success / Failed: $failed';
  }

  @override
  String get communityMyWorksAccountNotConnected =>
      'No Google account connected';

  @override
  String get communityMyWorksAddAccount => 'Connect Google account';

  @override
  String get communityMyWorksSwitchAccount => 'Switch or add a Google account';

  @override
  String get communityMyWorksLoading => 'Loading your posts…';

  @override
  String communityMyWorksLoadFailed(String reason) {
    return 'Couldn’t load your posts. $reason';
  }

  @override
  String communityAccountSwitchFailed(String reason) {
    return 'Couldn’t switch Google accounts. $reason';
  }

  @override
  String communitySignInFailed(String reason) {
    return 'Couldn’t sign in with your Google account. $reason';
  }

  @override
  String get communityMyWorksDeletedCannotPublish =>
      'A video deleted from YouTube can’t be made visible in the Work Plaza again';

  @override
  String get communityMyWorksStatusDeletedOnYoutube =>
      'Deleted from YouTube • Can’t be made visible again';

  @override
  String get communityMyWorksStatusGoneOnYoutube =>
      'Not found on YouTube • Leaves the Work Plaza in a few days';

  @override
  String get communityMyWorksGoneOnYoutubeNotice =>
      'This video can’t be found on YouTube. The work will leave the Work Plaza in a few days.';

  @override
  String get communityMyWorksStatusYoutubePrivate =>
      'Visible in the Work Plaza • Temporarily hidden because the YouTube video is private';

  @override
  String get communityMyWorksStatusHiddenYoutubePrivate =>
      'Hidden in the Work Plaza • Also private on YouTube';

  @override
  String get communityVisibilityPublishedBadge => 'Visible';

  @override
  String communityYoutubeVideoIdLabel(String videoId) {
    return 'YouTube video ID: $videoId';
  }

  @override
  String get communityPostTitleLabel => 'Title';

  @override
  String get communityPostPickVideo => 'Choose a video';

  @override
  String get communityPostVideoHint =>
      'Choose a video you exported to Works. A project that isn’t a video yet, including a shared project, can be exported from here.';

  @override
  String get communityPostChooseVideoTitle => 'Choose the video to post';

  @override
  String get communityPostExportedVideosHeading => 'Videos in Works';

  @override
  String get communityPostNoExportedVideos =>
      'There are no videos in Works. Use “Export a project as a video” and the video appears here.';

  @override
  String get communityPostExportProject => 'Export a project as a video';

  @override
  String get communityPostExportProjectDesc =>
      'The exported video also stays in Works';

  @override
  String get communityPostChooseProjectTitle => 'Choose a project to export';

  @override
  String get communityPostNoProjects => 'There are no projects';

  @override
  String get exportUseForPost => 'Post this video';

  @override
  String get exportForPostNote =>
      'You can post the exported video right away. GIF can’t be uploaded to YouTube, so it isn’t offered here.';

  @override
  String get communityPostOrientationDetected =>
      'Set automatically from the video’s aspect ratio';

  @override
  String get communityOrientationTitle => 'Screen orientation';

  @override
  String get communityOrientationHelp =>
      'Choose whether this work appears under Landscape or Portrait in the Work Plaza';

  @override
  String get communityPostOrientationDiffers =>
      'Different from the video’s aspect ratio';

  @override
  String get communityErrorOrientationNotSaved =>
      'The orientation could not be changed. Please try again later.';

  @override
  String get communityPostShowInPlaza => 'Show in the Work Plaza';

  @override
  String get communityPostShowInPlazaHelp =>
      'Visibility in the Work Plaza is managed separately from the visibility on YouTube.';

  @override
  String get communityPostUploadedHeading => 'Uploaded to YouTube';

  @override
  String communityPostUploadedAccount(String email) {
    return 'Google account: $email';
  }

  @override
  String get communityPostNoReupload =>
      'Retrying won’t upload the video again.';

  @override
  String get communityPostDiscardPending => 'Cancel Work Plaza registration';

  @override
  String get communityPostDiscardPendingConfirm =>
      'This clears your pending registration and its form. You won’t be able to resume registration for this video here. The uploaded video will stay on YouTube.';

  @override
  String get communityPostPendingDiscarded =>
      'The pending Work Plaza registration was discarded. The video on YouTube was not deleted.';

  @override
  String get communityPostYoutubeSyntheticQuestion =>
      'YouTube disclosure: Does this video contain realistic altered or synthetic content?';

  @override
  String get communityPostYoutubeSyntheticHelp =>
      'Examples include making a real person appear to do something they never did or realistically depicting an event that never happened.';

  @override
  String get communityPostYoutubeKidsQuestion =>
      'YouTube audience setting: Is this video made for kids?';

  @override
  String get communityPostYoutubeKidsHelp =>
      'Select Yes if children are an intended audience.';

  @override
  String get communityPostYoutubeDeclarationsRequired =>
      'Answer both YouTube questions about altered or synthetic content and the intended audience.';

  @override
  String get communityPostYoutubeDeclarationsStudio =>
      'You can review or change the uploaded video’s disclosure and audience settings in YouTube Studio.';

  @override
  String get communityPostSubmitUpload => 'Upload to YouTube and post';

  @override
  String get communityPostSubmitRetry => 'Retry Work Plaza registration';

  @override
  String communityPostErrorLabel(String message) {
    return 'Error: $message';
  }

  @override
  String communityPostDoneSnackbar(String videoId) {
    return 'Posted (YouTube video ID: $videoId)';
  }

  @override
  String communityPostRecoveredSnackbar(String videoId) {
    return 'Recovered your posted work (YouTube video ID: $videoId)';
  }

  @override
  String get communityPostStatusPendingRestored =>
      'A video from your last attempt is already on YouTube. You can retry just the Work Plaza registration.';

  @override
  String get communityPostStatusPendingUnavailable =>
      'The pending YouTube video was deleted or can’t be found, so it can’t be recovered. Choose a new video.';

  @override
  String get communityPostStatusRecovered => 'Recovered your posted work';

  @override
  String get communityPostStatusCompleted => 'Posting complete';

  @override
  String get communityPostStatusCheckingAccount =>
      'Checking your Google account…';

  @override
  String get communityPostStatusCheckingRegistration =>
      'Checking the Work Plaza registration…';

  @override
  String get communityPostStatusSyncingAiFlag =>
      'Syncing “Contains generative-AI images or video” for the posted work…';

  @override
  String get communityPostStatusSyncingVisibility =>
      'Syncing the posted work’s visibility…';

  @override
  String get communityPostStatusUploading => 'Uploading to YouTube…';

  @override
  String get communityPostCancelUpload => 'Cancel upload';

  @override
  String get communityPostKeepUploading => 'Keep uploading';

  @override
  String get communityPostCancelUploadConfirm =>
      'Cancel the upload? Your entries will remain on this screen.';

  @override
  String get communityPostStatusUploadCancelled =>
      'The upload was canceled. If it was almost done, check YouTube Studio for the video before trying again.';

  @override
  String get communityPostStatusRegistering =>
      'Upload to YouTube complete. Registering in the Work Plaza…';

  @override
  String get communityPostStatusUploadFailed => 'Upload failed';

  @override
  String get communityPostStatusRegistrationRetryable =>
      'The video is saved on YouTube. You can retry just the Work Plaza registration.';

  @override
  String get communityPostStatusRegistrationClosed =>
      'This video can’t be registered in the Work Plaza. It stays on YouTube as uploaded. Cancel the registration to choose a new video.';

  @override
  String get communityPostErrorNoVideo => 'Choose a video to post';

  @override
  String get communityPostErrorNoTitle => 'Enter a title';

  @override
  String get communityPostErrorServerNotConfigured =>
      'Posting isn’t available because the Work Plaza server isn’t configured';

  @override
  String get communityPostErrorPendingVideoUnavailable =>
      'The YouTube video can’t be found. Registering this video in the Work Plaza can’t be retried.';

  @override
  String communityPostErrorUploadedByAccount(String email) {
    return 'This video was uploaded with $email. Switch to that Google account, then retry the Work Plaza registration.';
  }

  @override
  String get communityPostErrorUploadedByAnotherAccount =>
      'This video was uploaded with a different Google account. Switch to that account, then retry the Work Plaza registration.';

  @override
  String communityPostErrorAccountChanged(String email) {
    return 'Your Google account changed partway through. Switch back to $email and try again.';
  }

  @override
  String get communityPostErrorYoutubePermission =>
      'Couldn’t get permission to post to YouTube';

  @override
  String get communityPostErrorNoVideoId => 'YouTube didn’t return a video ID';

  @override
  String get communityShortsEndBehaviorTooltip => 'When the video ends';

  @override
  String get communityShortsEndBehaviorLoop => 'Loop this video';

  @override
  String get communityShortsEndBehaviorAutoAdvance =>
      'Auto-scroll to the next video';

  @override
  String get communityErrorNetwork =>
      'Couldn’t connect. Check your connection and try again.';

  @override
  String get communityErrorSignInRequired =>
      'You need to sign in with your Google account. Sign in again and retry.';

  @override
  String get communityErrorForbidden => 'You don’t have permission to do this.';

  @override
  String get communityErrorNotFound =>
      'It couldn’t be found. It may have been deleted.';

  @override
  String get communityErrorRateLimited =>
      'Too many requests. Wait a moment and try again.';

  @override
  String get apiErrorTooManyActions =>
      'Too many actions in a short time. Wait a moment and try again.';

  @override
  String get communityErrorServer =>
      'Something went wrong on the server. Wait a while and try again.';

  @override
  String get communityErrorGeneric => 'Something went wrong. Please try again.';

  @override
  String get fileFailureReasonAccess => 'The file could not be read or written';

  @override
  String get fileFailureReasonFormat =>
      'The file is in another format or is damaged';

  @override
  String get fileFailureReasonOther => 'An unexpected problem occurred';

  @override
  String get fileFailureReasonEncoding =>
      'This device does not have what is needed to encode video';

  @override
  String communityErrorTagLimitExceeded(int max) {
    return 'A work can have up to $max tags.';
  }

  @override
  String get communityErrorTagTooLong =>
      'The tag is too long. Shorten it and try again.';

  @override
  String get communityErrorTagUpdateConflict =>
      'Someone else changed the tags at the same time. Please try again.';

  @override
  String get communityErrorWorkChanged =>
      'The work was updated by another change. Please try again.';

  @override
  String get communityErrorVideoNotFound =>
      'The YouTube video couldn’t be found.';

  @override
  String get communityErrorVideoNotRecent =>
      'Only a video that has just been uploaded can be registered in the Work Plaza.';

  @override
  String get communityErrorVideoAgeRestricted =>
      'This video is age-restricted on YouTube, so it can’t be posted to the Work Plaza.';

  @override
  String get communityErrorVideoAlreadyRegistered =>
      'This video has already been registered in the Work Plaza by another user.';

  @override
  String get communityErrorWorkDeleted =>
      'This video was deleted from the Work Plaza and can’t be registered again.';

  @override
  String get communityErrorVideoRegistrationConflict =>
      'This video was being registered by another request at the same time. Reload your posts and try again.';

  @override
  String communityErrorPostQuotaUntil(String date, String time) {
    return 'You’ve reached the daily posting limit. You can post again from $time on $date.';
  }

  @override
  String get communityErrorPostingSuspended =>
      'Posting to the Work Plaza is suspended because of repeated posts that violated the Terms of Service. To object, contact us through the contact form or by email (support@miranima-studio.com).';

  @override
  String get communityErrorSignInCanceled => 'Sign-in was canceled.';

  @override
  String get communityErrorGoogleSignIn =>
      'Google sign-in couldn’t be completed. Please try again.';

  @override
  String get communityErrorYoutubeUpload =>
      'Uploading to YouTube failed. Check your connection and try again.';

  @override
  String get communityErrorYoutubeThumbnail =>
      'Couldn’t set the thumbnail on YouTube. Choose another image or use the automatic thumbnail.';

  @override
  String get communityErrorVideoFile =>
      'Couldn’t read the video file. Choose the video again.';

  @override
  String get communityErrorUnsupported =>
      'This isn’t supported on this device.';

  @override
  String get canvasLassoSnapToLines => 'Snap to lines';

  @override
  String get canvasLassoGapTolerance => 'Gap tolerance';

  @override
  String get filterBackToList => 'Back to filters';

  @override
  String get filterPanelCollapse => 'Shrink the panel';

  @override
  String get filterPanelExpand => 'Expand the panel';

  @override
  String get customAutomationShowAll => 'Show all';

  @override
  String get customAutomationFavoritesOnly => 'Favorites only';

  @override
  String get customAutomationBuiltinDraftToLineart => 'Line Art (Digital)';

  @override
  String get customAutomationBuiltinAnalogLineart =>
      'Line Art Extraction (Analog)';

  @override
  String get customAutomationBuiltinLineartColorTrace => 'Line Art Color Trace';

  @override
  String customAutomationStepFrame(int frame) {
    return 'Go to frame $frame';
  }

  @override
  String get customAutomationStepAddFrame => 'Add a frame';

  @override
  String customAutomationStepBrushSize(String size) {
    return 'Brush size ${size}px';
  }

  @override
  String customAutomationStepBrushOpacity(int opacity) {
    return 'Brush opacity $opacity%';
  }

  @override
  String customAutomationStepToolStrength(int value) {
    return 'Tool strength $value';
  }

  @override
  String customAutomationStepTool(String tool) {
    return 'Tool: $tool';
  }

  @override
  String customAutomationStepColor(String color) {
    return 'Drawing color $color';
  }

  @override
  String customAutomationStepFilter(String name) {
    return 'Apply filter: $name';
  }

  @override
  String get customAutomationStepColorsBelowClipped =>
      'Clip the colors beneath to the line art';

  @override
  String get customAutomationStepDuplicateLayer => 'Duplicate the layer';

  @override
  String get customAutomationStepMergeDown => 'Merge with the layer below';

  @override
  String get customAutomationStepColorTraceAdjust => 'Color trace adjustment';

  @override
  String get customAutomationStepVisibleComposite =>
      'New top layer from all visible layers';

  @override
  String get brushFoldAngle => 'Fold angle';

  @override
  String get brushFoldModeHelp => 'Choose how the stroke folds along its path.';

  @override
  String get brushFoldLengthHelp =>
      'Adjusts how far the fold extends. It scales with the brush size.';

  @override
  String get brushFoldAngleHelp =>
      'Adjusts how strongly the fold follows the curve of the stroke. At 50% it follows the curve naturally.';

  @override
  String get brushFoldDepartureAngle => 'Fold line departure angle';

  @override
  String get brushFoldDepartureAngleHelp =>
      'At 0°, the line follows the outline’s direction. Positive values tilt inward and negative values tilt outward.';

  @override
  String get brushFoldCurveStartHelp =>
      'Controls where the fold line starts to curve. At 0% it curves from the start, and at 100% it stays straight.';

  @override
  String get filterAutoLineartAddPointTooltip => 'Add control point';

  @override
  String get filterAutoLineartDeletePointTooltip => 'Delete control point';

  @override
  String get filterAutoLineartDeletePointConfirm =>
      'Delete this control point?';

  @override
  String get filterPrismDescription =>
      'Colors the opaque area of the reference layer in six bands → Gaussian blur → Linear Dodge';

  @override
  String get filterPrismBlurAmount => 'Blur amount';

  @override
  String get filterPrismColorDirection => 'Color direction';

  @override
  String get filterFisheyeRadius => 'Radius';

  @override
  String get filterNameSphereShading => 'Sphere Shading';

  @override
  String get filterSphereModeSeparate => 'Shadow and light apart';

  @override
  String get filterSphereModeCombined => 'Both in one blend';

  @override
  String get filterSphereCombinedHint =>
      'Lays a gradient from the shadow color to the light color in a single blend mode. With Hard Light, colors darker than mid-gray darken and lighter ones brighten.';

  @override
  String get filterSphereShadowColor => 'Shadow color';

  @override
  String get filterSphereLightColor => 'Light color';

  @override
  String get filterSphereShadowBlend => 'Shadow blend mode';

  @override
  String get filterSphereLightBlend => 'Light blend mode';

  @override
  String get filterSphereBlend => 'Blend mode';

  @override
  String get filterSphereLightX => 'Light position X';

  @override
  String get filterSphereLightY => 'Light position Y';

  @override
  String get filterSphereLightWidth => 'Light size X';

  @override
  String get filterSphereLightHeight => 'Light size Y';

  @override
  String get filterSphereLightBlur => 'Blur into light';

  @override
  String get filterSphereShadowBlur => 'Blur into shadow';

  @override
  String get filterSphereCanvasHint =>
      'Drag the + on the canvas to move the light and the round handles to resize it. Shadow and light go only where something is drawn.';

  @override
  String get filterNameWatercolorBorder => 'Watercolor Edge';

  @override
  String get filterWatercolorBorderRange => 'Range';

  @override
  String get filterWatercolorBorderBlur => 'Blur width';

  @override
  String get filterWatercolorBorderDarken => 'Edge depth';

  @override
  String get filterWatercolorBorderColorEdges => 'Also at color borders';

  @override
  String get filterWatercolorBorderHint =>
      'Color gathers only along the edges of painted areas and deepens them, like dried watercolor (drawn straight onto the working layer; inside the edges the paint stays as it was painted). Range: how far in from the edge it deepens. Edge depth: how deep the gathered color is. Blur width: how smoothly the depth fades.';

  @override
  String get filterNameMonitor => 'Monitor Screen';

  @override
  String get filterMonitorSize => 'Pixel size';

  @override
  String get filterMonitorDistance => 'Viewing distance';

  @override
  String get filterMonitorGlow => 'Glow';

  @override
  String get filterMonitorVignette => 'Vignette';

  @override
  String get filterMonitorFlicker => 'Flicker';

  @override
  String get filterMonitorHint =>
      'Makes the picture look as if seen on a screen. Pixel size: small gives the fine pixels of a PC monitor or TV, large the round dots of a giant LED screen at a live venue. Viewing distance: up close, the dots and the gaps between them are sharp and the colors split into red, green and blue; from far away, the dots blend together and the light of bright areas spreads. Glow: how far light spreads from bright areas. Vignette: how dark the corners get.';

  @override
  String get filterMonitorFlickerHint =>
      'A bright band rolls slowly down the screen and the brightness flickers slightly. The same frame always looks the same.';

  @override
  String get filterNameValue => 'Value Alignment';

  @override
  String get filterValueTargetLuminance => 'Target luminance';

  @override
  String get filterValueAmount => 'Amount';

  @override
  String get filterValueDescription =>
      'Aligns the luminance of the whole picture to the target luminance you set, preserving hue and colour as far as possible. Lowering the amount keeps more of the original luminance, and Saturation adjusts how strong the colours are.';

  @override
  String get filterFisheyeCanvasHint =>
      'Drag the + on the canvas to move the center and the round handle on the circle to change the radius.';

  @override
  String get filterCenterX => 'Center X';

  @override
  String get filterCenterY => 'Center Y';

  @override
  String get filterAxisX => 'X axis';

  @override
  String get filterAxisY => 'Y axis';

  @override
  String get filterAxisZ => 'Z axis';

  @override
  String get filterBgBlendAutoLight => 'Detect light direction automatically';

  @override
  String get filterBgBlendStrength => 'Blend strength';

  @override
  String get filterBgBlendLightStrength => 'Main light strength';

  @override
  String get filterBgBlendShadowStrength => 'Shadow strength';

  @override
  String get filterBgBlendAmbient => 'Ambient light';

  @override
  String get filterBgBlendBounce => 'Light bounced from below';

  @override
  String get filterBgBlendColorSpill => 'Local color spill';

  @override
  String get filterBgBlendSoftness => 'Light softness';

  @override
  String get filterBgBlendSecondary => 'Secondary light';

  @override
  String get filterBgBlendMaterialProtection => 'Protect material';

  @override
  String get filterBgBlendToneMatch => 'Match the background’s tones';

  @override
  String get filterBgBlendSamplingBand => 'Surrounding sampling band';

  @override
  String get canvasAutofillCheckView => 'Autofill check view';

  @override
  String get canvasAutofillCheckNormal => 'Normal';

  @override
  String get canvasAutofillCheckParts => 'Check parts';

  @override
  String get canvasAutofillCheckSilhouette => 'Check silhouette';

  @override
  String get canvasBackgroundColorChoices =>
      'White / Transparent / Other color';

  @override
  String get canvasBackgroundColorHiddenWhileTransparent =>
      'While the canvas shows transparency, the background color does not appear on it (exports still use it)';

  @override
  String get canvasBackgroundTransparent => 'Transparent';

  @override
  String get backgroundColorOther => 'Other color';

  @override
  String get canvasTimelineModeTooltip => 'Timeline mode';

  @override
  String get startupFailedTitle => 'NIARIM couldn’t start';

  @override
  String get startupFailedBody =>
      'Your saved works and settings are still there. Please try again. If this keeps happening, copy the details and send them to us.';

  @override
  String get startupFailedRetry => 'Try again';

  @override
  String get startupFailedRetrying => 'Starting…';

  @override
  String get startupFailedCopyDetails => 'Copy details';

  @override
  String get startupFailedDetailsCopied => 'Details copied';

  @override
  String get startupFailedDetails => 'Details';

  @override
  String get errorViewTitle => 'Something went wrong while showing this part';

  @override
  String get errorViewBody =>
      'Your work in progress is kept. Go back to the previous screen and try again. Sending us the text below helps us find the cause.';

  @override
  String get homeWorksLoadFailed => 'Could not load your exported works';

  @override
  String get newProjectCreating => 'Creating…';

  @override
  String get newProjectCreateFailed =>
      'Could not save the project. Check your storage space and save location, then try again.';

  @override
  String get communityCreatorLabel => 'Creator';

  @override
  String get communityThresholdAny => 'No condition';

  @override
  String communityMinimumViewsOption(String count) {
    return '$count views or more';
  }

  @override
  String communityMinimumBookmarksOption(String count) {
    return '$count bookmarks or more';
  }

  @override
  String get communityTileSize => 'Work tile size';

  @override
  String get communityMutedWordsEmpty => 'No hidden title words';

  @override
  String get communityMutedTagsEmpty => 'No hidden tags';

  @override
  String get communityMuteShort => 'Mute';

  @override
  String get communityMuteConfirmTitle => 'Mute this creator?';

  @override
  String get communityMuteConfirmBody =>
      'This creator’s posts will be hidden from your view.';

  @override
  String get communityMuteConfirmAction => 'Mute creator';

  @override
  String get communityUnmuteConfirmTitle => 'Unmute this creator?';

  @override
  String get communityUnmuteConfirmAction => 'Unmute creator';

  @override
  String get communityMuteNo => 'No';

  @override
  String get communityMuteDone => 'Creator muted';

  @override
  String get communityUnmuteDone => 'Creator unmuted';

  @override
  String communityFollowerMilestone(String count) {
    return 'You reached $count followers';
  }

  @override
  String communityBookmarkMilestone(String title, String count) {
    return '“$title” reached $count bookmarks';
  }

  @override
  String communityNoticeRankingPlaced(
    String title,
    String period,
    String side,
    int place,
  ) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'daily': 'daily',
      'weekly': 'weekly',
      'monthly': 'monthly',
      'other': 'yearly',
    });
    String _temp1 = intl.Intl.selectLogic(side, {
      'portrait': 'Portrait',
      'other': 'Landscape',
    });
    return '“$title” ranked #$place in the $_temp0 ranking ($_temp1)';
  }

  @override
  String communityNoticeRankingPlacedNoTitle(
    String period,
    String side,
    int place,
  ) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'daily': 'daily',
      'weekly': 'weekly',
      'monthly': 'monthly',
      'other': 'yearly',
    });
    String _temp1 = intl.Intl.selectLogic(side, {
      'portrait': 'Portrait',
      'other': 'Landscape',
    });
    return 'Your work ranked #$place in the $_temp0 ranking ($_temp1)';
  }

  @override
  String get communityNoticeRankingPlacedGeneric =>
      'Your work entered the ranking';

  @override
  String get communityPushRankingLabel => 'Ranking placements';

  @override
  String get communitySearchHistory => 'Search history';

  @override
  String get communitySearchHistoryEmpty => 'No search history';

  @override
  String get communityDeleteSavedSearchConfirm => 'Delete this saved search?';

  @override
  String get communitySortLabel => 'Sort';

  @override
  String get homeTrashOperationFailed =>
      'The operation could not be completed. Check your storage and try again.';

  @override
  String get homeTrashWorking => 'Working…';

  @override
  String get commonShowExplanation => 'Show explanation';

  @override
  String get homeViewModeTooltip => 'Layout and size';

  @override
  String homeMovedToTrashSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Moved $count items to the trash',
      one: 'Moved $count item to the trash',
    );
    return '$_temp0';
  }

  @override
  String get homeUndoAction => 'Undo';

  @override
  String homeTrashMoveUndone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Restored $count items from the trash',
      one: 'Restored $count item from the trash',
    );
    return '$_temp0';
  }

  @override
  String homeCutSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Cut $count items. Open the destination and tap Paste in the bar at the bottom of the screen.',
      one:
          'Cut $count item. Open the destination and tap Paste in the bar at the bottom of the screen.',
    );
    return '$_temp0';
  }

  @override
  String homeCopiedSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Copied $count items. Open where you want them and tap Paste in the bar at the bottom of the screen.',
      one:
          'Copied $count item. Open where you want it and tap Paste in the bar at the bottom of the screen.',
    );
    return '$_temp0';
  }

  @override
  String homePastedSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Pasted $count items.',
      one: 'Pasted $count item.',
    );
    return '$_temp0';
  }

  @override
  String homePasteUndoneToTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Paste undone. $count copies were moved to the Trash.',
      one: 'Paste undone. $count copy was moved to the Trash.',
    );
    return '$_temp0';
  }

  @override
  String homePasteUndoneMovedBack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Paste undone. $count items were moved back to where they were.',
      one: 'Paste undone. $count item was moved back to where it was.',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedIntoSelf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count folders can’t move into themselves or their subfolders, so they are still cut and ready to paste elsewhere.',
      one:
          '$count folder can’t move into itself or its subfolders, so it is still cut and ready to paste elsewhere.',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count items couldn’t be pasted because the originals are gone (moved to the Trash or deleted).',
      one:
          '$count item couldn’t be pasted because the original is gone (moved to the Trash or deleted).',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedFavorite(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count items are favorite works or folders (or folders holding them), so they stayed out of the Trash. Remove them from favorites, then paste again.',
      one:
          '$count item is a favorite work or folder (or a folder holding one), so it stayed out of the Trash. Remove it from favorites, then paste again.',
    );
    return '$_temp0';
  }

  @override
  String get homePasteToTrashKeepsFavorites =>
      'These are favorite works or folders (or folders holding them), so they will stay out of the Trash:';

  @override
  String get homeTrashFolderHoldsFavorite =>
      'A folder that holds a favorite work or folder can’t be moved to the Trash. Remove the items inside from favorites first.';

  @override
  String homePasteSkippedFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count items couldn’t be pasted. Check your storage and try again.',
      one: '$count item couldn’t be pasted. Check your storage and try again.',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedPartial(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count items were only partly pasted. Check the list and try again.',
      one: '$count item was only partly pasted. Check the list and try again.',
    );
    return '$_temp0';
  }

  @override
  String get homeCutPendingHint => 'Cut, waiting to be pasted';

  @override
  String projectDuplicateName(String name) {
    return '$name (copy)';
  }

  @override
  String projectDuplicateNameNumbered(String name, int number) {
    return '$name (copy $number)';
  }

  @override
  String projectDuplicatedSnackbar(String name) {
    return 'Duplicate created: $name';
  }

  @override
  String get homeSelectionOneAtATime =>
      'On this tab, items are cut or copied one at a time. Select just one.';

  @override
  String homeTrashCutUnavailable(String restore) {
    return 'Items in the Trash can’t be cut. To put an item back where it was, press “$restore”.';
  }

  @override
  String get homeTrashCopyOneAtATime =>
      'In the Trash, items are copied one at a time. Select just one.';

  @override
  String get homeShareFileNameTaken =>
      'A shared file with this name already exists. Choose a different name.';

  @override
  String get homeShareFileRenameFailed =>
      'Couldn’t rename the file. Please try again.';

  @override
  String get homeWorkFileNameTaken =>
      'A work file with that name already exists. Choose another name.';

  @override
  String get homeDrawerTutorial => 'How to use';

  @override
  String get themeColorAccentText => 'Accent text & icon color';

  @override
  String get projectDetailNotFoundBackToList => 'Go to projects';

  @override
  String projectListNoMatchTitle(String query) {
    return 'Nothing matches “$query”';
  }

  @override
  String get projectListNoMatchNameHint =>
      'Searching names in every folder. Upper and lower case, and full- and half-width letters, count as the same.';

  @override
  String get projectListNoMatchTagHint =>
      'Searching the tags of works in every folder.';

  @override
  String get projectListClearSearch => 'Clear search';

  @override
  String get projectListNoFavoritesTitle => 'No favorites here';

  @override
  String get projectListNoFavoritesHint =>
      'Choose “Add to favorites” in the menu of a work or folder to show it here.';

  @override
  String get projectListShowAll => 'Show all';

  @override
  String get projectListEmptyFolderTitle => 'This folder is empty';

  @override
  String projectListNoFavoriteMatchTitle(String query) {
    return 'No favorites match “$query”';
  }

  @override
  String get projectListNoFavoritesInFolderTitle =>
      'No favorites in this folder';

  @override
  String get projectListNoFavoritesOutsideFoldersTitle =>
      'No favorites outside folders';

  @override
  String projectListUpdatedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return 'Updated $dateString';
  }

  @override
  String projectListFolderCreatedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return 'Created $dateString';
  }

  @override
  String projectListInFolder(String path) {
    return 'In $path';
  }

  @override
  String get homeProjectsLoadFailed => 'Could not load your projects';

  @override
  String get homeOutgoingSharesLoadFailed =>
      'Could not load the share files you created';

  @override
  String get settingsErrorLogTitle => 'Error log';

  @override
  String get settingsErrorLogSubtitle =>
      'View and copy errors from the app to include when reporting a problem';

  @override
  String get errorLogHint =>
      'Shows up to 20 errors since the app was opened, newest first. Email addresses and sign-in details are hidden.';

  @override
  String savedListUnreadableNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count saved items could not be read. Their original data is kept, and the app tries to read them again the next time it starts.',
      one:
          '1 saved item could not be read. Its original data is kept, and the app tries to read it again the next time it starts.',
    );
    return '$_temp0';
  }

  @override
  String get errorLogEmpty => 'No errors have been recorded';

  @override
  String get errorLogCopyAll => 'Copy all';

  @override
  String get errorLogCopied => 'Error log copied';

  @override
  String get errorLogClear => 'Clear log';

  @override
  String get errorLogCleared => 'Error log cleared';

  @override
  String get tutorialSkip => 'Skip';

  @override
  String get tutorialNext => 'Next';

  @override
  String tutorialPageIndicator(int current, int total) {
    return 'Page $current of $total';
  }

  @override
  String get tutorialPage1Title => 'Welcome to NIARIM';

  @override
  String get tutorialPage1Step1 => 'Draw a picture on a “frame”.';

  @override
  String get tutorialPage1Step2 =>
      'Add more frames, moving things a little each time.';

  @override
  String get tutorialPage1Step3 =>
      'Play them in a row to make an animation, then export it as a video.';

  @override
  String get tutorialPage2Title => 'Create a project';

  @override
  String get tutorialPage2Step1 => 'On Home, tap the + button.';

  @override
  String get tutorialPage2Step2 =>
      'Choose “New Project”, set the name and size, then tap “Create”.';

  @override
  String get tutorialPage2Step3 =>
      'Your projects appear under “Projects”. Tap one, then “Start editing” to keep drawing.';

  @override
  String get tutorialPage3Title => 'Draw on the canvas';

  @override
  String get tutorialPage3Step1 =>
      'Pick a tool such as the pen, eraser or fill from the toolbar.';

  @override
  String get tutorialPage3Step2 =>
      'Tap the color circle to change the drawing color.';

  @override
  String get tutorialPage3Step3 =>
      'Use the undo and redo buttons to step back and forward.';

  @override
  String get tutorialPage4Title => 'Add frames to animate';

  @override
  String get tutorialPage4Step1 =>
      'The frame list shows which frame you are drawing on.';

  @override
  String get tutorialPage4Step2 =>
      'Tap + to add the next frame and draw it moved a little.';

  @override
  String get tutorialPage4Step3 =>
      'Turn on “Onion Skin” to see the previous frame faintly underneath.';

  @override
  String get tutorialPage5Title => 'Play and export';

  @override
  String get tutorialPage5Step1 =>
      'Open the timeline with the timeline button.';

  @override
  String get tutorialPage5Step2 => 'Tap Play to check the motion.';

  @override
  String get tutorialPage5Step3 =>
      'Use “Export” to save or share it as a video or GIF.';

  @override
  String get tutorialPage6Title => 'If you get stuck';

  @override
  String get tutorialPage6Step1 =>
      'Search for feature descriptions under “Help” in “How to use”, in the Home menu.';

  @override
  String get tutorialPage6Step2 =>
      'A short tip appears the first time you use a feature.';

  @override
  String get tutorialPage6Step3 =>
      'View this guide again any time from the Home menu: “How to use”, then “View the guide”.';

  @override
  String get helpTutorialSubtitle =>
      'Open the illustrated getting-started guide';

  @override
  String get settingsTipsResetTitle => 'Show feature tips again';

  @override
  String get settingsTipsResetSubtitle =>
      'Show the short tip for each feature again the next time you use it';

  @override
  String get settingsTipsResetDone =>
      'Feature tips will show again the next time you use each feature';

  @override
  String get helpTutorialButton => 'View the guide';

  @override
  String get projectListTrashFolderConfirmTitle =>
      'Move the folder to the trash?';

  @override
  String homeFolderMovedToTrashSnackbar(String name) {
    return 'Moved “$name” to the trash';
  }

  @override
  String homeRestoredFromTrashSnackbar(String name) {
    return 'Restored “$name” from the trash';
  }

  @override
  String homeRestoredFromTrashCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Restored $count items from the trash',
      one: 'Restored $count item from the trash',
    );
    return '$_temp0';
  }

  @override
  String homeMoveToTrashFolderContents(String contents) {
    return 'The $contents inside will be moved too.';
  }

  @override
  String get homeMoveToTrashUnreadNote =>
      'Any projects inside that could not be loaded will join the folder in the trash once they load.';

  @override
  String homeTrashFolderPermanentDeleteBody(String name) {
    return '“$name” will be permanently deleted. This cannot be undone.';
  }

  @override
  String homeFolderContents(int projects, int folders) {
    String _temp0 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: ' and $folders folders',
      one: ' and 1 folder',
      zero: '',
    );
    String _temp1 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: ' and $folders folders',
      one: ' and 1 folder',
      zero: '',
    );
    String _temp2 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: '$folders folders',
      one: '1 folder',
      zero: 'Empty',
    );
    String _temp3 = intl.Intl.pluralLogic(
      projects,
      locale: localeName,
      other: '$projects projects$_temp0',
      one: '1 project$_temp1',
      zero: '$_temp2',
    );
    return '$_temp3';
  }

  @override
  String homeTrashFolderPermanentDeleteContents(String contents) {
    return 'The $contents inside will be deleted too.';
  }

  @override
  String newProjectNumberRangeError(int min, int max) {
    return 'Enter a number from $min to $max';
  }

  @override
  String get pcViewFit => 'Fit to Window';

  @override
  String pcStatusFrame(int current, int total) {
    return 'Frame $current/$total';
  }

  @override
  String pcStatusFps(int fps) {
    return '$fps fps';
  }

  @override
  String get communityChannelRefreshButton =>
      'Refresh YouTube name & icon (once daily)';

  @override
  String get communityChannelRefreshSuccess => 'YouTube name and icon updated';

  @override
  String get communityChannelRefreshNoToken =>
      'YouTube authorization is required';

  @override
  String get communityChannelRefreshUnavailable =>
      'Please sign in and connect to the server';

  @override
  String communityChannelRefreshFailed(String error) {
    return 'Could not refresh YouTube channel information: $error';
  }

  @override
  String get communityPlazaMuteWork => 'Hide this work';

  @override
  String get communityPlazaUnmuteWork => 'Show this work again';

  @override
  String get communityPlazaMutedPlaceholder => 'This work is hidden';

  @override
  String get communityPlazaUnmuteQuestion => 'Always show this work again?';

  @override
  String get communityPlazaUnmuteAlways => 'Always show';

  @override
  String get communityPlazaUnmuteTemporary => 'Show temporarily';

  @override
  String get communityPlazaMuteSettings => 'Visibility filters';

  @override
  String get communityPlazaPartialHint => '※OFF: partial-match search';

  @override
  String get communityPlazaDeleteHistory => 'Delete this search history entry?';

  @override
  String get communityPlazaLocalData => 'On-device data';

  @override
  String get communityPlazaExactTitle => 'Match search terms exactly';

  @override
  String get communityPlazaUnavailablePlaceholder => 'This work can’t be shown';

  @override
  String get communityPlazaUnavailableNote =>
      'It has been deleted, made private or hidden by a block';

  @override
  String get communityWorkDetailBlockedReadOnlyNote =>
      'A work by a creator you blocked. Until you unblock them, you can only view it.';

  @override
  String get communityPlazaBlockedPlaceholder =>
      'A work by a creator you blocked';

  @override
  String get communityPlazaBlockedRevealQuestion =>
      'Show this work by a creator you blocked?';

  @override
  String get communityPlazaBlockedRevealNote =>
      'Showing it temporarily doesn’t unblock the creator. You can open the work, but bookmarking, following and similar actions aren’t available.';

  @override
  String get communityPlazaBlockedRevealTemporary => 'Show temporarily';

  @override
  String get communityPlazaSearchTab => 'Search';

  @override
  String get communityPlazaMutePrivacyNotice =>
      'The other person will not be notified when you hide them.';

  @override
  String get communityPostVisibilityHeading => 'YouTube visibility';

  @override
  String get communityPostVisibilityUnlistedTitle =>
      'Post for NIARIM (Unlisted on YouTube)';

  @override
  String get communityPostVisibilityUnlistedHelp =>
      'Note: It will be unlisted on YouTube.';

  @override
  String get communityPostVisibilityPublicTitle =>
      'Also publish on YouTube (Public)';

  @override
  String get communityPostVisibilityPublicHelp =>
      'May appear in YouTube search/recommendations.';

  @override
  String get communityPostVisibilityUnlistedDisclosure =>
      'Note: Unlisted is not private. Anyone with the link can watch and share the video outside NIARIM.';

  @override
  String get communityRankingLayoutTitle => 'Ranking layout';

  @override
  String get communityRankingLayoutHorizontal => 'Compact rows';

  @override
  String get communityRankingLayoutLargeThumbnail => 'Large thumbnails';

  @override
  String communityRankingLayoutRankedPlace(int rank) {
    return 'Rank $rank';
  }

  @override
  String get communityRankingLayoutPeriodBookmarks => 'Bookmarks this period';

  @override
  String get communityRankingLayoutPeriodReposts =>
      'Recommendations this period';

  @override
  String get communityWorkMetadataTitle => 'Work title';

  @override
  String get communityWorkMetadataDescription => 'Work description';

  @override
  String get communityWorkDescriptionReadMore => 'Read more';

  @override
  String get communityWorkDescriptionShowLess => 'Show less';

  @override
  String get communityWorkMetadataDescriptionHint =>
      'About the work (optional)';

  @override
  String get communityWorkMetadataEdit => 'Edit title and description';

  @override
  String get communityWorkMetadataSaved => 'Title and description saved';

  @override
  String get communityWorkMetadataInfo =>
      'This changes the NIARIM listing only, not the YouTube video details.';

  @override
  String get communityWorkMetadataLoadFailed =>
      'Could not load the description';

  @override
  String get communityWorkMetadataYoutubeDescription =>
      'YouTube description (optional)';

  @override
  String get communityWorkMetadataYoutubeDescriptionHint =>
      'Separate from your NIARIM work description';

  @override
  String get communityWorkMetadataYoutubeDescriptionInvalid =>
      'YouTube descriptions must be at most 5,000 bytes and cannot contain < or >';

  @override
  String get communityWorkMetadataYoutubeTitle => 'YouTube title';

  @override
  String get communityWorkMetadataCopyTitleToYoutube => 'Copy to YouTube title';

  @override
  String get communityWorkMetadataCopyTitleToNiarim => 'Copy to NIARIM title';

  @override
  String get communityWorkMetadataCopyDescriptionToYoutube =>
      'Copy to YouTube description';

  @override
  String get communityWorkMetadataCopyDescriptionToNiarim =>
      'Copy to NIARIM description';

  @override
  String get communityWorkMetadataYoutubeTitleRequired =>
      'Enter a YouTube title';

  @override
  String get communityWorkMetadataCopyConfirmTitle =>
      'Overwrite the destination?';

  @override
  String get communityWorkMetadataCopyConfirmMessage =>
      'The current contents of the destination will be overwritten. Do you want to copy?';

  @override
  String get communityWorkMetadataCopyCancel => 'Cancel';

  @override
  String get communityWorkMetadataCopyConfirmAction => 'Copy and overwrite';

  @override
  String get communityYoutubeCommentHeading => 'View YouTube comments';

  @override
  String get communityYoutubeCommentLoadMore => 'Show more';

  @override
  String get communityYoutubeCommentOpenYouTube => 'See more on YouTube';

  @override
  String get communityYoutubeCommentNoComments => 'No comments yet';

  @override
  String get communityYoutubeCommentUnavailable =>
      'YouTube comments are unavailable';

  @override
  String get communityYoutubeCommentMadeForKids =>
      'This video is made for kids, so comments are turned off.';

  @override
  String get communityYoutubeCommentRetry => 'Retry';

  @override
  String communityYoutubeCommentReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count replies',
      one: '1 reply',
    );
    return '$_temp0';
  }

  @override
  String get communityYoutubeCommentAttribution =>
      'Comments come from YouTube. Posting and replying are not available.';

  @override
  String get creatorMissionTitle => 'Creator Missions';

  @override
  String get creatorMissionGenericPublished => 'Publish a work';

  @override
  String get creatorMissionDetailsTitle => 'Achievement requirements';

  @override
  String get creatorMissionDetailsHint =>
      'You can claim after the goal is met. A mission you have already claimed can’t be claimed again for the same account or work.';

  @override
  String get creatorMissionNotAchieved => 'Not achieved';

  @override
  String get creatorMissionDetailsTooltip => 'Show details';

  @override
  String get creatorMissionReviewing => 'Verification pending';

  @override
  String get creatorMissionCoinReward => 'Opal rewards';

  @override
  String get creatorMissionClaim => 'Claim';

  @override
  String get creatorMissionActivityTitle => 'Notifications';

  @override
  String get creatorMissionActivityObserved => 'Date first confirmed';

  @override
  String get creatorMissionActivityEmpty => 'No mission achievements yet';

  @override
  String get creatorMissionActivitySyncMore => 'Check more achievements';

  @override
  String get creatorMissionActivityHistoryMore => 'Older notifications';

  @override
  String get creatorMissionActivityError => 'Couldn’t load notifications';

  @override
  String get creatorMissionActivitySignIn =>
      'Sign in to view your achievements';

  @override
  String get creatorMissionDetailsDraftCount =>
      'Progress counted across multiple works is provisional. The server rechecks it when you claim the reward.';

  @override
  String get creatorMissionDetailsPerWorkRule =>
      'One reward per work. A different work can qualify separately.';

  @override
  String get creatorMissionDetailsAccountRule =>
      'This milestone’s reward can be claimed once per account.';

  @override
  String get creatorMissionDetailsTemplateRule =>
      'When a work qualifies, a titled achievement appears above. This template always remains incomplete.';

  @override
  String get creatorMissionDetailsPending => 'Checking your claim.';

  @override
  String get creatorMissionDetailsOffline =>
      'Claiming this reward is paused for now.';

  @override
  String get creatorMissionDrawerAttention => 'Unclaimed mission achievements';

  @override
  String get creatorMissionAchieved => 'Achieved';

  @override
  String get creatorMissionClaimReceived => 'Reward claimed';

  @override
  String get creatorMissionHoldStarted => 'Checking your claim.';

  @override
  String get creatorMissionClaimFailed =>
      'Couldn’t verify this claim. Refresh and try again.';

  @override
  String get creatorMissionWorkSection => 'Achievements by work';

  @override
  String get creatorMissionWorkWarning =>
      'Only achieved milestones are shown. Each work and mission can be claimed once.';

  @override
  String get creatorMissionNoAchievements =>
      'No achieved work milestones on this page.';

  @override
  String get creatorMissionLoadMore => 'Check next 25 works';

  @override
  String get creatorMissionWorkListError => 'Couldn’t load work achievements.';

  @override
  String get creatorMissionSubtitle =>
      'Earn Opals through creating and Work Plaza milestones';

  @override
  String get creatorMissionPerWork => 'Once per work';

  @override
  String get creatorMissionClaimed => 'Claimed';

  @override
  String get creatorMissionPending => 'Under review';

  @override
  String get creatorMissionNotClaimed => 'Not claimed';

  @override
  String get creatorMissionUpcoming => 'Paused';

  @override
  String get creatorMissionTemplateClaim => 'Claim when a work qualifies';

  @override
  String get creatorMissionLogin =>
      'Sign in with Google to view your missions.';

  @override
  String get creatorMissionOffline => 'Mission server is not connected.';

  @override
  String get creatorMissionRetry => 'Refresh';

  @override
  String get creatorMissionLoading => 'Loading mission status…';

  @override
  String get creatorMissionLoadError => 'Could not load mission status.';

  @override
  String get creatorMissionTimeWarning =>
      'Editing time is for display only and doesn’t earn Opals.';

  @override
  String get creatorMissionBudget =>
      'Each creator mission can be claimed once.';

  @override
  String get loginBonusTitle => 'Cumulative login bonuses';

  @override
  String get loginBonusDaily => 'Today’s login bonus';

  @override
  String get loginBonusClaim => 'Claim';

  @override
  String get loginBonusClaimed => 'Claimed';

  @override
  String get loginBonusNotYet => 'Not achieved';

  @override
  String get loginBonusMilestones => 'Milestone bonuses';

  @override
  String get loginBonusUnknown => 'Unavailable';

  @override
  String get loginBonusUnavailable => 'Reward claims are paused for now';

  @override
  String get loginBonusUtc =>
      'Days reset at midnight Japan time (JST). Breaks never reset your total.';

  @override
  String get loginBonusRetry => 'Refresh';

  @override
  String get loginBonusFailed => 'Could not confirm reward';

  @override
  String get loginBonusSuccess => 'Opals claimed';

  @override
  String get loginBonusVisitMissing => 'Checking today’s visit';

  @override
  String get loginBonusSignInPrompt => 'Sign in to claim your login bonus.';

  @override
  String get loginBonusMenuItem => 'Login bonus';

  @override
  String get loginBonusSignInInviteTitle =>
      'Sign in with your Google account to claim your login bonus?';

  @override
  String get loginBonusSignInInviteBody =>
      'When you sign in, you receive Opals each day you visit the Work Plaza. You can still draw and browse the plaza without signing in.';

  @override
  String get loginBonusSignInInviteSignIn => 'Sign in with Google';

  @override
  String get loginBonusSignInInviteSkip => 'Not now';

  @override
  String get rewardNavigationExchange => 'Redeem benefits';

  @override
  String get rewardNavigationHub => 'Opals & rewards';

  @override
  String get rewardNavigationEarnTab => 'Watch ads for Opals';

  @override
  String get rewardNavigationMissions => 'Missions';

  @override
  String get rewardNavigationEarn => 'Earn free Opals';

  @override
  String get rewardNavigationMembership => 'Membership & account';

  @override
  String get membershipSignOut => 'Sign out';

  @override
  String get membershipDeleteAccount => 'Delete account';

  @override
  String get rewardNavigationMembershipDetail => 'Learn about Premium';

  @override
  String get rewardNavigationMembershipFree => 'Free member';

  @override
  String get rewardNavigationMembershipMonthly => 'Premium (monthly)';

  @override
  String get rewardNavigationMembershipYearly => 'Premium (annual)';

  @override
  String get rewardNavigationMembershipPlay => 'Premium member';

  @override
  String get rewardNavigationMembershipCoin => 'Unlocked with Opals';

  @override
  String get rewardNavigationMembershipBenefit => 'Active benefits';

  @override
  String get rewardNavigationMembershipNoBenefit =>
      'No active redeemed benefits';

  @override
  String get rewardNavigationMembershipUpsell =>
      'Premium removes restrictions. Review plans and prices before joining.';

  @override
  String rewardNavigationMembershipExpiresAt(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'Expires: $expiryString';
  }

  @override
  String rewardNavigationMembershipCoinExpiresAt(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'Unlocked with Opals · Expires: $expiryString';
  }

  @override
  String get rewardNavigationMembershipUnavailable => 'Benefits unavailable';

  @override
  String get rewardNavigationMembershipLogin => 'Sign in to view benefits';

  @override
  String get rewardNavigationPremiumCompare => 'Learn about Premium';

  @override
  String get rewardNavigationPremiumJoin => 'Become a Premium member';

  @override
  String get rewardNavigationPremiumPlans => 'Choose a monthly or annual plan';

  @override
  String get rewardNavigationEarnDescription =>
      'Watch optional ads to earn Opals';

  @override
  String get rewardNavigationEarnUnavailable =>
      'Rewarded ads are paused for now';

  @override
  String get rewardUnlockTitle => 'Rewards';

  @override
  String get rewardUnlockMissionTitle => 'Missions';

  @override
  String get rewardUnlockMissionSubtitle =>
      'Earn Opals from work and bookmark milestones';

  @override
  String get rewardUnlockLoading => 'Loading balance…';

  @override
  String get rewardUnlockRedeeming => 'Redeeming…';

  @override
  String get rewardUnlockPaused => 'On hold (remaining time is kept)';

  @override
  String get rewardUnlockActiveUntil => 'Active until';

  @override
  String get rewardUnlockSubscriptionBenefit =>
      'Earn Opals for free by watching optional ads, or save time with Premium monthly / yearly.';

  @override
  String get rewardUnlockActive => 'Currently active benefits';

  @override
  String get rewardUnlockActivePremium =>
      'All benefits active through Premium membership';

  @override
  String get rewardUnlockDuration => 'Usage period';

  @override
  String get rewardUnlockChooseDuration => 'Select duration';

  @override
  String get rewardUnlockChooseBenefits => 'Choose benefits';

  @override
  String get rewardUnlockNotReady => 'Not available for redemption';

  @override
  String get rewardUnlockTotal => 'Total Opals required';

  @override
  String get rewardUnlockUnavailable =>
      'Choose benefits to see the total Opals required';

  @override
  String get rewardUnlockBalanceSignIn =>
      'Sign in with Google to see your Opal balance';

  @override
  String get rewardUnlockEarnSignIn => 'Sign in with Google to earn Opals';

  @override
  String get rewardUnlockBalanceLoadFailed => 'Couldn’t load your Opal balance';

  @override
  String get rewardUnlockRedeem => 'Redeem Opals';

  @override
  String rewardUnlockOpalsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Collect $countString more Opals to redeem',
      one: 'Collect $countString more Opal to redeem',
    );
    return '$_temp0';
  }

  @override
  String get rewardUnlockWatchRewardedAd => 'Watch a rewarded ad to earn Opals';

  @override
  String get rewardUnlockRewardPending =>
      'Pending verification. Opals appear after Google’s signed confirmation.';

  @override
  String get rewardUnlockRewardUnavailable =>
      'Could not show the ad. Please try again later.';

  @override
  String get rewardedAdLoadingTitle => 'Loading the ad';

  @override
  String get rewardedAdLoadingBody =>
      'The ad may not play if your connection is poor or an ad-blocking app is in use.';

  @override
  String get rewardUnlockRewardClosedEarly =>
      'The ad was closed before the end, so no Opals were earned.';

  @override
  String get rewardUnlockRewardRefresh => 'Refresh balance';

  @override
  String get rewardUnlockCoinHistory => 'Opal history';

  @override
  String get rewardUnlockHistoryEmpty => 'No Opal transactions yet';

  @override
  String get rewardUnlockHistoryError => 'Could not load history';

  @override
  String get rewardUnlockHistoryMore => 'Load more';

  @override
  String get rewardUnlockHistoryAd => 'Rewarded ad';

  @override
  String get rewardUnlockHistoryMission => 'Mission';

  @override
  String get rewardUnlockHistoryRedemption => 'Opal redemption';

  @override
  String get rewardUnlockHistoryOther => 'Other transaction';

  @override
  String get rewardUnlockRewardQuotaReached => 'Daily reward cap reached (UTC)';

  @override
  String get rewardUnlockRewardQuotaUncapped => 'No NIARIM daily reward cap';

  @override
  String get rewardUnlockRewardQuotaCaution =>
      'Ad availability and AdMob frequency caps may reduce actual views.';

  @override
  String get rewardUnlockRedemptionSuccess =>
      'Redemption completed. The expiry date was updated from the server.';

  @override
  String get rewardUnlockRedemptionUncertain =>
      'Could not confirm redemption. Retrying checks the same transaction.';

  @override
  String get rewardUnlockFreeOnly => 'Earn Opals by watching optional ads';

  @override
  String get rewardUnlockSubscribe => 'View Premium monthly / yearly';

  @override
  String get rewardUnlockBestValue => 'Best value';

  @override
  String get rewardUnlockBestExplain =>
      'Use the same eligible features as Premium membership in one bundle that costs fewer Opals than redeeming them one by one';

  @override
  String get rewardUnlockEarning => 'Premium members can also earn Opals';

  @override
  String get rewardUnlockHour => 'Hours';

  @override
  String get rewardUnlockDay => 'Days';

  @override
  String get rewardUnlockWeek => 'Weeks';

  @override
  String get rewardUnlockMonth => 'Months';

  @override
  String get rewardUnlockEndCardEdit =>
      'Edit / remove end mark and GIF logo (including making-of videos)';

  @override
  String get rewardUnlockWatermark => 'Add and edit your own watermark';

  @override
  String get rewardUnlockToneCurve => 'Tone curve';

  @override
  String get rewardUnlockLevelAdjustment => 'Levels';

  @override
  String get rewardUnlockUnlimitedDuration => 'Up to 2-hour projects';

  @override
  String get rewardUnlockCustomAutomation =>
      'Custom automations (action recording)';

  @override
  String get rewardUnlockCommunityPostQuota =>
      'Work Plaza: 3 posts per day instead of 1';

  @override
  String get rewardUnlockProjectListAds => 'No ads in the project list';

  @override
  String get rewardUnlockCanvasAds => 'No ads on canvas';

  @override
  String get rewardUnlockTimelineAds => 'No ads on timeline';

  @override
  String get rewardUnlockProcessingAds => 'No ads during processing';

  @override
  String get rewardUnlockAllAds => 'Remove all ads';

  @override
  String get rewardUnlockFullPremium =>
      'Complete Benefits Pack (same as Premium membership)';

  @override
  String get rewardUnlockChoose => 'Select';

  @override
  String get sharedArchiveReceived => 'Received';

  @override
  String get sharedArchiveCreated => 'Created';

  @override
  String get sharedArchiveShare => 'Share';

  @override
  String get sharedArchiveEmpty => 'No shared files created yet';

  @override
  String coinAmount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString Opals',
      one: '$countString Opal',
    );
    return '$_temp0';
  }

  @override
  String creatorMissionGenericRepost(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recommendations',
      one: '$count recommendation',
    );
    return 'A published work reaches $_temp0';
  }

  @override
  String creatorMissionGenericBookmark(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bookmarks',
      one: '$count bookmark',
    );
    return 'A published work reaches $_temp0';
  }

  @override
  String creatorMissionNamedRepost(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recommendations',
      one: '$count recommendation',
    );
    return '$title reaches $_temp0';
  }

  @override
  String creatorMissionNamedBookmark(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bookmarks',
      one: '$count bookmark',
    );
    return '$title reaches $_temp0';
  }

  @override
  String creatorMissionNamedPublished(String title) {
    return '$title is published';
  }

  @override
  String creatorMissionWorksGoal(int works, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bookmarks',
      one: '$count bookmark',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bookmarks',
      one: '$count bookmark',
    );
    String _temp2 = intl.Intl.pluralLogic(
      works,
      locale: localeName,
      other: '$works works each reach $_temp0',
      one: '$works work reaches $_temp1',
    );
    return '$_temp2';
  }

  @override
  String creatorMissionWorksPublished(int works) {
    String _temp0 = intl.Intl.pluralLogic(
      works,
      locale: localeName,
      other: '$works works',
      one: '$works work',
    );
    return 'Publish $_temp0';
  }

  @override
  String creatorMissionActivityPublished(String title) {
    return 'Published $title';
  }

  @override
  String creatorMissionActivityFollowers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count followers',
      one: '$count follower',
    );
    return 'Reached $_temp0';
  }

  @override
  String creatorMissionActivityWorkReposts(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recommendations',
      one: '$count recommendation',
    );
    return '$title reached $_temp0';
  }

  @override
  String creatorMissionActivityWorkBookmarks(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bookmarks',
      one: '$count bookmark',
    );
    return '$title reached $_temp0';
  }

  @override
  String creatorMissionActivityWorksBookmarks(int works, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bookmarks',
      one: '$count bookmark',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bookmarks',
      one: '$count bookmark',
    );
    String _temp2 = intl.Intl.pluralLogic(
      works,
      locale: localeName,
      other: 'Your $works published works each reached $_temp0',
      one: 'Your published work reached $_temp1',
    );
    return '$_temp2';
  }

  @override
  String creatorMissionActivityWorksPublished(int works) {
    String _temp0 = intl.Intl.pluralLogic(
      works,
      locale: localeName,
      other: '$works works',
      one: '$works work',
    );
    return 'You published $_temp0';
  }

  @override
  String creatorMissionDetailsRepostProgress(int progress, int goal) {
    return 'Current recommendations: $progress (required: $goal)';
  }

  @override
  String creatorMissionDetailsWorkProgress(int progress, int goal) {
    return 'Current bookmarks: $progress (required: $goal)';
  }

  @override
  String creatorMissionDetailsWorksProgress(int progress, int goal) {
    return 'Qualifying works: $progress (required: $goal)';
  }

  @override
  String creatorMissionDetailsFollowersProgress(int progress, int goal) {
    return 'Current followers: $progress (required: $goal)';
  }

  @override
  String creatorMissionTime(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours hours',
      one: '$hours hour',
    );
    return '$_temp0 of verified creation time';
  }

  @override
  String creatorMissionFollowers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count followers',
      one: '$count follower',
    );
    return '$_temp0';
  }

  @override
  String creatorMissionRank(int rank) {
    return 'Top $rank on NIARIM bookmark ranking';
  }

  @override
  String creatorMissionLocalTime(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours hours',
      one: '$hours hour',
    );
    return 'Editing time on this device (reference): $_temp0';
  }

  @override
  String creatorMissionCandidateMinutes(int minutes) {
    return 'Server-recorded candidate time: $minutes min (not reward-verified)';
  }

  @override
  String get creatorMissionClaimAll => 'Claim all';

  @override
  String creatorMissionClaimAllResult(int received, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      received,
      locale: localeName,
      other: '$received rewards',
      one: '$received reward',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '; $failed could not be claimed',
      zero: '',
    );
    return 'Claimed $_temp0$_temp1';
  }

  @override
  String get creatorMissionClaimAllLoadFailed =>
      'Could not load what can be claimed. Please try again.';

  @override
  String get creatorMissionRankOne => 'NIARIM bookmark ranking #1';

  @override
  String get creatorMissionDetailsRepostRule =>
      'Your own work must be public on NIARIM. Recommendations are counted separately for each work.';

  @override
  String get creatorMissionDetailsBookmarkRule =>
      'WORK BOOKMARKS: Your own work must still be published on NIARIM and have at least the required number of NIARIM bookmarks. Each work is assessed separately. Unpublished or deleted works do not qualify.';

  @override
  String get creatorMissionDetailsWorksRule =>
      'MULTIPLE WORKS: You need at least the required number of your currently published NIARIM works, each meeting the specified bookmark minimum. A zero-bookmark target only requires publication. The server verifies qualifying works again.';

  @override
  String get creatorMissionDetailsFollowerRule =>
      'FOLLOWERS: Your NIARIM account must currently have at least the specified number of followers. The server record, not a client-supplied count, determines progress.';

  @override
  String get creatorMissionDetailsTimeRule =>
      'EDITING TIME: Editing time is measured on your device, so it doesn’t earn Opals. The editing time shown is a guide.';

  @override
  String get creatorMissionDetailsClaimRule =>
      'CLAIMING: When you tap Claim, the server checks your progress and awards the reward immediately if you qualify. Each mission can be claimed once per account or work.';

  @override
  String get creatorMissionRankSelectWork =>
      'Select a work to check its ranking reward eligibility';

  @override
  String creatorMissionNamedRank(String title, int rank) {
    String _temp0 = intl.Intl.pluralLogic(
      rank,
      locale: localeName,
      other: '$title reaches the top $rank on the NIARIM bookmark ranking',
      one: '$title reaches #1 on the NIARIM bookmark ranking',
    );
    return '$_temp0';
  }

  @override
  String creatorMissionRankWindowDaily(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'the daily ranking for $dateString';
  }

  @override
  String creatorMissionRankWindowWeekly(DateTime start, DateTime end) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(localeName);
    final String startString = startDateFormat.format(start);
    final intl.DateFormat endDateFormat = intl.DateFormat.yMMMd(localeName);
    final String endString = endDateFormat.format(end);

    return 'the weekly ranking for $startString – $endString';
  }

  @override
  String creatorMissionRankWindowMonthly(DateTime month) {
    final intl.DateFormat monthDateFormat = intl.DateFormat.yMMMM(localeName);
    final String monthString = monthDateFormat.format(month);

    return 'the monthly ranking for $monthString';
  }

  @override
  String creatorMissionRankWindowYearly(DateTime year) {
    final intl.DateFormat yearDateFormat = intl.DateFormat.y(localeName);
    final String yearString = yearDateFormat.format(year);

    return 'the yearly ranking for $yearString';
  }

  @override
  String creatorMissionRankAchievedIn(String window, int place, int bookmarks) {
    String _temp0 = intl.Intl.pluralLogic(
      bookmarks,
      locale: localeName,
      other: '$bookmarks bookmarks',
      one: '$bookmarks bookmark',
    );
    return 'Achieved: #$place in $window ($_temp0 in that period)';
  }

  @override
  String creatorMissionRankBestIn(String window, int place, int bookmarks) {
    String _temp0 = intl.Intl.pluralLogic(
      bookmarks,
      locale: localeName,
      other: '$bookmarks bookmarks',
      one: '$bookmarks bookmark',
    );
    return 'Best so far: #$place in $window ($_temp0 in that period)';
  }

  @override
  String creatorMissionRankAchievedShort(String period, int place) {
    return 'Achieved at #$place ($period)';
  }

  @override
  String creatorMissionRankBestShort(String period, int place) {
    return 'Best: #$place ($period)';
  }

  @override
  String get creatorMissionRankNotPlaced =>
      'This work has not yet met the conditions in a ranking period that has ended.';

  @override
  String get creatorMissionRankNotInRankings =>
      'This work is not shown in the rankings right now. The rankings show works that are visible in the Work Plaza. While it is not shown, it is not ranked and its rewards cannot be claimed.';

  @override
  String creatorMissionRankRule(int rank, int bookmarks) {
    String _temp0 = intl.Intl.pluralLogic(
      rank,
      locale: localeName,
      other: 'is in the top $rank',
      one: 'is #1',
    );
    String _temp1 = intl.Intl.pluralLogic(
      bookmarks,
      locale: localeName,
      other: '$bookmarks bookmarks',
      one: '$bookmarks bookmark',
    );
    return 'CONDITIONS: Achieved when, in any of the daily, weekly, monthly or yearly bookmark rankings (divided by Japan time), the work $_temp0 when the period ends and received $_temp1 or more during that period. Places follow the same order as the ranking page. Landscape and portrait works are ranked separately, and works with the same number of bookmarks share a place. Places are final about 10 minutes after the period ends.';
  }

  @override
  String get creatorMissionRankClaimRule =>
      'CLAIMING: While the work is shown in the rankings, tap Claim and the server checks the achievement and awards the reward immediately. Each place reward can be claimed once per work.';

  @override
  String get creatorMissionRankNotShownButton => 'Not in rankings';

  @override
  String get creatorMissionEditTimeUnverified =>
      'Editing time is measured on your device, so it doesn’t earn Opals. The time shown is a guide.';

  @override
  String creatorMissionVerifiedMinutes(int minutes) {
    return 'Server-clock-validated editing time: $minutes min';
  }

  @override
  String loginBonusDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '$days day',
    );
    return 'Total $_temp0';
  }

  @override
  String loginBonusDailyCoins(int coins) {
    String _temp0 = intl.Intl.pluralLogic(
      coins,
      locale: localeName,
      other: '$coins Opals',
      one: '$coins Opal',
    );
    return '$_temp0';
  }

  @override
  String loginBonusMilestone(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '$days day',
    );
    return 'Logged in $_temp0';
  }

  @override
  String loginBonusActivityMilestone(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days total login days',
      one: '$days total login day',
    );
    return 'You reached $_temp0';
  }

  @override
  String rewardUnlockRewardQuotaRemaining(int count) {
    return 'Opal rewards left today: $count (UTC)';
  }

  @override
  String get rewardUnlockFixedPrice => 'Fixed price (connect to redeem)';

  @override
  String get missionClaimFailed => 'Could not claim';

  @override
  String get missionClaimUnconfirmed => 'Could not confirm reward';

  @override
  String get missionClaimed => 'Claimed';

  @override
  String get missionComingSoon => 'Paused';

  @override
  String get missionClaim => 'Claim';

  @override
  String get missionNotYet => 'Not achieved';

  @override
  String get missionPeriodDaily => 'Daily';

  @override
  String get missionPeriodWeekly => 'Weekly';

  @override
  String get missionPeriodMonthly => 'Monthly';

  @override
  String get missionRefresh => 'Refresh';

  @override
  String get missionPayoutPending => 'Opal claims are paused for now.';

  @override
  String get recurringMissionsPayoutPending =>
      'Opal claims are paused for now.';

  @override
  String missionDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '$count hour',
    );
    return '$_temp0';
  }

  @override
  String missionDurationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '$count minute',
    );
    return '$_temp0';
  }

  @override
  String get plazaMissionsTitle => 'Work Plaza open-time missions';

  @override
  String get plazaMissionsNote =>
      'No playback or interaction required. Time with Work Plaza open is counted in Japan time (JST).';

  @override
  String get plazaMissionsUnavailable => 'Work Plaza missions are unavailable';

  @override
  String plazaMissionGoal(String duration) {
    return 'Keep Work Plaza open for $duration in total';
  }

  @override
  String get recurringMissionsTitle => 'Weekly & monthly missions';

  @override
  String get recurringMissionsNote =>
      'Counted in Japan time; weeks start on Monday';

  @override
  String get recurringMissionsUnavailable =>
      'Weekly and monthly missions are unavailable';

  @override
  String recurringMissionProgress(int days, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal days',
      one: '$goal day',
    );
    return '$days / $_temp0';
  }

  @override
  String get missionDetailsTooltip => 'View mission details';

  @override
  String get missionDetailsTitle => 'Mission details';

  @override
  String get missionDetailsClaimedThisPeriod =>
      'Already claimed for this period.';

  @override
  String get missionDetailsGoalCompleted => 'Goal completed.';

  @override
  String get missionDetailsGoalNotCompleted => 'Goal not yet completed.';

  @override
  String get missionDetailsPayoutUnavailable =>
      'Opal claims are paused for now.';

  @override
  String plazaMissionDetailsConditions(String period, String duration) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'one day',
      'week': 'one week',
      'other': 'one month',
    });
    return 'CONDITIONS: Keep NIARIM Work Plaza open for at least $duration in total within $_temp0. Video playback and interaction are not required.';
  }

  @override
  String get plazaMissionDetailsMeasurement =>
      'Time is measured by authenticated server-time heartbeats, not client-reported seconds. Long connection gaps and time with the page closed do not count.';

  @override
  String get plazaMissionDetailsPeriods =>
      'Periods use Japan time (JST): days reset at midnight, weeks start on Monday and months start on the first.';

  @override
  String plazaMissionDetailsProgress(String progress, String goal) {
    return 'Current open time: $progress / $goal';
  }

  @override
  String plazaMissionDetailsClaim(int coins) {
    String _temp0 = intl.Intl.pluralLogic(
      coins,
      locale: localeName,
      other: '$coins Opals',
      one: '$coins Opal',
    );
    return 'CLAIM: Earn $_temp0 for this milestone. Each milestone can be claimed once per period. You may earn it again in a new period, but cannot claim an expired period.';
  }

  @override
  String recurringMissionGoalWeek(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '$days day',
    );
    return 'Sign in on $_temp0 this week';
  }

  @override
  String recurringMissionGoalMonth(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '$days day',
    );
    return 'Sign in on $_temp0 this month';
  }

  @override
  String recurringMissionDetailsConditionsWeek(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days distinct days',
      one: '$days distinct day',
    );
    return 'CONDITIONS: Sign in on $_temp0 in the same Monday–Sunday week, using Japan time (JST). Consecutive days are not required; multiple sign-ins on one day count as one. The server verifies visits.';
  }

  @override
  String recurringMissionDetailsConditionsMonth(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days distinct days',
      one: '$days distinct day',
    );
    return 'CONDITIONS: Sign in on $_temp0 in the same calendar month, using Japan time (JST). Consecutive days are not required; multiple sign-ins on one day count as one. The server verifies visits.';
  }

  @override
  String recurringMissionDetailsProgress(int progress, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal days',
      one: '$goal day',
    );
    return 'Current progress: $progress / $_temp0';
  }

  @override
  String recurringMissionDetailsClaim(int coins) {
    String _temp0 = intl.Intl.pluralLogic(
      coins,
      locale: localeName,
      other: '$coins Opals',
      one: '$coins Opal',
    );
    return 'CLAIM: Completing the goal grants $_temp0. Each milestone can be claimed only once per period. Progress resets in a new week/month; rewards from the previous period cannot be claimed later.';
  }

  @override
  String get missionCompletedTitle => 'Mission completed!';

  @override
  String missionCompletedListItem(String title) {
    return '• $title';
  }

  @override
  String get missionCompletedBody => 'Visit Missions to claim your reward.';

  @override
  String get missionCompletedGoToMissions => 'Go to Missions';

  @override
  String plazaMissionCompletedItem(String period, String goal) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'Daily',
      'week': 'Weekly',
      'other': 'Monthly',
    });
    return '$_temp0: $goal';
  }

  @override
  String missionLoginWeek(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '$days day',
    );
    return 'Sign in on $_temp0 this week';
  }

  @override
  String missionLoginMonth(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '$days day',
    );
    return 'Sign in on $_temp0 this month';
  }

  @override
  String missionLoginTotal(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '$days day',
    );
    return 'Sign in on $_temp0 in total';
  }

  @override
  String communityWorkMetadataCopyTooLong(int max) {
    return 'Cannot copy: exceeds the destination limit of $max characters';
  }

  @override
  String rewardDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '$count hour',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '$count day',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: '$count week',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: '$count month',
    );
    return '$_temp0';
  }

  @override
  String get rewardUnlockReviewButton => 'Check overlaps and expiry';

  @override
  String get rewardUnlockReviewTitle => 'Benefit overlaps and expiry';

  @override
  String rewardUnlockRedeemExtendNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'You are already using Premium benefits. Redeeming is expected to extend them until $expiryString. Continue?';
  }

  @override
  String rewardUnlockRedeemExpiryNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'Expiry after redeeming (estimate): $expiryString';
  }

  @override
  String rewardUnlockReviewPlayPremiumUntil(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'You are a Premium member (until $expiryString).';
  }

  @override
  String get rewardUnlockReviewPlayPremiumUnknown =>
      'You are a Premium member. The end of your subscription has not been confirmed.';

  @override
  String rewardUnlockReviewCoinPremiumUntil(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'You are using Premium benefits (until $expiryString).';
  }

  @override
  String rewardUnlockReviewFullIncludes(String bundle) {
    return '“$bundle” includes the individual benefits. Individual benefits you are using pause during “$bundle” and continue for the time they had left after it.';
  }

  @override
  String rewardUnlockReviewAdsOverlap(String bundle) {
    return '“$bundle” includes the ad removal for each place. Ad removal you are using for a place pauses during “$bundle” and continues for the time it had left after it.';
  }

  @override
  String rewardUnlockReviewItem(String benefit, DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit: estimated new expiry $expiryString';
  }

  @override
  String rewardUnlockReviewSelectionTogether(String bundle) {
    return 'Benefits included in “$bundle” can’t be exchanged together with it.';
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

    return '$benefit: from $startString to $expiryString (starts after the benefit you are using ends)';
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

    return '$benefit: now until $beforeString → until $afterString';
  }

  @override
  String get rewardUnlockReviewIncludedInPlay =>
      'This is included in your Google Play Premium, so it can’t be exchanged while you are subscribed.';

  @override
  String rewardUnlockRedeemedUntil(String benefit, DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit: available until $expiryString';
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

    return '$benefit: available from $startString until $expiryString';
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

    return '$startString to $expiryString';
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

    return '$startString to $expiryString (starts after the benefit you are using ends)';
  }

  @override
  String get rewardNavigationMembershipPausedByPlay =>
      'While your Google Play Premium lasts, your Opal benefits pause. They continue for the time they had left after it ends.';

  @override
  String premiumEndsDateLabel(String date) {
    return 'Available until: $date (auto-renewal is off)';
  }

  @override
  String premiumCoinPremiumPausesNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'Your Premium from Opals lasts until $expiryString. If you subscribe on Google Play, your Opal Premium pauses while you are subscribed and continues for the time it had left afterwards.';
  }

  @override
  String rewardUnlockReviewFixedTotal(String coins) {
    return 'Total at the fixed prices: $coins. The server confirms the official quote and expiry just before you redeem.';
  }

  @override
  String get rewardUnlockRestoreLast => 'Restore last combination';

  @override
  String get rewardUnlockRestorePartial =>
      'Restored your last combination, except benefits that can’t be redeemed now.';

  @override
  String get homeTrashKindCreatedProject => 'Created project';

  @override
  String get homeTrashKindReceivedShare => 'Received shared file';

  @override
  String get homeTrashKindCreatedShare => 'Shared file you created';

  @override
  String get homeTrashKindExportedWork => 'Exported work';

  @override
  String get homeSharedReceivedFilter => 'Received';

  @override
  String get homeSharedCreatedFilter => 'Created by me';

  @override
  String get homePasteRestrictionTitle => 'Can’t paste here';

  @override
  String get homePasteCrossFormatBody =>
      'Items can’t be pasted into a tab or section that uses a different format. Paste works and files back into their original tab or section. Only folders with no files inside can be pasted elsewhere.';

  @override
  String get homePasteOutgoingNoFolders =>
      '“Created by me” in Shared holds only files, so folders can’t be pasted there.';

  @override
  String get homePasteNestedFolders =>
      'This folder contains subfolders. The destination doesn’t support folders inside folders, so pasting was canceled to keep its structure intact.';

  @override
  String get homePasteFolderUnreadable =>
      'Couldn’t check the folder’s contents. Pasting was canceled to protect your data.';

  @override
  String get homePasteFolderNotTrashable =>
      'This kind of folder can’t be moved to the Trash.';

  @override
  String get homePasteToTrashQuestion =>
      'Move the following works and folders to the trash?';

  @override
  String homeTrashAutoDeleteNotice(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Items in the Trash are permanently deleted after $days days.',
      one: 'Items in the Trash are permanently deleted after $days day.',
    );
    return '$_temp0';
  }

  @override
  String get homeTrashAutoDeleteOffNotice =>
      'Automatic deletion in the Trash is off. Items stay until you delete them.';

  @override
  String get homeRestoreFromTrashTitle => 'Restore from Trash';

  @override
  String commonBulletItem(String item) {
    return '• $item';
  }

  @override
  String get commonListSeparator => ', ';

  @override
  String get commonNameListSeparator => ', ';

  @override
  String get commonMetaSeparator => ' · ';

  @override
  String get homeFolderMenuTooltip => 'Folder menu';

  @override
  String homeClipboardCutStatus(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items cut',
      one: '$count item cut',
    );
    return '$_temp0';
  }

  @override
  String homeClipboardCopiedStatus(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items copied',
      one: '$count item copied',
    );
    return '$_temp0';
  }

  @override
  String get homeTrashPasteElsewhere =>
      'Open the original tab and choose Paste to restore the item.';

  @override
  String get homePasteRestoreOriginalQuestion =>
      'Restore this item to its original location?';

  @override
  String get homePasteRestoredOriginalCollection =>
      'Restored to its original collection.';

  @override
  String get homeClipboardClear => 'Clear';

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
      other: '$count works',
      one: '1 work',
      zero: 'Empty',
    );
    return '$_temp0';
  }

  @override
  String get thumbnailChangeAction => 'Change thumbnail';

  @override
  String get thumbnailDefaultLatestWork =>
      'Default (most recently updated work)';

  @override
  String get thumbnailHide => 'Don’t show a thumbnail';

  @override
  String get thumbnailChooseWork => 'Choose a work for the thumbnail';

  @override
  String get thumbnailChooseDeviceImage => 'Use an image from this device';

  @override
  String get thumbnailChooseWorkInFolder =>
      'Choose from the works in this folder';

  @override
  String get thumbnailFolderNoWorks => 'There are no works in this folder';

  @override
  String get thumbnailPickImage => 'Choose image';

  @override
  String get thumbnailImageLoadFailed => 'Couldn’t load the image';

  @override
  String get thumbnailPreviewFailed => 'Couldn’t show the preview';

  @override
  String get thumbnailSaveFailed => 'Couldn’t save the thumbnail';

  @override
  String get thumbnailVideoInfoFailed => 'Couldn’t read the video’s details';

  @override
  String thumbnailCurrentFrame(int current, int total) {
    return 'Current frame: $current / $total';
  }

  @override
  String get thumbnailStillImageOneFrame => 'A still image has only one frame.';

  @override
  String get thumbnailLastSavedFrame => 'Last saved frame';

  @override
  String get thumbnailSelectFrame => 'Choose a frame';

  @override
  String get commonApply => 'Apply';

  @override
  String get commonShare => 'Share';

  @override
  String get shareCardExportMenu => 'Export share card';

  @override
  String get shareCardCreatedTitle => 'Share card created';

  @override
  String get shareCardKeepOriginalNote =>
      'Save or share the original PNG file as is.';

  @override
  String get shareCardSaveToDevice => 'Save to device';

  @override
  String get shareCardSaveDialogTitle => 'Save share card';

  @override
  String get shareCardSavedSnackbar => 'Share card saved';

  @override
  String shareCardSaveFailedSnackbar(String error) {
    return 'Couldn’t save the share card: $error';
  }

  @override
  String shareCardImportConfirmTitle(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': 'Import this brush?',
      'tone': 'Import this screentone?',
      'other': 'Import this stamp?',
    });
    return '$_temp0';
  }

  @override
  String shareCardAddedSnackbar(String kind, String name) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': 'Added the brush “$name”',
      'tone': 'Added the screentone “$name”',
      'other': 'Added the stamp “$name”',
    });
    return '$_temp0';
  }

  @override
  String shareCardWrongKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': 'This is a brush share card. Import it from the brush list.',
      'tone':
          'This is a screentone share card. Import it from the screentone list.',
      'stamp': 'This is a stamp share card. Import it from the stamp list.',
      'other':
          'This share card cannot be imported from this list. Import it from the list for the kind shown on the card.',
    });
    return '$_temp0';
  }

  @override
  String shareCardImportFailedSnackbar(String error) {
    return 'Couldn’t import the share card: $error';
  }

  @override
  String get shareCardSampleHeading => 'Sample and source images';

  @override
  String shareCardSourceImageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count source images',
      one: '$count source image',
    );
    return '$_temp0';
  }

  @override
  String shareCardSourceImageCountFirst(int count, int shown) {
    return '$count source images (showing the first $shown)';
  }

  @override
  String get shareCardBuiltInPattern =>
      'Built-in pattern, generated from the settings';

  @override
  String get shareCardNoSourceImages => 'No external images are used';

  @override
  String get shareCardCompleteTitle => 'Share card';

  @override
  String shareCardRestoreHint(String button) {
    return 'Choose this image from “$button” in NIARIM to restore its settings and images.';
  }

  @override
  String get shareCardQrNote => 'The QR code identifies this card';

  @override
  String get shareCardQrCannotRestore =>
      'The QR code alone can’t restore this item';

  @override
  String get communityUnfollowAction => 'Unfollow';

  @override
  String get communityUnfollowedLabel => 'Unfollowed';

  @override
  String get communityFollowersTitle => 'Followers';

  @override
  String get communityFollowersEmpty => 'No followers yet';

  @override
  String get communityFollowersLoadMore => 'Show more';

  @override
  String get communityFollowingListEmpty => 'You’re not following anyone yet';

  @override
  String get communityRecentlyUnfollowedHeader => 'Recently unfollowed';

  @override
  String communityMyWorksStatusScheduled(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return 'Scheduled • $dateString';
  }

  @override
  String communityMyWorksStatusScheduledHidden(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return 'Scheduled • $dateString • Hidden in the Work Plaza';
  }

  @override
  String get communityMyWorksStatusSchedulePassed =>
      'Scheduled time passed • Checking publication on YouTube';

  @override
  String get communityWorkDetailYoutubeOpenFailed =>
      'Couldn’t open the video on YouTube';

  @override
  String get communityPlayerNotLinked => 'No YouTube video is linked';

  @override
  String get communityPlayerPlaybackFailed => 'Couldn’t play the YouTube video';

  @override
  String get communityPlayerRuntimeMissing =>
      'A component needed for playback (the WebView2 Runtime) isn’t installed';

  @override
  String get communityPlayerRuntimeInstall => 'Install and play';

  @override
  String get communityPlayerRuntimeInstalling => 'Installing…';

  @override
  String get communityPlayerRuntimeInstallFailed =>
      'Couldn’t install. Please try again';

  @override
  String communityPlayerTooSmall(int size) {
    return 'Video playback needs at least $size × $size px of space';
  }

  @override
  String get communityPlaybackDeletedTitle => 'Video deleted';

  @override
  String get communityPlaybackDeletedBody =>
      'This video has been deleted and cannot be played.';

  @override
  String get communityPlaybackPrivateTitle => 'Private video';

  @override
  String get communityPlaybackPrivateBody =>
      'This video can’t be played because of its privacy settings.';

  @override
  String get communityPlaybackUnavailableTitle => 'Video unavailable';

  @override
  String get communityPlaybackUnavailableBody =>
      'It has been deleted, made private or hidden by a block.';

  @override
  String get communityPlaybackUnknownTitle => 'Couldn’t check the video';

  @override
  String get communityPlaybackUnknownBody =>
      'A connection or service problem prevented the check.';

  @override
  String get communityPlaybackCheckingTitle => 'Checking video';

  @override
  String get communityPlaybackCheckingBody =>
      'Checking whether this video can be played.';

  @override
  String get communityPlaybackRecheck => 'Try again';

  @override
  String get communityPlaybackLocalVideoMissingTitle =>
      'The original video is no longer on this device';

  @override
  String get communityPlaybackLocalVideoMissingBody =>
      'This work can’t be played on YouTube, and the video you posted from is no longer saved on this device, so it can’t be played here.';

  @override
  String get communityPostThumbnailHeading => 'Thumbnail';

  @override
  String get communityPostThumbnailUnreadable =>
      'Couldn’t load the image. Please choose another one.';

  @override
  String get communityPostThumbnailApplied => 'Thumbnail set on YouTube';

  @override
  String get communityPostThumbnailAutoHint =>
      'If you don’t choose one, YouTube’s automatic thumbnail is used.';

  @override
  String get communityPostThumbnailPickImage => 'Choose image';

  @override
  String get communityPostThumbnailPickFrame => 'Choose a video frame';

  @override
  String get communityPostThumbnailUseAuto => 'Use automatic thumbnail';

  @override
  String get communityPostThumbnailWrongFormat => 'Choose a PNG or JPEG image';

  @override
  String communityPostThumbnailTooLarge(int mb) {
    return 'The thumbnail image must be $mb MB or smaller';
  }

  @override
  String get communityPostThumbnailPickFailed =>
      'Couldn’t use the image. Choose another image.';

  @override
  String get communityPostFramePickerTitle =>
      'Choose a frame for the thumbnail';

  @override
  String get communityPostFramePickerTimeLabel => 'Position';

  @override
  String communityPostFramePickerPosition(String current, String total) {
    return '$current / $total s';
  }

  @override
  String get communityPostFramePickerUse => 'Use this frame';

  @override
  String get communityPostVideoLengthUnavailable =>
      'Couldn’t read this video. The file may be damaged: export the work again, then choose it.';

  @override
  String get communityPostFrameUnavailable =>
      'Couldn’t get the frame from the video';

  @override
  String get communityPostFrameUnsupported =>
      'Frames can’t be taken from videos on this device. Please choose an image instead.';

  @override
  String get communityPostFrameFailed =>
      'Couldn’t get the frame. Choose another frame or try again.';

  @override
  String communityPostScheduleTooSoon(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Choose a time at least $minutes minutes from now',
      one: 'Choose a time at least $minutes minute from now',
    );
    return '$_temp0';
  }

  @override
  String get communityPostVisibilityPrivateTitle => 'Private';

  @override
  String get communityPostVisibilityPrivateHelp =>
      'Not shown to the public on YouTube or in the Work Plaza.';

  @override
  String get communityPostVisibilityScheduledTitle => 'Schedule publication';

  @override
  String get communityPostVisibilityScheduledHelp =>
      'Private on YouTube until the chosen time, then also shown in the Work Plaza.';

  @override
  String get communityPostScheduleUnset => 'No publication time set';

  @override
  String communityPostScheduleAt(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return 'Scheduled for $dateString';
  }

  @override
  String get communityPostScheduleChoose => 'Choose a time';

  @override
  String get communityPostScheduleChange => 'Change the time';

  @override
  String get fontDownloadNetworkError => 'Can’t connect to the network.';

  @override
  String get fontDownloadUnavailable => 'This font can’t be downloaded.';

  @override
  String get fontDownloadCorrupted => 'The font file is damaged.';

  @override
  String get fontCategorySansSerif => 'Sans serif';

  @override
  String get fontCategorySerif => 'Serif';

  @override
  String get fontCategoryDisplay => 'Display';

  @override
  String get fontCategoryHandwriting => 'Handwriting';

  @override
  String get fontCategoryMonospace => 'Monospace';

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
  String get brushSettingsPaperGrain => 'Paper grain';

  @override
  String get brushSettingsBristleStreaks => 'Bristle streaks';

  @override
  String get brushSettingsDryBrush => 'Dry brush';

  @override
  String get colorPickerCurrentColorLabel => 'Current color';

  @override
  String get helpShortcutSettingsDesc =>
      'Assign keys on a keyboard or shortcut device (such as a left-hand keypad) to tools (down to a specific brush and size) or to actions such as undo, redo, play, frame stepping, select all, copy, cut and paste. Shortcuts work in both Canvas and Timeline. If a key combination is already used by another action, you’re asked before it’s replaced.';

  @override
  String get themePreviewCardTitle => 'Screen preview';

  @override
  String get themePreviewCardSubtitle => 'Project list sample';

  @override
  String themePreviewCardViewAll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tap to view all $count screens',
      one: 'Tap to view $count screen',
    );
    return '$_temp0';
  }

  @override
  String themePreviewCardViewAllClick(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Click to view all $count screens',
      one: 'Click to view $count screen',
    );
    return '$_temp0';
  }

  @override
  String get themePreviewCloseTooltip => 'Close preview';

  @override
  String get themePreviewSampleCaption => 'Color sample';

  @override
  String get themePreviewPreviousScreen => 'Previous screen';

  @override
  String get themePreviewNextScreen => 'Next screen';

  @override
  String get themePreviewHideControls => 'Hide controls';

  @override
  String get themePreviewShowControls => 'Show controls';

  @override
  String get themePreviewThumbnailSemantics =>
      'Miniature of the project list drawn with the current theme';

  @override
  String get themePreviewScreenSplash => 'Launch Screen';

  @override
  String get themePreviewScreenProjects => 'Project List';

  @override
  String get themePreviewScreenProjectDetail => 'Project Details';

  @override
  String get themePreviewScreenCanvas => 'Canvas Mode';

  @override
  String get themePreviewScreenTimeline => 'Timeline Mode';

  @override
  String get themePreviewScreenExport => 'Export Work';

  @override
  String get themePreviewScreenSaves => 'Save Management';

  @override
  String get themePreviewScreenWorkDetail => 'Work Plaza: Work Details';

  @override
  String get themePreviewScreenPost => 'Work Plaza: Post a Work';

  @override
  String get themePreviewScreenAuthor => 'Creator’s Works';

  @override
  String get themePreviewScreenNotifications => 'Notifications';

  @override
  String get themePreviewSampleProjectName => 'My first animation';

  @override
  String get themePreviewSampleWorkTitle1 => 'A Promise After the Rain';

  @override
  String get themePreviewSampleWorkTitle2 => 'Adventure at Dawn';

  @override
  String get themePreviewSampleWorkTitle3 => 'The Last Melody';

  @override
  String get themePreviewSampleArtist => 'Sample Artist';

  @override
  String get themePreviewSampleStudio => 'Asakaze Studio';

  @override
  String get themePreviewSampleDescriptionLabel => 'Description';

  @override
  String get themePreviewSampleDescriptionHint => 'Add a description';

  @override
  String get workspaceToolbarSizeLabel => 'Tool icon size';

  @override
  String get pcLayoutAutoFoldTitle => 'Fold tool windows automatically';

  @override
  String get pcLayoutAutoFoldHelp =>
      'The least recently used windows fold away temporarily, but only when windows still don’t fit after being shortened. The window you’re using stays open, and folded windows come back when there’s room again. When off, the column only scrolls.';

  @override
  String get pcLayoutResetWorkspace => 'Reset workspace';

  @override
  String get pcLayoutInstruction =>
      'Drag a window’s edge in the preview to change its width or height. Press and hold the handle at its top left to move it or swap it with another window. Pinch to zoom.';

  @override
  String get brushNibWidthRatio => 'Tip width relative to height';

  @override
  String get brushFoldEndTaper => 'Folded tip taper';

  @override
  String get timelineSelectionScenes => 'Scenes';

  @override
  String get timelineSelectionClips => 'Material clips';

  @override
  String get helpShowAllTopics => 'Show all topics';

  @override
  String get transferExportFileFailed => 'Could not create the transfer file.';

  @override
  String get transferImportFileFailed => 'Could not read the transfer file.';

  @override
  String get transferImportInterrupted =>
      'The import stopped before it was complete. Items already imported are still available.';

  @override
  String get transferImportStepSettings => 'Settings, themes, and palettes';

  @override
  String get transferImportStepDeviceData =>
      'Device preferences and saved items';

  @override
  String get transferImportStepProjects => 'Projects';

  @override
  String get transferImportCompletedSteps => 'Completed steps';

  @override
  String get transferImportFailedStep =>
      'Interrupted step (some changes may have been applied)';

  @override
  String get transferImportPendingSteps => 'Steps that did not start';

  @override
  String get communityChannelRefreshRetry =>
      'Could not refresh YouTube channel information. Please try again.';

  @override
  String get timelineAutofillBatchCancelled => 'Autofill cancelled.';

  @override
  String timelineAutofillFailedFrames(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Autofill could not complete $count frames.',
      one: 'Autofill could not complete 1 frame.',
    );
    return '$_temp0';
  }

  @override
  String get timelineAutofillFileError =>
      'Some file data could not be accessed.';

  @override
  String get timelineAutofillProcessingError =>
      'An error occurred while processing the artwork.';

  @override
  String get timelineAutofillBatchFailed =>
      'Autofill stopped because of an error.';

  @override
  String get pcBinEmpty => 'No materials yet';

  @override
  String pcBinSceneFrames(int count) {
    return '$count frames';
  }

  @override
  String get pcInspectorHint =>
      'Select a material on the timeline to adjust its position, size, opacity and more here.';

  @override
  String get pcPaneInspector => 'Details';

  @override
  String get pcPaneProgram => 'Preview';

  @override
  String get pcTimelineZoomIn => 'Zoom In Timeline';

  @override
  String get pcTimelineZoomOut => 'Zoom Out Timeline';

  @override
  String get communityTagLockedMessage =>
      'This tag is locked. Only the creator can edit it.';

  @override
  String get communityTagEditPrompt => 'Edit this tag?';

  @override
  String get communityTagSearchAction => 'Search this tag';

  @override
  String get communityTagDeleteConfirm => 'Delete this tag?';

  @override
  String get communityTagLockAction => 'Lock';

  @override
  String get communityTagUnlockAction => 'Unlock';

  @override
  String get communityTagUnlockBeforeDelete =>
      'The creator must unlock this tag before it can be deleted.';

  @override
  String get settingsSupportTitle => 'Help and contact';

  @override
  String get settingsSupportEmailCopied => 'Email address copied';

  @override
  String get settingsGroupGeneral => 'General';

  @override
  String get settingsGroupDrawing => 'Drawing & Input';

  @override
  String get settingsGroupAppearance => 'Look & Layout';

  @override
  String get settingsGroupDataSupport => 'Data & Support';

  @override
  String get settingsSupportForm => 'Open the contact form';

  @override
  String get settingsSupportLinkFailed => 'Could not open the contact form.';

  @override
  String get settingsRateAppTitle => 'Rate the app';

  @override
  String get settingsRateAppSubtitle => 'Write a rating or review in the store';

  @override
  String get settingsRateAppLinkFailed => 'Could not open the store.';

  @override
  String get canvasToolbarToggleTooltip => 'Show or hide the toolbar';

  @override
  String get canvasFrameStripToggleTooltip => 'Show or hide the frame strip';

  @override
  String get canvasFirstPanelsHint =>
      'Choose a brush with “Brush Settings” and a color with the color circle on the toolbar at the bottom. If you can’t see these buttons, scroll the toolbar sideways.';

  @override
  String get canvasEdgeDoubleTapHint =>
      'Double-tap the edge of the screen to move to the previous or next frame';

  @override
  String get canvasFirstPanelsHintPc =>
      'The brush and colour panels are open. You can show or hide panels from the “PC layout settings” button at the top right.';

  @override
  String get windowHeightRecommendation =>
      'The window height is below 800 px, so parts of the screen may be cut off. We recommend making the window taller.';

  @override
  String get layerPanelToggleFolderTooltip => 'Expand or collapse the folder';

  @override
  String get layerPanelShowLayerTooltip => 'Show layer';

  @override
  String get layerPanelHideLayerTooltip => 'Hide layer';

  @override
  String get layerPanelMergeDownTooltip => 'Merge with the layer below';

  @override
  String get timelineVideoTrackShowingFrames =>
      'Showing video frames (tap to show the sound waveform)';

  @override
  String get timelineVideoTrackShowingWaveform =>
      'Showing the sound waveform (tap to show video frames)';

  @override
  String get timelineVideoSoundFollowsSpeed =>
      'Play the sound at the same speed';

  @override
  String get timelineVideoSoundFollowsSpeedHint =>
      'When off, the sound plays at normal speed from the start of the clip and only the picture changes speed.';

  @override
  String get timelinePitchLabel => 'Pitch (semitones)';

  @override
  String get timelinePitchHint =>
      'Changing the speed keeps the pitch. Raise or lower just the pitch here. Match the speed gives the pitch a tape would have at this speed.';

  @override
  String get timelinePitchMatchSpeed => 'Match the speed';

  @override
  String get timelinePitchReset => 'Original pitch';

  @override
  String get timelinePitchInputLabel => 'Type semitones';

  @override
  String get timelinePitchInvalid =>
      'Enter a number from -24 to +24 (decimals are fine).';

  @override
  String get keyframeRetimeTitle => 'Keyframe speed';

  @override
  String get keyframeRetimeHint =>
      'Changes the spacing of the keys in the chosen range to match the speed. Their values and easing stay the same, and keys outside the range do not move.';

  @override
  String get keyframeRetimeFrom => 'First key of the range';

  @override
  String get keyframeRetimeTo => 'Last key of the range';

  @override
  String get keyframeRetimeClash =>
      'This speed would put two keys on one frame, pass a key after the range, or go past the end of the scene.';

  @override
  String keyframeRetimePreview(String before, String after) {
    return 'Key positions: $before → $after';
  }

  @override
  String get keyframePreviewGestureHint =>
      'Drag the preview to move. Pinch or twist to resize or rotate.';

  @override
  String get settingsAccountDeletionTitle => 'Delete your NIARIM account';

  @override
  String get accountDeletionConfirmTitle => 'Delete your account?';

  @override
  String get accountDeletionConfirmBody =>
      'Deleting your account removes access to the Opals, missions, and premium subscription tied to it. This cannot be undone. After confirming, the procedure page on the official site opens.';

  @override
  String get accountDeletionConfirmButton => 'Delete account';

  @override
  String get settingsAccountDeletionSubtitle =>
      'Continue on the official website';

  @override
  String get settingsAccountDeletionLinkFailed =>
      'Could not open the account deletion page.';

  @override
  String get settingsCommerceDisclosure =>
      'Legal Notice (Specified Commercial Transactions Act)';

  @override
  String get settingsCommerceDisclosureLinkFailed =>
      'Couldn’t open the Legal Notice page.';

  @override
  String get communitySampleReportUnavailable =>
      'Sample works and creators can’t be reported.';

  @override
  String get communityReportAuthor => 'Report creator';

  @override
  String get communityReportReason =>
      'Reason for report (visible only to moderators). For a child-safety concern, start with [CSAE].';

  @override
  String get communityReportSend => 'Send report';

  @override
  String get communityReportSent => 'Report sent to the moderation team';

  @override
  String get communityChildSafetyStandards => 'Read our Child Safety Standards';

  @override
  String get communityModerationSaved => 'Changes saved';

  @override
  String get communityModerationFailed =>
      'Could not complete this action. Try again later.';

  @override
  String get communityBlockAuthor => 'Block creator';

  @override
  String get communityUnblockAuthor => 'Unblock creator';

  @override
  String get communityBlockPrivacyNotice =>
      'While signed in to Work Plaza, neither of you will see the other’s posts. Any follows between you also end and don’t come back if you unblock. The creator won’t be notified.';

  @override
  String get communityBlockedUsers => 'Blocked creators';

  @override
  String get communityBlockedUsersEmpty => 'You haven’t blocked any creators.';

  @override
  String get canvasViewActions => 'Canvas view';

  @override
  String get canvasViewZoomIn => 'Zoom in';

  @override
  String get canvasViewZoomOut => 'Zoom out';

  @override
  String get canvasViewActualPixels => 'Actual size';

  @override
  String get canvasViewRotateLeft => 'Rotate left';

  @override
  String get canvasViewRotateRight => 'Rotate right';

  @override
  String get canvasViewResetRotation => 'Reset rotation';

  @override
  String get canvasViewFlipHorizontal => 'Flip view horizontally';

  @override
  String get canvasViewFlipVertical => 'Flip view vertically';

  @override
  String get projectDetailShowPlaybackControls => 'Show playback controls';

  @override
  String get projectDetailHidePlaybackControls => 'Hide playback controls';

  @override
  String get filterSaveSettings => 'Save these settings';

  @override
  String get filterLoadSettings => 'Apply saved settings';

  @override
  String get filterSettingsName => 'Settings name';

  @override
  String get filterSettingsEmpty =>
      'There are no saved settings for this filter.';

  @override
  String get filterSettingsSaved => 'Filter settings saved';

  @override
  String get filterSettingsOverwriteTitle =>
      'Settings with this name already exist';

  @override
  String filterSettingsOverwriteBody(String name) {
    return '“$name” is already saved. Overwrite it with the current settings? The previously saved settings will be lost.';
  }

  @override
  String get makingRecordProject => 'Record the making-of for this project';

  @override
  String get makingRecordProjectHint =>
      'Off by default. When on, only the parts that changed are recorded each time you draw, undo or redo. Uses device storage.';

  @override
  String get makingStartFrame => 'Start frame';

  @override
  String get makingPlay => 'Play the making-of';

  @override
  String get makingTitle => 'Making-of';

  @override
  String get makingEmpty =>
      'There is no making-of history for this project. Turn on recording when you create a new project, or enable it in the project details, and then keep working.';

  @override
  String get makingEmptyRecordingOn =>
      'Recording is on. As you draw on the canvas, the making-of is recorded here.';

  @override
  String get makingLoadFailed => 'Could not load the making-of history';

  @override
  String get makingStorageLimit =>
      'The 2 GB limit for making-of history has been reached. Recording has stopped; existing history is kept.';

  @override
  String get makingExportLength => 'Video length';

  @override
  String makingExportLengthOriginal(String duration) {
    return 'Original length ($duration)';
  }

  @override
  String get makingExportSpeedOriginal => 'Original speed';

  @override
  String makingExportSpeedTimes(int times) {
    return '$times× speed';
  }

  @override
  String makingExportLengthWithSpeed(String duration, String speed) {
    return '$duration (about $speed× speed)';
  }

  @override
  String get makingFormatWebm => 'WebM';

  @override
  String get makingExportLabel => 'Export the making-of';

  @override
  String get makingExportComplete => 'Making-of video exported.';

  @override
  String get makingExportFailed => 'Could not export the making-of video.';

  @override
  String get makingDeleteHistory => 'Delete making-of history';

  @override
  String get makingDeleteHistoryConfirm =>
      'Delete all making-of snapshots and history for this project? This cannot be undone.';

  @override
  String get makingDeleteFailed => 'Could not delete the making-of history.';

  @override
  String get makingHistoryDeleted => 'Making-of history deleted.';

  @override
  String makingFrameCounter(int current, int total) {
    return 'Snapshot $current / $total';
  }

  @override
  String get makingSkipToFirst => 'Skip to first snapshot';

  @override
  String get makingStepBack => 'Step back one snapshot';

  @override
  String get makingStepForward => 'Step forward one snapshot';

  @override
  String get makingSkipToLast => 'Skip to last snapshot';

  @override
  String get opalGiftPresentBox => 'Present box';

  @override
  String opalGiftUnclaimedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count presents to receive',
      one: '$count present to receive',
    );
    return '$_temp0';
  }

  @override
  String get opalGiftPresentEmpty => 'No presents to receive';

  @override
  String get opalGiftPresentEmptyHint =>
      'Presents from the NIARIM team arrive here. Presents past their deadline are not shown.';

  @override
  String get opalGiftClaim => 'Receive';

  @override
  String get opalGiftClaimed => 'Received';

  @override
  String opalGiftClaimUntil(DateTime deadline) {
    final intl.DateFormat deadlineDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String deadlineString = deadlineDateFormat.format(deadline);

    return 'Receive by $deadlineString';
  }

  @override
  String opalGiftReceived(String amount) {
    return 'You received $amount.';
  }

  @override
  String get opalGiftPresentExpired =>
      'The deadline for this present has passed.';

  @override
  String get opalGiftPresentEnded => 'This present can no longer be received.';

  @override
  String get opalGiftLoadFailed => 'Could not load your presents.';

  @override
  String get opalGiftReload => 'Try again';

  @override
  String get opalGiftClaimFailed =>
      'Could not receive it. Check your connection and try again.';

  @override
  String get opalGiftSignInRequired =>
      'Your Google sign-in has expired. Please sign in again.';

  @override
  String get opalCouponEnter => 'Enter a coupon code';

  @override
  String get opalCouponIntro =>
      'Enter a coupon code shared on social media or elsewhere to receive Opals.';

  @override
  String get opalCouponOfferTitle => 'Have a coupon code?';

  @override
  String get opalCouponOfferBody =>
      'Enter your coupon code to receive Opals. You can also enter it later on the Opals & rewards screen.';

  @override
  String get opalCouponField => 'Coupon code';

  @override
  String get opalCouponFieldHint => 'Example: ABCD-2345-EFGH';

  @override
  String get opalCouponFieldHelper => 'Case, spaces and hyphens do not matter';

  @override
  String get opalCouponLater => 'Later';

  @override
  String get opalCouponErrorFormat =>
      'A code has 4 to 32 letters and digits. Check what you entered.';

  @override
  String get opalCouponErrorNotFound =>
      'This coupon code was not found. Check what you entered.';

  @override
  String get opalCouponErrorEnded =>
      'This coupon is no longer being given out.';

  @override
  String get opalCouponErrorExpired => 'This coupon has expired.';

  @override
  String get opalCouponErrorNotYet =>
      'This coupon cannot be used yet. Enter it after the giveaway starts.';

  @override
  String get opalCouponErrorLimit => 'This coupon has reached its limit.';

  @override
  String get opalCouponErrorUsed =>
      'This account has already used this coupon.';

  @override
  String get opalCouponErrorNewOnly =>
      'This coupon is only for newly registered accounts.';

  @override
  String get opalCouponErrorNotEligible =>
      'This account cannot use this coupon.';

  @override
  String get opalCouponErrorRateLimited =>
      'Too many attempts. Wait about an hour, then try again.';

  @override
  String get rewardUnlockHistoryPresent => 'Present';

  @override
  String get rewardUnlockHistoryCoupon => 'Coupon';

  @override
  String loginAdDoubleEarned(String amount) {
    return 'You earned $amount';
  }

  @override
  String loginAdDoubleOffer(String amount) {
    return 'Watch an ad to earn $amount more, double the usual ad reward';
  }

  @override
  String loginAdDoubleRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You can watch $count more double-reward ads today',
      one: 'You can watch $count more double-reward ad today',
    );
    return '$_temp0';
  }

  @override
  String get loginAdDoubleWatch => 'Watch ad';

  @override
  String get loginAdDoubleCheckAgain => 'Check again';

  @override
  String get loginAdDoubleEnded =>
      'Double-reward ads have ended. They come back when you claim your next login bonus.';

  @override
  String get loginAdDoublePaused => 'Double-reward ads are temporarily paused';

  @override
  String get loginAdDoubleOfferChanged =>
      'The ad reward has changed. Check the new amount and try again.';

  @override
  String get rewardUnlockHistoryAdDouble => 'Rewarded ad (double)';

  @override
  String opalEarnedMission(String mission) {
    return 'Mission complete: $mission';
  }

  @override
  String opalEarnedPeriodicMission(String mission, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'daily',
      'week': 'weekly',
      'other': 'monthly',
    });
    return 'Mission complete: $mission ($_temp0)';
  }

  @override
  String opalEarnedLoginMilestone(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Bonus for $days total login days',
      one: 'Bonus for $days total login day',
    );
    return '$_temp0';
  }

  @override
  String get opalEarnedLoginDaily => 'Login bonus';

  @override
  String opalEarnedPresent(String title) {
    return 'Present: $title';
  }

  @override
  String opalEarnedCoupon(String code) {
    return 'Coupon: $code';
  }

  @override
  String get filterSelectionTargetNote =>
      'The selection itself is the target. Only filters that reshape it are shown. Filters that only change colours, or draw onto a new layer, do nothing to a selection, so they are hidden.';

  @override
  String get filterNotForSelection =>
      'This filter cannot be used on the selection itself. Choose a filter that reshapes it, such as a blur, a warp, or pixel art.';

  @override
  String get layerPanelMenuSelectionFromLayer => 'Make selection from layer';

  @override
  String get privacyPolicyOnlineLink => 'Open the online privacy policy';

  @override
  String get licenseTermsOnlineLink => 'Open the online Terms of Service';

  @override
  String get unsavedChangesDiscard => 'Discard and go back';

  @override
  String get paletteColorRemoved => 'Removed the color from the palette';

  @override
  String paletteColorSemantics(String hex) {
    return 'Color $hex. Tap to select, long-press to remove';
  }

  @override
  String get communityPlazaMenuTooltip => 'Menu';

  @override
  String get communityPlazaMenuSwitchAccount => 'Switch account';

  @override
  String get communityPlazaMenuAddAccount => 'Add account';

  @override
  String get communityPlazaMenuInUse => 'In use';

  @override
  String get communityPlazaMenuFreePlan => 'Free plan';

  @override
  String get communityPlazaMenuPremiumPlan => 'Premium';

  @override
  String communityPlazaMenuTapToSwitch(String plan) {
    return '$plan · Tap to switch';
  }

  @override
  String get communityPlazaMenuSwitchNote =>
      'Switching also changes your posts and opals to that account’s.';

  @override
  String communityPlazaMenuBalance(int amount) {
    return 'Balance $amount';
  }

  @override
  String get communityPlazaMenuPremiumCheck => 'Check contract status';

  @override
  String get communityPlazaMenuMuteSettingsSub => 'Words, tags and users';

  @override
  String get autofillReferenceImageTitle => 'Reference line art';

  @override
  String get autofillReferenceImageHint =>
      'Load line art with a transparent background and tap where each part is. The tapped area is painted in that part’s colour, with the part name beside the image.';

  @override
  String get autofillReferenceImageLoad => 'Load reference line art';

  @override
  String get autofillReferenceImageChange => 'Change reference line art';

  @override
  String get autofillReferenceImageRemove => 'Remove reference line art';

  @override
  String get autofillReferenceTapTransparent => 'Please tap a transparent area';

  @override
  String get autofillReferenceZoomIn => 'Zoom in';

  @override
  String get autofillReferenceZoomOut => 'Zoom out';

  @override
  String get autofillReferencePan => 'Move';

  @override
  String get autofillReferenceOpenColorScreen => 'Set colours by tapping';

  @override
  String get crossPlatformMissionTitle => 'Phone × Windows link mission';

  @override
  String get crossPlatformMissionGoal =>
      'Sign in with the same account on both the phone app and the Windows app';

  @override
  String get crossPlatformMissionMobile => 'Phone app';

  @override
  String get crossPlatformMissionWindows => 'Windows app';

  @override
  String get crossPlatformMissionUnavailable =>
      'Could not load the link mission';
}
