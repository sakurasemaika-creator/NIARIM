// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get brushFoldTriggerDepthRatio => '접힘 시작 곡선 깊이(펜 두께 대비)';

  @override
  String get homeTabProjects => '프로젝트';

  @override
  String get homeTabShared => '공유';

  @override
  String get homeTabTrash => '휴지통';

  @override
  String get homeTabWorks => '작품 목록';

  @override
  String get homeTabBookmarked => '북마크됨';

  @override
  String get homeBookmarkedEmptyTitle => '표시할 수 있는 북마크 작품이 없습니다';

  @override
  String get homeBookmarkedEmptyBody =>
      '작품 광장에서 마음에 드는 공개 작품을 북마크하면 여기에 표시됩니다.';

  @override
  String get homeBookmarkedHiddenTitle => '북마크는 저장되어 있습니다';

  @override
  String get homeBookmarkedHiddenBody =>
      '표시 필터 또는 작품 공개 상태로 인해 작품이 보이지 않을 수 있습니다. 작품 광장에서 표시 필터를 확인하세요.';

  @override
  String get homeBookmarkedLoading => '북마크를 불러오는 중…';

  @override
  String get homeBookmarkedLoadFailed => '북마크를 불러오지 못했습니다';

  @override
  String get homeBookmarkedSignInBody =>
      '저장된 북마크를 불러오려면 작품 광장에서 Google 계정을 연결하세요.';

  @override
  String get homeSearchHint => '프로젝트 이름으로 검색';

  @override
  String get homeSearchHintWorks => '작품 이름으로 검색';

  @override
  String get homeSearchHintShared => '공유 파일 이름으로 검색';

  @override
  String get homeSearchHintTrash => '휴지통에서 이름으로 검색';

  @override
  String get homeBackToSplashTooltip => '시작 화면으로 돌아가기';

  @override
  String get homeFavoritesOnly => '즐겨찾기';

  @override
  String get homeAddSheetNewProject => '새 프로젝트';

  @override
  String get homeAddSheetNewFolder => '새 폴더';

  @override
  String get homeSelectionAllSelect => '전체 선택';

  @override
  String get homeSelectionAllDeselect => '전체 선택 해제';

  @override
  String homeSelectionCount(int count) {
    return '$count개 선택됨';
  }

  @override
  String get homeMoveToTrash => '휴지통으로 이동';

  @override
  String homeMoveToTrashConfirm(int count) {
    return '$count개 항목을 휴지통으로 이동하시겠습니까?';
  }

  @override
  String get commonMove => '이동';

  @override
  String get homeShareFileDialogTitle => '공유 파일';

  @override
  String homeSharedFileTooLarge(String size) {
    return '공유 파일이 너무 커서 열 수 없습니다. 이 기기에서는 $size 이하의 파일을 열 수 있습니다.';
  }

  @override
  String homeSharedFileNoSpace(String size) {
    return '기기의 저장 공간이 부족해서 공유 파일을 열 수 없습니다. 저장 공간을 $size 이상 더 확보한 후 다시 열어 주세요.';
  }

  @override
  String get homeSharedFileUnreadable =>
      '공유 파일을 열 수 없습니다. 파일을 다시 저장한 뒤 열어 주세요.';

  @override
  String get homeShareFileDialogContent =>
      '이 공유 파일의 작품을 “공유”의 “받은 파일”에 저장하시겠습니까?';

  @override
  String homeMissingFontsSnackbar(String names) {
    return '누락된 폰트가 있습니다: $names';
  }

  @override
  String get homeSharedImportedSnackbar => '“공유”의 “받은 파일”에 추가되었습니다';

  @override
  String get homeSharedImportedWithAutofillSnackbar =>
      '“공유”의 “받은 파일”에 추가하고 자동 채색 설정도 가져왔습니다';

  @override
  String homeSharedImportFailedSnackbar(String error) {
    return '공유 파일을 불러오지 못했습니다: $error';
  }

  @override
  String get homeViewModeLarge => '크게';

  @override
  String get homeViewModeMedium => '보통';

  @override
  String get homeViewModeSmall => '작게';

  @override
  String get homeViewModeDetail => '상세';

  @override
  String get homeViewLayoutHeading => '표시 형식';

  @override
  String get homeViewLayoutTiles => '타일';

  @override
  String get homeViewSizeHeading => '크기';

  @override
  String get homeSortFieldName => '이름';

  @override
  String get homeSortFieldUpdated => '수정일';

  @override
  String get homeSortDirectionAscTooltip => '오름차순(탭하면 내림차순으로 전환)';

  @override
  String get homeSortDirectionDescTooltip => '내림차순(탭하면 오름차순으로 전환)';

  @override
  String get homeSharedEmpty => '공유된 프로젝트가 없습니다';

  @override
  String homeProjectMeta(int fps, String duration) {
    return '${fps}fps · $duration초';
  }

  @override
  String get homeTrashLoadingFiles => '내보낸 작품과 내가 만든 공유 파일을 불러오는 중…';

  @override
  String get homeTrashEmpty => '휴지통이 비어 있습니다';

  @override
  String homeTrashNoMatchTitle(String query) {
    return '휴지통에 “$query”에 해당하는 항목이 없습니다';
  }

  @override
  String get homeTrashNoKindTitle => '휴지통에 선택한 종류의 항목이 없습니다';

  @override
  String homeTrashNoKindMatchTitle(String query) {
    return '선택한 종류 중 “$query”에 해당하는 항목이 없습니다';
  }

  @override
  String homeTrashDeletedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString 삭제됨';
  }

  @override
  String get homePermanentDelete => '완전 삭제';

  @override
  String get homePermanentDeleteConfirmTitle => '완전히 삭제하시겠습니까?';

  @override
  String get homePermanentDeleteConfirmBody => '이 작업은 되돌릴 수 없습니다.';

  @override
  String get homeWorksEmpty => '내보낸 작품이 없습니다';

  @override
  String get homeWorksEmptyHint => '타임라인에서 동영상이나 GIF를 내보내면 여기에 표시됩니다.';

  @override
  String get homeWorkFolderEmpty => '이 폴더에는 내보낸 작품이 없습니다';

  @override
  String get homeSharedFolderEmpty => '이 폴더에는 공유된 프로젝트가 없습니다';

  @override
  String homeDeleteFolderKeepContents(String name) {
    return '“$name” 폴더를 삭제합니다. 안의 항목은 목록으로 돌아가며 삭제되지 않습니다.';
  }

  @override
  String get homeShareOpenWith => '공유·사진 앱 등으로 열기';

  @override
  String get homePreviewFailed => '미리보기를 재생할 수 없습니다';

  @override
  String get homeFirstLaunchMessage => '손그림 애니메이션을 제작할 수 있습니다';

  @override
  String get homeFirstLaunchStart => '시작하기';

  @override
  String get homeFirstLaunchSaveFailed =>
      '이 안내를 확인했다는 기록을 저장하지 못했습니다. “시작하기”를 다시 눌러 주세요.';

  @override
  String get settingsScreenTitle => '설정';

  @override
  String get settingsBasicTitle => '기본';

  @override
  String get settingsBasicSubtitle => 'FPS·언어·그리기 영역';

  @override
  String get settingsBasicSheetTitle => '기본 설정';

  @override
  String get settingsDefaultFps => '기본 FPS';

  @override
  String get settingsDefaultFpsSubtitle => '새 프로젝트 만들기 화면의 초기값';

  @override
  String get settingsLanguage => '언어';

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
  String get settingsSearchHint => '설정 검색...';

  @override
  String get settingsPerformanceTitle => '성능';

  @override
  String get settingsPerformanceSubtitle => '품질 설정·실행 취소 횟수·휴지통·동작 속도';

  @override
  String get settingsGestureTitle => '제스처';

  @override
  String get settingsGestureSubtitle => '두 손가락 탭·길게 누르기';

  @override
  String get settingsPenTitle => '펜 입력';

  @override
  String get settingsPenSubtitle => '필압·기울기·펜 버튼';

  @override
  String get settingsWorkspaceTitle => '작업 공간';

  @override
  String get settingsWorkspaceSubtitle => '도구 모음 편집·패널 배치';

  @override
  String get settingsBucketTitle => '페인트 통 채우기';

  @override
  String get settingsBucketSubtitle => '허용 오차·확장·선 아래로 파고들기';

  @override
  String get settingsThemeTitle => '테마·외관';

  @override
  String get settingsThemeSubtitle => '테마 배색·글자색·배경색';

  @override
  String get settingsNotificationsSubtitle => '이 기기의 푸시 알림, 작품 게시 및 공개';

  @override
  String get settingsWatermarkTitle => '워터마크';

  @override
  String get settingsWatermarkSubtitle => '커스텀 워터마크';

  @override
  String get settingsTransferTitle => '데이터 이전';

  @override
  String get settingsTransferSubtitle => '설정·소재·브러시를 다른 기기로 내보내기/가져오기';

  @override
  String get settingsStorageSubtitle => '용량 내역 확인·정리·모든 데이터 삭제';

  @override
  String get settingsFontTitle => '폰트 관리';

  @override
  String get settingsFontSubtitle => 'TTF/OTF 추가·검색·삭제';

  @override
  String get settingsNoResults => '해당하는 설정 항목을 찾을 수 없습니다';

  @override
  String get settingsTermsLicense => '이용약관·라이선스';

  @override
  String get settingsDrawingAreaTitle => '그리기 영역 초기값';

  @override
  String get settingsDrawingAreaHint => '새 프로젝트를 만들 때의 초기값으로 사용됩니다.';

  @override
  String get settingsDrawingAreaWiden => '그리기 영역 넓히기';

  @override
  String get settingsDrawingAreaScale => '배율';

  @override
  String settingsScaleValue(String scale) {
    return '$scale배';
  }

  @override
  String get commonCancel => '취소';

  @override
  String get commonReset => '초기화';

  @override
  String get commonCreate => '만들기';

  @override
  String get commonChange => '변경';

  @override
  String get commonDelete => '삭제';

  @override
  String get confirmDeleteGenericBody => '정말 삭제하시겠습니까? 이 작업은 되돌릴 수 없습니다.';

  @override
  String confirmDeleteNamedBody(String name) {
    return '“$name”을(를) 삭제하시겠습니까? 이 작업은 되돌릴 수 없습니다.';
  }

  @override
  String get commonFavoriteDeleteBlocked =>
      '즐겨찾기로 등록된 항목은 삭제할 수 없습니다. 먼저 즐겨찾기를 해제해 주세요.';

  @override
  String get commonSave => '저장';

  @override
  String commonSavedAsSnackbar(String name) {
    return '“$name”(으)로 저장했습니다';
  }

  @override
  String get commonRestore => '복원';

  @override
  String get commonClose => '닫기';

  @override
  String get commonRename => '이름 변경';

  @override
  String get commonCopy => '복사';

  @override
  String get commonCut => '잘라내기';

  @override
  String get commonPaste => '붙여넣기';

  @override
  String get commonDuplicate => '복제';

  @override
  String commonLabelWithValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get commonOk => '확인';

  @override
  String get gestureSettingsTitle => '제스처 설정';

  @override
  String get gestureTwoFingerTap => '두 손가락 탭';

  @override
  String get gestureThreeFingerTap => '세 손가락 탭';

  @override
  String get gestureFourOrMoreFingerTap => '네 손가락 이상 탭';

  @override
  String get gestureTwoFingerSwipe => '두 손가락 좌우 스와이프';

  @override
  String get gestureLongPress => '길게 누르기';

  @override
  String get gestureHoldEyedropperSection => '길게 눌러 색상 추출';

  @override
  String get gestureHoldEyedropperTitle => '길게 눌러 스포이트 실행';

  @override
  String get gestureHoldEyedropperHint =>
      '펜이나 지우개로 그리는 동안 손가락을 움직이지 않고 잠시 누르고 있으면 그 위치의 색상을 현재 색상으로 가져옵니다.';

  @override
  String get gestureHoldEyedropperDurationLabel => '유지 시간';

  @override
  String get gestureTouchSection => '손가락 제스처';

  @override
  String get gestureHoldEyedropperNeedsLongPress =>
      '위의 “길게 누르기”를 “스포이트”로 설정하면 사용할 수 있습니다.';

  @override
  String get gestureHoldEyedropperUseLongPress => '길게 누르기를 스포이트로 설정';

  @override
  String gestureHoldEyedropperSecondsValue(String seconds) {
    return '$seconds초';
  }

  @override
  String get gestureActionUndo => '실행 취소';

  @override
  String get gestureActionRedo => '다시 실행';

  @override
  String get gestureActionEyedropper => '스포이트';

  @override
  String get gestureActionPanTool => '손 도구';

  @override
  String get gestureActionEraserToggle => '지우개 전환';

  @override
  String get gestureActionBrushToggle => '브러시 전환';

  @override
  String get gestureActionFrameMove => '프레임 이동';

  @override
  String get gestureActionNextTool => '도구 빠른 전환';

  @override
  String get gestureActionOnionSkinToggle => '어니언 스킨 켜기/끄기';

  @override
  String get gestureActionNone => '아무 작업 안 함';

  @override
  String get homeDrawerAppTagline => '손그림 애니메이션 제작 앱';

  @override
  String get homeDrawerAutofillPreset => '자동 채색 설정';

  @override
  String get homeDrawerSettings => '설정';

  @override
  String get gestureActionNoneShort => '없음';

  @override
  String get pressureTryDrawHint =>
      '이 설정으로 시험 삼아 그려볼 수 있습니다(펜의 경우 실제 필압이 반영됩니다)';

  @override
  String get pressureTryDrawClear => '지우기';

  @override
  String get penSettingsStabilizationSection => '손떨림 보정';

  @override
  String get penSettingsStabilizationStrength => '강도';

  @override
  String get penSettingsStabilizationHint =>
      '펜 끝의 작은 떨림을 줄여 선을 매끄럽게 만듭니다. 강할수록 떨림은 줄지만 선이 펜 끝보다 조금 늦게 따라옵니다. 0이면 보정하지 않습니다. 모든 브러시에 같은 강도로 적용됩니다.';

  @override
  String get penSettingsTitle => '펜 입력 설정';

  @override
  String get penSettingsPalmRejectionTitle => '손바닥 터치 방지';

  @override
  String get penSettingsPalmRejectionHint =>
      '펜을 사용하는 동안 한 손가락 터치로 인한 오작동을 방지합니다. 두 손가락 이상의 제스처는 계속 사용할 수 있습니다.';

  @override
  String get penSettingsCurveSection => '필압 곡선';

  @override
  String get penSettingsCurveHint =>
      '약하게 설정할수록 필압의 상승이 완만해지고, 강하게 설정할수록 급격해집니다.';

  @override
  String get penSettingsCurveWeak => '약함';

  @override
  String get penSettingsCurveNormal => '보통';

  @override
  String get penSettingsCurveStrong => '강함';

  @override
  String get penSettingsCurveCustom => '사용자 지정';

  @override
  String get penSettingsCustomGraphHint =>
      '그래프의 빈 곳을 탭하면 점을 추가하고, 점을 드래그하면 이동, 더블 탭하면 삭제할 수 있습니다(시작점과 끝점은 삭제할 수 없습니다).';

  @override
  String get penSettingsGraphAxes => '가로: 펜의 필압, 세로: 선 굵기·농도에 반영되는 정도';

  @override
  String get penSettingsResetCurveButton => '기본값으로 재설정';

  @override
  String get penSettingsPerBrushNote =>
      '※ 필압의 “크기/불투명도에 반영” 설정은 브러시별 개별 설정입니다(브러시 설정 패널에서 변경).';

  @override
  String get penSettingsButtonSection => '펜 버튼 설정';

  @override
  String get penSettingsButton1 => '버튼 1';

  @override
  String get penSettingsButton2 => '버튼 2';

  @override
  String get bucketSettingsTitle => '페인트 통 채우기 설정';

  @override
  String get bucketSettingsToleranceSection => '색상 허용 오차';

  @override
  String get bucketSettingsToleranceHint =>
      '탭한 위치의 색상과 얼마나 차이가 나도 같은 영역으로 볼지 조정합니다. 값이 클수록 색 경계가 흐릿해도 채우기가 더 넓게 퍼집니다.';

  @override
  String get bucketSettingsExpandSection => '확장';

  @override
  String get bucketSettingsExpandHint =>
      '채운 영역을 경계 바깥으로 지정한 px만큼 넓혀, 선화와의 미세한 틈(칠 누락)을 덮습니다.';

  @override
  String get bucketSettingsUnderLineTitle => '선 아래로 파고들기';

  @override
  String get bucketSettingsUnderLineHint =>
      '확장된 부분을 선화 위에 그대로 덮지 않고, 선의 모습은 유지한 채 기존 픽셀 뒤쪽으로 채우기 색을 밀어 넣습니다. 선의 안티에일리어싱 부분에 틈이 잘 생기지 않습니다.';

  @override
  String get bucketSettingsUnderLineDisabledHint => '“확장”이 0px이면 효과가 없습니다.';

  @override
  String fontCatalogSearchHint(int count) {
    return '폰트 이름으로 검색...(총 $count종)';
  }

  @override
  String get fontCatalogCategories => '글꼴 분류';

  @override
  String get fontCatalogAll => '전체';

  @override
  String get fontCatalogNoResults => '해당하는 폰트를 찾을 수 없습니다';

  @override
  String get rulerPanelTitle => '자';

  @override
  String get rulerTypeLine => '직선자';

  @override
  String get rulerTypeEllipse => '타원자';

  @override
  String get rulerTypeRadial => '집중선자';

  @override
  String get rulerTypeOnePoint => '1점 투시';

  @override
  String get rulerTypeTwoPoint => '2점 투시';

  @override
  String get rulerTypeThreePoint => '3점 투시';

  @override
  String get rulerTypeFisheye => '어안 투시';

  @override
  String get rulerTypeCurve => '곡선 자';

  @override
  String get rulerTypeRotational => '회전 대칭 자';

  @override
  String get rulerTypeRadialMirror => '방사 대칭 자';

  @override
  String get rulerTypeMirror => '선대칭 자';

  @override
  String get rulerSnap => '자에 스냅';

  @override
  String get rulerDivisions => '분할 수';

  @override
  String get compositionGuideTitle => '구도 가이드';

  @override
  String get compositionGuideGoldenSpiral => '황금 나선';

  @override
  String get compositionGuidePhiGrid => '황금비 그리드';

  @override
  String get compositionGuideGoldenTriangles => '황금 삼각형';

  @override
  String get compositionGuideRuleOfThirds => '삼분할 구도';

  @override
  String get compositionGuideDiagonalMethod => '대각선 구도';

  @override
  String get compositionGuideDynamicSymmetry => '다이내믹 대칭';

  @override
  String get compositionGuideRotate90 => '90° 회전';

  @override
  String get compositionGuideFlipHorizontal => '좌우 반전';

  @override
  String get compositionGuideHintLocked =>
      '황금비 고정. 비율을 유지하며 이동, 회전, 크기 조절을 할 수 있습니다.';

  @override
  String get compositionGuideHintFree =>
      '비율 자유. 각 모서리를 드래그해 너비와 높이를 조절할 수 있습니다.';

  @override
  String get transferScreenTitle => '데이터 이전(.niatra)';

  @override
  String get transferInstructionHint => '다른 기기로 이전할 항목을 선택하세요.';

  @override
  String get transferItemSettings => '설정';

  @override
  String get transferItemMaterials => '소재';

  @override
  String get transferItemBrush => '브러시';

  @override
  String get transferItemPresets => '자동 채색 설정';

  @override
  String get transferItemTheme => '테마';

  @override
  String get transferItemPalette => '팔레트(색상 선택기·픽셀 아트 전용)';

  @override
  String get transferProjectsSectionTitle => '제작 중인 프로젝트(선택 사항)';

  @override
  String get transferProjectsHint =>
      '이전할 내용에 포함할 프로젝트만 선택할 수 있습니다. 선택한 프로젝트는 소재·폰트를 포함해 통째로 이전됩니다.';

  @override
  String get transferProjectsEmpty => '프로젝트가 없습니다.';

  @override
  String get transferImport => '가져오기';

  @override
  String get transferExport => '내보내기';

  @override
  String get transferExportSuccessSnackbar => '.niatra 파일을 내보냈습니다';

  @override
  String get transferImportSuccessSnackbar => '.niatra 파일을 가져왔습니다';

  @override
  String transferImportAddedCopiesSnackbar(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '.niatra 파일을 가져왔습니다. 이 기기의 내용과 다른 $count개 항목은 이 기기의 것을 그대로 두고, 가져온 것을 “$name” 등의 이름으로 추가했습니다',
      one:
          '.niatra 파일을 가져왔습니다. 이 기기의 내용과 다른 1개 항목은 이 기기의 것을 그대로 두고, 가져온 것을 “$name”(으)로 추가했습니다',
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
          '가져온 단축키 “$name”($combo) 등 $count개는 이 기기에서 같은 키를 다른 동작에 쓰고 있어서 추가하지 않았습니다. 사용하려면 단축키 설정에서 다른 키로 추가하세요',
      one:
          '가져온 단축키 “$name”($combo)은(는) 이 기기에서 같은 키를 다른 동작에 쓰고 있어서 추가하지 않았습니다. 사용하려면 단축키 설정에서 다른 키로 추가하세요',
    );
    return '$_temp0';
  }

  @override
  String get folderManagementTitle => '폴더 관리';

  @override
  String get folderManagementCreateNew => '새로 만들기';

  @override
  String get folderManagementEmpty => '아직 폴더가 없습니다';

  @override
  String get folderCreateFailed => '폴더를 만들지 못했습니다. 다시 시도해 주세요.';

  @override
  String get folderChangesSaveFailed => '폴더 변경 사항을 저장하지 못했습니다. 다시 시도해 주세요.';

  @override
  String get folderChangesPartiallySaved =>
      '일부 변경 사항만 저장되었습니다. 목록을 확인하고 다시 시도해 주세요.';

  @override
  String get folderNameLabel => '폴더 이름';

  @override
  String get folderMoveToTitle => '폴더로 이동';

  @override
  String folderMoveSheetSemanticsLabel(String name) {
    return '“$name”을(를) 폴더로 이동';
  }

  @override
  String folderColorOptionSemanticsLabel(String code) {
    return '폴더 색상 $code';
  }

  @override
  String colorPickerCurrentColorSemanticsLabel(String code) {
    return '선택한 색상 $code';
  }

  @override
  String get folderNone => '폴더 없음';

  @override
  String folderMovedIntoSnackbar(String folder) {
    return '“$folder” 폴더로 이동했습니다';
  }

  @override
  String get folderMovedOutSnackbar => '폴더 밖으로 이동했습니다';

  @override
  String creativeFolderDeleteBody(String name) {
    return '“$name” 폴더를 삭제하시겠습니까? 안에 있는 소재는 “폴더 없음”으로 이동합니다.';
  }

  @override
  String get creativeAssetNameLabel => '이름';

  @override
  String creativeAssetNameEmptyHint(String defaultName) {
    return '비워 두면 “$defaultName”(으)로 만들어집니다.';
  }

  @override
  String get commonAdd => '추가';

  @override
  String get commonSearch => '검색';

  @override
  String get autofillPresetSelectionTitle => '사용할 자동 채색 설정';

  @override
  String get autofillPresetSelectionHint =>
      '이 프로젝트에서 사용하는 자동 채색 설정만 선택하면, 부위 할당 시 목록을 더 쉽게 볼 수 있습니다.';

  @override
  String autofillPresetSelectionPartCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 부위',
    );
    return '$_temp0';
  }

  @override
  String get autofillPresetSelectionButton => '사용할 자동 채색 설정 선택';

  @override
  String autofillPresetSelectionCountLabel(int count) {
    return '자동 채색 설정: $count개 선택됨';
  }

  @override
  String get commonEdit => '편집';

  @override
  String get commonFavoriteToggle => '즐겨찾기 전환';

  @override
  String get commonIncrease => '늘리기';

  @override
  String get commonDecrease => '줄이기';

  @override
  String get commonPlay => '재생';

  @override
  String get commonPause => '일시정지';

  @override
  String get fontCatalogDownloadTooltip => '폰트 다운로드';

  @override
  String get timelineBackToCanvasTooltip => '저장하고 캔버스로 돌아가기';

  @override
  String get timelineBackToProjectListTooltip => '프로젝트 목록으로 돌아가기';

  @override
  String get timelineBackToProjectListSaveButton => '저장하고 돌아가기';

  @override
  String get timelineSkipToStart => '첫 프레임으로 이동';

  @override
  String get timelineStepBack => '한 프레임 뒤로';

  @override
  String get timelineStepForward => '한 프레임 앞으로';

  @override
  String get timelineSkipToEnd => '마지막 프레임으로 이동';

  @override
  String get timelineLoopOnTooltip => '반복 재생: 켜짐 (탭하면 끄기)';

  @override
  String get timelineLoopOffTooltip => '반복 재생: 꺼짐 (탭하면 켜기)';

  @override
  String get quickToolPanelTitle => '빠른 도구 설정';

  @override
  String get quickToolBrushUnavailable => '브러시를 찾을 수 없습니다';

  @override
  String get quickToolEmpty => '등록된 도구가 없습니다';

  @override
  String get quickToolAddCurrentBrush => '현재 브러시 추가';

  @override
  String get quickToolEraser => '지우개';

  @override
  String get quickToolEyedropper => '스포이트';

  @override
  String get quickToolBucket => '페인트통';

  @override
  String quickToolSizeDialogTitle(String brushName) {
    return '$brushName 크기';
  }

  @override
  String get settingsShortcutTitle => '단축키 설정';

  @override
  String get settingsShortcutSubtitle => '키보드·왼손 장치에 도구와 동작을 할당';

  @override
  String get shortcutSettingsTitle => '단축키 설정';

  @override
  String get shortcutSettingsHint =>
      '키보드나 왼손 장치의 키에 도구(브러시·굵기까지 지정 가능)나 실행 취소/다시 실행 같은 동작을 할당할 수 있습니다. 캔버스·타임라인 양쪽에서 사용할 수 있습니다.';

  @override
  String get shortcutEmpty => '등록된 단축키가 없습니다';

  @override
  String get shortcutResetButton => '기본 단축키로 되돌리기';

  @override
  String get shortcutResetConfirmTitle => '기본 단축키로 되돌릴까요?';

  @override
  String get shortcutResetConfirmBody =>
      '추가한 단축키는 지워지고, 변경하거나 삭제한 단축키는 처음 할당으로 돌아갑니다.';

  @override
  String get shortcutResetConfirmAction => '되돌리기';

  @override
  String get shortcutResetDone => '기본 단축키로 되돌렸습니다.';

  @override
  String get shortcutCaptureTitle => '키를 눌러주세요';

  @override
  String get shortcutCaptureHint =>
      '설정하고 싶은 키 조합을 눌러주세요. Ctrl·Shift·Alt 등의 보조키도 함께 누를 수 있습니다. Esc로 취소합니다.';

  @override
  String shortcutChooseActionTitle(String combo) {
    return '$combo에 무엇을 할당하시겠습니까?';
  }

  @override
  String get shortcutActionTypeTool => '도구 선택';

  @override
  String get shortcutActionTypeCommand => '주요 동작';

  @override
  String get shortcutCommandUndo => '실행 취소';

  @override
  String get shortcutCommandRedo => '다시 실행';

  @override
  String get shortcutCommandToggleLayerPanel => '레이어 패널 전환 (캔버스)';

  @override
  String get shortcutCommandPlayPause => '재생/일시정지 (타임라인)';

  @override
  String get shortcutCommandPreviousFrame => '1프레임 뒤로 (타임라인)';

  @override
  String get shortcutCommandNextFrame => '1프레임 앞으로 (타임라인)';

  @override
  String get shortcutCommandSelectAll => '전체 선택';

  @override
  String get shortcutCommandCopy => '복사';

  @override
  String get shortcutCommandCut => '잘라내기';

  @override
  String get shortcutCommandPaste => '붙여넣기';

  @override
  String get shortcutConflictTitle => '이미 할당되어 있습니다';

  @override
  String shortcutBindingName(String key, String action) {
    return '$key: $action';
  }

  @override
  String shortcutConflictBody(String combo, String existingLabel) {
    return '$combo에는 이미 “$existingLabel”이(가) 할당되어 있습니다. 덮어쓰시겠습니까?';
  }

  @override
  String get shortcutConflictOverwrite => '덮어쓰기';

  @override
  String get materialListTitle => '소재 관리';

  @override
  String materialRemoveUnused(int count) {
    return '미사용 소재 삭제 ($count)';
  }

  @override
  String get materialEmptyTitle => '소재가 없습니다';

  @override
  String get materialEmptyHint => '타임라인에서 이미지·동영상·오디오를 추가하면\n여기에 표시됩니다';

  @override
  String get materialUsedLabel => '사용 중';

  @override
  String get materialUnusedLabel => '미사용';

  @override
  String get materialMissingLabel => '누락';

  @override
  String get materialDeleteTooltipUsed => '사용 중이라 삭제할 수 없습니다';

  @override
  String get materialRemoveOneConfirmTitle => '소재를 삭제하시겠습니까?';

  @override
  String get materialRemoveUnusedConfirmTitle => '미사용 소재를 일괄 삭제하시겠습니까?';

  @override
  String get materialRemoveUnusedConfirmBody =>
      '프로젝트 내 어디에서도 참조되지 않는 소재를 모두 삭제합니다. 이 작업은 되돌릴 수 없습니다.';

  @override
  String materialRemovedSnackbar(int count) {
    return '미사용 소재 $count개를 삭제했습니다';
  }

  @override
  String get watermarkEmptyTitle => '등록된 워터마크가 없습니다';

  @override
  String get watermarkEmptyHint => '오른쪽 아래의 +에서 이미지 또는 문자를 등록하세요';

  @override
  String get watermarkAddFromImage => '이미지에서 추가';

  @override
  String get watermarkAddText => '문자 입력';

  @override
  String get watermarkImageImportFailed => '이미지를 불러올 수 없습니다. 다른 이미지를 선택해 주세요.';

  @override
  String get watermarkAddedSnackbar => '워터마크를 등록했습니다';

  @override
  String get watermarkTextDialogTitle => '문자 워터마크 추가';

  @override
  String get watermarkTextFieldLabel => '표시할 문자';

  @override
  String get watermarkTextColorLabel => '글자 색';

  @override
  String get watermarkTextColorTapHint => '탭하여 색상 선택';

  @override
  String get watermarkDropShadowLabel => '그림자';

  @override
  String get watermarkShadowColorLabel => '그림자 색상';

  @override
  String get watermarkShadowOffsetXLabel => '그림자 위치 X';

  @override
  String get watermarkShadowOffsetYLabel => '그림자 위치 Y';

  @override
  String get watermarkShadowBlurLabel => '그림자 흐림';

  @override
  String get watermarkOutlineLabel => '테두리';

  @override
  String get watermarkOutlineColorLabel => '테두리 색상';

  @override
  String get watermarkOutlineWidthLabel => '테두리 두께';

  @override
  String get premiumActiveLabel => 'Premium 활성화됨';

  @override
  String get premiumVsTitle => '무료판 vs 프리미엄';

  @override
  String get premiumHeroTitle => '최대 2시간. 엔드마크도 없앨 수 있습니다.';

  @override
  String get premiumHeroHighlightDuration => '길이 최대 2시간';

  @override
  String get premiumHeroHighlightWatermark => '공식 엔드마크 표시 전환';

  @override
  String get premiumHeroHighlightGrading => '톤 커브 /\n레벨 보정';

  @override
  String get premiumPlanSectionTitle => '플랜';

  @override
  String get premiumCheckoutPending => 'Google Play 구매 절차가 진행 중입니다.';

  @override
  String get premiumCheckoutStartFailed =>
      'Google Play 결제 화면을 열 수 없습니다. 요금제를 다시 선택해 주세요.';

  @override
  String get premiumErrorSignInRequired =>
      '구매하려면 Google 계정으로 로그인하고 구매를 확인하는 서버에 연결해야 합니다.';

  @override
  String get premiumErrorStoreUnavailable =>
      'Google Play에 연결할 수 없습니다. 통신 상태를 확인하고 다시 시도해 주세요.';

  @override
  String get premiumErrorProductUnavailable =>
      '요금제 정보를 가져올 수 없습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get premiumErrorVerifierUnavailable =>
      '구매를 확인하는 서버에 연결할 수 없어 구매를 시작할 수 없습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get premiumErrorNotConfirmed =>
      '서버에서 구매를 확인할 수 없습니다. “구매 복원”에서 다시 확인해 주세요.';

  @override
  String get premiumErrorNoValidPurchase => 'Google Play에서 유효한 구매를 확인할 수 없습니다.';

  @override
  String get premiumErrorVerificationFailed =>
      '구매 확인에 실패했습니다. “구매 복원”에서 다시 확인해 주세요.';

  @override
  String get premiumErrorPurchaseFailed => '구매를 완료할 수 없습니다. 다시 시도해 주세요.';

  @override
  String get premiumRestoreFailed => '구매 내역을 복원할 수 없습니다. 다시 시도해 주세요.';

  @override
  String get premiumStoreUnavailable =>
      '스토어에서 구매 정보를 불러오지 못했습니다. 연결을 확인하고 다시 시도해 주세요.';

  @override
  String get premiumYearlyTitle => '연간 플랜';

  @override
  String get premiumYearlyPrice => '¥5,500/년';

  @override
  String get premiumYearlyOriginalPrice => '¥6,600';

  @override
  String get premiumMonthlyTitle => '월간 플랜';

  @override
  String premiumYearlyPerMonth(String price) {
    return '월 $price';
  }

  @override
  String premiumYearlySaving(String price) {
    return '월간 플랜 12개월보다 $price 절약';
  }

  @override
  String get premiumRestorePurchases => '구매 복원';

  @override
  String get premiumManageSubscription => 'Google Play에서 정기 결제 관리';

  @override
  String get premiumManageSubscriptionFailed =>
      'Google Play의 정기 결제 페이지를 열 수 없습니다.';

  @override
  String get premiumCheckoutStartFailedMicrosoft =>
      'Microsoft Store 결제 화면을 열 수 없습니다. 요금제를 다시 선택해 주세요.';

  @override
  String get desktopOAuthBrowserSuccess => 'NIARIM에 로그인했습니다. 이 탭을 닫아도 됩니다.';

  @override
  String get desktopOAuthBrowserFailure =>
      'NIARIM 로그인이 완료되지 않았습니다. 이 탭을 닫아도 됩니다.';

  @override
  String get premiumManageSubscriptionMicrosoft => 'Microsoft 계정에서 정기 결제 관리';

  @override
  String get premiumManageSubscriptionFailedMicrosoft =>
      'Microsoft 계정의 정기 결제 페이지를 열 수 없습니다.';

  @override
  String get premiumAutoRenewNoteMicrosoft =>
      '월간·연간 플랜은 해지할 때까지 자동으로 갱신됩니다. 해지는 Microsoft 계정의 “서비스 및 구독”에서 언제든지 할 수 있습니다.';

  @override
  String get premiumCancelSubscription => '정기 결제 해지';

  @override
  String get premiumCancelDialogTitle => '정기 결제를 해지할까요?';

  @override
  String premiumCancelDialogBody(String date) {
    return '해지하면 자동 갱신이 중지되어 다음부터 청구되지 않습니다. 프리미엄은 $date까지 지금처럼 사용할 수 있습니다. 이미 결제한 기간은 환불되지 않습니다.';
  }

  @override
  String get premiumCancelDialogConfirm => '해지하기';

  @override
  String get premiumCancelDialogBack => '돌아가기';

  @override
  String get premiumCancelCompleted =>
      '해지되었습니다. 이용 기간이 끝날 때까지 프리미엄을 사용할 수 있습니다.';

  @override
  String get premiumErrorCancelFailed => '해지할 수 없었습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get premiumRestoreNothingFound =>
      '이 Google 계정으로 복원할 수 있는 구매를 찾지 못했습니다. 구매할 때 사용한 Google 계정으로 로그인했는지 확인하세요.';

  @override
  String get premiumRestoreSignInRequired =>
      '구매를 복원하려면 구매할 때 사용한 Google 계정으로 로그인하세요.';

  @override
  String get premiumRestoredSnackbar => '구매를 복원했습니다. Premium이 활성화되었습니다.';

  @override
  String get premiumComparisonFeature => '기능';

  @override
  String get premiumComparisonFree => '무료';

  @override
  String get premiumFeatureDrawing => '애니메이션 제작·드로잉 기능';

  @override
  String get premiumFeatureTimeline => '타임라인';

  @override
  String get premiumFeatureExport => '동영상 내보내기';

  @override
  String get premiumDurationExportNote =>
      '90초가 넘는 작품 전체를 내보내려면 프리미엄이나 최대 길이 혜택이 필요합니다. 처음 90초를 내보낼 수도 있습니다.';

  @override
  String get premiumFeatureMaxDuration => '최대 길이';

  @override
  String get premiumFeatureEndLogo => '공식 엔드마크';

  @override
  String get premiumFeatureMakingEndLogo => '메이킹 동영상의 공식 엔드마크';

  @override
  String get premiumFeatureGifCornerLogo => 'GIF 모서리의 NIARIM 로고';

  @override
  String get premiumFeatureWatermark => '내 워터마크 추가 및 편집';

  @override
  String get premiumFeatureToneCurve => '톤 커브';

  @override
  String get premiumFeatureLevelCorrection => '레벨 보정';

  @override
  String get premiumFeatureAds => '광고';

  @override
  String get premiumFeatureCommunityUpload => '작품 광장 일일 게시 수';

  @override
  String get premiumValueYes => '있음';

  @override
  String get premiumValueNo => '없음';

  @override
  String get premiumValueRemovable => '삭제 가능';

  @override
  String get premiumValueDuration2Hours => '2시간';

  @override
  String get premiumValueDuration90Sec => '90초';

  @override
  String get premiumValueUploadFree => '1개';

  @override
  String get premiumValueUploadPremium => '3개';

  @override
  String get premiumPlanRecommendedBadge => '추천';

  @override
  String get premiumMonthlyPrice => '¥550/월';

  @override
  String get toolbarItemPen => '펜';

  @override
  String get toolbarItemEraser => '지우개';

  @override
  String get toolbarItemBucket => '페인트통';

  @override
  String get toolbarItemEyedropper => '스포이트';

  @override
  String get toolbarItemFinger => '손가락';

  @override
  String get toolbarItemPan => '손바닥';

  @override
  String get toolbarItemSelect => '선택';

  @override
  String get toolbarItemText => '텍스트';

  @override
  String get toolbarItemShape => '도형';

  @override
  String get toolbarItemColor => '색';

  @override
  String get workspaceScreenTitle => '작업 공간 설정';

  @override
  String get workspaceToolbarEditSection => '도구 모음 편집';

  @override
  String get workspaceToolbarEditHint =>
      '체크박스로 표시할 도구를 선택하고, 드래그하여 순서를 바꿀 수 있습니다.';

  @override
  String get workspaceToolbarPcOnlyHint => '가로 화면일 때만 도구 모음에 표시됩니다';

  @override
  String get workspaceToolbarPanDisabledHint => '스마트폰 모드에서는 사용할 수 없습니다';

  @override
  String get workspaceResetToolbarDefault => '기본값으로 되돌리기';

  @override
  String get workspacePanelLayoutSection => '패널 배치';

  @override
  String get workspaceLeftHandedMode => '왼손잡이 모드';

  @override
  String get workspaceLeftHandedSubtitlePc => '패널의 좌우를 바꿔 배치';

  @override
  String get workspaceLeftHandedSubtitleMobile => 'PC/DeX 모드에서만 설정할 수 있습니다';

  @override
  String get workspacePcModeSection => 'PC 모드(DeX)';

  @override
  String get workspacePcModeHint =>
      '가로 화면에서 마우스·펜·트랙패드가 연결되어 있으면 패널이 고정 배치되는 전문가용 화면 구성으로 자동 전환됩니다. 수동으로 고정하려면 여기서 지정하세요. 폭이 600px 미만인 화면에서는 PC 모드로 고정해도 모바일 모드의 화면 구성이 사용됩니다.';

  @override
  String get workspacePcModeAuto => '자동(가로 화면+마우스·펜·트랙패드 연결 시·권장)';

  @override
  String get workspacePcModeAlwaysPc => '항상 PC 모드';

  @override
  String get workspacePcModeAlwaysMobile => '항상 모바일 모드';

  @override
  String get workspaceSaveSection => '작업 공간 저장';

  @override
  String get workspaceSaveHint =>
      '왼손잡이 모드·PC 모드·도구 모음·빠른 도구 설정을 이름을 붙여 저장하고, 나중에 불러올 수 있습니다.';

  @override
  String get workspaceLoadButton => '작업 공간 불러오기';

  @override
  String workspaceLoadConfirmBody(String name) {
    return '“$name”을(를) 불러오면 현재 작업 공간 설정이 바뀝니다. 현재 설정을 먼저 저장할 수 있습니다.';
  }

  @override
  String get workspaceEmptyToolbar => '표시할 도구가 없습니다';

  @override
  String get workspaceSaveDialogTitle => '작업 공간 저장';

  @override
  String get workspaceSaveDialogLabel => '이름(예: 애니메이션용·선화용)';

  @override
  String get workspaceLoadRightHanded => '오른손잡이';

  @override
  String get workspaceLoadLeftHanded => '왼손잡이';

  @override
  String get helpScreenTitle => '도움말';

  @override
  String get helpSearchHint => '검색...';

  @override
  String helpSearchResultCount(int count) {
    return '검색 결과 $count개';
  }

  @override
  String get helpNoResults => '해당하는 항목을 찾을 수 없습니다';

  @override
  String get helpCategoryTool => '도구';

  @override
  String get helpCategoryLayer => '레이어';

  @override
  String get helpCategoryAnimation => '애니메이션';

  @override
  String get helpCategoryDrawing => '그리기';

  @override
  String get helpCategoryBrush => '브러시';

  @override
  String get helpCategoryPenInput => '펜 입력';

  @override
  String get helpCategorySave => '저장';

  @override
  String get helpCategoryProjectManagement => '프로젝트 관리';

  @override
  String get helpCategoryExport => '내보내기';

  @override
  String get helpCategoryPremium => 'Premium';

  @override
  String get helpCategorySettings => '설정';

  @override
  String get helpCategoryCommunity => '커뮤니티';

  @override
  String get helpPenToolTitle => '펜 도구';

  @override
  String get helpPenToolDesc =>
      '캔버스에 선을 그리는 기본 도구입니다. 길게 누르기(또는 위로 스와이프)로 브러시·톤·스탬프·올가미 채우기 서브 도구를 전환할 수 있습니다. 브러시 종류는 브러시 패널, 굵기·불투명도는 슬라이더, 색은 색상 선택기로 바꿉니다(두 번 탭하면 간단한 설명 표시). 판 태블릿·액정 태블릿의 필압·기울기에 대응하며, 설정 화면의 「펜 입력」에서 필압 곡선을 조정하면 필압이 굵기·불투명도에 반영되는 방식을 세밀하게 바꿀 수 있습니다.';

  @override
  String get helpEraserToolTitle => '지우개 도구';

  @override
  String get helpEraserToolDesc =>
      '펜 도구와 짝을 이루는, 그린 내용을 지우기 위한 도구입니다. 브러시와 마찬가지로 굵기·불투명도를 조정할 수 있고, 페이드나 스트로크 감쇠 등의 브러시 설정도 공통으로 반영됩니다. 레이어의 투명한 부분에 “덧그리는” 것이 아니라 기존 그림을 “지우는” 처리를 하므로, 아래 레이어가 비쳐 보이게 됩니다.';

  @override
  String get helpBucketToolTitle => '페인트통 도구';

  @override
  String get helpBucketToolDesc =>
      '둘러싸인 영역을 한 번에 채우는 도구입니다. 선화로 둘러싸인 범위 안을 탭하면 그 범위 전체가 선택 중인 색(또는 스크린톤)으로 채워집니다. 선화에 틈이 있으면 의도치 않은 범위까지 채워질 수 있으므로, 선화가 제대로 닫혀 있는지 확인한 후 사용하는 것이 요령입니다. 설정에서 단색 채우기/스크린톤 채우기를 전환할 수 있습니다. 상세 설정(허용 오차·확장 px·선 아래로 파고들기·끊긴 선을 이어서 채우기)은 설정 화면의 “페인트 통 채우기”에서 조정할 수 있습니다.';

  @override
  String get helpLassoFillTitle => '올가미 채우기';

  @override
  String get helpLassoFillDesc =>
      '둘러싸고 싶은 범위를 손가락으로 따라 그려 다각형 영역을 만들고, 그 안쪽을 한꺼번에 채우는 도구입니다. 페인트통 도구와 달리 선화가 닫혀 있지 않은 부분이 있어도 직접 둘러쌀 범위를 지정할 수 있어, 복잡한 형태나 선이 끊긴 부분을 채우는 데 적합합니다. “둘러싸서 채우기”를 켜면 둘러싼 범위 안에서 선으로 닫힌 영역을 몇 개든 페인트통처럼 한꺼번에 채웁니다(올가미와 그림 사이의 여백은 채우지 않습니다). 이때 “선화와 채색 사이의 틈 메우기”로 어느 정도의 진하기부터 선으로 볼지 조정할 수 있고, “끊긴 선을 이어서 채우기”로 끊긴 선을 이은 뒤 채울 수 있습니다.';

  @override
  String get helpEyedropperToolTitle => '스포이트 도구';

  @override
  String get helpEyedropperToolDesc =>
      '탭한 위치의 색을 추출하여 그리기 색으로 선택하는 도구입니다. 화면에 실제로 표시되는 모든 레이어를 합성한 색을 추출하므로, 여러 레이어가 겹쳐 있는 부분에서도 “보이는 그대로의 색”을 정확하게 가져올 수 있습니다.';

  @override
  String get helpSelectToolTitle => '선택 도구';

  @override
  String get helpSelectToolDesc =>
      '캔버스의 일부를 범위 선택하여, 선택한 범위만 이동·회전·확대축소할 수 있는 도구입니다. 길게 누르면 “사각형 선택”, “올가미 선택(자유로운 형태로 둘러싸기)”, “자동 선택(매직 완드, 비슷한 색상의 범위를 자동으로 묶어 선택)”의 3가지 선택 방법 중에서 고를 수 있습니다. 선택 중에는 선택 범위를 나타내는 테두리가 캔버스 위에 표시되며, 선택을 해제할 때까지 모든 프레임·모든 레이어에서 같은 범위가 고정 표시됩니다. 올가미 선택에서 “선에 스냅”을 켜면, 페인트 통 채우기와 같은 방식으로 선화가 나누는 영역을 보고 올가미 안에 대부분이 들어 있는 영역만 선택합니다. 선택 범위의 가장자리는 선화의 바깥쪽 가장자리를 정확히 따라가며, 영역을 둘러싼 선과 안쪽의 선도 함께 선택됩니다(윤곽 밖으로 뻗어 나간 선은 윤곽에서 잘립니다). 색을 칠한 면도 페인트 통 채우기와 같이 색마다의 영역으로 다루므로, 채색과 선이 있는 레이어에서도 그림 모양대로 선택할 수 있습니다. “선화 간격 허용”에서 지정한 폭까지의 선의 끊김은 이어진 것으로 취급합니다. 올가미 안에 선화가 없으면 둘러싼 모양 그대로 선택합니다. 선화는 선택 참조 대상(“작업 레이어만”/“표시 레이어 모두”)에서 찾습니다.';

  @override
  String get helpFingerToolTitle => '손가락 도구(왜곡 도구)';

  @override
  String get helpFingerToolDesc =>
      '손가락으로 문지른 방향으로 픽셀을 밀어내듯 왜곡시켜, 손가락으로 젖은 물감을 문지른 듯한 효과를 만드는 도구입니다. 세밀한 수정보다는 이미 그린 선을 유기적으로 왜곡시켜 표정을 더하고 싶을 때 사용합니다.';

  @override
  String get helpShapeToolTitle => '도형 도구';

  @override
  String get helpShapeToolDesc =>
      '직선·사각형·원 같은 정확한 도형을 드래그로 그리는 도구입니다. 시작점에서 끝점까지 드래그하면 그 자리에서 미리 보이고, 손가락을 떼면 확정됩니다. 프리핸드로 그리기 어려운 직선이나 정원이 필요할 때 편리합니다.';

  @override
  String get helpTextToolTitle => '텍스트 도구';

  @override
  String get helpTextToolDesc =>
      '캔버스 위에 문자를 배치하는 도구입니다. 글꼴·크기·색·세로쓰기/가로쓰기를 선택할 수 있습니다. 세로쓰기에서는 반각 영숫자의 자동 회전·세로 중 가로(숫자를 가로 방향 그대로 나열하는 표기)·루비(덧말)에도 대응합니다. 배치한 텍스트는 내보내기 시에도 픽셀로 구워집니다. 텍스트 도구로 배치한 문자를 탭하면 편집하고, 끌면 이동할 수 있습니다. 새 문자는 마지막으로 확정한 문자와 같은 서식으로 시작합니다. 텍스트 도구에서 사용할 폰트를 추가·검색·삭제할 수 있는 화면입니다. 기본 내장 폰트 외의 추가 무료 폰트는, 초기 설치 용량을 줄이기 위해 이곳에서 필요할 때 다운로드하는 방식으로 되어 있습니다.';

  @override
  String get helpQuickToolTitle => '빠른 도구';

  @override
  String get helpQuickToolDesc =>
      '자주 쓰는 브러시·도구 조합을 미리 등록해두고 버튼 하나로 순서대로 전환할 수 있는 기능입니다. 캔버스의 빠른 도구 버튼(원형 화살표)을 길게 누르거나 위로 스와이프하면 등록·순서 변경·삭제가 가능한 관리 팝업이 열립니다. 드래그로 순서를 바꿀 수 있습니다.';

  @override
  String get helpLayerTitle => '레이어';

  @override
  String get helpLayerDesc =>
      '하나의 캔버스를 여러 개의 투명한 “층”으로 나누어 그릴 수 있는 구조입니다. 선화·채색·배경 등을 각각 다른 레이어에 나누어 그리면, 나중에 색만 다시 칠하거나 선화를 지우지 않고 배경만 교체할 수 있습니다. 화면상에서는 위에 겹쳐진 레이어일수록 앞쪽에 표시됩니다. 각 레이어 행의 아이콘에서 원탭으로 삭제·아래 레이어와의 결합을 할 수 있으며, 레이어 패널 상단 아이콘에서 표시 중인 모든 레이어를 한꺼번에 결합할 수도 있습니다.';

  @override
  String get helpClearDrawingTitle => '프레임·레이어 그림 전체 지우기';

  @override
  String get helpClearDrawingDesc =>
      '그린 그림을 한 번에 지우는 기능입니다. “이 프레임의 그림 모두 지우기”는 PC에서는 상단 막대의 반전 버튼 옆에, 스마트폰에서는 편집 메뉴에 있습니다. 해당 프레임 자체의 그리기 레이어 그림이 모두 지워집니다. 숨긴 레이어도 대상이지만, 잠긴 레이어, 공통 레이어, 텍스트, 소재는 남습니다. 레이어별 “그린 내용 지우기”는 PC에서는 레이어 창 상단의 버튼, 스마트폰에서는 레이어 메뉴에서 사용할 수 있습니다. 선택 범위가 있으면 그 안쪽만 지워지고, 공통 레이어는 표시되는 모든 프레임에서 지워지며, 소재 레이어는 그 한 프레임에서만 소재가 사라지고 앞뒤에서는 그대로 표시됩니다. 두 기능 모두 실행 전에 확인이 표시되며, 실행 취소로 되돌릴 수 있습니다.';

  @override
  String get helpBlendModeTitle => '블렌드 모드';

  @override
  String get helpBlendModeDesc =>
      '레이어의 합성 방법을 바꾸는 기능입니다. 스크린톤이나 색상 효과를 레이어로 겹칠 때 자주 사용됩니다.\n표준: 그대로 겹칩니다.\n곱하기: 아래 레이어와 곱해 어둡게 합니다. 그림자, 음영 표현의 정석입니다.\n스크린: 밝기를 더해 밝게 합니다. 빛 표현에 적합합니다.\n오버레이: 어두운 부분은 더 어둡게, 밝은 부분은 더 밝게 해 대비를 강조합니다.\n더하기(발광): 색을 단순히 더합니다. 빛 효과선 등에 적합합니다.\n빼기: 색을 뺀 값으로, 어둡게 가라앉은 효과가 됩니다.\n어둡게 하기: 위아래 레이어 중 어두운 쪽 색을 채택합니다.\n밝게 하기: 위아래 레이어 중 밝은 쪽 색을 채택합니다.\n색상 번: 아래 색을 어둡게 가라앉히며 진하게 발색시킵니다.\n색상 닷지: 아래 색을 밝게 날리며 발색시킵니다.\n하드 라이트: 오버레이보다 강하게 대비가 붙습니다.\n소프트 라이트: 오버레이보다 부드럽게 대비가 붙습니다. 부드러운 음영에 적합합니다.\n차이: 위아래 색의 차이를 표시합니다. 색상 어긋남 확인 등에 씁니다.\n색조, 채도, 색상, 광도: 각각 색조, 채도, 색감, 밝기만을 아래 레이어에 반영합니다.\n선형 번: 두 색을 더한 뒤 기준값을 빼 강하게 어둡게 합니다.\n선형 닷지: 두 색을 선형으로 더해 밝게 합니다. 더하기(발광)와는 별도의 블렌드 모드로, 레이어가 반투명할 때는 더하기(발광) 쪽이 더 밝아집니다.\n비비드 라이트: 위 색에 따라 번과 닷지를 전환해 매우 강한 대비를 만듭니다.\n리니어 라이트: 위 색을 기준으로 밝기를 선형으로 높이거나 낮춥니다.\n핀 라이트: 위 색에 따라 더 어두운 쪽 또는 더 밝은 쪽으로 바꿉니다.\n하드 믹스: 비비드 라이트 결과를 임계값으로 나눠 강한 원색 분리를 만듭니다.\n제외: 차이보다 부드러운 반전·차이 효과입니다.\n나누기: 아래 색을 위 색으로 나누어 밝기 보정이나 색 차이 강조에 사용합니다.\n블렌드 모드 목록에서는 각 모드 옆에 빨강·노랑·파랑·흰색·검정을 어두운 색부터 밝은 색 위에 겹친 견본이 표시됩니다(견본의 아래쪽은 반투명으로 겹친 모습입니다).';

  @override
  String get helpClippingTitle => '클리핑';

  @override
  String get helpClippingDesc =>
      '같은 폴더 안에서 아래에 있는, 클리핑하지 않은 가장 가까운 그리기 레이어의 불투명한 픽셀 범위 안에만 표시되게 하는 기능입니다. 예를 들어 밑색 레이어 위에 그림자 레이어를 만들어 클리핑을 켜면 그림자는 밑색을 벗어나지 않는 범위에만 붙습니다. 선화 레이어 위에 색칠 레이어를 놓고 클리핑하면 색은 선 자체 위에만 붙으므로, 삐져나옴 방지는 밑색을 아래에 두세요. 클리핑한 레이어가 이어지면 모두 그 아래 레이어에 맞춰집니다.';

  @override
  String get helpCommonLayerTitle => '공통 레이어';

  @override
  String get helpCommonLayerDesc =>
      '일반 레이어는 프레임마다 독립되어 있지만, 공통 레이어는 여러 프레임·씬에서 같은 내용을 공유하는 레이어입니다. 배경처럼 프레임이 바뀌어도 움직이지 않는 요소를 프레임마다 다시 그릴 필요 없이 한 번만 그리면 됩니다. 타임라인에서는 전용 트랙으로 표시됩니다. 일반 레이어를 공통 레이어(여러 프레임에 같은 내용을 계속 표시하는 레이어)로 변환할 수 있는 기능입니다. 표시 중인 레이어를 복제해 한 장으로 통합한 뒤 공통화할 수도 있습니다. 배경처럼 매 프레임 같은 내용을 재사용하고 싶을 때 다시 그리는 수고를 줄일 수 있습니다.';

  @override
  String get helpAutoFillTitle => '자동 채색';

  @override
  String get helpAutoFillDesc =>
      '미리 만들어 둔 “자동 채색 설정”(부위별 색·스크린톤 조합)에 따라, 선으로 둘러싼 영역을 앱이 자동으로 채색하는 기능입니다. 같은 캐릭터를 여러 번 그리는 손그림 애니메이션에서 채색 작업을 크게 줄일 수 있습니다.\n부위(피부·머리카락·그림자 등)마다 “자동 채색용 선화 레이어”를 1장씩 추가하고, 레이어의 점 3개 메뉴의 “파츠 설정”에서 부위를 할당합니다. 이 레이어에는 채색하고 싶은 영역을 끊김 없는 선으로 둘러싸기만 하면 되고, 색을 칠할 필요는 없습니다. 선이 끊긴 영역은 부위의 “끊긴 선을 이어서 채우기”를 켜지 않으면 채색되지 않습니다. 자동 채색을 실행하면 둘러싸인 영역이 부위의 색으로 채색됩니다. 채색은 선화 레이어 바로 아래에 생기는 “자동 채색 레이어”에 들어갑니다.\n타임라인 화면의 점 3개 메뉴에서 “자동 채색 실행”을 선택하면 실행할 범위를 “현재 프레임만”, “씬 단위”, “전체 프레임”, “프레임 범위 지정” 중에서 고를 수 있습니다. “프레임 범위 지정”에서는 현재 씬의 시작 프레임과 종료 프레임을 숫자로 입력해 지정합니다. 번호는 타임라인에 표시되는 번호와 같으며, 마지막으로 지정한 범위를 작품마다 기억합니다. 선택한 범위에 있는 모든 자동 채색용 선화 레이어에서 업데이트 표시 여부와 관계없이 한꺼번에 자동 채색이 실행됩니다. 자동 채색 설정에서 부위의 색을 바꾼 뒤 다시 실행하면 그 범위의 채색과 선화가 모두 새 설정의 색으로 바뀝니다. 레이어 1장만 실행할 때는 레이어 패널에서 그 레이어의 점 3개 메뉴에 있는 “자동 채색 실행”을 선택합니다. 선화를 다시 그리거나 부위의 색을 바꾸면 타임라인·레이어 패널에 업데이트 표시가 나타나 자동 채색을 다시 실행해야 함을 알려줍니다.\n자동 채색 설정의 각 부위에는 선화 색을 어떻게 처리할지에 대한 설정(지정 색·채색 색과 동일·색 트레이스)이 있습니다. 자동 채색을 실행할 때마다 선화는 이 설정의 색으로 바뀝니다. 색 트레이스(선화 어우러짐)를 선택하면 선화 색을 채색 색에 맞춰 HSL 이동시켜, 선이 튀지 않고 자연스럽게 어우러집니다.\n설정이 늘어나면 부위 할당 시 목록이 길어져 고르기 어려워집니다. 프로젝트 설정(또는 레이어 패널의 부위 할당 대화 상자)에서 이 프로젝트에서 사용하는 설정만 필터링해두면 목록이 깔끔해져 고르기 쉬워집니다.\n“선화와 채색 사이의 틈 메우기”를 높이면 선의 옅은 가장자리 아래까지 칠해져, 윤곽선이나 채색과 같은 선화 색을 쓸 때 보이는 선화와 채색 사이의 틈이 작아집니다.\n부위의 “끊긴 선을 이어서 채우기”를 켜면, 선의 시작점과 끝점이 떨어져 있거나 선의 끝이 다른 선 바로 앞에서 멈춰 있을 때도 선의 끝을 그 방향과 휘어진 정도 그대로 늘여 부딪치는 곳까지 이은 뒤 채색합니다. 끊긴 원은 원 그대로, 두 직선은 뾰족한 모서리로 닫힙니다. 늘여도 부딪치지 않을 때는 틈을 곧게 잇습니다. 잇는 선은 그린 선과 같은 굵기입니다. 멀리 떨어진 선끼리는 잇지 않습니다. 잇는 것은 채색할 범위를 정할 때뿐이며, 선화는 바뀌지 않습니다.\n선화를 그리는 사람과 색을 정하는 사람이 작업을 나눌 수도 있습니다. 선화를 그리는 사람은 부위별 자동 채색용 선화 레이어에 영역을 그리고, “자동 채색 설정 포함”을 선택해 프로젝트를 공유합니다. 색을 정하는 사람은 받은 프로젝트의 자동 채색 설정에서 부위의 색을 정해 자동 채색을 실행하고, 같은 방법으로 공유해 돌려보냅니다. 같은 설정이 이미 있는데 내용이 다르면 “덮어써서 업데이트”와 “다른 설정으로 추가” 중에서 고를 수 있습니다. “덮어써서 업데이트”를 고르면 부위 지정은 그대로이고, 다음 자동 채색부터 받은 색으로 채색됩니다. 내용이 같으면 묻지 않고 그대로 사용하므로, 몇 번을 주고받아도 부위를 다시 지정할 필요가 없습니다. .niafill 파일로 자동 채색 설정만 가져올 때도 같은 방법으로 고를 수 있습니다.\n“한 번에 나눠 칠하기”에서는 파트마다 선화 레이어를 나눠 닫지 않아도 평소대로 그린 선화 그대로 나눠 칠할 수 있습니다. 자동 채색 실행에서 이를 고르고 머리카락·피부·옷 등 파트 안쪽을 짧게 그으면 선화 전체를 경계로 삼아 각 파트를 칠합니다. 머릿결이나 주름 선으로 나뉜 곳도 같은 파트로 칠하고, 선의 작은 틈은 판단할 때 이어 붙입니다. 경계선 자체가 그려지지 않은 곳만 “보이지 않는 경계”를 그어 나눌 수 있습니다(완성 그림에는 나오지 않습니다). 파트 배정은 다음 프레임으로 이어지고, 확실하지 않은 프레임은 확인이 필요하다고 알려 줍니다. 그 프레임에 표시를 더해 다시 실행하면 수정이 앞뒤로 전해집니다.\n자동 채우기 설정에서는 배경이 투명한 참고용 선화를 불러와 파츠 위치를 탭하면 파츠 이름과 색을 설정할 수 있습니다. 탭한 영역은 해당 파츠 색으로 칠해지고, 선으로 연결된 파츠 이름이 이미지 옆에 표시됩니다.\n「한 번에 나눠 칠하기」의 경계에는 자동 채우기용 선화 레이어가 있는 프레임에서는 숨긴 것까지 모두 합친 선화를, 없는 프레임에서는 표시 중인 일반 레이어의 선화를 씁니다. 칠하지 않을 곳은 「배경」으로 그어 지정할 수 있습니다. 씨앗을 둔 기준 프레임이 없는 씬의 프레임은 칠하지 않고 건너뛰므로, 그 씬에서도 한 번 씨앗을 두고 실행해 주세요.';

  @override
  String get helpOnionSkinTitle => '어니언 스킨';

  @override
  String get helpOnionSkinDesc =>
      '현재 편집 중인 프레임의 앞뒤 프레임을 반투명하게 겹쳐 표시해 움직임의 연결을 확인하면서 그릴 수 있게 하는 기능입니다. 표시할 장수(앞뒤 몇 장까지)는 성능 설정에서, 색·투명도는 어니언 스킨 패널에서 조정할 수 있습니다.';

  @override
  String get helpRulerTitle => '자';

  @override
  String get helpRulerDesc =>
      '직선·원·타원·투시자(소실점을 이용한 투시도법용 자) 등, 프리핸드로는 그리기 어려운 정확한 선을 보조하는 기능입니다. 배치한 자를 따라 펜 끝이 자동으로 스냅되므로, 자가 없으면 어려운 원근감 있는 구도도 그리기 쉬워집니다. 자는 핸들을 조작하여 이동·회전·크기 변경을 할 수 있습니다. 어안 투시자는 렌즈 원 안에서 가로·세로 선이 호를 그리고 깊이 방향의 선이 중심으로 모이는 5점 곡선 투시입니다. 그리기 시작한 방향에 맞는 선을 따라 그려지며, 핸들로 중심 이동·반경 변경(원 오른쪽의 점)·기울기 변경(원 위쪽의 점)을 할 수 있습니다. 선대칭·방사 대칭·회전 대칭 자는 그린 선을 복제하고, 곡선 자는 선을 따라가게 합니다. 직선자는 자에서 떨어진 위치에서도 각도를 따른 평행선을 그을 수 있고, 타원자는 같은 중심에서 다른 크기의 타원을 그릴 수 있습니다. 집중선 자로는 중심으로 모이는 집중선을 그을 수 있습니다.';

  @override
  String get helpFadeTitle => '페이드';

  @override
  String get helpFadeDesc =>
      '스트로크의 시작점과 끝점으로 갈수록 색이 투명해지는 브러시 기능입니다. 불투명도는 시작점에서 설정한 거리까지 시작값에서 100%로, 끝점까지의 설정한 거리에서 100%에서 종료값으로 부드럽게 바뀌고, 그 사이는 브러시의 불투명도 그대로 그립니다. 시작만, 끝만 또는 비대칭으로도 설정할 수 있습니다. 선의 굵기는 바뀌지 않습니다(굵기를 가늘게 하려면 들어가기·빠지기를 사용합니다). 외곽선 펜에는 페이드가 없습니다.';

  @override
  String get helpTaperTitle => '들어가기·빠지기';

  @override
  String get helpTaperDesc =>
      '선의 시작점과 끝점으로 갈수록 굵기를 가늘게 하는 브러시 기능입니다. 굵기는 시작점에서 설정한 거리까지 들어가기 값에서 100%로, 끝점까지의 설정한 거리에서 100%에서 빠지기 값으로 부드럽게 바뀌고, 그 사이는 브러시의 굵기 그대로 그립니다. 색과 불투명도는 바뀌지 않습니다. 필압이 없는 마우스로도 들어가기와 빠지기가 가는 선을 그릴 수 있습니다. 필압으로 굵기가 바뀌는 브러시에서는 그 굵기를 더 가늘게 하고, 외곽선 펜에서는 외곽선을 포함한 전체 모양을 가늘게 합니다.';

  @override
  String get helpStrokeDecayTitle => '스트로크 감쇠';

  @override
  String get helpStrokeDecayDesc =>
      '페이드와 비슷하지만, 이쪽은 “잉크가 줄어드는” 듯한 표현에 가까워, 계속 그릴수록 색이 옅어지거나 흐려지는 효과입니다. 붓이나 마커로 계속 그렸을 때 잉크가 떨어지는 듯한 질감을 재현합니다.';

  @override
  String get helpColorMixingTitle => '혼색';

  @override
  String get helpColorMixingDesc =>
      '브러시로 칠할 때 같은 레이어 안에서 브러시 바로 아래에 이미 있는 색과 지금 칠하려는 선택 색을 섞으면서 그리는 기능입니다. 아래 레이어의 색과는 섞이지 않습니다. 브러시 설정의 「혼색 모드」에서 섞지 않고 칠하는 「디지털」, 물감처럼 섞이며 집은 색을 끌고 늘이는 「유채풍 혼색」, 고른 색의 물감을 겹쳐 칠하는 「수채풍 혼색」을 고를 수 있습니다. 수채풍 혼색에서는 수분량에 따라 비치는 정도, 아래 색과의 어우러짐, 번짐이 달라집니다.';

  @override
  String get helpPressureCurveTitle => '필압 곡선';

  @override
  String get helpPressureCurveDesc =>
      '펜 입력 설정에 있는 기능으로, 실제 필압의 세기와 브러시의 굵기·불투명도에 반영되는 방식의 관계를 그래프로 자유롭게 조정할 수 있습니다. 약한 필압에서도 굵게 나오길 원하는 사람, 반대로 강하게 눌러야만 굵어지길 원하는 사람 등, 필기 습관에 맞춰 그리는 느낌을 세밀하게 커스터마이즈할 수 있습니다. 설정 변경 후에는 그 자리에서 시험 삼아 그려보며 확인할 수 있습니다.';

  @override
  String get helpTimelineTitle => '타임라인';

  @override
  String get helpTimelineDesc =>
      '애니메이션의 시간축을 관리하는 화면입니다. 프레임(정지 화면 1컷)을 나열하여 플립북처럼 재생하면 애니메이션이 됩니다. 텍스트·이미지·동영상·오디오 소재 트랙, 공통 레이어 트랙, 카메라 키프레임도 같은 타임라인에서 관리합니다. 텍스트·이미지·동영상과 프레임 일러스트의 앞뒤 관계는 “겹침 순서”에서 씬 전체 또는 지정한 프레임 범위별로 바꿀 수 있습니다. 항목을 길게 눌러 여러 개를 선택하고 한꺼번에 옮길 수도 있습니다.';

  @override
  String get helpPlaybackTitle => '작품 재생';

  @override
  String get helpPlaybackDesc =>
      '그린 애니메이션의 움직임은 타임라인에서 재생해 확인합니다. 캔버스 오른쪽 위의 타임라인 버튼으로 타임라인을 열고 미리보기의 재생 버튼을 누르면 재생이 시작되며, 다시 누르면 일시정지합니다. 프로젝트 상세 화면의 미리보기에도 재생 버튼이 있습니다.\n동영상이나 GIF로 저장하거나 공유하려면 “내보내기”를 사용합니다.';

  @override
  String get helpSceneTitle => '씬';

  @override
  String get helpSceneDesc =>
      '하나의 프로젝트(동영상 한 편) 안을 장면(컷)별로 나누어 관리하는 기능입니다. 폴더가 프로젝트 단위의 정리라면, 씬은 한 편의 동영상 안에서 장면 전환을 표현하는 데 사용합니다. 타임라인의 씬 탭에서는 씬 추가·복제·삭제·이름 변경·순서 변경이 가능합니다. 다중 선택 모드로 전환하면 여러 씬을 한 번에 이동·복제·삭제할 수도 있습니다.';

  @override
  String get helpCameraKeyframeTitle => '카메라 키프레임';

  @override
  String get helpCameraKeyframeDesc =>
      '타임라인 상의 특정 위치에 카메라의 위치·확대율·회전을 기록해 두는 기능입니다. 키프레임 사이는 자동으로 부드럽게 보간되므로, 팬(좌우 이동)이나 줌인·줌아웃 같은 카메라 워크를 쉽게 넣을 수 있습니다.';

  @override
  String get helpEffectFilterTitle => '연출 필터';

  @override
  String get helpEffectFilterDesc =>
      '씬이나 프레임에 적용할 수 있는 영상 효과(흐림·색조 보정·페이드 인·아웃·픽셀 아트 등)입니다. 손그림 자체는 바꾸지 않고, 연출로서 화면 전체의 느낌을 조정하고 싶을 때 사용합니다. 그리기 필터 중 톤 커브(프리셋과 강도)·레벨 보정·선명하게·언샤프 마스크·비네트(색·범위·농도)·수채 경계·모니터 화면도 여러 프레임에 같은 효과를 한 번에 줄 수 있도록 연출 필터에 들어 있습니다. 모니터 화면의 “깜빡임”을 올리면 밝은 띠가 화면을 천천히 흘러가고 밝기가 살짝 흔들립니다(같은 프레임은 항상 같은 모습입니다). 픽셀 아트는 배색 방식(색을 지정하지 않음·색을 지정함·색 수를 지정함·팔레트에서 선택)도 고를 수 있습니다. 색을 제한하면, 한 가지 색으로는 원래 색과 먼 곳을 사용할 수 있는 색 중 두세 가지를 규칙적으로 배치해(디더링) 원래 색에 가깝게 하며, 이 배치는 프레임이 바뀌어도 움직이지 않습니다. 윤곽 부분은 또렷하게 유지합니다. 디더링은 스위치로 켜고 끌 수 있으며, 끄면 가장 가까운 한 가지 색으로 칠합니다. 연출 필터는 여러 개를 겹쳐서 적용할 수 있으며, 그 적용 순서는 타임라인상의 배열 순서를 따릅니다. 필터 목록을 드래그로 재배열하면 실제로 화면에 반영되는 순서도 바뀝니다. 필름의 입자감 같은 노이즈를 프레임마다 변화시키며 적용하는 연출 필터입니다. 강도·양(노이즈가 올라가는 밀도)·입자 크기를 슬라이더로 조정할 수 있습니다. 같은 프레임으로 돌아오면 같은 입자 모양이 되므로 스크러빙 중에는 깜빡이지 않고, 재생하면 입자가 움직이는 것처럼 보입니다. 화면에 내리는 비를 표현하는 연출 필터입니다. 내리는 정도(빗방울 수)·속도·빗방울 크기·바람 방향 각도를 슬라이더로 조정할 수 있습니다. 각 빗방울은 프레임이 진행될수록 일정한 속도로 계속 내리므로 자연스러운 비의 움직임이 됩니다. 움직이는 노이즈는 종류(필름 입자·TV 잡음·컬러 노이즈·오래된 필름·글리치)를 고를 수 있습니다. 그 밖에도 모양을 바꾸며 흐르는 안개, 깊이감 있게 흩날리는 눈·꽃잎·색종이, 떠오르며 반짝이는 빛 입자, 그림을 일렁이게 하는 아지랑이가 있습니다. 움직임은 프레임 번호로 정해지므로 같은 프레임은 항상 같은 모습입니다. 커스텀 흩뿌리기에서는 좋아하는 이미지를 골라 밀도·속도·방향·무작위도·명멸·흔들림·크기·회전·출현 범위·수명·중력·바람·색 변화를 정해 흩뿌릴 수 있습니다. 설정은 이름을 붙여 저장하거나 공유 카드로 전달할 수 있습니다. 이동을 끄면 제자리에서 흔들림과 명멸만 작동합니다. 적용할 때 이름을 붙여 저장하면 연출 필터 목록에 추가되어 다음부터 고를 수 있습니다. 각 항목은 켜고 끌 수 있으며, 꺼도 값은 남습니다. 저장한 커스텀 흩뿌리기는 목록의 메뉴에서 복제·편집·이름 변경·삭제할 수 있습니다. 색조 조정의 채도·명도·대비·휘도는 모두 -100~100이며, 휘도는 흑백으로 바꿨을 때의 밝기(휘도)를 조정합니다. 검정은 검정으로 유지하고 색상을 지키면서 밝게/어둡게 할 수 있으며, 선명한 색은 흰색 쪽으로 가까워지면서 휘도가 올라갑니다. 페이드 인·페이드 아웃, 색조 조정, 이진화, 질감 변경, 먹물 고임, VHS 노이즈도 연출 필터로 고를 수 있습니다. 세피아나 모노크롬 단독 항목은 연출 필터 추가 목록에 없습니다.';

  @override
  String get helpEndCardTitle => '엔드마크';

  @override
  String get helpEndCardDesc =>
      'NIARIM 엔드마크는 MP4, WebM, AVI 끝에 붙는 5초 로고이며, 메이킹 동영상에도 붙습니다. GIF에는 대신 모서리에 NIARIM 아이콘과 앱 이름이 작게 들어갑니다. 혜택이 유효하면 작품별로 표시 여부를 바꿀 수 있습니다. 만료 후에도 설정이 저장됩니다.';

  @override
  String get helpAutoSaveTitle => '자동 저장';

  @override
  String get helpAutoSaveDesc =>
      '편집 중 자동 저장본을 최대 3개까지 보관합니다. 작품 파일이 손상되면 읽을 수 있는 최신 자동 저장본에서 자동으로 복구합니다. 저장 목록에서 자동 저장과 수동 저장(세이브 슬롯 또는 세이브 트리)을 전환해 불러올 버전을 선택할 수 있습니다.';

  @override
  String get saveDataManualTab => '수동 저장';

  @override
  String get saveDataAutosavesEmpty => '이 작품에는 아직 자동 저장본이 없습니다.';

  @override
  String projectAutosaveRecovered(String time) {
    return '작품 파일이 손상되었거나 찾을 수 없어 최신 자동 저장본($time)에서 복원했습니다. 다른 저장 데이터를 선택해 불러올 수도 있습니다.';
  }

  @override
  String get projectAutosaveRecoveredTitle => '작품 파일을 열 수 없습니다';

  @override
  String get projectAutosaveRecoveredContinue => '이 내용으로 계속';

  @override
  String get autosaveRecoveryChooseData => '불러올 데이터 선택';

  @override
  String get helpSaveSlotTitle => '세이브 슬롯';

  @override
  String get helpSaveSlotDesc =>
      '정해진 수의 저장 칸(슬롯)에, 직접 저장 위치를 선택하며 저장하는 방식입니다. 슬롯 수는 설정(저품질 5개·중품질 10개)으로 정해집니다. 덮어쓸 칸을 매번 직접 선택하므로, “이 시점의 상태는 남겨두고 싶다”는 관리가 쉬운 방식입니다.';

  @override
  String get helpSaveTreeTitle => '세이브 트리';

  @override
  String get helpSaveTreeDesc =>
      '저장할 때마다 새로운 저장 지점이 만들어지고, 과거의 저장 지점에서 분기하여 다른 히스토리를 만들 수 있는(가지가 나뉘는) 저장 방식입니다. 개수 제한이 없어, “그때 그 버전으로 돌아가서 다른 전개를 시도해 보고 싶다”는 사용법에 적합합니다. 화면에는 저장 지점이 아래에서 위로 뻗어나가는 나무 모양 도표로 표시됩니다.';

  @override
  String get helpFolderTitle => '폴더';

  @override
  String get helpFolderDesc =>
      '프로젝트(작품)를 그룹화해 정리하는 기능입니다. 여러 계층에 대응하므로 같은 작품의 여러 화수나 시리즈물을 모아 관리할 수도 있습니다(예: 「작품명」 폴더 안에 「제1화」「제2화」…로 프로젝트를 나열). 하나의 동영상 안에서 장면을 나누어 만들고 싶다면 폴더가 아니라 타임라인 화면의 씬 탭에 있는 「씬」 기능을 이용해 주세요.';

  @override
  String get helpTrashTitle => '휴지통';

  @override
  String get helpTrashDesc =>
      '삭제한 프로젝트가 임시로 이동하는 곳입니다. 완전히 삭제되기 전까지는 여기서 복원할 수 있습니다. 설정에서 자동 삭제까지의 일수(OFF/30일/60일/90일)를 지정할 수 있습니다.';

  @override
  String get helpShareTitle => '공유(.niashare)';

  @override
  String get helpShareDesc =>
      '프로젝트를 다른 사람(또는 자신의 다른 기기)에게 전달하기 위한 공유 전용 파일 형식입니다. 받은 쪽이 이 파일을 열면 복제되어 자신의 프로젝트 목록에 추가됩니다. 공유 원본인 .niashare 파일 자체는 변경되지 않습니다. 프로젝트에서 자동 채색 설정을 사용하는 경우, 파일을 만들 때 “자동 채색 설정 포함”을 선택하면 설정도 함께 전달할 수 있습니다.';

  @override
  String get helpTransferTitle => '데이터 이전(.niatra)';

  @override
  String get helpTransferDesc =>
      '설정·소재·브러시·자동 채색 설정·테마·팔레트(컬러 피커·픽셀 아트 전용) 등 앱 전체 환경을 다른 기기로 한꺼번에 이전하는 기능입니다. 이전할 항목은 체크박스로 개별 선택할 수 있으며, 제작 중인 프로젝트도 선택해서 포함할 수 있습니다(선택한 프로젝트는 소재·글꼴까지 통째로 이전됩니다). 개별 프로젝트만 전달하고 싶을 때는 “공유(.niashare)”도 사용할 수 있습니다.';

  @override
  String get helpVideoExportTitle => '동영상 내보내기(MP4·WebM·GIF·AVI)';

  @override
  String get helpVideoExportDesc =>
      'MP4, WebM, GIF, AVI로 내보낼 수 있습니다. 무료 버전에서는 작품을 최대 90초까지 늘릴 수 있습니다. 90초가 넘는 작품 전체를 내보내려면 프리미엄이나 최대 길이 혜택이 필요합니다. 처음 90초를 내보낼 수도 있습니다. 내보내기 FPS를 바꿔도 작품의 재생 시간은 유지됩니다. 내보내기 전에 본편의 길이와 엔드마크 유무를 확인할 수 있습니다. 타임라인의 오디오와 동영상 소재의 소리는 MP4·WebM·AVI에 들어갑니다(GIF는 소리 없음).';

  @override
  String get helpTransparentWebmTitle => '투명 WebM';

  @override
  String get helpCommunityTitle => '작품 광장';

  @override
  String get helpCommunityDesc =>
      '애니메이션·일러스트 작품을 YouTube 동영상으로 커뮤니티에 게시하고, 다른 사용자의 작품을 둘러볼 수 있는 기능입니다. “신작”·“랭킹”·“팔로잉”·“검색”·“북마크됨”의 5개 탭으로 목록을 전환할 수 있습니다. “검색” 탭에서는 작품 제목 또는 게시자 이름으로 검색할 수 있으며, 태그 검색 모드로 전환하면 태그로 작품을 좁혀볼 수 있습니다. 태그는 게시자 외의 사용자도 자유롭게 추가·삭제할 수 있습니다(게시자가 잠근 태그는 게시자 본인만 해제할 수 있습니다). 작품 상세 화면에서 태그를 누르고 “이 태그로 찾기”를 선택하면 같은 태그의 작품을 찾을 수 있습니다.\n작품 카드를 탭하면 드래그·크기 조절이 가능한 플로팅 미리보기 창이 열려 다른 화면을 조작하면서도 계속 시청할 수 있습니다. “상세보기” 버튼으로 작품의 상세 화면(게시자·게시일·태그 편집·북마크·추천 등)을 열 수 있습니다. 게시자 이름 옆의 “팔로우” 버튼을 누르면 팔로우가 되어, “팔로잉” 탭에서 그 작가의 게시물만 최신순으로 모아 볼 수 있습니다. 팔로잉 목록, 팔로워 목록, 북마크한 작품 목록은 본인만 볼 수 있습니다. 다른 사용자에게는 팔로잉 수와 팔로워 수만 표시합니다. 팔로우, 북마크 또는 추천를 해도 상대방에게 해당 작업에 대한 개별 알림이 전송되지 않습니다. 다른 사람의 작품(자신의 게시물은 제외)은 “추천” 버튼으로 재게시할 수 있으며, 팔로우 중인 작가가 누군가의 작품을 추천하면 그 작품도 “게시일”과 “추천한 날짜” 중 더 최근인 쪽을 기준으로 “팔로잉” 탭에 섞여 표시됩니다(카드에 “○○님이 추천함”이라고 표시). 북마크한 작품은 작품 광장의 “북마크됨” 탭에 모아서 표시되며, 내 게시자 페이지의 “북마크” 탭에서도 확인할 수 있습니다. 작품과 사용자를 신고할 수 있습니다. 숨기기는 내 화면에만 적용되며, 차단은 로그인 상태에서 서로의 게시물을 숨깁니다. 탭 아래의 전환에서 “세로 화면”을 고른 뒤 작품을 탭하면 그 작품부터 “세로 화면 모드”로 재생하며, 위로 스크롤하면 이전 작품, 아래로 스크롤하면 다음 작품으로 넘어갑니다.\n하루에 게시할 수 있는 작품 수에는 상한이 있으며, 무료 회원은 하루 1개, 프리미엄 회원은 하루 3개까지입니다. 목록 위의 “표시 필터” 버튼으로 “생성형 AI 이미지·동영상 포함” 작품을 숨길 수 있습니다. 화면 오른쪽 위의 “숨김 설정” 버튼(사선이 그어진 눈 아이콘)에서는 작품 제목만을 대상으로 하는 숨길 제목 키워드와 작품 광장에서 작품에 붙은 태그만을 대상으로 하는 숨길 태그를 “새로 추가”로 하나씩 등록하고 연필 아이콘으로 수정하거나 휴지통 아이콘으로 삭제할 수 있습니다. 쉼표나 #은 필요하지 않습니다. 이 필터는 신작·랭킹·팔로잉(추천 포함)·세로 화면 모드·게시자 페이지·작품 상세·북마크에 적용됩니다. “생성형 AI 이미지·동영상 포함”은 게시할 때 게시자가 직접 표시하는 항목이며, 게시한 후에도 게시자 본인만 변경할 수 있습니다(“내 게시물” 또는 작품 상세 화면에서 변경). YouTube에서 동영상을 삭제하거나 비공개로 한 작품은 작품 광장에도 표시되지 않습니다(보통 하루 이내). 비공개로 한 동영상을 YouTube에서 공개 또는 일부 공개로 되돌리면 다시 표시됩니다. 동영상을 삭제한 작품은 며칠 안에 작품 광장에서도 삭제되며 되돌릴 수 없습니다. 게시자는 자신의 작품마다 태그 NG 단어를 등록할 수 있으며, 그 단어를 포함한 태그는 누구도 붙일 수 없게 됩니다(작품 설정 화면에서 등록·삭제할 수 있습니다).';

  @override
  String get helpRankingPeriodTitle => '랭킹 집계 기간';

  @override
  String get helpRankingPeriodDesc =>
      '랭킹은 각 기간에 새로 받은 북마크 수 또는 추천 수로 순위가 정해집니다. 데일리는 일본 시간 0시부터 24시, 주간은 월요일 0시부터 일요일 24시, 월간은 1일 0시부터 말일 24시, 연간은 1월 1일 0시부터 12월 31일 24시까지입니다. 기간 중에는 북마크나 추천이 추가될 때마다 순위가 바뀌고, 기간이 끝나는 시점의 순위로 확정됩니다. 미션 판정도 이 확정된 순위로 합니다. 누적은 전체 기간의 합계입니다. 북마크 수와 추천 수 모두 일간·주간·월간·연간·누적으로 전환할 수 있습니다.';

  @override
  String get helpGrievanceOfficerTitle => '고충 처리 담당자(Grievance Officer)';

  @override
  String get helpGrievanceOfficerDesc =>
      '작품 광장의 작품·댓글 등 콘텐츠에 대한 고충은 앱 내 신고 기능을 이용하거나, 고충 처리 담당자 Mizuki Nakura에게 support@miranima-studio.com으로 이메일을 보내 주세요. 대상 작품명 또는 URL과 고충 사유를 적어 주세요. 접수 후 24시간 이내에 접수 확인을 하고, 7일 이내에 처리 결과를 알려 드립니다.';

  @override
  String get helpWatermarkEntryTitle => '워터마크';

  @override
  String get helpWatermarkEntryDesc =>
      '이미지나 텍스트로 서명 또는 로고를 넣을 수 있습니다. 추가와 편집에는 혜택이 필요하며 배치한 워터마크는 만료 후에도 내보낼 수 있습니다.';

  @override
  String get helpPremiumEntryTitle => '프리미엄';

  @override
  String get helpPremiumEntryDesc =>
      '프리미엄은 Android판(Google Play)에서 월 550엔·연 5,500엔(세금 포함)입니다. Windows판에서는 현재 프리미엄 구매를 제공하지 않습니다. Android판에서 구매한 프리미엄은 같은 Google 계정으로 로그인한 Windows판에서도 쓸 수 있습니다. 최대 길이 특전이 유효한 동안은 최대 2시간까지 제작·내보내기할 수 있습니다. 기한 후에도 작품은 남고, 색 보정 등을 반영한 처음 90초를 내보낼 수 있습니다. 엔드 마크는 내보내기 시작 시점의 특전으로 정해집니다. 무료판에서는 MP4·WebM·AVI 끝에 5초 엔드 마크가 붙고, GIF 모서리에 작게 NIARIM 아이콘과 앱 이름이 들어갑니다.';

  @override
  String get helpPremiumExpiryTitle => '혜택이 만료되면';

  @override
  String get helpPremiumExpiryDesc =>
      '90초가 넘는 작품 전체를 내보내려면 프리미엄이나 최대 길이 혜택이 필요합니다. 만료 후에도 처음 90초는 내보낼 수 있습니다. 작품 데이터는 그대로 저장되어 있습니다. 프레임을 새로 추가하거나 복제하는 것은 90초까지만 가능합니다. 편집 기록이 남아 있으면 실행 취소와 다시 실행으로 삭제한 프레임을 복구할 수 있습니다. 엔드마크 혜택 만료 후 새로 내보내는 MP4·WebM·AVI 끝에는 5초간 NIARIM 로고가 붙습니다. GIF와 이미 내보낸 파일에는 영향이 없습니다. 내보내기를 시작할 때의 조건이 그 내보내기가 끝날 때까지 적용됩니다. 배치한 워터마크, 적용한 색 보정, 자동 작업의 결과는 남습니다. 저장한 자동 작업을 다시 실행하려면 유효한 혜택이 필요합니다.';

  @override
  String get helpOpalRewardsTitle => '오팔·혜택';

  @override
  String get helpOpalRewardsDesc =>
      '미션을 달성하거나 광고를 보고 오팔을 모아 혜택과 교환할 수 있습니다. “오팔·혜택”을 엽니다. 잔액을 확인하거나 오팔을 획득하려면 Google 계정으로 로그인해야 합니다. Premium 회원도 오팔을 모을 수 있습니다.\n“미션” 탭에서는 달성한 미션을 “받기” 또는 “모두 받기”로 받습니다. “누적 로그인 보너스”에서는 매일 받는 오팔과 누적 로그인 일수에 따른 보너스를 받을 수 있습니다. “주간 및 월간 미션”은 한 주·한 달 동안 로그인한 일수로 달성하며, “작품 광장 체류 미션”은 작품 광장을 열어 둔 시간을 일본 시간 기준으로 집계합니다(재생이나 조작은 필요 없습니다). 그 밖에 작품 게시, 북마크, 추천, 팔로워, 북마크 순위 미션이 있습니다.\n“광고 보고 오팔 받기” 탭에서는 보상형 광고를 보고 오팔을 모을 수 있습니다. 재생할 수 있는 횟수는 광고 재고 등에 따라 달라집니다. “혜택 교환” 탭에서는 혜택과 기간을 선택하면 필요한 오팔 합계가 표시되며, “오팔로 교환”으로 교환할 수 있습니다. “혜택 컴플리트 팩 (Premium 회원과 동일한 구성)”도 선택할 수 있습니다. 교환하기 전에 “중복·만료 확인”으로 혜택의 중복과 만료일을 확인할 수 있습니다. 받은 오팔과 사용한 오팔은 잔액 영역의 “오팔 거래 내역”에서 볼 수 있습니다.\n“광고 보고 오팔 받기”와 “혜택 교환” 탭의 잔액 영역에서는 “잔액 새로고침”으로 잔액을 다시 불러올 수 있습니다. “쿠폰 코드 입력”에서 쿠폰 코드를 입력하면 오팔을 받을 수 있습니다(대문자와 소문자, 공백, 하이픈은 구분하지 않습니다). “선물함”에서는 운영자가 보낸 선물을 받을 수 있습니다.\n“스마트폰×Windows 연동 미션”에서는 스마트폰 앱과 Windows 앱 양쪽에서 같은 계정으로 로그인하면 한 번만 오팔을 받을 수 있습니다. Windows 앱에는 보상형 광고 탭이 없지만, 미션과 혜택 교환은 똑같이 사용할 수 있습니다.';

  @override
  String get helpPerformanceSettingsTitle => '성능 설정';

  @override
  String get helpPerformanceSettingsDesc =>
      '기기 성능에 따라 저품질·중품질·고품질 프리셋 중에서 선택하거나, 각 항목을 개별로 설정(커스텀)할 수 있습니다. 저장 방식·동작 속도·어니언 스킨·기울기 감지 외에도, 실행 취소 횟수나 휴지통 자동 삭제 등 앱의 용량·동작 부담에 영향을 주는 설정도 여기에 모여 있습니다.';

  @override
  String get helpMaterialClipTitle => '소재 클립(텍스트·이미지·동영상·오디오)';

  @override
  String get helpMaterialClipDesc =>
      '타임라인의 텍스트·이미지·동영상·오디오 트랙에 배치한 클립입니다. 클립 본체를 길게 눌러 좌우로 드래그하면 표시 시작 위치를, 상하로 드래그하면 배치할 줄을 옮길 수 있고, 좌우 끝의 손잡이를 드래그하면 사용 범위(길이)를 바꿀 수 있습니다. 소재는 추가할 때마다 맨 아래 줄에 놓입니다. 줄 이름 왼쪽의 손잡이를 상하로 끌면 줄끼리 바꿀 수 있고, 이름 오른쪽의 펜으로 줄 이름을 바꿀 수 있습니다. 텍스트·이미지·동영상 클립을 탭하면 미리보기 아래에 편집 패널이 열립니다. 글자 내용·글꼴·색·외곽선, 위치·크기·X축/Y축/Z축 회전·불투명도(미리보기에서 드래그해도 움직일 수 있고, 키프레임을 추가하면 움직임이 됩니다), 마스크(사각형·타원·흐림·반전), 배치할 줄을 바꿀 수 있으며 복제·삭제도 여기서 할 수 있습니다. 오디오 클립은 상세 시트에서 음량·페이드를 조정합니다.';

  @override
  String get helpGestureSettingsTitle => '제스처 설정';

  @override
  String get helpGestureSettingsDesc =>
      '두 손가락 탭·세 손가락 탭·두 손가락 스와이프·길게 누르기에 실행 취소/다시 실행·프레임 이동·스포이트 등의 동작을 할당할 수 있는 설정입니다. 펜 버튼(지원 스타일러스 사용 시)에도 별도로 동작을 할당할 수 있습니다. 메뉴를 열지 않고 자주 쓰는 동작을 바로 불러오고 싶을 때 편리합니다. 4손가락 이상 탭에도 할당할 수 있습니다. 길게 누르기를 스포이트로 하고 있을 때는 그리는 중에 손가락을 멈춘 채 길게 눌러 그 자리의 색을 집는 「길게 눌러 스포이트」도 쓸 수 있습니다.';

  @override
  String get helpBucketDetailSettingsTitle => '페인트 통 채우기 세부 설정';

  @override
  String get helpBucketDetailSettingsDesc =>
      '설정 화면의 “페인트 통 채우기”에서 허용 오차(클릭한 위치의 색에서 어디까지의 색 차이를 같은 영역으로 볼지)·확장 px(채운 영역을 경계 바깥쪽으로 넓혀 선화와의 틈을 메우는 정도)·선 아래까지 파고들기(확장분을 선화 위에 덮어쓰지 않고, 선의 모양은 유지한 채 뒤쪽으로 채우기 색을 합성)를 조정할 수 있습니다. “끊긴 선을 이어서 채우기”를 켜면 선의 시작점과 끝점이 떨어져 있거나 선의 끝이 다른 선 바로 앞에서 멈춰 있을 때도 선의 끝을 그 방향과 휘어진 정도 그대로 늘여 틈을 이은 뒤 채웁니다. 선화에 작은 틈이 있거나 덜 칠해진 부분이 신경 쓰일 때 조정하면 마무리가 안정됩니다.';

  @override
  String get helpStampToolTitle => '스탬프 도구';

  @override
  String get helpStampToolDesc =>
      '등록된 이미지를 브러시처럼 캔버스에 배치하여 집중선, 배경 패턴, 소품 등을 다시 그리지 않고 재사용하는 도구입니다. 픽셀 모드에서는 픽셀 아트 필터와 동일한 처리를 사용해 투명 경계를 선명하게 유지하면서 픽셀화와 감색을 수행합니다. 모자이크는 별도의 효과이며 스탬프 픽셀 모드에는 사용하지 않습니다. 스탬프 패널에서 회전 각도와 크기도 조절할 수 있습니다.';

  @override
  String get helpToneFillTitle => '스크린톤 채색';

  @override
  String get helpToneFillDesc =>
      '페인트통 도구 설정에서 단색 채우기를 스크린톤 채우기로 바꾸면 선택한 망점·선 무늬 등의 스크린톤 패턴으로 채울 수 있습니다. 픽셀 모드 전용 체크무늬·격자무늬 스크린톤도 준비되어 있어, 픽셀 아트 질감을 살린 채색이 가능합니다. 프릴이나 니트, 타이츠 등 손그림으로는 손이 많이 가는 세밀한 무늬도 간단히 그릴 수 있습니다. 오리지널 스크린톤을 직접 만들어 추가하거나 다른 사용자와 공유할 수도 있습니다. 톤 목록은 망점, 선, 직물 무늬와 픽셀 무늬를 모아서 보여 줍니다. 픽셀 디더 이름에는 입자 크기, 행렬 크기와 농도가 표시됩니다.';

  @override
  String get helpPixelModeTitle => '픽셀 모드';

  @override
  String get helpPixelModeDesc =>
      '브러시·폰트·스탬프 각각에 준비된 설정으로, 켜면 안티에일리어싱을 제거해 또렷한 픽셀 아트풍 윤곽으로 그려집니다. 일부러 옛날 게임 같은 질감을 내고 싶을 때나 저해상도 느낌을 연출하고 싶을 때 사용합니다. 색상 모드는 “색을 지정하지 않음”, “색을 지정함”, “색 수를 지정함”, “팔레트에서 선택”의 4가지 중에서 고를 수 있으며, 픽셀 아트 전용 팔레트도 사용할 수 있습니다.';

  @override
  String get helpHomeScreenTitle => '홈 화면';

  @override
  String get helpHomeScreenDesc =>
      '앱을 실행하면 처음 표시되는 화면으로, 프로젝트·작품 목록·공유·휴지통 탭을 전환해 볼 수 있습니다. 검색으로 프로젝트 이름으로 좁혀 찾을 수도 있습니다. 프로젝트 탭에서는 새 프로젝트 만들기와 폴더 만들기를 고를 수 있습니다.';

  @override
  String get helpNewProjectTitle => '새 프로젝트 만들기';

  @override
  String get helpNewProjectDesc =>
      '캔버스 크기·fps·길이(초 단위. 이후 타임라인에서의 프레임 증감과도 연동)·그리기 영역(내보내기 범위보다 넓게 그려둘 수 있는 설정)·사용할 자동 채색 설정 등을 한꺼번에 지정한 뒤 프로젝트를 만듭니다.';

  @override
  String get helpThemeSettingsTitle => '테마 설정';

  @override
  String get helpThemeSettingsDesc =>
      '내장 테마 프리셋 28종에서 앱 전체의 배색을 고를 수 있습니다. 프리셋 색은 고정된 것이 아니며, 색상 사용자 지정에서 기본 색 7가지(강조색·글자·버튼 글자·패널 배경·메뉴 배경·업데이트 표시·경고)를 색상 선택기로 자유롭게 바꾸어 조합할 수 있습니다. 「색상 상세 설정」에서는 강조 글자·메뉴 글자·선택 색·선택 글자도 따로 지정할 수 있습니다. 바꾼 색은 테마로 저장하거나 파일로 전달할 수도 있습니다. 제목·항목명용 글꼴과 설명문용 글꼴이 나뉘어 있어 가독성을 유지하면서 꾸밀 수 있습니다.';

  @override
  String get helpWorkspaceSettingsTitle => '작업 공간 설정';

  @override
  String get helpWorkspaceSettingsDesc =>
      '왼손 모드(도킹 패널 좌우 반전), 손바닥 도구 표시 조건 등을 모아 설정할 수 있는 화면입니다. Android판에서는 PC/DeX 모드 수동 전환도 여기에 있습니다. Windows판은 항상 PC 레이아웃이며 스마트폰 모드로의 전환은 없습니다. 사용하는 기기와 주로 쓰는 손에 맞춰 작업하기 쉬운 레이아웃으로 조정할 수 있습니다.';

  @override
  String get helpPenSettingsTitle => '펜 설정';

  @override
  String get helpPenSettingsDesc =>
      '판 태블릿·액정 태블릿의 필압 곡선과 더불어, 펜 옆면 버튼(지원 스타일러스 사용 시)에 지우개 전환이나 스포이트 등의 동작을 할당할 수 있는 설정 화면입니다. 손떨림 보정의 강도도 여기서 바꿀 수 있으며, 모든 브러시에 같은 강도로 적용됩니다.';

  @override
  String get helpMaterialListTitle => '소재 목록';

  @override
  String get helpMaterialListDesc =>
      '프로젝트에서 사용 중인 이미지·동영상·오디오 소재를 한꺼번에 확인할 수 있는 화면입니다. 타임라인에 배치한 소재의 원본 파일이 여기에 모입니다.';

  @override
  String get helpFrameOperationsTitle => '프레임 조작';

  @override
  String get helpFrameOperationsDesc =>
      '프레임 목록에서는 새로 추가·복제·삭제할 수 있고, 다중 선택 모드에서는 여러 프레임을 한꺼번에 이동·복제·삭제할 수 있습니다. 보유 셀 수를 늘리면 같은 프레임을 여러 칸에 걸쳐 계속 표시할 수 있어(이른바 “멈춤”), 움직임이 적은 컷에서 매수를 절약할 수 있습니다. 캔버스의 프레임 목록에서 프레임을 길게 누르면 그 프레임의 복제·삭제·유지 셀 수를 선택할 수 있습니다.';

  @override
  String get helpSceneOperationsTitle => '씬 조작';

  @override
  String get helpSceneOperationsDesc =>
      '타임라인의 씬 탭에서는 씬 추가·복제·삭제·이름 변경·순서 바꾸기를 할 수 있습니다. 다중 선택 모드로 하면 여러 씬을 한꺼번에 이동·복제·삭제하는 것도 가능합니다.';

  @override
  String get helpQuickToolManagementTitle => '빠른 도구 관리';

  @override
  String get helpQuickToolManagementDesc =>
      '자주 쓰는 도구 조합을 등록해두고 탭 한 번으로 순서대로 전환할 수 있는 기능입니다. 길게 누르거나 위로 스와이프하면 관리 팝업이 열려 등록 내용과 순서를 편집할 수 있습니다.';

  @override
  String get helpTransformSelectionTitle => '선택 범위 변형';

  @override
  String get helpTransformSelectionDesc =>
      '선택 도구로 감싼 범위는 캔버스 왼쪽 아래에 나오는 “이동”, “크기 조절”, “회전” 버튼으로 모드를 고른 뒤 선택 범위 안을 드래그해 변형할 수 있습니다. 실수로 그린 부분의 위치를 조정하거나, 일부만 확대해 강조하고 싶을 때 사용합니다. 같은 바의 “전체 선택”을 누르면 그리고 있는 레이어 전체가 선택 범위가 되므로, 레이어 전체의 이동·회전·크기 조절도 같은 방법으로 할 수 있습니다(예전의 독립된 “변형 도구”는 여기로 통합했습니다). 격자점을 개별적으로 드래그해 더 자유롭게 일그러뜨리고 싶다면 같은 바의 “자유 변형”, “메시 변형”을 사용하세요.';

  @override
  String get helpGradientAutofillTitle => '그라데이션 채색(자동 채색 설정)';

  @override
  String get helpGradientAutofillDesc =>
      '자동 채색 설정의 각 부위에는 단색뿐 아니라 그라데이션도 설정할 수 있습니다. 드래그로 이동할 수 있는 대칭 핸들로 그라데이션의 범위·각도를 직관적으로 조정할 수 있습니다. 각 부위에는 “지정 색상으로 테두리”도 설정할 수 있습니다. 체크하면 채색 범위의 가장 바깥쪽(선화와 맞닿는 부분)에 지정한 색상·두께의 선이 그려집니다. 테두리 색은 컬러 피커로 자유롭게 선택할 수 있고, 두께는 슬라이더·±버튼·숫자 직접 입력 중 어느 방법으로도 조정할 수 있습니다. 설정 항목 바로 위에 미리보기가 표시되어, 실제로 자동 채색을 실행하기 전에 색상과 두께를 확인할 수 있습니다.';

  @override
  String get helpColorPickerTitle => '컬러 피커';

  @override
  String get helpColorPickerDesc =>
      'HSV와 RGB를 한 화면에서 전환하며 색을 고를 수 있는 컬러 피커입니다. 팔레트 기능으로 사용 중인 색상 세트를 저장하고 불러올 수 있습니다. 팔레트는 파일 내보내기나 QR 코드로 다른 기기와 공유할 수도 있습니다.';

  @override
  String get helpUndoSettingsTitle => '실행 취소 횟수 설정';

  @override
  String get helpUndoSettingsDesc =>
      '성능 설정에서 실행 취소로 되돌릴 수 있는 동작 횟수를 조정할 수 있습니다. 횟수를 늘릴수록 안심하고 시행착오를 할 수 있지만 메모리 사용량도 늘어나므로, 저사양 기기에서는 횟수를 줄이면 동작이 가벼워집니다.';

  @override
  String get helpBrushFavoriteTitle => '브러시 즐겨찾기';

  @override
  String get helpBrushFavoriteDesc =>
      '브러시 목록에서 브러시의 별 아이콘을 탭하면 즐겨찾기 등록·해제를 할 수 있습니다(자동 채색 설정·스탬프·폰트·그리기 필터 등 앱 내 다른 즐겨찾기 기능과 같은 조작 방법입니다). 목록 위쪽의 별 아이콘으로 즐겨찾기만 표시하도록 필터링할 수도 있습니다. 실수로 삭제되지 않도록 즐겨찾기로 등록된 브러시는 삭제할 수 없습니다.';

  @override
  String get helpCustomBrushTitle => '커스텀 브러시';

  @override
  String get helpCustomBrushDesc =>
      '브러시 목록에서 미리 설치된 브러시를 길게 눌러 “복제”를 선택하면 이를 바탕으로 나만의 커스텀 브러시가 만들어집니다. 복제한 브러시는 굵기·불투명도·경도·회전·밀도·분산·흐림 반경 등의 파라미터를 자유롭게 편집할 수 있으며, 필요 없어지면 삭제할 수도 있습니다(미리 설치된 브러시 자체는 편집·삭제할 수 없습니다). 캔버스의 슬라이더로 바꾼 굵기와 불투명도는 브러시마다 저장됩니다. 미리 설치된 브러시도 마찬가지이며, 목록의 메뉴에서 기본값으로 되돌릴 수 있습니다. 폴더로 분류하거나 별 아이콘으로 즐겨찾기 등록도 할 수 있습니다.';

  @override
  String get helpLayerFolderTitle => '레이어 폴더';

  @override
  String get helpLayerFolderDesc =>
      '여러 레이어를 폴더로 정리할 수 있는 기능입니다. 파츠 수가 많은 일러스트에서도 레이어 패널을 보기 쉽게 유지할 수 있습니다. 클리핑은 폴더를 넘어서 적용할 수 없으므로, 클리핑을 사용할 경우 같은 폴더 안에 모아두면 안전합니다.';

  @override
  String get helpSelectionLayerTitle => '선택 레이어';

  @override
  String get helpSelectionLayerDesc =>
      '레이어 패널 맨 위에 고정된 특별한 행으로, 선택 영역 자체를 그리는 레이어입니다. 선택 도구로 만든 영역을 펜·지우개·버킷으로 그리거나 지워서 다듬을 수 있습니다. 행 오른쪽의 버튼에서 “선택 영역 초기화”와 “선택 영역 반전”을 할 수 있습니다. 선택 영역 자체의 모양을 바꾸는 그리기 필터(가우시안 흐림·렌즈 흐림·어안 렌즈·안경 렌즈 왜곡·픽셀 아트·모자이크)만 적용할 수 있습니다. 추가 메뉴에서 추가할 수 없으며, 하나만 존재합니다. 다른 레이어의 메뉴에 있는 “선택 영역으로 만들기”를 사용하면 해당 레이어에 그려진 부분에서 선택 영역을 만들 수 있습니다.';

  @override
  String get helpLayerMultiSelectTitle => '레이어 다중 선택·일괄 조작';

  @override
  String get helpLayerMultiSelectDesc =>
      '레이어 패널의 선택 모드를 사용하면 여러 레이어를 체크박스로 한꺼번에 선택해 병합하거나 일괄 삭제할 수 있습니다. 병합은 일반·자동 채색용 선화·자동 채색 레이어끼리만 가능합니다(공통 레이어·폴더·타임라인 소재는 병합 대상 아님).';

  @override
  String get helpDrawingAreaTitle => '그리기 영역';

  @override
  String get helpDrawingAreaDesc =>
      '내보내기 범위보다 넓은 범위까지 그려둘 수 있는 설정입니다. 캔버스 위에는 내보내기 범위를 나타내는 빨간 테두리가 표시되며, 테두리 밖으로 삐져나온 부분은 내보내지지 않지만, 팬·줌 같은 카메라 워크로 보여줄 범위를 나중에 조정할 여지를 남길 수 있습니다. 새 프로젝트 만들기 시 배율을 설정합니다.';

  @override
  String get helpCanvasBackgroundTitle => '캔버스 배경색';

  @override
  String get helpCanvasBackgroundDesc =>
      '프로젝트의 캔버스 배경색을 설정할 수 있습니다. 투명 내보내기(투명 WebM)를 사용할 경우 배경색은 내보내기에 영향을 주지 않지만, 작업 중 보기 편하도록 원하는 색으로 바꿀 수 있습니다.';

  @override
  String get helpProjectDetailTitle => '프로젝트 상세 화면';

  @override
  String get helpProjectDetailDesc =>
      '프로젝트 이름·썸네일·즐겨찾기 등록·사용할 자동 채색 설정의 필터링 등 프로젝트별 설정을 한곳에서 확인·편집할 수 있는 화면입니다. 세이브 트리로 가는 입구도 여기에 있습니다.';

  @override
  String get helpWatermarkEditTitle => '워터마크 재편집';

  @override
  String get helpWatermarkEditDesc =>
      '공통 레이어 트랙에서 각도, 크기, 불투명도, 표시 범위를 조정합니다. 만료 후에도 배치한 워터마크는 작품과 내보내기 결과에 남습니다. 설정을 변경하려면 활성 혜택이 필요합니다.';

  @override
  String get helpAudioClipTitle => '음량 조절';

  @override
  String get helpAudioClipDesc =>
      '타임라인에 배치한 오디오 클립은 상세 시트에서 음량·페이드인·페이드아웃 시간을 조정할 수 있습니다. 효과음이나 배경음악의 음량 균형을 맞추거나, 곡의 시작·끝을 부드럽게 만들 수 있습니다.';

  @override
  String get helpPenSubToolTitle => '펜';

  @override
  String get helpPenSubToolDesc =>
      '펜 도구를 길게 누르면 일반 그리기 외에 스크린톤 붙이기·스탬프 배치 서브 도구로 전환할 수 있습니다. 도구를 일일이 바꾸지 않고도 같은 펜으로 여러 작업을 오갈 수 있습니다.';

  @override
  String get helpTiltDetectionTitle => '기울기 감지';

  @override
  String get helpTiltDetectionDesc =>
      '지원 스타일러스의 기울기 정보를 사용해, 펜촉을 눕혔을 때 선을 굵게·얇게 하는 등 실제 필기구에 가까운 필기감을 재현하는 설정입니다. 성능 설정에서 켜고 끌 수 있습니다.';

  @override
  String get helpFontImportTitle => '폰트 가져오기';

  @override
  String get helpFontImportDesc =>
      '기기 내의 폰트 파일을 직접 불러와 사용할 수 있게 하는 기능입니다. 설정 화면의 폰트 관리 “불러오기” 탭에서 추가할 수 있습니다. 배포되지 않은 자작 폰트나 구매한 상업용 폰트를 사용하고 싶을 때 이용합니다.';

  @override
  String get helpExportScreenTitle => '내보내기 화면';

  @override
  String get helpExportScreenDesc =>
      '형식(MP4·WebM·GIF·AVI), 내보낼 범위, 크기·화질을 고를 수 있습니다. 「프리셋」에서 「표준」「고화질」「사용자 지정」을 고를 수 있고, 「사용자 지정」에서는 FPS를 조정할 수 있습니다. 프레임을 연번 PNG 이미지로 내보낼 수도 있습니다. 동영상·이미지 내보내기 중에는 진행 상황이 표시되고 도중에 취소할 수도 있습니다. 걸리는 시간은 기기 성능에 따라 달라집니다. 내보낸 작품은 홈의 「작품 목록」에서 프로젝트 이름으로 찾을 수 있습니다. 사진 앱에 저장하거나 다른 앱에서 열려면 「공유」를 선택하세요.';

  @override
  String get helpDrawingFilterTitle => '그리기 필터';

  @override
  String get helpDrawingFilterDesc =>
      '선택한 레이어에 직접 적용하는 필터입니다(연출 필터가 타임라인 전체나 씬 단위로 적용되는 것과 달리 그리기 필터는 레이어 단위로 작동합니다). 제공되는 28종은 가우시안 흐림, 렌즈 흐림, 애니메 스타일, 톤 커브, 레벨 보정, 테두리, 선명하게, 언샤프 마스크, 비네트, 레트로 애니메, 브라운관, 이진화, 어안 렌즈, 색수차, 안경 렌즈 왜곡, 픽셀 아트, 질감 변경, 배경 어우러짐, 먹물 고임, 자동 선화, 프리즘, 색상 반전, 모자이크, 노이즈, 구체 음영, 수채 경계, 모니터 화면, 밸류 맞추기입니다. 수채 경계는 작업 레이어에 칠한 부분의 가장자리에만 색을 고이게 해 진하게 하여, 마른 수채화처럼 만듭니다(가장자리 안쪽은 칠한 그대로입니다. “색 경계에도 적용”을 켜면 이웃한 색의 경계에도 가장자리가 생깁니다). 모니터 화면은 그림을 모니터 너머로 보는 듯한 질감으로 만듭니다. “픽셀 크기”가 작으면 PC 모니터나 TV의 촘촘한 픽셀, 크면 라이브 공연장 대형 LED 전광판의 둥근 알갱이가 됩니다. “보는 거리”가 가까울수록 알갱이와 그 사이의 틈이 또렷하게 보이고, 멀수록 알갱이가 어우러지며 밝은 곳의 빛이 넓게 번집니다. 애니메 스타일은 색 수를 줄이고, 이웃한 색의 차이가 “색 차이 임계값” 이상인 경계에 “경계선 굵기”의 선을 어두운 쪽으로 긋습니다(선화의 선은 굵어지지 않습니다). 프리즘은 레이어에 그린 모양마다 무지개 6색(빨강·초록·하늘색·파랑·보라·빨강)으로 칠해 흐리게 하고, 레이어를 선형 닷지로 바꿉니다. 어두운 색의 가늘고 작은 잎 같은 모양을 별도의 레이어에 먼저 그린 뒤 사용하면 그림 위에 은은한 무지갯빛 줄기가 들어갑니다(블러 양은 일반적인 가우시안 흐림과 같은 기준). 구체 음영은 타원형 빛의 안쪽에 빛 색을, 바깥쪽에 그림자 색을 그려진 곳에만 겹칩니다(빛의 위치·크기는 캔버스 위에서도 드래그해 바꿀 수 있습니다). 테두리는 원본 레이어를 다시 쓰지 않고 결과만 새 레이어에 그립니다. 안경 렌즈 왜곡은 패널의 “펜”, “페인트통”으로 캔버스에 칠한 범위(“지우개”로 수정)에만 강한 안경 렌즈 같은 국소 왜곡을 적용합니다(선택 범위나 선택 레이어가 있으면 그 범위에서 시작합니다). 캔버스에 선택 범위가 있으면 그리기 필터는 그 안에만 적용됩니다. 픽셀 아트는 배색 방식(제한 없음, 색 지정, 색 수 지정, 팔레트 선택)도 고를 수 있습니다. 색을 제한하면, 한 가지 색으로는 원래 색과 먼 곳을 사용할 수 있는 색 중 두세 가지를 규칙적으로 배치해(디더링) 원래 색에 가깝게 합니다. 윤곽 부분은 섞지 않고 또렷하게 유지합니다. 색 수를 지정하면 그림의 많은 부분을 차지하는 색에서 고릅니다. 디더링은 스위치로 켜고 끌 수 있으며, 끄면 가장 가까운 한 가지 색으로 칠합니다. 크기는 “블록 크기 지정”(1~100의 100단계)과 “도트 수 지정”(가로·세로 도트 수 슬라이더. 왼쪽 끝은 1, 오른쪽 끝은 캔버스 크기) 중에서 바꿀 수 있으며, 그림의 가로세로 비율을 유지한 채 가로와 세로가 함께 바뀝니다. 두 지정 방식도 서로 연동됩니다. 어느 쪽이든 도트는 정사각형 그대로이고 반투명한 테두리가 생기지 않습니다. 자동 선화에서는 캔버스 위 미리보기에 겹쳐 표시되는 임시 벡터 제어점을 필터를 적용하기 전에 직접 편집할 수 있습니다. 캔버스를 확대·이동·회전하면서 미세 조정할 수 있습니다. 점을 드래그하면 해당 점만 이동합니다. “적용” 오른쪽의 “제어점 추가”를 고르고 선을 탭하면 제어점을 추가하고, “제어점 삭제”를 고르고 점을 탭하면 삭제할 수 있습니다(둘 다 고르지 않았을 때 점을 탭하면 확인한 뒤 삭제합니다). 편집한 형상이 그대로 적용 결과에 사용되며, 제어점의 이동·추가·삭제도 필터 편집의 실행 취소·다시 실행으로 하나씩 되돌릴 수 있습니다. 톤 커브는 곡선의 빈 곳을 탭하면 점을 추가하고, 점을 드래그하면 이동하며, 길게 누르면 삭제할 수 있습니다. R·G·B 색마다의 곡선은 RGB 곡선 다음에 적용됩니다. 레벨 보정도 R·G·B마다 따로 조정할 수 있고, 감마로 중간 밝기를 바꿀 수 있습니다. 테두리의 “안쪽으로 파고들기”로 원래 윤곽의 안쪽까지 테두리를 넓힐 수 있으며, 테두리의 새 레이어는 원래 레이어 바로 아래에 만들어집니다. 색수차는 어긋남을 X(가로)·Y(세로)·Z(중심에서 바깥쪽)에 얼마나 나눌지 지정할 수 있습니다. 어안 렌즈의 중심과 반지름은 캔버스 위의 ＋와 원의 손잡이를 드래그해서도 바꿀 수 있습니다. 비네트는 캔버스 전체의 네 모서리를 부드럽게 어둡게 합니다(그리지 않은 투명한 곳에도 그림자가 집니다). “범위”로 네 모서리에서 중심 쪽으로 어디까지 어둡게 할지, “농도”로 네 모서리의 어두운 정도를 조정할 수 있습니다. 안경 렌즈 왜곡은 실제 도수가 높은 안경처럼, 렌즈 너머의 풍경을 렌즈 중심 쪽으로 고르게 줄이거나(음수 값, 근시용) 넓히며(양수 값, 원시용), 렌즈 가장자리에서 윤곽이 계단처럼 어긋납니다. 먹물 고임은 선이 “최대 각도” 이하로 만나는 곳(초기값 90°에서는 예각과 직각: V자, 교차의 좁은 쪽, T자, 네모난 모서리)의 각 안쪽에만 고이며, 그보다 넓은 각에는 고이지 않습니다. 만나는 점에서 선의 가장자리로부터 “중앙 두께”, 그로부터 “범위” 끝을 향해 곧게 가늘어져 끝에서 0px이 되며 매끄럽게 뾰족해집니다. “중앙 두께”를 크게 해도 양쪽 먹물 고임의 끝을 잇는 직선 바깥으로는 부풀지 않으며, 가장 두꺼워도 가운데는 평평합니다. 범위 도중에 선이 끊기면 그 선에서는 끊긴 곳을 끝으로 삼아 0px까지 가늘어집니다(선마다 길이가 달라집니다). 이때도 두 먹물 고임은 각의 한가운데에서 어느 선으로부터나 같은 두께로 만납니다(긴 쪽 선의 먹물 고임은 거기서부터 범위 끝까지 가늘어집니다). 자동 선화는 밑그림 선의 중심을 따라 가는 선으로 그립니다. 가까이 붙은 선도 사이가 조금이라도 비어 있으면 두 줄 그대로 그리고, 선 안의 작은 흰 점만 메웁니다. 두 선이 가까워져 붙는 곳은 가운데에 한 줄을 긋지 않고, 밑그림처럼 두 선이 서서히 가까워지며 합쳐집니다. 선이 교차하거나 겹친 곳도 밑그림 그대로 각 선이 이어집니다(교차점으로 꺾이거나, 겹친 두 선이 한 줄로 녹아들지 않습니다). 비스듬히 얕게 교차하는 선도 교차한 채 곧게 이어지며, 맞닿기만 하는 선(머리를 따라 그린 머리카락 윤곽 등)은 각자 자기 쪽을 지나는 별개의 선으로 남습니다. 눈 같은 점은 채운 점 그대로 그립니다. “러프 선 굵기”보다 짧은 가지는 그리지 않습니다. “선 끝 테이퍼”는 스위치로 켜고 끌 수 있으며, 끄면 선 끝까지 같은 굵기가 됩니다. 배경 어우러짐은 배경의 빛과 그림자를 블렌드 모드 “하드 라이트”로 겹칩니다(그림자 색은 검정이나 회색이 아니라 배경의 그림자 부분 색을 어둡게 한 것). 주변의 색은 “오버레이”로 전체에 겹쳐 색의 방향을 맞추고, 아래에서 올라오는 반사광과 주변의 반사는 “스크린”으로, 네온 같은 강한 색광은 “더하기(발광)”로 윤곽에 넣습니다. “배경의 밝기·색감에 맞추기”는 배경보다 너무 밝거나 선명한 색을 배경의 범위로 가져오고, 어두운 곳·중간·밝은 곳을 각각 같은 밝기의 배경 색감 쪽으로 맞춥니다(선화의 검정은 그대로). “흐림 정도”는 색을 가져올 배경을 흐리게 하는 양입니다. 색조 조정에서는 채도·명도·대비·휘도를 각각 -100~100으로 조절할 수 있습니다. 명도는 검정까지 포함해 전체를 더하고 빼는 반면, 휘도는 흑백으로 바꿨을 때의 밝기(휘도)를 조정하므로 검정은 검정 그대로, 색상을 유지한 채 밝게/어둡게 할 수 있습니다(-100이면 검정, +100이면 휘도가 2배). 선명한 색은 흰색 쪽으로 가까워지면서 휘도가 올라가, 상한에서 멈추지 않고 밝아집니다.밸류 맞추기는 색상과 색감을 가능한 한 유지하면서 그림 전체의 휘도를 설정한 기준 휘도에 맞춥니다. 적용량을 낮출수록 원래 휘도가 더 남고, 채도로 색감의 강도를 조정할 수 있습니다. 질감 변경의 자동 입체는 기본으로 꺼져 있어 원래 그림의 명암에 따라 색이 바뀌고 음영은 그대로 유지됩니다. 켜면 형태에 맞춰 입체감과 음영을 자동으로 넣습니다. 색조 조정은 이 28종 목록에 들어 있지 않으며, 캔버스의 「색조 조정」 패널과 연출 필터에서 씁니다. 노이즈 안에는 필름 그레인·컬러 노이즈·VHS 노이즈 종류가 있습니다.';

  @override
  String get helpLayerKeyframeTitle => '레이어 키프레임(파츠 단위 애니메이션)';

  @override
  String get helpLayerKeyframeDesc =>
      '각 레이어의 위치·확대축소·회전을 프레임마다 지정하면 키프레임 사이가 자동으로 보간되는 기능입니다. 카메라 키프레임이 화면 전체를 움직이는 것과 달리, 이것은 개별 레이어만 움직입니다. 자동 채색의 각 파츠는 각각 독립된 레이어로 생성되므로, 파츠 단위 애니메이션(팔만 움직이기, 입만 여닫기 등)에 그대로 사용할 수 있습니다. 각 키프레임에는 “등속”, “천천히 시작”, “천천히 종료”, “천천히 시작하고 종료”, “튕김”이라는 이징(다음 키프레임으로의 연결 방식)을 개별적으로 설정할 수 있어, 단조로운 등속 이동뿐 아니라 튕기는 듯한 움직임도 표현할 수 있습니다. 타임라인 모드의 “애니메이션(키프레임)” 버튼에서 대상 레이어를 골라 설정합니다. 레이어의 그림 자체는 바뀌지 않고 표시 위치만 바뀌는 비파괴적인 변형입니다. 이 기능은 타임라인의 표시(미리보기·내보내기)에만 영향을 주며, 캔버스 모드에서의 실제 작화에는 영향을 주지 않습니다. 위치·확대 축소·회전 외에도 불투명도·앵커·스큐나 X축/Y축 회전도 키프레임으로 움직일 수 있습니다. 이징에는 값을 유지하다 다음에서 전환하는 「홀드」나 조금 지나쳤다가 돌아오는 종류도 있습니다.';

  @override
  String get helpLayerGroupTitle => '레이어 그룹(여러 파츠를 한꺼번에 움직이기)';

  @override
  String get helpLayerGroupDesc =>
      '여러 레이어를 하나의 키프레임 흐름으로 한꺼번에 움직이는 기능입니다. 예를 들어 “팔”이 피부·소매 2장의 자동 채색 파츠로 이루어져 있다면, 이 2장을 그룹화해두면 한 번의 키프레임 조작으로 함께 움직일 수 있습니다. 레이어 패널에서 여러 개를 선택(체크박스)한 상태로 하단 바의 “그룹화” 아이콘에서 만듭니다. 그룹의 움직임은 각 레이어 자체의 키프레임(설정되어 있다면)에 겹쳐서 적용되므로, 그룹 전체의 움직임과 개별 레이어의 미세 조정을 함께 사용할 수도 있습니다. 하나의 레이어는 동시에 하나의 그룹에만 속할 수 있습니다.';

  @override
  String get tipsScreenTitle => '활용 팁';

  @override
  String get tipsSearchHint => '팁 검색...';

  @override
  String get tipsCategoryVideo => '영상 제작 팁';

  @override
  String get tipsCategoryEfficiency => '제작을 빠르게 하는 팁';

  @override
  String get tipsCategoryDrawing => '작화를 부드럽게 하는 팁';

  @override
  String get tipsCategoryEffects => '연출·마무리 팁';

  @override
  String get tipsCategoryExport => '내보내기·조작 팁';

  @override
  String get tipsClipDuplicateTitle => '타임라인 소재도 복제·이동·삭제할 수 있습니다';

  @override
  String get tipsClipDuplicateDesc =>
      '이미지·동영상·오디오 클립을 탭하면 상세 화면이 열립니다. 복사 아이콘으로 복제하고, 삭제 아이콘으로 지울 수 있습니다. 클립을 길게 누른 채 드래그하면 시작 위치를 옮길 수 있습니다. 같은 효과음을 반복하거나 같은 이미지를 다른 장면에 배치할 때 편리합니다.';

  @override
  String get tipsTextCaptionTitle => '텍스트 도구로 자막 넣기';

  @override
  String get tipsTextCaptionDesc =>
      '텍스트 도구를 사용하면 자막이나 코멘트를 프레임마다 배치할 수 있습니다. 폰트를 픽셀 모드로 바꾸면 레트로 게임 같은 질감을 연출할 수도 있습니다.';

  @override
  String get tipsAutofillPresetTitle => '자동 채색 설정은 부위별로 등록해두기';

  @override
  String get tipsAutofillPresetDesc =>
      '피부·머리카락·옷 등 부위별로 음영까지 포함해 자동 채색 설정을 등록해두면, 선화만 그려도 채색 대부분을 자동화할 수 있습니다. 프로젝트마다 사용하는 설정만 필터링할 수도 있습니다.“한 번에 나눠 칠하기”라면 파트마다 선화를 나누지 않아도 안쪽을 짧게 긋는 것만으로 머리카락·피부·옷을 한 번에 나눠 칠할 수 있습니다.';

  @override
  String get tipsAutofillBaseCoatTitle => '자동 채색은 부위를 나누지 않고 밑칠 레이어로만 써도 편리합니다';

  @override
  String get tipsAutofillBaseCoatDesc =>
      '자동 채우기는 원래 파트별로 색을 나누는 기능이지만, 꼼꼼히 나누지 않아도 선화 전체를 한 색으로 칠하는 밑칠 레이어로만 써도 편리합니다. 다만 자동 채우기용 선화로 둘러싸이지 않은 범위는 칠해지지 않습니다. 선이 닫힌 범위는 한 번에 칠할 수 있어 버킷 채우기를 여러 번 탭하는 수고를 줄일 수 있습니다. 그 위에 수동으로 색을 겹치면 파트 나누는 수고 없이 혜택만 얻을 수 있습니다.';

  @override
  String get tipsAutofillManualPartColorTitle =>
      '임시 색은 직접 나누고 실제 선화는 일반 레이어 한 장에 유지하기';

  @override
  String get tipsAutofillManualPartColorDesc =>
      '먼저 눈에 잘 띄는 임시 색으로 부위를 나눈 뒤 실제 색으로 바꾸려면 이 방법을 사용하세요. 실제 선화는 일반 레이어 한 장에 모두 그리고 채색 레이어 위에 배치합니다.\n부위마다 “자동 채색용 선화 레이어”를 추가하고, 점 세 개 메뉴의 “파츠 설정”에서 해당 부위를 연결하세요. 이 방법에서는 이 레이어가 설정 연결용 보조 레이어이므로 비워 두면 됩니다. 실제 선화는 그리지 마세요. 같은 메뉴에서 “자동 채색 실행”을 한 번 실행해 연결된 “자동 채색 레이어”를 만듭니다.\n각 “자동 채색 레이어”에는 부위별로 눈에 잘 띄는 임시 색을 면으로 직접 칠합니다. 나중에 색을 바꿀 영역을 채우고, 윤곽선만 그리지 마세요.\n형태를 다듬은 뒤 해당 “자동 채색용 선화 레이어” 메뉴에서 “자동 채색 실행”을 열고 “형태를 유지하고 색만 업데이트”를 선택하세요. 직접 칠한 형태는 유지하면서 “자동 채색 설정”의 실제 색을 적용할 수 있습니다. 선화에서 부위를 자동으로 판별해 한 번에 채색하려면 다른 방법을 사용하세요. 이때는 실제 선화를 “자동 채색용 선화 레이어”에 그립니다.';

  @override
  String get tipsBrushFavoriteTitle => '브러시는 즐겨찾기로 등록해두면 헤매지 않고 고를 수 있습니다';

  @override
  String get tipsBrushFavoriteDesc =>
      '자주 쓰는 브러시는 목록의 별 아이콘을 탭해 즐겨찾기로 등록해두세요. 목록 상단의 별 아이콘으로 즐겨찾기만 좁혀볼 수 있어 찾는 수고가 줄어듭니다. 실수로 지우지 않도록 즐겨찾기 중인 브러시는 삭제할 수 없게 되어 있습니다.';

  @override
  String get tipsPressureCurveTitle => '필압 곡선을 내 취향에 맞게 조정하기';

  @override
  String get tipsPressureCurveDesc =>
      '설정 화면의 필압 곡선은 제어점을 자유롭게 찍을 수 있습니다. 강약이 맞지 않는다고 느껴진다면 자신의 필압 습관에 맞춰 조정해 보세요.';

  @override
  String get tipsExportFormatTitle => '용도에 맞춰 내보내기 형식을 고르기';

  @override
  String get tipsExportFormatDesc =>
      'SNS에 가볍게 올리고 싶을 때는 GIF 내보내기, 다른 영상에 겹치거나 배경을 투명하게 하고 싶을 때는 투명 WebM, 일반 동영상으로 쓰고 싶을 때는 MP4 내보내기가 알맞습니다. 용도별로 나눠 쓰면 파일 크기와 화질의 균형을 맞추기 쉬워집니다.';

  @override
  String get tipsGestureShortcutTitle => '제스처로 자주 쓰는 동작을 한 번에';

  @override
  String get tipsGestureShortcutDesc =>
      '설정 화면의 “제스처”에서 두 손가락 탭·세 손가락 탭·길게 누르기 등에 실행 취소/다시 실행이나 스포이트를 할당할 수 있습니다. 도구를 바꾸지 않아도 되므로 작화의 리듬이 끊기지 않습니다.';

  @override
  String get tipsAudioRepeatTitle => '효과음은 클립 복제 × 페이드로 리듬감 있게';

  @override
  String get tipsAudioRepeatDesc =>
      '같은 효과음을 반복해서 쓰고 싶을 때는 클립을 복제해 타이밍을 조금씩 어긋나게 배치하고, 각각에 페이드인·아웃을 설정하면 리듬감 있는 자연스러운 효과음 연타를 만들 수 있습니다.';

  @override
  String get tipsVerticalRubyTitle => '세로쓰기 × 루비로 타이틀 로고풍 연출';

  @override
  String get tipsVerticalRubyDesc =>
      '텍스트 도구의 세로쓰기에 루비를 조합하면 일본풍 타이틀 로고나 개성 있는 제목 연출을 만들 수 있습니다. 영자와 기호는 자동으로 90° 회전하고, 반각 숫자가 2자리 연속되면 세로 중 가로로 한 글자 높이에 가로로 나란히 들어갑니다.';

  @override
  String get tipsBrushTrySaveTreeTitle => '새 브러시 설정은 브러시를 복제해 시험하기';

  @override
  String get tipsBrushTrySaveTreeDesc =>
      '브러시 설정은 프로젝트가 아니라 앱 전체에서 공유됩니다. 세이브 트리로 돌아가도 브러시 굵기나 안정화 등의 설정은 돌아오지 않습니다. 크게 바꾸어 시험하고 싶다면 브러시 목록에서 원래 브러시를 복제한 뒤 변경하세요. 마음에 들지 않으면 복제를 삭제하기만 하면 원래 브러시를 그대로 쓸 수 있습니다. 그린 그림 자체를 시험할 때는 세이브 트리에 저장해 두면 원래 상태로 돌아갈 수 있습니다.';

  @override
  String get tipsEyedropperGestureTitle => '두 손가락 탭에 스포이트를 할당해 배색을 무너뜨리지 않기';

  @override
  String get tipsEyedropperGestureDesc =>
      '제스처 설정에서 두 손가락 탭에 스포이트를 할당해두면 도구를 바꾸지 않고도 근처 색을 바로 뽑을 수 있습니다. 캐릭터의 배색을 유지한 채 채색을 이어가고 싶을 때 편리합니다.';

  @override
  String get tipsRulerOnionTitle => '투시 자 × 어니언 스킨으로 배경을 재사용하기';

  @override
  String get tipsRulerOnionDesc =>
      '투시 자로 배경의 깊이를 정해두고, 어니언 스킨으로 앞뒤 프레임을 비쳐 보면서 캐릭터만 움직이면 배경을 매 프레임 다시 그리지 않아도 됩니다.';

  @override
  String get tipsGradientTraceTitle => '그라데이션 자동 채색 × 색 트레이싱으로 자연스럽게';

  @override
  String get tipsGradientTraceDesc =>
      '자동 채색 설정에서 그라데이션을 사용할 때, 선화 색상 설정을 색 트레이스(선화 어우러짐)로 해두면 그라데이션의 미묘한 색 변화에 맞춰 선화 색도 자연스럽게 어우러져 경계가 도드라지지 않습니다.';

  @override
  String get tipsGradientOutlineHairTitle => '그라데이션 × 지정 색상 테두리로 앞머리에 투명감 주기';

  @override
  String get tipsGradientOutlineHairDesc =>
      '자동 채색 설정에서 앞머리 부위를 만들고, 채우기 색을 그라데이션으로 설정한 뒤 머리색과 투명색 2가지를 선택합니다. 각도를 90도로 바꾸고 흐림 강도와 색 전환 위치를 취향대로 조정한 다음, “지정 색상으로 테두리”를 체크하고 테두리 색을 “최근 사용한 색”에서 방금 사용한 앞머리 색과 같은 색으로 선택합니다. 앞머리 밑칠 부위뿐 아니라 그림자색 부위에도 같은 방법을 반복하면, 머리끝이 비쳐 보이는 듯한 투명감 있는 머리카락을 표현할 수 있습니다.';

  @override
  String get tipsRainNoiseTitle => '비 × 움직이는 노이즈로 촉촉한 공기감';

  @override
  String get tipsRainNoiseDesc =>
      '비 필터에 약한 움직이는 노이즈 필터를 겹치면 빗방울뿐 아니라 공기 중의 입자감도 더해져 촉촉한 비 오는 날다운 질감을 연출할 수 있습니다.';

  @override
  String get tipsPartKeyframeGroupTitle => '파츠 키프레임 × 그룹화로 캐릭터를 통통 튀게';

  @override
  String get tipsPartKeyframeGroupDesc =>
      '자동 채색의 각 파츠에 레이어 키프레임을 붙여 움직이고, 관련 파츠를 그룹화해 함께 튀어오르게 하면, 다시 그리지 않고도 음악에 맞춰 흔들리는 미니 애니메이션을 만들 수 있습니다.';

  @override
  String get tipsLowSpecSettingsTitle => '저사양 기기는 성능 설정과 실행 취소 횟수를 재점검하기';

  @override
  String get tipsLowSpecSettingsDesc =>
      '동작이 무겁다고 느껴지면 성능 설정을 “저품질” 프리셋으로 바꾸고 실행 취소 횟수도 줄여보세요. 메모리 사용량이 줄어 동작이 가벼워질 수 있습니다.';

  @override
  String get tipsSeriesPresetFolderTitle => '시리즈물은 자동 채색 설정 필터링 × 폴더 정리로 관리하기';

  @override
  String get tipsSeriesPresetFolderDesc =>
      '같은 작품의 여러 화를 만들 때는 폴더로 화별로 프로젝트를 묶고, 각 프로젝트에서 사용하는 자동 채색 설정을 필터링해두면 캐릭터별 배색을 혼동하지 않고 효율적으로 작업할 수 있습니다.';

  @override
  String get tipsPixelToneRetroTitle => '스탬프 픽셀 모드 × 스크린톤 채색으로 레트로 통일감';

  @override
  String get tipsPixelToneRetroDesc =>
      '픽셀 모드 스탬프와 픽셀 모드 전용 체크무늬·격자무늬 스크린톤을 조합하면 화면 전체를 픽셀 아트풍 질감으로 통일할 수 있습니다. 레트로 게임풍 연출에 어울립니다.';

  @override
  String get tipsMagicWandLassoTitle => '매직완드 선택 × 올가미 채색으로 채색 분리 효율화';

  @override
  String get tipsMagicWandLassoDesc =>
      '선택 도구의 자동 선택(매직 완드)으로 대략적인 범위를 한 번에 선택한 뒤, 삐져나온 부분이나 부족한 부분은 선택 레이어를 펜·지우개·버킷으로 그려 넣거나 지워 조정하세요. 올가미 선택을 그대로 쓰면 이전 선택 범위와 교체됩니다.';

  @override
  String get tipsCommonLayerFolderTitle => '공통 레이어 × 폴더로 회차를 넘나들며 재사용하기';

  @override
  String get tipsCommonLayerFolderDesc =>
      '시리즈물에서 매화 쓰는 로고나 크레딧 표기는 레이어를 「공통 레이어」로 변환해 쓸 수 있습니다. 공통 레이어는 같은 프로젝트 안에서 여러 프레임에 표시되는 것으로, 다른 화수 프로젝트로 그대로 복사되는 것이 아닙니다. 새 화수에서도 쓰고 싶다면 프로젝트를 복제하거나 공유 파일로 전달하세요. 공통 레이어의 표시 범위를 설정해 두면 필요한 프레임에만 표시할 수 있습니다. 레이어 패널에서는 공통 레이어로 일반 레이어와 구별해 관리할 수 있습니다.';

  @override
  String get tipsSelectionLayerTitle => '선택 레이어에서 선택 영역 자체를 다시 그리기';

  @override
  String get tipsSelectionLayerDesc =>
      '레이어 패널 맨 위에 고정된 특별한 행으로, 선택 영역 자체를 그리는 레이어입니다. 선택 도구로 만든 영역을 펜·지우개·버킷으로 그리거나 지워서 다듬을 수 있습니다. 행 오른쪽의 버튼에서 “선택 영역 초기화”와 “선택 영역 반전”을 할 수 있습니다. 선택 영역 자체의 모양을 바꾸는 그리기 필터(가우시안 흐림·렌즈 흐림·어안 렌즈·안경 렌즈 왜곡·픽셀 아트·모자이크)만 적용할 수 있습니다. 추가 메뉴에서 추가할 수 없으며, 하나만 존재합니다. 다른 레이어의 ︙ 메뉴에 있는 “선택 영역으로 만들기”를 사용하면 해당 레이어에 그려진 부분에서 선택 영역을 만들 수 있습니다.';

  @override
  String get tipsStrokeDecayFadeTitle => '스트로크 감쇠 × 페이드로 붓 표현';

  @override
  String get tipsStrokeDecayFadeDesc =>
      '브러시 설정에서 페이드로는 시작점과 끝점의 불투명도와 거리를, 들어가기·빠지기로는 굵기와 거리를 각각 따로 조절할 수 있습니다. 스트로크 감쇠도 함께 사용하면 시작만 투명하게 하거나 빠지기만 가늘고 길게 빼거나 양 끝을 비대칭으로 설정해 붓이나 잉크 브러시 같은 강약을 만들 수 있습니다.';

  @override
  String get tipsColorMixingFadeTitle => '혼색 × 페이드로 물감 같은 섞임';

  @override
  String get tipsColorMixingFadeDesc =>
      '혼색을 켠 브러시에 페이드도 조합하면 같은 레이어의 아래 색과 섞이면서 선의 시작점과 끝점이 비쳐 가는, 실제 물감에 가까운 칠감이 됩니다.';

  @override
  String get tipsOutlineAnimeStyleTitle => '테두리 × 애니메 스타일로 셀 애니메이션풍 마무리';

  @override
  String get tipsOutlineAnimeStyleDesc =>
      '먼저 애니메이션풍 필터로 색 수를 줄인 뒤, 그리기 필터의 테두리로 윤곽선을 새 레이어에 그려내면 셀 애니메이션처럼 또렷한 마무리가 됩니다. 테두리 뒤에 애니메이션풍을 걸 경우에는 테두리 레이어가 아니라 그림 레이어에 거세요.';

  @override
  String get tipsLevelsToneCurveTitle => '레벨 보정 × 톤 커브로 그래픽풍으로';

  @override
  String get tipsLevelsToneCurveDesc =>
      '레벨 보정으로 명암 차를 강하게 조정한 뒤 톤 커브로 계조를 다듬으면, 사진적인 계조에서 벗어난 포스터 같은 그래픽풍 연출을 할 수 있습니다.';

  @override
  String get tipsMosaicChromaticTitle => '모자이크 × 색수차로 브라운관풍의 거친 질감';

  @override
  String get tipsMosaicChromaticDesc =>
      '모자이크로 해상도를 낮춘 뒤 색수차를 겹치면, 오래된 브라운관 TV로 보는 듯한 거친 질감을 연출할 수 있습니다. 브라운관 필터 단독과는 또 다른 질감을 만들 수 있습니다.';

  @override
  String get tipsEndCardWatermarkTitle => '워터마크는 나의 서명, 엔드마크는 별개';

  @override
  String get tipsEndCardWatermarkDesc =>
      '동영상에 자신의 서명이나 마크를 넣고 싶을 때는 워터마크 기능을 사용하세요. 엔드마크는 MP4, WebM, AVI 파일 끝에 붙는 NIARIM 로고입니다. 프리미엄 또는 엔드마크 편집 혜택을 이용하면 작품별로 표시하거나 숨길 수 있습니다. GIF에는 붙지 않고, 대신 모서리에 NIARIM 아이콘과 앱 이름이 작게 들어갑니다. 엔드마크를 사용하지 않고 나만의 마무리를 만들고 싶다면, 이미지 레이어 추가와 페이드 인/아웃을 조합해 비슷한 연출을 직접 만들 수 있습니다.';

  @override
  String get tipsVerticalPixelFontTitle => '실사 영상 × 손그림으로 “실사 × 애니메이션” 만들기';

  @override
  String get tipsVerticalPixelFontDesc =>
      '일러스트 앱과 영상 편집 앱을 겸하고 있어 이러한 방법으로도 즐길 수 있습니다. 실사 동영상 클립을 타임라인에 배치하고, 그 위 레이어에 어니언 스킨을 사용하면서 손으로 효과선이나 캐릭터를 그려 넣으면, 실사에 손그림 애니메이션이 겹쳐진 “실사×애니메이션” 믹스 미디어 영상을 만들 수 있습니다.';

  @override
  String get tipsTimelineMarkerTitle => '소리와 입모양 타이밍 맞추기는 타임스탬프로';

  @override
  String get tipsTimelineMarkerDesc =>
      '타임스탬프는 프레임에 메모를 남깁니다. 이름이나 프레임 위의 삼각형을 탭하면 해당 프레임으로 이동합니다. 길게 누르거나 마우스로 오른쪽 클릭하면 편집·삭제 메뉴가 열립니다.';

  @override
  String get tipsCommunityYoutubeTitle => '작품 광장 게시는 YouTube를 통해 이루어집니다';

  @override
  String get tipsCommunityYoutubeDesc =>
      '작품 광장에 게시하면 YouTube를 통해 작품이 공개됩니다. NIARIM은 동영상 파일 본체를 개발자의 서버로 전송·수집·저장하는 기능을 가지고 있지 않습니다. YouTube 측 공개 설정을 “일부 공개”로 설정하면, YouTube 검색 결과나 채널의 동영상 목록에는 표시되지 않고 작품 광장에서 볼 수 있는 상태로 만들 수 있습니다. 단, 일부 공개 동영상도 링크를 아는 사람이라면 누구나 볼 수 있습니다.';

  @override
  String get tipsToolbarCustomizeTitle => '도구 모음 재배열·숨기기로 손가락 이동 거리 줄이기';

  @override
  String get tipsToolbarCustomizeDesc =>
      '설정 화면의 도구 모음 편집에서 사용하지 않는 도구를 숨기고, 자주 쓰는 도구를 손가락이 닿기 쉬운 위치로 재배열할 수 있습니다. 표시 항목을 줄여 깔끔하게 하는 것만으로 도구를 찾는 시간과 손가락 이동 거리가 줄어 작화 리듬이 좋아집니다.';

  @override
  String get tipsAutofillBlendModeTitle => '자동 채색 파츠의 블렌드 모드로 음영 질감 바꾸기';

  @override
  String get tipsAutofillBlendModeDesc =>
      '자동 채색 설정의 각 부위에는 블렌드 모드를 설정할 수 있습니다. 음영 부위를 “곱하기” 대신 “오버레이”나 “소프트 라이트”로 하면 빛이 비치는 듯한 부드러운 음영이 됩니다. 같은 색이라도 질감을 바꿀 수 있는 숨겨진 자유도입니다.';

  @override
  String get tipsStampBlendModeTitle => '스탬프 × 블렌드 모드로 빛나는 이펙트';

  @override
  String get tipsStampBlendModeDesc =>
      '배치한 스탬프 레이어의 블렌드 모드를 “스크린”이나 “더하기(발광)”으로 하면, 빛 효과선이나 반짝이는 이펙트가 배경에 자연스럽게 어우러져 돋보입니다.';

  @override
  String get tipsQuickToolPenSubTitle => '빠른 도구 × 펜 서브 도구로 멈추지 않는 작업 흐름';

  @override
  String get tipsQuickToolPenSubDesc =>
      '자주 쓰는 도구를 빠른 도구에 등록해두고, 펜을 길게 눌러 스크린톤 붙이기·스탬프로 전환할 수 있는 펜 서브 도구도 활용하면, 화면을 오가는 횟수를 줄여 작업 리듬을 유지할 수 있습니다.';

  @override
  String get tipsAutofillToneReuseTitle => '자동 채색의 스크린톤 설정으로 선화만 다시 그려도 채색을 재현';

  @override
  String get tipsAutofillToneReuseDesc =>
      '자동 채색 설정의 각 부위를 “스크린톤 사용”으로 설정해두면, 선화를 다시 그릴 때마다 스크린톤이 포함된 채색을 자동으로 재현할 수 있습니다. 프레임마다 스크린톤을 다시 붙이는 수고를 줄일 수 있습니다.';

  @override
  String get tipsAutofillMisfillTitle => '자동 채색의 원리를 알면 칠하기 실수를 줄일 수 있습니다';

  @override
  String get tipsAutofillMisfillDesc =>
      '자동 채색은 생성형 AI를 쓴 기능이 아니라, 레이어별 페인트통 칠하기를 응용한 것입니다. 그래서 긴 머리카락처럼 같은 부위 안에 선으로 둘러싸인 틈이 생기면 그곳까지 함께 칠해집니다. 대책으로는 우선 부위마다 채도가 높은 눈에 띄는 색을 지정해 한 번 칠해 보는 것을 권합니다. 잘못 칠해진 곳이 한눈에 보여 자동 채색 레이어를 손으로 고치기 쉽고, 고친 뒤에 원래 색으로 다시 설정해 덮어쓰는 형태로 자동 채색을 재실행하면 칠하기 실수를 크게 줄일 수 있습니다.';

  @override
  String get tipsHomeWidgetTitle => '홈 화면 위젯으로 작품을 항상 볼 수 있습니다';

  @override
  String get tipsHomeWidgetDesc =>
      '설정 → 홈 화면 위젯에서 작품을 선택하면, 고른 한 컷이 휴대폰 홈 화면에 정지 이미지로 표시됩니다. “작품 선택” 화면은 프로젝트 목록 탭과 동일한 정렬·검색·즐겨찾기 필터를 사용할 수 있고, 프레임 선택 화면에서는 타임라인과 같은 재생·이동 컨트롤로 마음에 드는 한 컷을 찾을 수 있습니다. “작품 만들기”·“작품 광장” 위젯도 함께 두면 홈 화면에서 바로 제작이나 게시된 작품 감상으로 이동할 수 있습니다. 홈 화면 위젯은 Android판 기능으로 Windows판에는 없습니다.';

  @override
  String get tipsAutofillTransparentFixTitle =>
      '자동 채색이 삐져나온 곳은 투명색 페인트통으로 지웁니다';

  @override
  String get tipsAutofillTransparentFixDesc =>
      '자동 채색이 칠하지 말아야 할 곳까지 칠했을 때는, 지우개로 문지르기보다 그리기 색을 투명색으로 지정한 뒤 그 범위를 페인트통으로 칠하는 편이 간단합니다. 페인트통은 선으로 둘러싸인 영역을 한 번에 처리하므로, 한 번의 탭으로 삐져나온 부분만 깔끔하게 지울 수 있습니다.';

  @override
  String get tipsRadialVignetteTitle => '집중선자 × 비네트로 집중선 연출';

  @override
  String get tipsRadialVignetteDesc =>
      '집중선자로 집중선을 한 번에 그리고, 그리기 필터의 비네트를 겹치면 만화의 클라이맥스 같은 박력 있는 연출이 됩니다.';

  @override
  String get tipsClippingGradientTitle => '클리핑 × 그라데이션으로 음영을 다시 그릴 수 있게';

  @override
  String get tipsClippingGradientDesc =>
      '그라데이션 레이어를 캐릭터 레이어에 클리핑해두면, 브러시로 음영 형태를 그려 넣지 않아도 그라데이션의 범위·각도 변경만으로 음영을 다시 조정할 수 있습니다.';

  @override
  String get tipsToneCurveSepiaTitle => '톤 커브×색조 조정으로 레트로 사진풍';

  @override
  String get tipsToneCurveSepiaDesc =>
      '연출 필터에 세피아 단독 항목은 없습니다. 연출 필터의 톤 커브로 명암 대비를 다듬고 R 곡선을 조금 올리고 B 곡선을 조금 내리면 갈색 쪽으로 기울어집니다. 여기에 색조 조정으로 채도를 낮추면 빛바랜 옛 사진 같은 질감을 연출할 수 있습니다.';

  @override
  String get tipsCameraLensBlurTitle => '카메라 키프레임 × 렌즈 흐림으로 줌 블러 연출';

  @override
  String get tipsCameraLensBlurDesc =>
      '카메라 키프레임이 줌인하는 순간에 맞춰 렌즈 흐림 연출 필터를 일시적으로 강하게 설정하면, 실사 줌 블러 같은 박력을 연출할 수 있습니다.';

  @override
  String get tipsBlurVignetteBgTitle => '가우시안 흐림 × 비네트로 부드러운 배경 보케';

  @override
  String get tipsBlurVignetteBgDesc =>
      '배경 레이어에만 가우시안 흐림과 비네트 그리기 필터를 겹쳐 걸면, 주인공 캐릭터가 자연스럽게 돋보이는 심도감 있는 카메라풍 마무리가 됩니다.';

  @override
  String get tipsSepiaVignetteTitle => '세피아풍 색조×주변 감광으로 앤티크 사진풍 동영상에';

  @override
  String get tipsSepiaVignetteDesc =>
      '연출 필터에 세피아 단독 항목은 없습니다. 톤 커브의 R을 조금 올리고 B를 조금 내리고 색조 조정으로 채도를 낮춰 세피아풍 색조로 만든 뒤 주변 감광을 겹치면, 네 모서리가 어둡고 빛바랜 앤티크 사진 같은 분위기의 동영상으로 만들 수 있습니다.';

  @override
  String get tipsVideoTrimReuseTitle => '동영상 클립의 사용 범위를 바꿔 같은 소재를 재사용하기';

  @override
  String get tipsVideoTrimReuseDesc =>
      '같은 동영상 소재라도 클립마다 사용 시작·종료 프레임을 바꿔 배치하면 다른 컷으로 재사용할 수 있습니다. 소재를 늘리지 않고도 변화를 줄 수 있습니다.';

  @override
  String get tipsSaveSlotAutoSaveTitle => '세이브 슬롯 × 자동 저장을 나눠서 쓰기';

  @override
  String get tipsSaveSlotAutoSaveDesc =>
      '중요한 시점의 데이터는 직접 세이브 슬롯에 저장해 두세요.\n자동 저장은 최근 편집 내용을 최대 3개까지 자동으로 기록합니다.\n저장 목록에서 불러올 데이터를 고르고, 미리보기를 확인한 뒤 복구합니다.\n불러오면 그 저장 시점의 캔버스와 타임라인으로 돌아갑니다.';

  @override
  String get tipsQuickToolSwipeTitle => '빠른 도구는 위로 스와이프해서 재배열할 수 있습니다';

  @override
  String get tipsQuickToolSwipeDesc =>
      '빠른 도구의 등록 내용을 바꾸고 싶을 때는 길게 누르기뿐 아니라 위로 스와이프해도 관리 팝업을 열 수 있습니다. 한 손으로 조작할 때 빠르게 재배열하고 싶을 때 편리합니다.';

  @override
  String get tipsDrawingAreaCameraTitle => '그리기 영역을 넓게 × 카메라 키프레임으로 안전하게 팬·줌';

  @override
  String get tipsDrawingAreaCameraDesc =>
      '그리기 영역을 내보내기 범위보다 넓게 설정해두면, 카메라 키프레임으로 팬·줌을 해도 화면 끝이 잘릴 걱정이 없습니다. 움직임이 큰 연출을 넣기 전에 확인해두면 안심입니다.';

  @override
  String get tipsWebmCommonLayerTitle => '투명 WebM × 배경을 공통 레이어로 분리 관리';

  @override
  String get tipsWebmCommonLayerDesc =>
      '투명 WebM으로 내보낸 캐릭터를 다른 동영상 편집 소프트웨어에서 배경과 합성할 경우, 배경을 공통 레이어로 따로 관리해 두면 편리합니다. 다만 표시 중인 공통 레이어는 내보내기에도 들어가므로, 투명 WebM을 내보내기 전에 배경 공통 레이어를 숨기거나 표시 범위를 내보낼 범위 밖에 두세요.';

  @override
  String get tipsLeftHandedWorkspaceTitle => '왼손잡이 모드 × 작업 공간 설정으로 작업하기 편하게';

  @override
  String get tipsLeftHandedWorkspaceDesc =>
      '왼손잡이라면 작업 공간 설정의 왼손잡이 모드를 켜면 도킹 패널이 좌우 반전되어, 주로 쓰는 손 쪽 화면이 패널에 가려지기 어려워집니다.';

  @override
  String get tipsTransferDeviceTitle => '데이터 이전 파일로 다른 기기에 환경 옮기기';

  @override
  String get tipsTransferDeviceDesc =>
      '기기를 바꿔도 같은 환경에서 계속 그리고 싶을 때는 데이터 이전(.niatra) 기능을 사용하면 설정·브러시·스크린톤·스탬프·팔레트 등의 환경을 한꺼번에 옮길 수 있습니다. 작업 중인 프로젝트 자체를 전달하고 싶을 때는 “공유(.niashare)”를 사용하세요.';

  @override
  String get fontSettingsTabDownloaded => '다운로드됨';

  @override
  String get fontSettingsTabSearch => '찾아서 다운로드';

  @override
  String get fontSettingsTabImport => '불러오기';

  @override
  String get fontDownloadedSearchHint => '폰트 이름으로 검색...';

  @override
  String get fontPixelModeTooltip => '픽셀 모드(도트 폰트용. 안티에일리어싱 없이 선명하게 표시)';

  @override
  String get fontEmptyTitle => '폰트가 없습니다';

  @override
  String get fontEmptyHint => '“찾아서 다운로드” 또는 “불러오기” 탭에서 추가할 수 있습니다';

  @override
  String fontDeleteUsageCounts(int projects, int watermarks) {
    return '사용 중인 프로젝트(휴지통 포함): $projects개. 워터마크 설정: $watermarks개.';
  }

  @override
  String get fontDeleteSavedUsageWarning =>
      '삭제하면 이전 저장본을 포함하여 이 글꼴을 사용하는 텍스트가 다른 글꼴로 표시될 수 있습니다.';

  @override
  String get fontRenameDialogTitle => '폰트 이름 변경';

  @override
  String get fontImportTitle => '기기에 저장된 폰트 불러오기';

  @override
  String get fontImportFormats => '지원 형식: TTF / OTF';

  @override
  String get fontSelectFileButton => '파일 선택';

  @override
  String get fontUnsupportedSnackbar => '이 폰트는 불러올 수 없습니다.';

  @override
  String fontAddedSnackbar(String name) {
    return '“$name”을(를) 추가했습니다(다운로드됨 탭에 표시됩니다)';
  }

  @override
  String get fontCorruptedSnackbar => '폰트가 손상되었습니다.';

  @override
  String get licenseScreenTitle => '이용약관·라이선스';

  @override
  String get licenseSectionTerms => '이용약관';

  @override
  String get licenseCreditBody => '기본 본문 글꼴';

  @override
  String get licenseCreditHeading => '제목 및 버튼 글꼴';

  @override
  String get licenseCreditNumbers => 'Android의 숫자 표시';

  @override
  String get licenseCreditCjkBody =>
      '중국어 간체 및 번체 본문과 한글 표시에 사용하는 글꼴의 일부를 포함합니다.';

  @override
  String get licenseCreditCjkHeading => '한국어 및 중국어 제목에 필요한 글자를 보완합니다.';

  @override
  String get licenseCreditFallback => 'Kuramubon에 없는 글자를 표시합니다.';

  @override
  String get licenseCreditTextTool => '텍스트 도구에 포함된 글꼴';

  @override
  String licenseCreditCatalog(String path) {
    return '$path에서 텍스트 도구용 글꼴을 추가로 다운로드할 수 있습니다.';
  }

  @override
  String get licenseCreditCatalogAuthor =>
      '각 글꼴의 제작자는 Google Fonts의 해당 글꼴 페이지에서 확인할 수 있습니다.';

  @override
  String get licenseCreditCatalogLicense => '각 글꼴의 라이선스는 글꼴 목록에서 확인할 수 있습니다.';

  @override
  String get licenseCreditIcons => '지우개, 채우기 및 도형 도구 아이콘';

  @override
  String get licenseCreditIconLicense =>
      '아이콘에는 CC BY 4.0, 글꼴에는 SIL Open Font License 1.1, 패키지에는 MIT License가 적용됩니다.';

  @override
  String get licenseSectionFonts => '사용 폰트에 대하여';

  @override
  String get licenseSectionOss => '오픈소스 소프트웨어 라이선스';

  @override
  String get licenseOssListTitle => '사용 라이브러리 라이선스 목록';

  @override
  String get licenseOssListSubtitle => '본 앱이 사용하는 OSS 패키지의 라이선스를 표시합니다';

  @override
  String get licenseFfmpegNote =>
      'WebM·AVI 내보내기와 MP4에 넣을 소리를 섞는 처리에는 FFmpeg(LGPL 3.0, ffmpeg_kit_flutter_new_video 경유)를 사용하고 있습니다. 수정판 소스 코드 입수처: https://github.com/sk3llo/ffmpeg_kit_flutter\nMP4의 영상과 소리(AAC)는 기기 내장 인코더로 만들며, FFmpeg로 만들지 않습니다.';

  @override
  String licenseFontCreditMeta(String author, String license) {
    return '작성자: $author   라이선스: $license';
  }

  @override
  String get toolbarPenTooltip => '펜(길게 눌러 서브 도구)';

  @override
  String get toolbarPenFirstUseTip => '펜을 길게 누르면 브러시·스크린톤·스탬프를 전환할 수 있습니다.';

  @override
  String get toolbarBucketTooltip => '페인트통(길게 눌러 단색/스크린톤 전환)';

  @override
  String get toolbarBucketFirstUseTip =>
      '페인트통을 길게 누르면 단색 채우기와 스크린톤 채우기를 전환할 수 있습니다.';

  @override
  String get toolbarSelectTooltip => '선택(길게 눌러 종류 변경)';

  @override
  String get toolbarShapeTooltip => '도형(탭하여 종류 선택)';

  @override
  String get toolbarTextFirstUseTip =>
      '문자를 자유롭게 배치할 수 있습니다. 글꼴·색·테두리도 변경할 수 있습니다.';

  @override
  String get toolbarQuickToolFirstUseTip =>
      '탭하면 등록한 도구를 순서대로 전환할 수 있습니다. 길게 누르거나 위로 스와이프하면 등록 내용을 편집할 수 있습니다.';

  @override
  String get firstUseTipOperationGuideTitle => '기본 조작';

  @override
  String get firstUseTipOperationGuideBody =>
      '도구 모음의 아이콘을 한 번 탭하면 해당 도구로 전환됩니다. 같은 아이콘을 길게 누르거나 위로 쓸어올리면 그 도구의 세부 설정(브러시 종류, 채우기 방식, 선택 방식 등)이 열립니다. 아이콘을 두 번 탭하면 그 도구의 간단한 설명이 표시됩니다. 여기서 닫은 뒤에도 도움말에서 다시 읽을 수 있습니다.';

  @override
  String get focusModeMenuPullDownFirstUseTip =>
      '창이 화면 아래쪽에 있을 때는 제목을 아래로 더 당기면 창이 줄어들고, 손을 떼면 접힙니다.';

  @override
  String get helpBasicGestureTitle => '기본 조작(탭·길게 누르기·쓸어올리기)';

  @override
  String get helpBasicMouseTitle => '기본 조작(마우스·펜·키보드)';

  @override
  String get helpBasicGestureDesc =>
      '도구 모음의 아이콘은 한 번 탭하면 해당 도구로 전환됩니다. 같은 아이콘을 길게 누르거나 위로 쓸어올리면 세부 설정이 열립니다. 펜은 브러시·스크린톤·스탬프·올가미 채우기 전환, 페인트통은 단색과 스크린톤 채우기 전환, 선택 도구는 사각형·올가미·자동 선택 전환, 손가락 도구는 흐림과 모자이크 전환, 빠른 전환 도구는 등록 내용 편집이 각각 길게 누르기·위로 쓸어올리기 뒤에 있습니다. 아이콘을 두 번 탭하면 그 도구의 간단한 설명이 화면 아래에 표시됩니다.\n캔버스에서는 두 손가락으로 오므리면 확대·축소, 두 손가락으로 끌면 이동, 두 손가락 탭으로 실행 취소, 세 손가락 탭으로 다시 실행입니다. 화면 좌우 끝을 두 번 탭하면 앞뒤 프레임으로 이동합니다.\n마우스나 펜 태블릿을 연결한 경우에는 휠로 확대·축소, 가운데 버튼이나 오른쪽 버튼 드래그로 이동할 수 있고, 커서를 올리면 브러시 굵기만큼의 원이 표시됩니다. 가로로 늘어선 띠나 슬라이더 위에서는 휠로 가로 스크롤과 값 조절을 할 수 있으며, 행이나 카드를 오른쪽 클릭하면 세 점 버튼과 같은 메뉴가 열립니다. 마우스 뒤로 가기 버튼과 Esc 키(편집 화면 제외)로 이전 화면으로 돌아갈 수 있습니다.';

  @override
  String get toolbarStampColorLockedSnackbar =>
      '스탬프는 색상 정보를 유지하고 있어 색을 변경할 수 없습니다';

  @override
  String get toolbarLayerTooltip => '레이어';

  @override
  String get toolbarQuickToolTooltip => '빠른 도구(길게 누르기/위로 스와이프로 편집)';

  @override
  String get toolbarSaveTooltip => '저장(세이브 트리)';

  @override
  String get toolbarBucketFlatFill => '단색 채우기';

  @override
  String get toolbarBucketToneListLabel => '스크린톤 목록';

  @override
  String get toolbarSelectRect => '사각형 선택';

  @override
  String get toolbarSelectLasso => '올가미 선택';

  @override
  String get toolbarSelectMagicWand => '자동 선택(매직 완드)';

  @override
  String canvasSelectionShapeTooltip(String shape) {
    return '선택 종류: $shape';
  }

  @override
  String get creativePanelFavoritesOnlyTooltip => '즐겨찾기만 표시';

  @override
  String get creativePanelSearchTooltip => '이름으로 검색';

  @override
  String get creativePanelSearchModeKeyword => '키워드 검색 중 (탭하면 태그 검색)';

  @override
  String get creativePanelSearchModeTag => '태그 검색 중 (탭하면 키워드 검색)';

  @override
  String get communitySearchModeKeywordLabel => '키워드';

  @override
  String get communitySearchModeTagLabel => '태그';

  @override
  String get creativePanelTagSearchHint => '태그로 검색';

  @override
  String get creativePanelTagNoneYet => '아직 태그가 없습니다. 편집 화면에서 붙일 수 있습니다';

  @override
  String get creativePanelTagsLabel => '태그';

  @override
  String get creativePanelTagsHint => '쉼표나 공백으로 구분해 입력';

  @override
  String get assetTagRemoveAllTitle => '모든 태그를 제거할까요?';

  @override
  String assetTagRemoveAllBody(String name) {
    return '“$name”의 태그를 모두 제거합니다.';
  }

  @override
  String get assetTagRemoveAllConfirm => '모두 제거';

  @override
  String get creativePanelTagClearFilter => '태그 필터 해제';

  @override
  String get widgetSettingsTitle => '홈 화면 위젯';

  @override
  String get widgetSettingsDescription =>
      '홈 화면에 “시작 화면”, “작품 만들기”, “작품 광장” 3종류의 위젯을 놓을 수 있습니다. 어느 위젯이든 앱 테마 색, 직접 고른 색, 좋아하는 작품의 한 프레임 중에서 모양을 고를 수 있습니다. 위젯 추가는 홈 화면을 길게 눌러서 하세요.';

  @override
  String get widgetSettingsSubtitle => '표시할 작품 · 위젯 색상';

  @override
  String get widgetArtworkPickButton => '작품 선택';

  @override
  String get widgetSectionArtwork => '시작 화면 위젯';

  @override
  String get widgetSectionArtworkDesc => '누르면 NIARIM이 실행됩니다.';

  @override
  String get widgetSectionCreate => '작품 만들기 위젯';

  @override
  String get widgetSectionCreateDesc => '누르면 “새 프로젝트” 화면이 열립니다.';

  @override
  String get widgetSectionPlaza => '작품 광장 위젯';

  @override
  String get widgetSectionPlazaDesc => '누르면 \'작품 광장\'이 열립니다.';

  @override
  String get widgetArtworkNone => '작품을 선택하지 않았습니다';

  @override
  String get widgetArtworkInTrash => '선택한 작품이 휴지통에 있습니다. 복원하면 다시 표시됩니다.';

  @override
  String widgetArtworkFrameNumberLabel(int n) {
    return '$n번째 프레임';
  }

  @override
  String get widgetArtworkFramePickerHint => '표시할 프레임을 선택해 주세요.';

  @override
  String get widgetArtworkFramePickerConfirmButton => '이 프레임으로 결정';

  @override
  String get widgetArtworkNoFrames => '이 씬에는 아직 프레임이 없습니다.';

  @override
  String get widgetColorFollowTheme => '앱 테마에 맞추기';

  @override
  String get widgetColorCustom => '색 선택';

  @override
  String get widgetColorBase => '배경색';

  @override
  String get widgetColorForeground => '글자·아이콘 색';

  @override
  String get widgetNoProjects => '아직 작품이 없습니다';

  @override
  String get widgetNoProjectsHint => '작품을 만들면 여기에서 골라 위젯에 표시할 수 있습니다.';

  @override
  String get widgetArtworkShowNone => '작품 표시 안 함';

  @override
  String get assetTagLineArt => '선화';

  @override
  String get assetTagBasic => '기본';

  @override
  String get assetTagMainLine => '주선';

  @override
  String get assetTagPaint => '채색';

  @override
  String get assetTagBlur => '흐림';

  @override
  String get assetTagMixing => '혼색';

  @override
  String get assetTagAnalog => '아날로그풍';

  @override
  String get assetTagDecoration => '장식';

  @override
  String get assetTagRough => '러프';

  @override
  String get assetTagEffect => '효과';

  @override
  String get assetTagTaper => '선 끝 테이퍼';

  @override
  String get assetTagPixelArt => '픽셀 아트';

  @override
  String get assetTagHalftone => '망점';

  @override
  String get assetTagShadow => '그림자';

  @override
  String get assetTagLine => '선';

  @override
  String get assetTagGradient => '그러데이션';

  @override
  String get assetTagTexture => '질감';

  @override
  String get assetTagClothing => '의상';

  @override
  String get assetTagMesh => '그물';

  @override
  String get assetTagBackground => '배경';

  @override
  String get assetTagPattern => '무늬';

  @override
  String get assetTagShape => '도형';

  @override
  String get assetTagSymbol => '기호';

  @override
  String get assetTagManga => '만화';

  @override
  String get creativePanelFolderButton => '폴더';

  @override
  String get creativePanelCreateButton => '신규';

  @override
  String get creativePanelImportButton => '불러오기';

  @override
  String get creativePanelFolderAllChip => '전체';

  @override
  String get creativePanelEditAction => '편집';

  @override
  String get toneTitle => '스크린톤';

  @override
  String get toneEmpty => '스크린톤이 없습니다';

  @override
  String get toneSearchHint => '스크린톤 이름으로 검색';

  @override
  String get toneEditTitle => '스크린톤 편집';

  @override
  String get toneChangeTextureButton => '텍스처 이미지 변경';

  @override
  String get toneCreateDialogTitle => '직접 제작한 스크린톤';

  @override
  String toneImportFailedSnackbar(String error) {
    return '스크린톤을 불러오지 못했습니다: $error';
  }

  @override
  String toneExportFailedSnackbar(String error) {
    return '스크린톤 내보내기에 실패했습니다: $error';
  }

  @override
  String get privacyPolicyScreenTitle => '개인정보처리방침';

  @override
  String get stampTitle => '스탬프';

  @override
  String get stampSearchHint => '스탬프 이름으로 검색';

  @override
  String get stampEmpty => '스탬프가 없습니다';

  @override
  String get stampCreateDialogTitle => '직접 제작한 스탬프';

  @override
  String stampExportFailedSnackbar(String error) {
    return '스탬프 내보내기에 실패했습니다: $error';
  }

  @override
  String stampImportFailedSnackbar(String error) {
    return '스탬프를 불러오지 못했습니다: $error';
  }

  @override
  String get stampEditTitle => '스탬프 편집';

  @override
  String get stampRotationLabel => '회전';

  @override
  String get stampPixelModeLabel => '픽셀 모드';

  @override
  String get stampPixelModeHint => '픽셀 아트 스타일(모자이크+색상 수 감소)로 렌더링합니다';

  @override
  String get stampDensityLabel => '밀도';

  @override
  String get stampScatterLabel => '분산';

  @override
  String get stampChangeImageButton => '스탬프 이미지 변경';

  @override
  String get themeSettingsTitle => '테마·외관';

  @override
  String get themeColorCustomizeSection => '색상 커스터마이즈';

  @override
  String get themeColorAccent => '강조 색상';

  @override
  String get themeColorText => '본문 및 일반 글자 색';

  @override
  String get themeColorButtonText => '색이 있는 배경 위의 글자·아이콘 색';

  @override
  String get themeAdvancedColors => '색상 상세 설정';

  @override
  String get themeAdvancedColorsHint =>
      '기본 색과 같은 색은 기본 색을 바꾸면 함께 바뀝니다. 항목별로 색을 지정할 수도 있습니다.';

  @override
  String get themeColorMenuText => '메뉴·상단 바 글자 색';

  @override
  String get themeColorSelectionText => '선택 항목 글자·아이콘 색';

  @override
  String get themeColorPanelBg => '패널 배경색';

  @override
  String get themeColorMenuBg => '메뉴 배경색';

  @override
  String get themeColorSelection => '선택 색상';

  @override
  String get themeColorUpdateMark => '업데이트 표시 색상';

  @override
  String get themeColorUpdateMarkHint => '업데이트 표시와 주의가 필요한 알림에 사용합니다.';

  @override
  String get themeColorWarning => '경고 색상';

  @override
  String get themeColorWarningHint =>
      '삭제처럼 되돌릴 수 없는 작업과 저장하지 못했을 때의 알림에 사용합니다.';

  @override
  String get themeResetConfirmTitle => '테마 색상을 초기화하시겠습니까?';

  @override
  String get themeResetConfirmAction => '초기화';

  @override
  String get themeUnreadableResetButton => '기본 색으로 되돌리기';

  @override
  String get themeUnreadableResetDone => '테마를 기본 색으로 되돌렸습니다.';

  @override
  String get themePresetSection => '테마 목록';

  @override
  String get themePresetInUseLabel => '사용 중';

  @override
  String themePresetDuplicateName(String name) {
    return '$name(사본)';
  }

  @override
  String get themeDuplicateAction => '복제';

  @override
  String themeAdoptColorsSnackbar(String name) {
    return '“$name”의 배색을 현재 색으로 반영했습니다. 색을 바꿔도 원래 테마는 그대로입니다';
  }

  @override
  String themeEditPresetSnackbar(String name) {
    return '“$name”을(를) 편집 대상으로 설정했습니다. 색 커스터마이즈의 변경이 이 테마에 저장됩니다';
  }

  @override
  String get themeExportMenuItem => '내보내기 (.niatheme)';

  @override
  String themeExportFailedSnackbar(String error) {
    return '내보내기에 실패했습니다: $error';
  }

  @override
  String get themeImportSuccessSnackbar => '.niatheme 파일을 불러왔습니다';

  @override
  String get themeImportInvalidFile => '테마 파일이 아니거나 파일이 손상되었습니다.';

  @override
  String get themeImportMissingColors => '테마에 필요한 색상이나 설정이 없거나 형식이 올바르지 않습니다.';

  @override
  String get themeImportLowContrast =>
      '가져온 테마의 대비가 낮습니다. 목록에 추가했으며 현재 색상을 계속 표시합니다.';

  @override
  String get themeImportReadFailed => '테마 파일을 읽을 수 없습니다.';

  @override
  String get themeSaveAsNewButton => '현재 설정을 새 테마로 저장';

  @override
  String get themeImportButton => '.niatheme 불러오기';

  @override
  String get themePresetNameDialogTitle => '테마 이름';

  @override
  String get themeDefaultPresetName => '내 테마';

  @override
  String get onionSkinTitle => '어니언 스킨';

  @override
  String get onionSkinPrevFrame => '이전 프레임';

  @override
  String get onionSkinNextFrame => '다음 프레임';

  @override
  String get onionSkinFrameInterval => '프레임 간격';

  @override
  String get onionSkinFadeByDistance => '가까울수록 진하게 표시';

  @override
  String get onionSkinColorPickerTitle => '색상 선택';

  @override
  String get onionSkinOnFixed => 'ON(고정)';

  @override
  String get onionSkinFrameCount => '표시 매수';

  @override
  String onionSkinFrameCountFixed(int count) {
    return '$count장(고정)';
  }

  @override
  String get onionSkinColorLabel => '색상';

  @override
  String get onionSkinOpacityLabel => '불투명도';

  @override
  String get onionSkinMoreColors => '다른 색상';

  @override
  String get onionSkinFrameCountHint =>
      '표시 매수는 설정의 “성능”에서 화질을 “사용자 지정”으로 하면 바꿀 수 있습니다.';

  @override
  String get exportScreenTitle => '내보내기';

  @override
  String get exportPresetSection => '프리셋';

  @override
  String get exportPresetStandard => '표준';

  @override
  String get exportPresetHighQuality => '고화질';

  @override
  String get exportPresetCustom => '커스텀';

  @override
  String get exportAdvancedSettings => '상세 설정';

  @override
  String get exportFpsLabel => 'FPS';

  @override
  String exportFpsDiffersNote(int source, int output) {
    return '작품은 $source fps입니다. $output fps로 내보내면 길이는 그대로 두고 프레임을 반복하거나 건너뛰어 맞춥니다(미리보기는 $source fps로 재생합니다).';
  }

  @override
  String exportUseWorkFps(int fps) {
    return '작품과 같은 $fps fps로 하기';
  }

  @override
  String exportPreviewAtFps(int fps) {
    return '타임라인에서 $fps fps로 미리보기';
  }

  @override
  String get exportFormatSection => '형식';

  @override
  String get exportRangeSection => '내보낼 범위';

  @override
  String get exportRangeAllScenes => '모든 장면';

  @override
  String get exportSizeQualitySection => '크기·화질';

  @override
  String get exportQualitySmall => '파일 작게';

  @override
  String get exportQualityHigh => '더 선명하게';

  @override
  String get exportSequenceButton => '프레임을 번호 붙은 이미지(PNG)로 내보내기';

  @override
  String exportSequenceFolderName(String name) {
    return '$name(연번)';
  }

  @override
  String exportSequenceDone(int count, String folder) {
    return '번호 붙은 이미지 $count장을 내보냈습니다(작품 목록의 “$folder”).';
  }

  @override
  String get exportFormatMp4 => 'MP4';

  @override
  String get exportFormatMp4Subtitle => '완성한 영상을 게시하거나 공유할 때';

  @override
  String get exportFormatGif => 'GIF';

  @override
  String get exportFormatGifSubtitle => '소리 없는 짧은 애니메이션을 반복 재생할 때';

  @override
  String get exportFormatWebmSubtitle => '배경을 투명하게 유지해 다른 영상 위에 겹칠 때';

  @override
  String get exportFormatAvi => 'AVI';

  @override
  String get exportFormatAviSubtitle =>
      'Motion JPEG AVI를 지원하는 편집기에서 사용할 때 (불투명 배경)';

  @override
  String get exportStartButton => '내보내기 시작';

  @override
  String get timelineHideEndCard => '엔드마크 숨기기';

  @override
  String get timelineShowEndCard => '엔드마크 표시';

  @override
  String get exportCurrentConditions => '현재 조건으로 내보내기';

  @override
  String get exportRetryBenefits => '혜택 다시 확인';

  @override
  String get exportBenefitsUnavailable =>
      '혜택을 확인할 수 없습니다. 다시 확인하거나 표시된 조건으로 내보낼 수 있습니다.';

  @override
  String get exportBenefitsChecking => '혜택을 확인하는 중입니다.';

  @override
  String get exportFirst90Seconds => '처음 90초 내보내기';

  @override
  String get premiumBannerFullExportTitle => '작품 전체 내보내기';

  @override
  String get premiumBannerEndCardBody =>
      '프리미엄 또는 엔드마크 편집 혜택을 이용하면 공식 엔드마크와 GIF 모서리의 로고를 표시하거나 숨길 수 있습니다. 메이킹 동영상에도 같은 설정이 적용됩니다.';

  @override
  String get premiumBannerWatermarkBody =>
      '프리미엄 또는 워터마크 혜택을 이용하면 내 워터마크를 추가하고 편집할 수 있습니다.';

  @override
  String get premiumBannerToneCurveBody =>
      '프리미엄 또는 톤 커브 혜택을 이용하면 그리기 필터와 연출 필터의 톤 커브로 밝기와 색상을 조정할 수 있습니다.';

  @override
  String get premiumBannerLevelsBody =>
      '프리미엄 또는 레벨 보정 혜택을 이용하면 그리기 필터와 연출 필터의 레벨 보정으로 밝고 어두운 범위를 조정할 수 있습니다.';

  @override
  String get premiumBannerAutomationBody =>
      '프리미엄 또는 자동 작업 혜택을 이용하면 자동 작업을 만들고 편집하고 실행할 수 있습니다.';

  @override
  String get premiumBannerMembershipDetails => '프리미엄 회원 자세히 보기';

  @override
  String get premiumBannerBenefitDetails => '혜택 자세히 보기';

  @override
  String get premiumPackHalfPrice => '컴플리트 팩은 단품 합계의 절반';

  @override
  String get premiumPackPriceBasis => '같은 기간의 혜택을 하나씩 교환할 때의 합계와 비교한 값입니다.';

  @override
  String get exportKeepsPlaybackTime => '내보내기 FPS를 바꿔도 재생 시간은 유지됩니다.';

  @override
  String get exportLongProjectNote =>
      '90초가 넘는 작품 전체를 내보내려면 프리미엄이나 최대 길이 혜택이 필요합니다. 처음 90초를 내보낼 수도 있습니다.';

  @override
  String exportOutputWithoutEndCard(String duration) {
    return '본편 $duration(엔드마크 없음)';
  }

  @override
  String exportOutputWithEndCard(String duration) {
    return '본편 $duration + NIARIM 엔드마크(5초)';
  }

  @override
  String exportOutputWithCornerLogo(String duration) {
    return '본편 $duration(모서리에 NIARIM 로고)';
  }

  @override
  String get exportProjectNotFoundError => '프로젝트를 찾을 수 없습니다';

  @override
  String get exportFailedTitle => '내보내지 못했습니다';

  @override
  String exportFailedError(String error) {
    return '내보내기 실패: $error';
  }

  @override
  String get exportInProgressTitle => '내보내는 중';

  @override
  String get exportGifEncoding => 'GIF 변환 중…';

  @override
  String get exportStageFrames => '프레임 그리는 중…';

  @override
  String get exportStageMixingAudio => '오디오 합치는 중…';

  @override
  String get exportStageEncodingVideo => '동영상 변환 중…';

  @override
  String get exportGifSizeWarningTitle => 'GIF 용량이 커집니다';

  @override
  String exportGifSizeWarning(String size) {
    return 'GIF는 용량이 커지기 쉬워, 이 설정에서는 약 $size가 될 것으로 보입니다. 크기나 FPS를 낮추면 작아집니다.';
  }

  @override
  String get exportNoFrames => '내보낼 프레임이 없습니다. 프레임을 추가한 뒤 내보내 주세요.';

  @override
  String get exportPostToPlaza => '광장에 게시하기';

  @override
  String get projectSaveFailedNotice => '작품을 저장하지 못했습니다. 기기의 빈 공간을 확인해 주세요.';

  @override
  String get projectSaveFailedNoSpace =>
      '빈 공간이 부족해 작품을 저장하지 못했습니다. 필요 없는 파일을 삭제해 공간을 확보해 주세요.';

  @override
  String get canvasEditMenuExportSubtitle => 'MP4, GIF 등으로 내보내기';

  @override
  String get exportCancelledSnackbar => '내보내기를 취소했습니다';

  @override
  String get exportCancelHint => '최종 처리 중이므로 완료 후 취소가 반영됩니다';

  @override
  String get exportOutdatedAutofillTitle => '자동 채색이 최신 상태가 아닙니다';

  @override
  String get exportOutdatedAutofillBody =>
      '업데이트되지 않은 자동 채색 레이어가 있습니다. 이대로 내보내시겠습니까?';

  @override
  String get exportContinueButton => '계속';

  @override
  String get exportCompleteTitle => '내보내기 완료';

  @override
  String exportCompleteFramesBody(int count) {
    return '$count개 프레임의 내보내기가 완료되었습니다.';
  }

  @override
  String exportSoundsLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '음성 $count개를 내보내기에 넣지 못했습니다(소재 파일이 없거나 읽을 수 없음). 영상은 그대로 내보냈습니다.',
    );
    return '$_temp0';
  }

  @override
  String exportVideosLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '동영상 소재 $count개의 영상을 내보내기에 넣지 못했습니다(소재 파일이 없거나 읽을 수 없음). 그 부분에는 아무것도 그리지 않고 내보냈습니다.',
    );
    return '$_temp0';
  }

  @override
  String get exportSaveLocationHint =>
      '홈 화면의 작품 목록에서 프로젝트 이름으로 내보낸 파일을 찾을 수 있습니다. 사진 앱에 저장하거나 다른 앱에서 열려면 공유를 선택하세요.';

  @override
  String get exportOpenWorks => '작품 목록 열기';

  @override
  String get exportBackToProjectsButton => '프로젝트 목록으로 돌아가기';

  @override
  String get exportBackToTimelineButton => '타임라인으로 돌아가기';

  @override
  String get exportAnotherButton => '이어서 내보내기';

  @override
  String get newProjectScreenTitle => '새 프로젝트';

  @override
  String get newProjectDefaultName => '새 프로젝트';

  @override
  String get newProjectNameLabel => '프로젝트 이름';

  @override
  String get newProjectSizeLabel => '크기';

  @override
  String get newProjectPresetFullHd => 'Full HD (16:9·유튜브 등 가로 영상용)';

  @override
  String get newProjectPresetHd => 'HD (16:9·경량판)';

  @override
  String get newProjectPresetSquare => '1:1 정사각형 (트위터/인스타그램 게시물용)';

  @override
  String get newProjectPresetVertical => '9:16 세로형 (유튜브 쇼츠/릴스·스토리용)';

  @override
  String get newProjectPresetPortrait => '4:5 세로형 (인스타그램 피드 게시물용)';

  @override
  String get newProjectPresetAnalog => '4:3 (아날로그 방송 비율)';

  @override
  String get newProjectPresetQvga => 'QVGA (4:3·작은 크기)';

  @override
  String get newProjectPresetLight => '경량 (4:3·가장 작은 크기)';

  @override
  String get newProjectCustomSize => '사용자 지정';

  @override
  String get newProjectMaxEdgeHint => '긴 변은 최대 1920px까지 설정할 수 있습니다';

  @override
  String get newProjectWidthLabel => '너비(px)';

  @override
  String get newProjectHeightLabel => '높이(px)';

  @override
  String get newProjectWidthShort => '너비';

  @override
  String get newProjectHeightShort => '높이';

  @override
  String get newProjectSizePresetManageButton => '크기 설정';

  @override
  String get newProjectSaveCustomSizeButton => '이 크기 저장하기';

  @override
  String get newProjectSaveCustomSizeDialogTitle => '크기 이름을 입력하세요';

  @override
  String get newProjectSaveCustomSizeNameLabel => '크기 이름';

  @override
  String get newProjectSaveCustomSizeSavedSnackbar => '크기를 저장했습니다';

  @override
  String get canvasSizePresetManageScreenTitle => '크기 설정';

  @override
  String get canvasSizePresetEmpty => '저장된 크기가 없습니다';

  @override
  String get canvasSizePresetEmptyHint =>
      '새 프로젝트 화면에서 사용자 지정 크기를 지정하고 “이 크기 저장하기”로 추가할 수 있습니다';

  @override
  String get canvasSizePresetEditDialogTitle => '크기 편집';

  @override
  String newProjectDurationLabel(String max) {
    return '길이(최대 $max)';
  }

  @override
  String newProjectDurationLabelWithPremiumHint(String max) {
    return '길이(최대 $max, 프리미엄이나 최대 길이 혜택 이용 시 2시간)';
  }

  @override
  String newProjectDurationSeconds(int n) {
    return '$n초';
  }

  @override
  String get newProjectDurationUnit => '초';

  @override
  String newProjectDurationHms(int h, int m, int s) {
    return '$h시간 $m분 $s초';
  }

  @override
  String newProjectDurationHm(int h, int m) {
    return '$h시간 $m분';
  }

  @override
  String newProjectDurationH(int h) {
    return '$h시간';
  }

  @override
  String newProjectDurationMs(int m, int s) {
    return '$m분 $s초';
  }

  @override
  String newProjectDurationM(int m) {
    return '$m분';
  }

  @override
  String get newProjectBackgroundColorLabel => '배경색';

  @override
  String get newProjectDrawingAreaTitle => '그리기 영역 넓히기';

  @override
  String get newProjectDrawingAreaSubtitle => '내보내기 범위 밖에도 그릴 수 있는 영역을 추가합니다';

  @override
  String get newProjectScaleLabel => '배율';

  @override
  String newProjectScaleValue(String value) {
    return '$value배';
  }

  @override
  String newProjectDrawableAreaInfo(String width, String scale, String result) {
    return '그릴 수 있는 범위: $width×$scale = $result';
  }

  @override
  String newProjectTotalFrames(int count) {
    return '총 프레임 수: $count';
  }

  @override
  String newProjectExportSizeInfo(String size) {
    return '내보내기 크기: $size';
  }

  @override
  String newProjectDrawingAreaInfo(String size) {
    return '그리기 영역: $size';
  }

  @override
  String get colorPickerTitle => '색상 선택';

  @override
  String get colorPickerWheelTab => '컬러 서클';

  @override
  String get colorPickerSlidersTab => '슬라이더';

  @override
  String get colorPickerOpacityLabel => '불투명도';

  @override
  String get colorPickerHexCopiedSnackbar => 'HEX 값을 복사했습니다';

  @override
  String get colorPickerRecentColorsLabel => '최근 사용한 색상';

  @override
  String get colorPickerRecentColorsEmpty => '아직 없습니다';

  @override
  String get colorPickerPaletteLabel => '팔레트';

  @override
  String get colorPickerNewPaletteTooltip => '새 팔레트';

  @override
  String get colorPickerManagePaletteTooltip => '팔레트 관리';

  @override
  String get colorPickerPaletteEmptyHint =>
      '아직 색상이 없습니다. “＋”를 눌러 현재 색상을 추가할 수 있습니다.';

  @override
  String get colorPickerPaletteLongPressHint => '길게 눌러 삭제할 수 있습니다';

  @override
  String get colorPickerAddCurrentColorButton => '현재 색상을 팔레트에 추가';

  @override
  String get colorPickerPaletteNameLabel => '팔레트 이름';

  @override
  String get colorPickerDefaultPaletteName => '내 팔레트';

  @override
  String get colorPickerFavoriteAdd => '즐겨찾기 등록';

  @override
  String get colorPickerFavoriteRemove => '즐겨찾기 해제';

  @override
  String get penSubToolTabBrush => '브러시';

  @override
  String get penSubToolTabTone => '스크린톤';

  @override
  String get penSubToolTabStamp => '스탬프';

  @override
  String get penSubToolTabLassoFill => '올가미 채우기';

  @override
  String get penSubToolToneTooltipMessage =>
      '톤을 선택하면 페인트통이나 펜으로 스크린톤 무늬를 칠할 수 있습니다.';

  @override
  String get penSubToolStampTooltipMessage =>
      '정해진 모양의 스탬프를 배치할 수 있습니다. 길게 누르면 회전·밀도 등을 설정할 수 있습니다.';

  @override
  String penSubToolBrushSizeOpacity(int size, int opacity) {
    return '${size}px · $opacity%';
  }

  @override
  String get brushSearchHint => '브러시 이름으로 검색';

  @override
  String get brushEmpty => '브러시가 없습니다';

  @override
  String get brushCreateDialogTitle => '커스텀 브러시';

  @override
  String brushExportFailedSnackbar(String error) {
    return '브러시 내보내기에 실패했습니다: $error';
  }

  @override
  String get brushSettingsSizeLabel => '크기';

  @override
  String get brushSettingsOpacityLabel => '불투명도';

  @override
  String get brushSettingsSpacingLabel => '간격';

  @override
  String get brushSettingsBlurRadiusLabel => '흐림 반경';

  @override
  String get brushSettingsPixelModeTitle => '픽셀 모드';

  @override
  String get brushSettingsFadeModeTitle => '페이드';

  @override
  String get brushSettingsFadeOff => 'OFF';

  @override
  String get brushSettingsFadeWeak => '약';

  @override
  String get brushSettingsFadeMedium => '중';

  @override
  String get brushSettingsFadeStrong => '강';

  @override
  String get brushSettingsFadeCustom => '사용자 지정';

  @override
  String get brushSettingsFadeStartValueLabel => '시작값(%)';

  @override
  String get brushSettingsFadeEndValueLabel => '종료값(%)';

  @override
  String get brushSettingsFadeDistanceLabel => '거리(px)';

  @override
  String get brushSettingsTaperModeTitle => '들어가기·빠지기';

  @override
  String get brushSettingsTaperStartValueLabel => '들어가기 굵기(%)';

  @override
  String get brushSettingsTaperStartDistanceLabel => '들어가기 거리(px)';

  @override
  String get brushSettingsTaperEndValueLabel => '빠지기 굵기(%)';

  @override
  String get brushSettingsTaperEndDistanceLabel => '빠지기 거리(px)';

  @override
  String get brushSettingsStrokeDecayTitle => '스트로크 감쇠';

  @override
  String get brushSettingsStrokeDecaySubtitle => '계속 그릴수록 불투명도가 낮아집니다';

  @override
  String get brushSettingsMixingTitle => '혼색 모드';

  @override
  String get brushSettingsMixingOff => '디지털';

  @override
  String get brushSettingsMixingOil => '유화풍 혼색';

  @override
  String get brushSettingsMixingWatercolor => '수채화풍 혼색';

  @override
  String get brushSettingsMixingBrightnessCorrection => '밝기 보정';

  @override
  String get brushSettingsMixingAmount => '혼색 정도';

  @override
  String get brushSettingsMixingStretch => '색 늘이기';

  @override
  String get brushSettingsMixingWater => '수분량';

  @override
  String get brushSettingsMixingPigment => '물감량';

  @override
  String get brushSettingsMixingBleed => '번짐';

  @override
  String get brushSettingsMixingTexture => '얼룩';

  @override
  String get brushSettingsMixingSoftEdge => '경계 흐림';

  @override
  String get brushSettingsMixingOilHint => '아래 색과 물감처럼 섞이고, 묻어난 색을 끌어서 늘입니다.';

  @override
  String get brushSettingsMixingWatercolorHint =>
      '선택한 색으로 칠하고, 아래에 색이 있으면 투명한 물감처럼 겹쳐 섞입니다. 펜을 떼면 마르면서 붓 바깥으로 번집니다. 수분량을 늘리면 옅고 비쳐 보이며, 아래 색과 잘 어우러지고 넓게 번집니다. 줄이면 또렷하게 칠해지고 잘 섞이지 않으며 거의 번지지 않습니다. 가장자리에 색이 고이게 하려면 그리기 필터 \'수채 경계\'를 적용하세요.';

  @override
  String get projectDetailNotFoundTitle => '프로젝트';

  @override
  String get projectDetailNotFoundBody => '프로젝트를 찾을 수 없습니다';

  @override
  String get projectDetailFirstFrameTooltip => '첫 프레임';

  @override
  String get projectDetailPrevFrameTooltip => '1프레임 뒤로';

  @override
  String get projectDetailPauseTooltip => '일시정지';

  @override
  String get projectDetailPlayTooltip => '재생';

  @override
  String get projectDetailNextFrameTooltip => '1프레임 앞으로';

  @override
  String get projectDetailLastFrameTooltip => '마지막 프레임';

  @override
  String get projectDetailFullscreenTooltip => '미리보기 전체 화면으로 표시';

  @override
  String get projectDetailFullscreenCloseTooltip => '전체 화면 미리보기 닫기';

  @override
  String get projectDetailStartEditButton => '편집 시작';

  @override
  String get projectDetailTagsQuickAction => '태그';

  @override
  String get projectDetailShareQuickAction => '공유';

  @override
  String get projectDetailFavoriteRegistered => '즐겨찾기 등록됨';

  @override
  String get projectDetailFavoriteUnregistered => '즐겨찾기 미등록';

  @override
  String get projectDetailInfoSectionTitle => '프로젝트 정보';

  @override
  String get projectDetailInfoExportSize => '내보내기 크기';

  @override
  String get projectDetailInfoDrawingArea => '그리기 영역';

  @override
  String projectDetailInfoDrawingAreaValue(String size, String scale) {
    return '$size  ($scale)';
  }

  @override
  String get projectDetailInfoTotalFrames => '총 프레임 수';

  @override
  String get projectDetailInfoWorkTime => '제작 시간';

  @override
  String get projectDetailInfoLastSaved => '마지막 저장';

  @override
  String get projectDetailInfoSize => '용량';

  @override
  String get projectDetailAddTagHint => '태그 추가';

  @override
  String projectDetailNiashareFailedSnackbar(String error) {
    return '.niashare 생성에 실패했습니다: $error';
  }

  @override
  String projectNiashareSavedNotShared(String reason) {
    return '공유 파일을 생성해 “공유”의 “내가 만든 파일”에 저장했습니다. $reason';
  }

  @override
  String get projectDetailTrashMenuItem => '휴지통으로 이동';

  @override
  String get commonOff => 'OFF';

  @override
  String get perfSettingsScreenTitle => '성능 설정';

  @override
  String get perfSettingsQualitySection => '화질 설정';

  @override
  String get perfSettingsQualityLow => '낮음';

  @override
  String get perfSettingsQualityMedium => '중간';

  @override
  String get perfSettingsQualityHigh => '높음';

  @override
  String get perfSettingsQualityCustom => '사용자 지정';

  @override
  String get perfSettingsQualityDescLow =>
      '동작을 가볍게 하고 싶은 기기용(어니언 스킨 앞뒤 각 1장·슬롯 5개)';

  @override
  String get perfSettingsQualityDescMedium => '일반적인 기기용(어니언 스킨 앞뒤 각 3장·슬롯 10개)';

  @override
  String get perfSettingsQualityDescHigh =>
      '성능에 여유가 있는 기기용(어니언 스킨 앞뒤 각 5장·트리 방식)';

  @override
  String get perfSettingsQualityDescCustom => '항목별로 개별 설정';

  @override
  String get perfSettingsCapacitySection => '용량·동작 관련 설정';

  @override
  String get perfSettingsUndoLimitTitle => '실행 취소 횟수';

  @override
  String get perfSettingsUndoLimitSubtitle => '많을수록 메모리를 더 사용합니다';

  @override
  String perfSettingsUndoLimitValue(int n) {
    return '$n회';
  }

  @override
  String get perfSettingsTrashAutoDeleteTitle => '휴지통 자동 삭제';

  @override
  String get perfSettingsTrashAutoDeleteSubtitle => '휴지통에 프로젝트와 파일을 보관하는 기간';

  @override
  String perfSettingsTrashApplyConfirm(int count) {
    return '이 설정을 적용하면 보관 기간이 지난 휴지통 항목 $count개가 즉시 영구 삭제됩니다.';
  }

  @override
  String perfSettingsTrashApplied(int count) {
    return '보관 기간이 지난 휴지통 항목 $count개를 영구 삭제했습니다.';
  }

  @override
  String homeTrashDaysUntilPermanentDelete(int days) {
    return '자동 삭제까지 $days일';
  }

  @override
  String get perfSettingsTrashAutoDeleteOff => 'OFF';

  @override
  String perfSettingsTrashAutoDeleteValue(int n) {
    return '$n일';
  }

  @override
  String get perfSettingsCurrentSettingsSection => '현재 설정';

  @override
  String get perfSettingsTiltLabel => '기울기 감지';

  @override
  String get perfSettingsTiltOn => 'ON';

  @override
  String get perfSettingsTiltOff => 'OFF';

  @override
  String get perfSettingsOnionPrevLabel => '어니언 스킨(앞)';

  @override
  String get perfSettingsOnionNextLabel => '어니언 스킨(뒤)';

  @override
  String perfSettingsOnionFrameCountValue(int n) {
    return '$n장';
  }

  @override
  String get perfSettingsSaveModeLabel => '저장 방식';

  @override
  String get perfSettingsSlotCountLabel => '슬롯 수';

  @override
  String perfSettingsSlotCountValue(int n) {
    return '$n개';
  }

  @override
  String get perfSettingsResetButton => '기본값으로 되돌리기';

  @override
  String get perfSettingsCopyPresetButton => '프리셋에서 복사';

  @override
  String get perfSettingsTiltSwitchTitle => '펜 기울기를 브러시에 반영';

  @override
  String get perfSettingsShowPrevOnionTitle => '이전 프레임 표시';

  @override
  String get perfSettingsOnionCountPrevLabel => '어니언 스킨 매수(앞)';

  @override
  String get perfSettingsShowNextOnionTitle => '다음 프레임 표시';

  @override
  String get perfSettingsOnionCountNextLabel => '어니언 스킨 매수(뒤)';

  @override
  String get perfSettingsSaveModeSlot => '슬롯 방식';

  @override
  String get perfSettingsSaveModeTree => '트리 방식';

  @override
  String get perfSettingsResetDialogTitle => '사용자 지정 화질 설정을 기본값으로 되돌리시겠습니까?';

  @override
  String perfSettingsResetDialogBody(String preset) {
    return '기본값은 처음 실행 시 기기 성능에 따라 자동으로 판정된 “$preset” 설정입니다.';
  }

  @override
  String get perfSettingsResetConfirmButton => '되돌리기';

  @override
  String get perfSettingsCopyPresetDialogTitle => '복사할 프리셋 선택';

  @override
  String get perfSettingsCopyPresetDialogBody => '사용자 지정 설정으로 복사할 프리셋을 선택하세요.';

  @override
  String get perfSettingsCopyDescLow => '앞뒤 1장 표시·경량 동작';

  @override
  String get perfSettingsCopyDescMedium => '앞뒤 3장 표시·표준';

  @override
  String get perfSettingsCopyDescHigh => '앞뒤 5장 표시·고화질';

  @override
  String get filterPanelTitle => '필터';

  @override
  String filterPanelTitleBulk(int count) {
    return '필터($count프레임에 일괄 적용)';
  }

  @override
  String get filterSearchClear => '검색 지우기';

  @override
  String get filterSearchHint => '필터 검색';

  @override
  String get filterNameGaussianBlur => '가우시안 흐림';

  @override
  String get filterNameLensBlur => '렌즈 흐림';

  @override
  String get filterNameAnimeStyle => '애니메 스타일';

  @override
  String get filterNameOutline => '테두리';

  @override
  String get filterNameInvert => '색상 반전';

  @override
  String get filterNameToneCurve => '톤 커브';

  @override
  String get filterNameLevels => '레벨 보정';

  @override
  String get filterNameSharpen => '선명하게';

  @override
  String get filterNameUnsharpMask => '언샤프 마스크';

  @override
  String get filterSharpenStrength => '선명도 강도';

  @override
  String get filterUnsharpAmount => '적용 강도';

  @override
  String get filterNameVignette => '비네트';

  @override
  String get filterVignetteRange => '범위';

  @override
  String get filterVignetteDensity => '농도';

  @override
  String get filterVignetteHint =>
      '범위: 네 모서리에서 중심 쪽으로 어디까지 어둡게 할지. 농도: 네 모서리의 어두운 정도.';

  @override
  String get filterVignetteColor => '비네트 색상';

  @override
  String get filterNameNoise => '필름 그레인';

  @override
  String get filterNoiseStrength => '입자 강도';

  @override
  String get filterNameRetroAnime => '레트로 애니메';

  @override
  String get filterNameCrt => '브라운관';

  @override
  String get filterRetroStrength => '강도';

  @override
  String get filterCrtScreenStrength => '주사선·형광체 농도';

  @override
  String get filterCrtAberration => '색 어긋남 강도';

  @override
  String get filterCrtBleed => '번짐 강도';

  @override
  String filterOutlineLayerNameSuffix(String name) {
    return '$name(테두리)';
  }

  @override
  String get filterStrengthBlurRadius => '강도(흐림 반경)';

  @override
  String get filterColorLevels => '색상 수';

  @override
  String get filterEdgeStrength => '선 농도';

  @override
  String get filterAnimeBorderWidth => '경계선 굵기';

  @override
  String get filterAnimeBorderThreshold => '색 차이 임계값';

  @override
  String get filterAnimeBorderHint =>
      '색의 차이가 이 임계값 이상인 경계에 어두운 쪽으로 선을 긋습니다. 굵기 0이면 선이 없습니다.';

  @override
  String get filterOutlineColor => '테두리 색상';

  @override
  String get filterOutlineWidth => '테두리 두께';

  @override
  String get filterOutlineErosion => '안쪽으로 파고들기(0이면 원래 윤곽 바깥만)';

  @override
  String get filterToneCurveLinear => '표준';

  @override
  String get filterToneCurveBrighten => '밝게';

  @override
  String get filterToneCurveDarken => '어둡게';

  @override
  String get filterToneCurveHighContrast => '고대비';

  @override
  String get filterToneCurveLowContrast => '저대비';

  @override
  String get filterToneCurveInvert => '반전';

  @override
  String get filterToneCurveHint =>
      '곡선의 빈 곳을 탭하면 점을 추가하고, 점을 드래그하면 움직일 수 있습니다. 양 끝을 제외한 점은 길게 눌러 삭제할 수 있습니다. R·G·B는 색마다의 곡선으로, RGB 곡선 다음에 적용됩니다.';

  @override
  String get filterToneCurveResetChannel => '채널 초기화';

  @override
  String get filterLevelsInputBlack => '입력: 검정';

  @override
  String get filterLevelsInputWhite => '입력: 흰색';

  @override
  String get filterLevelsGamma => '감마';

  @override
  String get filterLevelsOutputBlack => '출력: 검정';

  @override
  String get filterLevelsOutputWhite => '출력: 흰색';

  @override
  String get filterLevelsHint =>
      'R·G·B는 색마다의 보정으로, RGB 보정 다음에 적용됩니다. 감마는 중간 밝기를 바꿉니다(1보다 크면 밝게, 작으면 어둡게).';

  @override
  String get filterApplied => '필터를 적용했습니다';

  @override
  String get filterApplyButton => '적용';

  @override
  String filterApplyBulkButton(int count) {
    return '$count프레임에 적용';
  }

  @override
  String get filterEmpty => '필터가 없습니다';

  @override
  String get filterNoMatch => '조건에 맞는 필터가 없습니다';

  @override
  String get filterShowAll => '모두 보기';

  @override
  String get filterReorder => '순서 바꾸기';

  @override
  String get filterReorderDone => '순서 바꾸기 마치기';

  @override
  String get filterReorderReset => '처음 순서로 되돌리기';

  @override
  String get filterReorderHint => '행 오른쪽의 손잡이를 끌어서 순서를 바꿉니다.';

  @override
  String get filterApplyingTitle => '필터 적용 중';

  @override
  String filterApplyingSubtitle(String name, int count) {
    return '$name　$count프레임';
  }

  @override
  String get projectListNewFolderTitle => '새 폴더';

  @override
  String get projectListFolderHint => '같은 작품의 여러 화나 시리즈를 정리하는 용도로도 사용할 수 있습니다';

  @override
  String get projectListEmptyTitle => '프로젝트가 없습니다';

  @override
  String get projectListEmptyHint => '＋ 버튼으로 새로 만들기';

  @override
  String get projectListOpenAction => '열기';

  @override
  String get projectListCreateShareAction => '.niashare 만들기';

  @override
  String get projectListEditFolderAction => '이름·색상 편집';

  @override
  String get projectListDeleteFolderConfirmTitle => '이 폴더를 삭제하시겠습니까?';

  @override
  String get projectListFolderRootOption => '폴더 없음(루트)';

  @override
  String get projectListEditFolderTooltip => '폴더 편집';

  @override
  String get projectListCreateFolderAction => '새 폴더 만들기';

  @override
  String get projectListFolderColorLabel => '폴더 색상';

  @override
  String get projectListMaterialIncludeTitle => '소재 포함';

  @override
  String get projectListMaterialIncludeHint =>
      '포함하지 않으면 받는 쪽에서 소재 부족 경고가 표시됩니다.';

  @override
  String get projectListMaterialImage => '이미지';

  @override
  String get projectListMaterialVideo => '동영상';

  @override
  String get projectListMaterialAudio => '오디오';

  @override
  String get projectListShareFontNamesHint =>
      '이 프로젝트에서 사용한 추가 폰트의 이름만 공유합니다. 받는 기기에서 폰트를 따로 추가하세요.';

  @override
  String get projectListIncludeAutofillPresets => '자동 채색 설정 포함';

  @override
  String projectListIncludeAutofillPresetsHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '이 프로젝트에서 사용하는 자동 채색 설정 $count개도 함께 보냅니다. 받은 사람은 부위를 다시 지정하지 않고 색을 정해 자동 채색을 실행할 수 있습니다.',
    );
    return '$_temp0';
  }

  @override
  String get blendModeNormal => '표준';

  @override
  String get blendModeMultiply => '곱하기';

  @override
  String get blendModeScreen => '스크린';

  @override
  String get blendModeOverlay => '오버레이';

  @override
  String get blendModeAddition => '더하기(발광)';

  @override
  String get blendModeSubtract => '빼기';

  @override
  String get blendModeDarken => '어둡게 하기';

  @override
  String get blendModeLighten => '밝게 하기';

  @override
  String get blendModeColorBurn => '색상 번';

  @override
  String get blendModeColorDodge => '색상 닷지';

  @override
  String get blendModeHardLight => '하드 라이트';

  @override
  String get blendModeSoftLight => '소프트 라이트';

  @override
  String get blendModeDifference => '차이';

  @override
  String get blendModeHue => '색조';

  @override
  String get blendModeSaturation => '채도';

  @override
  String get blendModeColor => '색상';

  @override
  String get blendModeLuminosity => '광도';

  @override
  String get blendModeLinearBurn => '선형 번';

  @override
  String get blendModeLinearDodge => '선형 닷지';

  @override
  String get blendModeVividLight => '비비드 라이트';

  @override
  String get blendModeLinearLight => '리니어 라이트';

  @override
  String get blendModePinLight => '핀 라이트';

  @override
  String get blendModeHardMix => '하드 믹스';

  @override
  String get blendModeExclusion => '제외';

  @override
  String get blendModeDivide => '나누기';

  @override
  String get autofillLineColorModeSpecified => '지정 색상';

  @override
  String get autofillLineColorModeSameAsFill => '채우기 색상과 동일';

  @override
  String get autofillLineColorModeTraceAdjust => '색 트레이스·선화와 조화';

  @override
  String get autofillGradientTypeLinear => '직선';

  @override
  String get autofillGradientTypeRadialCenterOut => '방사형: 중앙→바깥쪽';

  @override
  String get autofillGradientTypeRadialOutCenter => '방사형: 바깥쪽→중앙';

  @override
  String get autofillSampleGray => '회색 밑칠';

  @override
  String get autofillSampleLead => '주인공';

  @override
  String get autofillSampleHeroine => '여주인공';

  @override
  String get autofillSamplePartUnderpaint => '밑칠';

  @override
  String get autofillSamplePartHair => '머리카락';

  @override
  String get autofillSamplePartSkin => '피부';

  @override
  String get autofillSamplePartTop => '상의';

  @override
  String get autofillSamplePartBottom => '하의';

  @override
  String get autofillSamplePartShoes => '신발';

  @override
  String get autofillSamplePartRibbon => '리본';

  @override
  String get autofillSamplePartEyeWhite => '눈 흰자';

  @override
  String get autofillSamplePartPupil => '동공';

  @override
  String get autofillSamplePartIris => '홍채';

  @override
  String get autofillSamplePartCatchlight => '눈 하이라이트';

  @override
  String autofillSamplePartShadow(String part, int number) {
    return '$part 그림자 $number';
  }

  @override
  String autofillSamplePartHighlight(String part) {
    return '$part 하이라이트';
  }

  @override
  String get autofillPresetScreenTitle => '자동 채색 설정';

  @override
  String get autofillPresetSearchHint => '설정 검색';

  @override
  String get autofillPresetEmptyFavorites => '즐겨찾기한 설정이 없습니다';

  @override
  String get autofillPresetEmpty => '설정이 없습니다';

  @override
  String get autofillPresetEmptyHint => '오른쪽 아래의 ＋로 만들 수 있습니다';

  @override
  String autofillPresetPartsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 부위',
    );
    return '$_temp0';
  }

  @override
  String get autofillPresetNewDialogTitle => '새로 만들기';

  @override
  String get autofillPresetNameLabel => '설정 이름';

  @override
  String get autofillPresetRenameDialogTitle => '설정 이름 변경';

  @override
  String autofillPresetDeleteConfirmTitle(String name) {
    return '“$name”을(를) 삭제하시겠습니까?';
  }

  @override
  String get autofillFabImportOption => '가져오기';

  @override
  String get autofillPresetExportMenuItem => '내보내기 (.niafill)';

  @override
  String autofillPresetImportSuccessSnackbar(int count) {
    return '$count개의 설정을 가져왔습니다';
  }

  @override
  String autofillPresetImportFailedSnackbar(String error) {
    return '가져오기에 실패했습니다: $error';
  }

  @override
  String get autofillShareConflictTitle => '자동 채색 설정의 내용이 다릅니다';

  @override
  String autofillShareConflictBody(String name) {
    return '이 기기에 같은 자동 채색 설정이 이미 있지만, 받은 “$name”의 색 등의 내용과 다릅니다. 어떻게 할지 선택하세요.';
  }

  @override
  String get autofillShareConflictOverwrite => '덮어써서 업데이트';

  @override
  String get autofillShareConflictOverwriteHint =>
      '이 기기의 설정을 받은 내용으로 바꿉니다. 선화 레이어의 부위 지정은 그대로이며, 다음에 자동 채색을 실행하면 새 색으로 채색됩니다. 받은 설정에 없는 이 기기의 부위는 지우지 않고 남겨 둡니다.';

  @override
  String get autofillShareConflictAddNew => '다른 설정으로 추가';

  @override
  String get autofillShareConflictAddNewHint =>
      '이 기기의 설정은 그대로 두고, 받은 내용을 새 설정으로 추가합니다.';

  @override
  String get autofillShareConflictAddNewWorkHint =>
      '받은 프로젝트의 선화 레이어는 추가한 설정의 부위를 사용합니다.';

  @override
  String autofillPresetExportFailedSnackbar(String error) {
    return '내보내기에 실패했습니다: $error';
  }

  @override
  String autofillPresetDuplicateName(String name) {
    return '$name (사본)';
  }

  @override
  String get autofillPartSearchHint => '부위 이름으로 검색';

  @override
  String autofillPartUnconfiguredBanner(int count, String names) {
    return '설정되지 않은 부위가 $count개 있습니다: $names(스크린톤 미선택)';
  }

  @override
  String autofillDeleteUsage(int projects, int layers) {
    return '작품 $projects개의 선화 레이어 $layers개에서 사용 중입니다. 해당 레이어에서 자동 채색을 실행하려면 다른 부위를 지정하세요.';
  }

  @override
  String get autofillPartEmpty => '부위가 없습니다\n＋ 버튼으로 추가해 주세요';

  @override
  String get autofillPartToneUnselected => '스크린톤이 선택되지 않았습니다';

  @override
  String get autofillPartAddDialogTitle => '부위 추가';

  @override
  String get autofillPartNameLabel => '부위 이름';

  @override
  String get autofillPartAddButton => '추가';

  @override
  String get autofillPartRenameDialogTitle => '부위 이름 변경';

  @override
  String autofillPartDetailDialogTitle(String name) {
    return '$name 상세 설정';
  }

  @override
  String get autofillPartFillColorLabel => '채우기 색상';

  @override
  String get autofillPartSelectColorButton => '색상 선택';

  @override
  String get autofillPartOutlineLabel => '지정 색상으로 테두리';

  @override
  String get autofillPartOutlineWidthName => '테두리 두께';

  @override
  String get autofillPartLineGapName => '선화와 채색 사이의 틈 메우기';

  @override
  String get autofillPartLineGapHint =>
      '값이 클수록 선의 옅은 가장자리 아래까지 칠해져 선화와 채색 사이의 틈이 작아집니다(윤곽선이나 채색과 같은 선화 색을 쓸 때 보이는 틈을 조정합니다).';

  @override
  String get fillJoinOpenStrokesTitle => '끊긴 선을 이어서 채우기';

  @override
  String get fillJoinOpenStrokesHint =>
      '선의 시작점과 끝점이 떨어져 있어 닫히지 않았거나, 선의 끝이 다른 선 바로 앞에서 멈춰 있을 때, 선의 끝을 그 방향과 휘어진 정도 그대로 늘여 부딪치는 곳까지 이은 뒤 채웁니다. 늘여도 부딪치지 않을 때는 틈을 곧게 잇습니다. 멀리 떨어진 선끼리는 잇지 않습니다. 잇는 것은 채울 범위를 정할 때뿐이며, 그린 선은 바뀌지 않습니다.';

  @override
  String get lassoFillLineGapLabel => '선화와 채색 사이의 틈 메우기';

  @override
  String get lassoFillLineGapHint =>
      '값이 클수록 선의 옅은 가장자리 아래까지 채웁니다. 0이면 색이 조금이라도 있는 곳을 선으로 봅니다.';

  @override
  String get autofillEyedropperFromThumbnailButton => '이미지에서 추출';

  @override
  String get autofillEyedropperDialogTitle => '이미지에서 색상 추출';

  @override
  String get autofillEyedropperDialogHint => '이미지를 탭하여 색상을 선택하세요';

  @override
  String get autofillEyedropperPickedLabel => '선택한 색상';

  @override
  String get autofillEyedropperImageLoadFailedSnackbar => '이미지를 불러올 수 없었습니다.';

  @override
  String get autofillThumbnailMenuItem => '썸네일 이미지 설정';

  @override
  String get autofillThumbnailLoadButton => '이미지 불러오기';

  @override
  String get autofillThumbnailDeleteButton => '썸네일 이미지 삭제';

  @override
  String get autofillThumbnailDeleteConfirmTitle => '썸네일 이미지를 삭제하시겠습니까?';

  @override
  String get autofillThumbnailDeleteConfirmBody =>
      '삭제하면 기본 파츠 색상 표시(최대 4색)로 돌아갑니다.';

  @override
  String get autofillThumbnailCropDialogTitle => '썸네일 이미지 조정';

  @override
  String get autofillThumbnailCropDialogHint =>
      '드래그로 위치 조정, 핀치로 확대/축소, 두 손가락으로 회전할 수 있습니다';

  @override
  String get autofillThumbnailCropLoadFailed =>
      '이미지를 불러올 수 없습니다. 다른 이미지로 시도해 주세요.';

  @override
  String get autofillThumbnailSetSnackbar => '썸네일 이미지를 설정했습니다';

  @override
  String get autofillPartGradientSetButton => '그라데이션 설정';

  @override
  String get autofillPartGradientEditButton => '그라데이션 편집';

  @override
  String get autofillPartFillOpacityName => '불투명도(채우기 레이어)';

  @override
  String get autofillPartLineColorLabel => '선화 색상';

  @override
  String get autofillPartTraceHueName => '색조';

  @override
  String get autofillPartTraceSaturationName => '채도';

  @override
  String get autofillPartTraceLightnessName => '명도';

  @override
  String get autofillPartLineOpacityName => '불투명도(선화 레이어)';

  @override
  String get autofillPartToneLabel => '스크린톤';

  @override
  String get autofillPartUseToneCheckbox => '스크린톤 사용';

  @override
  String get autofillPartBlendModeLabel => '블렌드 모드';

  @override
  String get autofillPartApplyButton => '적용';

  @override
  String autofillPartGradientDialogTitle(String name) {
    return '$name 그라데이션';
  }

  @override
  String get autofillPartGradientTypeLabel => '종류';

  @override
  String get autofillPartGradientTypeInfo =>
      '직선: 지정한 각도를 따라 색이 변합니다. 방사형(중앙→외곽): 중심에서 바깥쪽으로, 방사형(외곽→중앙): 바깥쪽에서 중심으로 색이 변합니다.';

  @override
  String get autofillPartGradientFeatherInfo =>
      '0%로 설정하면 인접한 색의 경계가 뚜렷해집니다. 100%로 설정하면 옆 색상의 끝까지 완전히 부드럽게 섞입니다.';

  @override
  String get autofillLineColorModeTraceAdjustInfo =>
      '원래 선 색상을 유지한 채 색상·채도·명도만 살짝 조정합니다. 선을 단색으로 채우지 않고 선화의 농담을 살리고 싶을 때 사용합니다.';

  @override
  String autofillPartGradientAngleLabel(int value) {
    return '각도: $value°';
  }

  @override
  String get autofillPartGradientAngleName => '각도';

  @override
  String get autofillPartGradientColorLabel => '색상';

  @override
  String get autofillPartGradientAddColorButton => '색상 추가';

  @override
  String get autofillPartGradientRemoveButton => '그라데이션 해제';

  @override
  String get autofillPartGradientFeatherName => '흐림 강도';

  @override
  String get autofillPartGradientDragHint => '오른쪽 핸들을 드래그하여 색상 순서를 바꿀 수 있습니다';

  @override
  String autofillPartGradientStopLabel(int value) {
    return '전환 위치: $value%';
  }

  @override
  String get autofillPartGradientStopDragHint =>
      '▲ 표시를 드래그하여 색상 위치를 조정하세요. 그라데이션은 부위의 전체 채색 영역에 적용됩니다.';

  @override
  String get saveTreeScreenTitleTree => '세이브 트리';

  @override
  String get saveTreeScreenTitleSlot => '세이브 슬롯';

  @override
  String get timelineExportMenuItem => '내보내기';

  @override
  String get timelineExportFrameMenuItem => '프레임을 이미지로 내보내기';

  @override
  String get timelineExportFrameDialogTitle => '프레임을 이미지로 내보내기';

  @override
  String get timelineExportFrameDialogMessage =>
      '현재 표시 중인 프레임 1장을 정지 이미지로 저장합니다. 형식을 선택해 주세요.';

  @override
  String get timelineExportFramePngOption => 'PNG로 저장';

  @override
  String get timelineExportFrameJpegOption => 'JPEG로 저장';

  @override
  String timelineExportFrameSuccessSnackbar(String fileName) {
    return '$fileName(으)로 저장했습니다(작품 목록 탭에서 확인할 수 있습니다)';
  }

  @override
  String get timelineExportFrameErrorSnackbar => '프레임 내보내기에 실패했습니다';

  @override
  String get timelineDurationChangeMenuItem => '길이 변경';

  @override
  String get timelineCanvasSizeChangeMenuItem => '캔버스 크기 변경';

  @override
  String get timelineDurationFramesLabel => '프레임 수';

  @override
  String get timelineDurationSecondsLabel => '초수';

  @override
  String get timelineDurationShrinkConfirmTitle => '그래도 줄일까요?';

  @override
  String get timelineDurationShrinkConfirmBody =>
      '씬을 줄이면 새 범위 밖의 프레임과 그 안의 그림 및 레이어가 삭제됩니다. 삭제하시겠습니까?';

  @override
  String get timelineCanvasSizeDragHint =>
      '테두리 안쪽을 드래그하면 위치를, 모서리를 드래그하면 크기를 바꿀 수 있습니다(원래 크기 근처에서 스냅됩니다)';

  @override
  String get timelineCanvasSizeAngleLabel => '각도';

  @override
  String get saveTreeSaveAsChildHint => '선택한 세이브 데이터의 다음 단계로 저장합니다.';

  @override
  String get saveTreeSaveAsRootHint => '트리의 맨 위에 새로운 시작점으로 저장합니다.';

  @override
  String get saveTreeCommentLabel => '메모';

  @override
  String get saveTreeCommentHint => '예: 배경 완성';

  @override
  String saveTreeSizeWarningSnackbar(String size) {
    return '세이브 트리의 용량이 커지고 있습니다(약 $size). 불필요한 저장 데이터를 삭제하는 것을 권장합니다.';
  }

  @override
  String get saveTreeDeleteFailedSnackbar => '저장 데이터를 삭제하지 못했습니다';

  @override
  String get saveTreeMemoNotSavedSnackbar =>
      '메모를 저장하지 못했습니다. 남은 저장 공간을 확인해 주세요';

  @override
  String saveTreeSaveFailedSnackbar(String error) {
    return '저장에 실패했습니다. 남은 저장 공간을 확인한 뒤 다시 시도해 주세요 ($error)';
  }

  @override
  String get saveTreeSlotWriteTooltip => '이 슬롯에 저장';

  @override
  String get saveTreeSlotLoadTooltip => '이 슬롯에서 불러오기';

  @override
  String get saveTreeSlotDeleteTooltip => '이 슬롯 삭제';

  @override
  String saveTreeSlotSaveDialogTitle(int n) {
    return '슬롯$n에 저장';
  }

  @override
  String saveTreeSlotOverwriteWarning(String date) {
    return '기존 데이터($date)를 덮어씁니다.';
  }

  @override
  String get saveTreeRestoreAction => '불러오기';

  @override
  String get saveTreeTimelineActionChoiceBody =>
      '이 세이브를 현재 내용으로 “덮어쓰기”할지, “여기서부터 다시 시작”할지 선택하세요.';

  @override
  String get saveTreeOverwriteAction => '덮어쓰기';

  @override
  String get saveTreeOverwriteConfirmBody =>
      '이 세이브 데이터를 현재 작품으로 덮어씁니다. 이전에 저장한 내용은 사라집니다. 계속하시겠습니까?';

  @override
  String get saveTreeProjectDetailResumeBody =>
      '이 저장 데이터에서 작업을 다시 시작하시겠습니까?\n\n현재 작업을 덮어씁니다. 남기려면 먼저 수동으로 저장해 주세요.';

  @override
  String get saveTreeLoadFailedSnackbar => '저장 데이터를 불러오지 못했습니다';

  @override
  String saveTreeRestoredSnackbar(String name) {
    return '저장 데이터를 불러왔습니다 ($name)';
  }

  @override
  String saveTreeSlotLabel(int n) {
    return '슬롯$n';
  }

  @override
  String get saveTreeNoDataLabel => '저장 데이터 없음';

  @override
  String get saveTreeEmptyTitle => '저장 데이터가 없습니다';

  @override
  String get saveTreeEmptyHint => '상단의 “저장” 버튼으로 첫 번째 노드를 만들 수 있습니다';

  @override
  String get saveTreeNodeDefaultTitle => '저장';

  @override
  String saveTreeNodeDatedName(String date) {
    return '$date 저장';
  }

  @override
  String get saveTreeChangeDataTitle => '저장 데이터 변경';

  @override
  String saveTreeChangeDataTitleWithProject(String name) {
    return '저장 데이터 변경($name)';
  }

  @override
  String get saveTreeChangeExceedMessage =>
      '현재 저장 데이터 수가\n새 저장 가능 수를 초과했습니다.\n\n유지할 저장 데이터를 선택해 주세요.';

  @override
  String saveTreeKeepableCountLabel(int n) {
    return '유지 가능한 저장 수: $n개';
  }

  @override
  String saveTreeKeepLatestButton(int n) {
    return '최신 $n개 저장';
  }

  @override
  String get saveTreeSelectDataButton => '저장 데이터 선택';

  @override
  String saveTreeSelectedCountLabel(int selected, int limit) {
    return '선택됨: $selected / $limit개';
  }

  @override
  String get saveTreeBackButton => '뒤로';

  @override
  String get saveTreeNextButton => '다음';

  @override
  String get saveTreeDiscardDialogTitle => '선택되지 않은 저장 데이터';

  @override
  String get saveTreeArchiveOptionTitle => '보관용으로 유지(권장)';

  @override
  String get saveTreeArchiveOptionSubtitle =>
      '세이브 트리 방식으로 되돌리면 자동으로 복원됩니다.\n저장 공간을 사용합니다.';

  @override
  String get saveTreeDeleteOptionTitle => '완전히 삭제';

  @override
  String saveTreeDeleteOptionSubtitle(int count) {
    return '선택되지 않은 $count개를 완전히 삭제합니다.\n저장 공간을 절약할 수 있습니다.\n※삭제한 데이터는 되돌릴 수 없습니다.';
  }

  @override
  String get saveTreeApplyChangeButton => '변경 적용';

  @override
  String get canvasEditMenuAutofillPresets => '자동 채색 설정';

  @override
  String get canvasEditMenuAutofillPresetsSubtitle => '부위별 색·스크린톤 조합을 편집';

  @override
  String get canvasEditMenuBackgroundToggle => '배경 전환';

  @override
  String get canvasEditMenuBackgroundCurrentColor => '현재: 프로젝트 배경색(탭하면 투명으로)';

  @override
  String get canvasEditMenuBackgroundCurrentTransparent =>
      '현재: 투명(탭하면 프로젝트 배경색으로)';

  @override
  String get canvasEditMenuOnionSkinSubtitle => '앞뒤 프레임을 흐리게 겹쳐서 표시';

  @override
  String get canvasEditMenuFilterSubtitle => '흐림, 톤 커브 등을 적용';

  @override
  String get canvasEditMenuFrameMultiSelect => '프레임 다중 선택';

  @override
  String get canvasEditMenuFrameMultiSelectSubtitle => '대량 처리(필터 일괄 적용 등)에 사용';

  @override
  String get canvasEditMenuPressureCurve => '필압 곡선·손떨림 보정';

  @override
  String get canvasEditMenuPressureCurveSubtitle => '펜 입력 설정 열기(설정 화면과 공용)';

  @override
  String get canvasEditMenuMeshTransform => '자유 변형·메시 변형';

  @override
  String get canvasEditMenuMeshTransformSubtitle => '선택 없이 레이어 전체를 변형합니다';

  @override
  String get meshTransformPanelTitle => '자유 변형·메시 변형';

  @override
  String get meshTransformDensityLabel => '분할 수';

  @override
  String get meshTransformRotateLabel => '회전';

  @override
  String get meshTransformScaleLabel => '확대축소';

  @override
  String get meshTransformApplyButton => '적용';

  @override
  String get meshTransformDiscardConfirmTitle => '변형을 버리시겠습니까?';

  @override
  String get meshTransformDiscardConfirmBody => '편집 중인 변형이 버려집니다.';

  @override
  String get meshTransformDiscardConfirmAction => '버리기';

  @override
  String get canvasLassoEnclosedLabel => '둘러싸서 채우기';

  @override
  String get canvasInvertSelectionTooltip => '선택 영역 반전';

  @override
  String get canvasRulerFirstUseTip => '자를 사용하면 곧은 선이나 깔끔한 도형을 그릴 수 있습니다.';

  @override
  String get canvasRulerTooltip => '자';

  @override
  String get commonUndo => '실행 취소';

  @override
  String get commonRedo => '다시 실행';

  @override
  String get canvasSettingsMenuTooltip => '설정/편집';

  @override
  String canvasFrameSelectedCount(int selected, int total) {
    return '$selected / $total 프레임 선택됨';
  }

  @override
  String canvasFramesDeletedNotice(num count) {
    return '$count프레임을 삭제했습니다';
  }

  @override
  String get canvasSelectAllButton => '전체 선택';

  @override
  String get canvasDeselectAllButton => '전체 해제';

  @override
  String get canvasSelectionFreeTransform => '자유 변형';

  @override
  String get canvasSelectionUnifiedTransform => '일체 변형';

  @override
  String get canvasSelectionMeshTransform => '메시 변형';

  @override
  String get canvasSelectionRevertButton => '변형 취소';

  @override
  String get canvasSelectionRevertTooltip => '변형을 취소하고 선택 도구를 종료';

  @override
  String get canvasSelectionApplyButton => '변형 적용';

  @override
  String get canvasSelectionApplyTooltip => '변형과 선택 영역을 유지하고 선택 도구를 종료';

  @override
  String get canvasSelectionSliderMoveX => 'X 이동';

  @override
  String get canvasSelectionSliderMoveY => 'Y 이동';

  @override
  String get canvasSelectionSliderScale => '크기 조절';

  @override
  String get canvasSelectionSliderRotate => '회전';

  @override
  String get canvasApplyFilterButton => '필터 적용';

  @override
  String get canvasShapeOff => 'OFF(일반 브러시로 돌아가기)';

  @override
  String get canvasShapeLine => '선';

  @override
  String get canvasShapeRect => '사각형';

  @override
  String get canvasShapeCircle => '원';

  @override
  String get canvasMissingMaterialsSnackbar => '소재가 부족합니다';

  @override
  String get canvasResearchButton => '다시 검색';

  @override
  String get canvasTextInputTitle => '텍스트 입력';

  @override
  String get canvasTextEditTitle => '텍스트 편집';

  @override
  String get canvasTextInputHint => '텍스트를 입력하세요';

  @override
  String get canvasTextFontLabel => '폰트';

  @override
  String get canvasTextStandardFont => '표준 폰트';

  @override
  String get textFontBundledNotoSerifJp => 'Noto Serif JP';

  @override
  String get textFontBundledHakkouMincho => 'Hakkou Mincho';

  @override
  String get textFontBundledKuramubon => 'Kuramubon';

  @override
  String get textFontBundledDelaGothicOne => 'Dela Gothic One';

  @override
  String get textFontPickerReady => '바로 쓸 수 있는 폰트';

  @override
  String get textFontPickerDownloadable => '다운로드해서 쓰는 폰트';

  @override
  String get textFontPickerDownloadableNote =>
      '모두 SIL Open Font License 등의 라이선스로 상업적 용도로도 무료로 쓸 수 있습니다. 누르면 다운로드해서 그 폰트를 선택합니다.';

  @override
  String get fontScriptJapanese => '일본어';

  @override
  String get fontScriptKorean => '한국어';

  @override
  String get fontScriptChinese => '중국어';

  @override
  String get canvasTextBold => '굵게';

  @override
  String get canvasTextItalic => '기울임꼴';

  @override
  String get canvasTextVertical => '세로쓰기';

  @override
  String get canvasTypesettingHelpTooltip => '조판·루비에 대하여';

  @override
  String get canvasTextLineHeight => '줄 간격';

  @override
  String get canvasTextLetterSpacing => '자간';

  @override
  String get canvasTextAlign => '정렬';

  @override
  String get canvasTextOutline => '테두리';

  @override
  String get canvasOutlineWidthLabel => '굵기';

  @override
  String get canvasHelpRotationTitle => '반각 영숫자 회전(세로쓰기 전용)';

  @override
  String get canvasHelpRotationBody => '영문자·기호는 자동으로 90° 회전하여 표시됩니다.';

  @override
  String get canvasHelpTatechuyokoTitle => '세로 중 가로(세로쓰기 전용)';

  @override
  String get canvasHelpTatechuyokoBody =>
      '반각 숫자가 2자리 연속되면 한 글자 높이에 가로로 나란히 자동으로 들어갑니다(예: 12).';

  @override
  String get canvasHelpRubyTitle => '루비(덧말)';

  @override
  String canvasHelpRubyBody(String example) {
    return '“$example”와 같이 입력하면 바탕 문자 위(가로쓰기)나 오른쪽(세로쓰기)에 작은 읽는 법이 표시됩니다. 세로쓰기·가로쓰기 모두 사용할 수 있지만, 루비가 포함된 텍스트는 가로쓰기에서 자동 줄바꿈이 되지 않습니다(수동 줄바꿈만 지원).';
  }

  @override
  String get canvasHelpRubyExample => '文字|문자';

  @override
  String get layerPanelTitle => '레이어';

  @override
  String get layerPanelHelpTooltip => '도움말';

  @override
  String get layerPanelSearchHint => '레이어 이름으로 검색';

  @override
  String get layerPanelSelectAll => '전체 선택';

  @override
  String get layerPanelDeselectAll => '전체 해제';

  @override
  String get layerPanelNewLayerButton => '일반 레이어';

  @override
  String get layerPanelNewFolderButton => '새 폴더';

  @override
  String get layerPanelImportImageButton => '이미지 불러오기';

  @override
  String get layerImportFit => '이미지 전체 넣기';

  @override
  String get layerImportFitDesc => '이미지 전체가 캔버스에 들어갑니다.';

  @override
  String get layerImportFill => '캔버스 가득 채우기';

  @override
  String get layerImportFillDesc => '캔버스 밖으로 나간 부분은 잘립니다.';

  @override
  String get layerImportReplace => '현재 레이어 바꾸기';

  @override
  String get layerImportReplaceDesc => '새 레이어를 만들지 않고 현재 레이어의 그림을 이미지로 바꿉니다.';

  @override
  String get canvasImagePlacementTitle => '이미지 배치';

  @override
  String get canvasImagePlacementHint =>
      '이미지를 드래그하면 위치를, 모서리를 드래그하면 크기를, 오른쪽 위의 원을 드래그하면 각도를 바꿀 수 있습니다. “취소”를 누르면 이미지를 다시 고를 수 있습니다.';

  @override
  String get canvasImagePlacementUnreadable =>
      '이미지를 불러오지 못했습니다. 다른 이미지를 선택해 주세요.';

  @override
  String layerPanelDefaultLayerName(int n) {
    return '레이어$n';
  }

  @override
  String layerPanelDefaultFolderName(int n) {
    return '폴더$n';
  }

  @override
  String layerPanelDefaultLineartName(int n) {
    return '선화$n';
  }

  @override
  String layerPanelDefaultAutofillName(int n) {
    return '자동 채색$n';
  }

  @override
  String layerPanelDefaultCommonName(int n) {
    return '공통$n';
  }

  @override
  String layerPanelDefaultTextName(int n) {
    return '텍스트$n';
  }

  @override
  String layerPanelAutofillLineartLayerName(String name) {
    return '$name(선화)';
  }

  @override
  String layerPanelAutofillFillLayerName(String name) {
    return '$name(자동 채색)';
  }

  @override
  String get layerPanelClippingBadge => '클리핑';

  @override
  String get layerPanelAddTooltip => '기타 추가';

  @override
  String get layerPanelAutofillMarkTooltip =>
      '선화가 업데이트되었습니다. 탭하면 자동 채색을 최신 상태로 업데이트할 수 있습니다.';

  @override
  String get layerPanelRangeAllFrames => '전체 프레임';

  @override
  String get layerPanelRangeCurrentScene => '현재 씬';

  @override
  String get layerPanelRangeSceneSpecified => '씬 지정';

  @override
  String layerPanelRangeFrameSpan(int start, int end) {
    return '$start~$end';
  }

  @override
  String get layerPanelMenuFrameRangeChange => '표시 프레임 범위 변경';

  @override
  String get layerPanelMenuRangeChange => '표시 범위 변경';

  @override
  String get layerPanelMenuPartAssign => '파츠 설정';

  @override
  String get layerPanelMenuRunAutofill => '자동 채색 실행';

  @override
  String get layerPanelMenuOrphanFill => '최신 색으로 채우기';

  @override
  String get layerPanelMenuOrphanFillSubtitle =>
      '대응하는 선화 레이어를 찾을 수 없어 색 업데이트만 실행합니다';

  @override
  String get layerPanelMenuReplaceMaterial => '소재 교체';

  @override
  String layerPanelDeleteConfirmTitle(String name) {
    return '$name을(를) 삭제하시겠습니까?';
  }

  @override
  String get layerPanelDeleteConfirmBody => '이 소재의 표시 범위 내 모든 프레임에서 삭제됩니다.';

  @override
  String layerCommonDeleteThisFrameOnly(int n) {
    return '이 프레임(F$n)에서만 지우기';
  }

  @override
  String get layerCommonDeleteThisFrameOnlyDesc => '다른 프레임에는 남습니다.';

  @override
  String layerCommonDuplicateThisFrameOnly(int n) {
    return '이 프레임(F$n)에만 복제하기';
  }

  @override
  String get layerCommonDuplicateThisFrameOnlyDesc => '일반 레이어로 이 프레임에만 복사합니다.';

  @override
  String get layerPanelRangeDialogTitle => '표시 범위';

  @override
  String get layerPanelRangeStartFrameLabel => '시작 프레임';

  @override
  String get layerPanelRangeEndFrameLabel => '종료 프레임';

  @override
  String get rangeSliderStartSide => '시작';

  @override
  String get rangeSliderEndSide => '종료';

  @override
  String get layerPanelRangeTilde => '~';

  @override
  String get layerPanelRangeUseCurrentButton => '처음부터 마지막 프레임까지';

  @override
  String layerPanelRangeNumberError(int count) {
    return '시작 프레임과 종료 프레임을 1부터 $count 사이의 값으로 입력하세요.';
  }

  @override
  String get layerPanelRangeOrderError => '종료 프레임은 시작 프레임과 같거나 그 이후여야 합니다.';

  @override
  String get layerPanelRangeTargetSceneLabel => '대상 씬';

  @override
  String get layerPanelRangeFrameRangeLabel => '프레임 범위 지정';

  @override
  String get layerPanelMenuNormalLayer => '일반 레이어';

  @override
  String get layerPanelMenuCommonLayer => '공통 레이어';

  @override
  String get layerPanelMenuLineartLayer => '자동 채색용 선화 레이어';

  @override
  String get layerPanelMenuAutofillLayer => '자동 채색 레이어';

  @override
  String get layerPanelOpacityLabel => '불투명도';

  @override
  String get layerPanelLockLabel => '잠금';

  @override
  String get layerPanelOpacityLockLabel => '불투명도 잠금';

  @override
  String get canvasLayerLockedNotice =>
      '이 레이어는 잠겨 있어 편집할 수 없습니다. 레이어 설정에서 “잠금”을 끄세요.';

  @override
  String get layerPanelBrightnessToAlphaOpacityLocked =>
      '이 레이어는 불투명도가 잠겨 있어 “명도로 투명화”를 사용할 수 없습니다. 레이어 설정에서 “불투명도 잠금”을 끄세요.';

  @override
  String get layerPanelSelectionLayerName => '선택 레이어';

  @override
  String get layerPanelSelectionReset => '선택 영역 초기화';

  @override
  String get layerPanelClearPixels => '그린 내용 지우기';

  @override
  String get layerPanelClearPixelsInSelection => '선택 영역 안만 지웁니다';

  @override
  String get canvasClearFrame => '이 프레임의 그림 모두 지우기';

  @override
  String get canvasClearFrameConfirmTitle => '이 프레임의 그림을 모두 지우시겠습니까?';

  @override
  String get canvasClearFrameConfirmBody =>
      '숨긴 레이어의 그림을 포함해 이 프레임에 그린 그림을 모두 지웁니다. 잠긴 레이어, 공통 레이어, 글자와 소재는 지워지지 않습니다. 선택 영역이 있어도 프레임 전체가 대상입니다. 실행 취소로 되돌릴 수 있습니다.';

  @override
  String get canvasClearFrameAction => '모두 지우기';

  @override
  String get canvasClearFrameNothing =>
      '지울 그림이 없습니다. 잠긴 레이어, 공통 레이어, 글자와 소재는 모두 지우기의 대상이 아닙니다.';

  @override
  String layerPanelClearConfirmTitle(String name) {
    return '$name의 그림을 지우시겠습니까?';
  }

  @override
  String get layerPanelClearConfirmBody =>
      '이 프레임에서 이 레이어의 그림을 모두 지웁니다. 실행 취소로 되돌릴 수 있습니다.';

  @override
  String get layerPanelClearConfirmBodyCommon =>
      '표시되는 모든 프레임에서 이 공통 레이어의 그림을 모두 지웁니다. 실행 취소로 되돌릴 수 있습니다.';

  @override
  String get layerPanelClearConfirmBodyMaterial =>
      '이 프레임에서만 소재가 사라집니다. 앞뒤 프레임에서는 그대로 표시됩니다. 되돌릴 수 있습니다.';

  @override
  String get layerPanelClearConfirmBodyInSelection =>
      '선택 영역 안에 있는 이 레이어의 그림만 지웁니다. 실행 취소로 되돌릴 수 있습니다.';

  @override
  String get layerPanelClearConfirmCommonNote =>
      '공통 레이어이므로 표시되는 모든 프레임에서 지워집니다.';

  @override
  String get canvasSelectionLayerNotice =>
      '선택 레이어에서는 펜·지우개·페인트통으로 선택 영역을 그릴 수 있습니다. 다른 작업은 그림 레이어를 선택한 뒤 하세요.';

  @override
  String get layerPanelClearOpacityLocked =>
      '이 레이어는 불투명도가 잠겨 있어 그린 내용을 지울 수 없습니다. 레이어 설정에서 “불투명도 잠금”을 끄세요.';

  @override
  String get layerPreviewLoadFailed => '이 레이어의 그림을 표시하지 못했습니다';

  @override
  String canvasHistoryMovedToScene(String scene, int frame) {
    return '“$scene”의 $frame번째 프레임으로 이동했습니다';
  }

  @override
  String get canvasMaterialLayerNotice =>
      '이 레이어는 타임라인의 소재라서 캔버스에서 편집할 수 없습니다. 소재는 타임라인에서 편집하고, 그림은 다른 레이어에 그리세요.';

  @override
  String get canvasTextLayerNotice =>
      '이 레이어는 텍스트 도구로 넣은 글자라서 펜 등으로 편집할 수 없습니다. 글자는 텍스트 도구로 눌러서 고치고, 그림은 다른 레이어에 그리세요.';

  @override
  String brushPanelDeleteConfirmTitle(String name) {
    return '“$name”을(를) 삭제할까요?';
  }

  @override
  String get brushPanelDeleteConfirmBody => '삭제한 브러시는 되돌릴 수 없습니다.';

  @override
  String get brushPanelResetRememberedValues => '굵기·불투명도를 기본값으로 되돌리기';

  @override
  String numberInputRangeError(String min, String max) {
    return '$min~$max 사이의 숫자를 입력하세요';
  }

  @override
  String get layerPanelClippingDescription => '아래 레이어의 불투명 범위 내에만 그리기';

  @override
  String get layerPanelConvertToCommonLabel => '공통 레이어로 변경';

  @override
  String get layerPanelConvertOption1Title => '현재 레이어를 공통화';

  @override
  String get layerPanelConvertOption1Subtitle => '이 레이어만 공통 레이어로 설정합니다';

  @override
  String get layerPanelConvertOption2Title => '표시 중인 레이어를 병합해 공통화';

  @override
  String get layerPanelConvertOption2Subtitle =>
      '현재 표시 중인 모든 레이어를 통합한 결과를 공통 레이어로 만듭니다';

  @override
  String get layerPanelCommonRangeTitle => '공통 레이어 범위';

  @override
  String get layerPanelHelpDialogTitle => '레이어에 대하여';

  @override
  String get layerPanelHelpBlendModeBody =>
      '레이어의 합성 방식을 변경합니다. 곱하기·스크린·오버레이 등이 있습니다.타일을 탭하면 위의 미리보기에 이 프레임이 그 합성 방식으로 어떻게 보이는지 표시되고, “적용”으로 확정합니다.';

  @override
  String get layerPanelHelpClippingBody =>
      '아래 레이어의 불투명 픽셀 범위 내에만 그립니다. 그리기 범위를 제어하고 싶을 때 사용하세요.';

  @override
  String get layerPanelCommonLayerLabel => '공통 레이어';

  @override
  String get layerPanelHelpCommonLayerBody =>
      '여러 프레임에서 같은 내용을 공유하는 레이어입니다. 표시할 프레임 범위를 설정할 수 있습니다.';

  @override
  String get layerPanelAutofillMethodTitle => '자동 채색 방법';

  @override
  String get layerPanelAutofillNoLineartSnackbar =>
      '대응하는 자동 채색용 선화 레이어를 찾을 수 없습니다.';

  @override
  String get layerPanelAutofillNote1 =>
      '※ 자동 채색을 처음 실행할 때는 어떤 방법을 선택해도 선화에서 새로 채색됩니다.';

  @override
  String get layerPanelAutofillNote2 =>
      '※ 자동 채색 레이어가 없는 경우 어느 쪽을 선택해도 영역을 처음부터 판정해 자동 채색합니다.';

  @override
  String get layerPanelAutofillSmartUpdateTitle => '변경된 형태만 업데이트';

  @override
  String get layerPanelAutofillSmartUpdateHint =>
      '일반적으로 권장합니다. 선화 변경을 반영하면서 기존 수동 조정을 가능한 한 유지합니다';

  @override
  String get layerPanelAutofillSmartUpdateNote =>
      '※ 새 영역은 자동으로 채색하고, 겹치는 기존 영역의 색은 유지하며, 선화에서 빠진 영역은 삭제합니다.';

  @override
  String get layerPanelAutofillRepaintTitle => '선화에서 형태를 갱신해 채색';

  @override
  String get layerPanelAutofillRepaintHint => '현재 자동 채색용 선화의 형태에 맞추고 싶은 경우';

  @override
  String get layerPanelAutofillRepaintNote =>
      '※ 자동 채색용 선화에서 영역을 다시 판정합니다. 현재 자동 채색 형태는 교체됩니다.';

  @override
  String get layerPanelAutofillColorUpdateTitle => '형태를 유지하고 색만 업데이트';

  @override
  String get layerPanelAutofillColorUpdateHint =>
      '수동으로 조정한 자동 채색 형태를 유지하고 싶은 경우';

  @override
  String get layerPanelAutofillColorUpdateNote =>
      '※ 현재 불투명 영역을 유지한 채 최신 색으로 업데이트합니다. 수동 형태 조정은 유지됩니다.';

  @override
  String get layerPanelExecuteButton => '실행';

  @override
  String get layerPanelAutofillPartMissingSnackbar =>
      '파츠가 설정되지 않았습니다. “파츠 설정”에서 설정해 주세요.';

  @override
  String get layerPanelAutofillPickPartTitle => '칠할 파츠 선택';

  @override
  String get layerPanelAutofillPickPartEmptyHint =>
      '자동 채색 설정에서 파츠를 만들면 여기에서 선택할 수 있습니다.';

  @override
  String get layerPanelAutofillOpenPresets => '자동 채색 설정 열기';

  @override
  String get layerPanelAutofillAddWithoutPart => '파츠 없이 추가';

  @override
  String timelineAutofillPartlessLayers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '파츠가 설정되지 않은 자동 채색 레이어 $count개는 칠하지 않았습니다. 레이어 메뉴의 “파츠 설정”에서 설정해 주세요.',
    );
    return '$_temp0';
  }

  @override
  String get layerPanelAutofillPresetMissingSnackbar =>
      '자동 채색 설정에서 대응하는 부위를 찾을 수 없습니다.';

  @override
  String get layerPanelOrphanFillSuccessSnackbar =>
      '대응하는 선화 레이어를 찾을 수 없어 최신 색으로 채웠습니다.';

  @override
  String get layerPanelOrphanFillFailSnackbar =>
      '파츠가 설정되지 않았거나 채울 모양이 없어 처리할 수 없었습니다.';

  @override
  String get layerPanelAutofillUpdateHelpTitle => '자동 채색 업데이트 표시';

  @override
  String get layerPanelAutofillUpdateHelpBody =>
      '현재 자동 채색이 최신 상태가 아닙니다. 탭하면 업데이트할 수 있습니다.';

  @override
  String layerPanelReplaceMaterialSuccessSnackbar(String name) {
    return '소재를 교체했습니다: $name';
  }

  @override
  String get layerPanelReplaceMaterialFailedSnackbar =>
      '소재를 교체하지 못했습니다. 이미지 파일을 확인하고 다시 시도해 주세요.';

  @override
  String layerPanelImportImageSuccessSnackbar(String name) {
    return '이미지를 불러왔습니다: $name';
  }

  @override
  String layerPanelCopySuffix(String name) {
    return '$name 사본';
  }

  @override
  String get layerCopiedNotice => '레이어를 복사했습니다. 아래로 스와이프하면 붙여넣을 수 있습니다';

  @override
  String get layerPastedNotice => '레이어를 붙여넣었습니다';

  @override
  String get layerCopyFailedNotice => '레이어를 복사하지 못했습니다';

  @override
  String get layerPasteEmptyNotice => '붙여넣을 복사된 레이어가 없습니다';

  @override
  String get layerPanelTwoFingerSwipeHint =>
      '레이어를 두 손가락으로 위로 스와이프하면 복사, 아래로 스와이프하면 붙여넣기할 수 있습니다';

  @override
  String get timelineFullscreenPreviewCloseTooltip => '전체 화면 미리보기 닫기';

  @override
  String get timelineDefaultProjectName => '프로젝트 이름';

  @override
  String get timelinePreviewPlaceholder => '미리보기';

  @override
  String get timelinePreviewFullscreenTip =>
      '탭하면 미리보기를 전체 화면으로 볼 수 있습니다. 완성도 확인에 편리합니다.';

  @override
  String get timelineSplitTooltip => '분할';

  @override
  String timelineSplitResultOne(String name, int before, int after) {
    return '“$name” 클립을 F$before와(과) F$after 사이에서 둘로 나눕니다.';
  }

  @override
  String timelineSplitResultMany(int count, int before, int after) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '클립 $count개를 F$before와(과) F$after 사이에서 각각 둘로 나눕니다.',
    );
    return '$_temp0';
  }

  @override
  String timelineSplitNoneAtPlayhead(int frame) {
    return '재생 위치(F$frame)에 걸친 클립이 없습니다. 나누고 싶은 곳으로 재생 위치를 옮기세요.';
  }

  @override
  String timelineSplitChosenAway(int frame) {
    return '선택한 클립이 재생 위치(F$frame)에 걸쳐 있지 않습니다. 재생 위치를 옮기거나 다른 클립을 선택하세요.';
  }

  @override
  String get timelineSplitHintAll => '클립을 눌러 선택하면 선택한 클립만 나눕니다.';

  @override
  String get timelineSplitHintChosen => '누른 클립만 나눕니다. 다시 누르면 선택이 해제됩니다.';

  @override
  String get timelineSplitApply => '분할';

  @override
  String get timelineSplitClearChoice => '선택 해제';

  @override
  String get timelineClipMoveTip =>
      '클립을 길게 누른 채 좌우·상하로 끌면 이동합니다. 상하는 다른 행으로 옮깁니다. 누르면 설정이 열립니다.';

  @override
  String get timelineVideoFrameUnavailable => '동영상 화면을 표시할 수 없습니다';

  @override
  String get timelineFadeToColor => '페이드 아웃';

  @override
  String get timelineFadeFromColor => '페이드 인';

  @override
  String get timelineEffectTrackFadeIn => '페이드 인';

  @override
  String get timelineEffectTrackFadeOut => '페이드 아웃';

  @override
  String get previewShowCameraView => '카메라에 보이는 대로 표시';

  @override
  String get previewShowWholeCanvas => '캔버스 전체 표시';

  @override
  String get timelinePreviewFullscreenTooltip => '미리보기 전체 화면으로 보기';

  @override
  String get timelineAddVideoTooltip => '+ 동영상';

  @override
  String get timelineAddAudioTooltip => '+ 음원';

  @override
  String get timelineEffectFilterLabel => '연출 필터';

  @override
  String get timelineAddCameraKfTooltip => '카메라 키프레임 추가';

  @override
  String get timelineAddWatermarkTooltip => '+ 워터마크';

  @override
  String get timelineStackScopeRange => '프레임 범위';

  @override
  String get timelineStackTargetLabel => '이 겹침 순서를 쓸 곳';

  @override
  String get timelineStackTargetScenes => '씬 여러 개 선택';

  @override
  String get timelineStackTargetAllFrames => '모든 프레임';

  @override
  String get timelineStackScenesHint =>
      '선택한 씬의 모든 프레임에 같은 순서를 씁니다. 여기서 순서를 바꾸면 선택한 씬 모두에 적용됩니다.';

  @override
  String get timelineStackAllFramesHint =>
      '모든 씬의 모든 프레임에 같은 순서를 씁니다. 여기서 순서를 바꾸면 모든 씬에 적용됩니다.';

  @override
  String get timelineStackRangesTakePriority =>
      '프레임 범위를 지정한 프레임은 그 범위의 순서가 우선합니다.';

  @override
  String timelineStackRangeLabel(int start, int end) {
    return 'F$start~F$end';
  }

  @override
  String timelineStackRangeAdd(int n) {
    return 'F$n에 범위 추가';
  }

  @override
  String get timelineStackRangeHint =>
      '지정한 범위의 프레임만 여기서 정한 순서가 됩니다. 범위 밖은 씬 전체의 순서입니다.';

  @override
  String get timelineStackRangeEmpty => '범위가 없습니다. 위의 버튼으로 현재 프레임에 만들 수 있습니다.';

  @override
  String timelineStackRangeOrderHint(String range) {
    return '$range의 겹침 순서(위일수록 앞). 손잡이를 드래그하거나 화살표로 순서를 바꿉니다.';
  }

  @override
  String get timelineStackRangeDelete => '이 범위 삭제';

  @override
  String get timelineAddMaterialTooltip => '소재 추가';

  @override
  String get timelineAddSceneTooltip => '씬 추가';

  @override
  String sceneDefaultName(int number) {
    return '씬 $number';
  }

  @override
  String get timelineMaterialRowLabel => '배치할 줄';

  @override
  String get timelineMaterialNewRow => '새 줄';

  @override
  String get timelineAddTextTooltip => '+ 텍스트';

  @override
  String get timelineAddImageTooltip => '+ 이미지';

  @override
  String get timelineStackOrderTitle => '겹침 순서';

  @override
  String get timelineMaterialText => '텍스트';

  @override
  String get timelineAddTextDialogTitle => '텍스트 추가';

  @override
  String get timelineEditSectionText => '글자';

  @override
  String get timelineEditSectionTransform => '배치';

  @override
  String get timelineEditSectionMask => '마스크';

  @override
  String get timelineEditSectionCrop => '자르기';

  @override
  String get timelineCropHint =>
      '소재의 가장자리에서 보이는 범위를 잘라냅니다. 미리보기에서 틀의 모서리나 변을 드래그해도 바꿀 수 있습니다. 원본 이미지와 동영상은 바뀌지 않습니다.';

  @override
  String get timelineCropLeft => '왼쪽 자르기';

  @override
  String get timelineCropRight => '오른쪽 자르기';

  @override
  String get timelineCropTop => '위쪽 자르기';

  @override
  String get timelineCropBottom => '아래쪽 자르기';

  @override
  String get timelineCropReset => '자르기 초기화';

  @override
  String get timelineEditSectionRegion => '범위 선택';

  @override
  String get timelineRegionHint =>
      '미리보기에서 드래그해 범위를 둘러싼 뒤 이동·변형, 복제, 삭제 중에서 고르세요. 동영상은 모든 프레임에 같은 편집이 적용됩니다. 원본 이미지와 동영상은 바뀌지 않습니다.';

  @override
  String get timelineRegionShapeFreehand => '자유 형태';

  @override
  String get timelineRegionNoSelection => '아직 범위를 선택하지 않았습니다.';

  @override
  String get timelineRegionMove => '이동·변형';

  @override
  String get timelineRegionSelectAll => '전체 선택';

  @override
  String get timelineRegionClearSelection => '선택 해제';

  @override
  String timelineRegionLimit(int count) {
    return '범위 편집은 $count개까지 추가할 수 있습니다.';
  }

  @override
  String get timelineRegionAdjustHint =>
      '미리보기에서 드래그하면 이동, 모서리 점으로 크기 조절, 변의 점으로 가로나 세로로 늘이기, 위쪽 점으로 회전합니다. 두 손가락으로도 조작할 수 있습니다.';

  @override
  String get timelineRegionScaleX => '가로 크기';

  @override
  String get timelineRegionScaleY => '세로 크기';

  @override
  String get timelineRegionFlipHorizontal => '좌우 반전';

  @override
  String get timelineRegionFlipVertical => '상하 반전';

  @override
  String get timelineRegionResetTransform => '원래 위치로';

  @override
  String get timelineRegionDone => '완료';

  @override
  String timelineRegionEditsTitle(int count) {
    return '범위 편집($count)';
  }

  @override
  String timelineRegionEditNumbered(int number, String action) {
    return '$number. $action';
  }

  @override
  String get timelineRegionEditRemove => '이 편집 제거';

  @override
  String get timelineRegionRemoveAll => '범위 편집 모두 제거';

  @override
  String get timelineEditSectionDuration => '길이 조정';

  @override
  String get timelineDurationRangeTitle => '시간 범위';

  @override
  String get timelineDurationRangeHint =>
      '타임라인에서 클립이 차지하는 첫 프레임과 마지막 프레임입니다. 타임라인에서 클립의 가장자리를 드래그해도 바꿀 수 있습니다.';

  @override
  String get timelineDurationStartLabel => '시작 프레임';

  @override
  String get timelineDurationEndLabel => '종료 프레임';

  @override
  String timelineDurationLength(int frames, String seconds) {
    return '길이: $frames프레임($seconds초)';
  }

  @override
  String timelineDurationInvalid(int max) {
    return '1~$max 사이의 정수를 입력하세요. 시작이 끝보다 뒤에 올 수 없습니다.';
  }

  @override
  String get timelineDurationOverlap =>
      '이 범위로 하면 같은 줄의 다른 클립과 겹치므로 변경하지 않았습니다.';

  @override
  String get timelineDurationBeforeSource =>
      '소리의 처음보다 앞으로는 늘릴 수 없으므로 변경하지 않았습니다.';

  @override
  String get timelineTransformRotationX => 'X축 회전';

  @override
  String get timelineTransformRotationY => 'Y축 회전';

  @override
  String get timelineTransformRotationZ => 'Z축 회전';

  @override
  String get timelineTransformReset => '배치 초기화';

  @override
  String timelineKeyframeAddHere(int n) {
    return 'F$n에 키프레임 추가';
  }

  @override
  String timelineKeyframeRemoveHere(int n) {
    return 'F$n의 키프레임 삭제';
  }

  @override
  String get timelineKeyframeWholeHint =>
      '소재 전체에 같은 배치가 쓰입니다. 움직이려면 다른 프레임으로 이동해 키프레임을 추가하세요.';

  @override
  String timelineKeyframeAnimHint(int count, int n) {
    return '키프레임 $count개: F$n의 값으로 기록하고, 사이는 자동으로 이어집니다.';
  }

  @override
  String get timelineGizmoHint =>
      '미리보기에서 드래그하면 이동, 모서리 점으로 크기 조절, 위쪽 점으로 회전합니다. 두 손가락으로도 조작할 수 있습니다.';

  @override
  String timelineMaterialOutOfRange(int start, int end) {
    return '이 프레임에는 표시되지 않습니다 (F$start~F$end에 표시)';
  }

  @override
  String get timelineMaskNone => '없음';

  @override
  String get timelineMaskRectangle => '사각형';

  @override
  String get timelineMaskEllipse => '타원';

  @override
  String get timelineMaskCenterX => '중심 X';

  @override
  String get timelineMaskCenterY => '중심 Y';

  @override
  String get timelineMaskWidth => '너비';

  @override
  String get timelineMaskHeight => '높이';

  @override
  String get timelineMaskFeather => '흐림';

  @override
  String get timelineMaskInvert => '반전 (안쪽 숨기기)';

  @override
  String get timelineMaskHint => '마스크 안쪽만 보여 줍니다. 반전하면 안쪽을 숨깁니다.';

  @override
  String get timelineStackOrderHint =>
      '위에 있을수록 앞에 표시됩니다. 손잡이를 드래그하거나 화살표로 순서를 바꿉니다.';

  @override
  String get timelineStackScopeScene => '현재 씬 전체';

  @override
  String get timelineStackFrameUnit => '프레임 (일러스트)';

  @override
  String get timelineStackResetScene => '기본 순서로 되돌리기';

  @override
  String get timelineStackFrameMaskTitle => '프레임 (일러스트) 마스크';

  @override
  String get timelineStackFrameMaskHint =>
      '그린 그림만 잘라 냅니다. 텍스트·이미지·동영상에는 적용되지 않습니다. 캔버스에서 그리는 동안에는 숨겨지지 않습니다.';

  @override
  String get timelineStackMoveUp => '앞으로';

  @override
  String get timelineStackMoveDown => '뒤로';

  @override
  String timelineStackSelectedCount(int count) {
    return '$count개 선택됨';
  }

  @override
  String get timelineStackBringToFront => '맨 앞으로';

  @override
  String get timelineStackSendToBack => '맨 뒤로';

  @override
  String get timelineStackDeselectAll => '전체 해제';

  @override
  String get timelineStackSelectAll => '전체 선택';

  @override
  String get timelineStackMultiSelectHint =>
      '항목을 길게 누르면 여러 개를 선택할 수 있습니다. 선택한 항목은 화살표, 드래그, 아래 버튼으로 한꺼번에 옮길 수 있습니다.';

  @override
  String get timelineWatermarkNotRegisteredTitle => '등록된 워터마크 없음';

  @override
  String get timelineWatermarkNotRegisteredBody =>
      '설정 화면의 “워터마크”에서 미리 이미지 또는 텍스트를 등록해 주세요.';

  @override
  String get timelineOpenSettingsButton => '설정 열기';

  @override
  String get timelineWatermarkSelectTitle => '워터마크 선택';

  @override
  String timelineWatermarkAddedSnackbar(String name) {
    return '워터마크를 추가했습니다(모든 프레임에 표시됩니다): $name';
  }

  @override
  String get timelineWatermarkEditTitle => '워터마크 편집';

  @override
  String get timelineWatermarkAngleLabel => '각도';

  @override
  String get timelineWatermarkSizeLabel => '크기';

  @override
  String get timelineWatermarkOpacityLabel => '불투명도';

  @override
  String get timelineWatermarkLoopLabel => '항상 표시(반복 표시)';

  @override
  String get timelineWatermarkLoopSubtitle => '끄면 현재 씬에서만 표시됩니다';

  @override
  String get timelineConfirmButton => '확정';

  @override
  String get timelineClipSelectDoneButton => '완료';

  @override
  String get timelineClipOverlapDialogTitle => '기존 클립과 겹칩니다';

  @override
  String get timelineClipOverlapDialogBody =>
      '붙여넣을 위치가 기존 클립과 겹칩니다. 어떻게 배치할까요?';

  @override
  String get timelineClipPasteTooLong =>
      '선택한 클립 묶음이 대상 장면에 들어가지 않습니다. 먼저 장면 길이를 늘린 후 붙여 넣어 주세요.';

  @override
  String get timelineClipOverlapPlaceBefore => '앞에 배치';

  @override
  String get timelineClipOverlapPlaceAfter => '뒤에 배치';

  @override
  String get timelineClipOverlapPlaceNewRow => '겹치게 배치(행 추가)';

  @override
  String get timelineSceneRenameTitle => '씬 이름 변경';

  @override
  String get timelineSceneDeleteMenuItem => '씬 삭제';

  @override
  String get timelineDurationLimitTitle => '길이 상한에 도달합니다';

  @override
  String get timelineDurationLimitBodyFree =>
      '무료 버전에서는 작품을 최대 90초까지 늘릴 수 있습니다. 최대 길이 혜택을 사용하면 최대 2시간까지 늘릴 수 있습니다.';

  @override
  String get timelineDurationLimitBodyPremium =>
      '최대 길이 혜택으로 작품을 최대 2시간까지 늘릴 수 있습니다.';

  @override
  String timelineSceneDeleteConfirmTitle(String name) {
    return '“$name”을(를) 삭제하시겠습니까?';
  }

  @override
  String get timelineSceneDeleteConfirmBody =>
      '씬 내의 모든 프레임·공통 레이어·텍스트 소재·동영상 소재·이미지 소재·워터마크를 포함한 모든 데이터가 삭제됩니다.';

  @override
  String timelineSceneMultiDeleteConfirmTitle(int count) {
    return '선택한 $count개의 씬을 삭제하시겠습니까?';
  }

  @override
  String get timelineAutofillUpdateHelpBody =>
      '이 씬·프레임에는 최신이 아닌 자동 채색 레이어가 포함되어 있습니다. 레이어 패널에서 대상 레이어를 탭하면 업데이트할 수 있습니다.';

  @override
  String get timelineFrameTrackLabel => '프레임';

  @override
  String get timelineFrameClipboardStale => '복사한 프레임이 삭제되어 붙여넣을 수 없습니다.';

  @override
  String get timelineCopiedSnackbar => '복사했습니다. 붙여넣기 버튼으로 붙여넣을 수 있습니다.';

  @override
  String get timelineCutSnackbar => '잘랐습니다. 붙여넣기 버튼으로 붙여넣을 수 있습니다.';

  @override
  String get timelineSceneClipboardGone => '복사한 씬이 삭제되어 붙여넣을 수 없습니다.';

  @override
  String get timelineTrackRowRenameTitle => '행 이름 변경';

  @override
  String get timelineTrackRowReorderTooltip => '드래그하여 이 행을 위아래로 바꾸기';

  @override
  String get timelineClipRowOverlapRefused => '해당 행의 다른 클립과 겹치므로 행을 바꾸지 않았습니다.';

  @override
  String get timelineCameraTrackLabel => '카메라';

  @override
  String timelineTrackRowName(String kind, int number) {
    return '$kind $number';
  }

  @override
  String get timelineEndCardDefaultLogoLabel => 'NIARIM 로고';

  @override
  String get timelineEndCardHiddenLabel => '숨김';

  @override
  String get timelineEndCardTrackLabel => '엔드마크 트랙';

  @override
  String get timelineMarkerTrackLabel => '타임스탬프';

  @override
  String timelineMarkerAddDialogTitle(int n) {
    return 'F$n에 타임스탬프 추가';
  }

  @override
  String timelineMarkerEditDialogTitle(int n) {
    return '타임스탬프: F$n';
  }

  @override
  String get timelineMarkerCommentHint => '코멘트(예: 여기서 입모양 “아”)';

  @override
  String timelineAddClipDialogTitle(String trackName) {
    return '$trackName 클립 추가';
  }

  @override
  String get timelineAddMaterialFailedSnackbar =>
      '소재를 추가하지 못했습니다. 파일을 확인하고 다시 시도해 주세요.';

  @override
  String get timelineClipLabelFieldLabel => '라벨';

  @override
  String get timelineClipStartLabel => '시작:';

  @override
  String get timelineClipLengthLabel => '길이:';

  @override
  String get timelineAutofillNote2 =>
      '※ 자동 채색 레이어가 없는 경우 어느 쪽을 선택해도 영역을 처음부터 판정해 자동 채색합니다.';

  @override
  String get timelineAutofillTargetLabel => '실행 대상';

  @override
  String get timelineAutofillScopeCurrentFrame => '현재 프레임만';

  @override
  String get timelineAutofillScopeCurrentScene => '씬 단위(현재 씬의 전체 프레임)';

  @override
  String get timelineAutofillScopeAllScenes => '전체 프레임(프로젝트 전체)';

  @override
  String get timelineAutofillScopeFrameRange => '프레임 범위 지정(현재 씬)';

  @override
  String timelineAutofillRangeHint(int count) {
    return '프레임 번호는 타임라인에 표시되는 번호와 같습니다(1~$count). 마지막으로 지정한 범위를 작품마다 기억합니다.';
  }

  @override
  String get timelineAutofillProgressTitle => '자동 채색 실행 중';

  @override
  String timelineAutofillProgressSubtitle(int count) {
    return '$count프레임';
  }

  @override
  String timelineAutofillCompleteSnackbar(int count) {
    return '자동 채색이 완료되었습니다($count건 처리)';
  }

  @override
  String get smartAutofillMethodTraditionalTitle => '기존 자동 채색';

  @override
  String get smartAutofillMethodTraditionalHint => '파트별 선화 레이어에서 둘러싼 영역을 칠합니다';

  @override
  String get smartAutofillMethodTitle => '한 번에 나눠 칠하기';

  @override
  String get smartAutofillMethodHint =>
      '평소대로 그린 선화 그대로 머리카락·피부·옷 등을 나눠 칠합니다. 파트마다 선화를 나눠 닫을 필요가 없습니다';

  @override
  String get smartAutofillDialogTitle => '한 번에 나눠 칠하기';

  @override
  String get smartAutofillDialogNote =>
      '파트를 고르고 그 안쪽을 짧게 그어 주세요. 선화 전체를 경계로 삼아 나눠 칠하며, 머릿결이나 주름 선으로 나뉘어도 같은 파트로 칠합니다. 경계선이 그려지지 않은 곳만 “보이지 않는 경계”로 나눠 주세요(완성 그림에는 나오지 않습니다).';

  @override
  String get smartAutofillPresetLabel => '자동 채색 설정';

  @override
  String get smartAutofillBackground => '배경';

  @override
  String get smartAutofillDivider => '보이지 않는 경계';

  @override
  String get smartAutofillEraser => '지우기';

  @override
  String get smartAutofillUndoStroke => '한 획 되돌리기';

  @override
  String get smartAutofillClearStrokes => '모두 지우기';

  @override
  String get smartAutofillReferenceLayers => '경계로 쓸 레이어';

  @override
  String get smartAutofillReferenceNote =>
      '자동 채우기용 선화 레이어는 숨겨진 것까지 모두 합쳐 경계로 삼습니다. 자동 채우기용 선화가 없을 때만 표시 중인 일반 레이어를 사용합니다.';

  @override
  String get smartAutofillReviewLegend => '빗금 친 곳은 확실하지 않으니 확인해 주세요';

  @override
  String get smartAutofillNeedSeed => '칠하고 싶은 파트 안쪽을 최소 한 곳 그어 주세요';

  @override
  String get smartAutofillRunButton => '이 표시대로 칠하기';

  @override
  String get smartAutofillProgressTitle => '한 번에 나눠 칠하는 중';

  @override
  String smartAutofillCompleteSnackbar(int count) {
    return '한 번에 나눠 칠하기가 완료됐습니다($count프레임)';
  }

  @override
  String smartAutofillReviewSnackbar(int count) {
    return '확인이 필요한 프레임이 $count개 있습니다. 표시를 더하고 그 프레임부터 다시 실행하면 고칠 수 있습니다';
  }

  @override
  String smartAutofillSkippedSnackbar(int count) {
    return '표시한 프레임이 없는 장면의 $count프레임은 칠하지 못했습니다';
  }

  @override
  String get timelineEffectTypeFade => '페이드';

  @override
  String get timelineEffectTypeGaussianBlur => '가우시안 흐림';

  @override
  String get timelineEffectTypeLensBlur => '렌즈 흐림';

  @override
  String get timelineEffectTypeMosaic => '모자이크';

  @override
  String get timelineEffectTypeChromaticAberration => '색수차';

  @override
  String get timelineEffectTypeNoise => '노이즈';

  @override
  String get timelineEffectTypeSepia => '세피아';

  @override
  String get timelineEffectTypeAnimeStyle => '애니메 스타일';

  @override
  String get timelineEffectTypeRetroAnime => '레트로 애니메';

  @override
  String get timelineEffectTypeCrt => '브라운관';

  @override
  String get timelineEffectTypeAnimatedNoise => '움직이는 노이즈';

  @override
  String get timelineEffectTypeRain => '비';

  @override
  String get timelineEffectFilterEmptyState => '필터가 없습니다\n＋추가 버튼으로 추가해 주세요';

  @override
  String get timelineRangeStartLabel => '시작';

  @override
  String get timelineRangeEndLabel => '종료';

  @override
  String get timelineEffectSizeLabel => '크기';

  @override
  String get timelineEffectStrengthLabel => '강도';

  @override
  String get timelineEffectFadeLengthLabel => '페이드 길이';

  @override
  String get timelineEffectAmountLabel => '양';

  @override
  String get timelineEffectGrainSizeLabel => '입자 크기';

  @override
  String get timelineEffectRainIntensityLabel => '강수량';

  @override
  String get timelineEffectRainSpeedLabel => '속도';

  @override
  String get timelineEffectRainSizeLabel => '빗방울 크기';

  @override
  String get timelineEffectWindAngleLabel => '바람 방향';

  @override
  String get timelineEffectTypeFog => '안개';

  @override
  String get timelineEffectTypeSnow => '눈·꽃잎';

  @override
  String get timelineEffectTypeSparkle => '빛 입자';

  @override
  String get timelineEffectTypeHeatHaze => '아지랑이';

  @override
  String get timelineEffectNoiseKindFilmGrain => '필름 입자';

  @override
  String get timelineEffectNoiseKindStatic => 'TV 잡음';

  @override
  String get timelineEffectNoiseKindColor => '컬러 노이즈';

  @override
  String get timelineEffectNoiseKindOldFilm => '오래된 필름';

  @override
  String get timelineEffectNoiseKindGlitch => '글리치';

  @override
  String get timelineEffectNoiseHintFilmGrain => '필름 같은 고운 입자가 프레임마다 바뀝니다.';

  @override
  String get timelineEffectNoiseHintStatic =>
      '신호가 없는 TV처럼 흑백 잡음이 그림 위에 겹치고, 밝은 띠가 천천히 아래로 흐릅니다.';

  @override
  String get timelineEffectNoiseHintColor => '빨강·초록·파랑의 색 입자가 프레임마다 바뀝니다.';

  @override
  String get timelineEffectNoiseHintOldFilm =>
      '오래된 영화처럼 먼지와 털, 세로 흠집이 나타나고 밝기가 살짝 흔들립니다.';

  @override
  String get timelineEffectNoiseHintGlitch =>
      '신호가 흐트러진 것처럼 그림의 가로 띠가 옆으로 밀리고 색이 갈라집니다. 흐트러지지 않는 프레임도 섞입니다.';

  @override
  String get timelineEffectFogDensityLabel => '농도';

  @override
  String get timelineEffectFogSizeLabel => '안개 크기';

  @override
  String get timelineEffectFlowDirectionLabel => '흐르는 방향';

  @override
  String get timelineEffectFogGroundLabel => '아래에 모으기';

  @override
  String get timelineEffectFogHint =>
      '안개가 모양을 바꾸며 그림 위를 천천히 흘러갑니다. “아래에 모으기”를 올리면 안개가 화면 아래쪽에 모입니다.';

  @override
  String get timelineEffectFallingSnow => '눈';

  @override
  String get timelineEffectFallingPetals => '꽃잎';

  @override
  String get timelineEffectFallingConfetti => '색종이';

  @override
  String get timelineEffectFallingAmountLabel => '내리는 양';

  @override
  String get timelineEffectSnowHint =>
      '눈·꽃잎·색종이가 깊이감 있게 흩날리며 떨어집니다. 가까운 것일수록 크고 빠르게 떨어집니다. 색종이의 색은 자동으로 정해집니다.';

  @override
  String get timelineEffectTwinkleLabel => '반짝임';

  @override
  String get timelineEffectSparkleHint =>
      '빛 입자가 천천히 떠오르며 반짝입니다. 반딧불이나 마법, 빛 속을 떠다니는 먼지 표현에 쓸 수 있습니다.';

  @override
  String get timelineEffectHazeFinenessLabel => '물결의 촘촘함';

  @override
  String get timelineEffectHazeRangeLabel => '아래부터의 높이';

  @override
  String get timelineEffectHeatHazeHint =>
      '뜨거운 공기 너머로 보는 것처럼 그림이 일렁입니다. “아래부터의 높이”를 낮추면 화면 아래쪽만 일렁입니다. 물속의 일렁임에도 쓸 수 있습니다.';

  @override
  String get timelineEffectTypeCustomScatter => '커스텀 흩뿌리기';

  @override
  String get timelineEffectScatterHint =>
      '좋아하는 이미지를 골라 원하는 움직임으로 흩뿌립니다. 이미지를 고르기 전에는 별이 흩뿌려집니다. 밀도를 1로 하면 하나만 됩니다.';

  @override
  String get timelineEffectScatterDensity => '밀도(개수)';

  @override
  String get timelineEffectScatterRandomness => '움직임의 무작위도';

  @override
  String get timelineEffectScatterTwinkle => '명멸';

  @override
  String get timelineEffectScatterTwinkleSpeed => '명멸 속도';

  @override
  String get timelineEffectScatterSway => '흔들림';

  @override
  String get timelineEffectScatterSizeVariation => '크기 편차';

  @override
  String get timelineEffectScatterRotation => '회전';

  @override
  String get timelineEffectScatterRotationSpeed => '회전 속도';

  @override
  String get timelineEffectScatterOpacity => '불투명도';

  @override
  String get timelineEffectScatterAreaWidth => '출현 범위 너비';

  @override
  String get timelineEffectScatterAreaHeight => '출현 범위 높이';

  @override
  String get timelineEffectScatterAreaCenterX => '출현 범위 중심(가로)';

  @override
  String get timelineEffectScatterAreaCenterY => '출현 범위 중심(세로)';

  @override
  String get timelineEffectScatterLifetime => '수명(프레임, 0이면 무한)';

  @override
  String get timelineEffectScatterGravity => '중력';

  @override
  String get timelineEffectScatterWind => '바람';

  @override
  String get timelineEffectScatterHueShift => '색 변화';

  @override
  String get timelineEffectScatterColorVariation => '색 편차';

  @override
  String get timelineEffectScatterFlip => '좌우 반전 섞기';

  @override
  String get timelineEffectScatterBlendAdd => '빛처럼 겹치기';

  @override
  String get timelineEffectScatterChooseImage => '이미지 고르기';

  @override
  String get timelineEffectScatterClearImage => '별로 되돌리기';

  @override
  String get timelineEffectScatterReshuffle => '배치 바꾸기';

  @override
  String get timelineEffectScatterImportCard => '공유 카드 불러오기';

  @override
  String get timelineEffectScatterNoPreset => '저장된 설정이 없습니다';

  @override
  String get timelineEffectScatterMove => '이동하기';

  @override
  String get timelineEffectScatterSavePromptTitle => '이 커스텀 내용을 저장할까요?';

  @override
  String get timelineEffectScatterSavePromptHint =>
      '이름을 붙이면 연출 필터 목록에 추가되어 다음부터 골라 쓸 수 있습니다.';

  @override
  String get timelineEffectScatterSaveAndApply => '저장하고 적용';

  @override
  String get timelineColorLabel => '색상';

  @override
  String get timelineColorBlack => '검정';

  @override
  String get timelineColorWhite => '흰색';

  @override
  String get timelineColorCustom => '커스텀';

  @override
  String get timelineFadeColorDialogTitle => '페이드 색상';

  @override
  String get timelineAddFilterDialogTitle => '필터 추가';

  @override
  String get timelineClipVolumeLabel => '음량';

  @override
  String get timelineClipFadeInLabel => '페이드 인';

  @override
  String get timelineClipFadeOutLabel => '페이드 아웃';

  @override
  String get timelineClipUseStartLabel => '사용 시작F';

  @override
  String get timelineClipUseEndLabel => '사용 종료F';

  @override
  String get timelineClipSpeedLabel => '속도';

  @override
  String get timelineClipSpeedInvalid => '0.01~100 사이의 수를 입력하세요';

  @override
  String get timelineClipSpeedOverlap =>
      '이 속도로 하면 같은 줄의 다른 클립과 겹치므로 변경하지 않았습니다.';

  @override
  String get timelineClipSpeedPastSceneEnd =>
      '이 속도로 하면 씬의 끝을 넘으므로 변경하지 않았습니다. 먼저 씬을 길게 하세요.';

  @override
  String get timelineClipSpeedKeyframeClash =>
      '키프레임이 같은 프레임에 겹치므로 이 속도로 할 수 없습니다.';

  @override
  String timelineClipSpeedEndPreview(int before, int after) {
    return '종료 프레임: F$before → F$after';
  }

  @override
  String get timelineClipSpeedSoundNote =>
      '속도를 높이면 소리를 이해하기 어려워집니다(미리보기와 내보내기의 소리는 같습니다). 소리가 필요 없으면 끌 수 있습니다.';

  @override
  String get timelineClipSpeedMute => '소리 끄기';

  @override
  String get timelinePlaybackSkipNotice =>
      '재생이 따라가지 못해 일부 프레임을 건너뛰고 있습니다(내보내기에는 모든 프레임이 들어갑니다).';

  @override
  String timelinePreviewOutputFps(int output, int work) {
    return '내보내기의 $output fps로 재생 중(작품은 $work fps)';
  }

  @override
  String timelinePreviewWorkFps(int fps) {
    return '작품의 $fps fps로 돌아가기';
  }

  @override
  String get timelineCameraFrameAlreadyHasKeyframe =>
      '이 프레임에는 이미 카메라 키프레임이 있습니다.';

  @override
  String timelineCameraKfTitle(int n) {
    return '카메라 KF: F$n';
  }

  @override
  String get timelineCameraMoveXLabel => 'X 이동';

  @override
  String get timelineCameraMoveYLabel => 'Y 이동';

  @override
  String get timelineCameraZoomLabel => '줌';

  @override
  String get timelineCameraRotationLabel => '회전';

  @override
  String get layerPanelKeyframeLabel => '애니메이션(키프레임)';

  @override
  String layerKeyframeSheetTitle(String name) {
    return '$name의 키프레임';
  }

  @override
  String get layerKeyframeSheetDesc =>
      '이 레이어의 위치·확대축소·회전을 프레임마다 지정하면 키프레임 사이가 자동으로 보간됩니다. 레이어의 그림 자체는 바뀌지 않습니다.';

  @override
  String layerKeyframeAddAtCurrentFrame(int n) {
    return '현재 프레임(F$n)에 추가';
  }

  @override
  String layerKeyframeOverwriteConfirmBody(int n) {
    return 'F$n에 이미 키프레임이 있습니다. 덮어쓰면 위치·확대축소·회전·이어짐 방식이 새 내용으로 바뀝니다.';
  }

  @override
  String get layerKeyframeOverwriteAction => '덮어쓰기';

  @override
  String layerKeyframeDeleteConfirmBody(int n) {
    return 'F$n의 키프레임을 삭제할까요? 아래의 “실행 취소”로 되돌릴 수 있습니다.';
  }

  @override
  String layerKeyframeDeletedNotice(int n) {
    return 'F$n의 키프레임을 삭제했습니다';
  }

  @override
  String get layerKeyframeEmpty => '키프레임이 없습니다. 위 버튼으로 추가하세요.';

  @override
  String get layerKeyframeScaleShort => '배율';

  @override
  String get layerKeyframeRotationShort => '회전';

  @override
  String layerKeyframeEditTitle(int n) {
    return '키프레임: F$n';
  }

  @override
  String get layerKeyframeFrameLabel => '프레임';

  @override
  String get layerKeyframeScaleLabel => '확대축소';

  @override
  String get layerKeyframeRotationLabel => '회전';

  @override
  String get layerKeyframeOpacityLabel => '불투명도';

  @override
  String get layerKeyframeScaleXLabel => '가로 배율';

  @override
  String get layerKeyframeScaleYLabel => '세로 배율';

  @override
  String get layerKeyframeAnchorXLabel => '중심 X';

  @override
  String get layerKeyframeAnchorYLabel => '중심 Y';

  @override
  String get layerKeyframePositionXLabel => '위치 X';

  @override
  String get layerKeyframePositionYLabel => '위치 Y';

  @override
  String get layerKeyframeRotationXLabel => '회전 X';

  @override
  String get layerKeyframeRotationYLabel => '회전 Y';

  @override
  String get layerKeyframeSkewXLabel => '기울이기 X';

  @override
  String get layerKeyframeSkewYLabel => '기울이기 Y';

  @override
  String layerTransformWholeHint(String menu) {
    return '레이어 전체에 같은 크기와 각도가 쓰입니다. 움직이려면 타임라인 모드의 “$menu”에서 설정하세요.';
  }

  @override
  String get layerKeyframeEasingLabel => '다음 키프레임으로 이어지는 방식';

  @override
  String get layerKeyframeEasingLinear => '등속';

  @override
  String get layerKeyframeEasingEaseIn => '천천히 시작';

  @override
  String get layerKeyframeEasingEaseOut => '천천히 종료';

  @override
  String get layerKeyframeEasingEaseInOut => '천천히 시작하고 종료';

  @override
  String get layerKeyframeEasingBounceOut => '튕김';

  @override
  String get layerKeyframeEasingHold => '유지';

  @override
  String get layerKeyframeEasingEaseOutBack => '넘었다가 돌아오기';

  @override
  String get layerKeyframeEasingEaseInBack => '당겼다 나아가기';

  @override
  String get keyframeGraphEditor => '그래프';

  @override
  String get keyframeMotionPath => '모션 패스';

  @override
  String get keyframeCopyKeys => '복사';

  @override
  String get keyframePasteKeys => '붙여넣기';

  @override
  String get keyframeReverseKeys => '반전';

  @override
  String get keyframeLoopKeys => '루프';

  @override
  String get keyframePingPong => '왕복';

  @override
  String get keyframeValueGraph => '값';

  @override
  String get keyframeSpeedGraph => '속도';

  @override
  String get keyframeGraphHint => '점을 드래그해 값, 핸들로 곡선 변경';

  @override
  String get layerPanelMenuNullLayer => '널 레이어(제어 전용)';

  @override
  String layerPanelDefaultNullName(int n) {
    return '널 $n';
  }

  @override
  String get keyframePropertiesLabel => '이 키가 움직이는 것';

  @override
  String get keyframePropertyPosition => '위치';

  @override
  String get keyframePropertyAnchor => '중심';

  @override
  String get keyframePropertySkew => '기울이기';

  @override
  String get filterKeyframeLabel => '값 키프레임';

  @override
  String filterKeyframeAddAtFrame(int n) {
    return '현재 프레임(F$n)에 값 기록';
  }

  @override
  String get filterKeyframeHint =>
      '기록한 값 사이는 자동으로 연결됩니다. 기록이 있는 프레임에서 슬라이더를 바꾸면 그 기록도 바뀝니다.';

  @override
  String get keyframePathHint => '점을 드래그해 위치 변경';

  @override
  String get layerParentLabel => '부모 레이어';

  @override
  String get layerParentNone => '없음';

  @override
  String get boneSheetTitle => '본';

  @override
  String get boneAddJoint => '관절 추가';

  @override
  String get boneDeleteJoint => '관절 삭제';

  @override
  String get boneAssignLayer => '움직일 레이어';

  @override
  String get boneNoLayer => '없음（제어용）';

  @override
  String get bonePoseKey => '이 프레임에 포즈 키';

  @override
  String get boneAngleLabel => '관절 각도';

  @override
  String get boneIkLabel => 'IK（끝을 당기기）';

  @override
  String get boneMeshLabel => '메시 변형';

  @override
  String get boneStiffnessLabel => '단단함';

  @override
  String get boneHint => '관절을 드래그해 배치. 새 관절은 선택한 관절의 자식이 됩니다';

  @override
  String get boneLengthLabel => '길이';

  @override
  String get layerPanelGroupTooltip => '그룹화';

  @override
  String get layerPanelShowSelectedTooltip => '선택한 레이어를 모두 표시';

  @override
  String get layerPanelHideSelectedTooltip => '선택한 레이어를 모두 숨기기';

  @override
  String get layerPanelGroupDefaultName => '새 그룹';

  @override
  String layerPanelGroupMembershipLabel(String name) {
    return '그룹: $name';
  }

  @override
  String get layerPanelGroupLeaveAction => '해제';

  @override
  String frameStripHoldDialogTitle(int n) {
    return 'F$n 유지 셀 수';
  }

  @override
  String get frameStripHoldMenuItem => '유지 셀 수';

  @override
  String get frameStripHoldShiftTitle => '뒤 프레임 밀기';

  @override
  String get frameStripHoldShiftSubtitle =>
      '늘리면 뒤 프레임을 뒤로 밀고, 줄이면 앞으로 당깁니다. 작품 길이가 바뀝니다.';

  @override
  String get frameStripHoldOverwriteTitle => '뒤 프레임 덮어쓰기';

  @override
  String get frameStripHoldOverwriteSubtitle =>
      '늘리면 뒤 프레임을 이 그림으로 바꿉니다. 작품 길이는 바뀌지 않습니다. 줄인 만큼은 빈 프레임이 됩니다.';

  @override
  String frameStripHeldCellLabel(int n) {
    return 'F$n의 그림을 유지하는 셀';
  }

  @override
  String get frameStripTimelineModeLabel => '타임라인';

  @override
  String get frameStripBulkAddTitle => '프레임 일괄 추가';

  @override
  String get frameStripBulkAddHint => '길게 눌러 여러 장 추가';

  @override
  String get frameStripBulkAddUnit => '장';

  @override
  String get progressDialogAdLoading => '광고 불러오는 중…';

  @override
  String get adMockPlaceholderLabel => '광고 배너(배치 검토용 목업)';

  @override
  String get adMediumRectangleMockPlaceholderLabel =>
      '중형 직사각형 광고(300×250 배치 검토용 목업)';

  @override
  String get houseAdPremiumTitle => 'NIARIM 프리미엄';

  @override
  String get houseAdPremiumSubtitle => '월 ¥550부터';

  @override
  String get houseAdPremiumCta => '혜택 보기';

  @override
  String get houseAdPremiumFeatures =>
      '광고 없음 · 엔드 마크 전환 · 톤 커브 · 최대 2시간 · 워터마크 · 자동 작업';

  @override
  String get houseAdYoutubeTitle => 'MIRANIMA 공식 YouTube';

  @override
  String get houseAdYoutubeSubtitle => '@MIRANIMA_App｜작례와 공식 PV';

  @override
  String get houseAdYoutubeCta => '영상 보기';

  @override
  String get houseAdXTitle => 'MIRANIMA 공식 X';

  @override
  String get houseAdXSubtitle => '최신 정보와 공지';

  @override
  String get houseAdXCta => '최신 정보 보기';

  @override
  String get houseAdTiktokTitle => 'MIRANIMA 공식 TikTok';

  @override
  String get houseAdTiktokSubtitle => '짧은 작례 영상';

  @override
  String get houseAdTiktokCta => '작품 보기';

  @override
  String get houseAdInstagramTitle => 'MIRANIMA 공식 Instagram';

  @override
  String get houseAdInstagramSubtitle => '작품과 제작 과정';

  @override
  String get houseAdInstagramCta => '작품 보기';

  @override
  String get houseAdNiarimHpTitle => 'NIARIM 공식 사이트';

  @override
  String get houseAdNiarimHpSubtitle => 'niarim.miranima-studio.com｜기능 소개';

  @override
  String get houseAdHpCta => '공식 사이트로';

  @override
  String get houseAdMiranimaHpTitle => 'MIRANIMA 공식 사이트';

  @override
  String get houseAdMiranimaHpSubtitle => 'miranima-studio.com｜개발사에 대해';

  @override
  String get progressDialogTipLabel => '팁';

  @override
  String get progressDialogPreviousTip => '이전 팁';

  @override
  String get progressDialogNextTip => '다음 팁';

  @override
  String get legalLastUpdated => '최종 업데이트: 2026년 12월 17일';

  @override
  String get legalConsentTitle => '이용약관 및 개인정보처리방침';

  @override
  String get legalConsentBody =>
      '프리미엄 구매, Google 계정 로그인, 작품 광장 게시 전에는 이용약관과 개인정보처리방침에 대한 동의가 필요합니다. 동의한 버전과 일시는 이 단말기에 기록됩니다.';

  @override
  String get legalConsentReadTerms => '이용약관 읽기';

  @override
  String get legalConsentReadPrivacy => '개인정보처리방침 읽기';

  @override
  String get legalConsentAgree => '동의하고 계속';

  @override
  String get premiumAutoRenewNote =>
      '월간·연간 플랜은 해지할 때까지 자동으로 갱신됩니다. 해지는 Google Play의 “결제 및 정기 결제”에서 언제든지 할 수 있습니다.';

  @override
  String get licenseTermsArt1Title => '제1조(적용)';

  @override
  String get licenseTermsArt1Body =>
      '본 이용약관(이하 “본 약관”이라 합니다)은 본 앱 “NIARIM”(이하 “본 앱”이라 합니다)의 이용 조건을 정하는 것입니다. 사용자는 본 약관에 동의한 후 본 앱을 이용하는 것으로 합니다. 본 앱을 이용함으로써 본 약관에 동의한 것으로 간주합니다. 또한 프리미엄 기능의 구매, Google 계정 로그인 및 작품 광장 게시 전에는 본 앱에서 본 약관과 개인정보처리방침에 대한 동의를 확인하고, 동의한 버전과 일시를 단말기에 기록합니다.';

  @override
  String get licenseTermsArt2Title => '제2조(이용 자격·지원 환경)';

  @override
  String get licenseTermsArt2Body =>
      '1. 지원 OS 및 권장 운영 환경의 상세 내용은 각 배포 스토어 및 본 앱 내 표시에 따릅니다.\n2. 본 앱은 다양한 성능의 단말기에서도 쾌적하게 이용하실 수 있도록 노력하고 있으나, 단말기의 성능·OS 버전·여유 용량·설정 등 이용 환경에 따라 일부 기능이 제한되거나 정상적으로 작동하지 않을 수 있습니다.\n3. 미성년자는 로그인·게시·유료 기능 이용 등 개인정보 제공을 수반하는 기능을 이용할 때 보호자 등 법정대리인의 동의를 얻어야 합니다.\n4. 본 앱은 Android판(Google Play)과 Windows판(Microsoft Store)으로 제공됩니다. 광고 표시 여부, 푸시 알림, 구매·해지 방법 등 이용 가능한 기능과 취급은 플랫폼에 따라 다를 수 있으며, 자세한 내용은 본 약관과 개인정보처리방침의 각 조항에 따릅니다.';

  @override
  String get licenseTermsArt3Title => '제3조(금지 사항)';

  @override
  String get licenseTermsArt3Body =>
      '사용자는 본 앱 이용 시 다음 행위를 해서는 안 됩니다.\n·법령 또는 공서양속에 위반하는 행위\n·본 앱, 개발자 또는 제3자의 저작권·상표권 등 지적재산권, 초상권, 프라이버시 기타 권리 또는 이익을 침해하는 행위\n·본 앱의 디컴파일, 디스어셈블, 리버스 엔지니어링 기타 해석을 목적으로 하는 행위(법령상 인정되는 경우는 제외)\n·본 앱의 부정한 개조, 복제 또는 재배포\n·본 앱 또는 그 제공 기반에 대한 부정 접속, 과도한 부하 기타 정상적인 제공을 방해하는 행위\n·기타 개발자가 합리적인 이유에 근거하여 부적절하다고 판단하는 행위\n\n작품 광장 게시, 태그 지정, 신고 기타 커뮤니티 기능 이용 시 다음 콘텐츠를 게시하거나 다음 행위를 해서는 안 됩니다.\n·아동 성적 착취·학대에 해당하는 콘텐츠, 아동을 성적 대상으로 묘사하거나 권유하는 콘텐츠, 미성년자에게 성적 접촉·만남·개인정보 제공을 권유하는 행위, 아동을 성적 대상으로 묘사하는 생성 AI 콘텐츠\n·성적으로 노골적인 콘텐츠\n·차별, 증오, 협박, 괴롭힘, 따돌림, 비방에 해당하는 콘텐츠 또는 행위\n·타인의 주소, 연락처, 식별자 기타 개인정보를 본인의 동의 없이 공개하는 등 프라이버시를 침해하는 콘텐츠 또는 행위\n·과도하게 폭력적인 콘텐츠\n·자해, 자살, 위험 행위 기타 위법·유해한 행위를 조장하거나 권유하는 콘텐츠 또는 행위\n·스팸, 사기, 사칭, 작품 내용과 무관한 광고·권유에 해당하는 콘텐츠 또는 행위\n개발자는 이에 해당하거나 해당할 우려가 있는 게시물, 태그 등에 대해 제12조 제5항에 따라 비공개, 삭제, 게시 정지 기타 필요한 조치를 취할 수 있습니다.';

  @override
  String get licenseTermsArt4Title => '제4조(제작 콘텐츠의 권리)';

  @override
  String get licenseTermsArt4Body =>
      '1. 사용자가 본 앱을 이용하여 제작한 일러스트·애니메이션 등의 콘텐츠(프로젝트 데이터·내보낸 이미지·동영상 등을 포함합니다. 이하 “제작 콘텐츠”라 합니다)에 관한 저작권 기타 권리는, 법령상 인정되는 범위 내에서 해당 콘텐츠에 대해 권리를 가진 사용자 또는 제3자에게 귀속됩니다.\n2. 본 앱은 제작 콘텐츠를 개발자의 서버로 전송·수집·동기화하는 기능을 제공하지 않습니다. 프로젝트 데이터는 원칙적으로 사용자의 단말기 내에만 저장됩니다. (작품 광장에 게시하는 경우에도 동영상 파일 자체는 사용자 본인의 Google 계정을 통해 YouTube로 전송되며, 개발자의 서버로는 전송되지 않습니다. 개발자의 서버에서 관리하는 것은 게시 작품을 식별·표시하기 위한 정보(YouTube 동영상 ID, 제목, 통계 정보, 신고 정보 등) 및 NIARIM User ID입니다. 자세한 내용은 제12조를 참조하십시오.)\n3. 무료판·프리미엄판 중 어느 것을 이용하여 제작한 경우라도, 본 앱의 이용 요금이나 에디션을 이유로 개발자가 제작 콘텐츠의 상업적 이용을 제한하는 일은 없습니다(무료판·프리미엄판의 차이는 엔드마크 표시나 내보내기 시간 상한 등 기능 면에 한정됩니다).\n4. 전항에도 불구하고, 사용자가 본 앱에 추가한 폰트·이미지·소재 등 제3자가 권리를 가진 것에 대해서는 각각의 이용 조건(제5조)에 따라야 합니다.';

  @override
  String get licenseTermsArt5Title => '제5조(내장 폰트·추가 소재에 관하여)';

  @override
  String get licenseTermsArt5Body =>
      '1. 본 앱에 내장된 폰트 기타 소재는 본 화면 “사용 폰트에 대하여”에 기재된 각 라이선스 조건에 따라 이용되고 있습니다.\n2. 사용자가 본 앱에 추가 등록·불러오기한 폰트, 이미지, 스크린톤, 스탬프 등 소재의 권리 관계에 대해서는 사용자 본인의 책임하에 필요한 권리 또는 허락을 취득한 후 적법하게 이용해 주십시오.\n3. 사용자의 제3자 소재 이용에 기인하여 제3자와의 사이에 분쟁 등이 발생한 경우, 손해배상에 대해서는 제10조에 따릅니다.';

  @override
  String get licenseTermsArt6Title => '제6조(프리미엄 기능·결제)';

  @override
  String get licenseTermsArt6Body =>
      '1. 본 앱에는 무료로 이용할 수 있는 기능 외에, 앱 내 결제(월간 플랜, 연간 플랜 기타 프리미엄 플랜)를 통해 이용 가능한 프리미엄 기능이 있습니다.\n2. 프리미엄 기능의 가격, 제공 내용, 구매 방법 기타 조건은 구매 시점의 본 앱 내 또는 배포 스토어의 표시에 따릅니다. (예: 월 550엔(세금 포함)·연 5,500엔(세금 포함). 구매 확정 화면의 표시가 우선합니다.)\n3. 월간 플랜·연간 플랜은 정기 결제입니다. 사용자가 해지하지 않는 한 각 기간이 끝날 때 같은 기간으로 자동 갱신되며, 갱신 시점의 요금이 배포 스토어를 통해 청구됩니다.\n4. 정기 결제의 해지는 구매한 플랫폼에서 합니다. Google Play에서 구매한 경우에는 Google Play 앱의 “결제 및 정기 결제”의 “정기 결제”에서 언제든지 해지할 수 있습니다. Microsoft Store에서 구매한 경우에는 Microsoft 계정의 “서비스 및 구독”(https://account.microsoft.com/services)에서 언제든지 해지할 수 있습니다. 어느 경우든 해지하면 다음 갱신부터 청구되지 않으며, 이미 결제한 기간이 끝날 때까지 프리미엄 기능을 이용할 수 있습니다. 본 앱을 삭제(제거)해도 정기 결제는 해지되지 않습니다. 해지 기한은 다음 갱신 일시까지입니다. 구매 완료 후 즉시 유효해집니다. 프리미엄 기능은 구매한 플랫폼이 아니라 동일한 NIARIM 계정에 연결되며, Android판과 Windows판에서 공통으로 이용할 수 있습니다. 구매·해지·환불·만료의 반영에는 플랫폼과 확인 시점에 따라 최대 7일이 걸릴 수 있습니다.\n5. 구매 후 취소·환불 기타 결제에 관한 사항에는 구매한 플랫폼(Google Play에서 구매한 경우에는 Google Play, Microsoft Store에서 구매한 경우에는 Microsoft Store)의 규정과 법령이 적용됩니다. 환불이나 만료가 확인되면 프리미엄 기능은 다음 확인 시점에 중지되며, 다른 플랫폼에서는 반영될 때까지 최대 7일간 남아 있을 수 있습니다.\n6. 개발자는 법령 개정, 기술상의 필요성, 본 앱의 개선 기타 합리적인 사유에 의해 프리미엄 기능의 내용을 변경할 수 있습니다. 중요한 변경을 하는 경우에는 가능한 한 사전에 본 앱 내 기타 적절한 방법으로 안내합니다.\n7. 오팔은 로그인 보너스, 미션, 대상 광고 시청 기타 개발자가 정하는 방법으로 무상 지급되는 특전 교환용 포인트입니다. 구매할 수 없으며, 통화·금전채권·선불식 지급수단이 아니고, 현금화·환불·현금 등과의 교환은 할 수 없습니다. 참고 환율을 표시하는 경우에도 현금 가치를 보장하지 않습니다.\n8. 오팔은 지급받은 계정에서만 사용할 수 있으며, 양도·대여·매매·담보 설정은 할 수 없습니다. 계정 삭제, 연동 해제, 서비스 종료, 부정 취득·오지급의 경우에는 소멸·취소·차감될 수 있습니다.\n9. 교환에 필요한 오팔 수와 특전의 내용·기간은 교환 화면의 표시에 따릅니다. 교환 완료 후의 취소·반환은 법령상 필요한 경우 또는 개발자의 책임 있는 사유가 있는 경우를 제외하고 하지 않습니다.\n10. 지급 조건·교환 조건을 변경하는 경우에는 사전에 고지하고, 보유 오팔의 취급을 명시합니다.\n일본 특정상거래법에 따른 표기는 공식 사이트의 “일본 특정상거래법에 따른 표기” 페이지를 참조해 주십시오.';

  @override
  String get licenseTermsArt7Title => '제7조(광고 표시)';

  @override
  String get licenseTermsArt7Body =>
      '1. 무료판에서는 광고가 표시되는 환경(Android판 등)에서 제3자 광고 배포 서비스를 통한 광고가 표시될 수 있습니다. Windows판에서는 현재 광고를 표시하지 않습니다.\n2. 광고 배포 사업자에 의한 정보의 취득·이용 기타 취급에 대해서는 각 광고 배포 사업자의 개인정보처리방침이 적용됩니다.\n3. 장래에 Windows판 등 현재 광고를 표시하지 않는 환경에 광고를 추가하는 경우에는, 추가하기 전에 개인정보처리방침 등을 업데이트하고 본 앱 내 기타 적절한 방법으로 안내합니다.';

  @override
  String get licenseTermsArt8Title => '제8조(정보의 취급)';

  @override
  String get licenseTermsArt8Body =>
      '1. 본 앱은 사용자가 제작한 일러스트·애니메이션 등의 콘텐츠 및 프로젝트 데이터를 개발자의 서버로 전송·수집하는 기능을 제공하지 않습니다. 이들은 원칙적으로 사용자의 단말기 내에만 저장되며, 개발자는 이를 스스로 저장하는 기능을 가지고 있지 않으므로 개발자 측에서의 보관 기간이라는 개념 자체가 존재하지 않습니다.\n2. 본 앱이 포함하는 제3자 서비스(광고 배포·앱 내 결제 등)에 의한 정보 취득 기타 사용자 정보의 취급에 관해서는 별도로 정하는 “개인정보처리방침”의 규정에 따릅니다.\n3. 본 앱을 삭제(언인스톨)한 경우, 단말기 내에 저장된 데이터(프로젝트, 설정, 추가한 폰트 등)는 삭제됩니다.';

  @override
  String get licenseTermsArt9Title => '제9조(제공의 중지·변경·종료)';

  @override
  String get licenseTermsArt9Body =>
      '1. 개발자는 본 앱의 유지보수·업데이트·수정을 실시하는 경우, 제공 기반에 장애가 발생한 경우 기타 부득이한 사정이 있는 경우, 본 앱의 전부 또는 일부의 제공을 일시적으로 중지할 수 있습니다.\n2. 개발자는 필요에 따라 본 앱의 내용을 변경하거나 본 앱의 제공을 종료할 수 있습니다.\n3. 전 2항의 경우, 긴급한 경우를 제외하고 가능한 한 사전에 본 앱 내 기타 적절한 방법으로 고지합니다.\n4. 본 조에 근거한 변경·중지·종료로 인해 사용자에게 발생한 손해의 배상에 대해서는 제10조에 따릅니다.';

  @override
  String get licenseTermsArt10Title => '제10조(면책 사항)';

  @override
  String get licenseTermsArt10Body =>
      '1. 개발자는 본 앱에 대해 사실상 또는 법률상의 하자(안전성·신뢰성·정확성·완전성·특정 목적에의 적합성·버그나 결함이 없음 등을 포함합니다)가 없음을 보증하지 않습니다.\n2. 사용자는 본 앱을 자기 책임하에 이용하는 것으로 합니다. 단말기 고장·오조작·OS 업데이트 기타 사정으로 데이터가 소실될 수 있으므로, 제작 중인 데이터에 대해서는 내보내기·공유 기능 등을 이용한 정기적인 백업을 권장합니다.\n3. 개발자의 고의 또는 중대한 과실로 사용자에게 손해가 발생한 경우, 개발자는 그 손해를 배상합니다.\n4. 개발자의 경과실(중대한 과실을 제외한 과실을 말합니다)로 사용자에게 손해가 발생한 경우, 개발자는 사용자에게 실제로 발생한 직접적이고 통상적인 손해에 한하여 배상합니다.';

  @override
  String get licenseTermsArt11Title => '제11조(본 약관의 변경)';

  @override
  String get licenseTermsArt11Body =>
      '1. 개발자는 법령 개정, 본 앱 내용의 변경 기타 필요하다고 판단한 경우, 본 약관을 변경할 수 있습니다.\n2. 본 약관을 변경하는 경우, 변경 내용 및 효력 발생일을 본 앱 내 기타 적절한 방법으로 사전에 고지합니다.\n3. 변경 후의 본 약관은 법령상 인정되는 범위 내에서 전항의 효력 발생일부터 적용됩니다.\n4. 본 약관의 변경은, 변경이 이용자의 일반적 이익에 부합하는 경우, 또는 계약의 목적에 반하지 않고 변경의 필요성, 변경 후 내용의 상당성 기타 변경에 관한 사정에 비추어 합리적인 경우에 실시합니다(일본 민법 제548조의4).\n5. 변경 내용 및 효력 발생일은 효력 발생일 전에 본 앱 내 기타 적절한 방법으로 주지합니다. 이미 지불한 프리미엄 기간 중에 이용자에게 불이익이 되는 변경은 해당 기간 종료 후부터 적용하거나 해지 기회를 제공합니다.';

  @override
  String get licenseTermsArt12Title => '제12조(작품 광장: 커뮤니티 게시 기능)';

  @override
  String get licenseTermsArt12Body =>
      '1. 본 앱은 사용자가 제작한 애니메이션 작품을 사용자 본인의 Google 계정을 통해 YouTube에 게시하고, “작품 광장”에서 공개·열람할 수 있는 기능(이하 “본 커뮤니티 기능”이라 합니다)을 선택 기능으로 제공합니다. 작품의 열람·제작 자체는 본 커뮤니티 기능을 이용하지 않아도 가능합니다.\n2. 게시된 동영상 파일 자체는 YouTube상에 저장되며, 개발자의 서버에는 저장되지 않습니다. 한편 게시 작품의 식별·표시에 필요한 정보(YouTube 동영상 ID, 제목, 통계 정보, 신고 정보 등) 및 게시·신고·차단 기능 이용 시 발급되는 NIARIM User ID(Google 계정과는 별도로 본 앱 내부에서 발급하는 식별자)는 개발자의 서버에서 관리합니다.\n3. 본 커뮤니티 기능 중 작품 게시, 신고 및 사용자 차단에는 Google 계정을 통한 로그인이 필요합니다.\n4. 게시할 수 있는 작품 수에는 1일당 상한이 있습니다(무료 회원·프리미엄 회원에 따라 상한이 다릅니다). 해당 상한은 운영상의 사정에 따라 변경될 수 있습니다.\n5. 사용자는 다른 사용자가 게시한 작품 중 법령 또는 공서양속에 위반하거나 제3조 각호에 해당할 우려가 있다고 판단되는 작품에 대해, 본 앱 내 신고 기능을 통해 개발자에게 신고할 수 있습니다. 개발자는 신고 내용을 확인한 후, 합리적인 이유에 근거하여 해당 작품을 목록에서 비공개 처리하는 등 필요한 조치를 취할 수 있습니다. 허위 신고 또는 신고 기능의 남용은 금지됩니다. 신고가 여러 건 접수된 작품이나 중대한 위반의 우려가 있는 작품은 확인이 끝날 때까지 일시적으로 비공개 처리될 수 있습니다. 개발자는 본 약관에 위반되는 게시를 반복한 사용자의 작품 광장 게시를 정지할 수 있습니다. 이러한 조치에 대한 이의는 문의 양식 또는 이메일(support@miranima-studio.com)로 접수합니다.\n6. 사용자가 게시물을 비공개로 하거나 본 앱에서 Google 계정 연동을 해제하더라도, 해당 게시물에 대응하는 YouTube 동영상은 삭제되지 않습니다. YouTube상의 동영상 삭제 등은 사용자가 YouTube에서 하는 것으로 합니다. 또한 YouTube 측에서 동영상이 비공개 또는 삭제된 경우, 해당 작품은 작품 광장에서도 표시되지 않게 됩니다.\n7. 본 커뮤니티 기능의 이용에는 본 약관에 더하여 YouTube의 이용약관 및 커뮤니티 가이드라인이 적용됩니다.\n8. 사용자는 다른 사용자를 팔로우할 수 있으며, 다른 사용자의 작품을 북마크 또는 추천할 수 있습니다. 팔로잉 목록, 팔로워 목록, 북마크한 작품 목록은 본인만 볼 수 있습니다. 다른 사용자에게는 팔로잉 수와 팔로워 수만 표시합니다. 팔로우, 북마크 또는 추천를 해도 상대방에게 해당 작업에 대한 개별 알림이 전송되지 않습니다.\n9. 작품에 부여하는 태그는 게시자 이외의 사용자도 추가·삭제할 수 있습니다. 게시자는 자신의 작품의 태그를 잠가 다른 사용자에 의한 편집을 금지할 수 있습니다. 사용자는 타인을 비방하는 태그, 작품의 내용과 무관한 태그 기타 부적절한 태그를 부여해서는 안 됩니다. 개발자는 부적절한 태그를 삭제할 수 있습니다.\n10. 개발자는 본인의 작품 게시·공개, 미션 달성 등에 관한 알림을 본 앱의 알림 목록에 표시합니다. 푸시 알림을 지원하는 환경(Android판 등)에서 기기 알림을 허용한 경우 푸시 알림이 전송될 수 있으며, 본 앱 또는 기기의 설정에서 끌 수 있습니다. Windows판에서는 푸시 알림을 전송하지 않습니다.\n11. 사용자는 본 커뮤니티 기능을 다른 사용자에 대한 괴롭힘, 광고·권유 기타 본래의 목적(작품의 공개와 열람)에서 벗어나는 목적으로 이용해서는 안 됩니다. 숨기기는 숨기기를 한 사용자 본인의 화면에만 적용됩니다. 차단하면 작품 광장에 로그인한 상태에서 서로의 게시물이 표시되지 않습니다. 두 작업 모두 상대에게 알림을 보내지 않습니다.\n12. 게시 콘텐츠의 권리는 게시자·정당한 권리자에게 귀속하며 양도되지 않습니다. 게시함으로써 게시자는 개발자에게 작품 광장 운영에 필요한 범위(표시·검색·랭킹·추천·썸네일 생성·캐시·신고 대응·모더레이션·법령 대응, 표시 형식에 맞추는 리사이즈 등 기술적 변경)에서 무상·비독점적으로 이용할 것을 허락합니다. 홍보 목적의 이용은 원칙적으로 사전 동의를 얻습니다. 다른 사용자의 열람·북마크·추천·공유 링크 작성도 허락하지만, 복제·재게시·판매는 포함하지 않습니다. 게시자는 게시에 필요한 권리·허락을 보유함을 표명하고 보증합니다. 게시를 비공개로 하거나 게재를 종료한 경우 허락은 장래를 향해 종료합니다(법령·신고·장애 대응을 위한 보유는 제외합니다).\n13. 생성 AI로 생성한 영상·이미지·음성·음악·소재 등을 주요 표현 요소에 사용한 경우에는 정해진 방법으로 신고해야 하며, 허위 신고를 해서는 안 됩니다. 신고의 오류에 대해서는 정정·표시 추가·랭킹 제외·비공개 등의 조치를, 고의 또는 반복되는 위반에 대해서는 게시 정지 등의 조치를 취할 수 있습니다. 신고는 게시자 본인의 신고를 기준으로 하며, 근거 없이 타인의 작품을 생성 AI 작품이라고 단정하는 태그 등은 금지합니다. 타인의 목소리·얼굴 등을 모방하여 본인 또는 공식으로 오인시키는 게시도 금지합니다.\n14. 사칭(타인·공식·개발자의 대리인을 가장하는 행위), 타인 계정의 사용·계정의 양도·대여, 봇·복수 계정·구매 등에 의한 랭킹·추천·통계의 부정 조작, 작품 광장 데이터의 무단 대량 취득을 금지합니다.\n15. 권리 침해 등의 신청은 문의 양식 또는 support@miranima-studio.com으로 접수합니다. 대상 작품, 권리의 내용, 침해 부분, 신청자의 연락처 등의 제공을 요청할 수 있습니다. 확인 후 비공개·태그 삭제·게시 정지 등의 조치를 취하고, 신청자에게 원칙적으로 7일 이내에 결과 또는 조치를 취하지 않는 이유를 통지하도록 노력합니다. 게시자는 조치에 대해 이의를 제기할 수 있습니다. 이러한 조치는 작품 광장상의 표시 등에 관한 것으로, YouTube 본체의 동영상 삭제가 아닙니다. 허위 신청에 의한 남용은 금지합니다.\n16. 발신자 정보는 법령에 근거한 경우, 법원의 명령이 있는 경우, 공공기관의 적법한 요청이 있는 경우 또는 본인의 동의가 있는 경우를 제외하고 공개하지 않습니다. 정보유통플랫폼대처법 등에 근거한 공개 청구는 법령의 절차와 게시자에 대한 의견 조회에 따라 판단합니다. 보유하지 않은 정보는 공개할 수 없습니다.';

  @override
  String get licenseTermsArt13Title => '제13조(준거법·재판관할)';

  @override
  String get licenseTermsArt13Body =>
      '1. 본 약관의 해석에 있어서는 일본법을 준거법으로 합니다.\n2. 본 앱에 관하여 분쟁이 발생한 경우에는 개발자의 소재지를 관할하는 법원 또는 사용자의 주소지를 관할하는 법원(소송가액에 따라 지방재판소 또는 간이재판소)을 제1심의 관할 법원으로 합니다.';

  @override
  String get privacyPolicyArt1Title => '제1조(본 정책의 위치)';

  @override
  String get privacyPolicyArt1Body =>
      '본 개인정보처리방침(이하 “본 방침”이라 합니다)은 본 앱 “NIARIM”(이하 “본 앱”이라 합니다)에서의 정보 취급에 대해 정하는 것입니다. 본 방침에서 “개발자”란 본 앱의 제공자를 말합니다. 개발자는 Mizuki Nakura입니다. 개발자의 주소는 제9조의 창구로 요청하시면 지체 없이 알려 드립니다. 본 앱의 전반적인 이용 조건에 대해서는 별도로 “이용약관·라이선스” 화면을 확인해 주십시오.';

  @override
  String get privacyPolicyArt2Title => '제2조(본 앱이 취득하지 않는 데이터)';

  @override
  String get privacyPolicyArt2Body =>
      '본 앱은 사용자가 제작한 일러스트·애니메이션 등의 콘텐츠(프로젝트 데이터·내보낸 이미지·동영상 등을 포함합니다. 이하 동일합니다)를 개발자의 서버로 전송·수집·저장하는 기능을 제공하지 않습니다. 이들 데이터는 원칙적으로 사용자의 단말기 내에만 저장됩니다(클라우드 동기화 기능은 탑재되어 있지 않습니다). 개발자는 이러한 콘텐츠를 스스로 저장하는 기능을 가지고 있지 않으므로, 개발자 측에서의 보관 기간이라는 개념 자체가 존재하지 않습니다. 단말기 내에 저장된 데이터는 본 앱의 삭제 기능을 통해 언제든지 삭제할 수 있으며, 앱을 삭제(언인스톨)한 경우에는 프로젝트·설정·추가한 폰트 등의 데이터도 함께 삭제됩니다(작품 광장에 게시하는 경우에도 동영상 파일 자체는 사용자 본인의 Google 계정을 통해 YouTube로 전송되며, 개발자의 서버로는 전송되지 않습니다. 개발자의 서버에서 관리하는 것은 게시 작품을 식별·표시하기 위한 정보(YouTube 동영상 ID, 제목, 통계 정보, 게시 일시, 태그 등) 및 NIARIM User ID입니다. 자세한 내용은 제7조 및 이용약관 제12조를 참조하십시오.)';

  @override
  String get privacyPolicyArt2AiTrainingClause =>
      '개발자는 사용자가 제작하거나 게시한 콘텐츠, 프로젝트 데이터 및 기타 제작 데이터를 생성형 AI 모델 또는 기타 머신러닝 모델의 학습 데이터로 사용하지 않습니다.';

  @override
  String get privacyPolicyArt3Title => '제3조(제3자 서비스에 의한 정보 취득)';

  @override
  String get privacyPolicyArt3Body =>
      '본 앱은 다음의 제3자 서비스를 포함하고 있으며, 각 서비스 제공자가 서비스 제공에 필요한 범위 내에서 정보를 취득할 수 있습니다. 본 앱의 개발자는 이러한 정보를 독자적으로 취득·보관하는 기능을 구현하고 있지 않습니다(각 서비스가 취득한 정보의 관리는 해당 서비스 제공자의 개인정보처리방침에 따릅니다). 다만 프리미엄 구매 확인을 위해 개발자의 서버에 저장하는 정보에 대해서는 제7조에 나타냅니다.\n\n【광고 배포(Google AdMob)】\n이 항목은 광고를 표시하는 Android판 등에만 적용됩니다. Windows판에서는 광고를 표시하지 않으며 광고 식별자(Microsoft Advertising ID 포함)를 취득하지 않습니다.\n무료판에서는 Google AdMob을 통해 광고를 배포하고 있습니다. 광고 배포, 효과 측정, 부정 방지 등의 목적으로 광고 식별자(Advertising ID) 기타 단말기 정보가 Google 또는 그 관계사에 의해 취득·이용될 수 있습니다. 취득·이용의 상세 내용은 Google 개인정보처리방침(https://policies.google.com/privacy)을 확인해 주십시오. 단말기 설정(Android 설정 앱의 “개인정보 보호” 등)에서 광고 식별자 재설정이나 맞춤형 광고 비활성화가 가능합니다. 유럽경제지역(EEA)·영국·스위스에 거주 중이신 경우, 실행 시 등에 표시되는 동의 양식에서 광고 맞춤화에 관한 동의 설정을 선택할 수 있습니다. 설정은 언제든지 본 화면 하단의 “광고 동의 설정 변경” 버튼에서 변경할 수 있습니다.\n\nGoogle Mobile Ads SDK는 광고 제공·효과 측정·분석·부정 방지를 위해 IP 주소(대략적인 위치 추정에 사용될 수 있음), 앱 이용 상호작용(앱 실행·탭·동영상 시청 등), 진단 정보(크래시 로그·앱 시작 시간·응답 정지 비율·전력 사용량 등), 단말기 또는 계정 식별자(Advertising ID와 App Set ID, 해당하는 경우 단말기에 로그인된 계정과 관련된 기타 식별자)를 자동으로 수집하고 공유할 수 있습니다. 이 정보는 전송 중 TLS로 암호화됩니다. 광고 개인화는 위 동의 양식에서 선택한 설정을 따릅니다.\n\n【앱 내 결제(Google Play Billing)】\n이 항목은 Android판 등에서 Google Play로 프리미엄 기능을 구매하는 경우에 적용됩니다.\n프리미엄 기능의 구매는 Google Play의 결제 시스템을 통해 이루어집니다. 신용카드 번호 등의 결제 정보는 개발자 측이 직접 취득·보유하는 일은 없습니다. 결제에 관한 정보의 취급은 Google Play의 규정에 따릅니다.\n\n【앱 내 결제(Microsoft Store)】\nWindows판에서 프리미엄 기능을 구매하는 경우에는 Microsoft Store의 결제 시스템을 통해 이루어지며, 구매·청구에 관한 정보는 Microsoft가 처리합니다. 신용카드 번호 등 결제 정보를 개발자가 직접 취득·보유하지 않습니다. 구매 확인을 위해 개발자의 서버는 Microsoft의 서비스에 구매 상태를 조회합니다. 개발자는 Microsoft가 발급하는 Store ID key 자체를 저장하지 않고, 구매 아이템 식별자의 SHA-256 해시값, 상품 ID, 만료일, 검증·확인 시각, 그리고 그 구매가 연결되는 NIARIM 계정의 기록만을 저장합니다(제7조). 이는 프리미엄 기능의 확인, 부정 이용 방지, Android판과 Windows판에서 프리미엄을 공통으로 이용할 수 있게 하기 위해 사용합니다. Microsoft에 의한 정보 취급은 Microsoft 개인정보처리방침(https://privacy.microsoft.com/privacystatement)에 따릅니다.\n\n【Google 계정 로그인(Google Sign-In)】\n작품 광장·오팔·프리미엄 구매 확인을 이용할 때에 한하여 Google 계정으로 로그인합니다. 로그인 시 Google이 본 앱에 계정 식별자·이메일 주소·표시 이름 등을 포함한 본인 확인 정보를 전달합니다. 개발자의 서버는 이 정보를 본인 확인과 NIARIM User ID(제7조)의 발급·대조에만 사용하며, 표시 이름은 서버에 저장하지 않습니다. 이메일 주소는 운영 관련 알림(신고 확인 결과, 작품 비공개나 게시 정지 등)을 앱 내 알림과 이메일로 보내기 위해서만 저장하며, 계정 삭제와 함께 삭제합니다.로그인 상태를 유지하기 위해 본 앱은 마지막으로 로그인한 계정의 식별자·이메일 주소·표시 이름과 개발자 서버가 발급하는 세션 토큰을 기기 내 보안 저장 영역에 보관하고, 앱 시작 시 로그인 상태를 복원합니다. 로그아웃하면 기기에 보관한 이 정보를 삭제하고 서버 측 세션도 무효화합니다(제7조 참조).\n\n【YouTube(YouTube API 서비스)】\n작품 광장은 YouTube API 서비스를 이용합니다. 작품을 게시할 때 본 앱은 사용자가 Google 계정에서 허가한 권한으로 동영상을 사용자 본인의 YouTube 채널에 업로드하고, 채널 이름과 아이콘을 가져옵니다. 게시한 후 “작품 관리”에서 동영상 설정(제목·설명·공개 범위·공개 일시·알릴 사항·썸네일)을 변경할 때에는 사용자가 허가한 권한으로 해당 동영상의 설정을 읽고 변경합니다. 변경 후에는 작품 광장에 반영하기 위해 개발자의 서버가 그 허가로 동영상의 공개 상태를 1회 읽습니다(허가 정보는 저장하지 않습니다). 게시한 동영상은 YouTube 서비스 약관(https://www.youtube.com/t/terms)과 Google 개인정보처리방침(https://policies.google.com/privacy)에 따라 취급됩니다. 본 앱에 대한 허가는 Google 보안 설정 페이지(https://security.google.com/settings/security/permissions)에서 언제든지 취소할 수 있습니다.\n\n【푸시 알림(Firebase Cloud Messaging)】\n이 항목은 Android판에만 적용됩니다. Windows판에서는 Firebase Cloud Messaging을 초기화하지 않으며 푸시 알림 식별자(알림 토큰 등)를 발급·등록하지 않습니다. 알림은 앱 내 알림 목록에서 확인할 수 있습니다.\nFirebase Cloud Messaging(FCM) 및 Firebase Installations SDK는 알림 설정과 관계없이 Firebase 서비스 제공·유지·개선을 위해 앱 버전을 자동 수집하고 앱 설치별 Firebase Installation ID(FID)를 생성하며 Firebase 사용자 에이전트를 전송할 수 있습니다. Firebase 사용자 에이전트에는 OS 버전, 기기 이름·모델·브랜드·폼팩터, 앱 설치 출처, 앱에서 사용하는 Firebase SDK의 이름과 버전 등이 포함될 수 있습니다. FID는 앱 설치를 식별하며 개인이나 물리적 기기를 고유하게 식별하지 않습니다. Google은 Firebase 서비스 제공·유지·개선을 위해 Firebase 사용자 에이전트를 내부적으로 사용하며 사용자 ID 또는 기기 ID와 연결하지 않습니다. Firebase는 이 정보를 HTTPS로 전송 중 암호화합니다. 이와 별도로 FCM 알림 토큰은 사용자가 Google 계정으로 로그인하고 작품 광장 알림을 활성화한 경우에만 발급되어 개발자 서버에 등록됩니다. 로그인 상태에서 알림을 끄면 앱은 서버에 토큰 삭제를 요청합니다. 로그아웃하면 앱은 FCM 자동 초기화를 중지하고 기기 내 토큰을 삭제합니다. 로그아웃 후 서버에 남은 토큰 기록은 FCM이 토큰을 무효로 판정한 전송 시 삭제되거나 마지막 등록 후 180일이 지나면 자동 만료됩니다.\n\n【개발자의 서버(Amazon Web Services)】\n작품 광장·오팔·프리미엄 구매 확인과 문의(제9조 제4항) 저장에 사용하는 개발자의 서버는 Amazon Web Services, Inc.가 제공하는 클라우드(일본 도쿄 리전)에서 운용합니다.\n\n【추가 글꼴 다운로드(GitHub)】\n설정 화면의 “폰트 관리”에서 추가 글꼴을 다운로드하는 조작을 한 경우에 한하여, 글꼴 파일의 배포처인 GitHub(GitHub, Inc.)의 서버로 통신이 발생합니다. 이 통신은 사용자가 다운로드를 선택했을 때에만 이루어지며, 앱 실행 시나 통상적인 이용 중에는 발생하지 않습니다. 전송되는 것은 통신에 필요한 정보(IP 주소, 요청하는 글꼴 파일의 지정 등)뿐이며, 작품 데이터나 사용자를 특정할 수 있는 정보를 전송하는 일은 없습니다. 취득된 정보의 취급은 GitHub의 개인정보 보호 정책(https://docs.github.com/site-policy/privacy-policies/github-privacy-statement)을 따릅니다.\n\n【크래시 분석·이용 현황 분석】\n본 앱은 현시점에서 크래시 분석·이용 현황 분석을 목적으로 한 SDK를 포함하고 있지 않습니다. 향후 이러한 서비스를 도입할 경우, 본 방침을 갱신하고 본 앱 내에서 고지합니다.\n\n\n신고 내용과 신고된 작품의 공개 정보(제목·설명·태그·썸네일·게시자명)는 확인 보조를 위해 Meta Platforms, Inc.(미국)의 Muse로 보낼 수 있습니다(신고한 사람을 특정하는 정보는 보내지 않습니다). 개발자는 위탁처를 필요하고 적절하게 감독합니다.\n\n\n신고 알림 메일의 발송, 문의의 발송 및 문의에 대한 회신을 위해 Resend, Inc.(미국)의 메일 발송 서비스를 이용합니다. 개발자는 위탁처를 필요하고 적절하게 감독합니다.\n\n\n공식 사이트와 문의 양식의 배포를 위해 Cloudflare, Inc.(미국)의 서비스를 이용합니다. 개발자는 위탁처를 필요하고 적절하게 감독합니다.';

  @override
  String get privacyPolicyArt4Title => '제4조(쿠키 등 추적 기술에 관하여)';

  @override
  String get privacyPolicyArt4Body =>
      '본 앱 자체는 쿠키를 사용하지 않지만, 제3조에 기재된 광고 배포 서비스(Google AdMob)가 광고 배포·효과 측정을 위해 이와 유사한 식별 기술(광고 식별자 등)을 사용할 수 있습니다. 단말기에서 외부로 전송되는 정보, 그 전송처 및 이용 목적은 제3조 및 제6조에 나타낸 바와 같습니다. 광고 식별자는 단말기 설정에서 재설정하거나 개인화 광고를 비활성화할 수 있습니다. 광고 식별자는 광고가 표시되는 환경(Android판 등)에서만 사용되며, Windows판에서는 사용하지 않습니다.';

  @override
  String get privacyPolicyArt5Title => '제5조(아동의 개인정보에 관하여)';

  @override
  String get privacyPolicyArt5Body =>
      '본 앱은 만 13세 미만(거주하시는 국가·지역의 법령이 이보다 높은 연령을 정하고 있는 경우에는 그 연령 미만, 예를 들어 한국에서는 만 14세 미만)의 아동을 주된 대상으로 하여 의도적으로 정보를 수집하는 것이 아닙니다. 보호자께서는 자녀가 본 앱을 이용할 때 필요에 따라 단말기 설정에서 맞춤형 광고 비활성화 등을 검토해 주시기 바랍니다. 13세 미만(거주 국가·지역의 법령이 이보다 높은 연령을 정한 경우에는 그 연령 미만) 아동의 개인정보를 취득한 사실이 확인된 경우에는 신속히 삭제합니다. 미성년자가 로그인·게시·구매 등 개인정보 제공을 수반하는 기능을 이용하는 경우에는 법정대리인의 동의를 얻어야 합니다. 보호자는 아동의 개인정보의 공개·삭제를 제9조의 창구에 청구할 수 있습니다.';

  @override
  String get privacyPolicyArt6Title => '제6조(정보의 국외 이전에 관하여)';

  @override
  String get privacyPolicyArt6Body =>
      '본 앱이 이용하는 다음 서비스의 제공자는 일본 밖의 사업자이며, 정보가 일본 밖의 서버에서 처리될 수 있습니다.\n·Google LLC(미국): Google AdMob, Google Play Billing, Google 계정 로그인, YouTube, Firebase Cloud Messaging\n·Microsoft Corporation(미국 등): Microsoft Store에서의 구매·청구 처리 및 프리미엄 구매 상태의 확인\n·Amazon Web Services, Inc.(미국): 개발자의 서버 운용(서버는 일본 도쿄 리전에 있습니다)\n·GitHub, Inc.(미국): 추가 글꼴 다운로드\n·Meta Platforms, Inc.(미국): 신고 내용과 신고된 작품의 공개 정보(제목·설명·태그·썸네일·게시자명)를 확인에 참고하기 위해 Muse에 보낼 수 있습니다(신고자를 특정하는 정보는 보내지 않습니다)\n·Resend, Inc.(미국): 신고 알림 메일 전송(신고 내용과 작품의 공개 정보) 및 문의 전송과 문의 답변 전송\n·Cloudflare, Inc.(미국): 공식 사이트와 문의 양식 배포\n미국의 개인정보 보호 제도는 일본 개인정보보호위원회가 공표하는 “외국의 개인정보 보호 제도 등에 관한 조사”에서 확인할 수 있습니다. 각 사업자는 각자의 개인정보처리방침에 따라 정보를 취급합니다.\n미국에는 포괄적인 연방 개인정보 보호법이 없으며, 분야별 법령이나 주법 등으로 규율되고 있습니다. 외국에 있는 제3자에게 개인정보를 제공하는 경우에는 일본 개인정보보호법 제28조에 근거하여 필요한 정보 제공과 본인의 동의 취득, 또는 같은 법의 기준에 적합한 체제 정비 등 상당 조치의 계속적인 확보를 실시하고, 본인의 요청에 따라 해당 조치에 관한 정보를 제공합니다.';

  @override
  String get privacyPolicyArt7Title => '제7조(작품 광장·오팔·프리미엄 구매 확인에서의 정보 취급)';

  @override
  String get privacyPolicyArt7Body =>
      '1. 본 앱은 사용자가 스스로의 의사로 Google 계정으로 로그인하여 “작품 광장” 기능(이용약관 제12조), 오팔(로그인 보너스·미션·혜택 교환) 또는 프리미엄 구매 확인을 이용하는 경우에 한하여, 다음 정보를 개발자의 서버에서 관리합니다.\n·게시 작품을 식별·표시하기 위한 정보(YouTube 동영상 ID, 제목, 통계 정보, 게시 일시, 태그 등)\n·로그인한 사용자에게 발급되는 NIARIM User ID(Google 계정과는 별도로 본 앱 내부에서 발급하는 식별자)\n·로그인 상태를 유지하기 위한 세션 기록(세션 토큰의 SHA-256 해시값, 발급된 앱의 종류(스마트폰 앱/Windows 앱), 발급 일시, 최종 이용 일시, 만료 일시. 세션은 발급 또는 연장 후 365일이 지나면 만료되며, 앱 이용에 따라 연장됩니다. 세션 토큰 자체는 서버에 저장하지 않습니다. 로그아웃하거나 계정을 삭제하면 세션을 무효화하고 삭제합니다)\n·연동한 YouTube 채널의 공개 정보(채널명, 채널 아이콘의 이미지 URL). 이는 게시자명·아이콘 표시에 사용하기 위해 개발자의 서버에 복제하여 보관합니다\n·신고 기능을 이용한 경우의 신고 내용 및 신고자의 NIARIM User ID\n·약관을 위반한 게시물에 대한 조치 기록(비공개로 한 작품 수, 게시 정지 상태)\n·차단한 상대방의 NIARIM User ID\n·팔로우한 상대방의 NIARIM User ID 및 팔로잉 수·팔로워 수\n·북마크한 작품의 ID 및 북마크한 일시\n·추천한 작품의 ID 및 추천한 일시\n·작품에 부여된 태그(제4항 참조)\n·푸시 알림을 활성화한 경우의 단말기 토큰(알림의 수신처를 특정하기 위한 식별자. 알림 전송에만 사용합니다)\n·프리미엄 구매를 확인하기 위한 정보(구매한 상품의 ID, 확인 결과와 만료일, 검증·확인 시각. Google Play에서 구매한 경우에는 Google Play가 발급하는 구매 토큰의 SHA-256 해시값, Microsoft Store에서 구매한 경우에는 Store ID key 자체가 아니라 구매 아이템 식별자의 SHA-256 해시값과 그 구매가 연결되는 NIARIM 계정의 기록)\n·오팔 잔액과 증감 내역, 로그인 보너스·미션의 달성과 수령 기록, 혜택 교환 기록\n·보상형 광고를 끝까지 시청했음을 확인한 기록(Google AdMob이 보내는 보상 확인의 거래 ID·보상량·일시)\n·보상형 광고의 국가별 단가를 판단하기 위해, 송신원 IP 주소에서 도출한 국가 코드(ISO)만을 보상 수신 기록에 저장합니다. IP 주소 자체는 저장하지 않습니다\n2. 게시된 동영상 파일 자체는 YouTube상에 저장되며, 개발자의 서버에는 저장되지 않습니다.\n3. 전 2항의 정보는 본 조 기능의 제공(로그인 상태 유지, 작품 목록 표시·랭킹·검색, 신고 대응, 게시 상한 관리, 팔로우·북마크·추천의 반영, 알림 전송, 프리미엄 구매 확인, 오팔의 지급·교환과 부정한 지급 방지 등) 목적 범위 내에서만 이용합니다. 개발자는 이러한 정보를 광고 배포 목적으로 제3자에게 제공하지 않습니다.\n4. 태그는 게시자 이외의 사용자도 추가·삭제할 수 있습니다(게시자는 자신의 작품의 태그를 잠가 편집을 금지할 수 있습니다). 태그는 작품 광장에서 공개되며, 누가 부여했는지는 표시되지 않습니다.\n5. 팔로잉 목록, 팔로워 목록, 북마크한 작품 목록은 본인만 볼 수 있습니다. 다른 사용자에게는 팔로잉 수와 팔로워 수만 표시합니다. 팔로우, 북마크 또는 추천를 해도 상대방에게 해당 작업에 대한 개별 알림이 전송되지 않습니다.\n6. YouTube에서 일부 공개인 작품도 랭킹 대상입니다. 게시 작품을 비공개로 한 경우 또는 YouTube에서 동영상이 비공개 또는 삭제된 경우, 해당 작품은 작품 광장의 목록·랭킹에 표시되지 않게 됩니다. YouTube에서 동영상이 삭제된 것을 확인한 경우에는 개발자의 서버에서도 해당 작품의 기록을 삭제합니다(같은 동영상이 다시 게시되지 않도록 하기 위한 작품 ID만의 기록은 남깁니다). NIARIM 계정(NIARIM User ID)은 앱의 설정 또는 공식 사이트의 개인정보처리방침에서 여는 삭제 페이지에서, Google 계정으로 본인 확인을 한 뒤 사용자가 직접 삭제할 수 있습니다. 삭제하면 해당 계정에 연결된 작품 광장의 게시물·팔로우·북마크·추천·차단·신고, 오팔의 잔액·이력·혜택, 알림과 단말기 토큰, 로그인 세션, 프리미엄 구매 확인 기록(구매 토큰·구매 아이템 식별자의 해시값과 소유 계정의 결합 기록 포함) 등을 순차적으로 삭제하며, 되돌릴 수 없습니다. 삭제 후에는 다음만 보관합니다: 이전 로그인을 거부하기 위한 Google 계정 식별자의 해시값(2시간), 절차의 완료를 확인하기 위한 개인을 식별하지 않는 코드(24시간), 광고 보상의 중복 지급을 막기 위해 개인을 식별하는 정보를 제거한 수신 기록(기존 유효 기간까지), 삭제한 작품이 다시 표시되지 않도록 하기 위한 작품 ID만의 기록. 장애 시 보관한 데이터는 7일 이내, 서버의 기록(로그)은 1개월 이내에 자동으로 삭제됩니다. 기기 안의 작품, YouTube의 동영상, 그리고 Google Play·Microsoft Store의 정기 결제 자체는 이 삭제의 대상이 아니며, 계정을 삭제해도 정기 결제는 해지되지 않습니다. 정기 결제는 구매한 각 스토어에서 관리·해지해 주십시오. 그 밖의 기록 삭제를 원하시는 경우에는 제9조의 창구로 연락해 주십시오.\n7. 개발자는 앞의 각 항의 정보를 보호하기 위해 서버와의 통신을 암호화하고, 서버의 정보를 취급할 수 있는 사람과 권한을 필요한 범위로 한정합니다.\n8. 본 조의 기능을 이용하지 않는 경우, 본 조에 따른 정보 취급은 발생하지 않습니다(제2조의 원칙대로 개발자의 서버로 전송되지 않습니다. 다만 공식 사이트의 문의 양식으로 보낸 문의와 support@miranima-studio.com으로 직접 보낸 이메일은 제9조 제4항과 같이 개발자의 서버에 저장합니다).';

  @override
  String get privacyPolicyArt8Title => '제8조(본 방침의 변경)';

  @override
  String get privacyPolicyArt8Body =>
      '개발자는 법령 개정, 본 앱 내용의 변경 기타 필요하다고 판단한 경우, 본 방침을 변경할 수 있습니다. 본 방침을 변경하는 경우, 변경 내용 및 효력 발생일을 본 앱 내 기타 적절한 방법으로 사전에 고지합니다.';

  @override
  String get privacyPolicyArt9Title => '제9조(열람 등의 청구·불만·문의)';

  @override
  String get privacyPolicyArt9Body =>
      '1. 사용자는 개발자가 보유한 본인의 개인정보에 대해 이용 목적의 통지, 열람, 정정·추가·삭제, 이용 정지·삭제, 제3자 제공의 정지를 청구할 수 있습니다. 아래 창구로 연락해 주십시오. 본인임을 확인한 후 법령에 따라 지체 없이 대응합니다. 수수료는 받지 않습니다.\n2. 본 방침 및 개인정보 취급에 관한 불만·상담도 아래 창구에서 접수합니다.\n3. 유럽경제지역(EEA)·영국·미국 일부 주 등에 거주하시는 분은 거주 지역의 법령에 따른 권리(열람, 정정, 삭제, 처리 제한, 데이터 이동, 이의 제기, 동의 철회, 감독 기관에 대한 불만 제기 등)를 행사할 수 있습니다. 개발자는 제7조의 정보를 사용자가 요청한 기능을 제공하기 위해(계약의 이행), 그리고 부정을 방지하기 위해(정당한 이익) 처리합니다. 제4항의 문의와 이메일 정보는 문의에 대응하기 위해(정당한 이익) 처리합니다. 광고 맞춤 설정은 제3조의 동의 양식에서 선택한 설정을 따릅니다. 개발자는 개인정보를 판매하지 않습니다.\n4. 공식 사이트의 문의 양식으로 보낸 문의는 이메일로 개발자에게 전달됩니다. 아울러 문의에 대응하기 위해, 이 문의와 support@miranima-studio.com으로 직접 보낸 이메일에 대해 이름, 이메일 주소, 문의 종류와 내용(이메일은 제목과 본문), 접수 일시, 그리고 첨부 파일의 이름·종류·크기를 개발자의 서버(일본 도쿄 리전)에 저장합니다(첨부 파일 자체는 저장하지 않습니다). 서버에 저장한 내용은 접수 후 1년이 지나면 자동으로 삭제합니다.\n5. 공개 등의 청구에 있어서는 본인임(대리인에 의한 청구의 경우에는 그 대리권)을 확인합니다. 공개는 전자적 기록의 제공 기타 법령에 정한 방법으로 실시하고, 공개하지 않는 경우에는 그 이유를 설명합니다. 제3자 제공 기록에 대해서도 공개를 청구할 수 있습니다.\n6. 개발자는 통신의 암호화, 접근 권한의 최소화, 위탁처의 감독 등 안전관리 조치를 강구합니다.\n7. 누설 등의 사태가 발생한 경우에는 일본 개인정보보호법 제26조에 근거하여 개인정보보호위원회에 대한 보고 및 본인에 대한 통지를 실시합니다.\n본 방침에 관한 문의는 아래 연락처로 연락해 주십시오.\nsupport@miranima-studio.com';

  @override
  String get privacyPolicyAdConsentButton => '광고 동의 설정 변경';

  @override
  String get tipsPcDexLayoutTitle => '넓은 화면에서는 PC 모드(DeX)의 본격적인 레이아웃으로';

  @override
  String get tipsPcDexLayoutDesc =>
      'Chromebook이나 태블릿×키보드, DeX 등 화면이 넓은 환경에서 쓰면 도킹 패널 방식의 본격적인 레이아웃으로 자동 전환됩니다. Android판에서는 작업 공간 설정에서 항상 PC 모드·항상 스마트폰 모드로 수동 고정할 수도 있어 외부 디스플레이에 연결해 작업할 때 활용할 수 있습니다. Windows판은 항상 PC 레이아웃입니다.';

  @override
  String get workspaceTimelineSection => '타임라인 표시';

  @override
  String get workspaceTimelineHint =>
      '동영상·음원 트랙의 한 줄 높이를 5단계로 조절할 수 있습니다. 두 손가락으로 핀치인·핀치아웃하면 타임라인의 프레임 폭도 일시적으로 확대·축소할 수 있습니다.';

  @override
  String get workspaceTimelineTrackHeightLabel => '트랙 높이';

  @override
  String get workspaceTimelinePreviewLabel => '미리보기';

  @override
  String get workspaceEndCardSection => '엔드마크';

  @override
  String get workspaceEndCardHint =>
      '작품별 설정이 없고 엔드마크 혜택이 유효할 때 적용되는 기본값입니다. 혜택이 만료되어도 설정은 저장됩니다. GIF 모서리의 로고에도 같은 설정이 적용됩니다.';

  @override
  String get workspaceEndCardDefaultHiddenTitle => '기본적으로 엔드마크 숨기기';

  @override
  String get tipsTransparentColorTitle => '투명색은 단순한 지우개가 아니라 펜처럼 쓸 수 있다';

  @override
  String get tipsTransparentColorDesc =>
      '투명색을 선택하면 브러시, 올가미, 도형 등 원하는 도구로 그대로 지울 수 있습니다. 브러시의 필압과 매끄러움을 그대로 살려 윤곽만 둥글게 깎거나, 그라데이션 브러시로 경계를 부드럽게 투명으로 흐릴 수 있는 등 지우개 도구에는 없는 섬세한 표현이 가능합니다.';

  @override
  String get tipsQuickToolVariantTitle =>
      '빠른 도구는 도구 종류뿐 아니라 브러시, 크기 차이도 등록할 수 있다';

  @override
  String get tipsQuickToolVariantDesc =>
      '빠른 도구에는 펜, 지우개 같은 도구 전환뿐 아니라, 같은 펜이라도 브러시 종류가 다른 것, 같은 지우개라도 크기가 다른 것을 각각 따로 등록할 수 있습니다. 자주 쓰는 조합만 엄선해 배치해두면 세세한 설정 변경 때마다 패널을 다시 여는 수고가 줄어듭니다.';

  @override
  String get tipsCommonLayerLipSyncTitle =>
      '공통 레이어는 배경뿐 아니라 인물의 용량 절감에도 쓸 수 있다';

  @override
  String get tipsCommonLayerLipSyncDesc =>
      '배경뿐 아니라 인물 레이어 자체를 공통 레이어로 만드는 것도 효과적입니다. 입이나 깜빡이는 눈동자처럼 프레임마다 바뀌는 부분만 일반 레이어로 겹치고, 몸이나 머리카락처럼 움직이지 않는 부분은 공통 레이어로 해두면 입 모양 맞추기나 눈 깜빡임 애니메이션에서도 용량을 크게 줄일 수 있습니다.';

  @override
  String get tipsCommonLayerKeyframeTitle => '공통 레이어와 레이어 키프레임으로도 용량을 절감할 수 있다';

  @override
  String get tipsCommonLayerKeyframeDesc =>
      '공통 레이어는 레이어 키프레임으로 위치, 확대, 회전을 움직일 수 있습니다. 프레임마다 다시 그리는 대신, 그림 한 장을 공통 레이어로 만들어 키프레임으로 움직이기만 해도 용량을 늘리지 않고 간단한 움직임을 줄 수 있습니다.';

  @override
  String get tipsTransferCustomizationTitle => '데이터 이전 기능으로 기기를 바꿔도 늘 쓰던 그대로';

  @override
  String get tipsTransferCustomizationDesc =>
      '데이터 이전(.niatra) 기능은 브러시, 테마, 도구 모음 배치, 팔레트 등 커스터마이즈한 설정을 한꺼번에 다른 기기로 옮길 수 있습니다. 기기를 바꾸거나 여러 기기를 오가며 써도 매번 처음부터 다시 설정할 필요가 없습니다.';

  @override
  String get tipsBlendModeUsageTitle => '블렌드 모드는 목적에 따라 구분해 쓰면 효과적';

  @override
  String get tipsBlendModeUsageDesc =>
      '그림자를 넣고 싶을 때는 곱하기, 빛이나 광채를 더하고 싶을 때는 스크린이나 더하기(발광), 음영에 질감을 내고 싶을 때는 오버레이나 소프트 라이트가 적합합니다. 같은 색이라도 블렌드 모드만 바꾸면 인상이 크게 달라지므로, 우선 몇 가지 후보를 바꿔가며 비교해 보는 것을 추천합니다.';

  @override
  String get timelineSaveFailedDialogTitle => '저장 실패';

  @override
  String get timelineSaveFailedDialogBody => '저장에 실패했습니다. 다시 시도해 주세요.';

  @override
  String get licenseSectionIcons => '사용 아이콘 안내';

  @override
  String get layerPanelMergeAllVisibleTooltip => '표시 중인 모든 레이어 결합';

  @override
  String get canvasBrushSliderToggleLabel => '상세';

  @override
  String get canvasFingerRangeLabel => '범위';

  @override
  String get canvasFingerStrengthLabel => '강도';

  @override
  String get helpMeshTransformTitle => '자유 변형·메시 변형';

  @override
  String get helpMeshTransformDesc =>
      '캔버스 오른쪽 위의 설정/편집 메뉴에서 열 수 있는, 레이어 전체를 대상으로 하는 변형 도구입니다. 선택 범위 변형과 달리 선택 범위가 필요 없으며, 모서리나 격자점을 손가락으로 개별적으로 드래그해 자유로운 형태로 변형할 수 있습니다. 컨트롤 패널의 분할 수 슬라이더로 메시를 최대 10×10까지 세밀하게 나눌 수 있고, 두 손가락으로 각각 다른 점을 동시에 잡으면 회전·확대축소 같은 조작도 직관적으로 할 수 있습니다.';

  @override
  String get layerPanelBrightnessToAlphaLabel => '명도로 투명화';

  @override
  String get layerPanelBrightnessToAlphaHint =>
      '밝은 부분일수록 투명하게 만듭니다. 색은 그대로 유지된 채 반투명해집니다(흰 배경이 사라지는 것이 아니라 그림 전체가 옅어지는 이미지).';

  @override
  String get layerPanelBrightnessToAlphaColorButton => '컬러';

  @override
  String get layerPanelBrightnessToAlphaGrayButton => '그레이';

  @override
  String get tipsRoughLayerRescueTitle => '러프 레이어에 선화를 그려버렸다면 “명도로 투명화”로 구출';

  @override
  String get tipsRoughLayerRescueDesc =>
      '러프 스케치 레이어 위에 실수로 선화를 그려버려도, 레이어를 지우지 않고 선화만 꺼낼 수 있습니다. ①새 레이어를 추가하고 블렌드 모드를 “나누기”로 설정. ②스포이트로 러프의 색을 추출해 그 나누기 레이어 전체를 채운다(러프가 옅어집니다). ③나누기 레이어를 복제하면 러프가 완전히 사라집니다. ④레이어 패널의 “표시 중인 모든 레이어 결합”으로 한 장으로 합친다. ⑤합친 레이어의 세 점 메뉴에서 “명도로 투명화(그레이)”를 선택하면 흰 부분이 투명해지고 선화만 남습니다.';

  @override
  String get timelineEffectTypeMonochrome => '단색화 필터';

  @override
  String get filterNameColorAdjust => '색조 조정';

  @override
  String get filterColorAdjustSaturationLabel => '채도';

  @override
  String get filterColorAdjustBrightnessLabel => '명도';

  @override
  String get filterColorAdjustContrastLabel => '대비';

  @override
  String get filterColorAdjustValueLabel => '휘도';

  @override
  String get canvasColorAdjustTitle => '색조 조정';

  @override
  String get canvasColorAdjustAddToDrawFilter => '그리기 필터에 추가';

  @override
  String get canvasColorAdjustAddToEffectFilter => '연출 필터에 추가';

  @override
  String canvasColorAdjustDrawFilterAdded(String name) {
    return '그리기 필터에 “$name”을(를) 추가했습니다.';
  }

  @override
  String canvasColorAdjustEffectFilterAdded(String name) {
    return '타임라인의 연출 필터에 “$name”을(를) 추가했습니다.';
  }

  @override
  String get canvasColorAdjustMenuTitle => '색조 조정';

  @override
  String get canvasEditMenuReferenceWindow => '참고 창';

  @override
  String get canvasEditMenuGroupView => '보기';

  @override
  String get canvasEditMenuGroupEdit => '편집';

  @override
  String get canvasEditMenuGroupAutomation => '자동화와 입력';

  @override
  String get canvasEditMenuReferenceWindowSubtitle => '참고 이미지를 항상 띄워서 표시';

  @override
  String get referenceWindowTitle => '참고 창';

  @override
  String get referenceWindowSelectImageButton => '이미지 선택';

  @override
  String get referenceWindowClearImage => '이미지 제거';

  @override
  String get referenceWindowResetView => '보기 초기화';

  @override
  String get workspaceDockPanelSection => 'PC 모드에서 기본으로 열리는 패널';

  @override
  String get workspaceDockPanelHint =>
      'PC/DeX 모드에서는 체크한 여러 패널을 동시에 고정 표시할 수 있습니다(모바일은 오작동 방지를 위해 항상 모든 패널이 숨겨진 상태로 시작).';

  @override
  String get workspaceDockPanelBrush => '브러시';

  @override
  String get workspaceDockPanelColorPicker => '컬러 피커';

  @override
  String get workspaceDockPanelLayer => '레이어';

  @override
  String get workspaceDockPanelTone => '스크린톤';

  @override
  String get workspaceDockPanelStamp => '스탬프';

  @override
  String get workspaceDockPanelPenSubTool => '펜';

  @override
  String get workspaceDockPanelBrushParams => '크기·불투명도';

  @override
  String get workspaceDockPanelOnionSkin => '어니언 스킨';

  @override
  String get workspaceDockPanelRuler => '자';

  @override
  String get workspaceDockPanelFilter => '필터';

  @override
  String get workspaceDockPanelQuickTool => '빠른 교체 도구';

  @override
  String get workspaceDockPanelColorAdjust => '색조 조정';

  @override
  String get workspaceDockPanelCanvasPreview => '내비게이터';

  @override
  String get workspaceDockPanelEraser => '지우개';

  @override
  String get workspaceDockPanelFill => '채우기';

  @override
  String get workspaceDockPanelSelection => '선택';

  @override
  String get workspaceDockPanelTransform => '변형';

  @override
  String get workspaceDockPanelBlur => '흐림·왜곡';

  @override
  String get workspaceDockPanelShape => '도형';

  @override
  String get workspaceDockPanelText => '텍스트';

  @override
  String get workspacePcLayoutButton => 'PC 레이아웃 설정';

  @override
  String get pcWorkspaceResizeGrip => '드래그하여 크기 조절';

  @override
  String get pcWorkspaceLayoutScreenTitle => 'PC 레이아웃 설정';

  @override
  String get pcWorkspaceLayoutIntroHint =>
      'PC 모드(가로 화면 + 마우스·펜 태블릿 연결)로 캔버스 화면을 열었을 때의 패널 순서와 너비를 조정할 수 있습니다.';

  @override
  String get pcWorkspaceLayoutToolOrderSection => '도구 패널 순서';

  @override
  String get pcWorkspaceLayoutRightOrderSection => '레이어 등 패널 순서';

  @override
  String get pcWorkspaceLayoutResetWidthButton => '너비와 높이 초기화';

  @override
  String get pcWorkspaceLayoutResetOrderButton => '순서를 기본값으로 되돌리기';

  @override
  String get pcWorkspaceLayoutResetWorkspaceConfirmBody =>
      '패널 순서, 크기, 접힘 상태, 자동 접기 설정, 기본으로 열리는 패널을 모두 기본값으로 되돌립니다.';

  @override
  String get pcWorkspaceLayoutResetSizeConfirmBody => '패널 너비와 높이를 기본값으로 되돌립니다.';

  @override
  String get pcWorkspaceLayoutResetOrderConfirmBody => '패널 순서를 기본값으로 되돌립니다.';

  @override
  String get canvasPreviewNavigatorTitle => '내비게이터';

  @override
  String get canvasEditMenuPreviewNavigator => '내비게이터';

  @override
  String get canvasEditMenuPreviewNavigatorSubtitle => '전체를 축소 표시(내비게이터)';

  @override
  String get filterNamePrism => '프리즘';

  @override
  String get filterNameThreshold => '이진화';

  @override
  String get filterMonochromeColorLabel => '단색화 색상';

  @override
  String get filterThresholdLabel => '임계값';

  @override
  String get filterNameFisheye => '어안 렌즈';

  @override
  String get filterFisheyeStrength => '왜곡';

  @override
  String get filterNameChromaticAberration => '색수차';

  @override
  String get filterChromaticAberrationStrength => '어긋남 강도';

  @override
  String get filterNameLensDistortion => '안경 렌즈 왜곡';

  @override
  String get filterLensDistortionStrength => '렌즈 강도(음수＝오목렌즈, 양수＝볼록렌즈)';

  @override
  String get filterLensDistortionOffsetX => '중심 위치 미세 조정(좌우)';

  @override
  String get filterNamePixelate => '픽셀 아트';

  @override
  String get filterNameAuroraHologram => '질감 변경';

  @override
  String get filterAuroraHologramStrength => '강도';

  @override
  String get filterAuroraHologramBrightness => '명도';

  @override
  String get filterAuroraHologramSaturation => '채도';

  @override
  String get filterHologramKeepLines => '선화 유지';

  @override
  String get filterHologramKeepLinesHint =>
      '검은색에 가까운 가는 선(같은 레이어에 그린 선화)은 원래 색 그대로 두고, 면에만 질감을 줍니다.';

  @override
  String get filterHologramAutoRelief => '자동 입체';

  @override
  String get filterHologramAutoReliefHint =>
      '끄면 원래 그림의 명암에 따라 색이 바뀌고 음영은 그대로 유지됩니다. 켜면 형태에 맞춰 입체감과 음영을 자동으로 넣습니다.';

  @override
  String get filterAuroraHologramPresetSilverHologram => '오로라 홀로그램';

  @override
  String get filterAuroraHologramPresetSilverFoil => '플래티넘 실버';

  @override
  String get filterAuroraHologramPresetSampledGold => '추출 골드';

  @override
  String get filterAuroraHologramPresetLuminousPearl => '빛나는 진주';

  @override
  String get filterAuroraHologramPresetAuroraPastel => '오로라 파스텔';

  @override
  String get filterAuroraHologramPresetDarkRainbow => '다크 레인보우';

  @override
  String get filterNameBackgroundBlend => '배경 어우러짐';

  @override
  String get filterBackgroundBlendDirection => '그림자·빛(연동)의 방향';

  @override
  String get filterBackgroundBlendLength => '그림자·빛(연동)의 길이';

  @override
  String get filterBackgroundBlendBlur => '흐림 정도';

  @override
  String get filterPixelateBlockSize => '블록 크기';

  @override
  String get filterPixelateDither => '디더링';

  @override
  String get filterPixelateDitherHint =>
      '한 가지 색으로는 원래 색과 먼 곳을, 사용할 수 있는 색을 규칙적으로 배치해 가깝게 합니다';

  @override
  String get filterPixelateModeBlock => '블록 크기 지정';

  @override
  String get filterPixelateModeDots => '도트 수 지정';

  @override
  String get filterPixelateDotsWide => '가로 도트 수';

  @override
  String get filterPixelateDotsHigh => '세로 도트 수';

  @override
  String filterPixelateDotsSummary(int wide, int high) {
    return '가로 $wide × 세로 $high도트';
  }

  @override
  String get filterLensDistortionOffsetY => '중심 위치 미세 조정(상하)';

  @override
  String get filterLensDistortionNoMaskHint =>
      '렌즈로 만들 범위(안경 렌즈 부분 등)를 “펜”이나 “페인트통”으로 캔버스에 칠해 주세요. 선택 범위나 선택 레이어가 있으면 그 범위에서 시작합니다.';

  @override
  String get filterLensMaskTitle => '렌즈 범위';

  @override
  String get filterLensMaskPen => '펜';

  @override
  String get filterLensMaskEraser => '지우개';

  @override
  String get filterLensMaskBucket => '페인트통';

  @override
  String get filterLensMaskBrushSize => '펜 굵기';

  @override
  String get filterLensMaskClear => '범위 지우기';

  @override
  String get filterSelectionOnlyHint => '선택 범위 안에만 적용됩니다';

  @override
  String get tipsStockingDenierTitle => '스타킹·타이츠 스크린톤은 데니어가 높을수록 진해집니다';

  @override
  String get tipsStockingDenierDesc =>
      '스크린톤 목록에서는 50데니어 미만을 스타킹, 50데니어 이상을 타이츠라고 부릅니다. 데니어는 실의 굵기를 나타내는 수입니다. 그물눈 간격은 모두 같고, 데니어가 높을수록 실이 굵어져 더 진하고 피부가 덜 비쳐 보입니다. 20데니어는 피부가 또렷하게 비치고, 80데니어는 거의 비치지 않는 검은 타이츠처럼 보입니다. 캐릭터의 다리에 맞게 골라 쓰세요.';

  @override
  String get tipsFisheyeChromaticTitle => '어안 렌즈·색수차 필터로 렌즈 특유의 왜곡과 번짐을 연출';

  @override
  String get tipsFisheyeChromaticDesc =>
      '어안 렌즈 필터는 화면 중심을 부풀리고 주변을 압축하여 광각·어안 렌즈로 촬영한 듯한 만곡을 재현합니다. 색수차 필터는 RGB 채널을 조금씩 어긋나게 하여 저가 렌즈로 촬영했을 때와 같은 색번짐을 재현합니다. 두 필터 모두 그리기 필터(레이어에 직접 적용)와 연출 필터(타임라인에서 구간을 지정하여 적용) 양쪽에서 사용할 수 있습니다. 어안 렌즈의 중심은 캔버스 위의 +를 드래그해서도 옮길 수 있습니다.';

  @override
  String get tipsLensDistortionTitle => '안경 렌즈 왜곡 필터로 안경 너머의 왜곡을 재현';

  @override
  String get tipsLensDistortionDesc =>
      '안경 렌즈 왜곡 필터를 고르고, 렌즈로 만들 범위(안경 렌즈 부분 등)를 패널의 “펜”으로 캔버스에 칠하거나 “페인트통”으로 선에 둘러싸인 곳을 탭하면 그 범위에만 국소적인 왜곡을 적용할 수 있습니다. 삐져나온 부분은 “지우개”로 지울 수 있고, 칠한 범위는 실행 취소·다시 실행으로 한 번씩 되돌릴 수 있습니다. 선택 범위나 선택 레이어가 있으면 그 범위에서 시작합니다. 렌즈 강도 슬라이더는 음수 값에서는 오목렌즈풍으로 축소되고, 양수 값에서는 볼록렌즈풍으로 확대되며, 중심 위치도 미세 조정할 수 있습니다. 양쪽 렌즈를 칠해서 한꺼번에 적용하는 것도 가능합니다. 칠한 범위는 내보내기·최종 그림에는 나타나지 않습니다. 안경 외에도 카메라 렌즈 너머로 풍경을 보는 듯한 왜곡을 재현하고 싶을 때도 사용할 수 있습니다. 배경 등 넓은 범위를 칠하고 약한 강도를 적용하는 것을 추천합니다.';

  @override
  String get tipsSphereShadingTitle => '구체 음영 필터로 둥근 입체감을 한 번에';

  @override
  String get tipsSphereShadingDesc =>
      '구체 음영 필터는 타원형 빛의 안쪽에는 빛 색을, 바깥쪽에는 그림자 색을 그려진 곳에만 겹칩니다. 빛의 위치와 크기는 슬라이더 외에도 캔버스 위의 +(위치)와 둥근 손잡이(크기)를 드래그해 바꿀 수 있고, 경계 흐림으로 구처럼 부드러운 음영을 만들 수 있습니다. 그림자 색과 빛 색은 각각 블렌드 모드를 고를 수 있으며(예: 그림자는 곱하기, 빛은 스크린), “하나로 묶어서”를 고르면 그림자 색에서 빛 색으로 이어지는 그라데이션을 블렌드 모드 하나(하드 라이트 등)로 겹칩니다. 색은 투명으로도 할 수 있고, 투명한 쪽은 아무것도 바꾸지 않습니다. 선택 범위나 칠해 둔 선택 레이어가 있으면 그 범위에만 적용됩니다.';

  @override
  String get tipsBackgroundBlendTitle => '배경과 인물을 어우러지게 하는 순서';

  @override
  String get tipsBackgroundBlendDesc =>
      '그린 인물을 배경 사진이나 그림에 자연스럽게 어우러지게 하려면, 먼저 인물 레이어에 그리기 필터 “배경 어우러짐”을 적용합니다. 그린 색의 밝기·채도가 배경의 범위에 들어오고, 배경 색의 방향(오버레이), 배경의 그림자 색으로 된 빛과 그림자(하드 라이트), 아래에서의 반사광(스크린), 네온 같은 강한 빛(더하기(발광))이 한 번에 들어갑니다. 더 다듬으려면 큰 그림자부터 곱하기나 하드 라이트 레이어에 그려 넣고, 유리나 금속 등 소재별 반사와 윤곽의 빛을 스크린·더하기(발광) 레이어로 더합니다. 보여 주고 싶은 곳(얼굴 등)은 밝고 선명하게 남기고 비네트로 주변을 조금 어둡게 하면 주인공이 돋보입니다. 마지막으로 톤 커브나 레벨 보정으로 전체 색을 정돈합니다.';

  @override
  String get tipsLineArtExtractionTitle => '색조 조정·이진화·명도로 투명화를 조합해 선화를 추출하기';

  @override
  String get tipsLineArtExtractionDesc =>
      '색조 조정으로 대비를 높여 선을 도드라지게 한 뒤, 이진화 필터로 이미지를 흑백 2색으로 나누면 선과 그 외 부분이 뚜렷하게 분리됩니다. 이진화의 임계값은 슬라이더로 자유롭게 조정할 수 있어 선의 굵기·흐릿한 정도를 취향에 맞게 조절할 수 있습니다. 마지막으로 레이어의 점 3개 메뉴에 있는 “명도로 투명화(그레이)”를 사용하면 흰 부분(선 이외)만 투명해져 선화만 추출할 수 있습니다. 사진이나 밑그림에서 선화만 뽑아내고 싶을 때 유용합니다.';

  @override
  String get tipsLineColorUsageTitle => '선화색은 용도에 따라 구분해 쓰면 완성도가 달라집니다';

  @override
  String get tipsLineColorUsageDesc =>
      '부위의 윤곽을 분명하게 유지하면서 선이 튀지 않게 하려면 “선화 색상”에서 “색 트레이스·선화와 조화”를 선택하세요. 그림자나 하이라이트 부위는 “선화 색상”을 “채우기 색상과 동일”로 설정하면 선화도 채우기 색을 따라가 더 진한 선처럼 도드라지지 않습니다. 선화에 의도적으로 다른 색을 쓰려면 “지정 색상”을 선택하세요.';

  @override
  String get tipsBlushAutofillTitle => '볼 홍조도 자동채색으로 부드럽게 올릴 수 있습니다';

  @override
  String get tipsBlushAutofillDesc =>
      '“선화 색상”을 “지정 색상”으로 하여 투명색을 선택하고, “채우기 색상”을 “방사형: 중앙→바깥쪽”으로 하여 볼 홍조색과 투명색 두 가지를 지정하면, 피부 위에 볼 홍조만 부드럽게 올릴 수 있습니다. 홍조색의 불투명도와 색 전환 위치를 조절하면 경계가 더 자연스럽게 어울립니다.';

  @override
  String get autofillPartResetTraceButton => '기본값으로 되돌리기';

  @override
  String get premiumScreenTitle => 'Premium';

  @override
  String get premiumComparisonPremium => 'Premium';

  @override
  String premiumRegisteredDateLabel(String date) {
    return '등록일: $date';
  }

  @override
  String premiumNextRenewalDateLabel(String date) {
    return '다음 갱신일: $date';
  }

  @override
  String get workspaceAppliedSnackbar => '작업 공간 설정을 반영했습니다.';

  @override
  String get workspaceSaveAsButton => '작업 공간 이름을 지정해 저장·덮어쓰기';

  @override
  String get workspaceShareButton => '작업 공간 공유';

  @override
  String get workspaceShareSelectTitle => '공유할 작업 공간 선택';

  @override
  String workspaceShareFailedSnackbar(String error) {
    return '공유에 실패했습니다: $error';
  }

  @override
  String get workspaceImportFromFileButton => '외부 파일 불러오기';

  @override
  String workspaceImportFailedSnackbar(String error) {
    return '불러오기에 실패했습니다: $error';
  }

  @override
  String get workspaceNameRequiredError => '이름을 입력해 주세요.';

  @override
  String get workspaceOverwriteSelectTitle => '덮어쓸 작업 공간 선택';

  @override
  String get workspaceOverwriteConfirmTitle => '덮어쓰기 확인';

  @override
  String workspaceOverwriteConfirmBody(String name) {
    return '“$name”을(를) 현재 설정으로 덮어씁니다. 기존 내용은 삭제됩니다. 계속하시겠습니까?';
  }

  @override
  String get workspaceOverwriteButton => '덮어쓰기';

  @override
  String get splashCommunityButtonTitle => '작품 광장';

  @override
  String get splashCommunityButtonSubtitle => '게시 작품 보기';

  @override
  String get splashCreateButton => '애니메이션 만들기';

  @override
  String get communitySampleBadge => '예시 데이터';

  @override
  String get communityScreenTitle => '작품 광장';

  @override
  String get communityTabNew => '신작';

  @override
  String get communityTabRanking => '랭킹';

  @override
  String get communityTabFavoriteAuthors => '팔로잉';

  @override
  String get communitySearchHint => '작품 제목·게시자 이름으로 검색';

  @override
  String get communitySearchClearTooltip => '검색어 지우기';

  @override
  String get communityEmptyState => '표시할 작품이 없습니다';

  @override
  String get communityFilterNoResults => '필터에 맞는 작품이 없습니다';

  @override
  String get communityClearFilters => '필터 해제';

  @override
  String get communitySearchPendingHint => '아직 검색하지 않은 말입니다. 검색을 누르면 결과가 바뀝니다';

  @override
  String communitySearchNoResults(String query) {
    return '“$query”에 해당하는 작품을 찾을 수 없습니다';
  }

  @override
  String get communityTagSearchHint => '태그명으로 검색';

  @override
  String get communityAddTagButton => '태그 추가';

  @override
  String get communityAddTagDialogTitle => '태그 추가';

  @override
  String get communityAddTagDialogHint => '태그명을 입력하세요';

  @override
  String get communityTagLockTooltip => '태그 잠금(게시자 전용)';

  @override
  String get communityTagUnlockTooltip => '태그 잠금 해제(게시자 전용)';

  @override
  String get communityRemoveTagTooltip => '태그 삭제';

  @override
  String get communityPostButton => '게시하기';

  @override
  String get communityRankingPeriodAllTime => '누적';

  @override
  String get communityRankingPeriodYearly => '연간';

  @override
  String get communityRankingPeriodMonthly => '월간';

  @override
  String get communityRankingPeriodWeekly => '주간';

  @override
  String get communityRankingPeriodDaily => '일간';

  @override
  String get communityRankingSortBookmarks => '북마크 수';

  @override
  String get communityRankingSortAscendingTooltip => '오름차순(적은 순)';

  @override
  String get communityRankingSortDescendingTooltip => '내림차순(많은 순)';

  @override
  String communityWorkDetailPostedLabel(String date) {
    return '$date에 게시';
  }

  @override
  String get communityWorkDetailViewOnYoutube => 'YouTube에서 보기';

  @override
  String get communityWorkDetailViewOnYoutubeShort => 'YouTube';

  @override
  String get communityWorkDetailBookmarkAdd => '북마크';

  @override
  String get communityWorkDetailBookmarkAddShort => '북마크';

  @override
  String get communityWorkDetailBookmarkRemove => '북마크됨';

  @override
  String get communityWorkDetailBookmarkRemoveShort => '북마크됨';

  @override
  String get communityWorkDetailReportButton => '신고';

  @override
  String get communityWorkDetailBlockButton => '차단';

  @override
  String get communityVisibilityCardTitle => '작품 광장에서의 공개 상태';

  @override
  String get communityVisibilityPublishedDesc =>
      '공개 중: 신작·이 게시자의 작품 목록에 표시됩니다.';

  @override
  String get communityVisibilityHiddenDesc =>
      '비공개 중: 신작·랭킹·이 게시자의 작품 목록에서 숨겨집니다(YouTube 측 공개 설정과는 독립된 설정입니다).';

  @override
  String get communityVisibilityHiddenBadge => '비공개';

  @override
  String get communityWorkDetailTitle => '작품 상세';

  @override
  String get communityWorkHiddenByFilterMessage =>
      '표시 필터 설정에 따라 이 작품은 숨겨져 있습니다';

  @override
  String get communityWorkHiddenByMuteMessage => '이 사용자를 숨겨서 이 작품이 표시되지 않습니다';

  @override
  String get communityBookmarkAddedMessage => '이 작품을 북마크했습니다';

  @override
  String get communityBookmarkRemovedMessage => '북마크를 해제했습니다';

  @override
  String get communityRecommendAddedMessage => '이 작품을 추천했습니다';

  @override
  String get communityRecommendRemovedMessage => '추천을 해제했습니다';

  @override
  String get communityEditFailed =>
      '변경 사항을 저장하지 못했습니다. 연결 상태를 확인하고 다시 시도해 주세요.';

  @override
  String get communityEditSignInRequired => '변경하려면 Google 계정으로 로그인해 주세요';

  @override
  String get communityFloatingPreviewDetailButton => '상세보기';

  @override
  String get communityFloatingPreviewResizeTooltip => '미리보기 크기 조절';

  @override
  String get communityFloatingPreviewMoveHint =>
      '드래그하거나 Alt + 방향키로 미리보기를 이동할 수 있습니다.';

  @override
  String get communityFloatingPreviewCompactHint => '이 작품은 상세 화면에서 볼 수 있습니다.';

  @override
  String communityAuthorWorksCount(int count) {
    return '작품 $count개';
  }

  @override
  String communityAuthorFollowerCount(int count) {
    return '팔로워 $count명';
  }

  @override
  String communityAuthorFollowingCount(int count) {
    return '팔로잉 $count명';
  }

  @override
  String get communityFollowNotificationsTooltip => '알림';

  @override
  String get communityFollowNotificationsEmpty => '알림이 없습니다';

  @override
  String get communityFollowNotificationsSignInRequired =>
      '작품 광장 알림을 보려면 Google 계정으로 로그인하세요.';

  @override
  String get communityNoWorksMessage => '작품이 없습니다';

  @override
  String get communityFavoriteAuthorFollow => '팔로우';

  @override
  String get communityFavoriteAuthorFollowing => '팔로잉';

  @override
  String get communityFavoriteAuthorsEmptyTitle => '팔로우한 작가가 없습니다';

  @override
  String get communityFavoriteAuthorsEmptyBody =>
      '마음에 드는 작가의 페이지에서 “팔로우”하면 이곳에 그 사람의 신작이 표시됩니다.';

  @override
  String get communityRepostCount => '추천';

  @override
  String get communityViewCount => '조회수';

  @override
  String get communityLikeCount => '좋아요';

  @override
  String get communityCommentCount => '댓글';

  @override
  String get communityCountsFetching => '불러오는 중';

  @override
  String get communityRepostButton => '추천';

  @override
  String get communityRepostButtonShort => '추천';

  @override
  String get communityRepostedButton => '추천함';

  @override
  String get communityRepostedButtonShort => '추천함';

  @override
  String communityRepostedByBadge(String name) {
    return '$name님이 추천했습니다';
  }

  @override
  String get communityAuthorSortPosted => '게시 날짜';

  @override
  String get communityAuthorTabWorks => '작품';

  @override
  String get communityAuthorTabBookmarks => '북마크';

  @override
  String get communityAuthorTabReposts => '추천';

  @override
  String get communityBookmarksHiddenMessage =>
      '북마크한 작품을 아직 불러오지 못했거나 지금은 공개되어 있지 않습니다';

  @override
  String get communityBookmarksEmptyMessage => '북마크한 작품이 없습니다';

  @override
  String get communityShortsBadge => '세로 화면';

  @override
  String get communityLandscapeBadge => '가로 화면';

  @override
  String get communityShowPortraitWorks => '세로 화면 작품 보기';

  @override
  String get communityShowLandscapeWorks => '가로 화면 작품 보기';

  @override
  String get communityNoPortraitWorksHere => '이 목록에 세로 화면 작품이 없습니다';

  @override
  String get communityNoLandscapeWorksHere => '이 목록에 가로 화면 작품이 없습니다';

  @override
  String get communityVideoTypeFilterTooltip => '동영상 종류로 좁혀보기';

  @override
  String get communityVideoTypeFilterAll => '전체';

  @override
  String get communityVideoTypeFilterShortOnly => '세로 화면만';

  @override
  String get communityVideoTypeFilterLongOnly => '가로 화면만';

  @override
  String get communityShortsModeExitTooltip => '세로 화면 모드 종료';

  @override
  String get communityShortsPrevious => '이전 작품';

  @override
  String get communityShortsNext => '다음 작품';

  @override
  String get pixelColorModeLabel => '배색 방식';

  @override
  String get pixelColorModeNone => '색상 제한 없음';

  @override
  String get pixelColorModePalette => '팔레트에서 선택';

  @override
  String get pixelColorModeExplicit => '색상 지정';

  @override
  String get pixelColorModeCount => '색상 수 지정';

  @override
  String get pixelColorChipDeleteTooltip => '이 색상 삭제';

  @override
  String get pixelColorChipAddButton => '색상 추가';

  @override
  String get pixelArtPaletteNameRequiredError => '팔레트 이름을 입력하세요';

  @override
  String get pixelArtPaletteEditTitle => '팔레트 편집';

  @override
  String get pixelArtPaletteAddTitle => '팔레트 추가';

  @override
  String get pixelArtPaletteNameLabel => '팔레트 이름';

  @override
  String get pixelArtPalettePickerTitle => '팔레트 선택';

  @override
  String get pixelArtPalettePickerEmpty => '저장된 팔레트가 없습니다. “추가”를 눌러 만들어 보세요.';

  @override
  String get pixelArtPalettePickerApplyButton => '적용';

  @override
  String get storageScreenTitle => '용량 확보';

  @override
  String get storageDeviceChartTitle => '기기 저장공간';

  @override
  String get storageBreakdownChartTitle => 'NIARIM 세부 내역';

  @override
  String get storageActionsTitle => '정리하기';

  @override
  String get storageCalculating => '계산 중…';

  @override
  String get storageBreakdownLoadFailed => '세부 내역을 계산하지 못했습니다';

  @override
  String get storageBreakdownIncomplete => '일부 데이터를 읽지 못해 실제보다 적게 표시될 수 있습니다';

  @override
  String get storageBreakdownEmpty =>
      '아직 데이터가 없습니다. 프로젝트를 만들면 여기에 세부 내역이 표시됩니다.';

  @override
  String get storageDeviceSpaceUnavailable => '기기 저장공간을 확인하지 못했습니다';

  @override
  String get storageCategoryNiarimTotal => 'NIARIM';

  @override
  String get storageCategoryOtherApps => '기타';

  @override
  String get storageCategoryFree => '여유 공간';

  @override
  String get storageCategoryMaterials => '소재';

  @override
  String get storageCategoryProjectData => '프로젝트 데이터';

  @override
  String get storageCategoryExports => '내보낸 파일';

  @override
  String get storageCategoryCustomAssets => '사용자 지정 리소스 및 음성 모델';

  @override
  String get storageCategoryCache => '캐시';

  @override
  String get storageCategoryTrash => '휴지통';

  @override
  String get storageClearCacheButton => '캐시 삭제';

  @override
  String get storageRemoveUnusedMaterialsButton => '미사용 소재 일괄 삭제(모든 프로젝트)';

  @override
  String storageRemoveUnusedMaterialsConfirmBody(int count, String size) {
    return '사용하지 않는 소재 $count개($size)를 삭제합니다. 이 작업은 되돌릴 수 없습니다.';
  }

  @override
  String get storageNoUnusedMaterials => '사용하지 않는 소재가 없습니다.';

  @override
  String get storageEmptyTrashButton => '휴지통 비우기';

  @override
  String storageEmptyTrashKeptUnreadFolders(String retry) {
    return '휴지통을 비우지 않았습니다. 불러오지 못한 프로젝트가 들어 있는 폴더는 불러올 때까지 삭제할 수 없습니다. 홈 화면에서 “$retry”를 눌러 다시 불러와 주세요.';
  }

  @override
  String get storageOrganizeProjectsButton => '프로젝트 정리하기';

  @override
  String get storageEraseAllButton => '모든 데이터 삭제(초기화)';

  @override
  String storageClearCacheDoneSnackbar(String size) {
    return '캐시 $size를 삭제했습니다';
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
  String get storageEraseAllConfirmTitle => '모든 데이터를 삭제할까요?';

  @override
  String get storageEraseAllConfirmBody =>
      'NIARIM을 처음 설치한 상태로 되돌리고 시작 화면부터 다시 시작합니다. 이 작업은 되돌릴 수 없습니다.';

  @override
  String get storageEraseAllErasedTitle => '삭제되는 항목';

  @override
  String get storageEraseAllErasedItems =>
      '프로젝트와 소재(휴지통·세이브·자동 저장 포함)\n내보낸 파일\n직접 만든 브러시·스크린톤·스탬프·팔레트·테마·폰트·자동 작업\n모든 설정(Google 계정에서도 로그아웃합니다)';

  @override
  String get storageEraseAllKeptTitle => '유지되는 항목';

  @override
  String get storageEraseAllKeptItems =>
      '오팔·미션·프리미엄 구독(Google 계정에 남아 있으며, 같은 계정으로 로그인하면 되돌아옵니다)\n작품 광장에 올린 작품\n다른 앱으로 공유한 파일과 이전에 공유 폴더로 내보낸 파일';

  @override
  String get storageEraseAllConfirmWord => '삭제';

  @override
  String storageEraseAllConfirmPrompt(String word) {
    return '확인을 위해 \'$word\'를 입력해 주세요';
  }

  @override
  String get storageEraseAllInProgress => '모든 데이터를 삭제하는 중…';

  @override
  String get storageEraseAllDoneSnackbar => '모든 데이터를 삭제했습니다. 앱을 다시 시작해 주세요.';

  @override
  String get homeDrawerStorage => '용량 확보';

  @override
  String get helpStorageTitle => '용량 확보';

  @override
  String get helpStorageDesc =>
      '기기에서 NIARIM이 사용하는 용량과, NIARIM 내부(프로젝트, 소재, 내보낸 파일, 커스텀 브러시/스크린톤/스탬프/폰트, 캐시, 휴지통)의 세부 내역을 원 그래프로 확인할 수 있습니다. 캐시 삭제, 모든 프로젝트의 미사용 소재 일괄 삭제, 휴지통 비우기, 프로젝트 정리, 모든 데이터 삭제(초기화)를 수행할 수 있습니다.';

  @override
  String get helpWidgetSettingsTitle => '홈 화면 위젯';

  @override
  String get helpWidgetSettingsDesc =>
      '휴대폰 홈 화면에 배치할 수 있는 3종류의 위젯(“시작 화면”·“작품 만들기”·“작품 광장”) 설정입니다. 위젯 자체는 앱 안이 아니라 홈 화면을 길게 눌러서 추가합니다. 세 위젯 모두 모양을 “앱 테마에 맞추기”·“색 선택”·“작품 선택” 중에서 고를 수 있습니다. “색 선택”에서는 배경색과 글자·아이콘 색을 지정할 수 있습니다. “작품 선택”에서는 프로젝트 목록 탭과 동일한 정렬·보기 방식·검색·즐겨찾기 필터를 사용해 작품을 고른 뒤, 재생 컨트롤이 있는 미리보기로 표시할 프레임까지 선택할 수 있습니다. 홈 화면 위젯은 Android판 기능으로 Windows판에는 없습니다.';

  @override
  String get colorPickerImportPaletteTooltip => '팔레트 가져오기';

  @override
  String get colorPickerSharePaletteTooltip => '공유';

  @override
  String get colorPickerShareViaFile => '파일로 공유';

  @override
  String colorPickerShareFailedSnackbar(String error) {
    return '공유에 실패했습니다: $error';
  }

  @override
  String get colorPickerShareViaQr => 'QR 코드로 공유';

  @override
  String get qrShareTooLargeHint => '이미지가 포함되거나 QR 코드에 담기 어려운 설정은 파일로 공유해 주세요.';

  @override
  String get colorPickerImportViaFile => '파일에서 선택';

  @override
  String colorPickerImportFailedSnackbar(String error) {
    return '가져오기에 실패했습니다: $error';
  }

  @override
  String get colorPickerImportViaQr => 'QR 코드 텍스트 붙여넣기';

  @override
  String get qrImportFailedError => '가져오기에 실패했습니다. 텍스트가 올바른지 확인해 주세요.';

  @override
  String get qrImportHint =>
      '상대방 기기에 표시된 QR 코드를 기본 카메라 앱 등으로 스캔한 후, 복사한 텍스트를 여기에 붙여넣어 주세요.';

  @override
  String get qrImportFieldHint => '스캔한 텍스트를 붙여넣기';

  @override
  String get qrImportPasteButton => '클립보드에서 붙여넣기';

  @override
  String get qrImportSubmitButton => '가져오기';

  @override
  String get qrShareHint =>
      '기본 카메라 앱 등으로 이 QR 코드를 스캔하면 텍스트를 복사할 수 있습니다. 상대방 기기에서 “가져오기”로 복사한 텍스트를 붙여넣어 주세요.';

  @override
  String get qrShareCopiedSnackbar => '텍스트를 복사했습니다';

  @override
  String get qrShareCopyButton => '텍스트 복사';

  @override
  String get toolbarItemBlur => '가우시안 흐림';

  @override
  String get toolbarItemMosaic => '모자이크';

  @override
  String get toolbarFingerSubtoolWarp => '왜곡';

  @override
  String get brushSettingsEdgeJitterTitle => '가장자리 번짐';

  @override
  String get filterNameInkPool => '먹물 고임';

  @override
  String get filterInkPoolColor => '색상';

  @override
  String get filterInkPoolRange => '범위';

  @override
  String get filterInkPoolCenterWidth => '중앙 두께';

  @override
  String get filterInkPoolMaxAngle => '최대 각도';

  @override
  String get filterInkPoolMaxAngleHint =>
      '선끼리 이 각도 이하로 만나는 모서리 안쪽에 먹물이 고입니다(90°는 예각과 직각, 180°는 둔각까지).';

  @override
  String filterInkPoolLayerNameSuffix(String name) {
    return '$name(먹물 고임)';
  }

  @override
  String get filterCanvasEyedropperTooltip => '캔버스에서 색상 선택';

  @override
  String get filterInkPoolEyedropperHint => '캔버스를 탭하여 먹물 고임 색상을 선택하세요';

  @override
  String get filterOutlineEyedropperHint => '캔버스를 탭하여 테두리 색상을 선택하세요';

  @override
  String get filterNameAutoLineart => '자동 선화';

  @override
  String get filterAutoLineartRoughWidth => '러프 선 굵기';

  @override
  String get filterAutoLineartOutputWidth => '선화 굵기';

  @override
  String get filterAutoLineartTaperLength => '테이퍼 길이';

  @override
  String get filterAutoLineartTaper => '선 끝 테이퍼';

  @override
  String get filterAutoLineartSmoothing => '부드럽게';

  @override
  String filterAutoLineartLayerNameSuffix(String name) {
    return '$name(자동 선화)';
  }

  @override
  String get customAutomationTitle => '자동 작업';

  @override
  String get customAutomationAdd => '자동 작업 새로 추가';

  @override
  String get customAutomationNewTitle => '새 자동 작업';

  @override
  String get customAutomationNameLabel => '이름';

  @override
  String get customAutomationStartRecording => '작업 기록 시작';

  @override
  String get customAutomationStopRecording => '작업 기록 중지';

  @override
  String get customAutomationRunConfirmTitle => '실행하시겠습니까?';

  @override
  String get customAutomationCurrentFrame => '현재 프레임에 실행';

  @override
  String get customAutomationAllFrames => '모든 프레임에 실행';

  @override
  String get customAutomationYes => '예';

  @override
  String get customAutomationNo => '아니요';

  @override
  String get customAutomationRenameTitle => '이름 변경';

  @override
  String get customAutomationDeleteTitle => '이 자동 작업을 삭제할까요?';

  @override
  String get customAutomationImport => '자동 작업 불러오기';

  @override
  String get customAutomationExport => '자동 작업 공유 / 내보내기';

  @override
  String get customAutomationRerecord => '다시 기록';

  @override
  String get customAutomationImportInvalid => '이 자동 작업 파일을 불러올 수 없습니다';

  @override
  String get customAutomationEmpty => '기록된 자동 작업이 없습니다';

  @override
  String customAutomationStepCount(int count) {
    return '$count단계';
  }

  @override
  String get customAutomationStopConfirmTitle => '자동 작업 등록을 중지할까요?';

  @override
  String get customAutomationStopConfirmContinue => '계속';

  @override
  String get customAutomationReviewHint => '저장 전에 단계 순서를 바꾸거나 삭제할 수 있습니다';

  @override
  String get customAutomationNoRecordedSteps => '기록된 작업이 없습니다';

  @override
  String get customAutomationCanvasStep => '캔버스 작업';

  @override
  String get customAutomationTimelineStep => '타임라인 작업';

  @override
  String get customAutomationBackToRecording => '기록으로 돌아가기';

  @override
  String get customAutomationStopConfirmStop => '중지';

  @override
  String get filterNameVhsNoise => 'VHS 노이즈';

  @override
  String get filterNameMosaic => '모자이크';

  @override
  String get filterNameGenericNoise => '노이즈';

  @override
  String get filterVhsNoiseStrength => '노이즈';

  @override
  String get filterVhsScanlineStrength => '주사선';

  @override
  String get filterVhsColorBleed => '색 번짐';

  @override
  String get filterVhsTracking => '트래킹';

  @override
  String get timelineEffectTypeVhsNoise => 'VHS 노이즈';

  @override
  String get customAutomationSpecifiedFrames => '지정한 프레임에서 실행';

  @override
  String get customAutomationFrameFrom => '시작 프레임';

  @override
  String get customAutomationFrameTo => '종료 프레임';

  @override
  String get customAutomationFrameRangeInvalid => '올바른 프레임 범위를 입력하세요.';

  @override
  String get customAutomationRunAction => '실행';

  @override
  String get customAutomationFavoriteAction => '즐겨찾기에 추가';

  @override
  String get customAutomationUnfavoriteAction => '즐겨찾기에서 제거';

  @override
  String get brushSettingsStrokeSection => '필감';

  @override
  String get brushSettingsEffectsSection => '외곽선·접힘·반복';

  @override
  String get brushSettingsPressureOnSection => '필압 ON';

  @override
  String get brushSettingsPressureOffSection => '필압 OFF';

  @override
  String get brushSettingsWeakPressureLabel => '약';

  @override
  String get brushSettingsStrongPressureLabel => '강';

  @override
  String get helpCustomAutomationTitle => '사용자 지정 자동 작업(동작 기록)';

  @override
  String get helpCustomAutomationDesc =>
      '캔버스나 타임라인에서 지원되는 동작을 이름이 있는 순서로 기록해 반복 실행하는 기능입니다. 자동 작업에서 새 항목을 추가해 기록을 시작하고, 중지 후 검토 화면에서 순서를 바꾸거나 단계를 삭제한 뒤 저장합니다. 저장한 자동 작업은 이름 변경, 다시 기록, 삭제, 즐겨찾기 필터링이 가능하며 JSON 파일로 내보내고 가져올 수도 있습니다. 캔버스 동작만 같은 한 프레임 안에서 기록한 자동 작업은 실행할 때 현재 프레임, 지정한 프레임 범위, 모든 프레임 중에서 선택할 수 있습니다. 타임라인 자동 작업이나 여러 프레임에 걸친 기록에는 프레임 범위 선택이 표시되지 않습니다. 기록·저장한 자동 조작을 실행하려면 프리미엄 또는 자동 조작 특전이 유효해야 합니다. 특전 기한이 끝나면 저장한 자동 조작은 남지만, 다시 실행하려면 유효한 특전이 필요합니다.';

  @override
  String get tipsOfficialAutomationPresetsTitle => '공식 자동 작업 프리셋을 그림에 맞게 조정하기';

  @override
  String get tipsOfficialAutomationPresetsDesc =>
      '“선화 작성(디지털)”은 자동 선화부터 먹물 고임까지의 처리를 묶은 프리셋입니다.\n확인 화면에서는 단계의 순서를 바꾸거나 삭제할 수 있고, 다시 기록하면 작업을 추가할 수 있습니다.\n편집 전에 설정을 내보내 두면 원래 상태로 되돌릴 수 있어 안심입니다.\n“선화 추출(아날로그)”는 색조 조정 → 이진화 → 명도로 투명화 순서로 처리합니다.\n“선화 색 트레이스”는 아래에 칠한 색을 선화로 가져와 흐림·복제·병합·색 트레이스 보정으로 선을 옆 채색보다 깊은 색으로 어우러지게 합니다. 공식 프리셋도 자동 조작이므로 실행이나 편집에는 프리미엄 또는 자동 조작 특전이 유효해야 합니다.';

  @override
  String get tipsTexturePrismVhsTitle => '질감, 프리즘, VHS는 복제 레이어에서 시험하기';

  @override
  String get tipsTexturePrismVhsDesc =>
      '질감 변경 필터는 오로라 홀로그램, 추출 골드, 플래티넘 실버, 빛나는 진주, 오로라 파스텔, 다크 레인보우를 바탕으로 밝기와 채도를 조정합니다. 프리즘은 블러와 무지개 방향으로 빛 띠를 만들고, VHS 노이즈는 노이즈·채도·밝기·대비를 조합해 오래된 테이프 느낌을 냅니다. 복제 레이어에서 하나씩 시험하면 비교하기 쉽고 마음에 든 설정을 즐겨찾기에 넣으면 빠르게 재사용할 수 있습니다. 질감 변경의 자동 입체는 기본으로 꺼져 있어 원래 그림의 명암에 따라 색이 바뀌고 음영은 그대로 유지됩니다. 켜면 형태에 맞춰 입체감과 음영을 자동으로 넣습니다.';

  @override
  String get customAutomationExecutionFailed =>
      '자동 작업을 완료하지 못했습니다. 설정과 대상 레이어를 확인하세요.';

  @override
  String get brushLateralRepeat => '가로 반복';

  @override
  String get brushLateralRepeatCount => '반복 개수';

  @override
  String get brushLateralRepeatSpacing => '가로 간격';

  @override
  String get brushOutline => '외곽선';

  @override
  String get brushOutlineWidth => '외곽선 두께';

  @override
  String get brushOutlineColor => '외곽선 색상';

  @override
  String get brushOutlineColorPicker => '색상 선택기';

  @override
  String get brushOutlineEyedropper => '스포이트';

  @override
  String get brushOutlineKeepOverlap => '겹침 유지';

  @override
  String get brushOutlineKeepOverlapHelp =>
      '켜면 획이 겹친 곳에도 외곽선을 그립니다. 끄면 겹친 곳에는 외곽선도 접힘선도 그리지 않고 전체의 바깥쪽에만 외곽선을 그립니다.';

  @override
  String get brushOutlineAccent => '강약';

  @override
  String get brushOutlineAccentWidth => '꼭짓점의 외곽선 두께';

  @override
  String get brushOutlineAccentHelp =>
      '획의 곡선 꼭짓점으로 갈수록 외곽선을 두껍게 합니다. 곡선의 시작과 끝은 외곽선 두께 그대로이고, 꼭짓점에서 이 두께가 되도록 서서히 두꺼워집니다(필압과 선 끝 테이퍼는 외곽선 두께를 바꾸지 않으므로 외곽선의 강약은 이것으로 줍니다). 펜을 떼면 반영됩니다.';

  @override
  String get brushFold => '접힘 모드';

  @override
  String get brushFoldCurveStart => '접힘선 커브 시작 위치';

  @override
  String get brushFoldLength => '접힘 길이';

  @override
  String get brushFoldMode => '접힘 유형';

  @override
  String get brushFoldModeWaveTopView => '웨이브 (위에서 보기)';

  @override
  String get brushFoldModeWaveLowAngle => '웨이브 (아래에서 보기)';

  @override
  String get brushFoldModeCurlRight => '오른쪽 컬';

  @override
  String get brushFoldModeCurlLeft => '왼쪽 컬';

  @override
  String get brushFoldModeCrescent => '초승달 컬';

  @override
  String get helpBrushFoldTitle => '브러시 접힘';

  @override
  String get helpBrushFoldDesc =>
      '브러시 설정에서 “외곽선”을 켜면 “접힘 모드”를 사용할 수 있습니다. 끄면 일반 외곽선 펜과 동일하게 그립니다. 켜면 그린 스트로크의 방향과 굽은 정도에 따라 외곽선 펜의 선 자체가 접히거나 말립니다. 물결을 자동으로 만드는 기능이 아닙니다. 굽은 곳마다 안쪽 윤곽에서 갈라져 구부러지다가 사라지는 접힘선이 들어갑니다. 같은 방향으로 계속 돌면 270°마다 은은한 접힘선이 들어갑니다. 접힘 유형은 5가지입니다. “웨이브 (위에서 보기)”는 먼저 그린 쪽을, “웨이브 (아래에서 보기)”는 나중에 그린 쪽을 앞으로 보냅니다. “오른쪽 컬”은 진행 방향의 오른쪽으로, “왼쪽 컬”은 왼쪽으로 말려 들어가듯 앞뒤를 정합니다. 기준은 화면 방향이 아니라 그린 방향입니다. “초승달 컬”은 그린 C자 곡선을 따라 초승달이 이어지는 모양으로 다듬습니다. “접힘 길이”는 접힘선의 길이(브러시 크기에 연동), “접힘 각도”는 스트로크 커브를 따르는 강도(50%에서 자연스럽게 연동), “접힘선 커브 시작 위치”는 소재의 보이는 두께(0%에서는 갈라지는 위치에서 바로 구부러짐)를 조정합니다. 외곽선 펜에서 필압과 들어가기·빠지기는 외곽선을 포함한 전체 모양만 바꾸며, 외곽선의 굵기와 색의 진하기는 변하지 않습니다. “외곽선”의 “겹침 유지”를 끄면 겹친 획은 이음매에 외곽선을 그리지 않고 이어지며(겹친 곳에는 접힘선도 그리지 않습니다), 전체의 바깥쪽에만 외곽선을 그립니다. “외곽선”의 “강약”을 켜면 획의 곡선 꼭짓점으로 갈수록 외곽선이 두꺼워집니다(곡선의 시작과 끝은 외곽선 두께 그대로이고 꼭짓점에서 “꼭짓점의 외곽선 두께”가 되도록 서서히 두꺼워지며, 펜을 떼면 반영됩니다).';

  @override
  String get tipsBrushFoldTitle => '머리카락이 접힐 때 앞에 보일 부분 고르기';

  @override
  String get tipsBrushFoldDesc =>
      '외곽선과 접힘 모드를 켜고, 먼저 초기값 그대로 완만한 S자를 그려 보세요. 먼저 그린 쪽을 앞으로 하려면 “웨이브 (위에서 보기)”, 나중에 그린 쪽이면 “웨이브 (아래에서 보기)”를 고릅니다. 말려 들어가는 모습을 그릴 때는 진행 방향의 오른쪽으로 말리는 “오른쪽 컬”과 왼쪽으로 말리는 “왼쪽 컬”을 비교하면 고르기 쉽습니다. C자 곡선을 이어서 그릴 때는 “초승달 컬”로 초승달의 이어짐을 다듬습니다. 어떤 유형이든 그린 굽이를 사용하므로 직선이 자동으로 물결로 바뀌지는 않습니다. 접힘선이 짧으면 “접힘 길이”를, 구부러짐이 부족하면 “접힘 각도”를 올리고, 머리카락이나 리본을 얇게 보이려면 “접힘선 커브 시작 위치”를 올리세요. 접힘 모드를 끄면 일반 스트로크로 돌아갑니다.';

  @override
  String get tipsFourPanelBrushTitle => '4컷 만화 브러시와 직선 자로 칸을 빠르게 만들기';

  @override
  String get tipsFourPanelBrushDesc =>
      '4컷 만화 브러시는 스트로크를 따라 가는 선의 사각형 칸을 배치합니다. 브러시 크기를 바꾸면 칸의 크기와 간격이 함께 바뀝니다. 직선 자를 켜고 가로 또는 세로로 그으세요.';

  @override
  String get canvasSelectionReferenceWorkingLayer => '작업 레이어만';

  @override
  String get canvasSelectionReferenceVisibleLayers => '표시 레이어 모두';

  @override
  String get brushTipSettingsTitle => '펜촉 및 이미지 소재';

  @override
  String get brushTipShapeLabel => '펜촉 모양';

  @override
  String get brushTipRound => '원형';

  @override
  String get brushTipSquare => '속이 빈 사각형';

  @override
  String get brushTipHexagon => '육각형';

  @override
  String get brushTipChain => '체인 고리';

  @override
  String get brushTipBallChain => '볼 체인';

  @override
  String get brushTipRelativeSpacing => '크기에 비례하는 간격';

  @override
  String get brushTipSpacingRatio => '크기 대비 간격';

  @override
  String get brushChainAspect => '고리 가로세로 비율';

  @override
  String get brushChainThickness => '고리 두께';

  @override
  String get brushNibFlat => '납작한 펜촉';

  @override
  String get brushNibAngle => '펜촉 각도';

  @override
  String get brushImagesAdd => '이미지 추가';

  @override
  String get brushImageInkLabel => '이미지의 그릴 부분';

  @override
  String get brushImageInkDark => '어두운 부분';

  @override
  String get brushImageInkLight => '밝은 부분';

  @override
  String get brushImageInkAlpha => '불투명한 부분';

  @override
  String get brushImageInkHelp =>
      '선택한 부분을 현재 색으로 그립니다. 여러 이미지를 등록하면 획마다 소재가 바뀝니다.';

  @override
  String get brushImageOrderLabel => '소재 선택 방식';

  @override
  String get brushImageOrderRandom => '무작위';

  @override
  String get brushImageOrderSequential => '등록 순서';

  @override
  String get brushImageOrderRandomPerStamp => '찍을 때마다 무작위';

  @override
  String get brushImageMoveUp => '위로 이동';

  @override
  String get brushImageMoveDown => '아래로 이동';

  @override
  String get brushImageRemove => '소재 제거';

  @override
  String get filterNoiseStyle => '노이즈 종류';

  @override
  String get filterNoiseColor => '컬러 노이즈';

  @override
  String get filterNoiseSeed => '패턴 시드';

  @override
  String get communityContentFilterTitle => '표시 필터';

  @override
  String get communityNotificationSettingsTitle => '알림 설정';

  @override
  String get communityHideGenerativeAiImageVideo =>
      '생성형 AI 이미지·동영상이 포함된 작품 숨기기';

  @override
  String get communityMutedWords => '숨길 제목 키워드';

  @override
  String get communityMutedWordsHint =>
      '제목에 해당 단어가 포함된 작품을 숨깁니다(게시자 이름과 태그는 제외). 단어를 하나씩 추가하고 수정하세요.';

  @override
  String get communityMutedTags => '숨길 태그';

  @override
  String get communityMutedTagsHint =>
      '작품 광장에서 일치하는 태그가 있는 작품을 숨깁니다. 태그를 하나씩 추가하세요. #은 필요하지 않습니다.';

  @override
  String get communityMuteAddNew => '새로 추가';

  @override
  String get communityScrollToTop => '맨 위로';

  @override
  String get communityPostPeriodTitle => '게시 기간';

  @override
  String get communityDurationFilterTitle => '동영상 길이';

  @override
  String get communitySavedSearches => '저장한 검색';

  @override
  String get communitySignInPromptTitle => 'Google 계정으로 로그인';

  @override
  String get communitySignInPromptBody =>
      '작품 게시와 관리, 팔로우, 북마크, 신고 기능을 사용하려면 Google 계정 연결이 필요합니다.';

  @override
  String get communitySignInPromptConnect => 'Google 계정 연결';

  @override
  String get communitySignInUnavailable =>
      'Google 로그인을 사용할 수 없어 연결을 시작할 수 없습니다.';

  @override
  String get communitySaveSearch => '현재 검색 저장';

  @override
  String get communitySavedSearchName => '검색 이름';

  @override
  String get communitySavedSearchLimit => '검색은 10개까지 저장할 수 있습니다';

  @override
  String get communitySavedSearchEmpty => '저장한 검색이 없습니다';

  @override
  String get communityDurationAny => '길이 제한 없음';

  @override
  String get communityDurationUpTo => 'N분 이하 (슬라이더)';

  @override
  String get communityDurationRange => 'N분 이상 N분 이하 (숫자 입력)';

  @override
  String communityDurationUpToMinutes(int count) {
    return '$count분 이하';
  }

  @override
  String get communityDurationMinimum => '최소 길이 (분)';

  @override
  String get communityDurationMaximum => '최대 길이 (분)';

  @override
  String get communityTagExactMatch => '검색어 완전 일치(끄면 부분 일치)';

  @override
  String get communityMinimumViews => '조회수';

  @override
  String get communityMinimumBookmarks => '북마크';

  @override
  String get communityPostPeriodAll => '전체 기간';

  @override
  String get communityPostPeriodToday => '오늘';

  @override
  String get communityPostPeriodWeek => '이번 주';

  @override
  String get communityPostPeriodMonth => '이번 달';

  @override
  String get communityPostPeriodYear => '올해';

  @override
  String get communityPostPeriodCustom => '날짜 범위 지정';

  @override
  String get communityPostPeriodChooseRange => '날짜 선택';

  @override
  String get communityMutedAuthors => '숨긴 사용자';

  @override
  String get communityMutedAuthorsEmpty => '숨긴 사용자가 없습니다';

  @override
  String get communityUnmuteAuthor => '이 사용자 다시 표시';

  @override
  String get communityMyWorksManagementHeading => '작품 관리';

  @override
  String get communityWorkTagsTitle => '작품 태그 관리';

  @override
  String get communityWorkTagsHint =>
      '태그를 추가·수정·삭제할 수 있습니다. 잠그면 다른 사용자가 수정할 수 없습니다. 수정·삭제하려면 먼저 잠금을 해제하세요.';

  @override
  String get communityWorkEditTag => '태그 수정';

  @override
  String get communityWorkTagChangeFailed => '태그를 변경하지 못했습니다';

  @override
  String get communityWorkTagNgWordsTitle => '태그 NG 단어';

  @override
  String communityWorkTagNgWordsHint(int max) {
    return '등록한 단어를 포함한 태그는 본인을 포함해 누구도 이 작품에 붙일 수 없고, 이름을 바꿔 그 형태로 만들 수도 없습니다. 등록하면 이미 붙어 있는 해당 태그는 잠긴 것도 함께 떨어집니다. 목록은 본인에게만 표시됩니다. 작품당 $max개까지입니다.';
  }

  @override
  String get communityWorkTagNgWordsEmpty => 'NG 단어가 없습니다';

  @override
  String get communityAddTagNgWordButton => 'NG 단어 추가';

  @override
  String get communityAddTagNgWordDialogTitle => 'NG 단어 추가';

  @override
  String get communityAddTagNgWordDialogHint => '붙이고 싶지 않은 단어를 입력';

  @override
  String get communityRemoveTagNgWordTooltip => 'NG 단어 삭제';

  @override
  String get communityRemoveTagNgWordConfirm => '이 NG 단어를 정말 삭제하시겠습니까?';

  @override
  String get communityWorkTagNgWordChangeFailed => 'NG 단어를 변경하지 못했습니다';

  @override
  String get communityErrorTagNgWordBlocked =>
      '이 작품에는 붙일 수 없는 태그입니다. 다른 태그로 해 주세요.';

  @override
  String get communityErrorOperatorNgBlocked =>
      '사용할 수 없는 표현이 포함되어 있습니다. 내용을 변경해 주세요.';

  @override
  String communityErrorTagNgWordLimitExceeded(int max) {
    return '태그 NG 단어는 작품당 $max개까지입니다.';
  }

  @override
  String get communityContainsGenerativeAiImageVideo => '생성형 AI 이미지·동영상 포함';

  @override
  String get communityContainsGenerativeAiImageVideoHelp =>
      '작품의 이미지 또는 동영상 생성에 생성형 AI를 사용한 경우 켜 주세요. 음성 합성 소프트웨어는 이 항목의 대상이 아닙니다.';

  @override
  String get communityAiImageVideoUpdateFailed =>
      '“생성형 AI 이미지·동영상 포함”을 변경하지 못했습니다. 연결 상태를 확인하고 다시 시도해 주세요.';

  @override
  String get communityRetry => '다시 시도';

  @override
  String get communityPlazaLoading => '작품을 불러오는 중…';

  @override
  String get communityPlazaLoadFailedTitle => '작품을 불러오지 못했습니다';

  @override
  String get communityPlazaLoadFailedBody => '통신 상태를 확인하고 다시 시도해 주세요.';

  @override
  String get communityPlazaEmptyTitle => '아직 작품이 없습니다';

  @override
  String get communityPlazaEmptyBody => 'NIARIM으로 만든 애니메이션을 게시하면 이곳에 표시됩니다.';

  @override
  String get communityReloadTooltip => '새로고침';

  @override
  String get communityGoogleSignInNotConfigured => 'Google 계정이 연결되어 있지 않습니다';

  @override
  String get communityGoogleAccountBusy =>
      '다른 Google 계정 작업을 처리하는 중입니다. 완료된 후 다시 시도해 주세요.';

  @override
  String get communityMyWorksTitle => '내 게시물';

  @override
  String get communityMyWorksViewAuthorPage => '내 작품 목록 페이지 보기';

  @override
  String get communityMyWorksAccountRequired => '작품 목록을 보려면 Google 계정을 연결하세요';

  @override
  String get communityMyWorksSettingsTitle => '작품 설정';

  @override
  String get communityMyWorksPublishInNiarim => '작품 광장에 공개';

  @override
  String get communityMyWorksOpenYoutubeStudio => 'YouTube Studio에서 동영상 관리';

  @override
  String get communityMyWorksYoutubeStudioHelp =>
      'YouTube 제목, 설명, 공개 범위, 썸네일 등은 \'YouTube 동영상 설정\'에서 바꿀 수 있습니다. 동영상 삭제와 그 밖의 설정은 YouTube Studio에서 합니다. YouTube 공개 범위는 작품 광장의 공개 여부와 별개입니다. 단, YouTube에서 동영상을 삭제하거나 비공개로 하면 작품 광장에도 표시되지 않습니다(YouTube Studio에서 바꾼 경우 보통 하루 이내). 작품 광장에 공개한 작품은 YouTube에서 공개 또는 일부 공개로 되돌리면 작품 광장에도 다시 표시됩니다. 작품 광장에 공개한 작품의 동영상을 YouTube에서 삭제하면 며칠 안에 작품 광장의 작품도 삭제되며, 삭제된 작품은 되돌릴 수 없습니다. 작품 광장에서 작품을 내리려면 \'작품 광장에 공개\'를 끄세요.';

  @override
  String get communityWorkYoutubeSettingsTitle => 'YouTube 동영상 설정';

  @override
  String get communityWorkYoutubeSettingsRowHelp =>
      'YouTube 제목, 설명, 공개 범위, 썸네일 등을 바꿀 수 있습니다.';

  @override
  String get communityWorkYoutubeSettingsNoPermission =>
      '이 동영상의 설정을 바꿀 수 없습니다. 게시할 때 사용한 Google 계정으로 로그인하고, Google 화면에서 YouTube 동영상 편집을 허용해 주세요.';

  @override
  String get communityWorkYoutubeSettingsNotFound =>
      'YouTube에서 이 동영상을 찾을 수 없습니다. 게시할 때 사용한 Google 계정으로 로그인했는지 확인해 주세요.';

  @override
  String get communityWorkYoutubeSettingsRejected =>
      'YouTube가 이 설정을 받아들이지 않았습니다. 제목, 설명, 공개 일시를 확인해 주세요.';

  @override
  String communityWorkYoutubeSettingsQuota(String date, String time) {
    return '오늘은 더 이상 YouTube 설정을 바꿀 수 없습니다. $date $time부터 다시 바꿀 수 있습니다.';
  }

  @override
  String get communityWorkYoutubeSettingsLoadFailed =>
      'YouTube에서 동영상 설정을 불러오지 못했습니다.';

  @override
  String get communityWorkYoutubeSettingsSaveFailed =>
      'YouTube에 설정을 저장하지 못했습니다. 다시 시도해 주세요.';

  @override
  String get communityWorkYoutubeSettingsSaved => 'YouTube 동영상 설정을 저장했습니다';

  @override
  String get communityWorkYoutubeSettingsSavedLater =>
      'YouTube 동영상 설정을 저장했습니다. 작품 광장에는 하루 이내에 반영됩니다.';

  @override
  String get communityWorkYoutubeSettingsThumbnailFailed =>
      '동영상 설정은 저장했지만 썸네일을 바꾸지 못했습니다.';

  @override
  String get communityWorkYoutubeSettingsScheduleOnlyPrivate =>
      '공개 일시를 지정할 수 있는 것은 YouTube에서 한 번도 공개한 적 없는 비공개 동영상뿐입니다.';

  @override
  String get communityWorkYoutubeSettingsThumbnailNote =>
      '저장하면 선택한 이미지가 YouTube 썸네일이 됩니다.';

  @override
  String get communityMyWorksYoutubeOpenFailed => 'YouTube Studio를 열 수 없습니다';

  @override
  String communityMyWorksOperationFailed(String reason) {
    return '작업 실패: $reason';
  }

  @override
  String get communityMyWorksBulkPublish => '선택 항목 일괄 공개';

  @override
  String get communityMyWorksBulkHide => '선택 항목 일괄 비공개';

  @override
  String communityMyWorksBulkResult(int success, int failed) {
    return '완료: $success / 실패: $failed';
  }

  @override
  String get communityMyWorksAccountNotConnected => '연결된 Google 계정 없음';

  @override
  String get communityMyWorksAddAccount => 'Google 계정 연결';

  @override
  String get communityMyWorksSwitchAccount => 'Google 계정 전환·추가';

  @override
  String get communityMyWorksLoading => '게시물을 불러오는 중…';

  @override
  String communityMyWorksLoadFailed(String reason) {
    return '내 게시물을 불러오지 못했습니다. $reason';
  }

  @override
  String communityAccountSwitchFailed(String reason) {
    return 'Google 계정을 전환하지 못했습니다. $reason';
  }

  @override
  String communitySignInFailed(String reason) {
    return 'Google 계정으로 로그인하지 못했습니다. $reason';
  }

  @override
  String get communityMyWorksDeletedCannotPublish =>
      'YouTube에서 삭제된 동영상은 작품 광장에 다시 공개할 수 없습니다';

  @override
  String get communityMyWorksStatusDeletedOnYoutube =>
      'YouTube에서 삭제됨 • 다시 공개할 수 없음';

  @override
  String get communityMyWorksStatusGoneOnYoutube =>
      'YouTube에서 찾을 수 없음 • 며칠 뒤 작품 광장에서 사라짐';

  @override
  String get communityMyWorksGoneOnYoutubeNotice =>
      'YouTube에서 동영상을 찾을 수 없습니다. 며칠 뒤 작품 광장에서 사라집니다.';

  @override
  String get communityMyWorksStatusYoutubePrivate =>
      '작품 광장 공개 중 • YouTube 동영상이 비공개라 일시적으로 숨겨짐';

  @override
  String get communityMyWorksStatusHiddenYoutubePrivate =>
      '작품 광장 비공개 • YouTube도 비공개';

  @override
  String get communityVisibilityPublishedBadge => '공개 중';

  @override
  String communityYoutubeVideoIdLabel(String videoId) {
    return 'YouTube 동영상 ID: $videoId';
  }

  @override
  String get communityPostTitleLabel => '제목';

  @override
  String get communityPostPickVideo => '동영상 선택';

  @override
  String get communityPostVideoHint =>
      '작품 목록에 내보낸 동영상에서 고를 수 있습니다. 공유 프로젝트를 포함해 아직 동영상으로 만들지 않은 프로젝트는 여기에서 내보낼 수 있습니다.';

  @override
  String get communityPostChooseVideoTitle => '게시할 동영상 고르기';

  @override
  String get communityPostExportedVideosHeading => '작품 목록의 동영상';

  @override
  String get communityPostNoExportedVideos =>
      '작품 목록에 동영상이 없습니다. \'프로젝트를 동영상으로 내보내기\'로 내보내면 여기에 표시됩니다.';

  @override
  String get communityPostExportProject => '프로젝트를 동영상으로 내보내기';

  @override
  String get communityPostExportProjectDesc => '내보낸 동영상은 작품 목록에도 남습니다';

  @override
  String get communityPostChooseProjectTitle => '내보낼 프로젝트 고르기';

  @override
  String get communityPostNoProjects => '프로젝트가 없습니다';

  @override
  String get exportUseForPost => '이 동영상으로 게시하기';

  @override
  String get exportForPostNote =>
      '내보낸 동영상을 바로 게시에 쓸 수 있습니다. GIF는 YouTube에 올릴 수 없어서 여기에서는 고를 수 없습니다.';

  @override
  String get communityPostOrientationDetected => '영상의 가로세로 비율에 따라 자동으로 선택했습니다';

  @override
  String get communityOrientationTitle => '화면 방향';

  @override
  String get communityOrientationHelp => '작품 광장의 가로 화면과 세로 화면 중 어디에 표시할지 선택합니다';

  @override
  String get communityPostOrientationDiffers => '영상의 가로세로 비율과 다른 방향을 선택했습니다';

  @override
  String get communityErrorOrientationNotSaved =>
      '화면 방향을 바꾸지 못했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get communityPostShowInPlaza => '작품 광장에 공개';

  @override
  String get communityPostShowInPlazaHelp =>
      '작품 광장에서의 공개 여부는 YouTube의 공개 범위와 별도로 관리됩니다.';

  @override
  String get communityPostUploadedHeading => 'YouTube에 업로드됨';

  @override
  String communityPostUploadedAccount(String email) {
    return 'Google 계정: $email';
  }

  @override
  String get communityPostNoReupload => '다시 시도해도 동영상은 다시 업로드되지 않습니다.';

  @override
  String get communityPostDiscardPending => '작품 광장 등록 취소';

  @override
  String get communityPostDiscardPendingConfirm =>
      '등록 대기 정보와 입력 내용이 삭제되어 여기에서 이 동영상의 등록을 이어갈 수 없습니다. YouTube에 업로드한 동영상은 그대로 남습니다.';

  @override
  String get communityPostPendingDiscarded =>
      '보류 중이던 작품 광장 등록을 취소했습니다. YouTube의 동영상은 삭제되지 않았습니다.';

  @override
  String get communityPostYoutubeSyntheticQuestion =>
      'YouTube에 알릴 사항: 실제와 구별하기 어려운 변경 또는 합성 콘텐츠가 포함되어 있나요?';

  @override
  String get communityPostYoutubeSyntheticHelp =>
      '예를 들어 실제 인물이 하지 않은 행동을 한 것처럼 보이게 하거나 일어나지 않은 일을 실제처럼 표현한 경우입니다.';

  @override
  String get communityPostYoutubeKidsQuestion =>
      'YouTube 시청자층 설정: 이 동영상은 아동용인가요?';

  @override
  String get communityPostYoutubeKidsHelp => '어린이를 대상으로 만든 동영상이라면 예를 선택하세요.';

  @override
  String get communityPostYoutubeDeclarationsRequired =>
      'YouTube의 변경 또는 합성 콘텐츠와 아동용 여부를 모두 선택하세요.';

  @override
  String get communityPostYoutubeDeclarationsStudio =>
      '업로드한 동영상의 변경 또는 합성 콘텐츠와 시청자층 설정은 YouTube Studio에서 확인하고 변경할 수 있습니다.';

  @override
  String get communityPostSubmitUpload => 'YouTube에 업로드하고 게시';

  @override
  String get communityPostSubmitRetry => '작품 광장 등록 다시 시도';

  @override
  String communityPostErrorLabel(String message) {
    return '오류: $message';
  }

  @override
  String communityPostDoneSnackbar(String videoId) {
    return '게시했습니다(YouTube 동영상 ID: $videoId)';
  }

  @override
  String communityPostRecoveredSnackbar(String videoId) {
    return '게시한 작품을 복구했습니다(YouTube 동영상 ID: $videoId)';
  }

  @override
  String get communityPostStatusPendingRestored =>
      '지난번에 YouTube에 업로드한 동영상이 있습니다. 작품 광장 등록만 다시 시도할 수 있습니다.';

  @override
  String get communityPostStatusPendingUnavailable =>
      '보류 중인 YouTube 동영상이 삭제되었거나 찾을 수 없어 복구할 수 없습니다. 새 동영상을 선택해 주세요.';

  @override
  String get communityPostStatusRecovered => '게시한 작품을 복구했습니다';

  @override
  String get communityPostStatusCompleted => '게시가 완료되었습니다';

  @override
  String get communityPostStatusCheckingAccount => 'Google 계정을 확인하는 중…';

  @override
  String get communityPostStatusCheckingRegistration => '작품 광장 등록 상태를 확인하는 중…';

  @override
  String get communityPostStatusSyncingAiFlag =>
      '게시한 작품의 “생성형 AI 이미지·동영상 포함” 설정을 동기화하는 중…';

  @override
  String get communityPostStatusSyncingVisibility => '게시한 작품의 공개 상태를 동기화하는 중…';

  @override
  String get communityPostStatusUploading => 'YouTube에 업로드하는 중…';

  @override
  String get communityPostCancelUpload => '업로드 취소';

  @override
  String get communityPostKeepUploading => '업로드 계속';

  @override
  String get communityPostCancelUploadConfirm =>
      '업로드를 취소하시겠습니까? 입력한 내용은 이 화면에 남습니다.';

  @override
  String get communityPostStatusUploadCancelled =>
      '업로드가 취소되었습니다. 완료 직전에 취소했다면 다시 시도하기 전에 YouTube Studio에서 동영상을 확인하세요.';

  @override
  String get communityPostStatusRegistering =>
      'YouTube 업로드가 완료되었습니다. 작품 광장에 등록하는 중…';

  @override
  String get communityPostStatusUploadFailed => '업로드에 실패했습니다';

  @override
  String get communityPostStatusRegistrationRetryable =>
      'YouTube에 동영상이 저장되어 있습니다. 작품 광장 등록만 다시 시도할 수 있습니다.';

  @override
  String get communityPostStatusRegistrationClosed =>
      '이 동영상은 작품 광장에 등록할 수 없습니다. YouTube에는 업로드한 그대로 남아 있습니다. 등록을 취소하면 새 동영상을 선택할 수 있습니다.';

  @override
  String get communityPostErrorNoVideo => '게시할 동영상을 선택해 주세요';

  @override
  String get communityPostErrorNoTitle => '제목을 입력해 주세요';

  @override
  String get communityPostErrorServerNotConfigured =>
      '작품 광장 서버가 설정되어 있지 않아 게시할 수 없습니다';

  @override
  String get communityPostErrorPendingVideoUnavailable =>
      'YouTube 동영상을 찾을 수 없습니다. 이 동영상의 작품 광장 등록은 다시 시도할 수 없습니다.';

  @override
  String communityPostErrorUploadedByAccount(String email) {
    return '이 동영상은 $email 계정으로 업로드되었습니다. 해당 Google 계정으로 전환한 후 작품 광장 등록을 다시 시도해 주세요.';
  }

  @override
  String get communityPostErrorUploadedByAnotherAccount =>
      '이 동영상은 다른 Google 계정으로 업로드되었습니다. 해당 계정으로 전환한 후 작품 광장 등록을 다시 시도해 주세요.';

  @override
  String communityPostErrorAccountChanged(String email) {
    return '처리 도중에 Google 계정이 바뀌었습니다. $email 계정으로 돌아간 후 다시 시도해 주세요.';
  }

  @override
  String get communityPostErrorYoutubePermission => 'YouTube 게시 권한을 받지 못했습니다';

  @override
  String get communityPostErrorNoVideoId => 'YouTube에서 동영상 ID를 받지 못했습니다';

  @override
  String get communityShortsEndBehaviorTooltip => '재생 종료 시 동작';

  @override
  String get communityShortsEndBehaviorLoop => '같은 동영상 반복 재생';

  @override
  String get communityShortsEndBehaviorAutoAdvance => '다음 동영상으로 자동 이동';

  @override
  String get communityErrorNetwork => '연결하지 못했습니다. 연결 상태를 확인하고 다시 시도해 주세요.';

  @override
  String get communityErrorSignInRequired =>
      'Google 계정으로 로그인해야 합니다. 다시 로그인한 후 시도해 주세요.';

  @override
  String get communityErrorForbidden => '이 작업을 할 권한이 없습니다.';

  @override
  String get communityErrorNotFound => '대상을 찾을 수 없습니다. 삭제되었을 수 있습니다.';

  @override
  String get communityErrorRateLimited => '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get apiErrorTooManyActions =>
      '짧은 시간에 작업이 너무 많았습니다. 잠시 기다린 후 다시 시도해 주세요.';

  @override
  String get communityErrorServer => '서버에 문제가 발생했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get communityErrorGeneric => '문제가 발생했습니다. 다시 시도해 주세요.';

  @override
  String get fileFailureReasonAccess => '파일을 읽거나 쓸 수 없습니다';

  @override
  String get fileFailureReasonFormat => '파일 형식이 다르거나 손상되었습니다';

  @override
  String get fileFailureReasonOther => '예기치 않은 문제가 발생했습니다';

  @override
  String get fileFailureReasonEncoding => '이 기기에는 동영상을 인코딩하는 데 필요한 기능이 없습니다';

  @override
  String communityErrorTagLimitExceeded(int max) {
    return '태그는 작품당 최대 $max개까지 붙일 수 있습니다.';
  }

  @override
  String get communityErrorTagTooLong =>
      '태그가 너무 길어서 등록할 수 없습니다. 짧게 줄인 후 다시 시도해 주세요.';

  @override
  String get communityErrorTagUpdateConflict =>
      '다른 사람이 동시에 태그를 변경했습니다. 다시 시도해 주세요.';

  @override
  String get communityErrorWorkChanged => '작품이 다른 작업으로 업데이트되었습니다. 다시 시도해 주세요.';

  @override
  String get communityErrorVideoNotFound => 'YouTube 동영상을 찾을 수 없습니다.';

  @override
  String get communityErrorVideoNotRecent => '작품 광장에는 방금 업로드한 동영상만 등록할 수 있습니다.';

  @override
  String get communityErrorVideoAgeRestricted =>
      '이 동영상은 YouTube에서 연령 제한이 걸려 있어 작품 광장에 게시할 수 없습니다.';

  @override
  String get communityErrorVideoAlreadyRegistered =>
      '이 동영상은 이미 다른 사용자가 작품 광장에 등록했습니다.';

  @override
  String get communityErrorWorkDeleted => '이 동영상은 작품 광장에서 삭제되어 다시 등록할 수 없습니다.';

  @override
  String get communityErrorVideoRegistrationConflict =>
      '다른 요청이 동시에 이 동영상을 등록하고 있었습니다. 내 게시물을 새로고침한 후 다시 시도해 주세요.';

  @override
  String communityErrorPostQuotaUntil(String date, String time) {
    return '하루 게시 한도에 도달했습니다. $date $time부터 다시 게시할 수 있습니다.';
  }

  @override
  String get communityErrorPostingSuspended =>
      '이용약관을 위반하는 게시가 계속되어 작품 광장 게시를 정지했습니다. 이의가 있으시면 문의 양식 또는 이메일(support@miranima-studio.com)로 보내 주세요.';

  @override
  String get communityErrorSignInCanceled => '로그인이 취소되었습니다.';

  @override
  String get communityErrorGoogleSignIn =>
      'Google 로그인을 완료하지 못했습니다. 다시 시도해 주세요.';

  @override
  String get communityErrorYoutubeUpload =>
      'YouTube 업로드에 실패했습니다. 연결 상태를 확인하고 다시 시도해 주세요.';

  @override
  String get communityErrorYoutubeThumbnail =>
      'YouTube에 썸네일을 설정하지 못했습니다. 다른 이미지를 선택하거나 자동 썸네일을 사용해 주세요.';

  @override
  String get communityErrorVideoFile => '동영상 파일을 읽지 못했습니다. 동영상을 다시 선택해 주세요.';

  @override
  String get communityErrorUnsupported => '이 기기에서는 지원되지 않는 작업입니다.';

  @override
  String get canvasLassoSnapToLines => '선에 스냅';

  @override
  String get canvasLassoGapTolerance => '선화 간격 허용';

  @override
  String get filterBackToList => '필터 목록으로';

  @override
  String get filterPanelCollapse => '패널 접기';

  @override
  String get filterPanelExpand => '패널 펼치기';

  @override
  String get customAutomationShowAll => '모두 표시';

  @override
  String get customAutomationFavoritesOnly => '즐겨찾기만';

  @override
  String get customAutomationBuiltinDraftToLineart => '선화 작성(디지털)';

  @override
  String get customAutomationBuiltinAnalogLineart => '선화 추출(아날로그)';

  @override
  String get customAutomationBuiltinLineartColorTrace => '선화 색 트레이스';

  @override
  String customAutomationStepFrame(int frame) {
    return '$frame번 프레임으로 이동';
  }

  @override
  String get customAutomationStepAddFrame => '프레임 추가';

  @override
  String customAutomationStepBrushSize(String size) {
    return '브러시 굵기 ${size}px';
  }

  @override
  String customAutomationStepBrushOpacity(int opacity) {
    return '브러시 불투명도 $opacity%';
  }

  @override
  String customAutomationStepToolStrength(int value) {
    return '도구 강도 $value';
  }

  @override
  String customAutomationStepTool(String tool) {
    return '도구: $tool';
  }

  @override
  String customAutomationStepColor(String color) {
    return '그리기 색 $color';
  }

  @override
  String customAutomationStepFilter(String name) {
    return '필터 적용: $name';
  }

  @override
  String get customAutomationStepColorsBelowClipped => '아래 채색의 색을 선화에 클리핑';

  @override
  String get customAutomationStepDuplicateLayer => '레이어 복제';

  @override
  String get customAutomationStepMergeDown => '아래 레이어와 병합';

  @override
  String get customAutomationStepColorTraceAdjust => '색 트레이스 보정';

  @override
  String get customAutomationStepVisibleComposite =>
      '보이는 레이어를 합친 새 레이어를 맨 위에 만들기';

  @override
  String get brushFoldAngle => '접힘 각도';

  @override
  String get brushFoldModeHelp => '스트로크를 따라 접히는 방식을 선택합니다.';

  @override
  String get brushFoldLengthHelp => '접힘이 뻗는 길이를 조정합니다. 브러시 크기에 연동됩니다.';

  @override
  String get brushFoldAngleHelp =>
      '스트로크 커브에 대한 접힘의 강도를 조정합니다. 50%에서 스트로크 커브에 자연스럽게 연동됩니다.';

  @override
  String get brushFoldDepartureAngle => '접힘선 시작 각도';

  @override
  String get brushFoldDepartureAngleHelp =>
      '0°에서는 윤곽선 방향을 따릅니다. 양수는 안쪽으로, 음수는 바깥쪽으로 기울입니다.';

  @override
  String get brushFoldCurveStartHelp =>
      '접힘선이 구부러지기 시작하는 위치를 조정합니다. 0%에서는 처음부터 구부러지고 100%에서는 직선으로 유지됩니다.';

  @override
  String get filterAutoLineartAddPointTooltip => '제어점 추가';

  @override
  String get filterAutoLineartDeletePointTooltip => '제어점 삭제';

  @override
  String get filterAutoLineartDeletePointConfirm => '이 제어점을 삭제할까요?';

  @override
  String get filterPrismDescription =>
      '참조 레이어의 불투명 영역을 6등분해 색칠 → 가우시안 흐림 → 선형 닷지';

  @override
  String get filterPrismBlurAmount => '블러 양';

  @override
  String get filterPrismColorDirection => '색 방향';

  @override
  String get filterFisheyeRadius => '반경';

  @override
  String get filterNameSphereShading => '구체 음영';

  @override
  String get filterSphereModeSeparate => '그림자와 빛을 따로';

  @override
  String get filterSphereModeCombined => '하나로 묶어서';

  @override
  String get filterSphereCombinedHint =>
      '그림자 색에서 빛 색으로 이어지는 그라데이션을 블렌드 모드 하나로 겹칩니다. 하드 라이트라면 중간 회색보다 어두운 색은 어둡게, 밝은 색은 밝게 합니다.';

  @override
  String get filterSphereShadowColor => '그림자 색';

  @override
  String get filterSphereLightColor => '빛 색';

  @override
  String get filterSphereShadowBlend => '그림자 블렌드 모드';

  @override
  String get filterSphereLightBlend => '빛 블렌드 모드';

  @override
  String get filterSphereBlend => '블렌드 모드';

  @override
  String get filterSphereLightX => '빛 위치 X';

  @override
  String get filterSphereLightY => '빛 위치 Y';

  @override
  String get filterSphereLightWidth => '빛 크기 X';

  @override
  String get filterSphereLightHeight => '빛 크기 Y';

  @override
  String get filterSphereLightBlur => '빛 쪽 흐림';

  @override
  String get filterSphereShadowBlur => '그림자 쪽 흐림';

  @override
  String get filterSphereCanvasHint =>
      '캔버스 위의 +로 빛을 옮기고, 둥근 손잡이로 크기를 바꿀 수 있습니다. 그림자와 빛은 그려진 곳에만 들어갑니다.';

  @override
  String get filterNameWatercolorBorder => '수채 경계';

  @override
  String get filterWatercolorBorderRange => '범위';

  @override
  String get filterWatercolorBorderBlur => '흐림 폭';

  @override
  String get filterWatercolorBorderDarken => '가장자리 농도';

  @override
  String get filterWatercolorBorderColorEdges => '색 경계에도 적용';

  @override
  String get filterWatercolorBorderHint =>
      '칠한 부분의 가장자리에만 색이 고여 진해지면서, 마른 수채화처럼 됩니다(작업 레이어에 바로 그립니다. 가장자리 안쪽은 칠한 그대로입니다). 범위: 가장자리에서 안쪽으로 어디까지 진하게 할지. 가장자리 농도: 가장자리에 고이는 색의 농도. 흐림 폭: 농도가 얼마나 부드럽게 바뀔지.';

  @override
  String get filterNameMonitor => '모니터 화면';

  @override
  String get filterMonitorSize => '픽셀 크기';

  @override
  String get filterMonitorDistance => '보는 거리';

  @override
  String get filterMonitorGlow => '빛 번짐';

  @override
  String get filterMonitorVignette => '비네트';

  @override
  String get filterMonitorFlicker => '깜빡임';

  @override
  String get filterMonitorHint =>
      '그림을 모니터 너머로 보는 듯한 질감으로 만듭니다. 픽셀 크기: 작으면 PC 모니터나 TV의 촘촘한 픽셀, 크면 라이브 공연장 대형 LED 전광판의 둥근 알갱이가 됩니다. 보는 거리: 가까우면 알갱이와 그 사이의 틈이 또렷하고 색이 빨강·초록·파랑으로 나뉘며, 멀면 알갱이가 어우러지고 밝은 곳의 빛이 넓게 번집니다. 빛 번짐: 밝은 곳에서 빛이 번지는 정도. 비네트: 네 모서리가 어두워지는 정도.';

  @override
  String get filterMonitorFlickerHint =>
      '밝은 띠가 화면을 천천히 흘러가고 밝기가 살짝 흔들립니다. 같은 프레임은 항상 같은 모습입니다.';

  @override
  String get filterNameValue => '밸류 맞추기';

  @override
  String get filterValueTargetLuminance => '기준 휘도';

  @override
  String get filterValueAmount => '적용량';

  @override
  String get filterValueDescription =>
      '색상과 색감을 가능한 한 유지하면서 그림 전체의 휘도를 설정한 기준 휘도에 맞춥니다. 적용량을 낮출수록 원래 휘도가 더 남고, 채도로 색감의 강도를 조정할 수 있습니다.';

  @override
  String get filterFisheyeCanvasHint =>
      '캔버스 위의 +로 중심을, 원 위의 둥근 손잡이로 반경을 바꿀 수 있습니다.';

  @override
  String get filterCenterX => '중심 X';

  @override
  String get filterCenterY => '중심 Y';

  @override
  String get filterAxisX => 'X축';

  @override
  String get filterAxisY => 'Y축';

  @override
  String get filterAxisZ => 'Z축';

  @override
  String get filterBgBlendAutoLight => '광원 방향 자동 추정';

  @override
  String get filterBgBlendStrength => '어우러짐 강도';

  @override
  String get filterBgBlendLightStrength => '주광원 강도';

  @override
  String get filterBgBlendShadowStrength => '그림자 강도';

  @override
  String get filterBgBlendAmbient => '환경광';

  @override
  String get filterBgBlendBounce => '아래쪽 반사광';

  @override
  String get filterBgBlendColorSpill => '국소적인 색 번짐';

  @override
  String get filterBgBlendSoftness => '빛의 부드러움';

  @override
  String get filterBgBlendSecondary => '보조 광원';

  @override
  String get filterBgBlendMaterialProtection => '재질 보호';

  @override
  String get filterBgBlendToneMatch => '배경의 밝기·색감에 맞추기';

  @override
  String get filterBgBlendSamplingBand => '주변 샘플링 범위';

  @override
  String get canvasAutofillCheckView => '자동 채색 확인 표시';

  @override
  String get canvasAutofillCheckNormal => '일반 표시';

  @override
  String get canvasAutofillCheckParts => '파트 구분 확인';

  @override
  String get canvasAutofillCheckSilhouette => '실루엣 확인';

  @override
  String get canvasBackgroundColorChoices => '흰색 / 투명 / 다른 색';

  @override
  String get canvasBackgroundColorHiddenWhileTransparent =>
      '캔버스를 투명으로 표시하는 동안에는 배경색이 캔버스에 나타나지 않습니다(내보내기에는 사용됩니다)';

  @override
  String get canvasBackgroundTransparent => '투명';

  @override
  String get backgroundColorOther => '다른 색';

  @override
  String get canvasTimelineModeTooltip => '타임라인 모드';

  @override
  String get startupFailedTitle => 'NIARIM을 시작할 수 없습니다';

  @override
  String get startupFailedBody =>
      '저장된 작품과 설정은 그대로 남아 있습니다. 다시 시도해 주세요. 계속 발생하면 상세 내용을 복사해 개발자에게 알려 주세요.';

  @override
  String get startupFailedRetry => '다시 시도';

  @override
  String get startupFailedRetrying => '시작하는 중…';

  @override
  String get startupFailedCopyDetails => '상세 내용 복사';

  @override
  String get startupFailedDetailsCopied => '상세 내용을 복사했습니다';

  @override
  String get startupFailedDetails => '상세 내용';

  @override
  String get errorViewTitle => '이 부분을 표시하는 중 오류가 발생했습니다';

  @override
  String get errorViewBody =>
      '작업 중인 데이터는 보존되어 있습니다. 이전 화면으로 돌아가 다시 시도해 주세요. 아래 내용을 개발자에게 알려 주시면 원인을 찾는 데 도움이 됩니다.';

  @override
  String get homeWorksLoadFailed => '내보낸 작품 목록을 불러오지 못했습니다';

  @override
  String get newProjectCreating => '만드는 중…';

  @override
  String get newProjectCreateFailed =>
      '프로젝트를 저장하지 못했습니다. 저장 공간과 저장 위치를 확인한 후 다시 시도해 주세요.';

  @override
  String get communityCreatorLabel => '작성자';

  @override
  String get communityThresholdAny => '조건 없음';

  @override
  String communityMinimumViewsOption(String count) {
    return '조회수 $count회 이상';
  }

  @override
  String communityMinimumBookmarksOption(String count) {
    return '북마크 $count개 이상';
  }

  @override
  String get communityTileSize => '작품 타일 크기';

  @override
  String get communityMutedWordsEmpty => '숨긴 키워드가 없습니다';

  @override
  String get communityMutedTagsEmpty => '숨긴 태그가 없습니다';

  @override
  String get communityMuteShort => '숨기기';

  @override
  String get communityMuteConfirmTitle => '이 사용자를 숨길까요?';

  @override
  String get communityMuteConfirmBody => '이 사용자의 작품이 표시되지 않습니다.';

  @override
  String get communityMuteConfirmAction => '숨기기';

  @override
  String get communityUnmuteConfirmTitle => '이 사용자를 다시 표시할까요?';

  @override
  String get communityUnmuteConfirmAction => '다시 표시';

  @override
  String get communityMuteNo => '아니요';

  @override
  String get communityMuteDone => '사용자를 숨겼습니다';

  @override
  String get communityUnmuteDone => '사용자를 다시 표시했습니다';

  @override
  String communityFollowerMilestone(String count) {
    return '팔로워가 $count명에 도달했습니다';
  }

  @override
  String communityBookmarkMilestone(String title, String count) {
    return '“$title” 작품의 북마크가 $count개에 도달했습니다';
  }

  @override
  String communityNoticeRankingPlaced(
    String title,
    String period,
    String side,
    int place,
  ) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'daily': '일간',
      'weekly': '주간',
      'monthly': '월간',
      'other': '연간',
    });
    String _temp1 = intl.Intl.selectLogic(side, {
      'portrait': '세로 화면',
      'other': '가로 화면',
    });
    return '“$title” 작품이 $_temp0 랭킹($_temp1)에서 $place위에 올랐습니다';
  }

  @override
  String communityNoticeRankingPlacedNoTitle(
    String period,
    String side,
    int place,
  ) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'daily': '일간',
      'weekly': '주간',
      'monthly': '월간',
      'other': '연간',
    });
    String _temp1 = intl.Intl.selectLogic(side, {
      'portrait': '세로 화면',
      'other': '가로 화면',
    });
    return '작품이 $_temp0 랭킹($_temp1)에서 $place위에 올랐습니다';
  }

  @override
  String get communityNoticeRankingPlacedGeneric => '작품이 랭킹에 올랐습니다';

  @override
  String get communityPushRankingLabel => '랭킹 진입 알림';

  @override
  String get communitySearchHistory => '검색 기록';

  @override
  String get communitySearchHistoryEmpty => '검색 기록이 없습니다';

  @override
  String get communityDeleteSavedSearchConfirm => '저장된 검색 조건을 삭제할까요?';

  @override
  String get communitySortLabel => '정렬';

  @override
  String get homeTrashOperationFailed =>
      '작업을 완료하지 못했습니다. 저장 공간을 확인하고 다시 시도해 주세요.';

  @override
  String get homeTrashWorking => '처리 중…';

  @override
  String get commonShowExplanation => '설명 보기';

  @override
  String get homeViewModeTooltip => '표시 형식과 크기';

  @override
  String homeMovedToTrashSnackbar(int count) {
    return '$count개 항목을 휴지통으로 이동했습니다';
  }

  @override
  String get homeUndoAction => '실행 취소';

  @override
  String homeTrashMoveUndone(int count) {
    return '$count개 항목을 휴지통에서 복원했습니다';
  }

  @override
  String homeCutSnackbar(int count) {
    return '$count개 항목을 잘라냈습니다. 옮길 곳을 열고 화면 하단 막대의 붙여넣기를 누르세요.';
  }

  @override
  String homeCopiedSnackbar(int count) {
    return '$count개 항목을 복사했습니다. 붙여넣을 곳을 열고 화면 하단 막대의 붙여넣기를 누르세요.';
  }

  @override
  String homePastedSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 항목을 붙여넣었습니다.',
    );
    return '$_temp0';
  }

  @override
  String homePasteUndoneToTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '붙여넣기를 취소했습니다. 복제한 $count개 항목을 휴지통으로 이동했습니다.',
    );
    return '$_temp0';
  }

  @override
  String homePasteUndoneMovedBack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '붙여넣기를 취소하고 $count개 항목을 원래 위치로 되돌렸습니다.',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedIntoSelf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '폴더 $count개는 자기 자신이나 그 안으로 옮길 수 없어 잘라낸 상태로 남겨 두었습니다.',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '원본 작품이나 폴더가 없어 $count개 항목을 붙여넣지 못했습니다(휴지통으로 이동했거나 삭제됨).',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedFavorite(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count개 항목은 즐겨찾기한 작품이나 폴더(또는 그것이 들어 있는 폴더)라 휴지통으로 옮기지 않고 남겨 두었습니다. 즐겨찾기를 해제한 뒤 다시 붙여넣어 주세요.',
    );
    return '$_temp0';
  }

  @override
  String get homePasteToTrashKeepsFavorites =>
      '다음 항목은 즐겨찾기한 작품이나 폴더(또는 그것이 들어 있는 폴더)라 휴지통으로 옮기지 않고 남겨 둡니다:';

  @override
  String get homeTrashFolderHoldsFavorite =>
      '즐겨찾기한 작품이나 폴더가 들어 있는 폴더는 휴지통으로 옮길 수 없습니다. 먼저 안에 있는 항목의 즐겨찾기를 해제해 주세요.';

  @override
  String homePasteSkippedFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 항목을 붙여넣지 못했습니다. 저장 공간을 확인하고 다시 시도해 주세요.',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedPartial(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 항목은 일부만 붙여넣었습니다. 목록을 확인하고 다시 시도해 주세요.',
    );
    return '$_temp0';
  }

  @override
  String get homeCutPendingHint => '잘라냄(붙여넣기 대기 중)';

  @override
  String projectDuplicateName(String name) {
    return '$name (사본)';
  }

  @override
  String projectDuplicateNameNumbered(String name, int number) {
    return '$name (사본 $number)';
  }

  @override
  String projectDuplicatedSnackbar(String name) {
    return '복제본을 만들었습니다: $name';
  }

  @override
  String get homeSelectionOneAtATime =>
      '이 탭에서는 한 번에 하나씩만 잘라내거나 복사할 수 있습니다. 하나만 선택해 주세요.';

  @override
  String homeTrashCutUnavailable(String restore) {
    return '휴지통의 항목은 잘라낼 수 없습니다. 원래 위치로 되돌리려면 “$restore” 버튼을 눌러 주세요.';
  }

  @override
  String get homeTrashCopyOneAtATime =>
      '휴지통에서는 한 번에 하나씩만 복사할 수 있습니다. 하나만 선택해 주세요.';

  @override
  String get homeShareFileNameTaken => '같은 이름의 공유 파일이 있습니다. 다른 이름을 입력해 주세요.';

  @override
  String get homeShareFileRenameFailed => '이름을 바꾸지 못했습니다. 다시 시도해 주세요.';

  @override
  String get homeWorkFileNameTaken => '같은 이름의 작품 파일이 있습니다. 다른 이름을 입력하세요.';

  @override
  String get homeDrawerTutorial => '사용법';

  @override
  String get themeColorAccentText => '강조 글자·아이콘 색';

  @override
  String get projectDetailNotFoundBackToList => '프로젝트 목록으로';

  @override
  String projectListNoMatchTitle(String query) {
    return '“$query”에 해당하는 작품이 없습니다';
  }

  @override
  String get projectListNoMatchNameHint =>
      '모든 폴더에서 이름으로 찾습니다. 대문자와 소문자, 전각과 반각은 구별하지 않습니다.';

  @override
  String get projectListNoMatchTagHint => '모든 폴더에서 작품의 태그로 찾습니다.';

  @override
  String get projectListClearSearch => '검색 지우기';

  @override
  String get projectListNoFavoritesTitle => '즐겨찾기한 작품이 없습니다';

  @override
  String get projectListNoFavoritesHint =>
      '작품이나 폴더 메뉴에서 “즐겨찾기 등록”을 선택하면 여기에 표시됩니다.';

  @override
  String get projectListShowAll => '모두 보기';

  @override
  String get projectListEmptyFolderTitle => '이 폴더는 비어 있습니다';

  @override
  String projectListNoFavoriteMatchTitle(String query) {
    return '“$query”에 해당하는 즐겨찾기가 없습니다';
  }

  @override
  String get projectListNoFavoritesInFolderTitle => '이 폴더에는 즐겨찾기가 없습니다';

  @override
  String get projectListNoFavoritesOutsideFoldersTitle => '폴더 밖에는 즐겨찾기가 없습니다';

  @override
  String projectListUpdatedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '$dateString 수정';
  }

  @override
  String projectListFolderCreatedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '$dateString 생성';
  }

  @override
  String projectListInFolder(String path) {
    return '폴더: $path';
  }

  @override
  String get homeProjectsLoadFailed => '프로젝트를 불러오지 못했습니다';

  @override
  String get homeOutgoingSharesLoadFailed => '생성한 공유 파일을 불러오지 못했습니다';

  @override
  String get settingsErrorLogTitle => '오류 기록';

  @override
  String get settingsErrorLogSubtitle => '문제를 알릴 때 앱에서 발생한 오류를 확인하고 복사할 수 있습니다';

  @override
  String get errorLogHint =>
      '앱을 연 뒤 발생한 오류를 최신순으로 최대 20건 표시합니다. 이메일 주소와 로그인 정보는 가려져 있습니다.';

  @override
  String savedListUnreadableNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '저장된 항목 중 $count개를 읽지 못했습니다. 원래 데이터는 지우지 않고 남겨 두었으며, 다음에 앱을 시작할 때 다시 읽기를 시도합니다.',
    );
    return '$_temp0';
  }

  @override
  String get errorLogEmpty => '기록된 오류가 없습니다';

  @override
  String get errorLogCopyAll => '모두 복사';

  @override
  String get errorLogCopied => '오류 기록을 복사했습니다';

  @override
  String get errorLogClear => '기록 지우기';

  @override
  String get errorLogCleared => '오류 기록을 지웠습니다';

  @override
  String get tutorialSkip => '건너뛰기';

  @override
  String get tutorialNext => '다음';

  @override
  String tutorialPageIndicator(int current, int total) {
    return '$total쪽 중 $current쪽';
  }

  @override
  String get tutorialPage1Title => 'NIARIM에 오신 것을 환영합니다';

  @override
  String get tutorialPage1Step1 => '그림 한 장을 \'프레임\'에 그립니다.';

  @override
  String get tutorialPage1Step2 => '조금씩 움직임을 바꾼 프레임을 이어 붙입니다.';

  @override
  String get tutorialPage1Step3 => '이어서 재생하면 애니메이션이 되고, 동영상으로 내보낼 수 있습니다.';

  @override
  String get tutorialPage2Title => '작품 만들기';

  @override
  String get tutorialPage2Step1 => '홈의 ＋ 버튼을 누릅니다';

  @override
  String get tutorialPage2Step2 =>
      '\'새 프로젝트\'를 고르고 이름과 크기를 정한 뒤 \'만들기\'를 누릅니다.';

  @override
  String get tutorialPage2Step3 =>
      '만든 작품은 \'프로젝트\'에 표시됩니다. 작품을 누르고 \'편집 시작\'을 누르면 이어서 그릴 수 있습니다.';

  @override
  String get tutorialPage3Title => '캔버스에 그리기';

  @override
  String get tutorialPage3Step1 => '툴바에서 펜·지우개·채우기 등의 도구를 고릅니다';

  @override
  String get tutorialPage3Step2 => '색 동그라미를 누르면 그리는 색을 바꿀 수 있습니다.';

  @override
  String get tutorialPage3Step3 => '실행 취소·다시 실행 버튼으로 조작을 되돌리거나 진행할 수 있습니다';

  @override
  String get tutorialPage4Title => '프레임을 추가해 움직이기';

  @override
  String get tutorialPage4Step1 => '프레임 목록에서 지금 그리고 있는 프레임을 알 수 있습니다';

  @override
  String get tutorialPage4Step2 => '+로 다음 프레임을 추가하고 조금씩 움직여 그립니다.';

  @override
  String get tutorialPage4Step3 =>
      '「어니언 스킨」을 켜면 이전 프레임을 옅게 겹쳐 볼 수 있습니다';

  @override
  String get tutorialPage5Title => '재생하고 내보내기';

  @override
  String get tutorialPage5Step1 => '타임라인 버튼으로 타임라인을 엽니다';

  @override
  String get tutorialPage5Step2 => '재생 버튼으로 움직임을 확인합니다.';

  @override
  String get tutorialPage5Step3 => '\'내보내기\'로 동영상이나 GIF로 저장하거나 공유할 수 있습니다.';

  @override
  String get tutorialPage6Title => '막힐 때는';

  @override
  String get tutorialPage6Step1 =>
      '홈 메뉴의 「사용법」에 있는 「도움말」에서 기능 설명을 검색할 수 있습니다';

  @override
  String get tutorialPage6Step2 => '처음 쓰는 기능에서는 짧은 설명이 나옵니다.';

  @override
  String get tutorialPage6Step3 =>
      '이 사용법은 홈 메뉴의 「사용법」에 있는 「사용법 보기」에서 언제든 다시 볼 수 있습니다';

  @override
  String get helpTutorialSubtitle => '그림이 있는 사용 가이드 보기';

  @override
  String get settingsTipsResetTitle => '기능 설명 다시 표시';

  @override
  String get settingsTipsResetSubtitle =>
      '기능마다 처음에 나오는 짧은 설명을 다음에 쓸 때 다시 표시합니다';

  @override
  String get settingsTipsResetDone => '다음에 쓸 때 기능 설명이 다시 표시됩니다';

  @override
  String get helpTutorialButton => '사용법 보기';

  @override
  String get projectListTrashFolderConfirmTitle => '폴더를 휴지통으로 이동하시겠습니까?';

  @override
  String homeFolderMovedToTrashSnackbar(String name) {
    return '“$name”을(를) 휴지통으로 이동했습니다';
  }

  @override
  String homeRestoredFromTrashSnackbar(String name) {
    return '“$name”을(를) 휴지통에서 복원했습니다';
  }

  @override
  String homeRestoredFromTrashCount(int count) {
    return '$count개 항목을 휴지통에서 복원했습니다';
  }

  @override
  String homeMoveToTrashFolderContents(String contents) {
    return '폴더 안의 $contents도 함께 이동합니다.';
  }

  @override
  String get homeMoveToTrashUnreadNote =>
      '불러오지 못한 프로젝트가 폴더 안에 있으면, 불러온 뒤 휴지통의 그 폴더로 들어갑니다.';

  @override
  String homeTrashFolderPermanentDeleteBody(String name) {
    return '“$name”을(를) 완전히 삭제합니다. 이 작업은 되돌릴 수 없습니다.';
  }

  @override
  String homeFolderContents(int projects, int folders) {
    String _temp0 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: ', 폴더 $folders개',
      zero: '',
    );
    String _temp1 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: '폴더 $folders개',
      zero: '비어 있음',
    );
    String _temp2 = intl.Intl.pluralLogic(
      projects,
      locale: localeName,
      other: '프로젝트 $projects개$_temp0',
      zero: '$_temp1',
    );
    return '$_temp2';
  }

  @override
  String homeTrashFolderPermanentDeleteContents(String contents) {
    return '폴더 안의 $contents도 함께 삭제합니다.';
  }

  @override
  String newProjectNumberRangeError(int min, int max) {
    return '$min~$max 사이의 숫자를 입력하세요';
  }

  @override
  String get pcViewFit => '창에 맞추기';

  @override
  String pcStatusFrame(int current, int total) {
    return '프레임 $current/$total';
  }

  @override
  String pcStatusFps(int fps) {
    return '$fps fps';
  }

  @override
  String get communityChannelRefreshButton => 'YouTube 이름·아이콘 갱신 (하루 1회)';

  @override
  String get communityChannelRefreshSuccess => 'YouTube 이름과 아이콘을 갱신했습니다';

  @override
  String get communityChannelRefreshNoToken => 'YouTube 인증이 필요합니다';

  @override
  String get communityChannelRefreshUnavailable => '로그인 및 서버 연결이 필요합니다';

  @override
  String communityChannelRefreshFailed(String error) {
    return 'YouTube 채널 정보를 갱신하지 못했습니다: $error';
  }

  @override
  String get communityPlazaMuteWork => '이 작품 숨기기';

  @override
  String get communityPlazaUnmuteWork => '이 작품 다시 표시';

  @override
  String get communityPlazaMutedPlaceholder => '이 작품은 숨김 대상입니다';

  @override
  String get communityPlazaUnmuteQuestion => '이 작품을 항상 다시 표시할까요?';

  @override
  String get communityPlazaUnmuteAlways => '항상 표시';

  @override
  String get communityPlazaUnmuteTemporary => '일시적으로 표시';

  @override
  String get communityPlazaMuteSettings => '숨김 설정';

  @override
  String get communityPlazaPartialHint => '※OFF면 부분 일치 검색';

  @override
  String get communityPlazaDeleteHistory => '이 검색 기록을 삭제할까요?';

  @override
  String get communityPlazaLocalData => '기기에 저장된 데이터';

  @override
  String get communityPlazaExactTitle => '검색어 완전 일치';

  @override
  String get communityPlazaUnavailablePlaceholder => '이 작품을 표시할 수 없습니다';

  @override
  String get communityPlazaUnavailableNote => '삭제, 비공개, 차단 중 하나가 원인입니다';

  @override
  String get communityWorkDetailBlockedReadOnlyNote =>
      '차단한 사용자의 작품입니다. 차단을 해제할 때까지 보기만 할 수 있습니다.';

  @override
  String get communityPlazaBlockedPlaceholder => '차단한 사용자의 작품입니다';

  @override
  String get communityPlazaBlockedRevealQuestion => '차단한 사용자의 작품을 표시할까요?';

  @override
  String get communityPlazaBlockedRevealNote =>
      '일시적으로 표시해도 차단은 해제되지 않습니다. 작품은 열 수 있지만 북마크나 팔로우 등은 할 수 없습니다.';

  @override
  String get communityPlazaBlockedRevealTemporary => '일시적으로 표시';

  @override
  String get communityPlazaSearchTab => '검색';

  @override
  String get communityPlazaMutePrivacyNotice => '※숨겨도 상대방에게 알림이 가지 않습니다.';

  @override
  String get communityPostVisibilityHeading => 'YouTube 공개 범위';

  @override
  String get communityPostVisibilityUnlistedTitle =>
      'NIARIM용 게시 (YouTube 일부 공개)';

  @override
  String get communityPostVisibilityUnlistedHelp => 'NIARIM 작품 광장에 표시됩니다.';

  @override
  String get communityPostVisibilityPublicTitle => 'YouTube에도 공개 (전체 공개)';

  @override
  String get communityPostVisibilityPublicHelp =>
      'YouTube 검색 및 추천에 표시될 수 있습니다.';

  @override
  String get communityPostVisibilityUnlistedDisclosure =>
      '참고: 일부 공개는 비공개가 아닙니다. 링크를 아는 사람은 NIARIM 밖에서도 시청하고 공유할 수 있습니다.';

  @override
  String get communityRankingLayoutTitle => '랭킹 표시 방식';

  @override
  String get communityRankingLayoutHorizontal => '가로 목록';

  @override
  String get communityRankingLayoutLargeThumbnail => '큰 썸네일';

  @override
  String communityRankingLayoutRankedPlace(int rank) {
    return '$rank위';
  }

  @override
  String get communityRankingLayoutPeriodBookmarks => '기간 내 북마크';

  @override
  String get communityRankingLayoutPeriodReposts => '기간 내 추천';

  @override
  String get communityWorkMetadataTitle => '작품 제목';

  @override
  String get communityWorkMetadataDescription => '작품 설명';

  @override
  String get communityWorkDescriptionReadMore => '더 보기';

  @override
  String get communityWorkDescriptionShowLess => '접기';

  @override
  String get communityWorkMetadataDescriptionHint => '작품과 제작 과정에 대한 설명 (선택)';

  @override
  String get communityWorkMetadataEdit => '제목과 설명 수정';

  @override
  String get communityWorkMetadataSaved => '제목과 설명을 저장했습니다';

  @override
  String get communityWorkMetadataInfo =>
      'NIARIM 표시만 변경하며 YouTube의 제목과 설명은 변경되지 않습니다.';

  @override
  String get communityWorkMetadataLoadFailed => '작품 설명을 불러오지 못했습니다';

  @override
  String get communityWorkMetadataYoutubeDescription => 'YouTube 설명 (선택)';

  @override
  String get communityWorkMetadataYoutubeDescriptionHint =>
      'NIARIM 작품 설명과 별도로 관리됩니다';

  @override
  String get communityWorkMetadataYoutubeDescriptionInvalid =>
      'YouTube 설명은 5,000바이트 이하여야 하며 < 또는 >를 포함할 수 없습니다';

  @override
  String get communityWorkMetadataYoutubeTitle => 'YouTube 제목';

  @override
  String get communityWorkMetadataCopyTitleToYoutube => 'YouTube 제목으로 복사';

  @override
  String get communityWorkMetadataCopyTitleToNiarim => 'NIARIM 제목으로 복사';

  @override
  String get communityWorkMetadataCopyDescriptionToYoutube => 'YouTube 설명으로 복사';

  @override
  String get communityWorkMetadataCopyDescriptionToNiarim =>
      'NIARIM 작품 설명으로 복사';

  @override
  String get communityWorkMetadataYoutubeTitleRequired => 'YouTube 제목을 입력해 주세요';

  @override
  String get communityWorkMetadataCopyConfirmTitle => '대상 내용을 덮어쓰시겠습니까?';

  @override
  String get communityWorkMetadataCopyConfirmMessage =>
      '복사할 위치에 현재 입력된 내용이 모두 덮어써집니다. 계속하시겠습니까?';

  @override
  String get communityWorkMetadataCopyCancel => '취소';

  @override
  String get communityWorkMetadataCopyConfirmAction => '복사하고 덮어쓰기';

  @override
  String get communityYoutubeCommentHeading => 'YouTube 댓글 보기';

  @override
  String get communityYoutubeCommentLoadMore => '더 보기';

  @override
  String get communityYoutubeCommentOpenYouTube => 'YouTube에서 더 보기';

  @override
  String get communityYoutubeCommentNoComments => '아직 댓글이 없습니다';

  @override
  String get communityYoutubeCommentUnavailable => 'YouTube 댓글을 불러올 수 없습니다';

  @override
  String get communityYoutubeCommentMadeForKids =>
      '이 동영상은 어린이용입니다. 그래서 댓글이 비활성화되어 있습니다.';

  @override
  String get communityYoutubeCommentRetry => '다시 시도';

  @override
  String communityYoutubeCommentReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '답글 $count개',
    );
    return '$_temp0';
  }

  @override
  String get communityYoutubeCommentAttribution =>
      '댓글은 YouTube에서 가져옵니다. 작성 및 답글은 지원하지 않습니다.';

  @override
  String get creatorMissionTitle => '크리에이터 미션';

  @override
  String get creatorMissionGenericPublished => '작품 게시하기';

  @override
  String get creatorMissionDetailsTitle => '달성 조건';

  @override
  String get creatorMissionDetailsHint =>
      '목표를 충족해야 보상을 받을 수 있습니다. 계정 또는 작품별로 한 번만 지급됩니다.';

  @override
  String get creatorMissionNotAchieved => '미달성';

  @override
  String get creatorMissionDetailsTooltip => '자세히 보기';

  @override
  String get creatorMissionReviewing => '확인 중';

  @override
  String get creatorMissionCoinReward => '오팔 보상';

  @override
  String get creatorMissionClaim => '받기';

  @override
  String get creatorMissionActivityTitle => '알림';

  @override
  String get creatorMissionActivityObserved => '확인된 날짜';

  @override
  String get creatorMissionActivityEmpty => '아직 미션 달성 알림이 없습니다';

  @override
  String get creatorMissionActivitySyncMore => '추가 달성 알림 확인';

  @override
  String get creatorMissionActivityHistoryMore => '이전 알림';

  @override
  String get creatorMissionActivityError => '알림을 불러올 수 없습니다';

  @override
  String get creatorMissionActivitySignIn => '달성 기록을 보려면 로그인하세요';

  @override
  String get creatorMissionDetailsDraftCount =>
      '여러 작품의 달성 수는 임시 집계이며 지급 시 서버에서 다시 확인합니다.';

  @override
  String get creatorMissionDetailsPerWorkRule =>
      '작품마다 1회 받을 수 있습니다. 다른 작품은 별도로 달성할 수 있습니다.';

  @override
  String get creatorMissionDetailsAccountRule => '계정당 한 번만 받을 수 있습니다.';

  @override
  String get creatorMissionDetailsTemplateRule =>
      '조건을 달성한 작품은 제목이 있는 항목으로 상단에 표시됩니다. 이 예시 항목은 항상 미달성으로 남습니다.';

  @override
  String get creatorMissionDetailsPending => '보상 수령을 확인 중입니다.';

  @override
  String get creatorMissionDetailsOffline => '이 보상의 수령을 일시적으로 중지했습니다.';

  @override
  String get creatorMissionDrawerAttention => '받지 않은 달성 미션이 있습니다';

  @override
  String get creatorMissionAchieved => '달성';

  @override
  String get creatorMissionClaimReceived => '보상을 받았습니다';

  @override
  String get creatorMissionHoldStarted => '보상 수령을 확인 중입니다.';

  @override
  String get creatorMissionClaimFailed => '보상 확인 실패. 새로고침 후 다시 시도하세요.';

  @override
  String get creatorMissionWorkSection => '작품별 달성 미션';

  @override
  String get creatorMissionWorkWarning =>
      '달성한 작품만 표시합니다. 작품과 미션마다 1회만 받을 수 있습니다.';

  @override
  String get creatorMissionNoAchievements => '이 페이지에 달성한 작품 미션이 없습니다.';

  @override
  String get creatorMissionLoadMore => '다음 25개 작품 확인';

  @override
  String get creatorMissionWorkListError => '작품별 미션을 불러올 수 없습니다.';

  @override
  String get creatorMissionSubtitle => '작품 제작과 작품 광장 활동으로 오팔 획득';

  @override
  String get creatorMissionPerWork => '작품마다 1회';

  @override
  String get creatorMissionClaimed => '획득 완료';

  @override
  String get creatorMissionPending => '검증 중';

  @override
  String get creatorMissionNotClaimed => '미획득';

  @override
  String get creatorMissionUpcoming => '일시 중지됨';

  @override
  String get creatorMissionTemplateClaim => '작품이 달성하면 받을 수 있음';

  @override
  String get creatorMissionLogin => 'Google 계정으로 로그인하면 미션을 볼 수 있습니다.';

  @override
  String get creatorMissionOffline => '미션 서버에 연결되지 않았습니다.';

  @override
  String get creatorMissionRetry => '새로고침';

  @override
  String get creatorMissionLoading => '미션 상태 확인 중…';

  @override
  String get creatorMissionLoadError => '미션을 불러올 수 없습니다.';

  @override
  String get creatorMissionTimeWarning => '제작 시간은 표시용 기록이며 오팔 보상 대상이 아닙니다.';

  @override
  String get creatorMissionBudget => '각 미션은 한 번만 보상됩니다.';

  @override
  String get loginBonusTitle => '누적 로그인 보너스';

  @override
  String get loginBonusDaily => '오늘의 로그인 보너스';

  @override
  String get loginBonusClaim => '받기';

  @override
  String get loginBonusClaimed => '수령 완료';

  @override
  String get loginBonusNotYet => '미달성';

  @override
  String get loginBonusMilestones => '누적 달성 추가 보상';

  @override
  String get loginBonusUnknown => '확인할 수 없음';

  @override
  String get loginBonusUnavailable => '보상 수령을 일시적으로 중지했습니다';

  @override
  String get loginBonusUtc => '일본 시간(JST) 자정에 날짜가 바뀌며 쉬어도 기록은 유지됩니다.';

  @override
  String get loginBonusRetry => '새로고침';

  @override
  String get loginBonusFailed => '수령 확인 실패';

  @override
  String get loginBonusSuccess => '오팔 수령 완료';

  @override
  String get loginBonusVisitMissing => '오늘의 로그인 확인 중';

  @override
  String get loginBonusSignInPrompt => '로그인하면 로그인 보너스를 받을 수 있습니다.';

  @override
  String get loginBonusMenuItem => '로그인 보너스';

  @override
  String get loginBonusSignInInviteTitle =>
      'Google 계정으로 로그인하고 로그인 보너스를 받으시겠어요?';

  @override
  String get loginBonusSignInInviteBody =>
      '로그인하면 작품 광장에 들어갈 때마다 매일 오팔을 받을 수 있습니다. 로그인하지 않아도 그리기와 광장 보기는 할 수 있습니다.';

  @override
  String get loginBonusSignInInviteSignIn => 'Google로 로그인';

  @override
  String get loginBonusSignInInviteSkip => '로그인하지 않기';

  @override
  String get rewardNavigationExchange => '혜택 교환';

  @override
  String get rewardNavigationHub => '오팔·혜택';

  @override
  String get rewardNavigationEarnTab => '광고 보고 오팔 받기';

  @override
  String get rewardNavigationMissions => '미션';

  @override
  String get rewardNavigationEarn => '무료 오팔 모으기';

  @override
  String get rewardNavigationMembership => '멤버십 및 계정';

  @override
  String get membershipSignOut => '로그아웃';

  @override
  String get membershipDeleteAccount => '계정 삭제(탈퇴)';

  @override
  String get rewardNavigationMembershipDetail => '프리미엄 회원 자세히 보기';

  @override
  String get rewardNavigationMembershipFree => '무료 회원';

  @override
  String get rewardNavigationMembershipMonthly => '프리미엄(월간)';

  @override
  String get rewardNavigationMembershipYearly => '프리미엄(연간)';

  @override
  String get rewardNavigationMembershipPlay => '프리미엄 회원';

  @override
  String get rewardNavigationMembershipCoin => '오팔로 잠금 해제됨';

  @override
  String get rewardNavigationMembershipBenefit => '사용 중인 혜택';

  @override
  String get rewardNavigationMembershipNoBenefit => '사용 중인 교환 혜택 없음';

  @override
  String get rewardNavigationMembershipUpsell => '프리미엄의 기능과 요금을 확인한 후 가입하세요.';

  @override
  String rewardNavigationMembershipExpiresAt(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '이용 기한: $expiryString';
  }

  @override
  String rewardNavigationMembershipCoinExpiresAt(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '오팔로 잠금 해제됨 · 이용 기한: $expiryString';
  }

  @override
  String get rewardNavigationMembershipUnavailable => '혜택 정보 확인 불가';

  @override
  String get rewardNavigationMembershipLogin => '로그인이 필요합니다';

  @override
  String get rewardNavigationPremiumCompare => '프리미엄 회원 자세히 보기';

  @override
  String get rewardNavigationPremiumJoin => '프리미엄 회원 가입';

  @override
  String get rewardNavigationPremiumPlans => '요금제 선택';

  @override
  String get rewardNavigationEarnDescription => '광고 시청으로 오팔 획득';

  @override
  String get rewardNavigationEarnUnavailable => '보상 광고를 일시적으로 중지했습니다';

  @override
  String get rewardUnlockTitle => '보상';

  @override
  String get rewardUnlockMissionTitle => '미션';

  @override
  String get rewardUnlockMissionSubtitle => '작품 게시와 북마크 달성으로 오팔 획득';

  @override
  String get rewardUnlockLoading => '잔액 확인 중…';

  @override
  String get rewardUnlockRedeeming => '교환 중…';

  @override
  String get rewardUnlockPaused => '보관 중(남은 시간이 그대로 유지됩니다)';

  @override
  String get rewardUnlockActiveUntil => '만료 시각';

  @override
  String get rewardUnlockSubscriptionBenefit =>
      '선택형 광고 시청으로 무료 오팔을 모으거나 월간·연간 Premium으로 시간을 아낄 수 있습니다.';

  @override
  String get rewardUnlockActive => '현재 이용 중인 혜택';

  @override
  String get rewardUnlockActivePremium => 'Premium 회원 혜택 전체 이용 중';

  @override
  String get rewardUnlockDuration => '이용 기간';

  @override
  String get rewardUnlockChooseDuration => '기간 선택';

  @override
  String get rewardUnlockChooseBenefits => '혜택 선택';

  @override
  String get rewardUnlockNotReady => '교환할 수 없음';

  @override
  String get rewardUnlockTotal => '필요한 오팔 합계';

  @override
  String get rewardUnlockUnavailable => '혜택을 선택하면 필요한 오팔 합계가 표시됩니다';

  @override
  String get rewardUnlockBalanceSignIn => 'Google로 로그인하면 오팔 잔액이 표시됩니다';

  @override
  String get rewardUnlockEarnSignIn => '오팔을 획득하려면 Google로 로그인해 주세요';

  @override
  String get rewardUnlockBalanceLoadFailed => '오팔 잔액을 불러오지 못했습니다';

  @override
  String get rewardUnlockRedeem => '오팔로 교환';

  @override
  String rewardUnlockOpalsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString오팔이 더 있으면 교환할 수 있습니다';
  }

  @override
  String get rewardUnlockWatchRewardedAd => '보상형 광고를 보고 오팔 적립';

  @override
  String get rewardUnlockRewardPending => '검증 대기 중입니다. Google 확인 후 오팔이 반영됩니다.';

  @override
  String get rewardUnlockRewardUnavailable => '광고를 표시할 수 없습니다. 나중에 다시 시도하세요.';

  @override
  String get rewardedAdLoadingTitle => '광고를 불러오는 중입니다';

  @override
  String get rewardedAdLoadingBody =>
      '통신 환경이 좋지 않거나 광고 차단 앱을 사용하는 경우 광고가 재생되지 않을 수 있습니다.';

  @override
  String get rewardUnlockRewardClosedEarly => '광고를 끝까지 보지 않아 오팔이 적립되지 않았습니다.';

  @override
  String get rewardUnlockRewardRefresh => '잔액 새로고침';

  @override
  String get rewardUnlockCoinHistory => '오팔 거래 내역';

  @override
  String get rewardUnlockHistoryEmpty => '아직 거래 내역이 없습니다';

  @override
  String get rewardUnlockHistoryError => '내역을 불러오지 못했습니다';

  @override
  String get rewardUnlockHistoryMore => '더 보기';

  @override
  String get rewardUnlockHistoryAd => '보상형 광고';

  @override
  String get rewardUnlockHistoryMission => '미션';

  @override
  String get rewardUnlockHistoryRedemption => '오팔 교환';

  @override
  String get rewardUnlockHistoryOther => '기타 거래';

  @override
  String get rewardUnlockRewardQuotaReached => '오늘 보상 한도 도달 (UTC)';

  @override
  String get rewardUnlockRewardQuotaUncapped => 'NIARIM 일일 횟수 제한 없음';

  @override
  String get rewardUnlockRewardQuotaCaution =>
      '광고 재고와 AdMob 제한에 따라 실제 재생 횟수는 다릅니다.';

  @override
  String get rewardUnlockRedemptionSuccess => '교환이 완료되어 서버에서 만료일이 업데이트되었습니다.';

  @override
  String get rewardUnlockRedemptionUncertain =>
      '교환을 확인할 수 없습니다. 다시 시도하면 동일한 거래를 조회합니다.';

  @override
  String get rewardUnlockFreeOnly => '선택형 광고를 보고 무료 오팔 적립';

  @override
  String get rewardUnlockSubscribe => 'Premium 월간 / 연간 보기';

  @override
  String get rewardUnlockBestValue => '가장 경제적';

  @override
  String get rewardUnlockBestExplain =>
      'Premium 회원과 동일한 대상 기능을 묶음 할인으로 이용할 수 있습니다';

  @override
  String get rewardUnlockEarning => 'Premium 회원도 오팔을 모을 수 있습니다';

  @override
  String get rewardUnlockHour => '시간';

  @override
  String get rewardUnlockDay => '일';

  @override
  String get rewardUnlockWeek => '주';

  @override
  String get rewardUnlockMonth => '개월';

  @override
  String get rewardUnlockEndCardEdit => '엔드마크·GIF 로고 편집 및 삭제(메이킹 동영상 포함)';

  @override
  String get rewardUnlockWatermark => '내 워터마크 추가 및 편집';

  @override
  String get rewardUnlockToneCurve => '톤 커브';

  @override
  String get rewardUnlockLevelAdjustment => '레벨 보정';

  @override
  String get rewardUnlockUnlimitedDuration => '최대 2시간';

  @override
  String get rewardUnlockCustomAutomation => '사용자 지정 자동 작업(동작 기록)';

  @override
  String get rewardUnlockCommunityPostQuota => '작품 광장 하루 1개→3개 게시';

  @override
  String get rewardUnlockProjectListAds => '프로젝트 목록 광고 제거';

  @override
  String get rewardUnlockCanvasAds => '캔버스 광고 제거';

  @override
  String get rewardUnlockTimelineAds => '타임라인 광고 제거';

  @override
  String get rewardUnlockProcessingAds => '처리 중 광고 제거';

  @override
  String get rewardUnlockAllAds => '광고 모두 제거';

  @override
  String get rewardUnlockFullPremium => '혜택 컴플리트 팩 (Premium 회원과 동일한 구성)';

  @override
  String get rewardUnlockChoose => '선택';

  @override
  String get sharedArchiveReceived => '받은 항목';

  @override
  String get sharedArchiveCreated => '만든 항목';

  @override
  String get sharedArchiveShare => '공유하기';

  @override
  String get sharedArchiveEmpty => '생성한 공유 파일이 없습니다';

  @override
  String coinAmount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString오팔';
  }

  @override
  String creatorMissionGenericRepost(int count) {
    return '게시한 작품의 추천 $count개 달성';
  }

  @override
  String creatorMissionGenericBookmark(int count) {
    return '게시한 작품의 북마크 $count개 달성';
  }

  @override
  String creatorMissionNamedRepost(String title, int count) {
    return '$title의 추천 $count개 달성';
  }

  @override
  String creatorMissionNamedBookmark(String title, int count) {
    return '$title의 북마크 $count개 달성';
  }

  @override
  String creatorMissionNamedPublished(String title) {
    return '$title 게시하기';
  }

  @override
  String creatorMissionWorksGoal(int works, int count) {
    return '$works개 작품에서 각각 북마크 $count개 달성';
  }

  @override
  String creatorMissionWorksPublished(int works) {
    return '작품 $works개 게시하기';
  }

  @override
  String creatorMissionActivityPublished(String title) {
    return '$title을(를) 게시했습니다';
  }

  @override
  String creatorMissionActivityFollowers(int count) {
    return '팔로워 $count명을 달성했습니다';
  }

  @override
  String creatorMissionActivityWorkReposts(String title, int count) {
    return '$title의 추천가 $count개에 도달했습니다';
  }

  @override
  String creatorMissionActivityWorkBookmarks(String title, int count) {
    return '$title의 북마크가 $count개에 도달했습니다';
  }

  @override
  String creatorMissionActivityWorksBookmarks(int works, int count) {
    return '게시한 $works개 작품이 각각 북마크 $count개를 달성했습니다';
  }

  @override
  String creatorMissionActivityWorksPublished(int works) {
    return '작품 $works개를 게시했습니다';
  }

  @override
  String creatorMissionDetailsRepostProgress(int progress, int goal) {
    return '현재 추천: $progress개 (필요: $goal개)';
  }

  @override
  String creatorMissionDetailsWorkProgress(int progress, int goal) {
    return '현재 북마크: $progress개 (필요: $goal개)';
  }

  @override
  String creatorMissionDetailsWorksProgress(int progress, int goal) {
    return '조건을 충족한 작품: $progress개 (필요: $goal개)';
  }

  @override
  String creatorMissionDetailsFollowersProgress(int progress, int goal) {
    return '현재 팔로워: $progress명 (필요: $goal명)';
  }

  @override
  String creatorMissionTime(int hours) {
    return '검증된 제작 시간 $hours시간';
  }

  @override
  String creatorMissionFollowers(int count) {
    return '팔로워 $count명';
  }

  @override
  String creatorMissionRank(int rank) {
    return '북마크 순위 $rank위 이내';
  }

  @override
  String creatorMissionLocalTime(int hours) {
    return '이 기기 제작 시간(참고): $hours시간';
  }

  @override
  String creatorMissionCandidateMinutes(int minutes) {
    return '서버의 검증 전 제작 시간: $minutes분';
  }

  @override
  String get creatorMissionClaimAll => '모두 받기';

  @override
  String creatorMissionClaimAllResult(int received, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: ' / $failed건은 받지 못했습니다',
      zero: '',
    );
    return '일괄 수령: $received건 완료$_temp0';
  }

  @override
  String get creatorMissionClaimAllLoadFailed =>
      '수령 상태를 불러오지 못했습니다. 다시 시도해 주세요.';

  @override
  String get creatorMissionRankOne => '북마크 랭킹 1위';

  @override
  String get creatorMissionDetailsRepostRule =>
      'NIARIM에 공개한 본인의 작품이 대상입니다. 추천는 작품별로 집계합니다.';

  @override
  String get creatorMissionDetailsBookmarkRule =>
      '【북마크 조건】본인이 NIARIM에 현재 공개 중인 작품이 NIARIM 북마크 목표 수 이상이어야 합니다. 작품마다 별도로 확인하며 비공개 또는 삭제 작품은 제외됩니다.';

  @override
  String get creatorMissionDetailsWorksRule =>
      '【여러 작품 조건】본인이 NIARIM에 공개 중인 작품 중 각 작품이 지정된 북마크 수를 충족하는 작품이 목표 개수 이상이어야 합니다. 북마크 0개 조건은 공개 작품 수만 확인합니다. 서버에서 다시 확인합니다.';

  @override
  String get creatorMissionDetailsFollowerRule =>
      '【팔로워 조건】NIARIM 계정의 현재 팔로워가 목표 이상이어야 합니다. 기기에서 보고한 수치가 아닌 서버 기록을 사용합니다.';

  @override
  String get creatorMissionDetailsTimeRule =>
      '【제작 시간 조건】제작 시간은 기기에서 측정한 기록이므로 오팔 보상 대상이 아닙니다. 화면에 표시되는 제작 시간은 참고용입니다.';

  @override
  String get creatorMissionDetailsClaimRule =>
      '【수령 방법】받기를 누르면 서버가 달성 조건을 확인하고, 조건을 충족하면 즉시 보상을 지급합니다. 같은 미션의 보상은 계정 또는 작품별로 한 번만 받을 수 있습니다.';

  @override
  String get creatorMissionRankSelectWork => '작품을 선택하면 현재 달성 상황을 확인할 수 있습니다';

  @override
  String creatorMissionNamedRank(String title, int rank) {
    String _temp0 = intl.Intl.pluralLogic(
      rank,
      locale: localeName,
      other: '$title의 북마크 순위 $rank위 이내 달성',
      one: '$title의 북마크 랭킹 1위 달성',
    );
    return '$_temp0';
  }

  @override
  String creatorMissionRankWindowDaily(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString 일간 랭킹';
  }

  @override
  String creatorMissionRankWindowWeekly(DateTime start, DateTime end) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(localeName);
    final String startString = startDateFormat.format(start);
    final intl.DateFormat endDateFormat = intl.DateFormat.yMMMd(localeName);
    final String endString = endDateFormat.format(end);

    return '$startString~$endString 주간 랭킹';
  }

  @override
  String creatorMissionRankWindowMonthly(DateTime month) {
    final intl.DateFormat monthDateFormat = intl.DateFormat.yMMMM(localeName);
    final String monthString = monthDateFormat.format(month);

    return '$monthString 월간 랭킹';
  }

  @override
  String creatorMissionRankWindowYearly(DateTime year) {
    final intl.DateFormat yearDateFormat = intl.DateFormat.y(localeName);
    final String yearString = yearDateFormat.format(year);

    return '$yearString 연간 랭킹';
  }

  @override
  String creatorMissionRankAchievedIn(String window, int place, int bookmarks) {
    return '달성한 순위: $window에서 $place위 (기간 중 북마크 $bookmarks개)';
  }

  @override
  String creatorMissionRankBestIn(String window, int place, int bookmarks) {
    return '지금까지의 최고 순위: $window에서 $place위 (기간 중 북마크 $bookmarks개)';
  }

  @override
  String creatorMissionRankAchievedShort(String period, int place) {
    return '$period 랭킹 $place위로 달성';
  }

  @override
  String creatorMissionRankBestShort(String period, int place) {
    return '최고 순위: $period 랭킹 $place위';
  }

  @override
  String get creatorMissionRankNotPlaced => '종료된 기간의 랭킹에서는 아직 조건을 충족하지 못했습니다.';

  @override
  String get creatorMissionRankNotInRankings =>
      '이 작품은 현재 랭킹에 표시되지 않습니다. 랭킹에는 작품 광장에서 공개 중인 작품이 표시됩니다. 표시되지 않는 동안에는 순위에 포함되지 않으며 보상도 받을 수 없습니다.';

  @override
  String creatorMissionRankRule(int rank, int bookmarks) {
    String _temp0 = intl.Intl.pluralLogic(
      rank,
      locale: localeName,
      other: '$rank위 이내이며',
      one: '1위이고',
    );
    return '【달성 조건】일본 시간으로 구분한 일간·주간·월간·연간 북마크 랭킹 중 하나에서 기간이 끝난 시점의 순위가 $_temp0, 그 기간에 받은 북마크가 $bookmarks개 이상이면 달성입니다. 순위는 랭킹 페이지와 같은 순서로 정해집니다. 가로 화면과 세로 화면 작품은 따로 집계하며, 북마크 수가 같은 작품은 같은 순위가 됩니다. 순위는 기간이 끝나고 약 10분 후에 확정됩니다.';
  }

  @override
  String get creatorMissionRankClaimRule =>
      '【수령 방법】작품이 랭킹에 표시되는 동안 받기를 누르면 서버가 달성을 확인하고 즉시 보상을 지급합니다. 같은 작품의 같은 순위 보상은 한 번만 받을 수 있습니다.';

  @override
  String get creatorMissionRankNotShownButton => '랭킹에 표시 안 됨';

  @override
  String get creatorMissionEditTimeUnverified =>
      '제작 시간은 기기에서 측정한 기록이므로 오팔 보상 대상이 아닙니다. 측정한 시간은 참고용입니다.';

  @override
  String creatorMissionVerifiedMinutes(int minutes) {
    return '서버 시각으로 검증한 제작 시간: $minutes분';
  }

  @override
  String loginBonusDays(int days) {
    return '누적 $days일';
  }

  @override
  String loginBonusDailyCoins(int coins) {
    return '$coins오팔';
  }

  @override
  String loginBonusMilestone(int days) {
    return '누적 $days일 달성';
  }

  @override
  String loginBonusActivityMilestone(int days) {
    return '누적 로그인 $days일을 달성했습니다';
  }

  @override
  String rewardUnlockRewardQuotaRemaining(int count) {
    return '오늘 오팔 보상 잔여: $count회 (UTC)';
  }

  @override
  String get rewardUnlockFixedPrice => '확정 가격(서버에 연결하면 교환 가능)';

  @override
  String get missionClaimFailed => '받지 못했습니다';

  @override
  String get missionClaimUnconfirmed => '수령을 확인하지 못했습니다';

  @override
  String get missionClaimed => '수령 완료';

  @override
  String get missionComingSoon => '일시 중지됨';

  @override
  String get missionClaim => '받기';

  @override
  String get missionNotYet => '미달성';

  @override
  String get missionPeriodDaily => '일일';

  @override
  String get missionPeriodWeekly => '주간';

  @override
  String get missionPeriodMonthly => '월간';

  @override
  String get missionRefresh => '새로고침';

  @override
  String get missionPayoutPending => '오팔 수령을 일시적으로 중지했습니다.';

  @override
  String get recurringMissionsPayoutPending => '오팔 수령을 일시적으로 중지했습니다.';

  @override
  String missionDurationHours(int count) {
    return '$count시간';
  }

  @override
  String missionDurationMinutes(int count) {
    return '$count분';
  }

  @override
  String get plazaMissionsTitle => '작품 광장 체류 미션';

  @override
  String get plazaMissionsNote =>
      '재생이나 조작은 필요 없습니다. 작품 광장을 열어 둔 시간을 일본 시간(JST) 기준으로 집계합니다.';

  @override
  String get plazaMissionsUnavailable => '작품 광장 미션을 불러올 수 없습니다';

  @override
  String plazaMissionGoal(String duration) {
    return '작품 광장을 합계 $duration 열어 두기';
  }

  @override
  String get recurringMissionsTitle => '주간 및 월간 미션';

  @override
  String get recurringMissionsNote => '일본 시간 기준 집계(한 주는 월요일 시작)';

  @override
  String get recurringMissionsUnavailable => '기간 미션을 불러오지 못했습니다';

  @override
  String recurringMissionProgress(int days, int goal) {
    return '$days / $goal일';
  }

  @override
  String get missionDetailsTooltip => '달성 조건 보기';

  @override
  String get missionDetailsTitle => '달성 조건';

  @override
  String get missionDetailsClaimedThisPeriod => '이번 기간의 보상은 이미 받았습니다.';

  @override
  String get missionDetailsGoalCompleted => '조건을 달성했습니다.';

  @override
  String get missionDetailsGoalNotCompleted => '아직 달성 조건을 충족하지 않았습니다.';

  @override
  String get missionDetailsPayoutUnavailable => '오팔 수령을 일시적으로 중지했습니다.';

  @override
  String plazaMissionDetailsConditions(String period, String duration) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': '하루',
      'week': '한 주',
      'other': '한 달',
    });
    return '【달성 조건】$_temp0 동안 NIARIM 작품 광장을 열어 둔 시간의 합계가 $duration 이상이면 달성입니다. 동영상을 재생하거나 화면을 조작할 필요는 없습니다.';
  }

  @override
  String get plazaMissionDetailsMeasurement =>
      '시간은 서버 시각 기준의 정기 통신으로 측정하며, 기기가 보고한 초 수는 사용하지 않습니다. 통신이 오래 끊긴 시간이나 페이지를 닫아 둔 시간은 더하지 않습니다.';

  @override
  String get plazaMissionDetailsPeriods =>
      '기간은 일본 시간(JST) 기준으로 나뉘며, 하루는 자정에, 주는 월요일에, 달은 1일에 바뀝니다.';

  @override
  String plazaMissionDetailsProgress(String progress, String goal) {
    return '현재 열어 둔 시간: $progress / $goal';
  }

  @override
  String plazaMissionDetailsClaim(int coins) {
    return '【수령】조건을 충족하면 $coins오팔을 받을 수 있습니다. 각 미션은 같은 기간에 한 번만 받을 수 있으며, 다음 기간에 다시 도전할 수 있습니다. 지난 기간의 보상은 기간이 끝난 뒤에는 받을 수 없습니다.';
  }

  @override
  String recurringMissionGoalWeek(int days) {
    return '한 주에 $days일 로그인';
  }

  @override
  String recurringMissionGoalMonth(int days) {
    return '한 달에 $days일 로그인';
  }

  @override
  String recurringMissionDetailsConditionsWeek(int days) {
    return '【달성 조건】일본 시간 기준 같은 주(월요일~일요일) 안에 서로 다른 날짜로 $days일 이상 로그인하세요. 연속 로그인은 필요 없습니다. 하루에 여러 번 로그인해도 1일로 셉니다. 로그인 일수는 서버에서 확인합니다.';
  }

  @override
  String recurringMissionDetailsConditionsMonth(int days) {
    return '【달성 조건】일본 시간 기준 같은 달(1일~말일) 안에 서로 다른 날짜로 $days일 이상 로그인하세요. 연속 로그인은 필요 없습니다. 하루에 여러 번 로그인해도 1일로 셉니다. 로그인 일수는 서버에서 확인합니다.';
  }

  @override
  String recurringMissionDetailsProgress(int progress, int goal) {
    return '현재 달성 일수: $progress / $goal일';
  }

  @override
  String recurringMissionDetailsClaim(int coins) {
    return '【수령】조건을 충족하면 $coins오팔을 받을 수 있습니다. 같은 기간의 같은 단계는 한 번만 받을 수 있습니다. 새로운 주·달이 되면 진행 상황이 초기화되어 다시 달성할 수 있습니다. 기간이 끝나면 지난 기간의 보상은 받을 수 없습니다.';
  }

  @override
  String get missionCompletedTitle => '미션 달성';

  @override
  String missionCompletedListItem(String title) {
    return '• $title';
  }

  @override
  String get missionCompletedBody => '미션 페이지에서 보상을 받을 수 있습니다.';

  @override
  String get missionCompletedGoToMissions => '미션 페이지로';

  @override
  String plazaMissionCompletedItem(String period, String goal) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': '일일',
      'week': '주간',
      'other': '월간',
    });
    return '$_temp0: $goal';
  }

  @override
  String missionLoginWeek(int days) {
    return '주 $days일 로그인';
  }

  @override
  String missionLoginMonth(int days) {
    return '월 $days일 로그인';
  }

  @override
  String missionLoginTotal(int days) {
    return '누적 $days일 로그인';
  }

  @override
  String communityWorkMetadataCopyTooLong(int max) {
    return '복사 대상의 $max자 제한을 초과하여 복사할 수 없습니다';
  }

  @override
  String rewardDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count시간',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count일',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count주',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개월',
    );
    return '$_temp0';
  }

  @override
  String get rewardUnlockReviewButton => '중복·만료 확인';

  @override
  String get rewardUnlockReviewTitle => '혜택 중복·만료 확인';

  @override
  String rewardUnlockRedeemExtendNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '현재 Premium 혜택을 이용 중입니다. 교환하면 만료일이 $expiryString까지 연장될 예정입니다. 계속하시겠습니까?';
  }

  @override
  String rewardUnlockRedeemExpiryNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '교환 후 만료일(참고): $expiryString';
  }

  @override
  String rewardUnlockReviewPlayPremiumUntil(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '현재 Premium 회원입니다($expiryString까지).';
  }

  @override
  String get rewardUnlockReviewPlayPremiumUnknown =>
      '현재 Premium 회원입니다. 구독 종료 일시는 확인하지 못했습니다.';

  @override
  String rewardUnlockReviewCoinPremiumUntil(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '현재 Premium 혜택을 이용 중입니다($expiryString까지).';
  }

  @override
  String rewardUnlockReviewFullIncludes(String bundle) {
    return '“$bundle”에는 개별 혜택이 포함되어 있습니다. 이용 중인 개별 혜택은 “$bundle” 기간에는 줄어들지 않고, 그 후에 남은 기간이 이어집니다.';
  }

  @override
  String rewardUnlockReviewAdsOverlap(String bundle) {
    return '“$bundle”에는 위치별 광고 제거가 포함되어 있습니다. 이용 중인 위치별 광고 제거는 “$bundle” 기간에는 줄어들지 않고, 그 후에 남은 기간이 이어집니다.';
  }

  @override
  String rewardUnlockReviewItem(String benefit, DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit: 연장 후 만료일(참고) $expiryString';
  }

  @override
  String rewardUnlockReviewSelectionTogether(String bundle) {
    return '“$bundle”에 포함된 혜택은 함께 선택해서 교환할 수 없습니다.';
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

    return '$benefit: $startString부터 $expiryString까지(이용 중인 혜택이 끝난 뒤에 시작됩니다)';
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

    return '$benefit: 현재 기한 $beforeString → $afterString';
  }

  @override
  String get rewardUnlockReviewIncludedInPlay =>
      'Google Play의 Premium에 포함되어 있어 가입 중에는 교환할 수 없습니다.';

  @override
  String rewardUnlockRedeemedUntil(String benefit, DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit: $expiryString까지 이용할 수 있습니다';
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

    return '$benefit: $startString부터 $expiryString까지 이용할 수 있습니다';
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

    return '$startString부터 $expiryString까지';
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

    return '$startString부터 $expiryString까지(이용 중인 혜택이 끝난 뒤에 시작됩니다)';
  }

  @override
  String get rewardNavigationMembershipPausedByPlay =>
      'Google Play의 Premium 기간에는 오팔 혜택이 줄어들지 않고, 끝난 뒤에 남은 기간이 이어집니다.';

  @override
  String premiumEndsDateLabel(String date) {
    return '이용 기한: $date(자동 갱신이 중지되었습니다)';
  }

  @override
  String premiumCoinPremiumPausesNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '오팔로 교환한 Premium이 $expiryString까지 유효합니다. Google Play에서 Premium에 가입하면 가입 중에는 오팔의 Premium이 줄어들지 않고, 끝난 뒤에 남은 기간이 이어집니다.';
  }

  @override
  String rewardUnlockReviewFixedTotal(String coins) {
    return '확정 단가 기준 합계: $coins. 교환 직전에 서버가 정식 견적과 만료일을 확인합니다.';
  }

  @override
  String get rewardUnlockRestoreLast => '지난 조합 복원';

  @override
  String get rewardUnlockRestorePartial =>
      '지난 조합을 복원했습니다. 지금 교환할 수 없는 혜택은 제외했습니다.';

  @override
  String get homeTrashKindCreatedProject => '내 프로젝트';

  @override
  String get homeTrashKindReceivedShare => '받은 공유 파일';

  @override
  String get homeTrashKindCreatedShare => '내가 만든 공유 파일';

  @override
  String get homeTrashKindExportedWork => '내보낸 작품';

  @override
  String get homeSharedReceivedFilter => '받은 파일';

  @override
  String get homeSharedCreatedFilter => '내가 만든 파일';

  @override
  String get homePasteRestrictionTitle => '여기에는 붙여넣을 수 없습니다';

  @override
  String get homePasteCrossFormatBody =>
      '형식이 다른 탭이나 구분에는 붙여넣을 수 없습니다. 작품과 파일은 원래 있던 탭이나 구분에 붙여넣어 주세요. 파일이 없는 폴더만 다른 곳에도 붙여넣을 수 있습니다.';

  @override
  String get homePasteOutgoingNoFolders =>
      '“공유”의 “내가 만든 파일”에는 파일만 둘 수 있어 폴더는 붙여넣을 수 없습니다.';

  @override
  String get homePasteNestedFolders =>
      '이 폴더에는 하위 폴더가 있습니다. 붙여넣을 위치는 폴더 안에 폴더를 둘 수 없어, 구조가 흐트러지지 않도록 붙여넣기를 중단했습니다.';

  @override
  String get homePasteFolderUnreadable =>
      '폴더 내용을 확인하지 못했습니다. 데이터를 보호하기 위해 붙여넣기를 중단했습니다.';

  @override
  String get homePasteFolderNotTrashable => '이 유형의 폴더는 휴지통으로 옮길 수 없습니다.';

  @override
  String get homePasteToTrashQuestion => '다음 작품과 폴더를 휴지통으로 이동하시겠습니까?';

  @override
  String homeTrashAutoDeleteNotice(int days) {
    return '휴지통으로 옮긴 파일은 $days일 후에 완전히 삭제됩니다.';
  }

  @override
  String get homeTrashAutoDeleteOffNotice =>
      '휴지통 자동 삭제가 꺼져 있습니다. 직접 삭제할 때까지 보관됩니다.';

  @override
  String get homeRestoreFromTrashTitle => '휴지통에서 복원';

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
  String get homeFolderMenuTooltip => '폴더 메뉴';

  @override
  String homeClipboardCutStatus(int count) {
    return '$count개 항목 잘라냄';
  }

  @override
  String homeClipboardCopiedStatus(int count) {
    return '$count개 항목 복사함';
  }

  @override
  String get homeTrashPasteElsewhere => '원래 탭을 열고 붙여넣기를 눌러 항목을 복원하세요.';

  @override
  String get homePasteRestoreOriginalQuestion => '이 항목을 원래 위치로 복원할까요?';

  @override
  String get homePasteRestoredOriginalCollection => '원래 목록에 복원했습니다.';

  @override
  String get homeClipboardClear => '취소';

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
      other: '작품 $count개',
      zero: '비어 있음',
    );
    return '$_temp0';
  }

  @override
  String get thumbnailChangeAction => '썸네일 변경';

  @override
  String get thumbnailDefaultLatestWork => '기본값(최근 수정한 작품)';

  @override
  String get thumbnailHide => '썸네일 표시 안 함';

  @override
  String get thumbnailChooseWork => '썸네일로 쓸 작품 선택';

  @override
  String get thumbnailChooseDeviceImage => '기기의 이미지 사용';

  @override
  String get thumbnailChooseWorkInFolder => '폴더 안의 작품에서 선택';

  @override
  String get thumbnailFolderNoWorks => '이 폴더에는 작품이 없습니다';

  @override
  String get thumbnailPickImage => '이미지 선택';

  @override
  String get thumbnailImageLoadFailed => '이미지를 불러오지 못했습니다';

  @override
  String get thumbnailPreviewFailed => '미리보기를 표시하지 못했습니다';

  @override
  String get thumbnailSaveFailed => '썸네일을 저장하지 못했습니다';

  @override
  String get thumbnailVideoInfoFailed => '동영상 정보를 읽지 못했습니다';

  @override
  String thumbnailCurrentFrame(int current, int total) {
    return '현재 프레임: $current / $total';
  }

  @override
  String get thumbnailStillImageOneFrame => '정지 이미지는 1프레임으로 취급합니다.';

  @override
  String get thumbnailLastSavedFrame => '마지막으로 저장한 프레임';

  @override
  String get thumbnailSelectFrame => '프레임 지정';

  @override
  String get commonApply => '적용';

  @override
  String get commonShare => '공유';

  @override
  String get shareCardExportMenu => '공유 카드 내보내기';

  @override
  String get shareCardCreatedTitle => '공유 카드를 만들었습니다';

  @override
  String get shareCardKeepOriginalNote => '원본 PNG 파일을 그대로 저장하거나 공유해 주세요.';

  @override
  String get shareCardSaveToDevice => '기기에 저장';

  @override
  String get shareCardSaveDialogTitle => '공유 카드 저장 위치';

  @override
  String get shareCardSavedSnackbar => '공유 카드를 저장했습니다';

  @override
  String shareCardSaveFailedSnackbar(String error) {
    return '공유 카드를 저장하지 못했습니다: $error';
  }

  @override
  String shareCardImportConfirmTitle(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': '브러시를 불러올까요?',
      'tone': '스크린톤을 불러올까요?',
      'other': '스탬프를 불러올까요?',
    });
    return '$_temp0';
  }

  @override
  String shareCardAddedSnackbar(String kind, String name) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': '브러시 “$name”을(를) 추가했습니다',
      'tone': '스크린톤 “$name”을(를) 추가했습니다',
      'other': '스탬프 “$name”을(를) 추가했습니다',
    });
    return '$_temp0';
  }

  @override
  String shareCardWrongKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': '브러시 공유 카드입니다. 브러시 목록에서 불러와 주세요.',
      'tone': '스크린톤 공유 카드입니다. 스크린톤 목록에서 불러와 주세요.',
      'stamp': '스탬프 공유 카드입니다. 스탬프 목록에서 불러와 주세요.',
      'other': '이 목록에서 불러올 수 있는 공유 카드가 아닙니다. 카드에 적힌 종류의 목록에서 불러와 주세요.',
    });
    return '$_temp0';
  }

  @override
  String shareCardImportFailedSnackbar(String error) {
    return '공유 카드를 불러오지 못했습니다: $error';
  }

  @override
  String get shareCardSampleHeading => '소재 견본·사용 이미지';

  @override
  String shareCardSourceImageCount(int count) {
    return '원본 이미지 $count장';
  }

  @override
  String shareCardSourceImageCountFirst(int count, int shown) {
    return '원본 이미지 $count장(처음 $shown장 표시)';
  }

  @override
  String get shareCardBuiltInPattern => '내장 패턴 / 설정으로 생성';

  @override
  String get shareCardNoSourceImages => '사용하는 외부 이미지가 없습니다';

  @override
  String get shareCardCompleteTitle => '공유 카드';

  @override
  String shareCardRestoreHint(String button) {
    return '이 이미지를 NIARIM의 “$button”에서 선택하면 설정과 사용 이미지를 복원할 수 있습니다.';
  }

  @override
  String get shareCardQrNote => 'QR은 카드 식별용입니다';

  @override
  String get shareCardQrCannotRestore => 'QR만으로는 소재를 복원할 수 없습니다';

  @override
  String get communityUnfollowAction => '팔로우 취소';

  @override
  String get communityUnfollowedLabel => '팔로우 취소됨';

  @override
  String get communityFollowersTitle => '팔로워';

  @override
  String get communityFollowersEmpty => '아직 팔로워가 없습니다';

  @override
  String get communityFollowersLoadMore => '더 보기';

  @override
  String get communityFollowingListEmpty => '팔로우 중인 사용자가 없습니다';

  @override
  String get communityRecentlyUnfollowedHeader => '최근 팔로우를 취소한 사용자';

  @override
  String communityMyWorksStatusScheduled(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '예약 공개 중 • $dateString';
  }

  @override
  String communityMyWorksStatusScheduledHidden(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '예약 공개 중 • $dateString • 작품 광장 비공개';
  }

  @override
  String get communityMyWorksStatusSchedulePassed =>
      '예약 시간 지남 • YouTube 공개 처리 확인 중';

  @override
  String get communityWorkDetailYoutubeOpenFailed => 'YouTube 동영상을 열 수 없습니다';

  @override
  String get communityPlayerNotLinked => '연결된 YouTube 동영상이 없습니다';

  @override
  String get communityPlayerPlaybackFailed => 'YouTube 동영상을 재생하지 못했습니다';

  @override
  String get communityPlayerRuntimeMissing =>
      '재생에 필요한 구성 요소(WebView2 런타임)가 설치되어 있지 않습니다';

  @override
  String get communityPlayerRuntimeInstall => '설치하고 재생';

  @override
  String get communityPlayerRuntimeInstalling => '설치 중…';

  @override
  String get communityPlayerRuntimeInstallFailed => '설치하지 못했습니다. 다시 시도해 주세요';

  @override
  String communityPlayerTooSmall(int size) {
    return '동영상을 재생하려면 가로세로 ${size}px 이상의 표시 공간이 필요합니다';
  }

  @override
  String get communityPlaybackDeletedTitle => '삭제된 동영상';

  @override
  String get communityPlaybackDeletedBody => '삭제된 동영상이라 재생할 수 없습니다.';

  @override
  String get communityPlaybackPrivateTitle => '비공개 동영상';

  @override
  String get communityPlaybackPrivateBody => '게시자의 공개 설정으로 인해 재생할 수 없습니다.';

  @override
  String get communityPlaybackUnavailableTitle => '동영상을 사용할 수 없음';

  @override
  String get communityPlaybackUnavailableBody => '삭제, 비공개, 차단 중 하나가 원인입니다.';

  @override
  String get communityPlaybackUnknownTitle => '상태 확인 실패';

  @override
  String get communityPlaybackUnknownBody => '네트워크 또는 서비스 문제로 확인하지 못했습니다.';

  @override
  String get communityPlaybackCheckingTitle => '동영상 확인 중';

  @override
  String get communityPlaybackCheckingBody => '재생 가능 여부를 확인하고 있습니다.';

  @override
  String get communityPlaybackRecheck => '다시 확인';

  @override
  String get communityPlaybackLocalVideoMissingTitle => '기기에 원본 동영상이 없습니다';

  @override
  String get communityPlaybackLocalVideoMissingBody =>
      '이 작품은 YouTube에서 재생할 수 없고, 게시할 때 사용한 동영상도 이 기기에 남아 있지 않아 여기서 재생할 수 없습니다.';

  @override
  String get communityPostThumbnailHeading => '썸네일';

  @override
  String get communityPostThumbnailUnreadable =>
      '이미지를 불러올 수 없습니다. 다른 이미지를 선택해 주세요.';

  @override
  String get communityPostThumbnailApplied => 'YouTube에 썸네일을 설정했습니다';

  @override
  String get communityPostThumbnailAutoHint =>
      '지정하지 않으면 YouTube의 자동 썸네일을 사용합니다.';

  @override
  String get communityPostThumbnailPickImage => '이미지 지정';

  @override
  String get communityPostThumbnailPickFrame => '동영상 프레임 지정';

  @override
  String get communityPostThumbnailUseAuto => '자동 썸네일로 되돌리기';

  @override
  String get communityPostThumbnailWrongFormat => 'PNG 또는 JPEG 이미지를 선택해 주세요';

  @override
  String communityPostThumbnailTooLarge(int mb) {
    return '썸네일 이미지는 ${mb}MB 이하로 해 주세요';
  }

  @override
  String get communityPostThumbnailPickFailed =>
      '이미지를 선택하지 못했습니다. 다른 이미지를 선택해 주세요.';

  @override
  String get communityPostFramePickerTitle => '썸네일로 쓸 프레임 선택';

  @override
  String get communityPostFramePickerTimeLabel => '위치';

  @override
  String communityPostFramePickerPosition(String current, String total) {
    return '$current / $total초';
  }

  @override
  String get communityPostFramePickerUse => '이 프레임 사용';

  @override
  String get communityPostVideoLengthUnavailable =>
      '이 동영상을 읽을 수 없습니다. 파일이 손상되었을 수 있으니 작품을 다시 내보낸 뒤 선택해 주세요.';

  @override
  String get communityPostFrameUnavailable => '동영상 프레임을 가져올 수 없습니다';

  @override
  String get communityPostFrameUnsupported =>
      '이 환경에서는 동영상 프레임을 가져올 수 없습니다. 이미지를 선택해 주세요.';

  @override
  String get communityPostFrameFailed =>
      '프레임을 가져오지 못했습니다. 다른 프레임을 선택하거나 다시 시도해 주세요.';

  @override
  String communityPostScheduleTooSoon(int minutes) {
    return '현재 시각에서 $minutes분 이상 뒤의 시간을 지정해 주세요';
  }

  @override
  String get communityPostVisibilityPrivateTitle => '비공개';

  @override
  String get communityPostVisibilityPrivateHelp =>
      'YouTube와 작품 광장 모두에 공개되지 않습니다.';

  @override
  String get communityPostVisibilityScheduledTitle => '날짜와 시간을 지정해 예약 공개';

  @override
  String get communityPostVisibilityScheduledHelp =>
      '지정한 시간까지 YouTube에서 비공개이며, 공개되면 작품 광장에도 표시됩니다.';

  @override
  String get communityPostScheduleUnset => '공개 일시가 설정되지 않았습니다';

  @override
  String communityPostScheduleAt(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return '공개 예정: $dateString';
  }

  @override
  String get communityPostScheduleChoose => '예약 일시 선택';

  @override
  String get communityPostScheduleChange => '예약 일시 변경';

  @override
  String get fontDownloadNetworkError => '네트워크에 연결할 수 없습니다.';

  @override
  String get fontDownloadUnavailable => '이 폰트는 불러올 수 없습니다.';

  @override
  String get fontDownloadCorrupted => '폰트 파일이 손상되었습니다.';

  @override
  String get fontCategorySansSerif => '고딕';

  @override
  String get fontCategorySerif => '명조·세리프';

  @override
  String get fontCategoryDisplay => '장식';

  @override
  String get fontCategoryHandwriting => '손글씨';

  @override
  String get fontCategoryMonospace => '고정폭';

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
  String get brushSettingsPaperGrain => '종이 결·입자';

  @override
  String get brushSettingsBristleStreaks => '붓털 자국';

  @override
  String get brushSettingsDryBrush => '마른 붓';

  @override
  String get colorPickerCurrentColorLabel => '현재 색상';

  @override
  String get helpShortcutSettingsDesc =>
      '키보드나 왼손 장치의 키에 도구(브러시와 굵기까지 지정 가능)나 실행 취소, 다시 실행, 재생, 프레임 이동, 전체 선택, 복사, 잘라내기, 붙여넣기 같은 동작을 할당하는 화면입니다. 캔버스와 타임라인 모두에서 사용할 수 있습니다. 이미 다른 동작에 쓰고 있는 키 조합을 할당하려 하면 바꿔도 되는지 확인합니다.';

  @override
  String get themePreviewCardTitle => '화면 미리보기';

  @override
  String get themePreviewCardSubtitle => '프로젝트 목록 예시';

  @override
  String themePreviewCardViewAll(int count) {
    return '탭하여 화면 $count개 모두 보기';
  }

  @override
  String themePreviewCardViewAllClick(int count) {
    return '클릭하여 화면 $count개 모두 보기';
  }

  @override
  String get themePreviewCloseTooltip => '미리보기 닫기';

  @override
  String get themePreviewSampleCaption => '배색 견본';

  @override
  String get themePreviewPreviousScreen => '이전 화면';

  @override
  String get themePreviewNextScreen => '다음 화면';

  @override
  String get themePreviewHideControls => '조작 바 숨기기';

  @override
  String get themePreviewShowControls => '조작 바 표시';

  @override
  String get themePreviewThumbnailSemantics => '현재 테마로 그린 프로젝트 목록 축소 견본';

  @override
  String get themePreviewScreenSplash => '시작 화면';

  @override
  String get themePreviewScreenProjects => '프로젝트 목록';

  @override
  String get themePreviewScreenProjectDetail => '프로젝트 상세';

  @override
  String get themePreviewScreenCanvas => '캔버스 모드';

  @override
  String get themePreviewScreenTimeline => '타임라인 모드';

  @override
  String get themePreviewScreenExport => '작품 내보내기';

  @override
  String get themePreviewScreenSaves => '세이브 관리';

  @override
  String get themePreviewScreenWorkDetail => '작품 광장: 작품 상세';

  @override
  String get themePreviewScreenPost => '작품 광장: 게시하기';

  @override
  String get themePreviewScreenAuthor => '게시자의 작품';

  @override
  String get themePreviewScreenNotifications => '알림';

  @override
  String get themePreviewSampleProjectName => '나의 첫 애니메이션';

  @override
  String get themePreviewSampleWorkTitle1 => '비 갠 뒤의 약속';

  @override
  String get themePreviewSampleWorkTitle2 => '새벽의 모험';

  @override
  String get themePreviewSampleWorkTitle3 => '마지막 멜로디';

  @override
  String get themePreviewSampleArtist => '샘플 작가';

  @override
  String get themePreviewSampleStudio => '아침바람 공방';

  @override
  String get themePreviewSampleDescriptionLabel => '설명';

  @override
  String get themePreviewSampleDescriptionHint => '설명 입력';

  @override
  String get workspaceToolbarSizeLabel => '도구 표시 크기';

  @override
  String get pcLayoutAutoFoldTitle => '도구 창 자동 접기';

  @override
  String get pcLayoutAutoFoldHelp =>
      '높이를 줄여도 들어가지 않을 때만 최근에 사용하지 않은 창을 잠시 접습니다. 사용 중인 창은 그대로 두고, 공간이 생기면 다시 펼칩니다. 끄면 열 안에서 스크롤만 합니다.';

  @override
  String get pcLayoutResetWorkspace => '작업 공간 초기화';

  @override
  String get pcLayoutInstruction =>
      '미리보기에서 창 가장자리를 드래그해 너비와 높이를 바꾸고, 왼쪽 위의 손잡이를 길게 눌러 이동하거나 다른 창과 바꿀 수 있습니다. 핀치하면 확대됩니다.';

  @override
  String get brushNibWidthRatio => '펜촉 너비(높이 대비)';

  @override
  String get brushFoldEndTaper => '접힌 끝 가늘기';

  @override
  String get timelineSelectionScenes => '씬';

  @override
  String get timelineSelectionClips => '소재 클립';

  @override
  String get helpShowAllTopics => '모든 항목 보기';

  @override
  String get transferExportFileFailed => '데이터 이전 파일을 만들지 못했습니다.';

  @override
  String get transferImportFileFailed => '데이터 이전 파일을 읽지 못했습니다.';

  @override
  String get transferImportInterrupted =>
      '가져오기를 완료하지 못했습니다. 이미 가져온 항목은 남아 있습니다.';

  @override
  String get transferImportStepSettings => '설정·테마·팔레트';

  @override
  String get transferImportStepDeviceData => '기기 환경설정 및 저장 항목';

  @override
  String get transferImportStepProjects => '프로젝트';

  @override
  String get transferImportCompletedSteps => '완료한 단계';

  @override
  String get transferImportFailedStep => '중단된 단계 (일부 변경 사항이 적용되었을 수 있습니다)';

  @override
  String get transferImportPendingSteps => '시작하지 않은 단계';

  @override
  String get communityChannelRefreshRetry =>
      'YouTube 채널 정보를 업데이트하지 못했습니다. 다시 시도해 주세요.';

  @override
  String get timelineAutofillBatchCancelled => '자동 채색을 취소했습니다.';

  @override
  String timelineAutofillFailedFrames(int count) {
    return '자동 채색으로 $count개 프레임을 처리하지 못했습니다.';
  }

  @override
  String get timelineAutofillFileError => '일부 파일 데이터에 접근할 수 없었습니다.';

  @override
  String get timelineAutofillProcessingError => '그림 데이터를 처리하는 중에 오류가 발생했습니다.';

  @override
  String get timelineAutofillBatchFailed => '오류가 발생해 자동 채색을 중단했습니다.';

  @override
  String get pcBinEmpty => '아직 소재가 없습니다';

  @override
  String pcBinSceneFrames(int count) {
    return '$count프레임';
  }

  @override
  String get pcInspectorHint =>
      '타임라인에서 소재를 선택하면 여기에서 위치·크기·불투명도 등을 조정할 수 있습니다.';

  @override
  String get pcPaneInspector => '상세';

  @override
  String get pcPaneProgram => '미리보기';

  @override
  String get pcTimelineZoomIn => '타임라인 확대';

  @override
  String get pcTimelineZoomOut => '타임라인 축소';

  @override
  String get communityTagLockedMessage => '이 태그는 잠겨 있습니다. 게시자 본인만 편집할 수 있습니다.';

  @override
  String get communityTagEditPrompt => '이 태그를 편집할까요?';

  @override
  String get communityTagSearchAction => '이 태그로 찾기';

  @override
  String get communityTagDeleteConfirm => '이 태그를 삭제할까요?';

  @override
  String get communityTagLockAction => '잠그기';

  @override
  String get communityTagUnlockAction => '잠금 해제';

  @override
  String get communityTagUnlockBeforeDelete => '이 태그를 삭제하려면 게시자가 잠금을 해제해야 합니다.';

  @override
  String get settingsSupportTitle => '도움말 및 문의';

  @override
  String get settingsSupportEmailCopied => '메일 주소를 복사했습니다';

  @override
  String get settingsGroupGeneral => '일반';

  @override
  String get settingsGroupDrawing => '그리기·입력';

  @override
  String get settingsGroupAppearance => '모양·화면';

  @override
  String get settingsGroupDataSupport => '데이터·지원';

  @override
  String get settingsSupportForm => '문의 양식 열기';

  @override
  String get settingsSupportLinkFailed => '문의 양식을 열 수 없습니다.';

  @override
  String get settingsRateAppTitle => '앱 평가하기';

  @override
  String get settingsRateAppSubtitle => '스토어에서 평점 남기기';

  @override
  String get settingsRateAppLinkFailed => '스토어를 열 수 없었습니다.';

  @override
  String get canvasToolbarToggleTooltip => '도구 모음 열기 또는 닫기';

  @override
  String get canvasFrameStripToggleTooltip => '프레임 목록 열기 또는 닫기';

  @override
  String get canvasFirstPanelsHint =>
      '브러시는 아래 도구 모음의 “브러시 설정”에서, 색은 색 동그라미에서 고를 수 있습니다. 버튼이 보이지 않으면 도구 모음을 옆으로 스크롤하세요.';

  @override
  String get canvasEdgeDoubleTapHint => '화면 가장자리를 두 번 탭하면 이전 또는 다음 프레임으로 이동합니다';

  @override
  String get canvasFirstPanelsHintPc =>
      '브러시와 색상 패널이 열려 있습니다. 오른쪽 위의 “PC 레이아웃 설정” 버튼에서 패널을 열거나 닫을 수 있습니다.';

  @override
  String get windowHeightRecommendation =>
      '창 높이가 800px 미만이라 화면 일부가 잘릴 수 있습니다. 창을 더 높게 해 주세요.';

  @override
  String get layerPanelToggleFolderTooltip => '폴더 펼치기 또는 접기';

  @override
  String get layerPanelShowLayerTooltip => '레이어 표시';

  @override
  String get layerPanelHideLayerTooltip => '레이어 숨기기';

  @override
  String get layerPanelMergeDownTooltip => '아래 레이어와 병합';

  @override
  String get timelineVideoTrackShowingFrames => '영상 프레임 표시 중(탭하면 소리 파형으로 전환)';

  @override
  String get timelineVideoTrackShowingWaveform => '소리 파형 표시 중(탭하면 영상 프레임으로 전환)';

  @override
  String get timelineVideoSoundFollowsSpeed => '소리도 같은 속도로 재생';

  @override
  String get timelineVideoSoundFollowsSpeedHint =>
      '끄면 소리는 클립의 처음부터 보통 속도로 재생되고, 영상의 속도만 바뀝니다.';

  @override
  String get timelinePitchLabel => '음높이(반음)';

  @override
  String get timelinePitchHint =>
      '속도를 바꿔도 음높이는 바뀌지 않습니다. 여기서 음높이만 올리거나 내릴 수 있습니다. 속도에 맞추기를 누르면 테이프를 빠르게 돌린 것처럼 속도에 맞는 음높이가 됩니다.';

  @override
  String get timelinePitchMatchSpeed => '속도에 맞추기';

  @override
  String get timelinePitchReset => '원래 음높이';

  @override
  String get timelinePitchInputLabel => '반음으로 입력';

  @override
  String get timelinePitchInvalid => '-24~+24 사이의 숫자를 입력하세요(소수도 가능합니다).';

  @override
  String get keyframeRetimeTitle => '키프레임 속도';

  @override
  String get keyframeRetimeHint =>
      '선택한 범위의 키 간격을 속도에 맞춰 바꿉니다. 값과 보간은 그대로이며, 범위 밖의 키는 움직이지 않습니다.';

  @override
  String get keyframeRetimeFrom => '범위의 첫 키';

  @override
  String get keyframeRetimeTo => '범위의 마지막 키';

  @override
  String get keyframeRetimeClash =>
      '키가 같은 프레임에 겹치거나, 범위 뒤의 키를 앞지르거나, 씬 밖으로 나가므로 이 속도로 할 수 없습니다.';

  @override
  String keyframeRetimePreview(String before, String after) {
    return '키 위치: $before → $after';
  }

  @override
  String get keyframePreviewGestureHint =>
      '미리보기를 드래그하여 이동하세요. 두 손가락으로 확대, 축소 또는 회전할 수 있습니다.';

  @override
  String get settingsAccountDeletionTitle => 'NIARIM 계정 삭제';

  @override
  String get accountDeletionConfirmTitle => '계정을 삭제하시겠어요?';

  @override
  String get accountDeletionConfirmBody =>
      '계정을 삭제하면 오팔, 미션, 프리미엄 계약 등 이 계정에 남은 것을 사용할 수 없게 됩니다. 이 작업은 되돌릴 수 없습니다. 확인이 끝나면 공식 사이트의 절차 페이지가 열립니다.';

  @override
  String get accountDeletionConfirmButton => '계정 삭제';

  @override
  String get settingsAccountDeletionSubtitle => '공식 사이트에서 진행';

  @override
  String get settingsAccountDeletionLinkFailed => '계정 삭제 페이지를 열 수 없습니다.';

  @override
  String get settingsCommerceDisclosure => '일본 특정상거래법에 따른 표기';

  @override
  String get settingsCommerceDisclosureLinkFailed =>
      '일본 특정상거래법에 따른 표기 페이지를 열 수 없습니다.';

  @override
  String get communitySampleReportUnavailable => '예시 작품과 작가는 신고할 수 없습니다.';

  @override
  String get communityReportAuthor => '사용자 신고';

  @override
  String get communityReportReason =>
      '신고 사유(운영자만 볼 수 있음). 아동 안전 관련 우려는 [CSAE]로 시작해 주세요.';

  @override
  String get communityReportSend => '신고 보내기';

  @override
  String get communityReportSent => '운영자에게 신고를 보냈습니다';

  @override
  String get communityChildSafetyStandards => '아동 안전 기준 확인';

  @override
  String get communityModerationSaved => '변경 사항을 저장했습니다';

  @override
  String get communityModerationFailed => '작업을 완료하지 못했습니다. 잠시 후 다시 시도해 주세요.';

  @override
  String get communityBlockAuthor => '사용자 차단';

  @override
  String get communityUnblockAuthor => '차단 해제';

  @override
  String get communityBlockPrivacyNotice =>
      '작품 광장에 로그인한 상태에서는 서로의 게시물이 표시되지 않습니다. 서로의 팔로우도 해제되며, 차단을 해제해도 팔로우는 복구되지 않습니다. 상대에게 알림을 보내지 않습니다.';

  @override
  String get communityBlockedUsers => '차단한 사용자';

  @override
  String get communityBlockedUsersEmpty => '차단한 사용자가 없습니다.';

  @override
  String get canvasViewActions => '캔버스 보기';

  @override
  String get canvasViewZoomIn => '확대';

  @override
  String get canvasViewZoomOut => '축소';

  @override
  String get canvasViewActualPixels => '실제 크기';

  @override
  String get canvasViewRotateLeft => '왼쪽으로 회전';

  @override
  String get canvasViewRotateRight => '오른쪽으로 회전';

  @override
  String get canvasViewResetRotation => '회전 초기화';

  @override
  String get canvasViewFlipHorizontal => '보기 좌우 반전';

  @override
  String get canvasViewFlipVertical => '보기 상하 반전';

  @override
  String get projectDetailShowPlaybackControls => '재생 컨트롤 표시';

  @override
  String get projectDetailHidePlaybackControls => '재생 컨트롤 숨기기';

  @override
  String get filterSaveSettings => '이 설정 저장';

  @override
  String get filterLoadSettings => '저장한 설정 적용';

  @override
  String get filterSettingsName => '설정 이름';

  @override
  String get filterSettingsEmpty => '이 필터에 저장된 설정이 없습니다.';

  @override
  String get filterSettingsSaved => '필터 설정을 저장했습니다';

  @override
  String get filterSettingsOverwriteTitle => '같은 이름의 설정이 있습니다';

  @override
  String filterSettingsOverwriteBody(String name) {
    return '“$name”은(는) 이미 저장되어 있습니다. 현재 설정으로 덮어쓸까요? 이전에 저장한 내용은 사라집니다.';
  }

  @override
  String get makingRecordProject => '이 작품의 제작 과정 기록';

  @override
  String get makingRecordProjectHint =>
      '기본값은 꺼짐입니다. 켜면 그리기·실행 취소·다시 실행할 때마다 바뀐 부분만 기록합니다. 기기 저장 공간을 사용합니다.';

  @override
  String get makingStartFrame => '시작 프레임';

  @override
  String get makingPlay => '메이킹 재생';

  @override
  String get makingTitle => '메이킹';

  @override
  String get makingEmpty => '이 작품의 제작 기록이 없습니다. 작품 상세에서 기록을 켜고 계속 편집하세요.';

  @override
  String get makingEmptyRecordingOn =>
      '기록이 켜져 있습니다. 캔버스에서 그리면 여기에 제작 과정이 기록됩니다.';

  @override
  String get makingLoadFailed => '제작 기록을 불러오지 못했습니다';

  @override
  String get makingStorageLimit =>
      '메이킹 기록 2GB 한도에 도달했습니다. 자동 기록은 중지되었으며 기존 기록은 유지됩니다.';

  @override
  String get makingExportLength => '동영상 길이';

  @override
  String makingExportLengthOriginal(String duration) {
    return '원래 길이($duration)';
  }

  @override
  String get makingExportSpeedOriginal => '원래 속도';

  @override
  String makingExportSpeedTimes(int times) {
    return '$times배속';
  }

  @override
  String makingExportLengthWithSpeed(String duration, String speed) {
    return '$duration (약 $speed배속)';
  }

  @override
  String get makingFormatWebm => 'WebM';

  @override
  String get makingExportLabel => '메이킹 내보내기';

  @override
  String get makingExportComplete => '메이킹 동영상을 내보냈습니다.';

  @override
  String get makingExportFailed => '메이킹 동영상을 내보내지 못했습니다.';

  @override
  String get makingDeleteHistory => '메이킹 기록 삭제';

  @override
  String get makingDeleteHistoryConfirm =>
      '이 작품의 모든 메이킹 스냅샷과 기록을 삭제할까요? 되돌릴 수 없습니다.';

  @override
  String get makingDeleteFailed => '메이킹 기록을 삭제하지 못했습니다.';

  @override
  String get makingHistoryDeleted => '메이킹 기록을 삭제했습니다.';

  @override
  String makingFrameCounter(int current, int total) {
    return '기록 $current / $total';
  }

  @override
  String get makingSkipToFirst => '첫 기록으로 이동';

  @override
  String get makingStepBack => '이전 기록으로';

  @override
  String get makingStepForward => '다음 기록으로';

  @override
  String get makingSkipToLast => '마지막 기록으로 이동';

  @override
  String get opalGiftPresentBox => '선물함';

  @override
  String opalGiftUnclaimedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '받지 않은 선물이 $count개 있습니다',
    );
    return '$_temp0';
  }

  @override
  String get opalGiftPresentEmpty => '받을 수 있는 선물이 없습니다';

  @override
  String get opalGiftPresentEmptyHint =>
      '운영자가 보낸 선물은 여기에 도착합니다. 수령 기한이 지난 선물은 표시되지 않습니다.';

  @override
  String get opalGiftClaim => '받기';

  @override
  String get opalGiftClaimed => '수령 완료';

  @override
  String opalGiftClaimUntil(DateTime deadline) {
    final intl.DateFormat deadlineDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String deadlineString = deadlineDateFormat.format(deadline);

    return '수령 기한: $deadlineString';
  }

  @override
  String opalGiftReceived(String amount) {
    return '$amount을 받았습니다';
  }

  @override
  String get opalGiftPresentExpired => '이 선물의 수령 기한이 지났습니다.';

  @override
  String get opalGiftPresentEnded => '이 선물은 더 이상 받을 수 없습니다.';

  @override
  String get opalGiftLoadFailed => '선물을 불러오지 못했습니다';

  @override
  String get opalGiftReload => '다시 불러오기';

  @override
  String get opalGiftClaimFailed => '받지 못했습니다. 통신 상태를 확인하고 다시 시도하세요.';

  @override
  String get opalGiftSignInRequired => 'Google 계정 로그인이 만료되었습니다. 다시 로그인하세요.';

  @override
  String get opalCouponEnter => '쿠폰 코드 입력';

  @override
  String get opalCouponIntro => 'SNS 등에서 배포된 쿠폰 코드를 입력하면 오팔을 받을 수 있습니다.';

  @override
  String get opalCouponOfferTitle => '쿠폰 코드가 있으신가요?';

  @override
  String get opalCouponOfferBody =>
      '쿠폰 코드를 입력하면 오팔을 받을 수 있습니다. 나중에 오팔·혜택 화면에서도 입력할 수 있습니다.';

  @override
  String get opalCouponField => '쿠폰 코드';

  @override
  String get opalCouponFieldHint => '예: ABCD-2345-EFGH';

  @override
  String get opalCouponFieldHelper => '대문자와 소문자, 공백, 하이픈은 구분하지 않습니다';

  @override
  String get opalCouponLater => '나중에';

  @override
  String get opalCouponErrorFormat => '코드는 영문과 숫자 4~32자입니다. 입력한 내용을 확인하세요.';

  @override
  String get opalCouponErrorNotFound => '이 쿠폰 코드를 찾을 수 없습니다. 입력한 내용을 확인하세요.';

  @override
  String get opalCouponErrorEnded => '이 쿠폰의 배포가 종료되었습니다.';

  @override
  String get opalCouponErrorExpired => '이 쿠폰은 유효 기간이 지났습니다.';

  @override
  String get opalCouponErrorNotYet => '이 쿠폰은 아직 사용할 수 없습니다. 배포가 시작된 후 입력하세요.';

  @override
  String get opalCouponErrorLimit => '이 쿠폰은 배포 수량의 상한에 도달했습니다.';

  @override
  String get opalCouponErrorUsed => '이 계정은 이미 이 쿠폰을 사용했습니다.';

  @override
  String get opalCouponErrorNewOnly => '이 쿠폰은 가입한 지 얼마 되지 않은 계정만 사용할 수 있습니다.';

  @override
  String get opalCouponErrorNotEligible => '이 계정으로는 이 쿠폰을 사용할 수 없습니다.';

  @override
  String get opalCouponErrorRateLimited =>
      '입력이 계속되어 잠시 접수를 중지했습니다. 1시간 정도 지난 후 입력하세요.';

  @override
  String get rewardUnlockHistoryPresent => '선물';

  @override
  String get rewardUnlockHistoryCoupon => '쿠폰';

  @override
  String loginAdDoubleEarned(String amount) {
    return '$amount을 획득했습니다';
  }

  @override
  String loginAdDoubleOffer(String amount) {
    return '광고를 보면 일반 광고의 2배인 $amount을 추가로 획득할 수 있습니다';
  }

  @override
  String loginAdDoubleRemaining(int count) {
    return '오늘 보상 2배 광고를 $count번 더 볼 수 있습니다';
  }

  @override
  String get loginAdDoubleWatch => '광고 보기';

  @override
  String get loginAdDoubleCheckAgain => '다시 확인';

  @override
  String get loginAdDoubleEnded =>
      '보상 2배 광고가 끝났습니다. 다음 로그인 보너스를 받으면 다시 볼 수 있습니다.';

  @override
  String get loginAdDoublePaused => '보상 2배 광고는 일시적으로 중지되었습니다';

  @override
  String get loginAdDoubleOfferChanged =>
      '광고 보상이 바뀌었습니다. 새 금액을 확인하고 다시 시도해 주세요.';

  @override
  String get rewardUnlockHistoryAdDouble => '보상형 광고(2배)';

  @override
  String opalEarnedMission(String mission) {
    return '미션 달성: $mission';
  }

  @override
  String opalEarnedPeriodicMission(String mission, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': '일일',
      'week': '주간',
      'other': '월간',
    });
    return '미션 달성: $mission($_temp0)';
  }

  @override
  String opalEarnedLoginMilestone(int days) {
    return '누적 로그인 $days일 달성 보너스';
  }

  @override
  String get opalEarnedLoginDaily => '로그인 보너스';

  @override
  String opalEarnedPresent(String title) {
    return '선물: $title';
  }

  @override
  String opalEarnedCoupon(String code) {
    return '쿠폰: $code';
  }

  @override
  String get filterSelectionTargetNote =>
      '선택 범위 자체가 대상입니다. 모양을 바꾸는 필터만 표시됩니다. 색만 바꾸거나 새 레이어에 그리는 필터는 선택 범위에 아무 효과가 없어서 표시하지 않습니다.';

  @override
  String get filterNotForSelection =>
      '이 필터는 선택 범위 자체에는 사용할 수 없습니다. 흐림, 왜곡, 도트 그림처럼 모양을 바꾸는 필터를 선택해 주세요.';

  @override
  String get layerPanelMenuSelectionFromLayer => '선택 영역으로 만들기';

  @override
  String get privacyPolicyOnlineLink => '온라인 개인정보 처리방침 열기';

  @override
  String get licenseTermsOnlineLink => '온라인 이용약관 열기';

  @override
  String get unsavedChangesDiscard => '버리고 돌아가기';

  @override
  String get paletteColorRemoved => '팔레트에서 색상을 삭제했습니다';

  @override
  String paletteColorSemantics(String hex) {
    return '색상 $hex. 탭하면 선택, 길게 누르면 삭제';
  }

  @override
  String get communityPlazaMenuTooltip => '메뉴';

  @override
  String get communityPlazaMenuSwitchAccount => '계정 전환';

  @override
  String get communityPlazaMenuAddAccount => '계정 추가';

  @override
  String get communityPlazaMenuInUse => '사용 중';

  @override
  String get communityPlazaMenuFreePlan => '무료 플랜';

  @override
  String get communityPlazaMenuPremiumPlan => '프리미엄';

  @override
  String communityPlazaMenuTapToSwitch(String plan) {
    return '$plan · 탭하여 전환';
  }

  @override
  String get communityPlazaMenuSwitchNote => '전환하면 게시물과 오팔도 해당 계정의 것으로 바뀝니다.';

  @override
  String communityPlazaMenuBalance(int amount) {
    return '잔액 $amount';
  }

  @override
  String get communityPlazaMenuPremiumCheck => '계약 상태 확인';

  @override
  String get communityPlazaMenuMuteSettingsSub => '단어·태그·사용자';

  @override
  String get autofillReferenceImageTitle => '참고용 선화';

  @override
  String get autofillReferenceImageHint =>
      '배경이 투명한 선화를 불러와 각 파츠의 위치를 탭하세요. 탭한 영역이 해당 파츠 색으로 칠해지고 옆에 파츠 이름이 표시됩니다.';

  @override
  String get autofillReferenceImageLoad => '참고용 선화 불러오기';

  @override
  String get autofillReferenceImageChange => '참고용 선화 바꾸기';

  @override
  String get autofillReferenceImageRemove => '참고용 선화 제거';

  @override
  String get autofillReferenceTapTransparent => '투명한 부분을 탭해 주세요';

  @override
  String get autofillReferenceZoomIn => '확대';

  @override
  String get autofillReferenceZoomOut => '축소';

  @override
  String get autofillReferencePan => '이동';

  @override
  String get autofillReferenceOpenColorScreen => '탭해서 색 지정하기';

  @override
  String get crossPlatformMissionTitle => '모바일× Windows 연동';

  @override
  String get crossPlatformMissionGoal => '스마트폰 앱과 Windows 앱 양쪽에서 같은 계정으로 로그인하기';

  @override
  String get crossPlatformMissionMobile => '스마트폰 앱';

  @override
  String get crossPlatformMissionWindows => 'Windows 앱';

  @override
  String get crossPlatformMissionUnavailable => '연동 미션을 불러오지 못했습니다';
}
