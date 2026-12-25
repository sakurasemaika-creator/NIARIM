// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get brushFoldTriggerDepthRatio =>
      'Profundidad de curva para iniciar el pliegue (× ancho del trazo)';

  @override
  String get homeTabProjects => 'Proyectos';

  @override
  String get homeTabShared => 'Compartidos';

  @override
  String get homeTabTrash => 'Papelera';

  @override
  String get homeTabWorks => 'Obras';

  @override
  String get homeTabBookmarked => 'Marcadores';

  @override
  String get homeBookmarkedEmptyTitle => 'No hay obras marcadas para mostrar';

  @override
  String get homeBookmarkedEmptyBody =>
      'Marca las obras públicas que te gusten en la Plaza de Obras para verlas aquí.';

  @override
  String get homeBookmarkedHiddenTitle => 'Tus marcadores se conservan';

  @override
  String get homeBookmarkedHiddenBody =>
      'Los filtros de visualización o los cambios de visibilidad pueden ocultarlas. Revisa los filtros en la Plaza de Obras.';

  @override
  String get homeBookmarkedLoading => 'Cargando tus marcadores…';

  @override
  String get homeBookmarkedLoadFailed => 'No se pudieron cargar tus marcadores';

  @override
  String get homeBookmarkedSignInBody =>
      'Conecta tu cuenta de Google en la Plaza de Obras para cargar tus marcadores.';

  @override
  String get homeSearchHint => 'Buscar por nombre de proyecto';

  @override
  String get homeSearchHintWorks => 'Buscar por nombre de obra';

  @override
  String get homeSearchHintShared => 'Buscar por nombre de archivo compartido';

  @override
  String get homeSearchHintTrash => 'Buscar en la papelera por nombre';

  @override
  String get homeBackToSplashTooltip => 'Volver a la pantalla de arranque';

  @override
  String get homeFavoritesOnly => 'Favoritos';

  @override
  String get homeAddSheetNewProject => 'Nuevo proyecto';

  @override
  String get homeAddSheetNewFolder => 'Nueva carpeta';

  @override
  String get homeSelectionAllSelect => 'Seleccionar todo';

  @override
  String get homeSelectionAllDeselect => 'Deseleccionar todo';

  @override
  String homeSelectionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seleccionados',
      one: '$count seleccionado',
    );
    return '$_temp0';
  }

  @override
  String get homeMoveToTrash => 'Mover a la papelera';

  @override
  String homeMoveToTrashConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Mover $count elementos a la papelera?',
      one: '¿Mover $count elemento a la papelera?',
    );
    return '$_temp0';
  }

  @override
  String get commonMove => 'Mover';

  @override
  String get homeShareFileDialogTitle => 'Archivo compartido';

  @override
  String homeSharedFileTooLarge(String size) {
    return 'El archivo compartido es demasiado grande para abrirlo. Este dispositivo puede abrir archivos de hasta $size.';
  }

  @override
  String homeSharedFileNoSpace(String size) {
    return 'No hay suficiente espacio libre en el dispositivo para abrir el archivo compartido. Libera al menos $size más y vuelve a abrirlo.';
  }

  @override
  String get homeSharedFileUnreadable =>
      'No se pudo abrir el archivo compartido. Vuelve a guardar el archivo e inténtalo de nuevo.';

  @override
  String get homeShareFileDialogContent =>
      '¿Guardar la obra de este archivo compartido en «Recibidos», en Compartidos?';

  @override
  String homeMissingFontsSnackbar(String names) {
    return 'Faltan fuentes: $names';
  }

  @override
  String get homeSharedImportedSnackbar =>
      'Añadido a «Recibidos», en Compartidos';

  @override
  String get homeSharedImportedWithAutofillSnackbar =>
      'Añadido a «Recibidos», en Compartidos, junto con sus ajustes de relleno automático';

  @override
  String homeSharedImportFailedSnackbar(String error) {
    return 'Error al cargar el archivo compartido: $error';
  }

  @override
  String get homeViewModeLarge => 'Grande';

  @override
  String get homeViewModeMedium => 'Mediano';

  @override
  String get homeViewModeSmall => 'Pequeño';

  @override
  String get homeViewModeDetail => 'Detalle';

  @override
  String get homeViewLayoutHeading => 'Diseño';

  @override
  String get homeViewLayoutTiles => 'Mosaico';

  @override
  String get homeViewSizeHeading => 'Tamaño';

  @override
  String get homeSortFieldName => 'Nombre';

  @override
  String get homeSortFieldUpdated => 'Actualizado';

  @override
  String get homeSortDirectionAscTooltip =>
      'Ascendente (toca para cambiar a descendente)';

  @override
  String get homeSortDirectionDescTooltip =>
      'Descendente (toca para cambiar a ascendente)';

  @override
  String get homeSharedEmpty => 'No hay proyectos compartidos';

  @override
  String homeProjectMeta(int fps, String duration) {
    return '${fps}fps · ${duration}s';
  }

  @override
  String get homeTrashLoadingFiles =>
      'Cargando obras exportadas y archivos compartidos que creaste…';

  @override
  String get homeTrashEmpty => 'La papelera está vacía';

  @override
  String homeTrashNoMatchTitle(String query) {
    return 'Nada en la papelera coincide con «$query»';
  }

  @override
  String get homeTrashNoKindTitle =>
      'No hay nada de los tipos seleccionados en la papelera';

  @override
  String homeTrashNoKindMatchTitle(String query) {
    return 'Nada de los tipos seleccionados coincide con «$query»';
  }

  @override
  String homeTrashDeletedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Eliminado el $dateString';
  }

  @override
  String get homePermanentDelete => 'Eliminar para siempre';

  @override
  String get homePermanentDeleteConfirmTitle => '¿Eliminar para siempre?';

  @override
  String get homePermanentDeleteConfirmBody =>
      'Esta acción no se puede deshacer.';

  @override
  String get homeWorksEmpty => 'Aún no hay obras exportadas';

  @override
  String get homeWorksEmptyHint =>
      'Exporta un vídeo o un GIF desde la línea de tiempo para verlo aquí.';

  @override
  String get homeWorkFolderEmpty => 'No hay obras exportadas en esta carpeta';

  @override
  String get homeSharedFolderEmpty =>
      'No hay proyectos compartidos en esta carpeta';

  @override
  String homeDeleteFolderKeepContents(String name) {
    return 'Se eliminará «$name». Su contenido volverá a la lista principal y no se eliminará.';
  }

  @override
  String get homeShareOpenWith => 'Compartir / Abrir en Fotos';

  @override
  String get homePreviewFailed => 'No se puede reproducir la vista previa';

  @override
  String get homeFirstLaunchMessage =>
      'Puedes crear animaciones dibujadas a mano';

  @override
  String get homeFirstLaunchStart => 'Comenzar';

  @override
  String get homeFirstLaunchSaveFailed =>
      'No se pudo guardar que ya viste este mensaje de bienvenida. Pulsa «Comenzar» para intentarlo de nuevo.';

  @override
  String get settingsScreenTitle => 'Ajustes';

  @override
  String get settingsBasicTitle => 'General';

  @override
  String get settingsBasicSubtitle => 'FPS, idioma, área de dibujo';

  @override
  String get settingsBasicSheetTitle => 'Ajustes generales';

  @override
  String get settingsDefaultFps => 'FPS predeterminados';

  @override
  String get settingsDefaultFpsSubtitle =>
      'Valor inicial para nuevos proyectos';

  @override
  String get settingsLanguage => 'Idioma';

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
  String get settingsSearchHint => 'Buscar en ajustes...';

  @override
  String get settingsPerformanceTitle => 'Rendimiento';

  @override
  String get settingsPerformanceSubtitle =>
      'Calidad, historial de deshacer, papelera, rendimiento';

  @override
  String get settingsGestureTitle => 'Gestos';

  @override
  String get settingsGestureSubtitle => 'Toque con dos dedos, pulsación larga';

  @override
  String get settingsPenTitle => 'Entrada de lápiz';

  @override
  String get settingsPenSubtitle => 'Presión, inclinación, botones del lápiz';

  @override
  String get settingsWorkspaceTitle => 'Espacio de trabajo';

  @override
  String get settingsWorkspaceSubtitle =>
      'Edición de la barra de herramientas, disposición de paneles';

  @override
  String get settingsBucketTitle => 'Bote de pintura';

  @override
  String get settingsBucketSubtitle => 'Tolerancia, expansión, bajo las líneas';

  @override
  String get settingsThemeTitle => 'Tema y apariencia';

  @override
  String get settingsThemeSubtitle => 'Colores del tema, texto y fondo';

  @override
  String get settingsNotificationsSubtitle =>
      'Notificaciones push en este dispositivo, registro y publicación de obras';

  @override
  String get settingsWatermarkTitle => 'Marca de agua';

  @override
  String get settingsWatermarkSubtitle => 'Marca de agua personalizada';

  @override
  String get settingsTransferTitle => 'Transferencia';

  @override
  String get settingsTransferSubtitle =>
      'Exportar/importar ajustes, materiales y pinceles a otro dispositivo';

  @override
  String get settingsStorageSubtitle =>
      'Ver qué ocupa espacio, liberar espacio o borrar todos los datos';

  @override
  String get settingsFontTitle => 'Gestión de fuentes';

  @override
  String get settingsFontSubtitle =>
      'Añadir, buscar y eliminar fuentes TTF/OTF';

  @override
  String get settingsNoResults => 'No se encontraron ajustes coincidentes';

  @override
  String get settingsTermsLicense => 'Términos y licencias';

  @override
  String get settingsDrawingAreaTitle => 'Área de dibujo predeterminada';

  @override
  String get settingsDrawingAreaHint =>
      'Se usa como valor inicial al crear un nuevo proyecto.';

  @override
  String get settingsDrawingAreaWiden => 'Ampliar el área de dibujo';

  @override
  String get settingsDrawingAreaScale => 'Escala';

  @override
  String settingsScaleValue(String scale) {
    return '$scale×';
  }

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get commonReset => 'Restablecer';

  @override
  String get commonCreate => 'Crear';

  @override
  String get commonChange => 'Cambiar';

  @override
  String get commonDelete => 'Eliminar';

  @override
  String get confirmDeleteGenericBody =>
      '¿Seguro que quieres eliminar esto? Esta acción no se puede deshacer.';

  @override
  String confirmDeleteNamedBody(String name) {
    return '¿Eliminar «$name»? Esta acción no se puede deshacer.';
  }

  @override
  String get commonFavoriteDeleteBlocked =>
      'No se puede eliminar un elemento favorito. Quítalo primero de favoritos.';

  @override
  String get commonSave => 'Guardar';

  @override
  String commonSavedAsSnackbar(String name) {
    return 'Guardado como «$name»';
  }

  @override
  String get commonRestore => 'Restaurar';

  @override
  String get commonClose => 'Cerrar';

  @override
  String get commonRename => 'Renombrar';

  @override
  String get commonCopy => 'Copiar';

  @override
  String get commonCut => 'Cortar';

  @override
  String get commonPaste => 'Pegar';

  @override
  String get commonDuplicate => 'Duplicar';

  @override
  String commonLabelWithValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get commonOk => 'Aceptar';

  @override
  String get gestureSettingsTitle => 'Ajustes de gestos';

  @override
  String get gestureTwoFingerTap => 'Toque con dos dedos';

  @override
  String get gestureThreeFingerTap => 'Toque con tres dedos';

  @override
  String get gestureFourOrMoreFingerTap => 'Toque con cuatro dedos o más';

  @override
  String get gestureTwoFingerSwipe => 'Deslizar horizontalmente con dos dedos';

  @override
  String get gestureLongPress => 'Pulsación larga';

  @override
  String get gestureHoldEyedropperSection => 'Cuentagotas al mantener pulsado';

  @override
  String get gestureHoldEyedropperTitle =>
      'Activar el cuentagotas al mantener pulsado';

  @override
  String get gestureHoldEyedropperHint =>
      'Mientras dibujas con la pluma o la goma, mantener el dedo quieto un momento toma el color de esa posición como color actual.';

  @override
  String get gestureHoldEyedropperDurationLabel => 'Duración de espera';

  @override
  String get gestureTouchSection => 'Gestos con los dedos';

  @override
  String get gestureHoldEyedropperNeedsLongPress =>
      'Disponible cuando «Pulsación larga», arriba, está configurada como «Cuentagotas».';

  @override
  String get gestureHoldEyedropperUseLongPress =>
      'Usar el cuentagotas al pulsar largo';

  @override
  String gestureHoldEyedropperSecondsValue(String seconds) {
    return '$seconds s';
  }

  @override
  String get gestureActionUndo => 'Deshacer';

  @override
  String get gestureActionRedo => 'Rehacer';

  @override
  String get gestureActionEyedropper => 'Cuentagotas';

  @override
  String get gestureActionPanTool => 'Herramienta de mano';

  @override
  String get gestureActionEraserToggle => 'Alternar goma de borrar';

  @override
  String get gestureActionBrushToggle => 'Alternar pincel';

  @override
  String get gestureActionFrameMove => 'Cambiar de fotograma';

  @override
  String get gestureActionNextTool => 'Cambio rápido de herramienta';

  @override
  String get gestureActionOnionSkinToggle => 'Activar/desactivar papel cebolla';

  @override
  String get gestureActionNone => 'No hacer nada';

  @override
  String get homeDrawerAppTagline =>
      'App de creación de animación dibujada a mano';

  @override
  String get homeDrawerAutofillPreset => 'Ajustes de relleno automático';

  @override
  String get homeDrawerSettings => 'Ajustes';

  @override
  String get gestureActionNoneShort => 'Ninguna';

  @override
  String get pressureTryDrawHint =>
      'Puedes probar a dibujar con este ajuste (con un lápiz óptico se refleja la presión real)';

  @override
  String get pressureTryDrawClear => 'Borrar';

  @override
  String get penSettingsStabilizationSection => 'Estabilización';

  @override
  String get penSettingsStabilizationStrength => 'Intensidad';

  @override
  String get penSettingsStabilizationHint =>
      'Suaviza los pequeños temblores de la punta del lápiz para que las líneas salgan suaves. Cuanto más intensa, menos temblor queda, pero la línea sigue a la punta con un ligero retraso. Con 0 no se suaviza. La misma intensidad se aplica a todos los pinceles.';

  @override
  String get penSettingsTitle => 'Ajustes de entrada de lápiz';

  @override
  String get penSettingsPalmRejectionTitle => 'Rechazo de palma';

  @override
  String get penSettingsPalmRejectionHint =>
      'Evita entradas accidentales con un solo dedo mientras usas un lápiz. Los gestos con dos o más dedos siguen disponibles.';

  @override
  String get penSettingsCurveSection => 'Curva de presión';

  @override
  String get penSettingsCurveHint =>
      'Un ajuste más débil hace que la presión aumente gradualmente; uno más fuerte hace que aumente de forma pronunciada.';

  @override
  String get penSettingsCurveWeak => 'Débil';

  @override
  String get penSettingsCurveNormal => 'Normal';

  @override
  String get penSettingsCurveStrong => 'Fuerte';

  @override
  String get penSettingsCurveCustom => 'Personalizada';

  @override
  String get penSettingsCustomGraphHint =>
      'Toca un espacio vacío del gráfico para añadir un punto, arrastra un punto para moverlo o tócalo dos veces para eliminarlo (los puntos de inicio y fin no se pueden eliminar).';

  @override
  String get penSettingsGraphAxes =>
      'Horizontal: presión del lápiz. Vertical: efecto en el grosor y la opacidad.';

  @override
  String get penSettingsResetCurveButton =>
      'Restablecer valores predeterminados';

  @override
  String get penSettingsPerBrushNote =>
      'Nota: el ajuste de presión «Aplicar al tamaño/opacidad» es específico de cada pincel (cámbialo en el panel de ajustes del pincel).';

  @override
  String get penSettingsButtonSection => 'Ajustes de botones del lápiz';

  @override
  String get penSettingsButton1 => 'Botón 1';

  @override
  String get penSettingsButton2 => 'Botón 2';

  @override
  String get bucketSettingsTitle => 'Ajustes del bote de pintura';

  @override
  String get bucketSettingsToleranceSection => 'Tolerancia de color';

  @override
  String get bucketSettingsToleranceHint =>
      'Ajusta cuánta diferencia de color respecto al píxel tocado se sigue considerando la misma área. Cuanto mayor sea el valor, más se extiende el relleno incluso con bordes de color difusos.';

  @override
  String get bucketSettingsExpandSection => 'Expansión';

  @override
  String get bucketSettingsExpandHint =>
      'Expande el área rellenada hacia fuera el número de píxeles indicado, para cubrir pequeños huecos cerca del dibujo de líneas.';

  @override
  String get bucketSettingsUnderLineTitle => 'Pasar por debajo de las líneas';

  @override
  String get bucketSettingsUnderLineHint =>
      'En vez de pintar sobre el dibujo de líneas, la expansión se combina detrás de los píxeles existentes: la línea conserva su aspecto mientras se cierran los huecos en sus bordes suavizados.';

  @override
  String get bucketSettingsUnderLineDisabledHint =>
      'No tiene efecto cuando «Expansión» es 0 px.';

  @override
  String fontCatalogSearchHint(int count) {
    return 'Buscar por nombre de fuente... ($count fuentes)';
  }

  @override
  String get fontCatalogCategories => 'Categorías de fuentes';

  @override
  String get fontCatalogAll => 'Todas';

  @override
  String get fontCatalogNoResults => 'No se encontraron fuentes coincidentes';

  @override
  String get rulerPanelTitle => 'Regla';

  @override
  String get rulerTypeLine => 'Regla recta';

  @override
  String get rulerTypeEllipse => 'Regla elíptica';

  @override
  String get rulerTypeRadial => 'Regla de líneas radiales';

  @override
  String get rulerTypeOnePoint => 'Perspectiva de un punto';

  @override
  String get rulerTypeTwoPoint => 'Perspectiva de dos puntos';

  @override
  String get rulerTypeThreePoint => 'Perspectiva de tres puntos';

  @override
  String get rulerTypeFisheye => 'Perspectiva de ojo de pez';

  @override
  String get rulerTypeCurve => 'Regla curva';

  @override
  String get rulerTypeRotational => 'Regla de simetría rotacional';

  @override
  String get rulerTypeRadialMirror => 'Regla espejo radial';

  @override
  String get rulerTypeMirror => 'Regla espejo';

  @override
  String get rulerSnap => 'Ajustar a la regla';

  @override
  String get rulerDivisions => 'Divisiones';

  @override
  String get compositionGuideTitle => 'Guías de composición';

  @override
  String get compositionGuideGoldenSpiral => 'Espiral áurea';

  @override
  String get compositionGuidePhiGrid => 'Cuadrícula phi';

  @override
  String get compositionGuideGoldenTriangles => 'Triángulos áureos';

  @override
  String get compositionGuideRuleOfThirds => 'Regla de los tercios';

  @override
  String get compositionGuideDiagonalMethod => 'Método diagonal';

  @override
  String get compositionGuideDynamicSymmetry => 'Simetría dinámica';

  @override
  String get compositionGuideRotate90 => 'Girar 90°';

  @override
  String get compositionGuideFlipHorizontal => 'Voltear horizontalmente';

  @override
  String get compositionGuideHintLocked =>
      'Proporción áurea bloqueada. Mueve, gira y cambia el tamaño sin deformar.';

  @override
  String get compositionGuideHintFree =>
      'Proporción libre. Arrastra cada esquina para ajustar ancho y alto.';

  @override
  String get transferScreenTitle => 'Transferencia (.niatra)';

  @override
  String get transferInstructionHint =>
      'Selecciona los elementos que quieres transferir a otro dispositivo.';

  @override
  String get transferItemSettings => 'Ajustes';

  @override
  String get transferItemMaterials => 'Materiales';

  @override
  String get transferItemBrush => 'Pinceles';

  @override
  String get transferItemPresets => 'Ajustes de relleno automático';

  @override
  String get transferItemTheme => 'Tema';

  @override
  String get transferItemPalette => 'Paletas (selector de color y pixel art)';

  @override
  String get transferProjectsSectionTitle => 'Proyectos en curso (opcional)';

  @override
  String get transferProjectsHint =>
      'Selecciona solo los proyectos que quieras incluir en la transferencia. Los proyectos seleccionados se transfieren por completo, incluidos sus materiales y fuentes.';

  @override
  String get transferProjectsEmpty => 'Aún no hay proyectos.';

  @override
  String get transferImport => 'Importar';

  @override
  String get transferExport => 'Exportar';

  @override
  String get transferExportSuccessSnackbar => 'Archivo .niatra exportado';

  @override
  String get transferImportSuccessSnackbar => 'Archivo .niatra importado';

  @override
  String transferImportAddedCopiesSnackbar(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Archivo .niatra importado. $count elementos eran distintos en este dispositivo: se conservaron las versiones de este dispositivo y las importadas se añadieron con nombres como «$name»',
      one:
          'Archivo .niatra importado. 1 elemento era distinto en este dispositivo: se conservó la versión de este dispositivo y la importada se añadió como «$name»',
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
          '$count atajos importados, como «$name» ($combo), no se añadieron porque este dispositivo usa las mismas teclas para otras acciones. Para usarlos, añádelos con otras teclas en los ajustes de Atajos',
      one:
          'El atajo importado «$name» ($combo) no se añadió porque este dispositivo usa las mismas teclas para otra acción. Para usarlo, añádelo con otras teclas en los ajustes de Atajos',
    );
    return '$_temp0';
  }

  @override
  String get folderManagementTitle => 'Gestión de carpetas';

  @override
  String get folderManagementCreateNew => 'Nueva';

  @override
  String get folderManagementEmpty => 'Aún no hay carpetas';

  @override
  String get folderCreateFailed =>
      'No se pudo crear la carpeta. Inténtalo de nuevo.';

  @override
  String get folderChangesSaveFailed =>
      'No se pudieron guardar los cambios de la carpeta. Inténtalo de nuevo.';

  @override
  String get folderChangesPartiallySaved =>
      'Solo se han guardado algunos cambios. Comprueba la lista e inténtalo de nuevo.';

  @override
  String get folderNameLabel => 'Nombre de la carpeta';

  @override
  String get folderMoveToTitle => 'Mover a carpeta';

  @override
  String folderMoveSheetSemanticsLabel(String name) {
    return 'Mover «$name» a una carpeta';
  }

  @override
  String folderColorOptionSemanticsLabel(String code) {
    return 'Color de la carpeta $code';
  }

  @override
  String colorPickerCurrentColorSemanticsLabel(String code) {
    return 'Color seleccionado $code';
  }

  @override
  String get folderNone => 'Sin carpeta';

  @override
  String folderMovedIntoSnackbar(String folder) {
    return 'Se movió a «$folder»';
  }

  @override
  String get folderMovedOutSnackbar => 'Se sacó de la carpeta';

  @override
  String creativeFolderDeleteBody(String name) {
    return '¿Eliminar «$name»? Su contenido se moverá a «Sin carpeta».';
  }

  @override
  String get creativeAssetNameLabel => 'Nombre';

  @override
  String creativeAssetNameEmptyHint(String defaultName) {
    return 'Si se deja vacío, se creará como «$defaultName».';
  }

  @override
  String get commonAdd => 'Añadir';

  @override
  String get commonSearch => 'Buscar';

  @override
  String get autofillPresetSelectionTitle =>
      'Ajustes de relleno automático a usar';

  @override
  String get autofillPresetSelectionHint =>
      'Elegir solo los ajustes de relleno automático usados en este proyecto mantiene la lista de asignación de partes más corta y fácil de revisar.';

  @override
  String autofillPresetSelectionPartCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count partes',
      one: '$count parte',
    );
    return '$_temp0';
  }

  @override
  String get autofillPresetSelectionButton =>
      'Seleccionar ajustes de relleno automático a usar';

  @override
  String autofillPresetSelectionCountLabel(int count) {
    return 'Ajustes de relleno automático: $count seleccionados';
  }

  @override
  String get commonEdit => 'Editar';

  @override
  String get commonFavoriteToggle => 'Alternar favorito';

  @override
  String get commonIncrease => 'Aumentar';

  @override
  String get commonDecrease => 'Disminuir';

  @override
  String get commonPlay => 'Reproducir';

  @override
  String get commonPause => 'Pausar';

  @override
  String get fontCatalogDownloadTooltip => 'Descargar fuente';

  @override
  String get timelineBackToCanvasTooltip => 'Guardar y volver al lienzo';

  @override
  String get timelineBackToProjectListTooltip =>
      'Volver a la lista de proyectos';

  @override
  String get timelineBackToProjectListSaveButton => 'Guardar y volver';

  @override
  String get timelineSkipToStart => 'Ir al primer fotograma';

  @override
  String get timelineStepBack => 'Retroceder un fotograma';

  @override
  String get timelineStepForward => 'Avanzar un fotograma';

  @override
  String get timelineSkipToEnd => 'Ir al último fotograma';

  @override
  String get timelineLoopOnTooltip =>
      'Reproducción en bucle: ACTIVADA (toca para desactivar)';

  @override
  String get timelineLoopOffTooltip =>
      'Reproducción en bucle: DESACTIVADA (toca para activar)';

  @override
  String get quickToolPanelTitle => 'Ajustes de acceso rápido';

  @override
  String get quickToolBrushUnavailable => 'Pincel no disponible';

  @override
  String get quickToolEmpty => 'No hay herramientas registradas';

  @override
  String get quickToolAddCurrentBrush => 'Añadir pincel actual';

  @override
  String get quickToolEraser => 'Goma de borrar';

  @override
  String get quickToolEyedropper => 'Gotero';

  @override
  String get quickToolBucket => 'Bote de pintura';

  @override
  String quickToolSizeDialogTitle(String brushName) {
    return 'Tamaño de $brushName';
  }

  @override
  String get settingsShortcutTitle => 'Atajos';

  @override
  String get settingsShortcutSubtitle =>
      'Asigna herramientas y acciones al teclado o dispositivo de mano izquierda';

  @override
  String get shortcutSettingsTitle => 'Atajos';

  @override
  String get shortcutSettingsHint =>
      'Asigna teclas del teclado o de un dispositivo de mano izquierda a herramientas (hasta un pincel y tamaño concretos) o a acciones como Deshacer/Rehacer. Funciona tanto en el modo Lienzo como en el modo Línea de tiempo.';

  @override
  String get shortcutEmpty => 'No hay atajos registrados';

  @override
  String get shortcutResetButton => 'Restaurar los atajos predeterminados';

  @override
  String get shortcutResetConfirmTitle =>
      '¿Restaurar los atajos predeterminados?';

  @override
  String get shortcutResetConfirmBody =>
      'Se quitarán los atajos que hayas añadido, y los que hayas cambiado o eliminado volverán a sus teclas originales.';

  @override
  String get shortcutResetConfirmAction => 'Restaurar';

  @override
  String get shortcutResetDone => 'Se restauraron los atajos predeterminados.';

  @override
  String get shortcutCaptureTitle => 'Pulsa una tecla';

  @override
  String get shortcutCaptureHint =>
      'Pulsa la combinación de teclas que quieras asignar (puedes mantener Ctrl/Shift/Alt, etc. a la vez). Pulsa Esc para cancelar.';

  @override
  String shortcutChooseActionTitle(String combo) {
    return '¿Qué debe hacer $combo?';
  }

  @override
  String get shortcutActionTypeTool => 'Elegir una herramienta';

  @override
  String get shortcutActionTypeCommand => 'Acción principal';

  @override
  String get shortcutCommandUndo => 'Deshacer';

  @override
  String get shortcutCommandRedo => 'Rehacer';

  @override
  String get shortcutCommandToggleLayerPanel =>
      'Alternar panel de capas (Lienzo)';

  @override
  String get shortcutCommandPlayPause => 'Reproducir/Pausar (Línea de tiempo)';

  @override
  String get shortcutCommandPreviousFrame =>
      'Fotograma anterior (Línea de tiempo)';

  @override
  String get shortcutCommandNextFrame =>
      'Fotograma siguiente (Línea de tiempo)';

  @override
  String get shortcutCommandSelectAll => 'Seleccionar todo';

  @override
  String get shortcutCommandCopy => 'Copiar';

  @override
  String get shortcutCommandCut => 'Cortar';

  @override
  String get shortcutCommandPaste => 'Pegar';

  @override
  String get shortcutConflictTitle => 'Ya está asignado';

  @override
  String shortcutBindingName(String key, String action) {
    return '$key: $action';
  }

  @override
  String shortcutConflictBody(String combo, String existingLabel) {
    return '$combo ya está asignado a «$existingLabel». ¿Deseas sobrescribirlo?';
  }

  @override
  String get shortcutConflictOverwrite => 'Sobrescribir';

  @override
  String get materialListTitle => 'Gestión de materiales';

  @override
  String materialRemoveUnused(int count) {
    return 'Eliminar no usados ($count)';
  }

  @override
  String get materialEmptyTitle => 'No hay materiales';

  @override
  String get materialEmptyHint =>
      'Añade imágenes, vídeos o audio desde la línea de tiempo y aparecerán aquí';

  @override
  String get materialUsedLabel => 'En uso';

  @override
  String get materialUnusedLabel => 'Sin usar';

  @override
  String get materialMissingLabel => 'Falta';

  @override
  String get materialDeleteTooltipUsed =>
      'No se puede eliminar mientras esté en uso';

  @override
  String get materialRemoveOneConfirmTitle => '¿Eliminar este material?';

  @override
  String get materialRemoveUnusedConfirmTitle =>
      '¿Eliminar todos los materiales sin usar?';

  @override
  String get materialRemoveUnusedConfirmBody =>
      'Esto eliminará todos los materiales que no estén referenciados en ninguna parte del proyecto. Esta acción no se puede deshacer.';

  @override
  String materialRemovedSnackbar(int count) {
    return 'Se eliminaron $count material(es) sin usar';
  }

  @override
  String get watermarkEmptyTitle => 'Aún no hay marcas de agua';

  @override
  String get watermarkEmptyHint =>
      'Toca el botón + para añadir una marca de agua de imagen o texto';

  @override
  String get watermarkAddFromImage => 'Añadir desde imagen';

  @override
  String get watermarkAddText => 'Introducir texto';

  @override
  String get watermarkImageImportFailed =>
      'No se pudo cargar la imagen. Elige otra.';

  @override
  String get watermarkAddedSnackbar => 'Marca de agua añadida';

  @override
  String get watermarkTextDialogTitle => 'Añadir marca de agua de texto';

  @override
  String get watermarkTextFieldLabel => 'Texto a mostrar';

  @override
  String get watermarkTextColorLabel => 'Color del texto';

  @override
  String get watermarkTextColorTapHint => 'Toca para elegir un color';

  @override
  String get watermarkDropShadowLabel => 'Sombra paralela';

  @override
  String get watermarkShadowColorLabel => 'Color de sombra';

  @override
  String get watermarkShadowOffsetXLabel => 'Desplazamiento X de sombra';

  @override
  String get watermarkShadowOffsetYLabel => 'Desplazamiento Y de sombra';

  @override
  String get watermarkShadowBlurLabel => 'Desenfoque de sombra';

  @override
  String get watermarkOutlineLabel => 'Contorno';

  @override
  String get watermarkOutlineColorLabel => 'Color de contorno';

  @override
  String get watermarkOutlineWidthLabel => 'Grosor de contorno';

  @override
  String get premiumActiveLabel => 'Premium activo';

  @override
  String get premiumVsTitle => 'Gratis vs Premium';

  @override
  String get premiumHeroTitle => 'Hasta 2 horas. Sin marca final.';

  @override
  String get premiumHeroHighlightDuration => 'Hasta 2 horas';

  @override
  String get premiumHeroHighlightWatermark =>
      'Mostrar u ocultar la marca final oficial';

  @override
  String get premiumHeroHighlightGrading => 'Curva de tonos /\nniveles';

  @override
  String get premiumPlanSectionTitle => 'Planes';

  @override
  String get premiumCheckoutPending => 'Compra en curso en Google Play.';

  @override
  String get premiumCheckoutStartFailed =>
      'No se pudo abrir la pantalla de compra de Google Play. Vuelve a seleccionar un plan.';

  @override
  String get premiumErrorSignInRequired =>
      'Para comprar, inicia sesión con tu cuenta de Google y conéctate al servidor que confirma las compras.';

  @override
  String get premiumErrorStoreUnavailable =>
      'No se puede conectar con Google Play. Comprueba la conexión e inténtalo de nuevo.';

  @override
  String get premiumErrorProductUnavailable =>
      'No se pudo cargar la información de los planes. Inténtalo de nuevo más tarde.';

  @override
  String get premiumErrorVerifierUnavailable =>
      'No se pueden iniciar compras porque el servidor que las confirma no está disponible. Inténtalo de nuevo más tarde.';

  @override
  String get premiumErrorNotConfirmed =>
      'No se pudo confirmar la compra con el servidor. Usa «Restaurar compras» para volver a comprobarla.';

  @override
  String get premiumErrorNoValidPurchase =>
      'No se encontró ninguna compra válida de Google Play.';

  @override
  String get premiumErrorVerificationFailed =>
      'No se pudo confirmar la compra. Usa «Restaurar compras» para volver a comprobarla.';

  @override
  String get premiumErrorPurchaseFailed =>
      'No se pudo completar la compra. Inténtalo de nuevo.';

  @override
  String get premiumRestoreFailed =>
      'No se pudieron restaurar las compras. Inténtalo de nuevo.';

  @override
  String get premiumStoreUnavailable =>
      'No se pudo cargar la información de compra de la tienda. Comprueba la conexión y vuelve a intentarlo.';

  @override
  String get premiumYearlyTitle => 'Plan anual';

  @override
  String get premiumYearlyPrice => '¥5.500/año';

  @override
  String get premiumYearlyOriginalPrice => '¥6.600';

  @override
  String get premiumMonthlyTitle => 'Plan mensual';

  @override
  String premiumYearlyPerMonth(String price) {
    return '$price al mes';
  }

  @override
  String premiumYearlySaving(String price) {
    return 'Ahorras $price frente a 12 meses del plan mensual';
  }

  @override
  String get premiumRestorePurchases => 'Restaurar compras';

  @override
  String get premiumManageSubscription =>
      'Gestionar la suscripción en Google Play';

  @override
  String get premiumManageSubscriptionFailed =>
      'No se pudo abrir la página de suscripciones de Google Play.';

  @override
  String get premiumCheckoutStartFailedMicrosoft =>
      'No se pudo abrir la pantalla de compra de Microsoft Store. Vuelve a seleccionar un plan.';

  @override
  String get desktopOAuthBrowserSuccess =>
      'Has iniciado sesión en NIARIM. Puedes cerrar esta pestaña.';

  @override
  String get desktopOAuthBrowserFailure =>
      'No se completó el inicio de sesión en NIARIM. Puedes cerrar esta pestaña.';

  @override
  String get premiumManageSubscriptionMicrosoft =>
      'Gestionar la suscripción en tu cuenta de Microsoft';

  @override
  String get premiumManageSubscriptionFailedMicrosoft =>
      'No se pudo abrir la página de suscripciones de tu cuenta de Microsoft.';

  @override
  String get premiumAutoRenewNoteMicrosoft =>
      'Los planes mensual y anual se renuevan automáticamente hasta que los canceles. Puedes cancelarlos en cualquier momento en tu cuenta de Microsoft, en «Servicios y suscripciones».';

  @override
  String get premiumCancelSubscription => 'Cancelar la suscripción';

  @override
  String get premiumCancelDialogTitle => '¿Cancelar la suscripción?';

  @override
  String premiumCancelDialogBody(String date) {
    return 'Al cancelar se detiene la renovación automática y no se te volverá a cobrar. Podrás seguir usando Premium hasta el $date. El periodo ya pagado no se reembolsa.';
  }

  @override
  String get premiumCancelDialogConfirm => 'Cancelar la suscripción';

  @override
  String get premiumCancelDialogBack => 'Atrás';

  @override
  String get premiumCancelCompleted =>
      'Suscripción cancelada. Podrás usar Premium hasta el final del periodo actual.';

  @override
  String get premiumErrorCancelFailed =>
      'No se pudo cancelar la suscripción. Inténtalo de nuevo más tarde.';

  @override
  String get premiumRestoreNothingFound =>
      'No se encontró ninguna compra que restaurar para esta cuenta de Google. Comprueba que has iniciado sesión con la cuenta de Google con la que compraste.';

  @override
  String get premiumRestoreSignInRequired =>
      'Para restaurar las compras, inicia sesión con la cuenta de Google con la que compraste.';

  @override
  String get premiumRestoredSnackbar =>
      'Se restauró tu compra. Premium está activo.';

  @override
  String get premiumComparisonFeature => 'Función';

  @override
  String get premiumComparisonFree => 'Gratis';

  @override
  String get premiumFeatureDrawing => 'Dibujo y animación';

  @override
  String get premiumFeatureTimeline => 'Línea de tiempo';

  @override
  String get premiumFeatureExport => 'Exportación de vídeo';

  @override
  String get premiumDurationExportNote =>
      'Para exportar por completo un proyecto de más de 90 segundos necesitas Premium o la ventaja de duración ampliada. Puedes exportar los primeros 90 segundos.';

  @override
  String get premiumFeatureMaxDuration => 'Duración máx.';

  @override
  String get premiumFeatureEndLogo => 'Marca final oficial';

  @override
  String get premiumFeatureMakingEndLogo =>
      'Marca final oficial en los vídeos del proceso';

  @override
  String get premiumFeatureGifCornerLogo =>
      'Logo de NIARIM en la esquina de los GIF';

  @override
  String get premiumFeatureWatermark =>
      'Añadir y editar tu propia marca de agua';

  @override
  String get premiumFeatureToneCurve => 'Curva de tonos';

  @override
  String get premiumFeatureLevelCorrection => 'Corrección de niveles';

  @override
  String get premiumFeatureAds => 'Anuncios';

  @override
  String get premiumFeatureCommunityUpload =>
      'Publicaciones diarias en Plaza de Obras';

  @override
  String get premiumValueYes => 'Sí';

  @override
  String get premiumValueNo => 'No';

  @override
  String get premiumValueRemovable => 'Se puede quitar';

  @override
  String get premiumValueDuration2Hours => '2 horas';

  @override
  String get premiumValueDuration90Sec => '90 s';

  @override
  String get premiumValueUploadFree => '1 obra';

  @override
  String get premiumValueUploadPremium => '3 obras';

  @override
  String get premiumPlanRecommendedBadge => 'Recomendado';

  @override
  String get premiumMonthlyPrice => '¥550/mes';

  @override
  String get toolbarItemPen => 'Pluma';

  @override
  String get toolbarItemEraser => 'Goma de borrar';

  @override
  String get toolbarItemBucket => 'Bote de pintura';

  @override
  String get toolbarItemEyedropper => 'Cuentagotas';

  @override
  String get toolbarItemFinger => 'Dedo';

  @override
  String get toolbarItemPan => 'Mano';

  @override
  String get toolbarItemSelect => 'Selección';

  @override
  String get toolbarItemText => 'Texto';

  @override
  String get toolbarItemShape => 'Forma';

  @override
  String get toolbarItemColor => 'Color';

  @override
  String get workspaceScreenTitle => 'Ajustes del espacio de trabajo';

  @override
  String get workspaceToolbarEditSection =>
      'Edición de la barra de herramientas';

  @override
  String get workspaceToolbarEditHint =>
      'Selecciona qué herramientas mostrar con las casillas y arrastra para reordenarlas.';

  @override
  String get workspaceToolbarPcOnlyHint =>
      'Solo se muestra en la barra de herramientas en orientación horizontal';

  @override
  String get workspaceToolbarPanDisabledHint => 'No disponible en modo móvil';

  @override
  String get workspaceResetToolbarDefault =>
      'Restablecer valores predeterminados';

  @override
  String get workspacePanelLayoutSection => 'Disposición de paneles';

  @override
  String get workspaceLeftHandedMode => 'Modo zurdo';

  @override
  String get workspaceLeftHandedSubtitlePc =>
      'Intercambiar los paneles de izquierda a derecha';

  @override
  String get workspaceLeftHandedSubtitleMobile =>
      'Solo disponible en modo PC/DeX';

  @override
  String get workspacePcModeSection => 'Modo PC (DeX)';

  @override
  String get workspacePcModeHint =>
      'En horizontal con un ratón, lápiz o trackpad conectado, la aplicación cambia automáticamente a la disposición profesional con los paneles fijos. Configúralo manualmente aquí si quieres forzarlo. En pantallas de menos de 600 px de ancho se usa la disposición del modo móvil aunque el modo PC esté fijado.';

  @override
  String get workspacePcModeAuto =>
      'Automático (horizontal con ratón/lápiz/trackpad, recomendado)';

  @override
  String get workspacePcModeAlwaysPc => 'Siempre modo PC';

  @override
  String get workspacePcModeAlwaysMobile => 'Siempre modo móvil';

  @override
  String get workspaceSaveSection => 'Guardar espacio de trabajo';

  @override
  String get workspaceSaveHint =>
      'Guarda tus ajustes de modo zurdo, modo PC, barra de herramientas y herramientas rápidas con un nombre para poder cargarlos más tarde.';

  @override
  String get workspaceLoadButton => 'Cargar espacio de trabajo';

  @override
  String workspaceLoadConfirmBody(String name) {
    return 'Al cargar «$name», se reemplazarán los ajustes actuales del espacio de trabajo. Puedes guardarlos primero.';
  }

  @override
  String get workspaceEmptyToolbar => 'No hay herramientas para mostrar';

  @override
  String get workspaceSaveDialogTitle => 'Guardar espacio de trabajo';

  @override
  String get workspaceSaveDialogLabel =>
      'Nombre (p. ej., Animación, Dibujo lineal)';

  @override
  String get workspaceLoadRightHanded => 'Diestro';

  @override
  String get workspaceLoadLeftHanded => 'Zurdo';

  @override
  String get helpScreenTitle => 'Ayuda';

  @override
  String get helpSearchHint => 'Buscar...';

  @override
  String helpSearchResultCount(int count) {
    return 'Resultados ($count)';
  }

  @override
  String get helpNoResults => 'No se encontraron elementos coincidentes';

  @override
  String get helpCategoryTool => 'Herramientas';

  @override
  String get helpCategoryLayer => 'Capas';

  @override
  String get helpCategoryAnimation => 'Animación';

  @override
  String get helpCategoryDrawing => 'Dibujo';

  @override
  String get helpCategoryBrush => 'Pincel';

  @override
  String get helpCategoryPenInput => 'Entrada de lápiz';

  @override
  String get helpCategorySave => 'Guardado';

  @override
  String get helpCategoryProjectManagement => 'Gestión de proyectos';

  @override
  String get helpCategoryExport => 'Exportación';

  @override
  String get helpCategoryPremium => 'Premium';

  @override
  String get helpCategorySettings => 'Ajustes';

  @override
  String get helpCategoryCommunity => 'Comunidad';

  @override
  String get helpPenToolTitle => 'Herramienta de pluma';

  @override
  String get helpPenToolDesc =>
      'La herramienta básica para dibujar líneas en el lienzo. Mantén pulsado (o desliza hacia arriba) para cambiar entre las subherramientas de pincel, trama, sello y relleno con lazo. Cambia el tipo de pincel en el panel de pinceles, el tamaño y la opacidad con los controles deslizantes, y el color con el selector de color (un doble toque muestra un resumen rápido). Es compatible con la presión y la inclinación de tabletas/lápices, y ajustar la curva de presión en Ajustes > Entrada de lápiz permite personalizar cómo la presión afecta al tamaño y la opacidad.';

  @override
  String get helpEraserToolTitle => 'Herramienta goma de borrar';

  @override
  String get helpEraserToolDesc =>
      'La contraparte de la herramienta de pluma, usada para borrar lo que has dibujado. Al igual que un pincel, puedes ajustar su tamaño y opacidad, y los ajustes de pincel como el desvanecido y la atenuación de trazo también se aplican. En lugar de «añadir» a las partes transparentes de una capa, «elimina» el dibujo existente, por lo que la capa de abajo se vuelve visible a través de ella.';

  @override
  String get helpBucketToolTitle => 'Herramienta bote de pintura';

  @override
  String get helpBucketToolDesc =>
      'Rellena un área cerrada de una sola vez. Toca dentro de un área rodeada por líneas y toda el área se rellena con el color (o trama) seleccionado. Si hay huecos en las líneas, el relleno puede extenderse a áreas no deseadas, así que asegúrate de que las líneas estén bien cerradas antes de usarlo. Puedes alternar entre relleno plano y relleno de trama en los ajustes. Los ajustes detallados (tolerancia, expansión en px, pasar por debajo de las líneas, unir líneas abiertas y rellenar) se pueden configurar desde «Bote de pintura» en los ajustes.';

  @override
  String get helpLassoFillTitle => 'Relleno de lazo';

  @override
  String get helpLassoFillDesc =>
      'Traza con el dedo para formar un área poligonal y luego rellena el interior de una sola vez. A diferencia del bote de pintura, puedes definir el área tú mismo incluso donde las líneas no estén cerradas, lo que lo hace ideal para formas complejas o áreas con líneas interrumpidas. Con «Rellenar área cerrada» activado, todas las zonas cerradas por líneas dentro del lazo se rellenan de una vez, sean cuantas sean, como con el bote de pintura (el espacio entre el lazo y el dibujo queda como está). En este modo, «Cerrar el hueco entre líneas y relleno» ajusta a partir de qué intensidad un píxel cuenta como línea, y «Unir líneas abiertas y rellenar» cierra los huecos de las líneas abiertas antes de rellenar.';

  @override
  String get helpEyedropperToolTitle => 'Herramienta cuentagotas';

  @override
  String get helpEyedropperToolDesc =>
      'Toma el color en la posición tocada y lo establece como color de dibujo. Muestrea el aspecto compuesto de todas las capas tal como se muestra en la pantalla, por lo que capta con precisión el «color tal como se ve» incluso donde se superponen varias capas.';

  @override
  String get helpSelectToolTitle => 'Herramienta de selección';

  @override
  String get helpSelectToolDesc =>
      'Selecciona parte del lienzo para poder mover, rotar o escalar solo esa área. Mantén pulsado para elegir entre tres métodos de selección: «Selección rectangular», «Selección de lazo» (contorno libre), o «Selección automática» (varita mágica: agrupa automáticamente áreas de color similar). Mientras hay una selección activa, un contorno marca el área seleccionada en el lienzo, y la misma área permanece fija en todos los fotogramas y capas hasta que la deselecciones. En la selección de lazo, al activar «Ajustar a las líneas» se miran las zonas en que el dibujo de líneas divide el lienzo, igual que hace el bote de pintura, y se seleccionan solo las zonas que quedan mayormente dentro del lazo. El borde de la selección sigue exactamente el borde exterior del dibujo de líneas: las líneas que rodean esas zonas y las de su interior se seleccionan con ellas (una línea que sigue hacia fuera del contorno se corta donde lo deja). Los colores rellenos cuentan como zonas propias, igual que con el bote de pintura, así que una capa con rellenos y líneas también se selecciona según la forma del dibujo. Las interrupciones de una línea de hasta el ancho de «Tolerancia de huecos» se tratan como cerradas. Si no hay dibujo de líneas dentro del lazo, se selecciona el lazo tal como se trazó. Las líneas se toman de la referencia de selección («Solo capa de trabajo» / «Todas las capas visibles»).';

  @override
  String get helpFingerToolTitle => 'Herramienta de dedo (distorsión)';

  @override
  String get helpFingerToolDesc =>
      'Distorsiona los píxeles empujándolos en la dirección en la que arrastras el dedo, como si untaras pintura húmeda con un dedo. Se usa menos para correcciones precisas y más cuando quieres distorsionar orgánicamente líneas ya dibujadas para darles más expresión.';

  @override
  String get helpShapeToolTitle => 'Herramienta de forma';

  @override
  String get helpShapeToolDesc =>
      'Dibuja figuras precisas como líneas, rectángulos y círculos arrastrando. Al arrastrar del punto inicial al final se previsualiza la figura y se confirma al levantar el dedo. Útil cuando necesitas líneas rectas o círculos perfectos difíciles de dibujar a mano alzada.';

  @override
  String get helpTextToolTitle => 'Herramienta de texto';

  @override
  String get helpTextToolDesc =>
      'Coloca texto en el lienzo. Puedes elegir la fuente, el tamaño, el color y la dirección de escritura vertical/horizontal. La escritura vertical admite la rotación automática de caracteres alfanuméricos de medio ancho, el tate-chu-yoko (mantener los números en horizontal dentro de texto vertical) y el rubi (furigana). El texto colocado también se graba como píxeles al exportar. Con la herramienta de texto, toca un texto colocado para editarlo o arrástralo para moverlo. El texto nuevo empieza con el formato del último texto que confirmaste. Una pantalla donde puedes añadir, buscar y eliminar fuentes disponibles en la herramienta de texto. Las fuentes gratuitas adicionales más allá de las incluidas por defecto se descargan bajo demanda desde aquí, para mantener reducido el tamaño de instalación inicial.';

  @override
  String get helpQuickToolTitle => 'Herramienta rápida';

  @override
  String get helpQuickToolDesc =>
      'Registra combinaciones de pinceles y herramientas que uses a menudo, y alterna entre ellas con un solo toque de botón. Mantén pulsado o desliza hacia arriba el botón Herramienta rápida (flechas circulares) del lienzo para abrir un panel de gestión donde añadir, reordenar y eliminar entradas. Arrastra para cambiar su orden.';

  @override
  String get helpLayerTitle => 'Capas';

  @override
  String get helpLayerDesc =>
      'Un sistema que te permite dibujar en un mismo lienzo repartido en varias «capas» transparentes. Al dibujar el lineart, el coloreado y los fondos en capas separadas, puedes rehacer solo el color más tarde o cambiar el fondo sin borrar el lineart. Las capas apiladas más arriba aparecen delante en pantalla. Cada fila de capa tiene botones de un toque para eliminarla o combinarla con la capa de abajo, y un botón en la parte superior del panel de capas permite combinar todas las capas visibles a la vez.';

  @override
  String get helpClearDrawingTitle => 'Borrar un fotograma o una capa';

  @override
  String get helpClearDrawingDesc =>
      'Estas acciones borran el dibujo de una sola vez. «Borrar todo el dibujo de este fotograma» está junto a los botones de volteo en la barra superior en PC, y en el menú de edición en el teléfono. Borra el dibujo de las capas de dibujo propias de ese fotograma, incluidas las capas ocultas, mientras que las capas bloqueadas, las capas comunes, el texto y los materiales permanecen. «Borrar el dibujo» para una sola capa es un botón en la parte superior de la ventana de capas en PC, y está en el menú de la capa en el teléfono. Si hay una selección activa, solo se borra el interior de la selección; en una capa común, el dibujo se borra en todos los fotogramas donde aparece; en una capa de material, el material desaparece solo en ese fotograma y sigue mostrándose antes y después. Ambas acciones piden confirmación y se pueden deshacer.';

  @override
  String get helpBlendModeTitle => 'Modo de fusión';

  @override
  String get helpBlendModeDesc =>
      'Cambia cómo se combina una capa con las capas de debajo. Se usa a menudo al superponer tramas o efectos de color.\nNormal: superpone tal cual.\nMultiplicar: oscurece multiplicando con la capa inferior. La opción clásica para sombras.\nPantalla: aclara sumando luz. Bueno para efectos de brillo.\nSuperponer: oscurece las zonas oscuras y aclara las claras, aumentando el contraste.\nSuma (brillo): suma los colores directamente. Bueno para destellos de luz.\nResta: resta colores, dando un aspecto oscuro y apagado.\nOscurecer: conserva el color más oscuro entre ambas capas.\nAclarar: conserva el color más claro entre ambas capas.\nSubexponer color: oscurece y satura el color inferior.\nSobreexponer color: aclara y satura el color inferior.\nLuz fuerte: una versión más intensa del contraste de Superponer.\nLuz suave: una versión más suave del contraste de Superponer. Buena para sombreados suaves.\nDiferencia: muestra la diferencia entre los dos colores. Útil para comprobar desajustes de color.\nTono / Saturación / Color / Luminosidad: aplica solo esa propiedad (tono, saturación, color o brillo) de esta capa sobre la de abajo.\nSubexposición lineal: suma ambos colores y resta el valor base para oscurecer con fuerza.\nSobreexposición lineal: suma linealmente ambos colores para aclarar. Es un modo distinto de Suma (brillo): con la capa semitransparente, Suma (brillo) resulta más claro.\nLuz intensa: alterna entre subexposición y sobreexposición según el color superior para crear un contraste muy fuerte.\nLuz lineal: aumenta o reduce linealmente el brillo según el color superior.\nLuz puntual: sustituye hacia el lado más oscuro o más claro según el color superior.\nMezcla definida: aplica un umbral al resultado de Luz intensa para separar los colores con dureza.\nExclusión: efecto de inversión y diferencia más suave que Diferencia.\nDividir: divide el color inferior por el superior, útil para aclarar y destacar diferencias de color.\nEn la lista de modos de fusión, cada modo muestra un ejemplo de rojo, amarillo, azul, blanco y negro superpuestos sobre colores de oscuro a claro (la parte inferior del ejemplo los muestra semitransparentes).';

  @override
  String get helpClippingTitle => 'Recorte';

  @override
  String get helpClippingDesc =>
      'Restringe la visualización a los píxeles opacos de la capa de dibujo sin recorte más cercana por debajo, dentro de la misma carpeta. Por ejemplo, coloca una capa de sombra sobre una capa de color base y activa el recorte: la sombra quedará dentro del color base. Si recortas una capa de coloreado situada sobre las líneas, el color caerá solo sobre las propias líneas, así que coloca el color base debajo para evitar desbordes. Las capas recortadas consecutivas siguen todas a la capa inferior.';

  @override
  String get helpCommonLayerTitle => 'Capa común';

  @override
  String get helpCommonLayerDesc =>
      'Las capas normales son independientes por fotograma, pero una capa común comparte el mismo contenido en varios fotogramas y escenas. Los elementos que no se mueven entre fotogramas, como los fondos, se pueden dibujar una sola vez en lugar de volver a dibujarlos en cada fotograma. Se muestra como una pista dedicada en la línea de tiempo. Convierte una capa normal en una capa común (que sigue mostrando el mismo contenido en varios fotogramas). También puedes fusionar las capas visibles en una sola antes de convertirla. Te ahorra volver a dibujar algo como un fondo que se mantiene igual en cada fotograma.';

  @override
  String get helpAutoFillTitle => 'Relleno automático';

  @override
  String get helpAutoFillDesc =>
      'Rellena automáticamente las zonas que rodeas con líneas, según un «ajuste de relleno automático» ya creado (una combinación de colores y tramas por parte). Reduce enormemente el esfuerzo de coloreado en la animación dibujada a mano, donde se dibuja una y otra vez el mismo personaje.\nAñade una «Capa de líneas para relleno automático» por cada parte (piel, pelo, sombra, etc.) y asígnale su parte con «Asignar parte» en el menú de tres puntos de la capa. En esa capa solo tienes que rodear cada zona que quieras rellenar con líneas cerradas, sin huecos; no hace falta colorear nada. Las zonas cuyo contorno tiene un hueco no se rellenan, salvo que actives «Unir líneas abiertas y rellenar» en la parte. Al ejecutar el relleno automático, las zonas cerradas se rellenan con el color de la parte. El relleno va en la «Capa de relleno automático» que se crea justo debajo de la capa de líneas.\nAl elegir «Ejecutar relleno automático» en el menú de tres puntos de la pantalla de línea de tiempo, puedes elegir el intervalo de fotogramas: «Solo el fotograma actual», «Por escena», «Todos los fotogramas» o «Intervalo de fotogramas». Con «Intervalo de fotogramas», indica el primer y el último fotograma de la escena actual escribiendo los números. Son los números que muestra la línea de tiempo, y se recuerda el último intervalo elegido en cada proyecto. El relleno automático se ejecuta entonces en todas las capas de líneas para relleno automático de ese intervalo, tengan o no la marca de actualización. Si cambias el color de una parte en los ajustes de relleno automático y vuelves a ejecutarlo, todos los rellenos y las líneas de ese intervalo pasan a los colores de los nuevos ajustes. Para ejecutarlo en una sola capa, elige «Ejecutar relleno automático» en el menú de tres puntos de esa capa en el panel de capas. Cuando vuelves a dibujar las líneas o cambias el color de una parte, aparece una marca de actualización en la línea de tiempo y en el panel de capas para indicarte que hay que volver a ejecutar el relleno automático.\nCada parte de un ajuste de relleno automático tiene un ajuste sobre cómo tratar el color de la línea: un color especificado, igual al color de relleno, o calco de color. Cada vez que se ejecuta el relleno automático, las líneas se vuelven a colorear con el color de este ajuste. Elegir calco de color desplaza el HSL del color de línea para que coincida con el de relleno, de modo que la línea no destaque y se integre de forma natural.\nA medida que se acumulan ajustes, la lista mostrada al asignar partes se alarga y cuesta más recorrerla. Desde los ajustes del proyecto (o el diálogo de asignación de partes en el panel de capas) puedes limitarla a solo los ajustes usados en este proyecto, manteniendo la lista ordenada y fácil de elegir.\nAl subir «Cerrar el hueco entre líneas y relleno», el relleno llega más bajo el borde suave de las líneas y se reduce el hueco entre el dibujo lineal y el relleno que se ve con un contorno o un color de línea igual al relleno.\nCon «Unir líneas abiertas y rellenar» activado en una parte, el hueco que queda cuando el inicio y el final de un trazo no se tocan, o cuando una línea se detiene justo antes de otra, se cierra antes de rellenar: el extremo de la línea se prolonga con su mismo ángulo y curvatura hasta chocar con una línea o con el otro extremo prolongado. Un círculo interrumpido se cierra como un círculo, y dos líneas rectas se cierran en una esquina. Si los extremos prolongados no chocan con nada, el hueco se cierra con una línea recta. Las uniones tienen el mismo grosor que las líneas que dibujaste. Las líneas alejadas entre sí no se unen. Las uniones solo sirven para decidir la zona que se rellena; las líneas no cambian.\nTambién puedes repartir el trabajo entre quien dibuja las líneas y quien elige los colores. Quien dibuja rodea las zonas en la «Capa de líneas para relleno automático» de cada parte y comparte el proyecto con «Incluir ajustes de relleno automático» marcado. Quien elige los colores define los colores de las partes en los ajustes de relleno automático del proyecto recibido, ejecuta el relleno automático y lo devuelve compartiéndolo de la misma forma. Si este dispositivo ya tiene el mismo ajuste con un contenido distinto, puedes elegir «Sobrescribir y actualizar» o «Añadir como ajuste aparte». Con «Sobrescribir y actualizar», las partes asignadas se mantienen y el siguiente relleno automático usa los colores recibidos. Si el contenido es el mismo, se usa tal cual sin preguntar, así que nunca tendrás que volver a asignar las partes, por muchas veces que el proyecto vaya y vuelva. Al importar solo ajustes de relleno automático desde un archivo .niafill, también puedes elegir de la misma forma.\nCon «Colorear todas las partes a la vez» no hace falta una capa de contorno cerrado por parte: basta el dibujo de líneas habitual. Elígelo al ejecutar el relleno automático, traza una marca corta dentro de cada parte (pelo, piel, ropa…) y todo el dibujo forma los límites. Las zonas separadas por mechones o pliegues siguen siendo la misma parte, y los pequeños huecos de las líneas se puentean al decidir. Donde no haya línea de límite, un «límite invisible» puede separar las partes (nunca aparece en la imagen final). La asignación se traslada a los fotogramas siguientes, los inciertos se avisan para revisarlos, y añadir marcas en uno de ellos y volver a ejecutar extiende la corrección a los vecinos.\nEn los ajustes de relleno automático también puedes cargar un dibujo de referencia con fondo transparente y tocar dónde está cada parte para definir su nombre y color. La zona tocada se pinta con el color de esa parte y el nombre aparece junto a la imagen, unido por una línea.\nEn «Colorear todas las partes a la vez», los límites vienen de todas las capas de arte lineal de relleno automático combinadas, incluidas las ocultas, en los fotogramas que las tienen, y de las capas normales visibles en los que no. Marca los lugares que no se deben rellenar trazándolos como «Fondo». Los fotogramas de una escena sin fotograma ancla con marcas se omiten sin rellenar, así que coloca marcas y ejecútalo una vez también en esa escena.';

  @override
  String get helpOnionSkinTitle => 'Papel cebolla';

  @override
  String get helpOnionSkinDesc =>
      'Superpone en semitransparencia los fotogramas anterior y posterior al que estás editando, para dibujar comprobando cómo se conecta el movimiento. Ajusta cuántos fotogramas se muestran (antes y después) en los ajustes de rendimiento, y su color y opacidad en el panel de papel cebolla.';

  @override
  String get helpRulerTitle => 'Regla';

  @override
  String get helpRulerDesc =>
      'Una guía para dibujar líneas precisas difíciles de lograr a mano alzada, incluidas reglas rectas, circulares, elípticas y de perspectiva (que usan puntos de fuga para el dibujo en perspectiva). La punta del lápiz se ajusta automáticamente a la regla colocada, facilitando incluso composiciones con profundidad difícil de dibujar sin regla. Las reglas se pueden mover, rotar y redimensionar usando sus controladores. La regla de perspectiva de ojo de pez es una perspectiva curvilínea de cinco puntos: las líneas horizontales y verticales se curvan en arcos dentro del círculo de la lente y las líneas de profundidad se juntan en el centro. Cada trazo sigue la línea que coincide con la dirección en la que empiezas a dibujar; arrastra los controladores para mover el centro, cambiar el radio (el punto a la derecha del círculo) e inclinarla (el punto de arriba). Las reglas espejo, espejo radial y de simetría rotacional duplican tus trazos; la regla curva los guía. La regla recta dibuja líneas paralelas con su ángulo incluso lejos de la guía, y la regla elíptica dibuja elipses de distintos tamaños alrededor del mismo centro. La regla radial (de líneas de concentración) dibuja líneas que convergen en un centro.';

  @override
  String get helpFadeTitle => 'Desvanecido';

  @override
  String get helpFadeDesc =>
      'Una función del pincel que vuelve transparente el color hacia el inicio y el final del trazo. En la distancia que fijes desde el inicio, la opacidad sube suavemente del valor inicial al 100 %, y en la distancia que fijes antes del final baja suavemente del 100 % al valor final; entre ambos, el trazo se dibuja con la opacidad del pincel. Puedes desvanecer solo el inicio, solo el final o ambos de forma asimétrica. El grosor del trazo no cambia (para afinarlo se usa el Afinado). El lápiz de contorno no tiene desvanecido.';

  @override
  String get helpTaperTitle => 'Afinado';

  @override
  String get helpTaperDesc =>
      'Una función del pincel que afina el trazo hacia el inicio y el final. En la distancia que fijes desde el inicio, el grosor crece suavemente del valor de entrada al 100 %, y en la distancia que fijes antes del final se reduce suavemente del 100 % al valor de salida; entre ambos, el trazo se dibuja con el grosor del pincel. El color y la opacidad no cambian. Incluso con un ratón, sin presión del lápiz, puedes dibujar líneas con entradas y salidas finas. En los pinceles cuyo grosor sigue la presión, afina aún más ese grosor; en el lápiz de contorno, afina toda la forma, contorno incluido.';

  @override
  String get helpStrokeDecayTitle => 'Atenuación de trazo';

  @override
  String get helpStrokeDecayDesc =>
      'Similar al desvanecido, pero más cercano al efecto de «la tinta se agota»: el color se desvanece o se vuelve irregular cuanto más sigues dibujando. Reproduce la textura de un pincel o rotulador quedándose sin tinta a medida que lo usas.';

  @override
  String get helpColorMixingTitle => 'Mezcla de colores';

  @override
  String get helpColorMixingDesc =>
      'Al pintar con un pincel, mezcla el color que ya hay bajo el pincel en la misma capa con el color que vas a aplicar. No se mezcla con los colores de las capas inferiores. En el modo de mezcla de los ajustes del pincel, elige Digital para pintar sin mezclar, mezcla tipo óleo para mezclar como pintura y arrastrar el color recogido, o mezcla tipo acuarela para aplicar aguadas del color elegido. Con la mezcla tipo acuarela, la cantidad de agua cambia la transparencia, cuánto se funde con los colores de debajo y cuánto se extiende.';

  @override
  String get helpPressureCurveTitle => 'Curva de presión';

  @override
  String get helpPressureCurveDesc =>
      'Una función en los ajustes de entrada de lápiz que permite ajustar libremente, mediante un gráfico, la relación entre la presión real del lápiz y cómo afecta al tamaño y la opacidad del pincel. Ya sea que quieras líneas gruesas incluso con poca presión, o lo contrario —necesitando presión firme para obtener líneas gruesas—, puedes personalizar finamente la sensación para adaptarla a tus hábitos. Puedes probar a dibujar en el momento para comprobar el efecto tras cambiar los ajustes.';

  @override
  String get helpTimelineTitle => 'Línea de tiempo';

  @override
  String get helpTimelineDesc =>
      'La pantalla para gestionar el eje temporal de tu animación. Organizar fotogramas (imágenes fijas individuales) y reproducirlos como un flipbook crea la animación. Las pistas de material de texto, imagen, vídeo y audio, las pistas de capas comunes y los fotogramas clave de cámara se gestionan todos en la misma línea de tiempo. Qué se muestra delante entre los textos, imágenes, vídeos y el dibujo del fotograma se ajusta en «Orden de apilado», para toda la escena o para un rango de fotogramas. También puedes mantener pulsado un elemento para seleccionar varios y moverlos a la vez.';

  @override
  String get helpPlaybackTitle => 'Reproducir la animación';

  @override
  String get helpPlaybackDesc =>
      'Reproduce la animación en la línea de tiempo para comprobar el movimiento. Abre la línea de tiempo con su botón de arriba a la derecha del lienzo y toca el botón Reproducir de la vista previa para empezar la reproducción; vuelve a tocarlo para pausarla. La vista previa de la pantalla de detalles del proyecto también tiene un botón Reproducir.\nPara guardarla o compartirla como vídeo o GIF, usa «Exportar».';

  @override
  String get helpSceneTitle => 'Escena';

  @override
  String get helpSceneDesc =>
      'Divide el interior de un proyecto (un vídeo) en escenas (cortes) para gestionarlas por separado. Mientras que las carpetas organizan a nivel de proyecto, las escenas representan cambios de escena dentro de un mismo vídeo. En la pestaña de escenas de la línea de tiempo puedes añadir, duplicar, eliminar, renombrar y reordenar escenas. Al cambiar al modo de selección múltiple puedes mover, duplicar o eliminar varias escenas a la vez.';

  @override
  String get helpCameraKeyframeTitle => 'Fotograma clave de cámara';

  @override
  String get helpCameraKeyframeDesc =>
      'Registra la posición, el nivel de zoom y la rotación de la cámara en un punto específico de la línea de tiempo. Como los valores se interpolan automáticamente de forma suave entre fotogramas clave, puedes añadir fácilmente movimientos de cámara como paneos o zoom in/out.';

  @override
  String get helpEffectFilterTitle => 'Filtro de efecto';

  @override
  String get helpEffectFilterDesc =>
      'Un efecto visual (desenfoque, corrección de color, fundido de entrada/salida, pixelado, etc.) que puedes aplicar a una escena o fotograma. Úsalo cuando quieras ajustar el aspecto general de la pantalla como un toque de dirección, sin cambiar el dibujo hecho a mano en sí. De los filtros de dibujo, Curva de tonos (un ajuste predefinido y su fuerza), Niveles, Enfoque, Máscara de enfoque, Viñeta (color, alcance y densidad), Borde de acuarela y Pantalla de monitor también son filtros de efecto, para aplicar el mismo efecto a muchos fotogramas a la vez. Con el «Parpadeo» de Pantalla de monitor, una franja brillante baja lentamente por la pantalla y el brillo vacila un poco (el mismo fotograma siempre se ve igual). El filtro de pixel art también permite elegir un modo de color (sin límite, especificar colores, especificar el número de colores o elegir desde una paleta). Cuando los colores están limitados, las zonas a las que ningún color permitido se acerca se forman con dos o tres colores permitidos en un patrón regular (tramado) que no se mueve de un fotograma a otro; los bordes se mantienen nítidos. El tramado se puede desactivar para rellenar cada punto con el color más cercano. Se pueden apilar varios filtros de efecto, y se aplican en el orden en que aparecen en la línea de tiempo. Arrastrar para reordenar la lista de filtros también cambia el orden en que se aplican realmente en pantalla. Un filtro de efecto que aplica un ruido tipo grano de película, cambiándolo fotograma a fotograma. La intensidad, la cantidad (densidad del ruido) y el tamaño del grano se pueden ajustar con controles deslizantes. Volver al mismo fotograma reproduce el mismo grano (sin parpadeo al desplazarte), mientras que al reproducir el grano parece moverse. Un filtro de efecto que muestra lluvia cayendo por la pantalla. La intensidad (número de gotas), la velocidad, el tamaño de gota y el ángulo del viento se pueden ajustar con controles deslizantes. Cada gota sigue cayendo a velocidad constante conforme avanza el fotograma, dando un movimiento de lluvia natural. El ruido animado tiene varios tipos (grano de película, estática de TV, ruido de color, película antigua y fallo digital). También hay niebla que avanza cambiando de forma, nieve, pétalos o confeti que caen con profundidad, destellos que suben y parpadean, y ondas de calor que hacen temblar la imagen. Su movimiento depende del número de fotograma, así que el mismo fotograma siempre se ve igual. Con Dispersión personalizada eliges una imagen y ajustas densidad, velocidad, dirección, aleatoriedad, parpadeo, balanceo, tamaño, giro, área, vida, gravedad, viento y color. Los ajustes se guardan con nombre y se comparten con tarjetas. Desactiva el movimiento para que se queden en su sitio, solo con balanceo y parpadeo. Al aplicar y guardar con nombre, se añade a la lista de filtros de efecto. Cada ajuste se puede activar o desactivar y conserva su valor al desactivarlo. Los elementos guardados se pueden duplicar, editar, renombrar o eliminar desde su menú en la lista. La Saturación, el Brillo, el Contraste y la Luminancia del Ajuste de color van de -100 a 100; la Luminancia ajusta la claridad de la imagen en blanco y negro (su luminancia), manteniendo el negro y conservando el tono, y los colores vivos se acercan al blanco al subir su luminancia. Fundido de entrada, fundido de salida, ajuste de color, umbral, textura, acumulación de tinta y ruido VHS también se pueden elegir como filtros de efecto. No hay un elemento independiente de sepia ni monocromo en la lista para añadir filtros de efecto.';

  @override
  String get helpEndCardTitle => 'Marca final';

  @override
  String get helpEndCardDesc =>
      'La marca final de NIARIM dura cinco segundos y se añade a MP4, WebM y AVI, también en los vídeos del proceso. Los GIF llevan en su lugar el icono y el nombre de NIARIM en pequeño en una esquina. Mientras la ventaja de la marca final esté activa, puedes mostrarlos u ocultarlos por proyecto. El ajuste se conserva al caducar.';

  @override
  String get helpAutoSaveTitle => 'Guardado automático';

  @override
  String get helpAutoSaveDesc =>
      'NIARIM conserva hasta 3 guardados automáticos mientras editas. Si el archivo del proyecto está dañado, NIARIM lo recupera automáticamente desde el guardado automático más reciente que se pueda leer. En la lista, alterna entre los guardados automáticos y los manuales (ranuras o árbol de guardados) para elegir qué versión cargar.';

  @override
  String get saveDataManualTab => 'Guardados manuales';

  @override
  String get saveDataAutosavesEmpty =>
      'Este proyecto aún no tiene guardados automáticos.';

  @override
  String projectAutosaveRecovered(String time) {
    return 'El archivo del proyecto estaba dañado o no se encontró, así que se restauró desde el guardado automático más reciente ($time). También puedes elegir otros datos guardados para cargarlos.';
  }

  @override
  String get projectAutosaveRecoveredTitle =>
      'No se pudo abrir el archivo del proyecto';

  @override
  String get projectAutosaveRecoveredContinue => 'Continuar con esta versión';

  @override
  String get autosaveRecoveryChooseData => 'Elegir datos para cargar';

  @override
  String get helpSaveSlotTitle => 'Ranura de guardado';

  @override
  String get helpSaveSlotDesc =>
      'Un método de guardado en un número fijo de ranuras, donde eliges qué ranura usar cada vez. El número de ranuras lo determinan los ajustes (5 para calidad baja, 10 para calidad media). Como eliges qué ranura sobrescribir cada vez, es una forma sencilla de gestionar la conservación del estado de un momento concreto.';

  @override
  String get helpSaveTreeTitle => 'Árbol de guardado';

  @override
  String get helpSaveTreeDesc =>
      'Un método de guardado en el que se crea un nuevo punto de guardado cada vez que guardas, y puedes ramificar desde un punto de guardado pasado para crear un historial diferente. No hay límite en el número de guardados, lo que lo hace muy adecuado para casos como «quiero volver a esa versión y probar un desarrollo diferente». En la pantalla, los puntos de guardado se muestran como un diagrama de árbol que crece de abajo hacia arriba.';

  @override
  String get helpFolderTitle => 'Carpeta';

  @override
  String get helpFolderDesc =>
      'Función para agrupar y organizar tus proyectos (obras). Admite varios niveles, así que puedes gestionar juntos varios episodios o una serie (por ejemplo, ordenar «Episodio 1», «Episodio 2», etc. dentro de una carpeta con el nombre de la obra). Para dividir un solo vídeo en escenas, usa la función Escena en las pestañas de escena de la pantalla de línea de tiempo, no las carpetas.';

  @override
  String get helpTrashTitle => 'Papelera';

  @override
  String get helpTrashDesc =>
      'El lugar donde se mueven temporalmente los proyectos eliminados. Puedes restaurarlos desde aquí hasta que se eliminen permanentemente. Puedes establecer el número de días hasta la eliminación automática (desactivada/30/60/90 días) en los ajustes.';

  @override
  String get helpShareTitle => 'Compartir (.niashare)';

  @override
  String get helpShareDesc =>
      'Un formato de archivo dedicado para entregar un proyecto a otra persona (o a otro dispositivo tuyo). Cuando el destinatario abre este archivo, se duplica y se añade a su propia lista de proyectos. El archivo .niashare original en sí no se modifica. Si el proyecto usa ajustes de relleno automático, marca «Incluir ajustes de relleno automático» al crear el archivo para entregarlos también.';

  @override
  String get helpTransferTitle => 'Transferencia (.niatra)';

  @override
  String get helpTransferDesc =>
      'Una función para transferir todo el entorno de la aplicación —ajustes, materiales, pinceles, ajustes de relleno automático, tema, paletas (selector de color y pixel art) y más— a otro dispositivo de una sola vez. Puedes elegir elementos individuales para transferir con casillas de verificación, e incluir opcionalmente proyectos en curso (los proyectos seleccionados se transfieren completos, con sus materiales y fuentes). Si solo quieres entregar un proyecto individual, también puedes usar «Compartir (.niashare)».';

  @override
  String get helpVideoExportTitle =>
      'Exportación de vídeo (MP4, WebM, GIF, AVI)';

  @override
  String get helpVideoExportDesc =>
      'Exporta en MP4, WebM, GIF o AVI. El plan gratuito permite ampliar un proyecto hasta 90 segundos. Para exportar por completo un proyecto de más de 90 segundos necesitas Premium o la ventaja de duración ampliada. También puedes exportar solo los primeros 90 segundos. Cambiar los FPS de exportación conserva el tiempo de reproducción. Antes de exportar puedes comprobar la duración y si se añade la marca final. Los sonidos de la línea de tiempo y el sonido de los vídeos de material se incluyen en MP4, WebM y AVI (GIF no tiene sonido).';

  @override
  String get helpTransparentWebmTitle => 'WebM transparente';

  @override
  String get helpCommunityTitle => 'Plaza de Obras';

  @override
  String get helpCommunityDesc =>
      'Publica tus animaciones e ilustraciones en la comunidad como vídeos de YouTube y explora las obras de otros usuarios. Cambia entre las pestañas «Novedades», «Ranking», «Siguiendo», «Buscar» y «Marcadores». En la pestaña «Buscar», busca por título de la obra o nombre del creador, o cambia al modo de búsqueda por etiquetas para filtrar obras por etiqueta. Cualquier usuario (no solo el creador) puede añadir o quitar etiquetas, aunque las etiquetas que bloquea quien publica solo puede quitarlas esa misma persona. En la pantalla de detalles de una obra, toca una etiqueta y elige «Buscar esta etiqueta» para encontrar obras con la misma etiqueta.\nAl tocar una tarjeta de obra se abre una ventana de vista previa flotante que se puede arrastrar y redimensionar, para seguir explorando otras pantallas mientras se reproduce. El botón «Detalles» abre la pantalla de detalles de la obra (creador, fecha de publicación, edición de etiquetas, marcador, recomendación y más). Toca el botón «Seguir» junto al nombre de un creador para añadirlo a tus seguidos: la pestaña «Siguiendo» reúne solo las publicaciones de los creadores que sigues, de la más reciente a la más antigua. Solo tú puedes ver las listas de usuarios a los que sigues, de tus seguidores y de obras que has marcado. Los demás usuarios solo ven las cifras de seguidos y seguidores. Seguir, marcar o recomendar no envía al otro usuario una notificación individual sobre esa acción. Puedes recomendar la obra de cualquier otra persona (excepto la tuya propia) con el botón «Recomendar»; cuando un creador al que sigues recomienda la obra de otra persona, esa obra también aparece en tu pestaña «Siguiendo», ordenada según lo que sea más reciente —su fecha de publicación original o su fecha de recomendación— (la tarjeta muestra «Recomendado por…»). Las obras marcadas aparecen juntas en la pestaña «Marcadores» de la Plaza de Obras, y también en la pestaña «Marcadores» de tu propia página de creador. Puedes denunciar obras y cuentas. Ocultar a un creador solo cambia lo que ves. El bloqueo oculta a ambas cuentas las publicaciones de la otra al iniciar sesión. Si elige «Vertical» en el selector bajo las pestañas y toca una obra, se reproduce en «modo vertical»: desplácese hacia arriba para ver la obra anterior y hacia abajo para ver la siguiente.\nHay un límite diario de publicaciones: 1 al día para miembros gratuitos y 3 al día para miembros Premium. El botón «Filtros de visualización», encima de la lista, te permite ocultar las obras con la indicación «Contiene imágenes o vídeo de IA generativa». Con el botón «Opciones de ocultación» de la parte superior derecha (el icono de un ojo tachado) puedes añadir palabras ocultas del título (solo se comparan con el título de la obra) y etiquetas ocultas (solo se comparan con las etiquetas de la Plaza de Obras) de una en una con «Añadir nuevo». Edita con el lápiz o elimina con la papelera; no hacen falta comas ni #. Estos filtros se aplican a «Novedades», «Ranking», «Siguiendo» (incluidas las recomendaciones), el modo vertical, las páginas de los creadores, los detalles de las obras y los marcadores. «Contiene imágenes o vídeo de IA generativa» lo declara quien publica en el momento de publicar, y después solo esa persona puede cambiarlo (desde «Mis publicaciones» o la pantalla de detalles de la obra). Las obras cuyo vídeo eliminas o haces privado en YouTube también dejan de aparecer en la Plaza de Obras (normalmente en un día). Si un vídeo privado vuelve a ser público o no listado en YouTube, su obra vuelve a aparecer. Las obras cuyo vídeo has eliminado se eliminan de la Plaza de Obras en unos días y no se pueden recuperar. Quien publica puede registrar palabras bloqueadas en etiquetas para cada una de sus obras; entonces nadie podrá añadir etiquetas que las contengan (se registran y eliminan desde la pantalla de ajustes de la obra).';

  @override
  String get helpRankingPeriodTitle => 'Periodos de clasificación';

  @override
  String get helpRankingPeriodDesc =>
      'Las clasificaciones se basan en el número de marcadores o recomendaciones nuevos añadidos en cada periodo. La diaria va de 00:00 a 24:00 (hora de Japón), la semanal del lunes 00:00 al domingo 24:00, la mensual del día 1 a las 00:00 al último día del mes a las 24:00, y la anual del 1 de enero a las 00:00 al 31 de diciembre a las 24:00. Las clasificaciones cambian en tiempo real con cada marcador o recomendación nuevos y se fijan al final de cada periodo. Las misiones se juzgan con estas clasificaciones finales. El total suma todo lo recibido. Tanto los marcadores como las recomendaciones se pueden ver por día, semana, mes, año o en total.';

  @override
  String get helpGrievanceOfficerTitle =>
      'Responsable de reclamaciones (Grievance Officer)';

  @override
  String get helpGrievanceOfficerDesc =>
      'Para reclamaciones sobre obras, comentarios u otros contenidos de la Plaza de obras, usa la función de denuncia de la aplicación o escribe a la responsable de reclamaciones, Mizuki Nakura, a support@miranima-studio.com. Indica el título o la URL de la obra y el motivo de tu reclamación. Confirmaremos la recepción en un plazo de 24 horas y te comunicaremos el resultado en un plazo de 7 días.';

  @override
  String get helpWatermarkEntryTitle => 'Marca de agua';

  @override
  String get helpWatermarkEntryDesc =>
      'Añade una firma o un logo de texto o imagen. Necesitas la ventaja de marca de agua para añadirlo o editarlo. Las marcas ya colocadas se pueden seguir exportando después de que caduque.';

  @override
  String get helpPremiumEntryTitle => 'Premium';

  @override
  String get helpPremiumEntryDesc =>
      'Premium cuesta 550 ¥/mes o 5.500 ¥/año (impuestos incluidos) en Android (Google Play). Actualmente no se ofrece la compra de Premium en la versión de Windows. El Premium comprado en Android también funciona en la versión de Windows con la misma cuenta de Google. Mientras el beneficio de duración extendida esté activo, puedes crear y exportar hasta dos horas. Al vencer, tu proyecto permanece y puedes exportar sus primeros 90 segundos con las correcciones aplicadas. La marca final depende del beneficio activo al iniciar la exportación. En la versión gratuita, MP4, WebM y AVI llevan una marca final de 5 segundos, y los GIF un pequeño icono de NIARIM y el nombre de la app en la esquina.';

  @override
  String get helpPremiumExpiryTitle => 'Cuando vencen las ventajas';

  @override
  String get helpPremiumExpiryDesc =>
      'Para exportar por completo un proyecto de más de 90 segundos necesitas Premium o la ventaja de duración ampliada. Puedes exportar los primeros 90 segundos. Al añadir o duplicar fotogramas se aplica el límite de 90 segundos. Mientras se conserve el historial, puedes usar Deshacer y Rehacer para restaurar fotogramas eliminados. Al vencer la ventaja de la marca final, las nuevas exportaciones MP4, WebM y AVI incluyen cinco segundos con el logotipo de NIARIM. Los GIF y los archivos ya exportados se conservan. La exportación conserva las condiciones del inicio hasta terminar. Se mantienen las marcas de agua colocadas, las correcciones aplicadas y los resultados de las automatizaciones. Para volver a ejecutar una automatización guardada necesitas una ventaja activa.';

  @override
  String get helpOpalRewardsTitle => 'Ópalos y premios';

  @override
  String get helpOpalRewardsDesc =>
      'Consigue ópalos completando misiones y viendo anuncios, y canjéalos por ventajas. Abre «Ópalos y premios». Para ver tu saldo y ganar ópalos, inicia sesión con tu cuenta de Google. Los miembros Premium también pueden acumular ópalos.\nEn la pestaña «Misiones», recoge las misiones completadas con «Reclamar» o «Reclamar todo». Los «Bonos de acceso acumulado» dan ópalos cada día y bonos según el total de días con sesión iniciada. Las «Misiones semanales y mensuales» se completan según los días en que inicias sesión en una semana o un mes, y las «Misiones de tiempo en la Plaza de Obras» cuentan el tiempo con la Plaza de Obras abierta, en hora de Japón (no hace falta reproducir ni tocar nada). También hay misiones de publicación de obras, marcadores, recomendaciones, seguidores y el ranking de marcadores.\nEn la pestaña «Ver anuncios por ópalos», mira anuncios con recompensa para ganar ópalos. El número de anuncios que se pueden reproducir depende de su disponibilidad, entre otras cosas. En la pestaña «Canjear ventajas», elige ventajas y una duración para ver el total de ópalos necesarios, y canjéalos con «Canjear ópalos». También puedes elegir el «Paquete completo (igual que Premium)». Antes de canjear, «Revisar solapes y vigencia» te permite comprobar las ventajas que se solapan y las fechas de vencimiento. «Historial de ópalos», en la zona del saldo, muestra los ópalos recibidos y gastados.\nEn la zona del saldo de las pestañas «Ver anuncios por ópalos» y «Canjear ventajas», «Actualizar saldo» vuelve a cargar el saldo. Con «Introducir un código de cupón» puedes introducir un código de cupón y recibir ópalos (no importan las mayúsculas, los espacios ni los guiones). En el «Buzón de regalos» puedes recibir los regalos del equipo de NIARIM.\nLa «Misión de enlace móvil × Windows» da ópalos una sola vez al iniciar sesión con la misma cuenta en la app móvil y en la app de Windows. La app de Windows no tiene pestaña de anuncios recompensados, pero las misiones y el canje de ventajas funcionan igual.';

  @override
  String get helpPerformanceSettingsTitle => 'Ajustes de rendimiento';

  @override
  String get helpPerformanceSettingsDesc =>
      'Elige entre los preajustes de calidad baja, media o alta según la capacidad de tu dispositivo, o configura cada elemento individualmente (personalizado). Además del método de guardado, el rendimiento, el papel cebolla y la detección de inclinación, aquí también se agrupan los ajustes que afectan al tamaño de la aplicación y a su fluidez, como la longitud del historial de deshacer y la eliminación automática de la papelera.';

  @override
  String get helpMaterialClipTitle =>
      'Clips de material (texto / imagen / vídeo / audio)';

  @override
  String get helpMaterialClipDesc =>
      'Clips colocados en las pistas de texto, imagen, vídeo y audio de la línea de tiempo. Mantén pulsado y arrastra el cuerpo del clip a los lados para mover su posición de inicio o arriba y abajo para pasarlo a otra fila, o arrastra las asas de los extremos para cambiar cuánto se usa. Cada material que añades se coloca en una fila nueva al final. Arrastra el asa a la izquierda del nombre de una fila para intercambiar filas, y usa el lápiz a la derecha del nombre para renombrarla. Al tocar un clip de texto, imagen o vídeo se abre su panel de edición bajo la vista previa: el texto, la fuente, el color y el contorno; la posición, la escala, la rotación en los ejes X/Y/Z y la opacidad (también se puede arrastrar en la vista previa, y al añadir fotogramas clave se mueve); su máscara (rectángulo o elipse, difuminada, invertida); y la fila en la que está. Ahí también se puede duplicar o eliminar. El volumen y los fundidos de un clip de audio se ajustan en su hoja de detalles.';

  @override
  String get helpGestureSettingsTitle => 'Ajustes de gestos';

  @override
  String get helpGestureSettingsDesc =>
      'Permite asignar acciones —deshacer/rehacer, cambiar de fotograma, cuentagotas y más— a un toque con dos dedos, un toque con tres dedos, un deslizamiento con dos dedos o una pulsación larga. Los botones del lápiz (en lápices compatibles) también se pueden asignar por separado. Útil cuando quieres acceder al instante a las acciones que más usas sin abrir ningún menú. También puedes asignar acciones a un toque con cuatro o más dedos. Cuando la pulsación larga está en el cuentagotas, mantener pulsado sin mover el dedo al dibujar recoge el color de ese punto.';

  @override
  String get helpBucketDetailSettingsTitle =>
      'Ajustes detallados del bote de pintura';

  @override
  String get helpBucketDetailSettingsDesc =>
      'Desde la sección «Bote de pintura» de los ajustes puedes ajustar la tolerancia (cuánta diferencia de color respecto al píxel pulsado sigue contando como la misma zona), la expansión en px (cuánto se extiende el área rellenada más allá del borde para cubrir huecos en la línea) y rellenar bajo la línea (compone el relleno expandido detrás de los píxeles existentes en lugar de pintar sobre la línea, manteniendo su aspecto intacto). Con «Unir líneas abiertas y rellenar» activado, el hueco que queda cuando el inicio y el final de un trazo no se tocan, o cuando una línea se detiene justo antes de otra, se cierra antes de rellenar prolongando el extremo de la línea con su mismo ángulo y curvatura. Ajustarlos ayuda cuando la línea tiene pequeños huecos o el relleno queda incompleto.';

  @override
  String get helpStampToolTitle => 'Herramienta de sello';

  @override
  String get helpStampToolDesc =>
      'Coloca una imagen registrada en el lienzo como si fuera un pincel para reutilizar líneas de velocidad, patrones de fondo y pequeños objetos sin volver a dibujarlos. En modo píxel, los sellos usan el mismo procesamiento que el filtro Pixel art, conservando bordes de transparencia duros al pixelar y reducir colores. Mosaico es un efecto independiente y no se usa en el modo píxel del sello. El panel del sello también permite ajustar la rotación y el tamaño.';

  @override
  String get helpToneFillTitle => 'Relleno con tramas';

  @override
  String get helpToneFillDesc =>
      'Cambiar el ajuste del bote de pintura de relleno plano a relleno con tramas permite rellenar con una trama de semitonos o líneas elegida. También hay tramas de damero y cuadrícula exclusivas del modo píxel, para rellenos que combinan con una textura pixel art. Ideal para volantes, tejidos de punto, medias y otros patrones finos tediosos de dibujar a mano. También puedes crear y añadir tus propias tramas personalizadas, o compartirlas con otros usuarios. La lista agrupa los semitonos, las líneas, los tejidos y los patrones de píxeles. El nombre de cada trama de píxeles indica el tamaño del grano, el de la matriz y la cobertura.';

  @override
  String get helpPixelModeTitle => 'Modo píxel';

  @override
  String get helpPixelModeDesc =>
      'Un ajuste disponible por separado en pinceles, fuentes y sellos. Al activarlo se elimina el suavizado, dando bordes nítidos al estilo pixel art. Úsalo cuando quieras un aire deliberadamente retro o de baja resolución. Puedes elegir entre cuatro modos de color: sin límite de color, especificar colores, especificar el número de colores o elegir desde una paleta, incluida una paleta específica para pixel art.';

  @override
  String get helpHomeScreenTitle => 'Pantalla de inicio';

  @override
  String get helpHomeScreenDesc =>
      'La primera pantalla al abrir la app, con las pestañas Proyectos, Obras, Compartidos y Papelera. También puedes buscar para filtrar proyectos por nombre. En la pestaña Proyectos puedes elegir entre crear un nuevo proyecto o una nueva carpeta.';

  @override
  String get helpNewProjectTitle => 'Nuevo proyecto';

  @override
  String get helpNewProjectDesc =>
      'Configura el tamaño del lienzo, los fps, la duración (en segundos; luego se mantiene sincronizada con los cambios de fotogramas hechos en la línea de tiempo), el área de dibujo (permite dibujar más allá de los límites de exportación) y qué ajustes de relleno automático usar, todo antes de crear el proyecto.';

  @override
  String get helpThemeSettingsTitle => 'Ajustes de tema';

  @override
  String get helpThemeSettingsDesc =>
      'Elige la paleta general de la aplicación entre 28 temas predefinidos integrados. Los colores predefinidos no son fijos: en la personalización de color puedes cambiar y combinar libremente los siete colores básicos (acento, texto, texto de botones, fondo de paneles, fondo de menús, marca de actualización y aviso) con el selector de color. En los ajustes avanzados de color también puedes definir por separado el texto de acento, el texto de menús, el color de selección y el texto seleccionado. Puedes guardar tus colores como un tema o pasarlos como archivo. Los títulos/etiquetas y el texto de cuerpo usan fuentes distintas, así que puedes cambiar el aspecto manteniendo la legibilidad.';

  @override
  String get helpWorkspaceSettingsTitle => 'Ajustes del espacio de trabajo';

  @override
  String get helpWorkspaceSettingsDesc =>
      'Reúne ajustes como el modo zurdo (invierte los paneles acoplados) y cuándo se muestra la herramienta de mano. En Android, el cambio manual entre modo PC/DeX también está aquí. La versión de Windows usa siempre el diseño PC, sin cambio a modo móvil. Ajusta el diseño según tu dispositivo y tu mano dominante.';

  @override
  String get helpPenSettingsTitle => 'Ajustes del lápiz';

  @override
  String get helpPenSettingsDesc =>
      'Junto con la curva de presión para tabletas y pantallas con lápiz, esta pantalla permite asignar acciones —como alternar la goma de borrar o el cuentagotas— a los botones laterales de un lápiz compatible. Aquí también puedes ajustar la intensidad de la estabilización; la misma intensidad se aplica a todos los pinceles.';

  @override
  String get helpMaterialListTitle => 'Lista de materiales';

  @override
  String get helpMaterialListDesc =>
      'Una pantalla que reúne las imágenes, vídeos y audios usados en un proyecto. Recopila los archivos de origen de todo lo colocado en la línea de tiempo.';

  @override
  String get helpFrameOperationsTitle => 'Operaciones con fotogramas';

  @override
  String get helpFrameOperationsDesc =>
      'En la lista de fotogramas puedes añadir, duplicar y eliminar fotogramas, y en modo de selección múltiple mover, duplicar o eliminar varios a la vez. Aumentar el número de retención mantiene un mismo fotograma mostrado durante varias celdas (una «retención»), ahorrando trabajo de dibujo en planos con poco movimiento. En la lista de fotogramas del lienzo, mantén pulsado un fotograma para duplicarlo, eliminarlo o cambiar sus fotogramas de espera.';

  @override
  String get helpSceneOperationsTitle => 'Operaciones con escenas';

  @override
  String get helpSceneOperationsDesc =>
      'La pestaña de escenas de la línea de tiempo permite añadir, duplicar, eliminar, renombrar y reordenar escenas. El modo de selección múltiple permite mover, duplicar o eliminar varias escenas a la vez.';

  @override
  String get helpQuickToolManagementTitle => 'Gestión de herramientas rápidas';

  @override
  String get helpQuickToolManagementDesc =>
      'Registra un conjunto de herramientas usadas con frecuencia para alternar entre ellas con un solo toque. Abre el popup de gestión con una pulsación larga o un deslizamiento hacia arriba para editar las herramientas registradas y su orden.';

  @override
  String get helpTransformSelectionTitle => 'Transformar una selección';

  @override
  String get helpTransformSelectionDesc =>
      'Una zona delimitada con la herramienta de selección se puede transformar eligiendo Mover, Escalar o Rotar en los botones de la esquina inferior izquierda del lienzo y arrastrando dentro de la selección. Útil para reposicionar una parte dibujada por error, o para ampliar solo una zona para destacarla. Al pulsar Seleccionar todo en esa misma barra se selecciona la capa entera, así que puedes mover, rotar y escalar toda una capa del mismo modo (la antigua herramienta de transformación se ha integrado aquí). Si quieres deformar con más libertad arrastrando cada punto de la cuadrícula, usa Transf. libre o Malla en la misma barra.';

  @override
  String get helpGradientAutofillTitle =>
      'Relleno degradado (ajustes de relleno automático)';

  @override
  String get helpGradientAutofillDesc =>
      'Cada parte de un ajuste de relleno automático puede usar un degradado en lugar de un color sólido. Los tiradores simétricos que puedes arrastrar permiten ajustar de forma intuitiva el alcance y el ángulo del degradado. Cada parte también puede activar «Contorno con color especificado». Al marcarlo, se dibuja una línea del color y grosor elegidos justo en el borde más exterior del área rellenada (pegada al dibujo lineal). El color del contorno se puede elegir libremente con el selector de color, y el grosor se puede ajustar con el deslizador, los botones ± o tocando el número para escribirlo directamente. Justo encima de los ajustes aparece una vista previa, para poder comprobar el color y el grosor antes de ejecutar el relleno automático.';

  @override
  String get helpColorPickerTitle => 'Selector de color';

  @override
  String get helpColorPickerDesc =>
      'Un selector de color que te permite alternar entre HSV y RGB en una sola pantalla. La función de paleta te permite guardar y recuperar el conjunto de colores que estás usando. Las paletas también se pueden compartir con otros dispositivos mediante exportación de archivo o código QR.';

  @override
  String get helpUndoSettingsTitle => 'Longitud del historial de deshacer';

  @override
  String get helpUndoSettingsDesc =>
      'En los ajustes de rendimiento puedes ajustar cuántas acciones puede retroceder deshacer. Un número mayor da más libertad para experimentar, pero también usa más memoria; redúcelo en dispositivos de gama baja para que todo vaya más fluido.';

  @override
  String get helpBrushFavoriteTitle => 'Pinceles favoritos';

  @override
  String get helpBrushFavoriteDesc =>
      'Toca el icono de estrella de un pincel en la lista para marcarlo o desmarcarlo como favorito (la misma interacción que se usa para los favoritos en el resto de la app: ajustes de relleno automático, sellos, fuentes, filtros de dibujo, etc.). El icono de estrella en la parte superior de la lista también permite filtrar para mostrar solo los favoritos. Un pincel favorito no puede eliminarse por error.';

  @override
  String get helpCustomBrushTitle => 'Pinceles personalizados';

  @override
  String get helpCustomBrushDesc =>
      'Mantén pulsado un pincel preinstalado en la lista y elige «Duplicar» para crear tu propio pincel personalizado basado en él. Los pinceles duplicados se pueden editar libremente (grosor, opacidad, dureza, rotación, densidad, dispersión, radio de desenfoque y más) y eliminar cuando ya no los necesites (los pinceles preinstalados no se pueden editar ni eliminar). El grosor y la opacidad que ajustas con los deslizadores del lienzo se recuerdan para cada pincel, incluidos los preinstalados, que puedes devolver a sus valores predeterminados desde el menú del pincel en la lista. También puedes organizarlos en carpetas y marcarlos como favoritos con el icono de estrella.';

  @override
  String get helpLayerFolderTitle => 'Carpetas de capas';

  @override
  String get helpLayerFolderDesc =>
      'Permite organizar varias capas en una carpeta. Mantiene el panel de capas manejable incluso en ilustraciones con muchas partes. El recorte no puede cruzar los límites de las carpetas, así que si lo usas, mantén las capas relevantes en la misma carpeta.';

  @override
  String get helpSelectionLayerTitle => 'Capa de selección';

  @override
  String get helpSelectionLayerDesc =>
      'La fila especial fijada en la parte superior del panel de capas: una capa que contiene la propia selección. Ajusta un rango creado con las herramientas de selección dibujándolo o borrándolo con el lápiz, la goma o el cubo. Los botones a la derecha de la fila ofrecen «Restablecer la selección» e «Invertir selección». Solo se le pueden aplicar los filtros de dibujo que cambian la forma de la propia selección (Desenfoque gaussiano, Desenfoque de lente, Ojo de pez, Distorsión de lente, Pixel art y Mosaico). No se puede añadir desde el menú de añadir: solo existe una. El menú de otra capa tiene «Crear selección desde la capa», que crea una selección a partir de los píxeles pintados de esa capa.';

  @override
  String get helpLayerMultiSelectTitle =>
      'Selección múltiple y acciones masivas de capas';

  @override
  String get helpLayerMultiSelectDesc =>
      'El modo de selección del panel de capas permite marcar varias capas a la vez para fusionarlas o eliminarlas en bloque. La fusión solo funciona entre capas normales, de línea de relleno automático y de relleno automático (las capas comunes, carpetas y materiales de línea de tiempo no se pueden fusionar).';

  @override
  String get helpDrawingAreaTitle => 'Área de dibujo';

  @override
  String get helpDrawingAreaDesc =>
      'Permite dibujar más allá de los límites de exportación. Un marco rojo en el lienzo señala el área de exportación: lo dibujado fuera de él no se exporta, pero deja margen para ajustar después qué se muestra con movimientos de cámara como paneo y zoom. Define la escala al crear un nuevo proyecto.';

  @override
  String get helpCanvasBackgroundTitle => 'Color de fondo del lienzo';

  @override
  String get helpCanvasBackgroundDesc =>
      'Permite definir el color de fondo del lienzo del proyecto. No afecta a las exportaciones transparentes (WebM transparente), pero puedes cambiarlo al color que te resulte más cómodo para trabajar.';

  @override
  String get helpProjectDetailTitle => 'Pantalla de detalles del proyecto';

  @override
  String get helpProjectDetailDesc =>
      'Una pantalla para consultar y editar en un solo lugar los ajustes de cada proyecto: nombre, miniatura, estado de favorito y qué ajustes de relleno automático están activados. El acceso al árbol de guardado también está aquí.';

  @override
  String get helpWatermarkEditTitle => 'Reeditar una marca de agua';

  @override
  String get helpWatermarkEditDesc =>
      'Ajusta el ángulo, el tamaño, la opacidad y el rango de visualización desde la pista de capas comunes de la línea de tiempo. Las marcas de agua ya colocadas se conservan en el proyecto y en las exportaciones aunque la ventaja termine. Para cambiar estos ajustes necesitas una ventaja activa.';

  @override
  String get helpAudioClipTitle => 'Volumen';

  @override
  String get helpAudioClipDesc =>
      'Un clip de audio colocado en la línea de tiempo puede tener su volumen y las duraciones de fundido de entrada y salida ajustados desde su hoja de detalles. Úsalo para equilibrar el volumen de efectos de sonido y música, o suavizar el inicio y el final de una pista.';

  @override
  String get helpPenSubToolTitle => 'Pluma';

  @override
  String get helpPenSubToolDesc =>
      'Mantener pulsada la herramienta pluma la cambia del dibujo normal a las subherramientas de relleno con tramas o colocación de sellos. Permite alternar entre varias tareas con la misma pluma sin cambiar de herramienta constantemente.';

  @override
  String get helpTiltDetectionTitle => 'Detección de inclinación';

  @override
  String get helpTiltDetectionDesc =>
      'Un ajuste que usa los datos de inclinación de un lápiz compatible para engrosar o afinar la línea al tumbar la punta, recreando una sensación más cercana a una herramienta de dibujo real. Actívalo o desactívalo desde los ajustes de rendimiento.';

  @override
  String get helpFontImportTitle => 'Importar fuentes';

  @override
  String get helpFontImportDesc =>
      'Permite cargar un archivo de fuente directamente desde el almacenamiento del dispositivo. Añádela desde la pestaña «Importar» en la gestión de fuentes, en ajustes. Útil cuando quieres usar una fuente personalizada que no se distribuye en ningún sitio, o una fuente comercial que has comprado.';

  @override
  String get helpExportScreenTitle => 'Pantalla de exportación';

  @override
  String get helpExportScreenDesc =>
      'Elige el formato (MP4, WebM, GIF, AVI), el rango a exportar y el tamaño/calidad. En «Preajuste» elige «Estándar», «Alta calidad» o «Personalizado»; con «Personalizado» puedes ajustar los FPS. También puedes exportar los fotogramas como secuencia PNG numerada. Se muestra el progreso al exportar un vídeo o imagen y puedes cancelar a mitad. El tiempo depende del rendimiento de tu dispositivo. Busca tu exportación por el nombre del proyecto en Obras, en la pantalla de inicio. Elige Compartir para guardarla en una app de fotos o abrirla en otra app.';

  @override
  String get helpDrawingFilterTitle => 'Filtros de dibujo';

  @override
  String get helpDrawingFilterDesc =>
      'Filtros aplicados directamente a la capa seleccionada (a diferencia de los filtros de efecto, que se aplican a toda la línea de tiempo o a una escena, los filtros de dibujo actúan por capa). Los 28 filtros incluidos son Desenfoque gaussiano, Desenfoque de lente, Estilo anime, Curva de tonos, Niveles, Contorno, Enfoque, Máscara de enfoque, Viñeta, Anime retro, Tubo de rayos catódicos, Umbral, Ojo de pez, Aberración cromática, Distorsión de lente, Pixel art, Cambio de textura, Mimetismo de fondo, Acumulación de tinta, Entintado automático, Prisma, Invertir colores, Mosaico, Ruido, Sombreado esférico, Borde de acuarela, Pantalla de monitor y Alineación de valor. Borde de acuarela solo acumula color en los bordes de lo pintado en la capa de trabajo y los intensifica, como una acuarela seca (dentro de los bordes, lo pintado queda tal cual; con «También en los límites de color», los límites entre colores vecinos también reciben un borde). Pantalla de monitor da al dibujo el aspecto de una imagen vista a través de una pantalla. Con un «Tamaño de píxel» pequeño se ven los píxeles finos de un monitor de PC o un televisor, y con uno grande, los puntos redondos de una gran pantalla LED de un concierto. Cuanto más cerca es la «Distancia de visión», más nítidos se ven los puntos y los huecos entre ellos; cuanto más lejos, más se funden los puntos y más se extiende la luz de las zonas claras. Estilo anime reduce los colores y traza una línea del «Grosor del borde» por el lado más oscuro de cada borde donde los colores vecinos difieren al menos el «Umbral de diferencia de color» (las líneas del dibujo no se engrosan). Prisma pinta cada forma de la capa con los seis colores del arcoíris (rojo, verde, cian, azul, morado, rojo), la desenfoca y pone la capa en Sobreexposición lineal. Dibuja antes en su propia capa formas pequeñas y finas como hojas en un color oscuro y obtendrás suaves destellos de arcoíris sobre tu dibujo (la Cantidad de desenfoque se mide como un desenfoque gaussiano normal). Sombreado esférico aplica un color de luz dentro de una luz elíptica y un color de sombra fuera de ella, solo donde hay dibujo (la luz también se puede arrastrar en el lienzo). Contorno no reescribe la capa original: dibuja solo el resultado en una capa nueva. Distorsión de lente aplica una deformación localizada, como a través de una lente de gafas potente, únicamente al área pintada en el lienzo con el «Pincel» y el «Bote de pintura» del panel (se corrige con la «Goma de borrar»; parte de la selección o de la capa de selección si la hay). Cuando el lienzo tiene una selección, los filtros de dibujo se aplican solo dentro de ella. Pixel art también permite elegir un modo de color (sin límite, colores específicos, número de colores o paleta). Cuando los colores están limitados, las zonas a las que ningún color permitido se acerca se forman con dos o tres colores permitidos dispuestos en un patrón regular (tramado) que se parece más al original; los bordes se mantienen nítidos. Con un número de colores, estos se toman de lo que forma la mayor parte de la imagen. El tramado se puede desactivar para rellenar cada punto con el color más cercano. Su tamaño puede fijarse con el tamaño de bloque (100 pasos, de 1 a 100) o con controles deslizantes de puntos a lo ancho y a lo alto (1 en el extremo izquierdo, el tamaño del lienzo en el derecho); al mover uno, el otro cambia conservando las proporciones del dibujo, y ambas formas de ajuste van a la par. En ambos casos los puntos siguen siendo cuadrados y sin bordes semitransparentes. En Entintado automático, los puntos de control vectoriales temporales aparecen sobre la vista previa en el lienzo, donde puedes editarlos directamente antes de aplicar el filtro, ampliando, desplazando y girando el lienzo mientras ajustas. Arrastra un punto para mover solo ese punto. Elige «Añadir punto de control» junto a Aplicar y toca una línea para añadir un punto, o elige «Eliminar punto de control» y toca un punto para eliminarlo (sin ninguno elegido, tocar un punto pide confirmación antes de eliminarlo). La geometría editada se usa directamente en el resultado aplicado, y mover, añadir o eliminar puntos se puede deshacer y rehacer de uno en uno con Deshacer y Rehacer del editor de filtros. En la Curva de tonos, toca una zona vacía para añadir un punto, arrastra un punto para moverlo y mantenlo pulsado para eliminarlo; las curvas R, G y B se aplican después de la curva RGB. Los Niveles también se pueden ajustar por separado para R, G y B, y la Gamma cambia los tonos medios. El «Alcance hacia dentro» del contorno extiende el borde hacia el interior de la forma original, y la nueva capa del contorno se coloca justo debajo de la capa original. La aberración cromática permite repartir el desplazamiento entre X (horizontal), Y (vertical) y Z (hacia fuera desde el centro). El centro y el radio del ojo de pez también se pueden arrastrar en el lienzo, con la + y el tirador del círculo. Viñeta oscurece suavemente las cuatro esquinas de todo el lienzo (las zonas transparentes sin dibujar también reciben la sombra). «Alcance» fija hasta dónde llega desde las esquinas hacia el centro, e «Intensidad», lo oscuras que quedan las esquinas. Distorsión de lente funciona como unas gafas graduadas reales: lo que se ve a través de la lente se encoge por igual hacia su centro (valores negativos, para la miopía) o se agranda (valores positivos, para la hipermetropía), y el contorno se desplaza en escalón en el borde de la lente. Acumulación de tinta se acumula solo en el interior de los ángulos donde las líneas se juntan con el «Ángulo máximo» o menos (con los 90° iniciales, los agudos y rectos: una V, el lado estrecho de un cruce, una unión en T, una esquina cuadrada), nunca en ángulos más abiertos: en el punto de encuentro tiene el «Grosor central» desde el borde de la línea y se afina en línea recta hasta desaparecer en una punta suave al final del «Rango» (por mucho que se aumente el «Grosor central», nunca se abomba más allá de la recta que une los extremos de las dos acumulaciones: en su máximo, el centro queda plano); si una línea termina antes, la acumulación a lo largo de esa línea se afina hasta desaparecer donde termina, así que cada línea puede tener su propio largo, y aun así las dos acumulaciones se encuentran en el centro del ángulo con el mismo grosor desde cada línea (la de la línea más larga sigue afinándose desde allí hasta el final del rango). Entintado automático sigue el centro de las líneas del boceto y las dibuja finas. Las líneas próximas entre sí siguen siendo líneas separadas mientras quede algún hueco entre ellas; solo se rellenan las pequeñas motas de papel dentro de un trazo. Donde dos líneas se juntan, se van acercando poco a poco como en el boceto, en lugar de convertirse en una sola línea por el centro. Donde las líneas se cruzan o se superponen, cada una sigue tal como está en el boceto (no se dobla hacia el cruce y dos líneas superpuestas no se funden en una). Las líneas que se cruzan en un ángulo poco pronunciado siguen rectas a través del cruce, y las que solo se tocan (como el contorno del pelo dibujado junto a la cabeza) quedan como líneas separadas, cada una por su lado. Los puntos, como los ojos, se dibujan como puntos rellenos. Las ramas más cortas que el «Grosor del boceto» no se dibujan. «Afinar los extremos» se puede activar o desactivar; si se desactiva, las líneas mantienen el mismo grosor hasta sus extremos. Mimetismo de fondo superpone la luz y la sombra del fondo en el modo de fusión «Luz fuerte» (el color de la sombra no es negro ni gris, sino el color de las sombras del propio fondo, oscurecido). El color del entorno se superpone a todo el dibujo en «Superponer» para fijar su tono general, la luz que rebota desde abajo y la que se refleja alrededor se añaden en «Pantalla», y una luz de color intensa, como un neón, brilla en el contorno en «Suma (brillo)». «Ajustar a los tonos del fondo» lleva los colores más claros o más vivos que el fondo de vuelta a su rango y da a los tonos oscuros, medios y claros el matiz de los tonos del fondo con la misma luminosidad (el negro del dibujo de líneas no cambia). «Intensidad de desenfoque» es cuánto se desenfoca el fondo antes de tomar sus colores. El Ajuste de color permite ajustar Saturación, Brillo, Contraste y Luminancia, cada uno de -100 a 100. El Brillo suma o resta a todos los colores, incluido el negro, mientras que la Luminancia ajusta la claridad de la imagen en blanco y negro (su luminancia), de modo que el negro sigue siendo negro y se conserva el tono al aclarar u oscurecer (-100 lo vuelve negro y +100 duplica la luminancia). Los colores vivos se acercan al blanco al subir su luminancia, así que siguen aclarándose sin quedarse detenidos en su canal más fuerte. La alineación de valor iguala la luminancia de toda la imagen a la luminancia de referencia definida, conservando el tono y el color en la medida posible; al bajar la cantidad se conserva más la luminancia original, y la Saturación ajusta la fuerza de los colores. El Relieve automático de Cambio de textura está desactivado por defecto, así que los colores siguen la luz y la sombra del dibujo y su sombreado se conserva; actívalo para añadir relieve y sombreado automáticamente según las formas. El ajuste de color no está en esta lista de 28; úsalo desde el panel de ajuste de color del lienzo y como filtro de efecto. El ruido incluye los tipos grano de película, ruido de color y ruido VHS.';

  @override
  String get helpLayerKeyframeTitle =>
      'Fotogramas clave de capa (animación por partes)';

  @override
  String get helpLayerKeyframeDesc =>
      'Define la posición, escala y rotación de cada capa por fotograma; los fotogramas clave se interpolan automáticamente. Mientras los fotogramas clave de cámara mueven toda la pantalla, esto mueve una sola capa. Como cada parte del relleno automático se genera como una capa independiente, esto funciona directamente para animar por partes: mover solo un brazo, abrir y cerrar solo una boca, etc. Cada fotograma clave también puede tener su propia interpolación (uniforme, entrada suave, salida suave, entrada y salida suaves, o rebote) que controla cómo se conecta con el siguiente fotograma clave, de modo que el movimiento no tiene por qué ser siempre a velocidad constante. Se configura desde el botón «Animación (fotogramas clave)» del modo línea de tiempo, eligiendo allí la capa. El dibujo de la capa en sí no cambia: es una transformación no destructiva de dónde se muestra. Esto solo afecta a la visualización de la línea de tiempo (vista previa / exportación) y no afecta al dibujo real en el modo lienzo. Además de posición, escala y rotación, también puedes animar con fotogramas clave la opacidad, el ancla, la inclinación y la rotación en los ejes X/Y. Las interpolaciones también incluyen Mantener, que conserva el valor y cambia en la siguiente clave, y tipos que se pasan un poco y vuelven.';

  @override
  String get helpLayerGroupTitle =>
      'Grupos de capas (mover varias partes juntas)';

  @override
  String get helpLayerGroupDesc =>
      'Mueve varias capas juntas con un único flujo de fotogramas clave. Por ejemplo, si un «brazo» está formado por dos partes de relleno automático —piel y manga—, agruparlas permite mover ambas con una sola operación de fotograma clave. Crea un grupo seleccionando varias capas (casillas) en el panel de capas y tocando el icono «Agrupar» en la barra inferior. El movimiento del grupo se superpone a los fotogramas clave propios de cada capa miembro (si los tiene), por lo que puedes combinar el movimiento general del grupo con ajustes finos por capa. Una capa solo puede pertenecer a un grupo a la vez.';

  @override
  String get tipsScreenTitle => 'Consejos';

  @override
  String get tipsSearchHint => 'Buscar consejos...';

  @override
  String get tipsCategoryVideo => 'Consejos para crear vídeos';

  @override
  String get tipsCategoryEfficiency => 'Consejos para trabajar más rápido';

  @override
  String get tipsCategoryDrawing => 'Consejos para dibujar con más fluidez';

  @override
  String get tipsCategoryEffects => 'Consejos de estilo y acabado';

  @override
  String get tipsCategoryExport => 'Consejos de exportación y flujo de trabajo';

  @override
  String get tipsClipDuplicateTitle =>
      'Los clips de la línea de tiempo se pueden duplicar, mover y eliminar';

  @override
  String get tipsClipDuplicateDesc =>
      'Toca un clip de imagen, vídeo o audio para abrir sus detalles. Usa el icono de copia para duplicarlo y el de eliminar para quitarlo. Mantén pulsado un clip y arrástralo para mover dónde empieza. Es útil para repetir un efecto de sonido o colocar la misma imagen en otra escena.';

  @override
  String get tipsTextCaptionTitle =>
      'Añade subtítulos con la herramienta de texto';

  @override
  String get tipsTextCaptionDesc =>
      'Usa la herramienta de texto para colocar subtítulos o comentarios fotograma a fotograma. Cambiar la fuente al modo píxel también puede darle al texto un aire retro de videojuego antiguo.';

  @override
  String get tipsAutofillPresetTitle =>
      'Registra un ajuste de relleno automático por parte';

  @override
  String get tipsAutofillPresetDesc =>
      'Registrar un ajuste por parte (piel, pelo, ropa) con sus sombras incluidas automatiza gran parte del coloreado con solo dibujar la línea. También puedes limitar qué ajustes se usan en cada proyecto.Con «Colorear todas las partes a la vez», una marca corta dentro de cada parte colorea pelo, piel y ropa juntos, sin separar el dibujo por partes.';

  @override
  String get tipsAutofillBaseCoatTitle =>
      'El relleno automático también sirve como una sola capa de base';

  @override
  String get tipsAutofillBaseCoatDesc =>
      'El relleno automático está pensado para colorear por partes, pero no hace falta dividirlo todo con cuidado: usarlo como una sola capa base de un color sobre todo el arte lineal ya es útil. Eso sí, las zonas no encerradas por el arte lineal de relleno automático no se rellenan. Las zonas encerradas se rellenan de una vez, ahorrando toques repetidos con el cubo. Pinta tus colores a mano encima y obtendrás el beneficio sin el trabajo de dividir por partes.';

  @override
  String get tipsAutofillManualPartColorTitle =>
      'Separa los colores provisionales a mano y deja la línea real en una sola capa normal';

  @override
  String get tipsAutofillManualPartColorDesc =>
      'Este método sirve si primero quieres separar las partes con colores provisionales llamativos y después sustituirlos por los colores definitivos. Dibuja toda la línea real en una sola capa normal y colócala por encima de las capas de relleno.\nAñade una «Capa de líneas para relleno automático» por cada parte y, en su menú de tres puntos, usa «Asignar parte» para vincularla. Estas capas solo sirven como apoyo en este método, así que déjalas vacías: no dibujes en ellas la línea real. Desde el mismo menú, ejecuta «Ejecutar relleno automático» una vez para crear la «Capa de relleno automático» asociada.\nEn cada «Capa de relleno automático», pinta manualmente una superficie sólida con un color provisional llamativo. Pinta la zona que quieras recolorear; no dibujes solo el contorno.\nCuando las formas estén correctas, abre «Ejecutar relleno automático» desde el menú de la «Capa de líneas para relleno automático» correspondiente y elige «Actualizar solo el color conservando la forma». Se conservan las formas pintadas a mano y se aplican los colores definitivos de «Ajustes de relleno automático». Si quieres que la app detecte y coloree las partes automáticamente desde la línea en un solo paso, usa el otro método: dibuja la línea real en las «Capas de líneas para relleno automático».';

  @override
  String get tipsBrushFavoriteTitle =>
      'Marca tus pinceles favoritos para cambiarlos sin buscar';

  @override
  String get tipsBrushFavoriteDesc =>
      'Toca el icono de estrella de los pinceles que más usas para marcarlos como favoritos. El icono de estrella en la parte superior de la lista permite filtrar solo los favoritos, reduciendo el tiempo de búsqueda. Los pinceles favoritos no se pueden eliminar por error.';

  @override
  String get tipsPressureCurveTitle =>
      'Ajusta la curva de presión a tu propia mano';

  @override
  String get tipsPressureCurveDesc =>
      'La curva de presión en ajustes te permite colocar libremente puntos de control. Si la respuesta de fuerza no te convence, ajústala a tus propios hábitos de presión.';

  @override
  String get tipsExportFormatTitle =>
      'Elige el formato de exportación según el uso';

  @override
  String get tipsExportFormatDesc =>
      'GIF es ideal para publicar rápido en redes sociales; WebM transparente sirve para superponer sobre otro vídeo o mantener el fondo transparente; MP4 es para usarlo como vídeo normal. Elegir según el caso de uso facilita equilibrar tamaño de archivo y calidad.';

  @override
  String get tipsGestureShortcutTitle =>
      'Asigna un gesto a las acciones frecuentes';

  @override
  String get tipsGestureShortcutDesc =>
      'Desde «Gestos» en los ajustes puedes asignar deshacer/rehacer o el cuentagotas a un toque con dos dedos, un toque con tres dedos o una pulsación larga. Al no tener que cambiar de herramienta, no rompes el ritmo del dibujo.';

  @override
  String get tipsAudioRepeatTitle =>
      'Mantén los efectos de sonido a ritmo duplicando clips y usando fundidos';

  @override
  String get tipsAudioRepeatDesc =>
      'Para reutilizar el mismo efecto de sonido varias veces, duplica el clip y coloca las copias con tiempos escalonados, dando a cada una su propio fundido de entrada/salida. Así consigues una repetición natural y rítmica del efecto.';

  @override
  String get tipsVerticalRubyTitle =>
      'Texto vertical + furigana para un look de logo de título';

  @override
  String get tipsVerticalRubyDesc =>
      'Combinar la escritura vertical con ruby (furigana) en la herramienta de texto crea un logotipo de título de estilo japonés o un encabezado distintivo. Las letras y símbolos giran 90° automáticamente, y dos dígitos de medio ancho consecutivos se colocan en horizontal dentro de la altura de un carácter (tate-chu-yoko).';

  @override
  String get tipsBrushTrySaveTreeTitle =>
      'Prueba ajustes nuevos en un pincel duplicado';

  @override
  String get tipsBrushTrySaveTreeDesc =>
      'Los ajustes de pincel se comparten en toda la app, no se guardan por proyecto. Volver en el árbol de guardado no restaura el tamaño, la estabilización ni otros ajustes del pincel. Para probar un cambio grande, duplica primero el pincel en la lista y edita la copia; si no te gusta, borra la copia y sigue con el original. Usa el árbol de guardado para probar cambios en el dibujo en sí.';

  @override
  String get tipsEyedropperGestureTitle =>
      'Asigna el cuentagotas a un toque con dos dedos para mantener tu paleta coherente';

  @override
  String get tipsEyedropperGestureDesc =>
      'Asignar el cuentagotas a un toque con dos dedos en los ajustes de gestos te permite tomar un color cercano al instante sin cambiar de herramienta. Útil para colorear manteniendo fiel la paleta de un personaje.';

  @override
  String get tipsRulerOnionTitle =>
      'Regla de perspectiva + papel cebolla para reutilizar un fondo';

  @override
  String get tipsRulerOnionDesc =>
      'Define la profundidad de un fondo con la regla de perspectiva, y luego mueve solo al personaje mientras compruebas los fotogramas vecinos con el papel cebolla; no hace falta redibujar el fondo en cada fotograma.';

  @override
  String get tipsGradientTraceTitle =>
      'Relleno automático degradado + calco de color para una mezcla natural';

  @override
  String get tipsGradientTraceDesc =>
      'Al usar un degradado en un ajuste de relleno automático, pon el modo de color de línea en calco de color para que el color de la línea siga los sutiles cambios de color del degradado, evitando que el borde destaque.';

  @override
  String get tipsGradientOutlineHairTitle =>
      'Degradado × contorno de color especificado para pelo translúcido';

  @override
  String get tipsGradientOutlineHairDesc =>
      'Crea una parte de flequillo en tu ajuste de relleno automático y pon el relleno en degradado con el color del pelo y transparente como los dos colores. Ajusta el ángulo a 90°, la intensidad del difuminado y la posición de cambio de color a tu gusto, activa «Contorno con color especificado» y elige el color del contorno en «Colores usados recientemente», seleccionando el mismo color que acabas de usar para el flequillo. Repite los mismos pasos también en la parte de sombra del pelo, además de la parte base, para lograr un cabello con sensación translúcida.';

  @override
  String get tipsRainNoiseTitle =>
      'Lluvia + ruido animado para una atmósfera húmeda';

  @override
  String get tipsRainNoiseDesc =>
      'Superponer un filtro de ruido animado suave sobre el filtro de lluvia añade una sensación de partículas en el aire además de las propias gotas de lluvia, para una textura húmeda de día lluvioso.';

  @override
  String get tipsPartKeyframeGroupTitle =>
      'Haz rebotar a un personaje con fotogramas clave de parte + agrupación';

  @override
  String get tipsPartKeyframeGroupDesc =>
      'Anima cada parte de relleno automático con fotogramas clave de capa, y luego agrupa las partes relacionadas para hacerlas rebotar juntas: puedes crear una minianimación que se mece con la música sin volver a dibujar nada.';

  @override
  String get tipsLowSpecSettingsTitle =>
      'En dispositivos de gama baja, revisa los ajustes de rendimiento y el historial de deshacer';

  @override
  String get tipsLowSpecSettingsDesc =>
      'Si notas que va lento, prueba a cambiar los ajustes de rendimiento al preset de «baja calidad» y reduce también la longitud del historial de deshacer. Eso reduce el uso de memoria y puede hacer que todo vaya más fluido.';

  @override
  String get tipsSeriesPresetFolderTitle =>
      'Gestiona una serie con filtrado de ajustes de relleno automático + organización en carpetas';

  @override
  String get tipsSeriesPresetFolderDesc =>
      'Al hacer varios episodios de la misma obra, agrupa los proyectos por episodio en una carpeta, y limita qué ajustes de relleno automático usa cada proyecto. Así evitas mezclar la paleta de cada personaje y mantienes el trabajo eficiente.';

  @override
  String get tipsPixelToneRetroTitle =>
      'Sellos en modo píxel + relleno con tramas para un look retro unificado';

  @override
  String get tipsPixelToneRetroDesc =>
      'Combinar sellos en modo píxel con las tramas de damero y cuadrícula exclusivas del modo píxel permite unificar toda la pantalla con una textura pixel art. Genial para un aire de videojuego retro.';

  @override
  String get tipsMagicWandLassoTitle =>
      'Varita mágica + relleno por lazo para separar colores más rápido';

  @override
  String get tipsMagicWandLassoDesc =>
      'Selecciona una zona amplia de una vez con la varita mágica de la herramienta de selección, y ajusta lo que sobre o falte dibujando o borrando en la capa de selección con el lápiz, la goma o el cubo. Usar la selección con lazo tal cual reemplaza la selección anterior.';

  @override
  String get tipsCommonLayerFolderTitle =>
      'Capas comunes + carpetas para reutilizar entre episodios';

  @override
  String get tipsCommonLayerFolderDesc =>
      'Para un logotipo o créditos usados en cada episodio de una serie, conviértelo en capa común. Una capa común se muestra en varios fotogramas dentro del mismo proyecto; no se copia tal cual al proyecto de otro episodio. Para reutilizarla en un nuevo episodio, duplica el proyecto o pásala con un archivo compartido. Ajusta el rango visible de la capa común para mostrarla solo en los fotogramas necesarios. En el panel de capas se gestiona aparte de las capas normales como capa común.';

  @override
  String get tipsSelectionLayerTitle =>
      'Redibuja la propia selección en la capa de selección';

  @override
  String get tipsSelectionLayerDesc =>
      'La fila especial fijada en la parte superior del panel de capas: una capa que contiene la propia selección. Ajusta un rango creado con las herramientas de selección dibujándolo o borrándolo con el lápiz, la goma o el cubo. Los botones a la derecha de la fila ofrecen «Restablecer la selección» e «Invertir selección». Solo se le pueden aplicar los filtros de dibujo que cambian la forma de la propia selección (Desenfoque gaussiano, Desenfoque de lente, Ojo de pez, Distorsión de lente, Pixel art y Mosaico). No se puede añadir desde el menú de añadir: solo existe una. El menú ︙ de otra capa tiene «Crear selección desde la capa», que crea una selección a partir de los píxeles pintados de esa capa.';

  @override
  String get tipsStrokeDecayFadeTitle =>
      'Atenuación del trazo + desvanecido para un aire de pincel caligráfico';

  @override
  String get tipsStrokeDecayFadeDesc =>
      'En los ajustes del pincel, el Desvanecido ajusta la opacidad y la distancia al inicio y al final del trazo, y el Afinado (entrada y salida), el grosor y la distancia, cada uno por separado. Combínalos con la atenuación del trazo para desvanecer solo el inicio, alargar solo una salida fina o hacer ambos extremos asimétricos y conseguir trazos expresivos de caligrafía o tinta.';

  @override
  String get tipsColorMixingFadeTitle =>
      'Mezcla de color + desvanecido para un mezclado tipo pintura';

  @override
  String get tipsColorMixingFadeDesc =>
      'Añadir desvanecimiento a un pincel con mezcla de color hace que se funda con el color de debajo en la misma capa mientras el trazo se vuelve translúcido hacia el inicio y el final, mucho más parecido a la pintura real.';

  @override
  String get tipsOutlineAnimeStyleTitle =>
      'Contorno + estilo anime para un acabado de animación cel';

  @override
  String get tipsOutlineAnimeStyleDesc =>
      'Primero reduce el número de colores con el filtro estilo anime y luego dibuja el contorno en una capa nueva con el filtro de dibujo Contorno, para un acabado nítido tipo animación cel. Si aplicas el estilo anime después del contorno, aplícalo a la capa del dibujo, no a la del contorno.';

  @override
  String get tipsLevelsToneCurveTitle =>
      'Niveles + curva de tonos para un look de diseño gráfico';

  @override
  String get tipsLevelsToneCurveDesc =>
      'Sube mucho el contraste con niveles primero, y luego esculpe la gradación con la curva de tonos, para un look gráfico tipo cartel que se aleja de la tonalidad fotográfica.';

  @override
  String get tipsMosaicChromaticTitle =>
      'Mosaico + aberración cromática para una textura tosca de tubo de rayos catódicos';

  @override
  String get tipsMosaicChromaticDesc =>
      'Baja la resolución con el mosaico y luego superpón aberración cromática, para una textura tosca como ver una vieja tele de tubo de rayos catódicos; un matiz distinto al filtro CRT por sí solo.';

  @override
  String get tipsEndCardWatermarkTitle =>
      'La marca de agua es tu firma; la marca final es otra cosa';

  @override
  String get tipsEndCardWatermarkDesc =>
      'Usa la función de marca de agua cuando quieras añadir tu propia firma o marca a un vídeo. La marca final es el logotipo de NIARIM que se añade al final de las exportaciones en MP4, WebM y AVI. Con Premium o la ventaja de edición de la marca final, puedes mostrarla u ocultarla por proyecto. Los GIF no la incluyen y llevan en su lugar el icono y el nombre de NIARIM en pequeño en una esquina. Si quieres un cierre personalizado sin usar la marca final, puedes recrear un efecto similar añadiendo una capa de imagen con entrada/salida de fundido.';

  @override
  String get tipsVerticalPixelFontTitle =>
      'Mezcla metraje real con dibujo a mano para «acción real × anime»';

  @override
  String get tipsVerticalPixelFontDesc =>
      'Un truco que aprovecha que esta app es a la vez una app de ilustración y un editor de vídeo. Coloca un clip de vídeo real en la línea de tiempo, y luego usa el papel cebolla en una capa encima para dibujar a mano líneas de velocidad o un personaje sobre el metraje, creando un vídeo mixto donde la animación dibujada a mano se superpone a la acción real.';

  @override
  String get tipsTimelineMarkerTitle =>
      'Usa marcas de tiempo para sincronizar sonido y bocas';

  @override
  String get tipsTimelineMarkerDesc =>
      'Una marca de tiempo añade una nota a un fotograma. Toca su nombre o el triángulo sobre el fotograma para ir a ese fotograma. Mantenla pulsada, o haz clic derecho con el ratón, para abrir el menú y editarla o eliminarla.';

  @override
  String get tipsCommunityYoutubeTitle =>
      'Publicar en la Plaza de Obras se hace a través de YouTube';

  @override
  String get tipsCommunityYoutubeDesc =>
      'Al publicar en la Plaza de Obras, tu obra se publica a través de YouTube. NIARIM no envía el archivo de vídeo en sí a los servidores del desarrollador, ni lo recopila ni lo almacena en ellos. Si configuras el vídeo como «No listado» en YouTube, no aparecerá en los resultados de búsqueda de YouTube ni en la lista de vídeos de tu canal, y podrá verse desde la Plaza de Obras. Ten en cuenta que cualquier persona que conozca el enlace también puede ver los vídeos no listados.';

  @override
  String get tipsToolbarCustomizeTitle =>
      'Reordena u oculta herramientas de la barra para reducir el recorrido del dedo';

  @override
  String get tipsToolbarCustomizeDesc =>
      'Desde la edición de la barra de herramientas en ajustes, puedes ocultar las herramientas que nunca usas y reordenar las que sí usas para que queden donde tu dedo llega fácilmente. Recortar la lista evita que busques una herramienta y acorta el recorrido del dedo, dando ritmo a tu dibujo.';

  @override
  String get tipsAutofillBlendModeTitle =>
      'Cambia la textura del sombreado con el modo de fusión de una parte de relleno automático';

  @override
  String get tipsAutofillBlendModeDesc =>
      'Cada parte de un ajuste de relleno automático puede tener su propio modo de fusión. Pon una parte de sombra en «superponer» o «luz suave» en lugar de «multiplicar» para un sombreado más suave, como si la luz lo atravesara. Una libertad oculta que permite cambiar la textura del sombreado sin cambiar el color.';

  @override
  String get tipsStampBlendModeTitle =>
      'Sellos + modo de fusión para un efecto de luz';

  @override
  String get tipsStampBlendModeDesc =>
      'Ajustar el modo de fusión de una capa de sello colocada a «Pantalla» o «Suma (brillo)» hace que las líneas de brillo o los destellos se integren de forma natural en el fondo y realmente destaquen.';

  @override
  String get tipsQuickToolPenSubTitle =>
      'Herramienta rápida + herramientas de la pluma para trabajar sin pausas';

  @override
  String get tipsQuickToolPenSubDesc =>
      'Registra tus herramientas más usadas en la herramienta rápida, y aprovecha también las subherramientas de la pluma (mantén pulsada la pluma para cambiar a relleno con tramas o colocación de sellos): reducirás cuánto saltas entre paneles y mantendrás el ritmo.';

  @override
  String get tipsAutofillToneReuseTitle =>
      'Reutiliza un relleno con tramas solo con redibujar la línea, gracias al ajuste de tramas del relleno automático';

  @override
  String get tipsAutofillToneReuseDesc =>
      'Configurar cada parte de un ajuste de relleno automático como «usar trama» reproduce el relleno con tramas automáticamente cada vez que redibujas la línea, sin necesidad de volver a aplicar la trama fotograma a fotograma.';

  @override
  String get tipsAutofillMisfillTitle =>
      'Entender cómo funciona el relleno automático reduce los errores';

  @override
  String get tipsAutofillMisfillDesc =>
      'El relleno automático no es una función de IA generativa: es una aplicación del bote de pintura por capas. Por eso, cuando una misma parte tiene un hueco cerrado por líneas —como dentro del pelo largo—, ese hueco también se rellena. Como medida preventiva, conviene asignar primero a cada parte un color llamativo de alta saturación y hacer una pasada. Los errores saltan a la vista y la capa de relleno automático resulta fácil de corregir a mano; una vez corregida, define los colores definitivos y vuelve a ejecutar el relleno automático para sobrescribirla: los fallos se reducen muchísimo.';

  @override
  String get tipsHomeWidgetTitle =>
      'Ten siempre a la vista una obra con un widget de pantalla de inicio';

  @override
  String get tipsHomeWidgetDesc =>
      'Elige una obra desde Ajustes → Widgets de la pantalla de inicio, y un fotograma de ella aparecerá como imagen estática en la pantalla de inicio del teléfono. La pantalla «Elegir una obra» usa el mismo orden, búsqueda y filtro de favoritos que la pestaña de proyectos, y el selector de fotogramas ofrece la misma reproducción y barra de progreso que la línea de tiempo para encontrar el fotograma perfecto. Añade también los widgets «Crear una animación» y «Plaza de Obras» para acceder con un toque a dibujar o ver las obras publicadas desde la pantalla de inicio. Los widgets de la pantalla de inicio son una función de Android y no están en la versión de Windows.';

  @override
  String get tipsAutofillTransparentFixTitle =>
      'Borra los desbordes del relleno automático con el bote de color transparente';

  @override
  String get tipsAutofillTransparentFixDesc =>
      'Cuando el relleno automático invade una zona que no querías pintar, resulta más cómodo usar el bote de pintura con el color de dibujo en transparente que repasar con la goma. El bote procesa de una vez toda la región delimitada por líneas, así que un solo toque elimina limpiamente solo lo que sobra.';

  @override
  String get tipsRadialVignetteTitle =>
      'Regla de líneas radiales + viñeteado para un impacto de líneas de velocidad';

  @override
  String get tipsRadialVignetteDesc =>
      'Dibuja una ráfaga de líneas de velocidad de golpe con la regla de líneas radiales, y luego superpón el filtro de dibujo de viñeteado para un golpe de efecto tipo clímax de manga.';

  @override
  String get tipsClippingGradientTitle =>
      'Recorte + degradado para poder reeditar el sombreado';

  @override
  String get tipsClippingGradientDesc =>
      'Recorta una capa de degradado sobre una capa de personaje, y podrás reajustar el sombreado solo cambiando el alcance y el ángulo del degradado, sin necesidad de redibujar su forma con un pincel.';

  @override
  String get tipsToneCurveSepiaTitle =>
      'Curva de tonos + ajuste de color para un aire de foto retro';

  @override
  String get tipsToneCurveSepiaDesc =>
      'No hay un elemento sepia independiente entre los filtros de efecto. Ajusta el contraste claro/oscuro con el filtro de efecto de curva de tonos, sube un poco la curva R y baja un poco la B para llevarlo al marrón, y luego baja la saturación en el ajuste de color para una textura de foto antigua descolorida.';

  @override
  String get tipsCameraLensBlurTitle =>
      'Fotogramas clave de cámara + desenfoque de lente para un efecto de zoom blur';

  @override
  String get tipsCameraLensBlurDesc =>
      'Sincronizar un filtro de efecto de desenfoque de lente más intenso con el momento en que un fotograma clave de cámara hace zoom le da la fuerza de un zoom blur de imagen real.';

  @override
  String get tipsBlurVignetteBgTitle =>
      'Desenfoque gaussiano + viñeteado para un bokeh de fondo suave';

  @override
  String get tipsBlurVignetteBgDesc =>
      'Aplica los filtros de dibujo de desenfoque gaussiano y viñeteado solo a la capa de fondo, y tu personaje principal destacará de forma natural, dando un acabado tipo profundidad de campo de cámara.';

  @override
  String get tipsSepiaVignetteTitle =>
      'Tonos tipo sepia + viñeta para un vídeo de foto antigua';

  @override
  String get tipsSepiaVignetteDesc =>
      'No hay un elemento sepia independiente entre los filtros de efecto. Sube un poco la R de la curva de tonos, baja un poco la B y reduce la saturación en el ajuste de color para unos tonos tipo sepia, y añade la viñeta para las esquinas oscurecidas y el aire descolorido de una foto antigua.';

  @override
  String get tipsVideoTrimReuseTitle =>
      'Reutiliza el mismo archivo de vídeo cambiando el recorte de cada clip';

  @override
  String get tipsVideoTrimReuseDesc =>
      'Incluso el mismo archivo de vídeo puede colocarse como un plano distinto cada vez cambiando su recorte de inicio/fin por clip. Aporta variedad sin añadir más material fuente.';

  @override
  String get tipsSaveSlotAutoSaveTitle =>
      'Usa las ranuras de guardado y el guardado automático para cosas distintas';

  @override
  String get tipsSaveSlotAutoSaveDesc =>
      'NIARIM conserva hasta 3 guardados automáticos. Usa una ranura de guardado para conservar una versión importante y cargarla más adelante desde la lista.';

  @override
  String get tipsQuickToolSwipeTitle =>
      'Desliza hacia arriba en la herramienta rápida para reordenarla';

  @override
  String get tipsQuickToolSwipeDesc =>
      'Para cambiar lo que hay registrado en la herramienta rápida, puedes abrir el popup de gestión con un deslizamiento hacia arriba, no solo con una pulsación larga. Útil para reordenar rápido mientras operas con una sola mano.';

  @override
  String get tipsDrawingAreaCameraTitle =>
      'Área de dibujo más amplia + fotogramas clave de cámara para paneos y zooms seguros';

  @override
  String get tipsDrawingAreaCameraDesc =>
      'Definir el área de dibujo más amplia que los límites de exportación significa que paneos o zooms con fotogramas clave de cámara no arriesgan cortar el borde de la pantalla. Vale la pena comprobarlo antes de añadir un gran movimiento de cámara.';

  @override
  String get tipsWebmCommonLayerTitle =>
      'WebM transparente + una capa común para mantener el fondo separado';

  @override
  String get tipsWebmCommonLayerDesc =>
      'Si vas a componer un personaje exportado como WebM transparente sobre un fondo en otro software de vídeo, conviene tener el fondo en su propia capa común. Pero una capa común visible también entra en la exportación, así que oculta la capa común del fondo, o pon su rango visible fuera del rango de exportación, antes de exportar el WebM transparente.';

  @override
  String get tipsLeftHandedWorkspaceTitle =>
      'Modo zurdo + ajustes del espacio de trabajo para una configuración más cómoda';

  @override
  String get tipsLeftHandedWorkspaceDesc =>
      'Si eres zurdo, activar el modo zurdo en los ajustes del espacio de trabajo invierte los paneles acoplados, reduciendo la probabilidad de que queden bajo tu mano de dibujo.';

  @override
  String get tipsTransferDeviceTitle =>
      'Traslada tu entorno a otro dispositivo con un archivo de transferencia';

  @override
  String get tipsTransferDeviceDesc =>
      'Si quieres cambiar de dispositivo y seguir dibujando en el mismo entorno, la función Transferencia (.niatra) mueve tus ajustes, pinceles, tramas, sellos, paletas y más, todo junto. Para entregar un proyecto en el que estás trabajando, usa «Compartir (.niashare)» en su lugar.';

  @override
  String get fontSettingsTabDownloaded => 'Descargadas';

  @override
  String get fontSettingsTabSearch => 'Buscar y descargar';

  @override
  String get fontSettingsTabImport => 'Importar';

  @override
  String get fontDownloadedSearchHint => 'Buscar por nombre de fuente...';

  @override
  String get fontPixelModeTooltip =>
      'Modo píxel (para fuentes de puntos. Se muestra nítido sin suavizado)';

  @override
  String get fontEmptyTitle => 'No hay fuentes';

  @override
  String get fontEmptyHint =>
      'Añade fuentes desde las pestañas «Buscar y descargar» o «Importar»';

  @override
  String fontDeleteUsageCounts(int projects, int watermarks) {
    return 'Proyectos y papelera: $projects. Ajustes de marca de agua: $watermarks.';
  }

  @override
  String get fontDeleteSavedUsageWarning =>
      'Después de eliminar esta fuente, el texto que la use, incluso en guardados anteriores, puede mostrarse con otra fuente.';

  @override
  String get fontRenameDialogTitle => 'Renombrar fuente';

  @override
  String get fontImportTitle =>
      'Importar una fuente guardada en este dispositivo';

  @override
  String get fontImportFormats => 'Formatos compatibles: TTF / OTF';

  @override
  String get fontSelectFileButton => 'Seleccionar archivo';

  @override
  String get fontUnsupportedSnackbar => 'No se pudo cargar esta fuente.';

  @override
  String fontAddedSnackbar(String name) {
    return 'Se añadió «$name» (visible en la pestaña Descargadas)';
  }

  @override
  String get fontCorruptedSnackbar => 'La fuente está dañada.';

  @override
  String get licenseScreenTitle => 'Términos y licencias';

  @override
  String get licenseSectionTerms => 'Términos de Servicio';

  @override
  String get licenseCreditBody => 'Texto principal predeterminado';

  @override
  String get licenseCreditHeading => 'Encabezados, títulos y botones';

  @override
  String get licenseCreditNumbers => 'Números en Android';

  @override
  String get licenseCreditCjkBody =>
      'Subconjuntos incluidos para el texto en chino simplificado y tradicional y los caracteres coreanos';

  @override
  String get licenseCreditCjkHeading =>
      'Subconjuntos de apoyo para encabezados en coreano y chino';

  @override
  String get licenseCreditFallback => 'Caracteres que faltan en Kuramubon';

  @override
  String get licenseCreditTextTool =>
      'Fuente incluida en la herramienta de texto';

  @override
  String licenseCreditCatalog(String path) {
    return 'Descarga más fuentes para la herramienta de texto desde $path.';
  }

  @override
  String get licenseCreditCatalogAuthor =>
      'Consulta los diseñadores en la página de cada fuente en Google Fonts.';

  @override
  String get licenseCreditCatalogLicense =>
      'La licencia de cada fuente aparece en el catálogo.';

  @override
  String get licenseCreditIcons => 'Iconos de borrador, relleno y formas';

  @override
  String get licenseCreditIconLicense =>
      'Los iconos usan CC BY 4.0, la fuente usa SIL Open Font License 1.1 y el paquete usa la licencia MIT.';

  @override
  String get licenseSectionFonts => 'Fuentes utilizadas';

  @override
  String get licenseSectionOss => 'Licencias de software de código abierto';

  @override
  String get licenseOssListTitle => 'Lista de licencias de bibliotecas';

  @override
  String get licenseOssListSubtitle =>
      'Muestra las licencias de los paquetes OSS que usa esta aplicación';

  @override
  String get licenseFfmpegNote =>
      'Las exportaciones WebM y AVI, y la mezcla del sonido que se incluye en MP4, usan FFmpeg (LGPL 3.0, a través de ffmpeg_kit_flutter_new_video). Origen del código fuente modificado: https://github.com/sk3llo/ffmpeg_kit_flutter\nEl vídeo MP4 y su sonido AAC los crean los codificadores integrados del dispositivo, no FFmpeg.';

  @override
  String licenseFontCreditMeta(String author, String license) {
    return 'Autor: $author   Licencia: $license';
  }

  @override
  String get toolbarPenTooltip => 'Pluma (mantén pulsado para subherramientas)';

  @override
  String get toolbarPenFirstUseTip =>
      'Mantén pulsada la pluma para alternar entre pincel, trama y sello.';

  @override
  String get toolbarBucketTooltip =>
      'Bote de pintura (mantén pulsado para alternar relleno plano/trama)';

  @override
  String get toolbarBucketFirstUseTip =>
      'Mantén pulsado el bote de pintura para alternar entre relleno plano y relleno de trama.';

  @override
  String get toolbarSelectTooltip =>
      'Selección (mantén pulsado para cambiar el tipo)';

  @override
  String get toolbarShapeTooltip => 'Forma (toca para elegir el tipo)';

  @override
  String get toolbarTextFirstUseTip =>
      'Coloca texto libremente. También puedes cambiar la fuente, el color y el contorno.';

  @override
  String get toolbarQuickToolFirstUseTip =>
      'Toca para recorrer tus herramientas registradas en orden. Mantén pulsado o desliza hacia arriba para editar tus herramientas registradas.';

  @override
  String get firstUseTipOperationGuideTitle => 'Controles básicos';

  @override
  String get firstUseTipOperationGuideBody =>
      'Un toque simple en un icono de la barra de herramientas cambia a esa herramienta. Mantén pulsado ese mismo icono, o deslízalo hacia arriba, para abrir sus ajustes detallados (tipo de pincel, modo de relleno, modo de selección, etc.). Toca dos veces un icono para ver una breve descripción de la herramienta. Puedes volver a leer todo esto en la Ayuda.';

  @override
  String get focusModeMenuPullDownFirstUseTip =>
      'Cuando la ventana está en la parte inferior de la pantalla, arrastra el título hacia abajo para reducirla y suelta el dedo para plegarla.';

  @override
  String get helpBasicGestureTitle =>
      'Controles básicos (toque, pulsación larga, deslizamiento)';

  @override
  String get helpBasicMouseTitle => 'Controles básicos (ratón, lápiz, teclado)';

  @override
  String get helpBasicGestureDesc =>
      'Un toque simple en un icono de la barra de herramientas cambia a esa herramienta. Mantén pulsado ese icono, o deslízalo hacia arriba, para abrir sus ajustes detallados. Tras esa pulsación larga o ese deslizamiento encontrarás: pincel, trama, sello o relleno con lazo para la pluma; relleno plano o con trama para el bote de pintura; rectángulo, lazo o selección automática para la herramienta de selección; desenfoque o mosaico para la herramienta de dedo; y la edición de lo registrado en la herramienta rápida. Al tocar dos veces un icono aparece una breve descripción en la parte inferior de la pantalla.\nEn el lienzo, pellizca con dos dedos para ampliar o reducir, arrastra con dos dedos para desplazar, toca con dos dedos para deshacer y con tres para rehacer. Toca dos veces el borde izquierdo o derecho de la pantalla para ir al fotograma anterior o siguiente.\nSi tienes conectado un ratón o una tableta gráfica, la rueda amplía o reduce y el arrastre con el botón central o derecho desplaza, y al pasar el cursor se muestra un círculo del tamaño del pincel. La rueda desplaza las tiras horizontales y ajusta los controles deslizantes, y al hacer clic derecho en una fila o tarjeta se abre el mismo menú que con su botón de tres puntos. El botón de retroceso del ratón y la tecla Esc (fuera de las pantallas de edición) vuelven a la pantalla anterior.';

  @override
  String get toolbarStampColorLockedSnackbar =>
      'Los sellos conservan su propio color, por lo que no se puede cambiar';

  @override
  String get toolbarLayerTooltip => 'Capas';

  @override
  String get toolbarQuickToolTooltip =>
      'Herramienta rápida (mantén pulsado/desliza hacia arriba para editar)';

  @override
  String get toolbarSaveTooltip => 'Guardar (árbol de guardado)';

  @override
  String get toolbarBucketFlatFill => 'Relleno plano';

  @override
  String get toolbarBucketToneListLabel => 'Tramas';

  @override
  String get toolbarSelectRect => 'Selección rectangular';

  @override
  String get toolbarSelectLasso => 'Selección de lazo';

  @override
  String get toolbarSelectMagicWand => 'Selección automática (varita mágica)';

  @override
  String canvasSelectionShapeTooltip(String shape) {
    return 'Tipo de selección: $shape';
  }

  @override
  String get creativePanelFavoritesOnlyTooltip => 'Mostrar solo favoritos';

  @override
  String get creativePanelSearchTooltip => 'Buscar por nombre';

  @override
  String get creativePanelSearchModeKeyword =>
      'Buscando por palabra clave (toca para buscar por etiqueta)';

  @override
  String get creativePanelSearchModeTag =>
      'Buscando por etiqueta (toca para buscar por palabra clave)';

  @override
  String get communitySearchModeKeywordLabel => 'Palabra clave';

  @override
  String get communitySearchModeTagLabel => 'Etiqueta';

  @override
  String get creativePanelTagSearchHint => 'Buscar por etiqueta';

  @override
  String get creativePanelTagNoneYet =>
      'Aún no hay etiquetas: añádelas desde la pantalla de edición';

  @override
  String get creativePanelTagsLabel => 'Etiquetas';

  @override
  String get creativePanelTagsHint => 'Sepáralas con comas o espacios';

  @override
  String get assetTagRemoveAllTitle => '¿Quitar todas las etiquetas?';

  @override
  String assetTagRemoveAllBody(String name) {
    return 'Se quitarán todas las etiquetas de «$name».';
  }

  @override
  String get assetTagRemoveAllConfirm => 'Quitar todas';

  @override
  String get creativePanelTagClearFilter => 'Quitar el filtro de etiquetas';

  @override
  String get widgetSettingsTitle => 'Widgets de la pantalla de inicio';

  @override
  String get widgetSettingsDescription =>
      'Coloca tres widgets en tu pantalla de inicio: «Arranque», «Crear una animación» y «Plaza de Obras». En cada uno puedes elegir los colores del tema de la app, los colores que prefieras o un fotograma de una de tus obras. Añádelos manteniendo pulsada la pantalla de inicio.';

  @override
  String get widgetSettingsSubtitle => 'Obra que mostrar, color del widget';

  @override
  String get widgetArtworkPickButton => 'Elegir una obra';

  @override
  String get widgetSectionArtwork => 'Widget de arranque';

  @override
  String get widgetSectionArtworkDesc => 'Al tocarlo se abre NIARIM.';

  @override
  String get widgetSectionCreate => 'Widget «Crear una animación»';

  @override
  String get widgetSectionCreateDesc =>
      'Al tocarlo se abre la pantalla «Nuevo proyecto».';

  @override
  String get widgetSectionPlaza => 'Widget «Plaza de Obras»';

  @override
  String get widgetSectionPlazaDesc => 'Al tocarlo se abre la Plaza de Obras.';

  @override
  String get widgetArtworkNone => 'Ninguna obra seleccionada';

  @override
  String get widgetArtworkInTrash =>
      'La obra elegida está en la papelera. Restáurala para volver a mostrarla.';

  @override
  String widgetArtworkFrameNumberLabel(int n) {
    return 'Fotograma $n';
  }

  @override
  String get widgetArtworkFramePickerHint =>
      'Toca el fotograma que quieras mostrar.';

  @override
  String get widgetArtworkFramePickerConfirmButton => 'Usar este fotograma';

  @override
  String get widgetArtworkNoFrames =>
      'Esta escena todavía no tiene fotogramas.';

  @override
  String get widgetColorFollowTheme => 'Seguir el tema de la app';

  @override
  String get widgetColorCustom => 'Elegir un color';

  @override
  String get widgetColorBase => 'Color de fondo';

  @override
  String get widgetColorForeground => 'Color de texto e iconos';

  @override
  String get widgetNoProjects => 'Aún no hay obras';

  @override
  String get widgetNoProjectsHint =>
      'Cuando crees una obra, podrás elegirla aquí para mostrarla en el widget.';

  @override
  String get widgetArtworkShowNone => 'No mostrar ninguna obra';

  @override
  String get assetTagLineArt => 'Línea';

  @override
  String get assetTagBasic => 'Básico';

  @override
  String get assetTagMainLine => 'Línea principal';

  @override
  String get assetTagPaint => 'Pintura';

  @override
  String get assetTagBlur => 'Difuminado';

  @override
  String get assetTagMixing => 'Mezcla';

  @override
  String get assetTagAnalog => 'Analógico';

  @override
  String get assetTagDecoration => 'Decoración';

  @override
  String get assetTagRough => 'Boceto';

  @override
  String get assetTagEffect => 'Efectos';

  @override
  String get assetTagTaper => 'Entrada y salida';

  @override
  String get assetTagPixelArt => 'Pixel art';

  @override
  String get assetTagHalftone => 'Semitono';

  @override
  String get assetTagShadow => 'Sombra';

  @override
  String get assetTagLine => 'Líneas';

  @override
  String get assetTagGradient => 'Degradado';

  @override
  String get assetTagTexture => 'Textura';

  @override
  String get assetTagClothing => 'Ropa';

  @override
  String get assetTagMesh => 'Malla';

  @override
  String get assetTagBackground => 'Fondo';

  @override
  String get assetTagPattern => 'Patrón';

  @override
  String get assetTagShape => 'Formas';

  @override
  String get assetTagSymbol => 'Símbolos';

  @override
  String get assetTagManga => 'Manga';

  @override
  String get creativePanelFolderButton => 'Carpeta';

  @override
  String get creativePanelCreateButton => 'Nuevo';

  @override
  String get creativePanelImportButton => 'Importar';

  @override
  String get creativePanelFolderAllChip => 'Todas';

  @override
  String get creativePanelEditAction => 'Editar';

  @override
  String get toneTitle => 'Tramas';

  @override
  String get toneEmpty => 'No hay tramas';

  @override
  String get toneSearchHint => 'Buscar por nombre de trama';

  @override
  String get toneEditTitle => 'Editar trama';

  @override
  String get toneChangeTextureButton => 'Cambiar imagen de textura';

  @override
  String get toneCreateDialogTitle => 'Trama personalizada';

  @override
  String toneImportFailedSnackbar(String error) {
    return 'Error al cargar la trama: $error';
  }

  @override
  String toneExportFailedSnackbar(String error) {
    return 'Error al exportar la trama: $error';
  }

  @override
  String get privacyPolicyScreenTitle => 'Política de privacidad';

  @override
  String get stampTitle => 'Sellos';

  @override
  String get stampSearchHint => 'Buscar por nombre de sello';

  @override
  String get stampEmpty => 'No hay sellos';

  @override
  String get stampCreateDialogTitle => 'Sello personalizado';

  @override
  String stampExportFailedSnackbar(String error) {
    return 'Error al exportar el sello: $error';
  }

  @override
  String stampImportFailedSnackbar(String error) {
    return 'Error al cargar el sello: $error';
  }

  @override
  String get stampEditTitle => 'Editar sello';

  @override
  String get stampRotationLabel => 'Rotación';

  @override
  String get stampPixelModeLabel => 'Modo píxel';

  @override
  String get stampPixelModeHint =>
      'Se dibuja con estilo pixel art (mosaico + menos colores)';

  @override
  String get stampDensityLabel => 'Densidad';

  @override
  String get stampScatterLabel => 'Dispersión';

  @override
  String get stampChangeImageButton => 'Cambiar imagen del sello';

  @override
  String get themeSettingsTitle => 'Tema y apariencia';

  @override
  String get themeColorCustomizeSection => 'Personalización de colores';

  @override
  String get themeColorAccent => 'Color de acento';

  @override
  String get themeColorText => 'Color del texto general';

  @override
  String get themeColorButtonText =>
      'Color del texto y los iconos sobre fondos de color';

  @override
  String get themeAdvancedColors => 'Ajustes avanzados de color';

  @override
  String get themeAdvancedColorsHint =>
      'Los colores que coinciden con un color básico cambian junto con él. También puedes ajustarlos por separado.';

  @override
  String get themeColorMenuText => 'Color del texto de menús y barra superior';

  @override
  String get themeColorSelectionText =>
      'Color del texto y los iconos seleccionados';

  @override
  String get themeColorPanelBg => 'Color de fondo del panel';

  @override
  String get themeColorMenuBg => 'Color de fondo del menú';

  @override
  String get themeColorSelection => 'Color de selección';

  @override
  String get themeColorUpdateMark => 'Color de la marca de actualización';

  @override
  String get themeColorUpdateMarkHint =>
      'Se usa en las marcas de actualización y en los avisos que requieren tu atención.';

  @override
  String get themeColorWarning => 'Color de advertencia';

  @override
  String get themeColorWarningHint =>
      'Se usa en acciones que no se pueden deshacer, como eliminar, y en avisos cuando algo no se pudo guardar.';

  @override
  String get themeResetConfirmTitle => '¿Restablecer los colores del tema?';

  @override
  String get themeResetConfirmAction => 'Restablecer';

  @override
  String get themeUnreadableResetButton =>
      'Volver a los colores predeterminados';

  @override
  String get themeUnreadableResetDone =>
      'El tema ha vuelto a los colores predeterminados.';

  @override
  String get themePresetSection => 'Temas';

  @override
  String get themePresetInUseLabel => 'En uso';

  @override
  String themePresetDuplicateName(String name) {
    return '$name (copia)';
  }

  @override
  String get themeDuplicateAction => 'Duplicar';

  @override
  String themeAdoptColorsSnackbar(String name) {
    return 'Se han aplicado los colores de «$name» a tus colores actuales. Al editarlos no cambiará el tema original.';
  }

  @override
  String themeEditPresetSnackbar(String name) {
    return 'Ahora editas «$name». Los cambios en Personalizar color se guardan en este tema.';
  }

  @override
  String get themeExportMenuItem => 'Exportar (.niatheme)';

  @override
  String themeExportFailedSnackbar(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String get themeImportSuccessSnackbar => 'Archivo .niatheme importado';

  @override
  String get themeImportInvalidFile =>
      'El archivo no es un tema o está dañado.';

  @override
  String get themeImportMissingColors =>
      'Al tema le faltan colores o ajustes obligatorios, o su formato no es válido.';

  @override
  String get themeImportLowContrast =>
      'El tema importado tiene poco contraste. Se añadió a la lista y los colores actuales siguen activos.';

  @override
  String get themeImportReadFailed => 'No se pudo leer el archivo del tema.';

  @override
  String get themeSaveAsNewButton => 'Guardar ajustes actuales como nuevo tema';

  @override
  String get themeImportButton => 'Importar .niatheme';

  @override
  String get themePresetNameDialogTitle => 'Nombre del tema';

  @override
  String get themeDefaultPresetName => 'Mi tema';

  @override
  String get onionSkinTitle => 'Papel cebolla';

  @override
  String get onionSkinPrevFrame => 'Fotograma anterior';

  @override
  String get onionSkinNextFrame => 'Fotograma siguiente';

  @override
  String get onionSkinFrameInterval => 'Intervalo de fotogramas';

  @override
  String get onionSkinFadeByDistance => 'Más oscuro cuanto más cerca';

  @override
  String get onionSkinColorPickerTitle => 'Elegir un color';

  @override
  String get onionSkinOnFixed => 'Activado (fijo)';

  @override
  String get onionSkinFrameCount => 'Número de fotogramas';

  @override
  String onionSkinFrameCountFixed(int count) {
    return '$count fotograma(s) (fijo)';
  }

  @override
  String get onionSkinColorLabel => 'Color';

  @override
  String get onionSkinOpacityLabel => 'Opacidad';

  @override
  String get onionSkinMoreColors => 'Más colores';

  @override
  String get onionSkinFrameCountHint =>
      'Para cambiar el número de fotogramas, elige la calidad «Personalizada» en los ajustes de Rendimiento.';

  @override
  String get exportScreenTitle => 'Exportar';

  @override
  String get exportPresetSection => 'Preajuste';

  @override
  String get exportPresetStandard => 'Estándar';

  @override
  String get exportPresetHighQuality => 'Alta calidad';

  @override
  String get exportPresetCustom => 'Personalizado';

  @override
  String get exportAdvancedSettings => 'Ajustes avanzados';

  @override
  String get exportFpsLabel => 'FPS';

  @override
  String exportFpsDiffersNote(int source, int output) {
    return 'La obra va a $source fps. Al exportar a $output fps se mantiene la duración repitiendo u omitiendo fotogramas (la vista previa se reproduce a $source fps).';
  }

  @override
  String exportUseWorkFps(int fps) {
    return 'Usar los $fps fps de la obra';
  }

  @override
  String exportPreviewAtFps(int fps) {
    return 'Ver la vista previa a $fps fps en la línea de tiempo';
  }

  @override
  String get exportFormatSection => 'Formato';

  @override
  String get exportRangeSection => 'Qué exportar';

  @override
  String get exportRangeAllScenes => 'Todas las escenas';

  @override
  String get exportSizeQualitySection => 'Tamaño y calidad';

  @override
  String get exportQualitySmall => 'Archivo más pequeño';

  @override
  String get exportQualityHigh => 'Imagen más nítida';

  @override
  String get exportSequenceButton =>
      'Exportar los fotogramas como imágenes numeradas (PNG)';

  @override
  String exportSequenceFolderName(String name) {
    return '$name (fotogramas)';
  }

  @override
  String exportSequenceDone(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se exportaron $count imágenes numeradas',
      one: 'Se exportó 1 imagen numerada',
    );
    return '$_temp0 (en «$folder», en Obras).';
  }

  @override
  String get exportFormatMp4 => 'MP4';

  @override
  String get exportFormatMp4Subtitle =>
      'Publica o comparte un vídeo terminado.';

  @override
  String get exportFormatGif => 'GIF';

  @override
  String get exportFormatGifSubtitle =>
      'Repite una animación corta sin sonido.';

  @override
  String get exportFormatWebmSubtitle =>
      'Superpón la animación a otro vídeo con un fondo transparente.';

  @override
  String get exportFormatAvi => 'AVI';

  @override
  String get exportFormatAviSubtitle =>
      'Para editores que admiten AVI con Motion JPEG. El fondo es opaco.';

  @override
  String get exportStartButton => 'Iniciar exportación';

  @override
  String get timelineHideEndCard => 'Ocultar la marca final';

  @override
  String get timelineShowEndCard => 'Mostrar la marca final';

  @override
  String get exportCurrentConditions => 'Exportar con estas condiciones';

  @override
  String get exportRetryBenefits => 'Volver a comprobar';

  @override
  String get exportBenefitsUnavailable =>
      'No se han podido verificar las ventajas. Reintenta o exporta con las condiciones que se muestran.';

  @override
  String get exportBenefitsChecking => 'Comprobando ventajas…';

  @override
  String get exportFirst90Seconds => 'Exportar los primeros 90 segundos';

  @override
  String get premiumBannerFullExportTitle => 'Exportar el proyecto completo';

  @override
  String get premiumBannerEndCardBody =>
      'La suscripción Premium o la ventaja de edición de la marca final permite mostrar u ocultar la marca final oficial y el logo de la esquina de los GIF. Los vídeos del proceso usan el mismo ajuste.';

  @override
  String get premiumBannerWatermarkBody =>
      'Añade y edita tu propia marca de agua con la suscripción Premium o la ventaja de marca de agua.';

  @override
  String get premiumBannerToneCurveBody =>
      'Ajusta el brillo y el color con Curva de tonos en los filtros de dibujo y de efecto usando la suscripción Premium o la ventaja de Curva de tonos.';

  @override
  String get premiumBannerLevelsBody =>
      'Ajusta la gama tonal con Niveles en los filtros de dibujo y de efecto usando la suscripción Premium o la ventaja de Niveles.';

  @override
  String get premiumBannerAutomationBody =>
      'Crea, edita y ejecuta automatizaciones con la suscripción Premium o la ventaja de automatización.';

  @override
  String get premiumBannerMembershipDetails =>
      'Más información sobre la suscripción Premium';

  @override
  String get premiumBannerBenefitDetails =>
      'Más información sobre las ventajas';

  @override
  String get premiumPackHalfPrice =>
      'Paquete completo por la mitad del total individual';

  @override
  String get premiumPackPriceBasis =>
      'Comparado con canjear cada ventaja por separado durante el mismo periodo.';

  @override
  String get exportKeepsPlaybackTime =>
      'Cambiar los FPS de exportación conserva el tiempo de reproducción.';

  @override
  String get exportLongProjectNote =>
      'Para exportar por completo un proyecto de más de 90 segundos necesitas Premium o la ventaja de duración ampliada. Puedes exportar los primeros 90 segundos.';

  @override
  String exportOutputWithoutEndCard(String duration) {
    return 'Vídeo principal $duration (sin marca final)';
  }

  @override
  String exportOutputWithEndCard(String duration) {
    return 'Vídeo principal $duration + marca final de NIARIM (5 segundos)';
  }

  @override
  String exportOutputWithCornerLogo(String duration) {
    return 'Vídeo principal $duration (logo de NIARIM en una esquina)';
  }

  @override
  String get exportProjectNotFoundError => 'No se encontró el proyecto';

  @override
  String get exportFailedTitle => 'No se pudo exportar';

  @override
  String exportFailedError(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String get exportInProgressTitle => 'Exportando';

  @override
  String get exportGifEncoding => 'Codificando GIF…';

  @override
  String get exportStageFrames => 'Dibujando fotogramas…';

  @override
  String get exportStageMixingAudio => 'Mezclando el audio…';

  @override
  String get exportStageEncodingVideo => 'Codificando el vídeo…';

  @override
  String get exportGifSizeWarningTitle => 'Este GIF ocupará mucho';

  @override
  String exportGifSizeWarning(String size) {
    return 'Los GIF ocupan mucho; con estos ajustes este ocupará unos $size. Un tamaño o una velocidad menores lo reducen.';
  }

  @override
  String get exportNoFrames =>
      'No hay fotogramas para exportar. Añade uno primero.';

  @override
  String get exportPostToPlaza => 'Publicar en la plaza';

  @override
  String get projectSaveFailedNotice =>
      'No se pudo guardar tu obra. Comprueba el espacio libre del dispositivo.';

  @override
  String get projectSaveFailedNoSpace =>
      'No hay espacio libre suficiente para guardar tu obra. Elimina archivos que ya no necesites.';

  @override
  String get canvasEditMenuExportSubtitle => 'Exportar como MP4, GIF y más';

  @override
  String get exportCancelledSnackbar => 'Exportación cancelada';

  @override
  String get exportCancelHint =>
      'Finalizando el proceso; la cancelación se aplicará al terminar';

  @override
  String get exportOutdatedAutofillTitle =>
      'El relleno automático no está actualizado';

  @override
  String get exportOutdatedAutofillBody =>
      'Hay capas de relleno automático sin actualizar. ¿Exportar de todos modos?';

  @override
  String get exportContinueButton => 'Continuar';

  @override
  String get exportCompleteTitle => 'Exportación completa';

  @override
  String exportCompleteFramesBody(int count) {
    return 'Se exportaron $count fotograma(s).';
  }

  @override
  String exportSoundsLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'No se pudieron incluir $count sonidos en la exportación (faltan sus archivos de material o no se pueden leer). El vídeo se exportó sin ellos.',
      one:
          'No se pudo incluir $count sonido en la exportación (falta su archivo de material o no se puede leer). El vídeo se exportó sin él.',
    );
    return '$_temp0';
  }

  @override
  String exportVideosLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'No se pudieron mostrar $count vídeos en la exportación (faltan sus archivos de material o no se pueden leer). No se dibujó nada en su lugar.',
      one:
          'No se pudo mostrar $count vídeo en la exportación (falta su archivo de material o no se puede leer). No se dibujó nada en su lugar.',
    );
    return '$_temp0';
  }

  @override
  String get exportSaveLocationHint =>
      'Busca el archivo por el nombre del proyecto en Obras, en la pantalla de inicio. Elige Compartir para guardarlo en Fotos o abrirlo en otra aplicación.';

  @override
  String get exportOpenWorks => 'Abrir Obras';

  @override
  String get exportBackToProjectsButton => 'Volver a proyectos';

  @override
  String get exportBackToTimelineButton => 'Volver a la línea de tiempo';

  @override
  String get exportAnotherButton => 'Exportar de nuevo';

  @override
  String get newProjectScreenTitle => 'Nuevo proyecto';

  @override
  String get newProjectDefaultName => 'Nuevo proyecto';

  @override
  String get newProjectNameLabel => 'Nombre del proyecto';

  @override
  String get newProjectSizeLabel => 'Tamaño';

  @override
  String get newProjectPresetFullHd =>
      'Full HD (16:9, para YouTube y otros vídeos horizontales)';

  @override
  String get newProjectPresetHd => 'HD (16:9, versión ligera)';

  @override
  String get newProjectPresetSquare =>
      '1:1 Cuadrado (para publicaciones de Twitter/Instagram)';

  @override
  String get newProjectPresetVertical =>
      '9:16 Vertical (para YouTube Shorts/Reels/Historias)';

  @override
  String get newProjectPresetPortrait =>
      '4:5 Retrato (para publicaciones del feed de Instagram)';

  @override
  String get newProjectPresetAnalog =>
      '4:3 (relación de aspecto de emisión analógica clásica)';

  @override
  String get newProjectPresetQvga => 'QVGA (4:3, tamaño pequeño)';

  @override
  String get newProjectPresetLight => 'Ligero (4:3, tamaño mínimo)';

  @override
  String get newProjectCustomSize => 'Personalizado';

  @override
  String get newProjectMaxEdgeHint =>
      'El lado más largo se puede definir hasta 1920 px';

  @override
  String get newProjectWidthLabel => 'Ancho (px)';

  @override
  String get newProjectHeightLabel => 'Alto (px)';

  @override
  String get newProjectWidthShort => 'Ancho';

  @override
  String get newProjectHeightShort => 'Alto';

  @override
  String get newProjectSizePresetManageButton => 'Ajustes de tamaño';

  @override
  String get newProjectSaveCustomSizeButton => 'Guardar este tamaño';

  @override
  String get newProjectSaveCustomSizeDialogTitle =>
      'Introduce un nombre para este tamaño';

  @override
  String get newProjectSaveCustomSizeNameLabel => 'Nombre del tamaño';

  @override
  String get newProjectSaveCustomSizeSavedSnackbar => 'Tamaño guardado';

  @override
  String get canvasSizePresetManageScreenTitle => 'Ajustes de tamaño';

  @override
  String get canvasSizePresetEmpty => 'Todavía no hay tamaños guardados';

  @override
  String get canvasSizePresetEmptyHint =>
      'Especifica un tamaño personalizado en la pantalla de nuevo proyecto y toca «Guardar este tamaño» para añadirlo';

  @override
  String get canvasSizePresetEditDialogTitle => 'Editar tamaño';

  @override
  String newProjectDurationLabel(String max) {
    return 'Duración (máx. $max)';
  }

  @override
  String newProjectDurationLabelWithPremiumHint(String max) {
    return 'Duración (máx. $max; hasta 2 horas con Premium o la ventaja de duración ampliada)';
  }

  @override
  String newProjectDurationSeconds(int n) {
    return '$n s';
  }

  @override
  String get newProjectDurationUnit => 's';

  @override
  String newProjectDurationHms(int h, int m, int s) {
    return '$h h $m min $s s';
  }

  @override
  String newProjectDurationHm(int h, int m) {
    return '$h h $m min';
  }

  @override
  String newProjectDurationH(int h) {
    return '$h h';
  }

  @override
  String newProjectDurationMs(int m, int s) {
    return '$m min $s s';
  }

  @override
  String newProjectDurationM(int m) {
    return '$m min';
  }

  @override
  String get newProjectBackgroundColorLabel => 'Color de fondo';

  @override
  String get newProjectDrawingAreaTitle => 'Ampliar el área de dibujo';

  @override
  String get newProjectDrawingAreaSubtitle =>
      'Añade una zona en la que dibujar fuera del marco de exportación';

  @override
  String get newProjectScaleLabel => 'Escala';

  @override
  String newProjectScaleValue(String value) {
    return '$value×';
  }

  @override
  String newProjectDrawableAreaInfo(String width, String scale, String result) {
    return 'Área dibujable: $width×$scale = $result';
  }

  @override
  String newProjectTotalFrames(int count) {
    return 'Total de fotogramas: $count';
  }

  @override
  String newProjectExportSizeInfo(String size) {
    return 'Tamaño de exportación: $size';
  }

  @override
  String newProjectDrawingAreaInfo(String size) {
    return 'Área de dibujo: $size';
  }

  @override
  String get colorPickerTitle => 'Selección de color';

  @override
  String get colorPickerWheelTab => 'Rueda de color';

  @override
  String get colorPickerSlidersTab => 'Deslizadores';

  @override
  String get colorPickerOpacityLabel => 'Opacidad';

  @override
  String get colorPickerHexCopiedSnackbar => 'Código HEX copiado';

  @override
  String get colorPickerRecentColorsLabel => 'Colores recientes';

  @override
  String get colorPickerRecentColorsEmpty => 'Todavía no hay ninguno';

  @override
  String get colorPickerPaletteLabel => 'Paleta';

  @override
  String get colorPickerNewPaletteTooltip => 'Nueva paleta';

  @override
  String get colorPickerManagePaletteTooltip => 'Gestionar paleta';

  @override
  String get colorPickerPaletteEmptyHint =>
      'Aún no hay colores. Toca «+» para añadir el color actual.';

  @override
  String get colorPickerPaletteLongPressHint => 'Mantén pulsado para eliminar';

  @override
  String get colorPickerAddCurrentColorButton =>
      'Añadir el color actual a la paleta';

  @override
  String get colorPickerPaletteNameLabel => 'Nombre de la paleta';

  @override
  String get colorPickerDefaultPaletteName => 'Mi paleta';

  @override
  String get colorPickerFavoriteAdd => 'Añadir a favoritos';

  @override
  String get colorPickerFavoriteRemove => 'Quitar de favoritos';

  @override
  String get penSubToolTabBrush => 'Pincel';

  @override
  String get penSubToolTabTone => 'Trama';

  @override
  String get penSubToolTabStamp => 'Sello';

  @override
  String get penSubToolTabLassoFill => 'Relleno con lazo';

  @override
  String get penSubToolToneTooltipMessage =>
      'Elige una trama para pintar patrones de trama con el bote de pintura o la pluma.';

  @override
  String get penSubToolStampTooltipMessage =>
      'Coloca sellos de forma fija. Mantén pulsado para ajustar la rotación, la densidad y más.';

  @override
  String penSubToolBrushSizeOpacity(int size, int opacity) {
    return '${size}px · $opacity%';
  }

  @override
  String get brushSearchHint => 'Buscar por nombre de pincel';

  @override
  String get brushEmpty => 'No hay pinceles';

  @override
  String get brushCreateDialogTitle => 'Pincel personalizado';

  @override
  String brushExportFailedSnackbar(String error) {
    return 'Error al exportar el pincel: $error';
  }

  @override
  String get brushSettingsSizeLabel => 'Tamaño';

  @override
  String get brushSettingsOpacityLabel => 'Opacidad';

  @override
  String get brushSettingsSpacingLabel => 'Espaciado';

  @override
  String get brushSettingsBlurRadiusLabel => 'Radio de desenfoque';

  @override
  String get brushSettingsPixelModeTitle => 'Modo píxel';

  @override
  String get brushSettingsFadeModeTitle => 'Desvanecido';

  @override
  String get brushSettingsFadeOff => 'Desactivado';

  @override
  String get brushSettingsFadeWeak => 'Débil';

  @override
  String get brushSettingsFadeMedium => 'Medio';

  @override
  String get brushSettingsFadeStrong => 'Fuerte';

  @override
  String get brushSettingsFadeCustom => 'Personalizado';

  @override
  String get brushSettingsFadeStartValueLabel => 'Valor inicial (%)';

  @override
  String get brushSettingsFadeEndValueLabel => 'Valor final (%)';

  @override
  String get brushSettingsFadeDistanceLabel => 'Distancia (px)';

  @override
  String get brushSettingsTaperModeTitle => 'Afinado';

  @override
  String get brushSettingsTaperStartValueLabel => 'Grosor de entrada (%)';

  @override
  String get brushSettingsTaperStartDistanceLabel =>
      'Distancia de entrada (px)';

  @override
  String get brushSettingsTaperEndValueLabel => 'Grosor de salida (%)';

  @override
  String get brushSettingsTaperEndDistanceLabel => 'Distancia de salida (px)';

  @override
  String get brushSettingsStrokeDecayTitle => 'Atenuación del trazo';

  @override
  String get brushSettingsStrokeDecaySubtitle =>
      'La opacidad disminuye cuanto más tiempo dibujas';

  @override
  String get brushSettingsMixingTitle => 'Modo de mezcla';

  @override
  String get brushSettingsMixingOff => 'Digital';

  @override
  String get brushSettingsMixingOil => 'Mezcla estilo óleo';

  @override
  String get brushSettingsMixingWatercolor => 'Mezcla estilo acuarela';

  @override
  String get brushSettingsMixingBrightnessCorrection =>
      'Corrección de luminosidad';

  @override
  String get brushSettingsMixingAmount => 'Grado de mezcla';

  @override
  String get brushSettingsMixingStretch => 'Arrastre del color';

  @override
  String get brushSettingsMixingWater => 'Cantidad de agua';

  @override
  String get brushSettingsMixingPigment => 'Cantidad de pigmento';

  @override
  String get brushSettingsMixingBleed => 'Difusión';

  @override
  String get brushSettingsMixingTexture => 'Textura';

  @override
  String get brushSettingsMixingSoftEdge => 'Borde suave';

  @override
  String get brushSettingsMixingOilHint =>
      'Se mezcla con los colores de debajo como la pintura y arrastra el color recogido a lo largo del trazo.';

  @override
  String get brushSettingsMixingWatercolorHint =>
      'Pinta con el color elegido; sobre otra pintura se superpone como pintura transparente y se mezcla con ella. Al levantar el lápiz, la aguada se seca y se difunde más allá del pincel. Con más agua queda más clara y translúcida, se funde con los colores de debajo y se extiende más. Con menos agua el trazo queda nítido, se mezcla poco y apenas se extiende. Para que el color se acumule en el borde, aplica el filtro de dibujo Borde de acuarela.';

  @override
  String get projectDetailNotFoundTitle => 'Proyecto';

  @override
  String get projectDetailNotFoundBody => 'No se encontró el proyecto';

  @override
  String get projectDetailFirstFrameTooltip => 'Primer fotograma';

  @override
  String get projectDetailPrevFrameTooltip => 'Retroceder 1 fotograma';

  @override
  String get projectDetailPauseTooltip => 'Pausar';

  @override
  String get projectDetailPlayTooltip => 'Reproducir';

  @override
  String get projectDetailNextFrameTooltip => 'Avanzar 1 fotograma';

  @override
  String get projectDetailLastFrameTooltip => 'Último fotograma';

  @override
  String get projectDetailFullscreenTooltip =>
      'Mostrar vista previa a pantalla completa';

  @override
  String get projectDetailFullscreenCloseTooltip =>
      'Cerrar vista previa a pantalla completa';

  @override
  String get projectDetailStartEditButton => 'Empezar a editar';

  @override
  String get projectDetailTagsQuickAction => 'Etiquetas';

  @override
  String get projectDetailShareQuickAction => 'Compartir';

  @override
  String get projectDetailFavoriteRegistered => 'En favoritos';

  @override
  String get projectDetailFavoriteUnregistered => 'Sin añadir a favoritos';

  @override
  String get projectDetailInfoSectionTitle => 'Información del proyecto';

  @override
  String get projectDetailInfoExportSize => 'Tamaño de exportación';

  @override
  String get projectDetailInfoDrawingArea => 'Área de dibujo';

  @override
  String projectDetailInfoDrawingAreaValue(String size, String scale) {
    return '$size  ($scale)';
  }

  @override
  String get projectDetailInfoTotalFrames => 'Total de fotogramas';

  @override
  String get projectDetailInfoWorkTime => 'Tiempo de trabajo';

  @override
  String get projectDetailInfoLastSaved => 'Último guardado';

  @override
  String get projectDetailInfoSize => 'Tamaño';

  @override
  String get projectDetailAddTagHint => 'Añadir etiqueta';

  @override
  String projectDetailNiashareFailedSnackbar(String error) {
    return 'Error al crear el .niashare: $error';
  }

  @override
  String projectNiashareSavedNotShared(String reason) {
    return 'El archivo compartido se creó y se guardó en «Creados por mí», en Compartidos. $reason';
  }

  @override
  String get projectDetailTrashMenuItem => 'Mover a la papelera';

  @override
  String get commonOff => 'Desactivado';

  @override
  String get perfSettingsScreenTitle => 'Ajustes de rendimiento';

  @override
  String get perfSettingsQualitySection => 'Ajustes de calidad';

  @override
  String get perfSettingsQualityLow => 'Baja';

  @override
  String get perfSettingsQualityMedium => 'Media';

  @override
  String get perfSettingsQualityHigh => 'Alta';

  @override
  String get perfSettingsQualityCustom => 'Personalizada';

  @override
  String get perfSettingsQualityDescLow =>
      'Para un dispositivo en el que quieras aligerar el rendimiento (1 fotograma de papel cebolla en cada dirección, 5 ranuras de guardado)';

  @override
  String get perfSettingsQualityDescMedium =>
      'Para un dispositivo habitual (3 fotogramas de papel cebolla en cada dirección, 10 ranuras de guardado)';

  @override
  String get perfSettingsQualityDescHigh =>
      'Para un dispositivo con margen de rendimiento (5 fotogramas de papel cebolla en cada dirección, guardado en árbol)';

  @override
  String get perfSettingsQualityDescCustom =>
      'Configura cada elemento por separado';

  @override
  String get perfSettingsCapacitySection =>
      'Ajustes de almacenamiento y rendimiento';

  @override
  String get perfSettingsUndoLimitTitle => 'Pasos de deshacer';

  @override
  String get perfSettingsUndoLimitSubtitle =>
      'Cuantos más haya, más memoria se consume';

  @override
  String perfSettingsUndoLimitValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n pasos',
      one: '$n paso',
    );
    return '$_temp0';
  }

  @override
  String get perfSettingsTrashAutoDeleteTitle =>
      'Eliminación automática de la papelera';

  @override
  String get perfSettingsTrashAutoDeleteSubtitle =>
      'Tiempo de conservación de proyectos y archivos en la papelera';

  @override
  String perfSettingsTrashApplyConfirm(int count) {
    return 'Al aplicar este ajuste, se eliminarán de forma permanente $count elementos caducados de la papelera.';
  }

  @override
  String perfSettingsTrashApplied(int count) {
    return 'Se eliminaron de forma permanente $count elementos caducados de la papelera.';
  }

  @override
  String homeTrashDaysUntilPermanentDelete(int days) {
    return 'Eliminación automática en $days d';
  }

  @override
  String get perfSettingsTrashAutoDeleteOff => 'Desactivada';

  @override
  String perfSettingsTrashAutoDeleteValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n días',
      one: '$n día',
    );
    return '$_temp0';
  }

  @override
  String get perfSettingsCurrentSettingsSection => 'Ajustes actuales';

  @override
  String get perfSettingsTiltLabel => 'Detección de inclinación';

  @override
  String get perfSettingsTiltOn => 'Activada';

  @override
  String get perfSettingsTiltOff => 'Desactivada';

  @override
  String get perfSettingsOnionPrevLabel => 'Papel cebolla (anterior)';

  @override
  String get perfSettingsOnionNextLabel => 'Papel cebolla (siguiente)';

  @override
  String perfSettingsOnionFrameCountValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n fotogramas',
      one: '$n fotograma',
    );
    return '$_temp0';
  }

  @override
  String get perfSettingsSaveModeLabel => 'Modo de guardado';

  @override
  String get perfSettingsSlotCountLabel => 'Número de ranuras';

  @override
  String perfSettingsSlotCountValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ranuras',
      one: '$n ranura',
    );
    return '$_temp0';
  }

  @override
  String get perfSettingsResetButton => 'Restablecer valores predeterminados';

  @override
  String get perfSettingsCopyPresetButton => 'Copiar desde un preajuste';

  @override
  String get perfSettingsTiltSwitchTitle =>
      'Aplicar la inclinación del lápiz al pincel';

  @override
  String get perfSettingsShowPrevOnionTitle => 'Mostrar fotograma anterior';

  @override
  String get perfSettingsOnionCountPrevLabel =>
      'Número de fotogramas de papel cebolla (anterior)';

  @override
  String get perfSettingsShowNextOnionTitle => 'Mostrar fotograma siguiente';

  @override
  String get perfSettingsOnionCountNextLabel =>
      'Número de fotogramas de papel cebolla (siguiente)';

  @override
  String get perfSettingsSaveModeSlot => 'Por ranuras';

  @override
  String get perfSettingsSaveModeTree => 'Por árbol';

  @override
  String get perfSettingsResetDialogTitle =>
      '¿Restablecer los ajustes de calidad personalizados a los valores predeterminados?';

  @override
  String perfSettingsResetDialogBody(String preset) {
    return 'El valor predeterminado corresponde al ajuste «$preset» que se determinó automáticamente según el rendimiento del dispositivo en el primer inicio.';
  }

  @override
  String get perfSettingsResetConfirmButton => 'Restablecer';

  @override
  String get perfSettingsCopyPresetDialogTitle =>
      'Elige un preajuste para copiar';

  @override
  String get perfSettingsCopyPresetDialogBody =>
      'Elige un preajuste para copiar en tus ajustes personalizados.';

  @override
  String get perfSettingsCopyDescLow =>
      'Muestra 1 fotograma en cada dirección · ligero';

  @override
  String get perfSettingsCopyDescMedium =>
      'Muestra 3 fotogramas en cada dirección · estándar';

  @override
  String get perfSettingsCopyDescHigh =>
      'Muestra 5 fotogramas en cada dirección · alta calidad';

  @override
  String get filterPanelTitle => 'Filtro';

  @override
  String filterPanelTitleBulk(int count) {
    return 'Filtro (aplicando a $count fotogramas)';
  }

  @override
  String get filterSearchClear => 'Borrar búsqueda';

  @override
  String get filterSearchHint => 'Buscar filtros';

  @override
  String get filterNameGaussianBlur => 'Desenfoque gaussiano';

  @override
  String get filterNameLensBlur => 'Desenfoque de lente';

  @override
  String get filterNameAnimeStyle => 'Estilo anime';

  @override
  String get filterNameOutline => 'Contorno';

  @override
  String get filterNameInvert => 'Invertir colores';

  @override
  String get filterNameToneCurve => 'Curva de tonos';

  @override
  String get filterNameLevels => 'Niveles';

  @override
  String get filterNameSharpen => 'Enfoque';

  @override
  String get filterNameUnsharpMask => 'Máscara de enfoque';

  @override
  String get filterSharpenStrength => 'Intensidad de enfoque';

  @override
  String get filterUnsharpAmount => 'Intensidad';

  @override
  String get filterNameVignette => 'Viñeta';

  @override
  String get filterVignetteRange => 'Alcance';

  @override
  String get filterVignetteDensity => 'Intensidad';

  @override
  String get filterVignetteHint =>
      'Alcance: hasta dónde llega el sombreado desde las esquinas hacia el centro. Intensidad: lo oscuras que quedan las esquinas.';

  @override
  String get filterVignetteColor => 'Color de viñeta';

  @override
  String get filterNameNoise => 'Grano de película';

  @override
  String get filterNoiseStrength => 'Intensidad del grano';

  @override
  String get filterNameRetroAnime => 'Anime retro';

  @override
  String get filterNameCrt => 'Tubo de rayos catódicos';

  @override
  String get filterRetroStrength => 'Intensidad';

  @override
  String get filterCrtScreenStrength => 'Líneas de barrido y fósforo';

  @override
  String get filterCrtAberration => 'Desajuste de color';

  @override
  String get filterCrtBleed => 'Sangrado del haz';

  @override
  String filterOutlineLayerNameSuffix(String name) {
    return '$name (Contorno)';
  }

  @override
  String get filterStrengthBlurRadius => 'Intensidad (radio de desenfoque)';

  @override
  String get filterColorLevels => 'Número de colores';

  @override
  String get filterEdgeStrength => 'Oscuridad de línea';

  @override
  String get filterAnimeBorderWidth => 'Grosor del borde';

  @override
  String get filterAnimeBorderThreshold => 'Umbral de diferencia de color';

  @override
  String get filterAnimeBorderHint =>
      'Se traza una línea por el lado más oscuro de cada borde donde los colores difieren al menos este umbral. Con grosor 0 no se traza ninguna.';

  @override
  String get filterOutlineColor => 'Color del contorno';

  @override
  String get filterOutlineWidth => 'Grosor del contorno';

  @override
  String get filterOutlineErosion =>
      'Alcance hacia dentro (0 = solo fuera del borde original)';

  @override
  String get filterToneCurveLinear => 'Estándar';

  @override
  String get filterToneCurveBrighten => 'Aclarar';

  @override
  String get filterToneCurveDarken => 'Oscurecer';

  @override
  String get filterToneCurveHighContrast => 'Contraste alto';

  @override
  String get filterToneCurveLowContrast => 'Contraste bajo';

  @override
  String get filterToneCurveInvert => 'Invertir';

  @override
  String get filterToneCurveHint =>
      'Toca una zona vacía de la curva para añadir un punto, arrastra un punto para moverlo y mantén pulsado cualquier punto salvo los dos extremos para eliminarlo. R, G y B son curvas para cada color y se aplican después de la curva RGB.';

  @override
  String get filterToneCurveResetChannel => 'Restablecer canal';

  @override
  String get filterLevelsInputBlack => 'Entrada: Negro';

  @override
  String get filterLevelsInputWhite => 'Entrada: Blanco';

  @override
  String get filterLevelsGamma => 'Gamma';

  @override
  String get filterLevelsOutputBlack => 'Salida: Negro';

  @override
  String get filterLevelsOutputWhite => 'Salida: Blanco';

  @override
  String get filterLevelsHint =>
      'R, G y B ajustan cada color por separado, después de los ajustes RGB. La gamma cambia los tonos medios (por encima de 1 aclara, por debajo oscurece).';

  @override
  String get filterApplied => 'Filtro aplicado';

  @override
  String get filterApplyButton => 'Aplicar';

  @override
  String filterApplyBulkButton(int count) {
    return 'Aplicar a $count fotogramas';
  }

  @override
  String get filterEmpty => 'No hay filtros';

  @override
  String get filterNoMatch => 'Ningún filtro coincide';

  @override
  String get filterShowAll => 'Mostrar todo';

  @override
  String get filterReorder => 'Reordenar';

  @override
  String get filterReorderDone => 'Terminar de reordenar';

  @override
  String get filterReorderReset => 'Volver al orden inicial';

  @override
  String get filterReorderHint =>
      'Arrastra el asa a la derecha de una fila para reordenar.';

  @override
  String get filterApplyingTitle => 'Aplicando filtro';

  @override
  String filterApplyingSubtitle(String name, int count) {
    return '$name　$count fotogramas';
  }

  @override
  String get projectListNewFolderTitle => 'Nueva carpeta';

  @override
  String get projectListFolderHint =>
      'También puedes usarlo para agrupar varios episodios o una serie de la misma obra';

  @override
  String get projectListEmptyTitle => 'No hay proyectos';

  @override
  String get projectListEmptyHint => 'Toca + para crear uno nuevo';

  @override
  String get projectListOpenAction => 'Abrir';

  @override
  String get projectListCreateShareAction => 'Crear .niashare';

  @override
  String get projectListEditFolderAction => 'Editar nombre y color';

  @override
  String get projectListDeleteFolderConfirmTitle => '¿Eliminar esta carpeta?';

  @override
  String get projectListFolderRootOption => 'Sin carpeta (raíz)';

  @override
  String get projectListEditFolderTooltip => 'Editar carpeta';

  @override
  String get projectListCreateFolderAction => 'Crear nueva carpeta';

  @override
  String get projectListFolderColorLabel => 'Color de la carpeta';

  @override
  String get projectListMaterialIncludeTitle => 'Incluir materiales';

  @override
  String get projectListMaterialIncludeHint =>
      'Si no se incluyen, el destinatario verá una advertencia de materiales faltantes.';

  @override
  String get projectListMaterialImage => 'Imágenes';

  @override
  String get projectListMaterialVideo => 'Vídeos';

  @override
  String get projectListMaterialAudio => 'Audio';

  @override
  String get projectListShareFontNamesHint =>
      'Solo se comparten los nombres de las fuentes añadidas que usa este proyecto. Instálalas por separado en el dispositivo receptor.';

  @override
  String get projectListIncludeAutofillPresets =>
      'Incluir ajustes de relleno automático';

  @override
  String projectListIncludeAutofillPresetsHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'También envía los $count ajustes de relleno automático que usa este proyecto. Quien lo reciba puede elegir los colores y ejecutar el relleno automático sin volver a asignar las partes.',
      one:
          'También envía el ajuste de relleno automático que usa este proyecto. Quien lo reciba puede elegir los colores y ejecutar el relleno automático sin volver a asignar las partes.',
    );
    return '$_temp0';
  }

  @override
  String get blendModeNormal => 'Normal';

  @override
  String get blendModeMultiply => 'Multiplicar';

  @override
  String get blendModeScreen => 'Pantalla';

  @override
  String get blendModeOverlay => 'Superponer';

  @override
  String get blendModeAddition => 'Suma (brillo)';

  @override
  String get blendModeSubtract => 'Resta';

  @override
  String get blendModeDarken => 'Oscurecer';

  @override
  String get blendModeLighten => 'Aclarar';

  @override
  String get blendModeColorBurn => 'Subexponer color';

  @override
  String get blendModeColorDodge => 'Sobreexponer color';

  @override
  String get blendModeHardLight => 'Luz fuerte';

  @override
  String get blendModeSoftLight => 'Luz suave';

  @override
  String get blendModeDifference => 'Diferencia';

  @override
  String get blendModeHue => 'Tono';

  @override
  String get blendModeSaturation => 'Saturación';

  @override
  String get blendModeColor => 'Color';

  @override
  String get blendModeLuminosity => 'Luminosidad';

  @override
  String get blendModeLinearBurn => 'Subexposición lineal';

  @override
  String get blendModeLinearDodge => 'Sobreexposición lineal';

  @override
  String get blendModeVividLight => 'Luz intensa';

  @override
  String get blendModeLinearLight => 'Luz lineal';

  @override
  String get blendModePinLight => 'Luz puntual';

  @override
  String get blendModeHardMix => 'Mezcla definida';

  @override
  String get blendModeExclusion => 'Exclusión';

  @override
  String get blendModeDivide => 'Dividir';

  @override
  String get autofillLineColorModeSpecified => 'Color especificado';

  @override
  String get autofillLineColorModeSameAsFill => 'Igual que el relleno';

  @override
  String get autofillLineColorModeTraceAdjust =>
      'Trazado de color / mezcla con el trazo';

  @override
  String get autofillGradientTypeLinear => 'Lineal';

  @override
  String get autofillGradientTypeRadialCenterOut => 'Radial: centro → exterior';

  @override
  String get autofillGradientTypeRadialOutCenter => 'Radial: exterior → centro';

  @override
  String get autofillSampleGray => 'Base en gris';

  @override
  String get autofillSampleLead => 'Protagonista';

  @override
  String get autofillSampleHeroine => 'Heroína';

  @override
  String get autofillSamplePartUnderpaint => 'Capa base';

  @override
  String get autofillSamplePartHair => 'Pelo';

  @override
  String get autofillSamplePartSkin => 'Piel';

  @override
  String get autofillSamplePartTop => 'Parte superior';

  @override
  String get autofillSamplePartBottom => 'Parte inferior';

  @override
  String get autofillSamplePartShoes => 'Zapatos';

  @override
  String get autofillSamplePartRibbon => 'Lazo';

  @override
  String get autofillSamplePartEyeWhite => 'Blanco del ojo';

  @override
  String get autofillSamplePartPupil => 'Pupila';

  @override
  String get autofillSamplePartIris => 'Iris';

  @override
  String get autofillSamplePartCatchlight => 'Brillo del ojo';

  @override
  String autofillSamplePartShadow(String part, int number) {
    return '$part – sombra $number';
  }

  @override
  String autofillSamplePartHighlight(String part) {
    return '$part – brillo';
  }

  @override
  String get autofillPresetScreenTitle => 'Ajustes de relleno automático';

  @override
  String get autofillPresetSearchHint => 'Buscar ajustes';

  @override
  String get autofillPresetEmptyFavorites => 'No hay ajustes favoritos';

  @override
  String get autofillPresetEmpty => 'No hay ajustes';

  @override
  String get autofillPresetEmptyHint =>
      'Toca + en la parte inferior derecha para crear uno';

  @override
  String autofillPresetPartsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count partes',
      one: '$count parte',
    );
    return '$_temp0';
  }

  @override
  String get autofillPresetNewDialogTitle => 'Nuevo';

  @override
  String get autofillPresetNameLabel => 'Nombre del ajuste';

  @override
  String get autofillPresetRenameDialogTitle => 'Renombrar ajuste';

  @override
  String autofillPresetDeleteConfirmTitle(String name) {
    return '¿Eliminar «$name»?';
  }

  @override
  String get autofillFabImportOption => 'Importar';

  @override
  String get autofillPresetExportMenuItem => 'Exportar (.niafill)';

  @override
  String autofillPresetImportSuccessSnackbar(int count) {
    return 'Se importaron $count ajuste(s)';
  }

  @override
  String autofillPresetImportFailedSnackbar(String error) {
    return 'Error al importar: $error';
  }

  @override
  String get autofillShareConflictTitle =>
      'El ajuste de relleno automático es distinto';

  @override
  String autofillShareConflictBody(String name) {
    return 'Este dispositivo ya tiene el mismo ajuste de relleno automático que «$name», el que has recibido, pero sus colores u otro contenido son distintos. Elige qué hacer.';
  }

  @override
  String get autofillShareConflictOverwrite => 'Sobrescribir y actualizar';

  @override
  String get autofillShareConflictOverwriteHint =>
      'Sustituye el ajuste de este dispositivo por el contenido recibido. Las capas de líneas conservan sus partes asignadas y, la próxima vez que ejecutes el relleno automático, se rellenarán con los colores nuevos. Las partes de este dispositivo que no estén en el ajuste recibido se conservan.';

  @override
  String get autofillShareConflictAddNew => 'Añadir como ajuste aparte';

  @override
  String get autofillShareConflictAddNewHint =>
      'Conserva tal cual el ajuste de este dispositivo y añade el contenido recibido como un ajuste nuevo.';

  @override
  String get autofillShareConflictAddNewWorkHint =>
      'Las capas de líneas del proyecto recibido usan las partes del ajuste añadido.';

  @override
  String autofillPresetExportFailedSnackbar(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String autofillPresetDuplicateName(String name) {
    return '$name (copia)';
  }

  @override
  String get autofillPartSearchHint => 'Buscar por nombre de parte';

  @override
  String autofillPartUnconfiguredBanner(int count, String names) {
    return 'Hay $count parte(s) sin configurar: $names (sin trama seleccionada)';
  }

  @override
  String autofillDeleteUsage(int projects, int layers) {
    String _temp0 = intl.Intl.pluralLogic(
      projects,
      locale: localeName,
      other: '$projects proyectos',
      one: '1 proyecto',
    );
    String _temp1 = intl.Intl.pluralLogic(
      layers,
      locale: localeName,
      other: '$layers capas de dibujo lineal',
      one: '1 capa de dibujo lineal',
    );
    return 'Afecta a $_temp0 y a $_temp1. Asigna otra parte antes de usar el relleno automático en esas capas.';
  }

  @override
  String get autofillPartEmpty => 'No hay partes\nToca + para añadir una';

  @override
  String get autofillPartToneUnselected => 'Sin trama seleccionada';

  @override
  String get autofillPartAddDialogTitle => 'Añadir parte';

  @override
  String get autofillPartNameLabel => 'Nombre de la parte';

  @override
  String get autofillPartAddButton => 'Añadir';

  @override
  String get autofillPartRenameDialogTitle => 'Renombrar parte';

  @override
  String autofillPartDetailDialogTitle(String name) {
    return 'Detalles de $name';
  }

  @override
  String get autofillPartFillColorLabel => 'Color de relleno';

  @override
  String get autofillPartSelectColorButton => 'Elegir color';

  @override
  String get autofillPartOutlineLabel => 'Contorno con color especificado';

  @override
  String get autofillPartOutlineWidthName => 'Grosor del contorno';

  @override
  String get autofillPartLineGapName =>
      'Cerrar el hueco entre líneas y relleno';

  @override
  String get autofillPartLineGapHint =>
      'Cuanto mayor es el valor, más se rellena bajo el borde suave de las líneas y menor es el hueco entre el dibujo lineal y el relleno (útil cuando el contorno o un color de línea igual al relleno hacen visible el hueco).';

  @override
  String get fillJoinOpenStrokesTitle => 'Unir líneas abiertas y rellenar';

  @override
  String get fillJoinOpenStrokesHint =>
      'Cuando el inicio y el final de un trazo no se tocan, o una línea se detiene justo antes de otra, el extremo de la línea se prolonga con su mismo ángulo y curvatura hasta chocar con una línea o con el otro extremo prolongado, y así se cierra el hueco antes de rellenar. Si los extremos prolongados no chocan con nada, el hueco se cierra con una línea recta. Las líneas alejadas entre sí no se unen. Las uniones solo sirven para decidir la zona que se rellena; las líneas que dibujaste no cambian.';

  @override
  String get lassoFillLineGapLabel => 'Cerrar el hueco entre líneas y relleno';

  @override
  String get lassoFillLineGapHint =>
      'Cuanto mayor es el valor, más se rellena bajo el borde suave de las líneas. Con 0, cualquier píxel con un poco de color cuenta como línea.';

  @override
  String get autofillEyedropperFromThumbnailButton => 'Extraer de la imagen';

  @override
  String get autofillEyedropperDialogTitle => 'Extraer un color de la imagen';

  @override
  String get autofillEyedropperDialogHint =>
      'Toca la imagen para elegir un color';

  @override
  String get autofillEyedropperPickedLabel => 'Color elegido';

  @override
  String get autofillEyedropperImageLoadFailedSnackbar =>
      'No se pudo cargar la imagen.';

  @override
  String get autofillThumbnailMenuItem => 'Configurar imagen en miniatura';

  @override
  String get autofillThumbnailLoadButton => 'Cargar imagen';

  @override
  String get autofillThumbnailDeleteButton => 'Eliminar imagen en miniatura';

  @override
  String get autofillThumbnailDeleteConfirmTitle =>
      '¿Eliminar la imagen en miniatura?';

  @override
  String get autofillThumbnailDeleteConfirmBody =>
      'Esto restaura la visualización de colores predeterminada (hasta 4 colores).';

  @override
  String get autofillThumbnailCropDialogTitle =>
      'Ajustar la imagen en miniatura';

  @override
  String get autofillThumbnailCropDialogHint =>
      'Arrastra para mover, pellizca para hacer zoom, gira con dos dedos para rotar';

  @override
  String get autofillThumbnailCropLoadFailed =>
      'No se pudo cargar la imagen. Prueba con otra.';

  @override
  String get autofillThumbnailSetSnackbar => 'Imagen en miniatura configurada';

  @override
  String get autofillPartGradientSetButton => 'Configurar degradado';

  @override
  String get autofillPartGradientEditButton => 'Editar degradado';

  @override
  String get autofillPartFillOpacityName => 'Opacidad (capa de relleno)';

  @override
  String get autofillPartLineColorLabel => 'Color del trazo';

  @override
  String get autofillPartTraceHueName => 'Tono';

  @override
  String get autofillPartTraceSaturationName => 'Saturación';

  @override
  String get autofillPartTraceLightnessName => 'Luminosidad';

  @override
  String get autofillPartLineOpacityName => 'Opacidad (capa de trazo)';

  @override
  String get autofillPartToneLabel => 'Trama';

  @override
  String get autofillPartUseToneCheckbox => 'Usar trama';

  @override
  String get autofillPartBlendModeLabel => 'Modo de fusión';

  @override
  String get autofillPartApplyButton => 'Aplicar';

  @override
  String autofillPartGradientDialogTitle(String name) {
    return 'Degradado de $name';
  }

  @override
  String get autofillPartGradientTypeLabel => 'Tipo';

  @override
  String get autofillPartGradientTypeInfo =>
      'Lineal: el color cambia siguiendo el ángulo indicado. Radial centro→exterior: los colores cambian desde el centro hacia afuera. Radial exterior→centro: al revés.';

  @override
  String get autofillPartGradientFeatherInfo =>
      'Con 0%, el límite entre colores vecinos es nítido. Con 100%, los colores se mezclan por completo y suavemente hasta el borde del color vecino.';

  @override
  String get autofillLineColorModeTraceAdjustInfo =>
      'Mantiene el color original de la línea pero ajusta ligeramente su tono, saturación y luminosidad. Úsalo cuando quieras conservar los matices del dibujo lineal en vez de rellenar las líneas con un color plano.';

  @override
  String autofillPartGradientAngleLabel(int value) {
    return 'Ángulo: $value°';
  }

  @override
  String get autofillPartGradientAngleName => 'Ángulo';

  @override
  String get autofillPartGradientColorLabel => 'Colores';

  @override
  String get autofillPartGradientAddColorButton => 'Añadir color';

  @override
  String get autofillPartGradientRemoveButton => 'Quitar degradado';

  @override
  String get autofillPartGradientFeatherName => 'Intensidad del desenfoque';

  @override
  String get autofillPartGradientDragHint =>
      'Arrastra el tirador de la derecha para reordenar los colores';

  @override
  String autofillPartGradientStopLabel(int value) {
    return 'Posición: $value%';
  }

  @override
  String get autofillPartGradientStopDragHint =>
      'Arrastra los marcadores ▲ para ajustar la posición de los colores. El degradado abarca toda el área de relleno de la parte.';

  @override
  String get saveTreeScreenTitleTree => 'Árbol de guardado';

  @override
  String get saveTreeScreenTitleSlot => 'Ranuras de guardado';

  @override
  String get timelineExportMenuItem => 'Exportar';

  @override
  String get timelineExportFrameMenuItem => 'Exportar fotograma como imagen';

  @override
  String get timelineExportFrameDialogTitle => 'Exportar fotograma como imagen';

  @override
  String get timelineExportFrameDialogMessage =>
      'Guarda el fotograma actualmente mostrado como imagen fija. Elige un formato.';

  @override
  String get timelineExportFramePngOption => 'Guardar como PNG';

  @override
  String get timelineExportFrameJpegOption => 'Guardar como JPEG';

  @override
  String timelineExportFrameSuccessSnackbar(String fileName) {
    return 'Guardado como $fileName (disponible en la pestaña Obras)';
  }

  @override
  String get timelineExportFrameErrorSnackbar =>
      'No se pudo exportar el fotograma';

  @override
  String get timelineDurationChangeMenuItem => 'Cambiar duración';

  @override
  String get timelineCanvasSizeChangeMenuItem => 'Cambiar tamaño de lienzo';

  @override
  String get timelineDurationFramesLabel => 'Fotogramas';

  @override
  String get timelineDurationSecondsLabel => 'Segundos';

  @override
  String get timelineDurationShrinkConfirmTitle => '¿Acortar de todos modos?';

  @override
  String get timelineDurationShrinkConfirmBody =>
      'Al acortar la escena, se eliminarán los fotogramas fuera del nuevo intervalo, incluidos sus dibujos y capas. ¿Eliminarlos?';

  @override
  String get timelineCanvasSizeDragHint =>
      'Arrastra dentro del marco para moverlo, o arrastra una esquina para cambiar el tamaño (se ajusta cerca del tamaño original)';

  @override
  String get timelineCanvasSizeAngleLabel => 'Ángulo';

  @override
  String get saveTreeSaveAsChildHint =>
      'Se guardará como continuación del guardado seleccionado.';

  @override
  String get saveTreeSaveAsRootHint =>
      'Se guardará en la parte superior del árbol, como nuevo punto de partida.';

  @override
  String get saveTreeCommentLabel => 'Nota';

  @override
  String get saveTreeCommentHint => 'ej.: Fondo terminado';

  @override
  String saveTreeSizeWarningSnackbar(String size) {
    return 'El árbol de guardado está ocupando mucho espacio (unos $size). Te recomendamos eliminar los guardados que ya no necesites.';
  }

  @override
  String get saveTreeDeleteFailedSnackbar =>
      'No se pudieron eliminar los datos guardados';

  @override
  String get saveTreeMemoNotSavedSnackbar =>
      'No se pudo guardar la nota. Comprueba el espacio libre';

  @override
  String saveTreeSaveFailedSnackbar(String error) {
    return 'Error al guardar. Comprueba el espacio libre e inténtalo de nuevo ($error)';
  }

  @override
  String get saveTreeSlotWriteTooltip => 'Guardar en esta ranura';

  @override
  String get saveTreeSlotLoadTooltip => 'Cargar desde esta ranura';

  @override
  String get saveTreeSlotDeleteTooltip => 'Eliminar esta ranura';

  @override
  String saveTreeSlotSaveDialogTitle(int n) {
    return 'Guardar en la ranura $n';
  }

  @override
  String saveTreeSlotOverwriteWarning(String date) {
    return 'Esto sobrescribirá los datos existentes ($date).';
  }

  @override
  String get saveTreeRestoreAction => 'Cargar';

  @override
  String get saveTreeTimelineActionChoiceBody =>
      'Elige si quieres sobrescribir esta partida guardada con el contenido actual, o reanudar el trabajo desde aquí.';

  @override
  String get saveTreeOverwriteAction => 'Sobrescribir';

  @override
  String get saveTreeOverwriteConfirmBody =>
      'Este guardado se reemplazará por el proyecto actual. Se perderá lo guardado antes. ¿Continuar?';

  @override
  String get saveTreeProjectDetailResumeBody =>
      '¿Reanudar el trabajo desde este guardado?\n\nSe sobrescribirá el trabajo actual. Si quieres conservarlo, guárdalo manualmente primero.';

  @override
  String get saveTreeLoadFailedSnackbar =>
      'No se pudieron cargar los datos guardados';

  @override
  String saveTreeRestoredSnackbar(String name) {
    return 'Datos guardados cargados ($name)';
  }

  @override
  String saveTreeSlotLabel(int n) {
    return 'Ranura $n';
  }

  @override
  String get saveTreeNoDataLabel => 'Sin datos guardados';

  @override
  String get saveTreeEmptyTitle => 'No hay datos guardados';

  @override
  String get saveTreeEmptyHint =>
      'Toca el botón «Guardar» de arriba para crear el primer nodo';

  @override
  String get saveTreeNodeDefaultTitle => 'Guardado';

  @override
  String saveTreeNodeDatedName(String date) {
    return 'Guardado del $date';
  }

  @override
  String get saveTreeChangeDataTitle => 'Cambiar datos guardados';

  @override
  String saveTreeChangeDataTitleWithProject(String name) {
    return 'Cambiar datos guardados ($name)';
  }

  @override
  String get saveTreeChangeExceedMessage =>
      'El número actual de guardados supera\nel nuevo límite de guardado.\n\nElige qué guardados conservar.';

  @override
  String saveTreeKeepableCountLabel(int n) {
    return 'Guardados que puedes conservar: $n';
  }

  @override
  String saveTreeKeepLatestButton(int n) {
    return 'Conservar los $n más recientes';
  }

  @override
  String get saveTreeSelectDataButton => 'Elegir datos guardados';

  @override
  String saveTreeSelectedCountLabel(int selected, int limit) {
    return 'Seleccionados: $selected / $limit';
  }

  @override
  String get saveTreeBackButton => 'Atrás';

  @override
  String get saveTreeNextButton => 'Siguiente';

  @override
  String get saveTreeDiscardDialogTitle => 'Datos guardados no seleccionados';

  @override
  String get saveTreeArchiveOptionTitle =>
      'Conservar como archivo (recomendado)';

  @override
  String get saveTreeArchiveOptionSubtitle =>
      'Se restaura automáticamente si vuelves al guardado en árbol.\nUsa espacio de almacenamiento.';

  @override
  String get saveTreeDeleteOptionTitle => 'Eliminar permanentemente';

  @override
  String saveTreeDeleteOptionSubtitle(int count) {
    return 'Elimina permanentemente los $count elementos no seleccionados.\nLibera espacio de almacenamiento.\nNota: los datos eliminados no se pueden recuperar.';
  }

  @override
  String get saveTreeApplyChangeButton => 'Aplicar cambio';

  @override
  String get canvasEditMenuAutofillPresets => 'Ajustes de relleno automático';

  @override
  String get canvasEditMenuAutofillPresetsSubtitle =>
      'Edita las combinaciones de color/trama de cada parte';

  @override
  String get canvasEditMenuBackgroundToggle => 'Cambiar fondo';

  @override
  String get canvasEditMenuBackgroundCurrentColor =>
      'Actual: color de fondo del proyecto (toca para pasar a transparente)';

  @override
  String get canvasEditMenuBackgroundCurrentTransparent =>
      'Actual: transparente (toca para pasar al color de fondo del proyecto)';

  @override
  String get canvasEditMenuOnionSkinSubtitle =>
      'Superpone tenuemente los fotogramas anterior/siguiente';

  @override
  String get canvasEditMenuFilterSubtitle =>
      'Aplica desenfoque, curvas de tono y más';

  @override
  String get canvasEditMenuFrameMultiSelect =>
      'Selección múltiple de fotogramas';

  @override
  String get canvasEditMenuFrameMultiSelectSubtitle =>
      'Para procesos por lotes (p. ej., aplicar un filtro a varios fotogramas)';

  @override
  String get canvasEditMenuPressureCurve => 'Curva de presión y estabilización';

  @override
  String get canvasEditMenuPressureCurveSubtitle =>
      'Abrir los ajustes de entrada del lápiz (compartidos con Ajustes)';

  @override
  String get canvasEditMenuMeshTransform =>
      'Transformación libre / Deformación de malla';

  @override
  String get canvasEditMenuMeshTransformSubtitle =>
      'Transforma toda la capa sin seleccionar';

  @override
  String get meshTransformPanelTitle =>
      'Transformación libre / Deformación de malla';

  @override
  String get meshTransformDensityLabel => 'Densidad de cuadrícula';

  @override
  String get meshTransformRotateLabel => 'Rotación';

  @override
  String get meshTransformScaleLabel => 'Escala';

  @override
  String get meshTransformApplyButton => 'Aplicar';

  @override
  String get meshTransformDiscardConfirmTitle =>
      '¿Descartar la transformación?';

  @override
  String get meshTransformDiscardConfirmBody =>
      'Se descartará la transformación en curso.';

  @override
  String get meshTransformDiscardConfirmAction => 'Descartar';

  @override
  String get canvasLassoEnclosedLabel => 'Rellenar área cerrada';

  @override
  String get canvasInvertSelectionTooltip => 'Invertir selección';

  @override
  String get canvasRulerFirstUseTip =>
      'La regla te permite dibujar líneas rectas y formas limpias.';

  @override
  String get canvasRulerTooltip => 'Regla';

  @override
  String get commonUndo => 'Deshacer';

  @override
  String get commonRedo => 'Rehacer';

  @override
  String get canvasSettingsMenuTooltip => 'Ajustes/Editar';

  @override
  String canvasFrameSelectedCount(int selected, int total) {
    return '$selected / $total fotogramas seleccionados';
  }

  @override
  String canvasFramesDeletedNotice(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se eliminaron $count fotogramas',
      one: 'Se eliminó $count fotograma',
    );
    return '$_temp0';
  }

  @override
  String get canvasSelectAllButton => 'Seleccionar todo';

  @override
  String get canvasDeselectAllButton => 'Deseleccionar todo';

  @override
  String get canvasSelectionFreeTransform => 'Transf. libre';

  @override
  String get canvasSelectionUnifiedTransform => 'Transformación unificada';

  @override
  String get canvasSelectionMeshTransform => 'Malla';

  @override
  String get canvasSelectionRevertButton => 'Cancelar';

  @override
  String get canvasSelectionRevertTooltip =>
      'Descartar la transformación y salir de la selección';

  @override
  String get canvasSelectionApplyButton => 'Aplicar';

  @override
  String get canvasSelectionApplyTooltip =>
      'Conservar la transformación y la selección, y salir de la herramienta';

  @override
  String get canvasSelectionSliderMoveX => 'Mover X';

  @override
  String get canvasSelectionSliderMoveY => 'Mover Y';

  @override
  String get canvasSelectionSliderScale => 'Escalar';

  @override
  String get canvasSelectionSliderRotate => 'Rotar';

  @override
  String get canvasApplyFilterButton => 'Aplicar filtro';

  @override
  String get canvasShapeOff => 'Desactivado (volver al pincel normal)';

  @override
  String get canvasShapeLine => 'Línea';

  @override
  String get canvasShapeRect => 'Rectángulo';

  @override
  String get canvasShapeCircle => 'Círculo';

  @override
  String get canvasMissingMaterialsSnackbar => 'Faltan algunos materiales';

  @override
  String get canvasResearchButton => 'Buscar de nuevo';

  @override
  String get canvasTextInputTitle => 'Introducir texto';

  @override
  String get canvasTextEditTitle => 'Editar texto';

  @override
  String get canvasTextInputHint => 'Introduce tu texto';

  @override
  String get canvasTextFontLabel => 'Fuente';

  @override
  String get canvasTextStandardFont => 'Fuente estándar';

  @override
  String get textFontBundledNotoSerifJp => 'Noto Serif JP';

  @override
  String get textFontBundledHakkouMincho => 'Hakkou Mincho';

  @override
  String get textFontBundledKuramubon => 'Kuramubon';

  @override
  String get textFontBundledDelaGothicOne => 'Dela Gothic One';

  @override
  String get textFontPickerReady => 'Listas para usar';

  @override
  String get textFontPickerDownloadable => 'Fuentes para descargar';

  @override
  String get textFontPickerDownloadableNote =>
      'Todas son gratuitas, también para uso comercial, con licencias como la SIL Open Font License. Toca una para descargarla y usarla.';

  @override
  String get fontScriptJapanese => 'Japonés';

  @override
  String get fontScriptKorean => 'Coreano';

  @override
  String get fontScriptChinese => 'Chino';

  @override
  String get canvasTextBold => 'Negrita';

  @override
  String get canvasTextItalic => 'Cursiva';

  @override
  String get canvasTextVertical => 'Vertical';

  @override
  String get canvasTypesettingHelpTooltip =>
      'Sobre la composición tipográfica y el furigana';

  @override
  String get canvasTextLineHeight => 'Interlineado';

  @override
  String get canvasTextLetterSpacing => 'Espaciado de letras';

  @override
  String get canvasTextAlign => 'Alineación';

  @override
  String get canvasTextOutline => 'Contorno';

  @override
  String get canvasOutlineWidthLabel => 'Grosor';

  @override
  String get canvasHelpRotationTitle =>
      'Rotación de caracteres alfanuméricos de medio ancho (solo vertical)';

  @override
  String get canvasHelpRotationBody =>
      'Las letras y los símbolos se giran automáticamente 90° al mostrarse.';

  @override
  String get canvasHelpTatechuyokoTitle => 'Tate-chu-yoko (solo vertical)';

  @override
  String get canvasHelpTatechuyokoBody =>
      'Dos dígitos de medio ancho consecutivos se colocan automáticamente uno junto al otro dentro de la altura de un solo carácter (p. ej., 12).';

  @override
  String get canvasHelpRubyTitle => 'Furigana (glosa fonética)';

  @override
  String canvasHelpRubyBody(String example) {
    return 'Al escribir algo como «$example» se muestra una pequeña anotación de lectura encima de los caracteres base (en horizontal) o a su derecha (en vertical). Funciona en ambos sentidos, pero el texto que contiene furigana no se ajustará automáticamente de línea en modo horizontal (solo saltos de línea manuales).';
  }

  @override
  String get canvasHelpRubyExample => '漢字|kanji';

  @override
  String get layerPanelTitle => 'Capas';

  @override
  String get layerPanelHelpTooltip => 'Ayuda';

  @override
  String get layerPanelSearchHint => 'Buscar por nombre de capa';

  @override
  String get layerPanelSelectAll => 'Seleccionar todo';

  @override
  String get layerPanelDeselectAll => 'Deseleccionar todo';

  @override
  String get layerPanelNewLayerButton => 'Capa normal';

  @override
  String get layerPanelNewFolderButton => 'Nueva carpeta';

  @override
  String get layerPanelImportImageButton => 'Importar imagen';

  @override
  String get layerImportFit => 'Encajar la imagen entera';

  @override
  String get layerImportFitDesc => 'La imagen entera cabe en el lienzo.';

  @override
  String get layerImportFill => 'Llenar el lienzo';

  @override
  String get layerImportFillDesc =>
      'Se recortan las partes que quedan fuera del lienzo.';

  @override
  String get layerImportReplace => 'Reemplazar la capa actual';

  @override
  String get layerImportReplaceDesc =>
      'Pone la imagen en la capa actual en lugar de en una nueva.';

  @override
  String get canvasImagePlacementTitle => 'Colocar imagen';

  @override
  String get canvasImagePlacementHint =>
      'Arrastra la imagen para moverla, una esquina para cambiar su tamaño o el círculo de arriba a la derecha para girarla. Toca «Cancelar» para elegir otra imagen.';

  @override
  String get canvasImagePlacementUnreadable =>
      'No se pudo cargar la imagen. Elige otra.';

  @override
  String layerPanelDefaultLayerName(int n) {
    return 'Capa $n';
  }

  @override
  String layerPanelDefaultFolderName(int n) {
    return 'Carpeta$n';
  }

  @override
  String layerPanelDefaultLineartName(int n) {
    return 'Línea$n';
  }

  @override
  String layerPanelDefaultAutofillName(int n) {
    return 'RelleAuto$n';
  }

  @override
  String layerPanelDefaultCommonName(int n) {
    return 'Común$n';
  }

  @override
  String layerPanelDefaultTextName(int n) {
    return 'Texto $n';
  }

  @override
  String layerPanelAutofillLineartLayerName(String name) {
    return '$name (Líneas)';
  }

  @override
  String layerPanelAutofillFillLayerName(String name) {
    return '$name (Relleno automático)';
  }

  @override
  String get layerPanelClippingBadge => 'Recorte';

  @override
  String get layerPanelAddTooltip => 'Añadir otro';

  @override
  String get layerPanelAutofillMarkTooltip =>
      'El dibujo de líneas se actualizó. Toca para poner al día el relleno automático.';

  @override
  String get layerPanelRangeAllFrames => 'Todos los fotogramas';

  @override
  String get layerPanelRangeCurrentScene => 'Escena actual';

  @override
  String get layerPanelRangeSceneSpecified => 'Escena específica';

  @override
  String layerPanelRangeFrameSpan(int start, int end) {
    return '$start–$end';
  }

  @override
  String get layerPanelMenuFrameRangeChange => 'Cambiar rango de fotogramas';

  @override
  String get layerPanelMenuRangeChange => 'Cambiar rango de visualización';

  @override
  String get layerPanelMenuPartAssign => 'Asignar parte';

  @override
  String get layerPanelMenuRunAutofill => 'Ejecutar relleno automático';

  @override
  String get layerPanelMenuOrphanFill => 'Rellenar con el color más reciente';

  @override
  String get layerPanelMenuOrphanFillSubtitle =>
      'No se encontró una capa de líneas correspondiente, así que solo se actualizará el color';

  @override
  String get layerPanelMenuReplaceMaterial => 'Reemplazar material';

  @override
  String layerPanelDeleteConfirmTitle(String name) {
    return '¿Eliminar $name?';
  }

  @override
  String get layerPanelDeleteConfirmBody =>
      'Este material se eliminará de todos los fotogramas dentro de su rango de visualización.';

  @override
  String layerCommonDeleteThisFrameOnly(int n) {
    return 'Quitar solo de este fotograma (F$n)';
  }

  @override
  String get layerCommonDeleteThisFrameOnlyDesc =>
      'Los demás fotogramas la conservan.';

  @override
  String layerCommonDuplicateThisFrameOnly(int n) {
    return 'Duplicar solo en este fotograma (F$n)';
  }

  @override
  String get layerCommonDuplicateThisFrameOnlyDesc =>
      'La copia solo en este fotograma, como capa normal.';

  @override
  String get layerPanelRangeDialogTitle => 'Rango de visualización';

  @override
  String get layerPanelRangeStartFrameLabel => 'Fotograma inicial';

  @override
  String get layerPanelRangeEndFrameLabel => 'Fotograma final';

  @override
  String get rangeSliderStartSide => 'Inicio';

  @override
  String get rangeSliderEndSide => 'Fin';

  @override
  String get layerPanelRangeTilde => '–';

  @override
  String get layerPanelRangeUseCurrentButton =>
      'Del primer al último fotograma';

  @override
  String layerPanelRangeNumberError(int count) {
    return 'Introduce fotogramas de inicio y fin entre 1 y $count.';
  }

  @override
  String get layerPanelRangeOrderError =>
      'El fotograma final debe ser igual o posterior al inicial.';

  @override
  String get layerPanelRangeTargetSceneLabel => 'Escena objetivo';

  @override
  String get layerPanelRangeFrameRangeLabel => 'Rango de fotogramas específico';

  @override
  String get layerPanelMenuNormalLayer => 'Capa normal';

  @override
  String get layerPanelMenuCommonLayer => 'Capa común';

  @override
  String get layerPanelMenuLineartLayer =>
      'Capa de líneas para relleno automático';

  @override
  String get layerPanelMenuAutofillLayer => 'Capa de relleno automático';

  @override
  String get layerPanelOpacityLabel => 'Opacidad';

  @override
  String get layerPanelLockLabel => 'Bloquear';

  @override
  String get layerPanelOpacityLockLabel => 'Bloquear opacidad';

  @override
  String get canvasLayerLockedNotice =>
      'Esta capa está bloqueada y no se puede editar. Desactiva «Bloquear» en los ajustes de la capa.';

  @override
  String get layerPanelBrightnessToAlphaOpacityLocked =>
      'La opacidad de esta capa está bloqueada y no se puede usar «Transparencia por brillo». Desactiva «Bloquear opacidad» en los ajustes de la capa.';

  @override
  String get layerPanelSelectionLayerName => 'Capa de selección';

  @override
  String get layerPanelSelectionReset => 'Restablecer la selección';

  @override
  String get layerPanelClearPixels => 'Borrar el dibujo';

  @override
  String get layerPanelClearPixelsInSelection =>
      'Solo borra dentro de la selección';

  @override
  String get canvasClearFrame => 'Borrar todo el dibujo de este fotograma';

  @override
  String get canvasClearFrameConfirmTitle =>
      '¿Borrar todo el dibujo de este fotograma?';

  @override
  String get canvasClearFrameConfirmBody =>
      'Se borrará todo lo dibujado en este fotograma, incluidas las capas ocultas. Las capas bloqueadas, las capas comunes, el texto y los materiales se conservarán. Se borra el fotograma entero aunque haya una selección. Puedes deshacerlo.';

  @override
  String get canvasClearFrameAction => 'Borrar todo';

  @override
  String get canvasClearFrameNothing =>
      'No hay dibujo que borrar. Las capas bloqueadas, las capas comunes, el texto y los materiales no se borran.';

  @override
  String layerPanelClearConfirmTitle(String name) {
    return '¿Borrar el dibujo de $name?';
  }

  @override
  String get layerPanelClearConfirmBody =>
      'Se borrará todo el dibujo de esta capa en este fotograma. Puedes deshacerlo.';

  @override
  String get layerPanelClearConfirmBodyCommon =>
      'Se borrará todo el dibujo de esta capa común en todos los fotogramas donde se muestra. Puedes deshacerlo.';

  @override
  String get layerPanelClearConfirmBodyMaterial =>
      'El material desaparece solo en este fotograma. Sigue mostrándose en los fotogramas anterior y posterior. Puedes deshacerlo.';

  @override
  String get layerPanelClearConfirmBodyInSelection =>
      'Solo se borrará la parte del dibujo de esta capa que está dentro de la selección. Puedes deshacerlo.';

  @override
  String get layerPanelClearConfirmCommonNote =>
      'Es una capa común, así que se borrará en todos los fotogramas donde se muestra.';

  @override
  String get canvasSelectionLayerNotice =>
      'En la capa de selección, la pluma, la goma de borrar y el bote de pintura dibujan la selección. Para lo demás, elige primero una capa de dibujo.';

  @override
  String get layerPanelClearOpacityLocked =>
      'La opacidad de esta capa está bloqueada y no se puede borrar el dibujo. Desactiva «Bloquear opacidad» en los ajustes de la capa.';

  @override
  String get layerPreviewLoadFailed =>
      'No se pudo mostrar la imagen de esta capa';

  @override
  String canvasHistoryMovedToScene(String scene, int frame) {
    return 'Se pasó al fotograma $frame de «$scene»';
  }

  @override
  String get canvasMaterialLayerNotice =>
      'Esta capa es material de la línea de tiempo y no se puede editar en el lienzo. Edita el material en la línea de tiempo y dibuja en otra capa.';

  @override
  String get canvasTextLayerNotice =>
      'Esta capa es un texto colocado con la herramienta de texto, así que no se puede editar con el lápiz ni otras herramientas. Toca el texto con la herramienta de texto para cambiarlo y dibuja en otra capa.';

  @override
  String brushPanelDeleteConfirmTitle(String name) {
    return '¿Eliminar «$name»?';
  }

  @override
  String get brushPanelDeleteConfirmBody =>
      'Un pincel eliminado no se puede recuperar.';

  @override
  String get brushPanelResetRememberedValues =>
      'Restablecer grosor y opacidad predeterminados';

  @override
  String numberInputRangeError(String min, String max) {
    return 'Introduce un número entre $min y $max';
  }

  @override
  String get layerPanelClippingDescription =>
      'Dibujar solo dentro del área opaca de la capa inferior';

  @override
  String get layerPanelConvertToCommonLabel => 'Cambiar a capa común';

  @override
  String get layerPanelConvertOption1Title => 'Hacer común la capa actual';

  @override
  String get layerPanelConvertOption1Subtitle =>
      'Establece solo esta capa como capa común';

  @override
  String get layerPanelConvertOption2Title =>
      'Combinar las capas visibles en una capa común';

  @override
  String get layerPanelConvertOption2Subtitle =>
      'Crea una capa común a partir del resultado combinado de todas las capas actualmente visibles';

  @override
  String get layerPanelCommonRangeTitle => 'Rango de la capa común';

  @override
  String get layerPanelHelpDialogTitle => 'Acerca de las capas';

  @override
  String get layerPanelHelpBlendModeBody =>
      'Cambia cómo se compone la capa: multiplicar, pantalla, superponer, etc. Toca una de las opciones para ver arriba cómo queda este fotograma con ese modo y pulsa Aplicar para fijarlo.';

  @override
  String get layerPanelHelpClippingBody =>
      'Dibuja solo dentro del área de píxeles opacos de la capa inferior. Úsalo para controlar el área de dibujo.';

  @override
  String get layerPanelCommonLayerLabel => 'Capa común';

  @override
  String get layerPanelHelpCommonLayerBody =>
      'Una capa cuyo contenido se comparte entre varios fotogramas. Puedes definir el rango de fotogramas en el que aparece.';

  @override
  String get layerPanelAutofillMethodTitle => 'Método de relleno automático';

  @override
  String get layerPanelAutofillNoLineartSnackbar =>
      'No se encontró una capa de líneas para relleno automático correspondiente.';

  @override
  String get layerPanelAutofillNote1 =>
      'Nota: en el primer relleno automático, cualquier método crea un relleno nuevo a partir de las líneas.';

  @override
  String get layerPanelAutofillNote2 =>
      'Nota: si aún no existe una capa de relleno automático, el área se determinará desde cero de todos modos.';

  @override
  String get layerPanelAutofillSmartUpdateTitle =>
      'Actualizar solo la forma modificada';

  @override
  String get layerPanelAutofillSmartUpdateHint =>
      'Recomendado normalmente. Aplica los cambios de las líneas y conserva en lo posible los ajustes manuales existentes';

  @override
  String get layerPanelAutofillSmartUpdateNote =>
      'Nota: las áreas nuevas se rellenan automáticamente, se conservan los colores de las áreas existentes superpuestas y se eliminan las áreas que ya no están en las líneas.';

  @override
  String get layerPanelAutofillRepaintTitle =>
      'Actualizar la forma desde las líneas y rellenar';

  @override
  String get layerPanelAutofillRepaintHint =>
      'Úsalo cuando el relleno deba seguir las líneas actuales de relleno automático';

  @override
  String get layerPanelAutofillRepaintNote =>
      'Nota: vuelve a detectar la región desde las líneas de relleno automático. Se sustituirá la forma actual del relleno.';

  @override
  String get layerPanelAutofillColorUpdateTitle =>
      'Actualizar solo el color conservando la forma';

  @override
  String get layerPanelAutofillColorUpdateHint =>
      'Úsalo para conservar una forma de relleno automático ajustada manualmente';

  @override
  String get layerPanelAutofillColorUpdateNote =>
      'Nota: actualiza al color más reciente dentro de la región opaca actual. Se conservan los ajustes manuales de forma.';

  @override
  String get layerPanelExecuteButton => 'Ejecutar';

  @override
  String get layerPanelAutofillPartMissingSnackbar =>
      'No hay ninguna parte asignada. Asigna una desde «Asignar parte».';

  @override
  String get layerPanelAutofillPickPartTitle => 'Elige la parte que se rellena';

  @override
  String get layerPanelAutofillPickPartEmptyHint =>
      'Crea partes en Ajustes de relleno automático para elegirlas aquí.';

  @override
  String get layerPanelAutofillOpenPresets =>
      'Abrir ajustes de relleno automático';

  @override
  String get layerPanelAutofillAddWithoutPart => 'Añadir sin parte';

  @override
  String timelineAutofillPartlessLayers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count capas de relleno automático no tienen parte, así que no se rellenaron. Elige una con «Asignar parte» en el menú de cada capa.',
      one:
          '1 capa de relleno automático no tiene parte, así que no se rellenó. Elige una con «Asignar parte» en el menú de la capa.',
    );
    return '$_temp0';
  }

  @override
  String get layerPanelAutofillPresetMissingSnackbar =>
      'No se encontró una parte correspondiente en el ajuste de relleno automático.';

  @override
  String get layerPanelOrphanFillSuccessSnackbar =>
      'No se encontró una capa de líneas correspondiente, así que se rellenó con el color más reciente.';

  @override
  String get layerPanelOrphanFillFailSnackbar =>
      'No se pudo procesar: no hay ninguna parte asignada, o no hay una forma que rellenar.';

  @override
  String get layerPanelAutofillUpdateHelpTitle =>
      'Marca de actualización del relleno automático';

  @override
  String get layerPanelAutofillUpdateHelpBody =>
      'El relleno automático actual no está actualizado. Toca para actualizarlo.';

  @override
  String layerPanelReplaceMaterialSuccessSnackbar(String name) {
    return 'Material reemplazado: $name';
  }

  @override
  String get layerPanelReplaceMaterialFailedSnackbar =>
      'No se pudo reemplazar el material. Comprueba el archivo de imagen e inténtalo de nuevo.';

  @override
  String layerPanelImportImageSuccessSnackbar(String name) {
    return 'Imagen importada: $name';
  }

  @override
  String layerPanelCopySuffix(String name) {
    return 'Copia de $name';
  }

  @override
  String get layerCopiedNotice =>
      'Capa copiada. Desliza hacia abajo para pegarla';

  @override
  String get layerPastedNotice => 'Capa pegada';

  @override
  String get layerCopyFailedNotice => 'No se pudo copiar la capa';

  @override
  String get layerPasteEmptyNotice => 'No hay ninguna capa copiada para pegar';

  @override
  String get layerPanelTwoFingerSwipeHint =>
      'Desliza una capa hacia arriba con dos dedos para copiarla y hacia abajo para pegarla';

  @override
  String get timelineFullscreenPreviewCloseTooltip =>
      'Cerrar la vista previa a pantalla completa';

  @override
  String get timelineDefaultProjectName => 'Nombre del proyecto';

  @override
  String get timelinePreviewPlaceholder => 'Vista previa';

  @override
  String get timelinePreviewFullscreenTip =>
      'Toca para ver la vista previa a pantalla completa. Útil para comprobar el resultado final.';

  @override
  String get timelineSplitTooltip => 'Dividir';

  @override
  String timelineSplitResultOne(String name, int before, int after) {
    return 'Divide «$name» en dos entre F$before y F$after.';
  }

  @override
  String timelineSplitResultMany(int count, int before, int after) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Divide cada uno de los $count clips en dos entre F$before y F$after.',
      one: 'Divide $count clip en dos entre F$before y F$after.',
    );
    return '$_temp0';
  }

  @override
  String timelineSplitNoneAtPlayhead(int frame) {
    return 'No hay ningún clip en la posición de reproducción (F$frame). Mueve la posición de reproducción adonde quieras dividir.';
  }

  @override
  String timelineSplitChosenAway(int frame) {
    return 'Los clips elegidos no están en la posición de reproducción (F$frame). Mueve la posición de reproducción o elige otros clips.';
  }

  @override
  String get timelineSplitHintAll =>
      'Toca los clips para elegirlos y dividir solo esos.';

  @override
  String get timelineSplitHintChosen =>
      'Solo se dividen los clips que tocaste. Vuelve a tocar un clip para quitarlo de la selección.';

  @override
  String get timelineSplitApply => 'Dividir';

  @override
  String get timelineSplitClearChoice => 'Quitar selección';

  @override
  String get timelineClipMoveTip =>
      'Mantén pulsado un clip y arrástralo a los lados o arriba y abajo para moverlo. Arriba y abajo lo pasa a otra fila. Tócalo para abrir sus ajustes.';

  @override
  String get timelineVideoFrameUnavailable =>
      'No se puede mostrar la imagen del vídeo';

  @override
  String get timelineFadeToColor => 'Salida gradual';

  @override
  String get timelineFadeFromColor => 'Entrada gradual';

  @override
  String get timelineEffectTrackFadeIn => 'Fundido de entrada';

  @override
  String get timelineEffectTrackFadeOut => 'Fundido de salida';

  @override
  String get previewShowCameraView => 'Mostrar la vista de la cámara';

  @override
  String get previewShowWholeCanvas => 'Mostrar todo el lienzo';

  @override
  String get timelinePreviewFullscreenTooltip =>
      'Ver la vista previa a pantalla completa';

  @override
  String get timelineAddVideoTooltip => '+ Vídeo';

  @override
  String get timelineAddAudioTooltip => '+ Audio';

  @override
  String get timelineEffectFilterLabel => 'Filtros de efecto';

  @override
  String get timelineAddCameraKfTooltip => 'Añadir fotograma clave de cámara';

  @override
  String get timelineAddWatermarkTooltip => '+ Marca de agua';

  @override
  String get timelineStackScopeRange => 'Rango de fotogramas';

  @override
  String get timelineStackTargetLabel => 'Usar este orden en';

  @override
  String get timelineStackTargetScenes => 'Elegir escenas';

  @override
  String get timelineStackTargetAllFrames => 'Todos los fotogramas';

  @override
  String get timelineStackScenesHint =>
      'Todos los fotogramas de las escenas elegidas usan el mismo orden. Al reordenar aquí, se aplica a todas ellas.';

  @override
  String get timelineStackAllFramesHint =>
      'Todos los fotogramas de todas las escenas usan el mismo orden. Al reordenar aquí, se aplica a todas las escenas.';

  @override
  String get timelineStackRangesTakePriority =>
      'Los fotogramas dentro de un rango mantienen el orden de ese rango.';

  @override
  String timelineStackRangeLabel(int start, int end) {
    return 'F$start–F$end';
  }

  @override
  String timelineStackRangeAdd(int n) {
    return 'Añadir un rango en F$n';
  }

  @override
  String get timelineStackRangeHint =>
      'Solo los fotogramas de un rango usan el orden definido aquí; fuera de los rangos se usa el orden de toda la escena.';

  @override
  String get timelineStackRangeEmpty =>
      'Aún no hay rangos. Usa el botón de arriba para crear uno en el fotograma actual.';

  @override
  String timelineStackRangeOrderHint(String range) {
    return 'Orden de apilado de $range (más arriba, más delante). Arrastra el asa o usa las flechas para reordenar.';
  }

  @override
  String get timelineStackRangeDelete => 'Eliminar este rango';

  @override
  String get timelineAddMaterialTooltip => 'Añadir material';

  @override
  String get timelineAddSceneTooltip => 'Añadir escena';

  @override
  String sceneDefaultName(int number) {
    return 'Escena $number';
  }

  @override
  String get timelineMaterialRowLabel => 'Fila';

  @override
  String get timelineMaterialNewRow => 'Nueva fila';

  @override
  String get timelineAddTextTooltip => '+ Texto';

  @override
  String get timelineAddImageTooltip => '+ Imagen';

  @override
  String get timelineStackOrderTitle => 'Orden de apilado';

  @override
  String get timelineMaterialText => 'Texto';

  @override
  String get timelineAddTextDialogTitle => 'Añadir texto';

  @override
  String get timelineEditSectionText => 'Texto';

  @override
  String get timelineEditSectionTransform => 'Posición';

  @override
  String get timelineEditSectionMask => 'Máscara';

  @override
  String get timelineEditSectionCrop => 'Recortar';

  @override
  String get timelineCropHint =>
      'Recorta lo que se ve desde los bordes del material. También puedes arrastrar las esquinas y los bordes del marco en la vista previa. La imagen o el vídeo original no cambia.';

  @override
  String get timelineCropLeft => 'Recortar por la izquierda';

  @override
  String get timelineCropRight => 'Recortar por la derecha';

  @override
  String get timelineCropTop => 'Recortar por arriba';

  @override
  String get timelineCropBottom => 'Recortar por abajo';

  @override
  String get timelineCropReset => 'Restablecer recorte';

  @override
  String get timelineEditSectionRegion => 'Selección';

  @override
  String get timelineRegionHint =>
      'Arrastra en la vista previa para rodear una parte y elige Mover/transformar, Duplicar o Eliminar. En un vídeo, el mismo cambio se aplica a todos los fotogramas. La imagen o el vídeo original no cambia.';

  @override
  String get timelineRegionShapeFreehand => 'A mano alzada';

  @override
  String get timelineRegionNoSelection =>
      'Aún no hay ninguna parte seleccionada.';

  @override
  String get timelineRegionMove => 'Mover/transformar';

  @override
  String get timelineRegionSelectAll => 'Seleccionar todo';

  @override
  String get timelineRegionClearSelection => 'Quitar selección';

  @override
  String timelineRegionLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se pueden añadir hasta $count ediciones de selección.',
      one: 'Se puede añadir hasta $count edición de selección.',
    );
    return '$_temp0';
  }

  @override
  String get timelineRegionAdjustHint =>
      'Arrastra en la vista previa para moverlo, un punto de esquina para cambiar el tamaño, un punto lateral para estirarlo y el punto superior para girarlo. También funciona con dos dedos.';

  @override
  String get timelineRegionScaleX => 'Escala horizontal';

  @override
  String get timelineRegionScaleY => 'Escala vertical';

  @override
  String get timelineRegionFlipHorizontal => 'Voltear horizontalmente';

  @override
  String get timelineRegionFlipVertical => 'Voltear verticalmente';

  @override
  String get timelineRegionResetTransform => 'Restablecer posición';

  @override
  String get timelineRegionDone => 'Listo';

  @override
  String timelineRegionEditsTitle(int count) {
    return 'Ediciones de selección ($count)';
  }

  @override
  String timelineRegionEditNumbered(int number, String action) {
    return '$number. $action';
  }

  @override
  String get timelineRegionEditRemove => 'Quitar esta edición';

  @override
  String get timelineRegionRemoveAll =>
      'Quitar todas las ediciones de selección';

  @override
  String get timelineEditSectionDuration => 'Duración';

  @override
  String get timelineDurationRangeTitle => 'Intervalo de tiempo';

  @override
  String get timelineDurationRangeHint =>
      'Los fotogramas primero y último que ocupa el clip en la línea de tiempo. También puedes arrastrar los bordes del clip en la línea de tiempo.';

  @override
  String get timelineDurationStartLabel => 'Fotograma inicial';

  @override
  String get timelineDurationEndLabel => 'Fotograma final';

  @override
  String timelineDurationLength(int frames, String seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      frames,
      locale: localeName,
      other: 'Duración: $frames fotogramas ($seconds s)',
      one: 'Duración: $frames fotograma ($seconds s)',
    );
    return '$_temp0';
  }

  @override
  String timelineDurationInvalid(int max) {
    return 'Introduce un número entero del 1 al $max. El inicio no puede ir después del final.';
  }

  @override
  String get timelineDurationOverlap =>
      'No se cambió: con este intervalo el clip se superpondría a otro clip de la misma fila.';

  @override
  String get timelineDurationBeforeSource =>
      'No se cambió: el clip no puede empezar antes del comienzo de su sonido.';

  @override
  String get timelineTransformRotationX => 'Rotación en X';

  @override
  String get timelineTransformRotationY => 'Rotación en Y';

  @override
  String get timelineTransformRotationZ => 'Rotación en Z';

  @override
  String get timelineTransformReset => 'Restablecer posición';

  @override
  String timelineKeyframeAddHere(int n) {
    return 'Añadir fotograma clave en F$n';
  }

  @override
  String timelineKeyframeRemoveHere(int n) {
    return 'Quitar fotograma clave de F$n';
  }

  @override
  String get timelineKeyframeWholeHint =>
      'Se usa la misma posición en todo el material. Para animarlo, ve a otro fotograma y añade un fotograma clave.';

  @override
  String timelineKeyframeAnimHint(int count, int n) {
    return '$count fotogramas clave: los cambios se guardan en F$n y los fotogramas intermedios se completan solos.';
  }

  @override
  String get timelineGizmoHint =>
      'Arrastra en la vista previa para moverlo, un punto de esquina para cambiar el tamaño y el punto superior para girarlo. También funciona con dos dedos.';

  @override
  String timelineMaterialOutOfRange(int start, int end) {
    return 'No se muestra en este fotograma (se muestra de F$start a F$end)';
  }

  @override
  String get timelineMaskNone => 'Ninguna';

  @override
  String get timelineMaskRectangle => 'Rectángulo';

  @override
  String get timelineMaskEllipse => 'Elipse';

  @override
  String get timelineMaskCenterX => 'Centro X';

  @override
  String get timelineMaskCenterY => 'Centro Y';

  @override
  String get timelineMaskWidth => 'Ancho';

  @override
  String get timelineMaskHeight => 'Alto';

  @override
  String get timelineMaskFeather => 'Difuminado';

  @override
  String get timelineMaskInvert => 'Invertir (ocultar el interior)';

  @override
  String get timelineMaskHint =>
      'Muestra solo lo que está dentro de la máscara. Inviértela para ocultar el interior.';

  @override
  String get timelineStackOrderHint =>
      'Los elementos más arriba se muestran delante. Arrastra el asa o usa las flechas para reordenar.';

  @override
  String get timelineStackScopeScene => 'Toda la escena actual';

  @override
  String get timelineStackFrameUnit => 'Fotograma (dibujo)';

  @override
  String get timelineStackResetScene => 'Volver al orden predeterminado';

  @override
  String get timelineStackFrameMaskTitle => 'Máscara del fotograma (dibujo)';

  @override
  String get timelineStackFrameMaskHint =>
      'Recorta solo el dibujo; no afecta al texto, las imágenes ni el vídeo. El dibujo no se oculta mientras dibujas en el lienzo.';

  @override
  String get timelineStackMoveUp => 'Traer adelante';

  @override
  String get timelineStackMoveDown => 'Enviar atrás';

  @override
  String timelineStackSelectedCount(int count) {
    return '$count seleccionado(s)';
  }

  @override
  String get timelineStackBringToFront => 'Traer al frente';

  @override
  String get timelineStackSendToBack => 'Enviar al fondo';

  @override
  String get timelineStackDeselectAll => 'Deseleccionar todo';

  @override
  String get timelineStackSelectAll => 'Seleccionar todo';

  @override
  String get timelineStackMultiSelectHint =>
      'Mantén pulsado un elemento para seleccionar varios. Los seleccionados se mueven juntos con las flechas, arrastrando o con los botones de abajo.';

  @override
  String get timelineWatermarkNotRegisteredTitle =>
      'No hay ninguna marca de agua registrada';

  @override
  String get timelineWatermarkNotRegisteredBody =>
      'Registra primero una imagen o una marca de agua de texto en «Marca de agua» dentro de Ajustes.';

  @override
  String get timelineOpenSettingsButton => 'Abrir ajustes';

  @override
  String get timelineWatermarkSelectTitle => 'Selecciona una marca de agua';

  @override
  String timelineWatermarkAddedSnackbar(String name) {
    return 'Marca de agua añadida (se muestra en todos los fotogramas): $name';
  }

  @override
  String get timelineWatermarkEditTitle => 'Editar marca de agua';

  @override
  String get timelineWatermarkAngleLabel => 'Ángulo';

  @override
  String get timelineWatermarkSizeLabel => 'Tamaño';

  @override
  String get timelineWatermarkOpacityLabel => 'Opacidad';

  @override
  String get timelineWatermarkLoopLabel => 'Mostrar siempre (bucle)';

  @override
  String get timelineWatermarkLoopSubtitle =>
      'Si está desactivado, solo se muestra en la escena actual';

  @override
  String get timelineConfirmButton => 'Confirmar';

  @override
  String get timelineClipSelectDoneButton => 'Listo';

  @override
  String get timelineClipOverlapDialogTitle =>
      'Se superpone con un clip existente';

  @override
  String get timelineClipOverlapDialogBody =>
      'El destino de pegado se superpone con un clip existente. ¿Cómo quieres colocarlo?';

  @override
  String get timelineClipPasteTooLong =>
      'Estos clips no caben en la escena de destino. Amplía la escena antes de pegarlos.';

  @override
  String get timelineClipOverlapPlaceBefore => 'Colocar antes';

  @override
  String get timelineClipOverlapPlaceAfter => 'Colocar después';

  @override
  String get timelineClipOverlapPlaceNewRow =>
      'Superponer (añadir una fila nueva)';

  @override
  String get timelineSceneRenameTitle => 'Cambiar nombre de la escena';

  @override
  String get timelineSceneDeleteMenuItem => 'Eliminar escena';

  @override
  String get timelineDurationLimitTitle => 'Se alcanzó el límite de duración';

  @override
  String get timelineDurationLimitBodyFree =>
      'El plan gratuito permite ampliar un proyecto hasta 90 segundos. La ventaja de duración ampliada eleva el límite a dos horas.';

  @override
  String get timelineDurationLimitBodyPremium =>
      'La ventaja de duración ampliada permite extender un proyecto hasta dos horas.';

  @override
  String timelineSceneDeleteConfirmTitle(String name) {
    return '¿Eliminar «$name»?';
  }

  @override
  String get timelineSceneDeleteConfirmBody =>
      'Se eliminarán todos los datos de la escena, incluidos cada fotograma, las capas comunes, los materiales de texto, vídeo e imagen y las marcas de agua.';

  @override
  String timelineSceneMultiDeleteConfirmTitle(int count) {
    return '¿Eliminar las $count escenas seleccionadas?';
  }

  @override
  String get timelineAutofillUpdateHelpBody =>
      'Esta escena/fotograma contiene una capa de relleno automático que no está actualizada. Toca la capa en el panel de capas para actualizarla.';

  @override
  String get timelineFrameTrackLabel => 'Fotograma';

  @override
  String get timelineFrameClipboardStale =>
      'Se eliminó un fotograma copiado, así que no se puede pegar la copia.';

  @override
  String get timelineCopiedSnackbar =>
      'Copiado. Usa el botón de pegar para pegarlo.';

  @override
  String get timelineCutSnackbar =>
      'Cortado. Usa el botón de pegar para pegarlo.';

  @override
  String get timelineSceneClipboardGone =>
      'Se eliminó una escena copiada, así que no se puede pegar la copia.';

  @override
  String get timelineTrackRowRenameTitle => 'Renombrar fila';

  @override
  String get timelineTrackRowReorderTooltip =>
      'Arrastra para intercambiar esta fila hacia arriba o abajo';

  @override
  String get timelineClipRowOverlapRefused =>
      'No se cambió de fila: el clip se solaparía con otro clip de esa fila.';

  @override
  String get timelineCameraTrackLabel => 'Cámara';

  @override
  String timelineTrackRowName(String kind, int number) {
    return '$kind $number';
  }

  @override
  String get timelineEndCardDefaultLogoLabel => 'Logo de NIARIM';

  @override
  String get timelineEndCardHiddenLabel => 'Oculto';

  @override
  String get timelineEndCardTrackLabel => 'Pista de la marca final';

  @override
  String get timelineMarkerTrackLabel => 'Marcas de tiempo';

  @override
  String timelineMarkerAddDialogTitle(int n) {
    return 'Añadir marca de tiempo en F$n';
  }

  @override
  String timelineMarkerEditDialogTitle(int n) {
    return 'Marca de tiempo: F$n';
  }

  @override
  String get timelineMarkerCommentHint => 'Comentario (p. ej., boca «a» aquí)';

  @override
  String timelineAddClipDialogTitle(String trackName) {
    return 'Añadir clip de $trackName';
  }

  @override
  String get timelineAddMaterialFailedSnackbar =>
      'No se pudo añadir el material. Comprueba el archivo e inténtalo de nuevo.';

  @override
  String get timelineClipLabelFieldLabel => 'Etiqueta';

  @override
  String get timelineClipStartLabel => 'Inicio:';

  @override
  String get timelineClipLengthLabel => 'Duración:';

  @override
  String get timelineAutofillNote2 =>
      'Nota: si aún no existe una capa de relleno automático, el área se determinará desde cero de todos modos.';

  @override
  String get timelineAutofillTargetLabel => 'Objetivo';

  @override
  String get timelineAutofillScopeCurrentFrame => 'Solo el fotograma actual';

  @override
  String get timelineAutofillScopeCurrentScene =>
      'Por escena (todos los fotogramas de la escena actual)';

  @override
  String get timelineAutofillScopeAllScenes =>
      'Todos los fotogramas (todo el proyecto)';

  @override
  String get timelineAutofillScopeFrameRange =>
      'Intervalo de fotogramas (escena actual)';

  @override
  String timelineAutofillRangeHint(int count) {
    return 'Los números de fotograma son los que muestra la línea de tiempo (del 1 al $count). Se recuerda el último intervalo elegido en cada proyecto.';
  }

  @override
  String get timelineAutofillProgressTitle => 'Ejecutando relleno automático';

  @override
  String timelineAutofillProgressSubtitle(int count) {
    return '$count fotogramas';
  }

  @override
  String timelineAutofillCompleteSnackbar(int count) {
    return 'Relleno automático completado ($count procesados)';
  }

  @override
  String get smartAutofillMethodTraditionalTitle =>
      'Relleno automático clásico';

  @override
  String get smartAutofillMethodTraditionalHint =>
      'Rellena las zonas delimitadas en la capa de línea de cada parte';

  @override
  String get smartAutofillMethodTitle => 'Colorear todas las partes a la vez';

  @override
  String get smartAutofillMethodHint =>
      'Colorea pelo, piel, ropa y más desde el dibujo de líneas habitual, sin separar ni cerrar el contorno de cada parte';

  @override
  String get smartAutofillDialogTitle => 'Colorear todas las partes a la vez';

  @override
  String get smartAutofillDialogNote =>
      'Elige una parte y traza una marca corta dentro de ella. Todo el dibujo de líneas forma los límites, y las zonas separadas por mechones o pliegues siguen siendo la misma parte. Usa «Límite invisible» solo donde no haya línea de límite (nunca aparece en la imagen final).';

  @override
  String get smartAutofillPresetLabel => 'Ajuste de relleno automático';

  @override
  String get smartAutofillBackground => 'Fondo';

  @override
  String get smartAutofillDivider => 'Límite invisible';

  @override
  String get smartAutofillEraser => 'Borrar';

  @override
  String get smartAutofillUndoStroke => 'Deshacer trazo';

  @override
  String get smartAutofillClearStrokes => 'Borrar todo';

  @override
  String get smartAutofillReferenceLayers => 'Capas usadas como límites';

  @override
  String get smartAutofillReferenceNote =>
      'Todas las capas de línea de relleno automático, incluidas las ocultas, se combinan como límites. Las capas normales visibles solo se usan cuando no hay línea de relleno automático.';

  @override
  String get smartAutofillReviewLegend =>
      'Las zonas rayadas son inciertas: revísalas';

  @override
  String get smartAutofillNeedSeed =>
      'Traza dentro de al menos una parte que quieras colorear';

  @override
  String get smartAutofillRunButton => 'Colorear con estas marcas';

  @override
  String get smartAutofillProgressTitle => 'Coloreando todas las partes';

  @override
  String smartAutofillCompleteSnackbar(int count) {
    return 'Colorear todas las partes terminó ($count fotogramas)';
  }

  @override
  String smartAutofillReviewSnackbar(int count) {
    return '$count fotogramas necesitan revisión. Añade marcas y vuelve a ejecutar desde uno de ellos para corregirlos';
  }

  @override
  String smartAutofillSkippedSnackbar(int count) {
    return 'No se pudieron colorear $count fotogramas de escenas sin fotograma marcado';
  }

  @override
  String get timelineEffectTypeFade => 'Desvanecimiento';

  @override
  String get timelineEffectTypeGaussianBlur => 'Desenfoque gaussiano';

  @override
  String get timelineEffectTypeLensBlur => 'Desenfoque de lente';

  @override
  String get timelineEffectTypeMosaic => 'Mosaico';

  @override
  String get timelineEffectTypeChromaticAberration => 'Aberración cromática';

  @override
  String get timelineEffectTypeNoise => 'Ruido';

  @override
  String get timelineEffectTypeSepia => 'Sepia';

  @override
  String get timelineEffectTypeAnimeStyle => 'Estilo anime';

  @override
  String get timelineEffectTypeRetroAnime => 'Anime retro';

  @override
  String get timelineEffectTypeCrt => 'Tubo de rayos catódicos';

  @override
  String get timelineEffectTypeAnimatedNoise => 'Ruido animado';

  @override
  String get timelineEffectTypeRain => 'Lluvia';

  @override
  String get timelineEffectFilterEmptyState =>
      'No hay filtros\nToca + Añadir para crear uno';

  @override
  String get timelineRangeStartLabel => 'Inicio';

  @override
  String get timelineRangeEndLabel => 'Fin';

  @override
  String get timelineEffectSizeLabel => 'Tamaño';

  @override
  String get timelineEffectStrengthLabel => 'Intensidad';

  @override
  String get timelineEffectFadeLengthLabel => 'Duración del fundido';

  @override
  String get timelineEffectAmountLabel => 'Cantidad';

  @override
  String get timelineEffectGrainSizeLabel => 'Tamaño del grano';

  @override
  String get timelineEffectRainIntensityLabel => 'Intensidad';

  @override
  String get timelineEffectRainSpeedLabel => 'Velocidad';

  @override
  String get timelineEffectRainSizeLabel => 'Tamaño de gota';

  @override
  String get timelineEffectWindAngleLabel => 'Ángulo del viento';

  @override
  String get timelineEffectTypeFog => 'Niebla';

  @override
  String get timelineEffectTypeSnow => 'Nieve y pétalos';

  @override
  String get timelineEffectTypeSparkle => 'Destellos';

  @override
  String get timelineEffectTypeHeatHaze => 'Ondas de calor';

  @override
  String get timelineEffectNoiseKindFilmGrain => 'Grano de película';

  @override
  String get timelineEffectNoiseKindStatic => 'Estática de TV';

  @override
  String get timelineEffectNoiseKindColor => 'Ruido de color';

  @override
  String get timelineEffectNoiseKindOldFilm => 'Película antigua';

  @override
  String get timelineEffectNoiseKindGlitch => 'Fallo digital';

  @override
  String get timelineEffectNoiseHintFilmGrain =>
      'Grano fino como el de la película, que cambia en cada fotograma.';

  @override
  String get timelineEffectNoiseHintStatic =>
      'Una estática en blanco y negro, como la de un televisor sin señal, cubre la imagen mientras una franja clara baja lentamente.';

  @override
  String get timelineEffectNoiseHintColor =>
      'Granos rojos, verdes y azules que cambian en cada fotograma.';

  @override
  String get timelineEffectNoiseHintOldFilm =>
      'Aparecen polvo, pelos y rayas verticales como en una película antigua, y el brillo parpadea un poco.';

  @override
  String get timelineEffectNoiseHintGlitch =>
      'Franjas horizontales de la imagen se desplazan hacia los lados y los colores se separan, como si la señal fallara. Algunos fotogramas quedan en calma.';

  @override
  String get timelineEffectFogDensityLabel => 'Densidad';

  @override
  String get timelineEffectFogSizeLabel => 'Tamaño de la niebla';

  @override
  String get timelineEffectFlowDirectionLabel => 'Dirección del flujo';

  @override
  String get timelineEffectFogGroundLabel => 'Acumular abajo';

  @override
  String get timelineEffectFogHint =>
      'La niebla avanza lentamente sobre la imagen mientras cambia de forma. Sube «Acumular abajo» para reunir la niebla en la parte inferior de la imagen.';

  @override
  String get timelineEffectFallingSnow => 'Nieve';

  @override
  String get timelineEffectFallingPetals => 'Pétalos';

  @override
  String get timelineEffectFallingConfetti => 'Confeti';

  @override
  String get timelineEffectFallingAmountLabel => 'Cantidad';

  @override
  String get timelineEffectSnowHint =>
      'La nieve, los pétalos o el confeti caen con profundidad: las piezas más cercanas son más grandes y caen más rápido. El confeti elige sus propios colores.';

  @override
  String get timelineEffectTwinkleLabel => 'Parpadeo';

  @override
  String get timelineEffectSparkleHint =>
      'Puntos de luz suben lentamente y parpadean. Sirven para luciérnagas, magia o polvo que flota en la luz.';

  @override
  String get timelineEffectHazeFinenessLabel => 'Finura de las ondas';

  @override
  String get timelineEffectHazeRangeLabel => 'Altura desde abajo';

  @override
  String get timelineEffectHeatHazeHint =>
      'La imagen tiembla como si se viera a través del aire caliente. Baja «Altura desde abajo» para que solo tiemble la parte inferior. También sirve para la ondulación bajo el agua.';

  @override
  String get timelineEffectTypeCustomScatter => 'Dispersión personalizada';

  @override
  String get timelineEffectScatterHint =>
      'Elige una imagen y dispérsala con el movimiento que quieras. Sin imagen se dispersan estrellas. Densidad 1 = una sola copia.';

  @override
  String get timelineEffectScatterDensity => 'Densidad (cantidad)';

  @override
  String get timelineEffectScatterRandomness => 'Aleatoriedad del movimiento';

  @override
  String get timelineEffectScatterTwinkle => 'Parpadeo';

  @override
  String get timelineEffectScatterTwinkleSpeed => 'Velocidad del parpadeo';

  @override
  String get timelineEffectScatterSway => 'Balanceo';

  @override
  String get timelineEffectScatterSizeVariation => 'Variación de tamaño';

  @override
  String get timelineEffectScatterRotation => 'Rotación';

  @override
  String get timelineEffectScatterRotationSpeed => 'Velocidad de giro';

  @override
  String get timelineEffectScatterOpacity => 'Opacidad';

  @override
  String get timelineEffectScatterAreaWidth => 'Ancho del área';

  @override
  String get timelineEffectScatterAreaHeight => 'Alto del área';

  @override
  String get timelineEffectScatterAreaCenterX => 'Centro del área (horizontal)';

  @override
  String get timelineEffectScatterAreaCenterY => 'Centro del área (vertical)';

  @override
  String get timelineEffectScatterLifetime => 'Vida (fotogramas, 0 = sin fin)';

  @override
  String get timelineEffectScatterGravity => 'Gravedad';

  @override
  String get timelineEffectScatterWind => 'Viento';

  @override
  String get timelineEffectScatterHueShift => 'Cambio de color';

  @override
  String get timelineEffectScatterColorVariation => 'Variación de color';

  @override
  String get timelineEffectScatterFlip => 'Mezclar copias espejo';

  @override
  String get timelineEffectScatterBlendAdd => 'Mezclar como luz';

  @override
  String get timelineEffectScatterChooseImage => 'Elegir una imagen';

  @override
  String get timelineEffectScatterClearImage => 'Volver a las estrellas';

  @override
  String get timelineEffectScatterReshuffle => 'Reordenar';

  @override
  String get timelineEffectScatterImportCard => 'Cargar una tarjeta compartida';

  @override
  String get timelineEffectScatterNoPreset => 'Aún no hay ajustes guardados';

  @override
  String get timelineEffectScatterMove => 'Moverse';

  @override
  String get timelineEffectScatterSavePromptTitle =>
      '¿Guardar este contenido personalizado?';

  @override
  String get timelineEffectScatterSavePromptHint =>
      'Ponle un nombre y se añadirá a la lista de filtros de efecto para elegirlo la próxima vez.';

  @override
  String get timelineEffectScatterSaveAndApply => 'Guardar y aplicar';

  @override
  String get timelineColorLabel => 'Color';

  @override
  String get timelineColorBlack => 'Negro';

  @override
  String get timelineColorWhite => 'Blanco';

  @override
  String get timelineColorCustom => 'Personalizado';

  @override
  String get timelineFadeColorDialogTitle => 'Color del desvanecimiento';

  @override
  String get timelineAddFilterDialogTitle => 'Añadir filtro';

  @override
  String get timelineClipVolumeLabel => 'Volumen';

  @override
  String get timelineClipFadeInLabel => 'Entrada gradual';

  @override
  String get timelineClipFadeOutLabel => 'Salida gradual';

  @override
  String get timelineClipUseStartLabel => 'Inicio de uso F';

  @override
  String get timelineClipUseEndLabel => 'Fin de uso F';

  @override
  String get timelineClipSpeedLabel => 'Velocidad';

  @override
  String get timelineClipSpeedInvalid => 'Introduce un número entre 0,01 y 100';

  @override
  String get timelineClipSpeedOverlap =>
      'No se cambió: a esta velocidad el clip se superpondría a otro clip de la misma fila.';

  @override
  String get timelineClipSpeedPastSceneEnd =>
      'No se cambió: a esta velocidad el clip pasaría del final de la escena. Alarga primero la escena.';

  @override
  String get timelineClipSpeedKeyframeClash =>
      'Esta velocidad no es posible: dos fotogramas clave caerían en el mismo fotograma.';

  @override
  String timelineClipSpeedEndPreview(int before, int after) {
    return 'Fotograma final: F$before → F$after';
  }

  @override
  String get timelineClipSpeedSoundNote =>
      'A velocidades altas el sonido se entiende mal (la vista previa y la exportación suenan igual). Puedes silenciarlo si no lo necesitas.';

  @override
  String get timelineClipSpeedMute => 'Silenciar el sonido';

  @override
  String get timelinePlaybackSkipNotice =>
      'La reproducción no da abasto y se saltan algunos fotogramas (la exportación los tiene todos).';

  @override
  String timelinePreviewOutputFps(int output, int work) {
    return 'Reproduciendo a $output fps, como la exportación (la obra es de $work fps)';
  }

  @override
  String timelinePreviewWorkFps(int fps) {
    return 'Volver a los $fps fps de la obra';
  }

  @override
  String get timelineCameraFrameAlreadyHasKeyframe =>
      'Este fotograma ya tiene un fotograma clave de cámara.';

  @override
  String timelineCameraKfTitle(int n) {
    return 'Fotograma clave de cámara: F$n';
  }

  @override
  String get timelineCameraMoveXLabel => 'Movimiento X';

  @override
  String get timelineCameraMoveYLabel => 'Movimiento Y';

  @override
  String get timelineCameraZoomLabel => 'Zoom';

  @override
  String get timelineCameraRotationLabel => 'Rotación';

  @override
  String get layerPanelKeyframeLabel => 'Animación (fotogramas clave)';

  @override
  String layerKeyframeSheetTitle(String name) {
    return 'Fotogramas clave de $name';
  }

  @override
  String get layerKeyframeSheetDesc =>
      'Define la posición, escala y rotación de esta capa por fotograma; los fotogramas clave se interpolan automáticamente. El dibujo de la capa en sí no cambia.';

  @override
  String layerKeyframeAddAtCurrentFrame(int n) {
    return 'Añadir en el fotograma actual (F$n)';
  }

  @override
  String layerKeyframeOverwriteConfirmBody(int n) {
    return 'F$n ya tiene un fotograma clave. Al sobrescribirlo, su posición, escala, rotación y easing se reemplazarán por los nuevos valores.';
  }

  @override
  String get layerKeyframeOverwriteAction => 'Sobrescribir';

  @override
  String layerKeyframeDeleteConfirmBody(int n) {
    return '¿Eliminar el fotograma clave de F$n? Puedes restaurarlo con «Deshacer» abajo.';
  }

  @override
  String layerKeyframeDeletedNotice(int n) {
    return 'Fotograma clave de F$n eliminado';
  }

  @override
  String get layerKeyframeEmpty =>
      'Aún no hay fotogramas clave. Añade uno con el botón de arriba.';

  @override
  String get layerKeyframeScaleShort => 'Escala';

  @override
  String get layerKeyframeRotationShort => 'Rot.';

  @override
  String layerKeyframeEditTitle(int n) {
    return 'Fotograma clave: F$n';
  }

  @override
  String get layerKeyframeFrameLabel => 'Fotograma';

  @override
  String get layerKeyframeScaleLabel => 'Escala';

  @override
  String get layerKeyframeRotationLabel => 'Rotación';

  @override
  String get layerKeyframeOpacityLabel => 'Opacidad';

  @override
  String get layerKeyframeScaleXLabel => 'Escala X';

  @override
  String get layerKeyframeScaleYLabel => 'Escala Y';

  @override
  String get layerKeyframeAnchorXLabel => 'Ancla X';

  @override
  String get layerKeyframeAnchorYLabel => 'Ancla Y';

  @override
  String get layerKeyframePositionXLabel => 'Posición X';

  @override
  String get layerKeyframePositionYLabel => 'Posición Y';

  @override
  String get layerKeyframeRotationXLabel => 'Rotación X';

  @override
  String get layerKeyframeRotationYLabel => 'Rotación Y';

  @override
  String get layerKeyframeSkewXLabel => 'Inclinación X';

  @override
  String get layerKeyframeSkewYLabel => 'Inclinación Y';

  @override
  String layerTransformWholeHint(String menu) {
    return 'Se usan el mismo tamaño y ángulo en toda la capa. Para animarla, usa «$menu» en el modo línea de tiempo.';
  }

  @override
  String get layerKeyframeEasingLabel =>
      'Transición al siguiente fotograma clave';

  @override
  String get layerKeyframeEasingLinear => 'Uniforme';

  @override
  String get layerKeyframeEasingEaseIn => 'Entrada suave (empieza lento)';

  @override
  String get layerKeyframeEasingEaseOut => 'Salida suave (termina lento)';

  @override
  String get layerKeyframeEasingEaseInOut => 'Entrada y salida suaves';

  @override
  String get layerKeyframeEasingBounceOut => 'Rebote';

  @override
  String get layerKeyframeEasingHold => 'Mantener';

  @override
  String get layerKeyframeEasingEaseOutBack => 'Sobrepasar y volver';

  @override
  String get layerKeyframeEasingEaseInBack => 'Retroceder y avanzar';

  @override
  String get keyframeGraphEditor => 'Gráfico';

  @override
  String get keyframeMotionPath => 'Ruta de movimiento';

  @override
  String get keyframeCopyKeys => 'Copiar';

  @override
  String get keyframePasteKeys => 'Pegar';

  @override
  String get keyframeReverseKeys => 'Invertir';

  @override
  String get keyframeLoopKeys => 'Bucle';

  @override
  String get keyframePingPong => 'Ida y vuelta';

  @override
  String get keyframeValueGraph => 'Valor';

  @override
  String get keyframeSpeedGraph => 'Velocidad';

  @override
  String get keyframeGraphHint =>
      'Arrastra puntos para valores y asas para la curva';

  @override
  String get layerPanelMenuNullLayer => 'Capa nula (solo control)';

  @override
  String layerPanelDefaultNullName(int n) {
    return 'Nulo $n';
  }

  @override
  String get keyframePropertiesLabel => 'Qué mueve esta clave';

  @override
  String get keyframePropertyPosition => 'Posición';

  @override
  String get keyframePropertyAnchor => 'Centro';

  @override
  String get keyframePropertySkew => 'Inclinación';

  @override
  String get filterKeyframeLabel => 'Claves de valor';

  @override
  String filterKeyframeAddAtFrame(int n) {
    return 'Registrar valores en el fotograma actual (F$n)';
  }

  @override
  String get filterKeyframeHint =>
      'Los valores entre registros se conectan automáticamente. Cambiar un control en un fotograma registrado actualiza ese registro.';

  @override
  String get keyframePathHint => 'Arrastra los puntos para moverlos';

  @override
  String get layerParentLabel => 'Capa padre';

  @override
  String get layerParentNone => 'Ninguna';

  @override
  String get boneSheetTitle => 'Huesos';

  @override
  String get boneAddJoint => 'Añadir articulación';

  @override
  String get boneDeleteJoint => 'Eliminar articulación';

  @override
  String get boneAssignLayer => 'Capa a mover';

  @override
  String get boneNoLayer => 'Ninguna (control)';

  @override
  String get bonePoseKey => 'Clave de pose en este fotograma';

  @override
  String get boneAngleLabel => 'Ángulo de la articulación';

  @override
  String get boneIkLabel => 'IK (arrastrar la punta)';

  @override
  String get boneMeshLabel => 'Deformación de malla';

  @override
  String get boneStiffnessLabel => 'Rigidez';

  @override
  String get boneHint =>
      'Arrastra las articulaciones. Las nuevas serán hijas de la seleccionada';

  @override
  String get boneLengthLabel => 'Longitud';

  @override
  String get layerPanelGroupTooltip => 'Agrupar';

  @override
  String get layerPanelShowSelectedTooltip =>
      'Mostrar todas las capas seleccionadas';

  @override
  String get layerPanelHideSelectedTooltip =>
      'Ocultar todas las capas seleccionadas';

  @override
  String get layerPanelGroupDefaultName => 'Nuevo grupo';

  @override
  String layerPanelGroupMembershipLabel(String name) {
    return 'Grupo: $name';
  }

  @override
  String get layerPanelGroupLeaveAction => 'Salir';

  @override
  String frameStripHoldDialogTitle(int n) {
    return 'F$n: duración en fotogramas';
  }

  @override
  String get frameStripHoldMenuItem => 'Fotogramas de espera';

  @override
  String get frameStripHoldShiftTitle => 'Desplazar los fotogramas siguientes';

  @override
  String get frameStripHoldShiftSubtitle =>
      'Al añadir celdas, los fotogramas siguientes se mueven hacia atrás; al quitarlas, se adelantan. La duración de la obra cambia.';

  @override
  String get frameStripHoldOverwriteTitle =>
      'Sobrescribir los fotogramas siguientes';

  @override
  String get frameStripHoldOverwriteSubtitle =>
      'Al añadir celdas, los fotogramas siguientes se sustituyen por este dibujo. La duración de la obra no cambia. Las celdas que quites quedan como fotogramas vacíos.';

  @override
  String frameStripHeldCellLabel(int n) {
    return 'Celda que mantiene el dibujo de F$n';
  }

  @override
  String get frameStripTimelineModeLabel => 'Línea de tiempo';

  @override
  String get frameStripBulkAddTitle => 'Añadir fotogramas en bloque';

  @override
  String get frameStripBulkAddHint => 'Mantén pulsado para añadir varios';

  @override
  String get frameStripBulkAddUnit => 'fotogramas';

  @override
  String get progressDialogAdLoading => 'Cargando anuncio…';

  @override
  String get adMockPlaceholderLabel =>
      'Banner publicitario (maqueta de prueba de ubicación)';

  @override
  String get adMediumRectangleMockPlaceholderLabel =>
      'Anuncio rectangular mediano (maqueta de ubicación 300×250)';

  @override
  String get houseAdPremiumTitle => 'NIARIM Premium';

  @override
  String get houseAdPremiumSubtitle => 'Desde 550 ¥/mes';

  @override
  String get houseAdPremiumCta => 'Ver ventajas';

  @override
  String get houseAdPremiumFeatures =>
      'Sin anuncios · Marca final activable · Curva de tonos · Vídeos de hasta 2 h · Marca de agua · Automatización';

  @override
  String get houseAdYoutubeTitle => 'YouTube oficial de MIRANIMA';

  @override
  String get houseAdYoutubeSubtitle => '@MIRANIMA_App | Ejemplos y PV oficial';

  @override
  String get houseAdYoutubeCta => 'Ver videos';

  @override
  String get houseAdXTitle => 'X oficial de MIRANIMA';

  @override
  String get houseAdXSubtitle => 'Novedades y avisos';

  @override
  String get houseAdXCta => 'Ver novedades';

  @override
  String get houseAdTiktokTitle => 'TikTok oficial de MIRANIMA';

  @override
  String get houseAdTiktokSubtitle => 'Videos cortos de ejemplo';

  @override
  String get houseAdTiktokCta => 'Ver obras';

  @override
  String get houseAdInstagramTitle => 'Instagram oficial de MIRANIMA';

  @override
  String get houseAdInstagramSubtitle => 'Obras y proceso de creación';

  @override
  String get houseAdInstagramCta => 'Ver obras';

  @override
  String get houseAdNiarimHpTitle => 'Sitio oficial de NIARIM';

  @override
  String get houseAdNiarimHpSubtitle =>
      'niarim.miranima-studio.com | Funciones';

  @override
  String get houseAdHpCta => 'Ir al sitio';

  @override
  String get houseAdMiranimaHpTitle => 'Sitio oficial de MIRANIMA';

  @override
  String get houseAdMiranimaHpSubtitle =>
      'miranima-studio.com | Sobre el desarrollador';

  @override
  String get progressDialogTipLabel => 'Consejo';

  @override
  String get progressDialogPreviousTip => 'Consejo anterior';

  @override
  String get progressDialogNextTip => 'Consejo siguiente';

  @override
  String get legalLastUpdated =>
      'Última actualización: 17 de diciembre de 2026';

  @override
  String get legalConsentTitle =>
      'Términos de Servicio y Política de privacidad';

  @override
  String get legalConsentBody =>
      'Antes de comprar Premium, iniciar sesión con una cuenta de Google o publicar en la Plaza de Obras, acepte los Términos de Servicio y la Política de privacidad. La versión aceptada y la fecha y hora se registran en este dispositivo.';

  @override
  String get legalConsentReadTerms => 'Leer los Términos de Servicio';

  @override
  String get legalConsentReadPrivacy => 'Leer la Política de privacidad';

  @override
  String get legalConsentAgree => 'Aceptar y continuar';

  @override
  String get premiumAutoRenewNote =>
      'Los planes mensual y anual se renuevan automáticamente hasta que los canceles. Puedes cancelarlos en cualquier momento en Google Play, en «Pagos y suscripciones».';

  @override
  String get licenseTermsArt1Title => 'Artículo 1 (Aplicación)';

  @override
  String get licenseTermsArt1Body =>
      'Estos Términos de Servicio (los «Términos») establecen las condiciones de uso de la aplicación «NIARIM» (la «Aplicación»). El usuario deberá aceptar estos Términos antes de utilizar la Aplicación. El uso de la Aplicación implica la aceptación de estos Términos. Antes de comprar funciones premium, iniciar sesión con una cuenta de Google o publicar en la Plaza de Obras, la Aplicación solicita la aceptación de estos Términos y de la Política de privacidad, y registra en el dispositivo la versión aceptada y la fecha y hora.';

  @override
  String get licenseTermsArt2Title =>
      'Artículo 2 (Requisitos de uso / entorno compatible)';

  @override
  String get licenseTermsArt2Body =>
      '1. Para más información sobre las versiones de sistema operativo compatibles y el entorno operativo recomendado de la Aplicación, consulte la tienda de distribución correspondiente y la información mostrada dentro de la Aplicación.\n2. Procuramos que la Aplicación funcione de forma fluida en dispositivos de muy diversas prestaciones; no obstante, según el rendimiento del dispositivo, la versión del sistema operativo, el espacio de almacenamiento disponible, la configuración y otras condiciones de uso, algunas funciones pueden verse limitadas o no funcionar correctamente.\n3. Los menores de edad deberán contar con el consentimiento de sus padres o tutores legales antes de usar las funciones que impliquen facilitar información personal, como iniciar sesión, publicar o usar las funciones de pago.\n4. La Aplicación se ofrece para Android (Google Play) y Windows (Microsoft Store). Las funciones disponibles y su tratamiento —como si se muestran anuncios, las notificaciones push y la forma de comprar o cancelar— pueden diferir según la plataforma, tal como se indica en las disposiciones correspondientes de estas condiciones y de la política de privacidad.';

  @override
  String get licenseTermsArt3Title => 'Artículo 3 (Actos prohibidos)';

  @override
  String get licenseTermsArt3Body =>
      'Al utilizar la Aplicación, el usuario no podrá:\n・Realizar actos contrarios a la ley o al orden público\n・Vulnerar los derechos de autor, marcas u otros derechos de propiedad intelectual, el derecho a la propia imagen, la privacidad u otros derechos o intereses de la Aplicación, del desarrollador o de terceros\n・Descompilar, desensamblar, aplicar ingeniería inversa o realizar cualquier otro análisis de la Aplicación (salvo en los casos permitidos por la ley)\n・Modificar, duplicar o redistribuir la Aplicación sin autorización\n・Acceder sin autorización a la Aplicación o a la infraestructura que la sustenta, imponerle una carga excesiva o interferir de cualquier otro modo en su funcionamiento normal\n・Realizar cualquier otro acto que el desarrollador considere razonablemente inapropiado\n\nAl publicar en la Plaza de Obras, añadir etiquetas, denunciar contenido o utilizar de otro modo la Función Comunitaria, el usuario no podrá publicar los siguientes contenidos ni realizar los siguientes actos:\n・Contenido que constituya explotación o abuso sexual infantil, o que represente o solicite a un menor con fines sexuales, solicitar contacto sexual, encuentros o la facilitación de información personal a menores, o contenido de IA generativa que represente a un menor como objeto sexual\n・Contenido sexualmente explícito\n・Contenido o actos que constituyan discriminación, odio, amenazas, acoso, intimidación o difamación\n・Contenido o actos que vulneren la privacidad de otra persona, como divulgar sin su consentimiento su dirección, datos de contacto, identificadores u otra información personal\n・Contenido excesivamente violento\n・Contenido o actos que fomenten o inciten a la autolesión, el suicidio, actos peligrosos u otros actos ilícitos o dañinos\n・Contenido o actos que constituyan spam, fraude, suplantación de identidad, o publicidad o captación ajena al contenido de la obra\nEl desarrollador podrá, conforme al artículo 12, apartado 5, ocultar, eliminar o suspender la publicación de obras, etiquetas u otros contenidos que estén comprendidos, o puedan estarlo, en alguno de los supuestos anteriores, o adoptar otras medidas necesarias.';

  @override
  String get licenseTermsArt4Title =>
      'Artículo 4 (Derechos sobre el contenido creado)';

  @override
  String get licenseTermsArt4Body =>
      '1. Los derechos de autor y demás derechos relativos a las ilustraciones, animaciones y demás contenidos que el usuario cree mediante la Aplicación (incluidos los datos de proyecto, las imágenes y vídeos exportados, etc.; en adelante, el «Contenido creado») corresponden, en la medida permitida por la ley, al usuario o al tercero titular de los derechos sobre dicho contenido.\n2. La Aplicación no ofrece ninguna función para transmitir, recopilar o sincronizar el Contenido creado con los servidores del desarrollador. Los datos de proyecto se almacenan, en principio, únicamente en el dispositivo del usuario. (Incluso al publicar una obra en la Plaza de Obras, el archivo de vídeo en sí se envía a YouTube a través de la propia cuenta de Google del usuario y no se envía a los servidores del desarrollador. Lo que se gestiona en los servidores del desarrollador es la información necesaria para identificar y mostrar una obra publicada (ID del vídeo de YouTube, título, estadísticas, información de denuncias, etc.) y el NIARIM User ID. Para más información, véase el artículo 12.)\n3. Con independencia de si el Contenido creado se elaboró con la versión gratuita o con la versión premium, el desarrollador no restringirá su uso comercial en función de la tarifa de uso de la Aplicación o de la edición utilizada (las diferencias entre la versión gratuita y la premium se limitan a aspectos funcionales como la visualización de la marca final o el límite de duración de exportación).\n4. No obstante lo dispuesto en el párrafo anterior, las fuentes, imágenes, materiales y demás elementos que el usuario añada a la Aplicación y sobre los que terceros posean derechos quedarán sujetos a sus respectivas condiciones de uso (artículo 5).';

  @override
  String get licenseTermsArt5Title =>
      'Artículo 5 (Fuentes incluidas y materiales añadidos)';

  @override
  String get licenseTermsArt5Body =>
      '1. Las fuentes y demás materiales incluidos en la Aplicación se utilizan conforme a las condiciones de licencia indicadas en esta pantalla, en «Fuentes utilizadas».\n2. En cuanto a los derechos relativos a las fuentes, imágenes, tramas, sellos y demás materiales que el propio usuario registre o cargue en la Aplicación, este será responsable de obtener los derechos o permisos necesarios y de utilizarlos de forma lícita.\n3. Si surgiera una disputa con un tercero derivada del uso por parte del usuario de materiales de terceros, la indemnización por daños se regirá por el artículo 10.';

  @override
  String get licenseTermsArt6Title =>
      'Artículo 6 (Funciones premium / facturación)';

  @override
  String get licenseTermsArt6Body =>
      '1. Además de las funciones disponibles de forma gratuita, la Aplicación ofrece funciones premium que pueden utilizarse mediante compras dentro de la aplicación (un plan mensual, un plan anual u otros planes premium).\n2. El precio, el contenido, el método de compra y demás condiciones de las funciones premium serán los que se muestren dentro de la Aplicación o en la tienda de distribución en el momento de la compra. (Por ejemplo, 550 ¥ al mes (impuestos incluidos) y 5.500 ¥ al año (impuestos incluidos). Prevalece lo mostrado en la pantalla de confirmación de compra.)\n3. El plan mensual y el plan anual son suscripciones. Salvo que el usuario la cancele, la suscripción se renueva automáticamente por el mismo período al final de cada período, y el precio vigente en el momento de la renovación se cobra a través de la tienda de distribución.\n4. Cancele una suscripción en la plataforma donde la compró. Si la compró en Google Play, puede cancelarla en cualquier momento en la aplicación Google Play, en «Pagos y suscripciones» > «Suscripciones». Si la compró en Microsoft Store, puede cancelarla en cualquier momento desde «Servicios y suscripciones» de su cuenta de Microsoft (https://account.microsoft.com/services). En ambos casos, tras la cancelación la suscripción no se renueva y las funciones premium siguen disponibles hasta el final del período ya pagado. Desinstalar la Aplicación no cancela una suscripción. Podrá cancelar en cualquier momento hasta la fecha y hora de la próxima renovación. Las funciones premium estarán disponibles inmediatamente después de completar la compra. Están vinculadas a la misma cuenta de NIARIM, no a la plataforma de compra, y pueden utilizarse tanto en Android como en Windows. Una compra, cancelación, reembolso o caducidad puede tardar hasta 7 días en reflejarse, según la plataforma y el momento de la siguiente verificación.\n5. Las cancelaciones, reembolsos y demás cuestiones relativas al pago posteriores a la compra se rigen por las normas de la plataforma de compra (Google Play para las compras de Google Play, y Microsoft Store para las compras de Microsoft Store) y por la ley aplicable. Cuando se confirma un reembolso o una caducidad, las funciones premium se detienen en la siguiente verificación y pueden seguir disponibles en otra plataforma hasta 7 días, hasta que el cambio se refleje.\n6. El desarrollador podrá modificar el contenido de las funciones premium por motivos razonables, como cambios legislativos, necesidades técnicas o mejoras de la Aplicación. Cuando se realice un cambio significativo, se lo notificará con antelación, en la medida de lo razonablemente posible, dentro de la Aplicación o por otro medio adecuado.\n7. Los ópalos son puntos para canjear por beneficios, concedidos gratuitamente mediante bonos de inicio de sesión, misiones, la visualización de anuncios elegibles y otros métodos que determine el desarrollador. Los ópalos no pueden comprarse y no son moneda, créditos monetarios ni instrumentos de pago prepago; no pueden convertirse en efectivo, reembolsarse ni canjearse por efectivo o equivalente. Aunque se muestre un tipo de referencia, no se garantiza ningún valor en efectivo.\n8. Los ópalos solo pueden utilizarse en la cuenta a la que fueron concedidos y no pueden transferirse, prestarse, venderse ni darse en garantía. Los ópalos pueden caducar, cancelarse o deducirse en caso de eliminación de la cuenta, desvinculación de la cuenta, finalización del servicio, adquisición fraudulenta o concesión errónea.\n9. El número de ópalos necesario para un canje y el contenido y el período del beneficio son los mostrados en la pantalla de canje. Una vez completado el canje, este no se cancelará ni se devolverán los ópalos, salvo que la ley lo exija o exista una causa atribuible al desarrollador.\n10. Si se modifican las condiciones de concesión o canje de ópalos, el desarrollador lo notificará con antelación e indicará claramente cómo se tratarán los ópalos ya poseídos.\nPara la información prevista en la Ley japonesa de Transacciones Comerciales Específicas, consulte la página «Aviso según la Ley de Transacciones Comerciales Específicas» del sitio web oficial.';

  @override
  String get licenseTermsArt7Title => 'Artículo 7 (Publicidad)';

  @override
  String get licenseTermsArt7Body =>
      '1. En la versión gratuita, pueden mostrarse anuncios a través de servicios publicitarios de terceros en los entornos donde se muestran anuncios (como Android). Actualmente no se muestran anuncios en la versión de Windows.\n2. La obtención, el uso y demás tratamientos de la información por parte de los proveedores de publicidad se rigen por la política de privacidad de cada proveedor correspondiente.\n3. Si en el futuro se añaden anuncios en un entorno donde actualmente no se muestran, como Windows, la política de privacidad y los documentos relacionados se actualizarán y se avisará dentro de la Aplicación o por otro medio adecuado antes de añadirlos.';

  @override
  String get licenseTermsArt8Title =>
      'Artículo 8 (Tratamiento de la información)';

  @override
  String get licenseTermsArt8Body =>
      '1. La Aplicación no ofrece ninguna función para transmitir o recopilar en los servidores del desarrollador las ilustraciones, animaciones y demás contenidos, ni los datos de proyecto, creados por el usuario. Estos se almacenan, en principio, únicamente en el dispositivo del usuario, y dado que el desarrollador no dispone de ninguna función para almacenar estos contenidos por su cuenta, no existe el concepto de un plazo de conservación por parte del desarrollador.\n2. El tratamiento de la información del usuario —incluida la información recopilada por los servicios de terceros integrados en la Aplicación (como la publicidad y las compras dentro de la aplicación)— se rige por la Política de Privacidad establecida por separado.\n3. Si desinstala la Aplicación, se eliminarán los datos almacenados en su dispositivo (proyectos, ajustes, fuentes añadidas, etc.).';

  @override
  String get licenseTermsArt9Title =>
      'Artículo 9 (Suspensión, modificación y finalización del servicio)';

  @override
  String get licenseTermsArt9Body =>
      '1. El desarrollador podrá suspender temporalmente la prestación total o parcial de la Aplicación al realizar tareas de mantenimiento, actualización o corrección, en caso de fallos en la infraestructura de prestación del servicio o por otras circunstancias inevitables.\n2. El desarrollador podrá modificar el contenido de la Aplicación o poner fin a su prestación cuando lo considere necesario.\n3. En los casos previstos en los dos párrafos anteriores, el desarrollador lo comunicará con antelación, en la medida de lo posible, dentro de la Aplicación o por otros medios adecuados, salvo en casos urgentes.\n4. La indemnización por los daños que el usuario sufra como consecuencia de las modificaciones, suspensiones o finalizaciones previstas en este artículo se regirá por el artículo 10.';

  @override
  String get licenseTermsArt10Title =>
      'Artículo 10 (Exención de responsabilidad)';

  @override
  String get licenseTermsArt10Body =>
      '1. El desarrollador no garantiza que la Aplicación esté libre de defectos de hecho o de derecho (incluidos aspectos de seguridad, fiabilidad, exactitud, integridad, idoneidad para un fin concreto, o ausencia de errores o fallos).\n2. El usuario utilizará la Aplicación bajo su propia responsabilidad. Los datos pueden perderse debido a averías del dispositivo, errores de manejo, actualizaciones del sistema operativo u otras circunstancias, por lo que se recomienda realizar copias de seguridad periódicas del trabajo en curso mediante las funciones de exportación y de compartir, entre otras.\n3. Si el dolo o la negligencia grave del desarrollador causa daños al usuario, el desarrollador indemnizará dichos daños.\n4. Si la negligencia leve del desarrollador (cualquier negligencia distinta de la negligencia grave) causa daños al usuario, el desarrollador indemnizará únicamente los daños directos y ordinarios efectivamente sufridos por el usuario.';

  @override
  String get licenseTermsArt11Title =>
      'Artículo 11 (Modificación de estos Términos)';

  @override
  String get licenseTermsArt11Body =>
      '1. El desarrollador podrá modificar estos Términos en caso de cambios en la legislación aplicable, cambios en el contenido de la Aplicación u otras circunstancias que considere necesarias.\n2. Al modificar estos Términos, el desarrollador comunicará con antelación el contenido de la modificación y su fecha de entrada en vigor, dentro de la Aplicación o por otros medios adecuados.\n3. Los Términos modificados se aplicarán, en la medida permitida por la ley, a partir de la fecha de entrada en vigor mencionada en el párrafo anterior.\n4. Las modificaciones de estos Términos se realizarán cuando la modificación se ajuste al interés general de los usuarios, o cuando no contravenga la finalidad del contrato y sea razonable a la vista de la necesidad de la modificación, la adecuación del contenido modificado y demás circunstancias relativas a la modificación (artículo 548-4 del Código Civil de Japón).\n5. El contenido de la modificación y su fecha de entrada en vigor se darán a conocer, dentro de la Aplicación o por otros medios adecuados, antes de la fecha de entrada en vigor. Una modificación que perjudique a los usuarios durante un período premium ya pagado se aplicará solo después de que finalice dicho período, o se ofrecerá la oportunidad de cancelar.';

  @override
  String get licenseTermsArt12Title =>
      'Artículo 12 (Plaza de Obras: función de publicación comunitaria)';

  @override
  String get licenseTermsArt12Body =>
      '1. La Aplicación ofrece de forma opcional una función que permite al usuario subir a YouTube, a través de su propia cuenta de Google, las animaciones que ha creado, y publicarlas y consultarlas en la «Plaza de Obras» (en adelante, la «Función Comunitaria»). Es posible ver y crear obras sin utilizar la Función Comunitaria.\n2. El archivo de vídeo en sí se almacena en YouTube, no en los servidores del desarrollador. En cambio, la información necesaria para identificar y mostrar las obras publicadas (ID del vídeo de YouTube, título, estadísticas, información de denuncias, etc.), así como el NIARIM User ID emitido para el uso de las funciones de publicación, denuncia y bloqueo (un identificador emitido dentro de la Aplicación, distinto de la cuenta de Google), se gestionan en los servidores del desarrollador.\n3. Para publicar obras, enviar denuncias y bloquear a otros usuarios dentro de la Función Comunitaria es necesario haber iniciado sesión con una cuenta de Google.\n4. Existe un límite diario en el número de obras que se pueden publicar (el límite difiere entre los miembros gratuitos y los miembros premium). Dicho límite puede modificarse por razones operativas.\n5. Si un usuario considera que una obra publicada por otro usuario infringe la ley, el orden público o las buenas costumbres, o puede estar comprendida en alguno de los supuestos del artículo 3, puede denunciarla al desarrollador a través de la función de denuncia de la Aplicación. Tras revisar el contenido de la denuncia, el desarrollador podrá adoptar, por razones justificadas, las medidas necesarias, como ocultar dicha obra de los listados. Quedan prohibidas las denuncias falsas y el uso abusivo de la función de denuncia. Las obras que reciban varias denuncias o que puedan suponer una infracción grave podrán ocultarse temporalmente hasta que se revisen. El desarrollador podrá suspender la publicación en la Plaza de Obras a los usuarios que publiquen reiteradamente contenido contrario a estos Términos. Las objeciones a estas medidas pueden enviarse mediante el formulario de contacto o por correo electrónico (support@miranima-studio.com).\n6. Aunque el usuario haga privada una publicación o desvincule su cuenta de Google de la Aplicación, el vídeo de YouTube correspondiente a dicha publicación no se eliminará. El propio usuario deberá realizar en YouTube la eliminación del vídeo u otras gestiones similares. Asimismo, si el vídeo se hace privado o se elimina en YouTube, la obra dejará también de mostrarse en la Plaza de Obras.\n7. El uso de la Función Comunitaria está sujeto, además de a estos Términos, a las Condiciones del Servicio y las Normas de la Comunidad de YouTube.\n8. Los usuarios pueden seguir a otros usuarios y marcar o recomendar obras de otros usuarios. Solo el propio usuario puede ver las listas de usuarios a los que sigue, de sus seguidores y de las obras que ha marcado. Los demás usuarios solo ven las cifras de seguidos y seguidores. Seguir, marcar o recomendar no envía al otro usuario una notificación individual sobre esa acción.\n9. Las etiquetas asociadas a una obra pueden ser añadidas o eliminadas por usuarios distintos del autor. El autor puede bloquear las etiquetas de su propia obra para impedir su edición por otros usuarios. Los usuarios no deben añadir etiquetas que difamen a terceros, etiquetas ajenas al contenido de la obra ni etiquetas inapropiadas de cualquier otro tipo. El desarrollador podrá eliminar las etiquetas inapropiadas.\n10. El desarrollador muestra avisos sobre el envío y la publicación de las obras del propio usuario, los logros de misiones y eventos similares en la lista de notificaciones de la Aplicación. En los entornos que admiten notificaciones push (como Android), si el dispositivo permite las notificaciones, la Aplicación puede enviarlas, y pueden desactivarse en los ajustes de la Aplicación o del dispositivo. No se envían notificaciones push en la versión de Windows.\n11. Los usuarios no deben utilizar la Función Comunitaria para acosar a otros usuarios, para publicidad o captación, ni para ningún otro fin ajeno a su finalidad prevista (publicar y ver obras). Ocultar a un creador (silenciar) solo afecta a lo que ve el propio usuario. Al bloquear, ninguna de las dos cuentas ve las publicaciones de la otra mientras tenga la sesión iniciada en la Plaza de Obras. Ninguna de estas acciones envía avisos a la otra persona.\n12. Los derechos sobre el contenido publicado pertenecen a quien lo publica o al titular legítimo de los derechos y no se transfieren. Al publicar, el autor concede al desarrollador una licencia gratuita y no exclusiva para utilizar el contenido en la medida necesaria para operar la Plaza de Obras (visualización, búsqueda, clasificaciones, recomendaciones, generación de miniaturas, almacenamiento en caché, tramitación de denuncias, moderación, cumplimiento legal y modificaciones técnicas como el cambio de tamaño para adaptarlo a los formatos de visualización). El uso con fines promocionales requerirá, en principio, consentimiento previo. El autor también autoriza a otros usuarios a ver, marcar y recomendar la obra y a crear enlaces para compartirla, pero ello no incluye la reproducción, la republicación ni la venta. El autor declara y garantiza que posee los derechos y permisos necesarios para la publicación. Cuando una publicación se hace privada o finaliza su exhibición, la licencia termina con efectos futuros (excepto la conservación por motivos legales, de tramitación de denuncias o de respuesta a incidentes).\n13. Si se utilizan vídeos, imágenes, audio, música, materiales o elementos similares generados por IA generativa como elemento expresivo principal, el autor deberá declararlo por el método prescrito y no deberá hacer una declaración falsa. Ante errores en la declaración, el desarrollador podrá adoptar medidas como la corrección, la adición de un aviso, la exclusión de las clasificaciones o la ocultación de la obra; ante infracciones intencionadas o reiteradas, podrán adoptarse medidas como la suspensión de la publicación. Las declaraciones se basan en la propia declaración del autor, y están prohibidas las etiquetas o elementos similares que afirmen sin fundamento que la obra de otra persona es una obra de IA generativa. También están prohibidas las publicaciones que imiten la voz, el rostro u otros elementos de otra persona de modo que causen confusión con esa persona o con una cuenta oficial.\n14. Están prohibidas la suplantación de identidad (hacerse pasar por otra persona, una cuenta oficial o un representante del desarrollador), el uso de la cuenta de otra persona, la transferencia o el préstamo de cuentas, la manipulación de clasificaciones, recomendaciones o estadísticas mediante bots, cuentas múltiples, compras o medios similares, y la obtención masiva no autorizada de datos de la Plaza de Obras.\n15. Las reclamaciones por infracción de derechos o similares se reciben a través del formulario de contacto o en support@miranima-studio.com. El desarrollador podrá solicitar la obra en cuestión, el contenido de los derechos, el lugar de la infracción, los datos de contacto del reclamante, etc. Tras la revisión, el desarrollador adoptará medidas como ocultar la obra, eliminar etiquetas o suspender la publicación, y se esforzará por notificar al reclamante, en principio en un plazo de 7 días, el resultado o el motivo de no adoptar medidas. El autor podrá oponerse a una medida. Estas medidas se refieren a la visualización y elementos similares en la Plaza de Obras y no eliminan el vídeo en YouTube en sí. Está prohibido el abuso mediante reclamaciones falsas.\n16. La información del remitente no se divulgará, salvo que lo exija la ley, medie una orden judicial, exista una solicitud lícita de una autoridad pública o la persona afectada dé su consentimiento. Las solicitudes de divulgación basadas en la Ley japonesa de medidas contra la información perjudicial en servicios de telecomunicaciones específicos (Ley de Plataformas de Distribución de Información) o normas similares se resolverán conforme a los procedimientos legales y tras recabar la opinión del autor. La información que el desarrollador no posea no puede divulgarse.';

  @override
  String get licenseTermsArt13Title =>
      'Artículo 13 (Ley aplicable / jurisdicción)';

  @override
  String get licenseTermsArt13Body =>
      '1. Estos Términos se regirán e interpretarán conforme a las leyes de Japón.\n2. En caso de que surja una disputa relacionada con la Aplicación, el tribunal que tenga jurisdicción sobre el lugar de establecimiento del desarrollador o el tribunal que tenga jurisdicción sobre el domicilio del usuario (el tribunal de distrito o el tribunal sumario, según la cuantía del litigio) será el tribunal de primera instancia.';

  @override
  String get privacyPolicyArt1Title =>
      'Artículo 1 (Finalidad de esta Política)';

  @override
  String get privacyPolicyArt1Body =>
      'Esta política de privacidad (la «Política») describe el tratamiento de la información en la aplicación «NIARIM» (la «Aplicación»). En esta Política, el «desarrollador» es el proveedor de la Aplicación. El desarrollador es Mizuki Nakura. Previa solicitud al punto de contacto del artículo 9, el desarrollador comunicará sin demora su dirección. Para conocer las condiciones generales de uso de la Aplicación, consulte por separado la pantalla «Términos y licencias».';

  @override
  String get privacyPolicyArt2Title =>
      'Artículo 2 (Datos que la Aplicación no recopila)';

  @override
  String get privacyPolicyArt2Body =>
      'La Aplicación no ofrece ninguna función para transmitir, recopilar o almacenar en los servidores del desarrollador las ilustraciones, animaciones y demás contenidos creados por el usuario (incluidos los datos de proyecto, las imágenes y vídeos exportados, etc.; en lo sucesivo, lo mismo). Estos datos se almacenan, en principio, únicamente en el dispositivo del usuario (la Aplicación no incorpora una función de sincronización en la nube). Dado que el desarrollador no dispone de ninguna función para almacenar estos contenidos por su cuenta, no existe el concepto de un plazo de conservación por parte del desarrollador. Los datos almacenados en su dispositivo pueden eliminarse en cualquier momento mediante las funciones de eliminación de la Aplicación y, si desinstala la Aplicación, también se eliminarán los datos almacenados en su dispositivo, incluidos proyectos, ajustes y fuentes añadidas (Incluso al publicar una obra en la Plaza de Obras, el archivo de vídeo en sí se envía a YouTube a través de la propia cuenta de Google del usuario y no se envía a los servidores del desarrollador. Lo que se gestiona en los servidores del desarrollador es la información necesaria para identificar y mostrar una obra publicada (ID del vídeo de YouTube, título, estadísticas, fecha y hora de publicación, etiquetas, etc.) y el NIARIM User ID. Para más información, véase el artículo 7 y el artículo 12 de los Términos de Servicio.)';

  @override
  String get privacyPolicyArt2AiTrainingClause =>
      'El desarrollador no utiliza el contenido creado o publicado por los usuarios, los datos de proyectos ni otros datos de creación como datos de entrenamiento para modelos de IA generativa u otros modelos de aprendizaje automático.';

  @override
  String get privacyPolicyArt3Title =>
      'Artículo 3 (Información recopilada por servicios de terceros)';

  @override
  String get privacyPolicyArt3Body =>
      'La Aplicación incorpora los siguientes servicios de terceros, y cada proveedor de servicios puede recopilar información en la medida necesaria para prestar su respectivo servicio. El desarrollador de la Aplicación no ha implementado ninguna función para obtener o almacenar esta información por su cuenta (el tratamiento de la información recopilada por cada servicio se rige por la política de privacidad de ese proveedor). La información guardada en los servidores del desarrollador para verificar las compras premium se describe en el artículo 7.\n\n[Publicidad (Google AdMob)]\nEsta sección se aplica solo a Android y a otras versiones donde se muestran anuncios. La versión de Windows no muestra anuncios ni obtiene un identificador de publicidad (incluido un Microsoft Advertising ID).\nEn la versión gratuita, los anuncios se distribuyen a través de Google AdMob. Con fines de distribución de anuncios, medición de eficacia y prevención de fraudes, Google o sus empresas afiliadas pueden recopilar y utilizar el identificador de publicidad y otra información del dispositivo. Para más detalles sobre la recopilación y el uso de esta información, consulte la Política de Privacidad de Google (https://policies.google.com/privacy). Puede restablecer su identificador de publicidad o desactivar los anuncios personalizados desde la configuración de su dispositivo (por ejemplo, «Privacidad» en la aplicación Ajustes de Android). Si reside en el Espacio Económico Europeo (EEE), el Reino Unido o Suiza, podrá elegir sus preferencias de consentimiento para la personalización de anuncios mediante un formulario de consentimiento que se muestra al iniciar la aplicación o en otros momentos, y podrá modificar esta elección en cualquier momento mediante el botón «Cambiar la configuración de consentimiento de anuncios» en la parte inferior de esta pantalla.\n\nEl SDK de Google Mobile Ads puede recopilar y compartir automáticamente su dirección IP (que puede utilizarse para estimar su ubicación aproximada), las interacciones con la aplicación (como aperturas, toques y visualizaciones de vídeos), información de diagnóstico (como registros de fallos, tiempo de inicio de la aplicación, frecuencia de bloqueos y consumo de energía) e identificadores del dispositivo o de la cuenta (como el Advertising ID y el App Set ID y, cuando corresponda, otros identificadores asociados a cuentas del dispositivo). Esta recopilación y este intercambio sirven para la publicidad, la medición, el análisis y la prevención de fraudes. La información se cifra durante la transmisión mediante TLS. La personalización de anuncios sigue las opciones que usted elija en el formulario de consentimiento descrito anteriormente.\n\nGoogle Mobile Ads SDK puede recopilar y compartir automáticamente su dirección IP (que puede utilizarse para estimar su ubicación aproximada), información sobre las interacciones con la aplicación (como aperturas de la aplicación, toques y reproducciones de vídeo), información de diagnóstico (como registros de fallos, tiempo de inicio de la aplicación, tasa de bloqueos y consumo de energía) e identificadores del dispositivo o de la cuenta (como el identificador de publicidad [Advertising ID] y App Set ID y, cuando corresponda, otros identificadores asociados a las cuentas del dispositivo). Esta recopilación y este intercambio se realizan para mostrar anuncios, medir resultados, realizar análisis y prevenir el fraude. La información se cifra en tránsito mediante TLS. La personalización de anuncios sigue las opciones que seleccione en el formulario de consentimiento descrito anteriormente.\n\n[Compras dentro de la aplicación (Google Play Billing)]\nEsta sección se aplica cuando las funciones premium se compran en Google Play, en Android o en una versión similar.\nLas compras de funciones premium se realizan a través del sistema de pago de Google Play. El desarrollador no obtiene ni conserva directamente información de pago como números de tarjeta de crédito. El tratamiento de la información relacionada con los pagos se rige por las normas de Google Play.\n\n[Compras dentro de la aplicación (Microsoft Store)]\nCuando las funciones premium se compran en la versión de Windows, la compra se realiza a través del sistema de pago de Microsoft Store, y Microsoft trata la información de compra y facturación. El desarrollador no obtiene ni conserva directamente información de pago como números de tarjeta de crédito. Para verificar una compra, los servidores del desarrollador consultan el estado de la compra en los servicios de Microsoft. El desarrollador no guarda la Store ID key emitida por Microsoft en sí; guarda solo el hash SHA-256 del identificador del artículo comprado, el ID del producto, la fecha de caducidad, las horas de verificación y confirmación, y un registro de la cuenta de NIARIM a la que está vinculada la compra (artículo 7). Estos datos se utilizan para verificar las funciones premium, prevenir usos indebidos y hacer que premium esté disponible tanto en Android como en Windows. El tratamiento de la información por parte de Microsoft se rige por la declaración de privacidad de Microsoft (https://privacy.microsoft.com/privacystatement).\n\n[Inicio de sesión con una cuenta de Google (Google Sign-In)]\nUsted inicia sesión con una cuenta de Google solo cuando utiliza la Plaza de Obras, los ópalos o la verificación de compras premium. Al iniciar sesión, Google entrega a la Aplicación información de identidad que incluye el identificador de la cuenta, la dirección de correo electrónico y el nombre visible. Los servidores del desarrollador utilizan esta información únicamente para confirmar su identidad y para emitir y asociar su NIARIM User ID (artículo 7), y no guardan su nombre visible en sus servidores. Su dirección de correo electrónico se guarda únicamente para enviarle avisos de moderación (como el resultado de la revisión de un reporte, por ejemplo que una obra quede oculta o que la publicación se suspenda) en la aplicación y por correo electrónico, y se elimina junto con su cuenta. Para mantener su sesión iniciada, la Aplicación guarda el identificador, la dirección de correo electrónico y el nombre visible de la cuenta con la que inició sesión por última vez, junto con un token de sesión emitido por los servidores del desarrollador, en un almacenamiento seguro de su dispositivo, y restablece su estado de sesión al iniciar la Aplicación. Al cerrar sesión, la Aplicación borra esta información de su dispositivo y revoca la sesión en los servidores (véase el artículo 7).\n\n[YouTube (Servicios de la API de YouTube)]\nLa Plaza de Obras utiliza los Servicios de la API de YouTube. Cuando usted publica una obra, la Aplicación utiliza el permiso que usted concede en su cuenta de Google para subir el vídeo a su propio canal de YouTube y para obtener el nombre y el icono del canal. Cuando, después de publicar, cambia los ajustes de un vídeo (título, descripción, visibilidad, fecha y hora de publicación, declaraciones y miniatura) en «Gestionar obras», la Aplicación utiliza el permiso que usted concede para leer y cambiar los ajustes de ese vídeo. Tras el cambio, para reflejarlo en la Plaza de Obras, el servidor del desarrollador utiliza ese permiso para leer una vez el estado de visibilidad del vídeo (la información del permiso no se guarda). Los vídeos publicados se tratan conforme a los Términos de Servicio de YouTube (https://www.youtube.com/t/terms) y a la Política de Privacidad de Google (https://policies.google.com/privacy). Puede revocar en cualquier momento el acceso de la Aplicación en la página de configuración de seguridad de Google (https://security.google.com/settings/security/permissions).\n\n[Notificaciones push (Firebase Cloud Messaging)]\nEsta sección se aplica solo a la versión de Android. La versión de Windows no inicializa Firebase Cloud Messaging ni emite o registra un identificador de notificaciones push (como un token de notificación). Los avisos pueden consultarse en la lista de notificaciones de la aplicación.\nLos SDK de Firebase Cloud Messaging (FCM) y Firebase Installations pueden recopilar automáticamente la versión de la aplicación, generar un ID de instalación de Firebase (FID) para cada instalación de la aplicación y enviar un agente de usuario de Firebase para proporcionar, mantener y mejorar los servicios de Firebase, independientemente de la configuración de notificaciones. El agente de usuario de Firebase puede incluir la versión del sistema operativo, el nombre, modelo, marca y factor de forma del dispositivo, la fuente de instalación de la aplicación y los nombres y versiones de los SDK de Firebase utilizados por la aplicación. El FID identifica una instalación de la aplicación; no identifica de forma exclusiva a una persona ni a un dispositivo físico. Google utiliza internamente el agente de usuario de Firebase para proporcionar, mantener y mejorar los servicios de Firebase y no lo vincula a un ID de usuario ni a un ID de dispositivo. Firebase cifra esta información durante la transmisión mediante HTTPS. Por separado, el token de notificaciones de FCM solo se genera y registra en los servidores del desarrollador después de iniciar sesión con una cuenta de Google y activar las notificaciones de la Plaza de Obras. Si desactiva las notificaciones mientras mantiene la sesión iniciada, la aplicación solicita al servidor que elimine el token. Si cierra sesión, la aplicación desactiva la inicialización automática de FCM y elimina el token del dispositivo. Cualquier registro del token que permanezca en el servidor después del cierre de sesión se elimina cuando FCM lo identifica como no válido o caduca automáticamente 180 días después de su último registro.\n\n[Servidores del desarrollador (Amazon Web Services)]\nLos servidores del desarrollador que se utilizan para la Plaza de Obras, los ópalos y la verificación de compras premium, así como para guardar las consultas (artículo 9, apartado 4), funcionan en la nube de Amazon Web Services, Inc. (región de Tokio, Japón).\n\n[Descarga de fuentes adicionales (GitHub)]\nLa comunicación con GitHub (GitHub, Inc.), distribuidor de los archivos de fuentes, solo se produce cuando usted elige descargar una fuente adicional desde «Gestión de fuentes» en la pantalla de ajustes. No se produce al iniciar la aplicación ni durante el uso normal. Solo se envía la información necesaria para la solicitud (como su dirección IP y qué archivo de fuente se solicita); no se envían datos de sus obras ni información que permita su identificación. El tratamiento de la información obtenida se rige por la Declaración de privacidad de GitHub (https://docs.github.com/site-policy/privacy-policies/github-privacy-statement).\n\n[Análisis de fallos / análisis de uso]\nLa Aplicación no incorpora actualmente ningún SDK con fines de análisis de fallos o de uso. Si en el futuro se introdujeran estos servicios, esta Política se actualizará y se anunciará dentro de la Aplicación.\n\n[Asistencia en la revisión de denuncias (Meta)]\nEl contenido de una denuncia y la información pública de la obra denunciada (título, descripción, etiquetas, miniatura y nombre del autor) pueden enviarse a Muse, proporcionado por Meta Platforms, Inc. (Estados Unidos), para ayudar en la revisión de la denuncia (no se envía información que identifique a la persona que denunció). El desarrollador supervisa a sus contratistas de forma necesaria y adecuada.\n\n[Envío de correo electrónico (Resend)]\nEl desarrollador utiliza el servicio de envío de correo electrónico de Resend, Inc. (Estados Unidos) para enviar correos de notificación de denuncias, enviar consultas y responder a consultas. El desarrollador supervisa a sus contratistas de forma necesaria y adecuada.\n\n[Distribución del sitio web oficial (Cloudflare)]\nEl desarrollador utiliza los servicios de Cloudflare, Inc. (Estados Unidos) para distribuir el sitio web oficial y el formulario de contacto. El desarrollador supervisa a sus contratistas de forma necesaria y adecuada.';

  @override
  String get privacyPolicyArt4Title =>
      'Artículo 4 (Cookies y otras tecnologías de seguimiento)';

  @override
  String get privacyPolicyArt4Body =>
      'La propia Aplicación no utiliza cookies, pero el servicio de publicidad mencionado en el artículo 3 (Google AdMob) puede utilizar tecnologías de identificación similares (como el identificador de publicidad) con fines de distribución de anuncios y medición de eficacia. La información transmitida externamente desde su dispositivo, sus destinatarios y las finalidades de uso son los indicados en los artículos 3 y 6. Puede restablecer su identificador publicitario o desactivar los anuncios personalizados en los ajustes de su dispositivo. Un identificador de publicidad solo se utiliza en los entornos donde se muestran anuncios (como Android) y no se utiliza en la versión de Windows.';

  @override
  String get privacyPolicyArt5Title =>
      'Artículo 5 (Información personal de menores)';

  @override
  String get privacyPolicyArt5Body =>
      'La Aplicación no está diseñada para recopilar información de forma intencionada dirigiéndose principalmente a menores de 13 años (o, si la legislación de su país o región de residencia establece una edad superior, a menores de esa edad; por ejemplo, a menores de 14 años en Corea del Sur). Se recomienda a los padres y tutores que, cuando sea necesario, consideren desactivar los anuncios personalizados desde la configuración del dispositivo cuando sus hijos utilicen la Aplicación. Si el desarrollador tiene conocimiento de que ha recopilado información personal de un menor de 13 años (o de una edad inferior a cualquier edad superior prevista en las leyes del país o región donde usted reside), eliminará esa información sin demora. Los menores deberán obtener el consentimiento de un tutor legal antes de usar funciones que impliquen facilitar información personal, como iniciar sesión, publicar o realizar compras. Un padre, madre o tutor puede solicitar la divulgación o eliminación de la información personal de su hijo a través del punto de contacto del artículo 9.';

  @override
  String get privacyPolicyArt6Title =>
      'Artículo 6 (Transferencia internacional de información)';

  @override
  String get privacyPolicyArt6Body =>
      'Los proveedores de los siguientes servicios que utiliza la Aplicación son empresas situadas fuera de Japón, y la información puede tratarse en servidores situados fuera de Japón.\n・Google LLC (Estados Unidos): Google AdMob, Google Play Billing, inicio de sesión con una cuenta de Google, YouTube, Firebase Cloud Messaging\n・Microsoft Corporation (Estados Unidos y otros países): tratamiento de las compras y la facturación de Microsoft Store, y verificación del estado de las compras premium\n・Amazon Web Services, Inc. (Estados Unidos): funcionamiento de los servidores del desarrollador (los servidores se encuentran en la región de Tokio, Japón)\n・GitHub, Inc. (Estados Unidos): descarga de fuentes adicionales\n・Meta Platforms, Inc. (Estados Unidos): el contenido de una denuncia y la información pública de la obra denunciada (título, descripción, etiquetas, miniatura y nombre del autor) pueden enviarse a Muse para ayudar a revisarla (no se envía información que identifique al denunciante)\n・Resend, Inc. (Estados Unidos): envío de los correos de aviso de denuncias (el contenido de la denuncia y la información pública de la obra) y envío de consultas y de respuestas a las consultas\n・Cloudflare, Inc. (Estados Unidos): distribución del sitio web oficial y del formulario de contacto\nEl sistema de protección de la información personal de Estados Unidos puede consultarse en el «Estudio sobre los sistemas de protección de la información personal en países extranjeros» que publica la Comisión de Protección de la Información Personal de Japón. Cada proveedor trata la información conforme a su propia política de privacidad.\nEstados Unidos no cuenta con una ley federal integral de protección de la información personal; esta se regula allí mediante leyes sectoriales, leyes estatales y normas similares. Al facilitar información personal a un tercero en un país extranjero, el desarrollador, conforme al artículo 28 de la Ley japonesa de Protección de la Información Personal, proporcionará la información necesaria y obtendrá el consentimiento de la persona, o garantizará de forma continua medidas equivalentes, como el establecimiento de un sistema conforme a las normas de dicha ley, y proporcionará información sobre esas medidas a petición de la persona.';

  @override
  String get privacyPolicyArt7Title =>
      'Artículo 7 (Tratamiento de la información en la Plaza de Obras, los ópalos y la verificación de compras premium)';

  @override
  String get privacyPolicyArt7Body =>
      '1. Únicamente cuando un usuario decide, por su propia voluntad, iniciar sesión con una cuenta de Google y utilizar la función «Plaza de Obras» (artículo 12 de los Términos de Servicio), los ópalos (bonos de acceso, misiones y canjes por recompensas) o la verificación de compras premium, el desarrollador gestiona la siguiente información en sus servidores:\n・Información necesaria para identificar y mostrar una obra publicada (ID del vídeo de YouTube, título, estadísticas, fecha y hora de publicación, etiquetas, etc.)\n・El NIARIM User ID emitido para un usuario que ha iniciado sesión (un identificador emitido dentro de la Aplicación, distinto de la cuenta de Google)\n・Registros de sesión para mantener su sesión iniciada (el hash SHA-256 del token de sesión, la aplicación a la que se emitió (app móvil o app de Windows), y las fechas y horas de emisión, último uso y caducidad. La sesión caduca a los 365 días de su emisión o prórroga, y se prorroga con el uso de la Aplicación. El token de sesión en sí no se guarda en los servidores. Las sesiones se revocan y eliminan al cerrar sesión o eliminar su cuenta)\n・Información pública del canal de YouTube vinculado (nombre del canal y URL de la imagen del icono del canal). Se copia y conserva en los servidores del desarrollador para mostrar el nombre y el icono del autor\n・El contenido de cualquier denuncia enviada mediante la función de denuncia y el NIARIM User ID del denunciante\n・Registros de las medidas tomadas ante publicaciones que infringen los Términos (número de obras ocultadas y si la publicación está suspendida)\n・El NIARIM User ID de cualquier usuario que usted bloquee\n・El NIARIM User ID de cualquier usuario que usted siga, así como su número de seguidos y de seguidores\n・Los ID de las obras que usted marca y la fecha y hora de cada marcador\n・Los ID de las obras que usted recomienda y la fecha y hora de cada recomendación\n・Las etiquetas asociadas a una obra (véase el apartado 4)\n・Si usted activa las notificaciones push, el token de su dispositivo (un identificador para determinar el destino de la notificación; se utiliza únicamente para enviar notificaciones)\n・La información para verificar las compras premium (el ID del producto comprado, el resultado de la verificación y la fecha de caducidad, y las horas de verificación y confirmación; para las compras de Google Play, el hash SHA-256 del token de compra emitido por Google Play, y para las compras de Microsoft Store, no la Store ID key en sí, sino el hash SHA-256 del identificador del artículo comprado y un registro de la cuenta de NIARIM a la que está vinculada la compra)\n・El saldo de ópalos y el historial de sus aumentos y disminuciones, los registros de bonos de acceso y de misiones logradas y reclamadas, y los registros de canjes por recompensas\n・Los registros que confirman que se ha visto un anuncio con recompensa hasta el final (el ID de transacción, la cantidad de la recompensa y la fecha y hora de la confirmación enviada por Google AdMob)\n・Para determinar la tarifa por país de los anuncios con recompensa, solo se guarda en el registro de recepción de la recompensa el código de país (ISO) derivado de la dirección IP de origen. La dirección IP en sí no se guarda\n2. El archivo de vídeo en sí se almacena en YouTube, no en los servidores del desarrollador.\n3. La información descrita en los dos apartados anteriores se utiliza únicamente para prestar las funciones de este artículo (mantener su sesión iniciada, mostrar listados, clasificaciones y resultados de búsqueda, atender denuncias, gestionar los límites de publicación, reflejar seguimientos, marcadores y recomendaciones, enviar notificaciones, verificar compras premium, otorgar y canjear ópalos y evitar otorgamientos indebidos, etc.). El desarrollador no facilita esta información a terceros con fines publicitarios.\n4. Las etiquetas pueden ser añadidas o eliminadas por usuarios distintos del autor (el autor puede bloquear las etiquetas de su propia obra para impedir su edición). Las etiquetas son públicas en la Plaza de Obras y no se muestra qué usuario añadió cada una.\n5. Solo usted puede ver las listas de usuarios a los que sigue, de sus seguidores y de las obras que ha marcado. Los demás usuarios solo ven las cifras de seguidos y seguidores. Seguir, marcar o recomendar no envía al otro usuario una notificación individual sobre esa acción.\n6. Las obras no listadas en YouTube también entran en las clasificaciones. Si usted hace privada una obra publicada, o si su vídeo se hace privado o se elimina en YouTube, esa obra dejará de aparecer en los listados y clasificaciones de la Plaza de Obras. Si el desarrollador confirma que el vídeo se ha eliminado en YouTube, los registros de esa obra también se eliminan de los servidores del desarrollador (se conserva un registro que solo contiene el ID de la obra para que el mismo vídeo no pueda volver a publicarse). Puede eliminar personalmente su cuenta de NIARIM (NIARIM User ID) en la página de eliminación, que se abre desde los ajustes de la aplicación o desde la política de privacidad del sitio web oficial, tras verificar su identidad con su cuenta de Google. Al eliminar la cuenta se borran progresivamente las publicaciones de la Plaza de Obras, los seguimientos, las obras marcadas, las recomendaciones, los bloqueos y las denuncias vinculados a ella, el saldo, el historial y las ventajas de ópalos, y las notificaciones, los tokens del dispositivo, las sesiones de inicio de sesión y los registros de verificación de compras premium (incluidos los hashes de los tokens de compra y de los identificadores de artículos comprados y los registros que los vinculan a la cuenta propietaria), entre otros datos; no se puede deshacer. Tras la eliminación, el desarrollador solo conserva lo siguiente: un hash del identificador de su cuenta de Google para rechazar inicios de sesión antiguos (2 horas), un código que no permite su identificación para confirmar que la solicitud se completó (24 horas), los registros de recepción de recompensas por anuncios sin datos que permitan su identificación, para evitar recompensas duplicadas (hasta su caducidad actual), y registros que solo contienen los ID de las obras eliminadas para que no vuelvan a aparecer. Los datos apartados durante incidencias se borran automáticamente en un plazo de 7 días, y los registros del servidor en un plazo de 1 mes. Las obras de su dispositivo, los vídeos de YouTube y las suscripciones de Google Play y Microsoft Store en sí no se incluyen en esta eliminación, y eliminar la cuenta no cancela una suscripción. Gestione o cancele una suscripción en la tienda donde la compró. Para solicitar la eliminación de cualquier otro registro, póngase en contacto con nosotros por la vía descrita en el artículo 9.\n7. Para proteger la información de los apartados anteriores, el desarrollador cifra las comunicaciones con sus servidores y limita a lo necesario quién puede tratar la información en sus servidores y con qué permisos.\n8. Si un usuario no utiliza las funciones de este artículo, no se produce ningún tratamiento de información conforme a este artículo. (Conforme al principio del artículo 2, no se transmite nada a los servidores del desarrollador. No obstante, las consultas enviadas mediante el formulario de contacto del sitio web oficial y los correos enviados directamente a support@miranima-studio.com se guardan en los servidores del desarrollador según lo indicado en el artículo 9, apartado 4.)';

  @override
  String get privacyPolicyArt8Title =>
      'Artículo 8 (Modificaciones de esta Política)';

  @override
  String get privacyPolicyArt8Body =>
      'El desarrollador podrá modificar esta Política en caso de cambios en la legislación aplicable, cambios en el contenido de la Aplicación u otras circunstancias que considere necesarias. Al modificar esta Política, el desarrollador comunicará con antelación el contenido de la modificación y su fecha de entrada en vigor, dentro de la Aplicación o por otros medios adecuados.';

  @override
  String get privacyPolicyArt9Title =>
      'Artículo 9 (Solicitudes de acceso, reclamaciones y contacto)';

  @override
  String get privacyPolicyArt9Body =>
      '1. El usuario puede solicitar, respecto de su propia información personal que conserva el desarrollador, la notificación de la finalidad de uso, el acceso, la rectificación, adición o supresión, la suspensión del uso o la eliminación, y la suspensión de su comunicación a terceros. Póngase en contacto con el punto de contacto indicado abajo. Tras confirmar su identidad, el desarrollador responderá sin demora conforme a la ley. No se cobra ninguna tarifa.\n2. Las reclamaciones y consultas sobre esta Política y el tratamiento de la información personal también se atienden en el punto de contacto indicado abajo.\n3. Si reside en el Espacio Económico Europeo (EEE), el Reino Unido o determinados estados de EE. UU., puede ejercer los derechos que le reconoce la ley de su lugar de residencia (acceso, rectificación, supresión, limitación del tratamiento, portabilidad, oposición, retirada del consentimiento, reclamación ante una autoridad de control, etc.). El desarrollador trata la información del artículo 7 para prestar las funciones que usted solicita (ejecución de un contrato) y para prevenir el fraude (interés legítimo). El desarrollador trata la información de las consultas y los correos del apartado 4 para atenderlos (interés legítimo). La personalización de los anuncios sigue la configuración que elija en el formulario de consentimiento descrito en el artículo 3. El desarrollador no vende información personal.\n4. Las consultas enviadas mediante el formulario de contacto del sitio web oficial llegan al desarrollador por correo electrónico. Además, para atender estas consultas y los correos enviados directamente a support@miranima-studio.com, se guardan en los servidores del desarrollador (región de Tokio, Japón) el nombre, la dirección de correo electrónico, el tipo y el contenido de la consulta (en los correos, el asunto y el cuerpo del mensaje), la fecha y la hora de recepción, y el nombre, el tipo y el tamaño de los archivos adjuntos (los archivos adjuntos en sí no se guardan). La información guardada en los servidores se elimina automáticamente una vez transcurrido un año desde su recepción.\n5. Cuando se presente una solicitud de divulgación o similar, el desarrollador verificará la identidad de la persona (o, en caso de solicitud por un representante, su facultad de representación). La divulgación se realizará mediante la entrega de registros electromagnéticos o por otro método previsto en la ley; si no se realiza la divulgación, se explicará el motivo. También puede solicitarse la divulgación de los registros de facilitación a terceros.\n6. El desarrollador aplica medidas de seguridad como el cifrado de las comunicaciones, la minimización de los privilegios de acceso y la supervisión de los contratistas.\n7. En caso de filtración o incidente similar, el desarrollador informará a la Comisión de Protección de la Información Personal de Japón y lo notificará a las personas afectadas, conforme al artículo 26 de la Ley japonesa de Protección de la Información Personal.\nSi tiene alguna consulta sobre esta Política, póngase en contacto con nosotros a través de los siguientes datos:\nsupport@miranima-studio.com';

  @override
  String get privacyPolicyAdConsentButton =>
      'Cambiar la configuración de consentimiento de anuncios';

  @override
  String get tipsPcDexLayoutTitle =>
      'En pantallas anchas se activa el modo PC (DeX)';

  @override
  String get tipsPcDexLayoutDesc =>
      'En un Chromebook, una tableta con teclado, Samsung DeX o cualquier entorno de pantalla ancha, la app cambia automáticamente a un diseño profesional con paneles acoplados. En Android también puedes fijar Siempre modo PC o Siempre modo móvil desde los ajustes del espacio de trabajo, útil al conectar una pantalla externa. La versión de Windows usa siempre el diseño PC.';

  @override
  String get workspaceTimelineSection => 'Visualización de la línea de tiempo';

  @override
  String get workspaceTimelineHint =>
      'Ajusta la altura de cada fila de pista de vídeo/audio en 5 niveles. También puedes usar el pellizco (pinch) para ampliar o reducir temporalmente el ancho de los fotogramas en la línea de tiempo.';

  @override
  String get workspaceTimelineTrackHeightLabel => 'Altura de la pista';

  @override
  String get workspaceTimelinePreviewLabel => 'Vista previa';

  @override
  String get workspaceEndCardSection => 'Marca final';

  @override
  String get workspaceEndCardHint =>
      'Este ajuste se aplica a los proyectos sin una configuración propia mientras esté activa la ventaja de la marca final. La preferencia se guarda al vencer la ventaja. El logo de la esquina de los GIF sigue el mismo ajuste.';

  @override
  String get workspaceEndCardDefaultHiddenTitle =>
      'Ocultar la marca final de forma predeterminada';

  @override
  String get tipsTransparentColorTitle =>
      'El color transparente no es solo una goma: úsalo como un color de pincel más';

  @override
  String get tipsTransparentColorDesc =>
      'Al seleccionar transparente puedes borrar con cualquier herramienta: pincel, lazo, formas, lo que prefieras. Aprovecha la presión y el suavizado del pincel para redondear bordes con precisión, o usa un pincel degradado para difuminar un borde suavemente hacia la transparencia, efectos sutiles que la goma sola no puede lograr.';

  @override
  String get tipsQuickToolVariantTitle =>
      'La herramienta rápida admite variantes de pincel o tamaño, no solo herramientas distintas';

  @override
  String get tipsQuickToolVariantDesc =>
      'La ranura de herramienta rápida no se limita a alternar entre herramientas como la pluma y la goma: puedes registrar la misma pluma con un pincel distinto, o la misma goma con otro tamaño, como entradas separadas. Seleccionando solo las combinaciones que realmente usas a menudo, evitas volver constantemente al panel de ajustes.';

  @override
  String get tipsCommonLayerLipSyncTitle =>
      'Las capas comunes también reducen el tamaño del archivo en los personajes, no solo en los fondos';

  @override
  String get tipsCommonLayerLipSyncDesc =>
      'No solo los fondos: convertir la propia capa del personaje en una capa común también funciona bien. Mantén como capas normales solo las partes que cambian de fotograma a fotograma, como la boca o los ojos al parpadear, y convierte el resto (cuerpo, pelo) en una capa común. Esto puede reducir drásticamente el tamaño del archivo incluso en animaciones de sincronización labial o parpadeo.';

  @override
  String get tipsCommonLayerKeyframeTitle =>
      'Capas comunes más fotogramas clave de capa también ahorran espacio';

  @override
  String get tipsCommonLayerKeyframeDesc =>
      'Las capas comunes se pueden mover, escalar y rotar con fotogramas clave de capa. En lugar de redibujar cada fotograma, convierte un único dibujo en una capa común y anímalo con fotogramas clave: obtienes movimiento simple sin aumentar el tamaño del archivo.';

  @override
  String get tipsTransferCustomizationTitle =>
      'La transferencia conserva tu configuración personalizada en cualquier dispositivo';

  @override
  String get tipsTransferCustomizationDesc =>
      'La función de transferencia (.niatra) traslada tus ajustes personalizados —pinceles, tema, disposición de la barra de herramientas, paletas y más— todo junto a otro dispositivo. Cambia de dispositivo o trabaja en varios sin tener que configurarlo todo desde cero cada vez.';

  @override
  String get tipsBlendModeUsageTitle =>
      'Elige el modo de fusión según lo que busques';

  @override
  String get tipsBlendModeUsageDesc =>
      'Usa Multiplicar para sombras, Pantalla o Suma (brillo) para luz y brillo, y Superponer o Luz suave cuando quieras un sombreado con algo de textura. El mismo color puede verse completamente distinto según el modo de fusión, así que vale la pena probar varias opciones y compararlas.';

  @override
  String get timelineSaveFailedDialogTitle => 'Error al guardar';

  @override
  String get timelineSaveFailedDialogBody =>
      'No se pudo guardar. Por favor, inténtalo de nuevo.';

  @override
  String get licenseSectionIcons => 'Acerca de los iconos utilizados';

  @override
  String get layerPanelMergeAllVisibleTooltip =>
      'Combinar todas las capas visibles';

  @override
  String get canvasBrushSliderToggleLabel => 'Detalles';

  @override
  String get canvasFingerRangeLabel => 'Alcance';

  @override
  String get canvasFingerStrengthLabel => 'Intensidad';

  @override
  String get helpMeshTransformTitle =>
      'Transformación libre / Deformación de malla';

  @override
  String get helpMeshTransformDesc =>
      'Una herramienta de transformación para toda la capa, que se abre desde el menú «Ajustes/Editar» de la esquina superior derecha del lienzo. A diferencia de transformar una selección, no hace falta seleccionar nada: arrastra las esquinas o puntos individuales de la cuadrícula con el dedo para un resultado libre. El control deslizante de densidad del panel puede subdividir la malla hasta 10×10, y pellizcar dos puntos distintos con dos dedos a la vez ofrece una forma intuitiva de rotar o escalar.';

  @override
  String get layerPanelBrightnessToAlphaLabel => 'Transparencia por brillo';

  @override
  String get layerPanelBrightnessToAlphaHint =>
      'Hace que las zonas más claras sean más transparentes. Los colores se mantienen, pero se vuelven translúcidos (toda la imagen se aclara, en lugar de que el fondo blanco simplemente desaparezca).';

  @override
  String get layerPanelBrightnessToAlphaColorButton => 'Color';

  @override
  String get layerPanelBrightnessToAlphaGrayButton => 'Gris';

  @override
  String get tipsRoughLayerRescueTitle =>
      '¿Dibujaste el lineart sobre tu boceto? Rescátalo con la función Transparencia por brillo';

  @override
  String get tipsRoughLayerRescueDesc =>
      'Aunque hayas dibujado el lineart por accidente encima de la capa de boceto, puedes recuperar solo el lineart sin borrar nada. 1) Añade una nueva capa y pon su modo de fusión en Dividir. 2) Toma el color del boceto con el cuentagotas y rellena toda esa capa Dividir con él (esto desvanece el boceto). 3) Duplica la capa Dividir y el boceto desaparece por completo. 4) Usa «Combinar todas las capas visibles» en el panel de capas para aplanar todo en una sola capa. 5) Desde el menú de tres puntos de esa capa combinada, elige «Transparencia por brillo (Gris)»: las zonas blancas se vuelven transparentes y solo queda el lineart.';

  @override
  String get timelineEffectTypeMonochrome => 'Filtro monocromo';

  @override
  String get filterNameColorAdjust => 'Ajuste de color';

  @override
  String get filterColorAdjustSaturationLabel => 'Saturación';

  @override
  String get filterColorAdjustBrightnessLabel => 'Brillo';

  @override
  String get filterColorAdjustContrastLabel => 'Contraste';

  @override
  String get filterColorAdjustValueLabel => 'Luminancia';

  @override
  String get canvasColorAdjustTitle => 'Ajuste de color';

  @override
  String get canvasColorAdjustAddToDrawFilter => 'Añadir a filtros de dibujo';

  @override
  String get canvasColorAdjustAddToEffectFilter => 'Añadir a filtros de efecto';

  @override
  String canvasColorAdjustDrawFilterAdded(String name) {
    return 'Se añadió «$name» a los filtros de dibujo.';
  }

  @override
  String canvasColorAdjustEffectFilterAdded(String name) {
    return 'Se añadió «$name» a los filtros de efectos de la línea de tiempo.';
  }

  @override
  String get canvasColorAdjustMenuTitle => 'Ajuste de color';

  @override
  String get canvasEditMenuReferenceWindow => 'Ventana de referencia';

  @override
  String get canvasEditMenuGroupView => 'Vista';

  @override
  String get canvasEditMenuGroupEdit => 'Edición';

  @override
  String get canvasEditMenuGroupAutomation => 'Automatización y entrada';

  @override
  String get canvasEditMenuReferenceWindowSubtitle =>
      'Muestra una imagen de referencia flotante';

  @override
  String get referenceWindowTitle => 'Ventana de referencia';

  @override
  String get referenceWindowSelectImageButton => 'Elegir imagen';

  @override
  String get referenceWindowClearImage => 'Quitar imagen';

  @override
  String get referenceWindowResetView => 'Restablecer vista';

  @override
  String get workspaceDockPanelSection =>
      'Paneles abiertos por defecto en el modo PC';

  @override
  String get workspaceDockPanelHint =>
      'En modo PC/DeX, los paneles marcados pueden anclarse y mostrarse todos a la vez (el móvil siempre empieza con todos ocultos para evitar toques accidentales).';

  @override
  String get workspaceDockPanelBrush => 'Pincel';

  @override
  String get workspaceDockPanelColorPicker => 'Selector de color';

  @override
  String get workspaceDockPanelLayer => 'Capas';

  @override
  String get workspaceDockPanelTone => 'Trama';

  @override
  String get workspaceDockPanelStamp => 'Sello';

  @override
  String get workspaceDockPanelPenSubTool => 'Pluma';

  @override
  String get workspaceDockPanelBrushParams => 'Tamaño y opacidad';

  @override
  String get workspaceDockPanelOnionSkin => 'Papel cebolla';

  @override
  String get workspaceDockPanelRuler => 'Regla';

  @override
  String get workspaceDockPanelFilter => 'Filtro';

  @override
  String get workspaceDockPanelQuickTool => 'Herramienta rápida';

  @override
  String get workspaceDockPanelColorAdjust => 'Ajuste de color';

  @override
  String get workspaceDockPanelCanvasPreview => 'Navegador';

  @override
  String get workspaceDockPanelEraser => 'Borrador';

  @override
  String get workspaceDockPanelFill => 'Relleno';

  @override
  String get workspaceDockPanelSelection => 'Selección';

  @override
  String get workspaceDockPanelTransform => 'Transformar';

  @override
  String get workspaceDockPanelBlur => 'Desenfocar y deformar';

  @override
  String get workspaceDockPanelShape => 'Forma';

  @override
  String get workspaceDockPanelText => 'Texto';

  @override
  String get workspacePcLayoutButton => 'Ajustes de diseño para PC';

  @override
  String get pcWorkspaceResizeGrip => 'Arrastra para cambiar el tamaño';

  @override
  String get pcWorkspaceLayoutScreenTitle => 'Ajustes de diseño para PC';

  @override
  String get pcWorkspaceLayoutIntroHint =>
      'Ajusta el orden y el ancho de los paneles cuando la pantalla de lienzo se abre en modo PC (horizontal + ratón/tableta gráfica conectados).';

  @override
  String get pcWorkspaceLayoutToolOrderSection =>
      'Orden de los paneles de herramientas';

  @override
  String get pcWorkspaceLayoutRightOrderSection =>
      'Orden del panel de capas, etc.';

  @override
  String get pcWorkspaceLayoutResetWidthButton => 'Restablecer ancho y alto';

  @override
  String get pcWorkspaceLayoutResetOrderButton =>
      'Restablecer orden predeterminado';

  @override
  String get pcWorkspaceLayoutResetWorkspaceConfirmBody =>
      'Se restaurarán el orden, el tamaño, el estado y el ajuste de contracción automática, y los paneles abiertos predeterminados.';

  @override
  String get pcWorkspaceLayoutResetSizeConfirmBody =>
      'Se restaurarán el ancho y el alto predeterminados de los paneles.';

  @override
  String get pcWorkspaceLayoutResetOrderConfirmBody =>
      'Se restaurará el orden predeterminado de los paneles.';

  @override
  String get canvasPreviewNavigatorTitle => 'Navegador';

  @override
  String get canvasEditMenuPreviewNavigator => 'Navegador';

  @override
  String get canvasEditMenuPreviewNavigatorSubtitle =>
      'Muestra una vista general reducida (navegador)';

  @override
  String get filterNamePrism => 'Prisma';

  @override
  String get filterNameThreshold => 'Umbral';

  @override
  String get filterMonochromeColorLabel => 'Color del monocromo';

  @override
  String get filterThresholdLabel => 'Umbral';

  @override
  String get filterNameFisheye => 'Ojo de pez';

  @override
  String get filterFisheyeStrength => 'Distorsión';

  @override
  String get filterNameChromaticAberration => 'Aberración cromática';

  @override
  String get filterChromaticAberrationStrength =>
      'Intensidad del desplazamiento';

  @override
  String get filterNameLensDistortion => 'Distorsión de lente';

  @override
  String get filterLensDistortionStrength =>
      'Intensidad de la lente (negativo = cóncava, positivo = convexa)';

  @override
  String get filterLensDistortionOffsetX =>
      'Ajuste fino del centro (horizontal)';

  @override
  String get filterNamePixelate => 'Pixel art';

  @override
  String get filterNameAuroraHologram => 'Cambio de textura';

  @override
  String get filterAuroraHologramStrength => 'Intensidad';

  @override
  String get filterAuroraHologramBrightness => 'Brillo';

  @override
  String get filterAuroraHologramSaturation => 'Saturación';

  @override
  String get filterHologramKeepLines => 'Conservar el dibujo de líneas';

  @override
  String get filterHologramKeepLinesHint =>
      'Las líneas finas casi negras (el dibujo de líneas de la misma capa) conservan su color; solo las superficies reciben la textura.';

  @override
  String get filterHologramAutoRelief => 'Relieve automático';

  @override
  String get filterHologramAutoReliefHint =>
      'Desactivado: los colores siguen la luz y la sombra del dibujo y su sombreado se conserva tal cual. Activado: añade relieve y sombreado automáticamente según las formas.';

  @override
  String get filterAuroraHologramPresetSilverHologram => 'Holograma aurora';

  @override
  String get filterAuroraHologramPresetSilverFoil => 'Plata platino';

  @override
  String get filterAuroraHologramPresetSampledGold => 'Oro muestreado';

  @override
  String get filterAuroraHologramPresetLuminousPearl => 'Perla luminosa';

  @override
  String get filterAuroraHologramPresetAuroraPastel => 'Pastel aurora';

  @override
  String get filterAuroraHologramPresetDarkRainbow => 'Arcoíris oscuro';

  @override
  String get filterNameBackgroundBlend => 'Mimetismo de fondo';

  @override
  String get filterBackgroundBlendDirection =>
      'Dirección de sombra/luz (vinculada)';

  @override
  String get filterBackgroundBlendLength =>
      'Longitud de sombra/luz (vinculada)';

  @override
  String get filterBackgroundBlendBlur => 'Intensidad de desenfoque';

  @override
  String get filterPixelateBlockSize => 'Tamaño de bloque';

  @override
  String get filterPixelateDither => 'Tramado';

  @override
  String get filterPixelateDitherHint =>
      'Donde ningún color se acerca, coloca los colores permitidos en un patrón regular para acercarse';

  @override
  String get filterPixelateModeBlock => 'Tamaño de bloque';

  @override
  String get filterPixelateModeDots => 'Número de puntos';

  @override
  String get filterPixelateDotsWide => 'Puntos a lo ancho';

  @override
  String get filterPixelateDotsHigh => 'Puntos a lo alto';

  @override
  String filterPixelateDotsSummary(int wide, int high) {
    return '$wide × $high puntos';
  }

  @override
  String get filterLensDistortionOffsetY => 'Ajuste fino del centro (vertical)';

  @override
  String get filterLensDistortionNoMaskHint =>
      'Pinta en el lienzo, con «Pincel» o «Bote de pintura», el área que quieres convertir en lente (por ejemplo, los cristales de unas gafas). Si hay una selección o una capa de selección, se parte de esa área.';

  @override
  String get filterLensMaskTitle => 'Área de la lente';

  @override
  String get filterLensMaskPen => 'Pincel';

  @override
  String get filterLensMaskEraser => 'Goma de borrar';

  @override
  String get filterLensMaskBucket => 'Bote de pintura';

  @override
  String get filterLensMaskBrushSize => 'Tamaño del pincel';

  @override
  String get filterLensMaskClear => 'Borrar área';

  @override
  String get filterSelectionOnlyHint => 'Se aplica solo dentro de la selección';

  @override
  String get tipsStockingDenierTitle =>
      'Las tramas de medias se oscurecen al subir el denier';

  @override
  String get tipsStockingDenierDesc =>
      'En la lista de tramas, las de menos de 40 deniers se llaman medias y las de 40 deniers o más, medias opacas. El denier indica el grosor del hilo. Todas tienen la misma separación de malla; cuanto más alto es el denier, más grueso es el hilo, así que la trama se ve más oscura y deja ver menos la piel. Con 20 deniers la piel se transparenta claramente, y con 80 deniers parecen unas medias negras casi opacas. Elige la que mejor vaya con las piernas del personaje.';

  @override
  String get tipsFisheyeChromaticTitle =>
      'Usa los filtros de ojo de pez y aberración cromática para una distorsión y franjas tipo lente';

  @override
  String get tipsFisheyeChromaticDesc =>
      'El filtro de ojo de pez abomba el centro del encuadre y comprime los bordes, recreando la curvatura de una toma con lente gran angular o de ojo de pez. El filtro de aberración cromática desplaza ligeramente los canales RGB para recrear las franjas de color de una lente barata. Ambos están disponibles como filtros de dibujo (aplicados directamente a una capa) y como filtros de efecto (aplicados a un rango en la línea de tiempo). El centro del ojo de pez también se puede mover arrastrando el + del lienzo.';

  @override
  String get tipsLensDistortionTitle =>
      'Recrea la distorsión vista a través de unas gafas con el filtro de distorsión de lente';

  @override
  String get tipsLensDistortionDesc =>
      'Elige el filtro de distorsión de lente y pinta en el lienzo el área de la lente (por ejemplo, los cristales de unas gafas) con el «Pincel» del panel, o toca con el «Bote de pintura» una zona rodeada de líneas; la deformación local del filtro se aplicará solo a esa área. Lo que se salga se borra con la «Goma de borrar», y cada trazo se puede deshacer y rehacer de uno en uno. Si hay una selección o una capa de selección, el área parte de ella. El control de intensidad reduce el área como una lente cóncava con valores negativos y la amplía como una lente convexa con valores positivos, y también puedes ajustar la posición del centro. Puedes pintar ambas lentes y aplicar el efecto a las dos juntas. El área pintada nunca aparece en las exportaciones ni en la obra final. También resulta útil para recrear el aspecto de un paisaje visto a través del objetivo de una cámara: pinta una zona amplia, como el fondo, y aplica una intensidad suave.';

  @override
  String get tipsSphereShadingTitle =>
      'Da volumen redondo de una vez con el Sombreado esférico';

  @override
  String get tipsSphereShadingDesc =>
      'El filtro Sombreado esférico aplica el color de luz dentro de una luz elíptica y el color de sombra fuera de ella, solo donde hay dibujo. Mueve y redimensiona la luz con los deslizadores o arrastrando en el lienzo el + (posición) y los tiradores redondos (tamaño), y suaviza el borde con Desenfoque del borde para lograr un sombreado redondeado como el de una esfera. Cada color tiene su propio modo de fusión (por ejemplo, Multiplicar para la sombra y Pantalla para la luz); con «Ambas en una fusión», un degradado del color de sombra al de luz se aplica con un solo modo de fusión, como Luz fuerte. Un color puede ser transparente, y entonces ese lado queda igual. Si hay una selección o una capa de selección pintada, el sombreado se aplica solo allí.';

  @override
  String get tipsBackgroundBlendTitle => 'Integrar un personaje en el fondo';

  @override
  String get tipsBackgroundBlendDesc =>
      'Para que un personaje dibujado encaje con naturalidad en una foto o pintura de fondo, aplica primero el filtro de dibujo «Mimetismo de fondo» a la capa del personaje. Lleva tus colores al rango de luminosidad y saturación del fondo y añade de una vez el color general del fondo (Superponer), la luz y la sombra con el color de las propias sombras del fondo (Luz fuerte), la luz que rebota desde abajo (Pantalla) y las luces intensas como el neón (Suma (brillo)). Para afinar más, pinta primero las sombras grandes en una capa Multiplicar o Luz fuerte, y añade los reflejos de cada material (cristal, metal) y la luz del contorno en capas Pantalla o Suma (brillo). Deja la parte que quieres destacar (como la cara) clara y viva y oscurece un poco el entorno con Viñeta para que resalte. Termina ajustando el color general con Curva de tonos o Niveles.';

  @override
  String get tipsLineArtExtractionTitle =>
      'Extrae el dibujo lineal combinando ajuste de color, umbral y transparencia por brillo';

  @override
  String get tipsLineArtExtractionDesc =>
      'Aumenta el contraste con el ajuste de color para que las líneas destaquen, y luego usa el filtro de umbral para dividir la imagen en blanco y negro puros: las líneas se separan claramente del resto. El control deslizante de umbral te permite ajustar el grosor de la línea y lo tenue o marcada que se ve. Por último, usa «Transparencia por brillo (gris)» desde el menú de tres puntos de la capa para volver transparentes las zonas blancas (todo excepto las líneas), dejando solo el dibujo lineal. Útil para extraer un dibujo lineal limpio a partir de una foto o un boceto.';

  @override
  String get tipsLineColorUsageTitle =>
      'Elige el modo de color de línea según el uso para un mejor acabado';

  @override
  String get tipsLineColorUsageDesc =>
      'Para mantener claro el contorno de una parte sin que el trazo destaque demasiado, elige «Trazado de color / mezcla con el trazo» en «Color del trazo». Para las partes de sombras o luces, selecciona «Igual que el relleno»: el trazo seguirá el color del relleno y no resaltará como una línea más oscura. Elige «Color especificado» si quieres usar deliberadamente otro color de línea.';

  @override
  String get tipsBlushAutofillTitle =>
      'El relleno automático llega hasta el rubor suave';

  @override
  String get tipsBlushAutofillDesc =>
      'Pon el color de línea en un color especificado transparente, y el relleno en un degradado Radial (centro→exterior) con el rosa del rubor y transparente como sus dos colores: así se coloca solo el rubor de las mejillas suavemente sobre la piel. Ajusta la opacidad del rubor y la posición del punto de color para que se integre aún mejor.';

  @override
  String get autofillPartResetTraceButton => 'Restablecer';

  @override
  String get premiumScreenTitle => 'Premium';

  @override
  String get premiumComparisonPremium => 'Premium';

  @override
  String premiumRegisteredDateLabel(String date) {
    return 'Registrado: $date';
  }

  @override
  String premiumNextRenewalDateLabel(String date) {
    return 'Próxima renovación: $date';
  }

  @override
  String get workspaceAppliedSnackbar =>
      'Se aplicaron los ajustes del espacio de trabajo.';

  @override
  String get workspaceSaveAsButton =>
      'Guardar espacio de trabajo con nombre / Sobrescribir';

  @override
  String get workspaceShareButton => 'Compartir espacio de trabajo';

  @override
  String get workspaceShareSelectTitle =>
      'Selecciona un espacio de trabajo para compartir';

  @override
  String workspaceShareFailedSnackbar(String error) {
    return 'Error al compartir: $error';
  }

  @override
  String get workspaceImportFromFileButton => 'Importar desde archivo';

  @override
  String workspaceImportFailedSnackbar(String error) {
    return 'Error al importar: $error';
  }

  @override
  String get workspaceNameRequiredError => 'Introduce un nombre.';

  @override
  String get workspaceOverwriteSelectTitle =>
      'Selecciona un espacio de trabajo para sobrescribir';

  @override
  String get workspaceOverwriteConfirmTitle => 'Confirmar sobrescritura';

  @override
  String workspaceOverwriteConfirmBody(String name) {
    return 'Esto sobrescribirá «$name» con los ajustes actuales. Se perderá su contenido anterior. ¿Continuar?';
  }

  @override
  String get workspaceOverwriteButton => 'Sobrescribir';

  @override
  String get splashCommunityButtonTitle => 'Plaza de Obras';

  @override
  String get splashCommunityButtonSubtitle => 'Ver obras publicadas';

  @override
  String get splashCreateButton => 'Crear una animación';

  @override
  String get communitySampleBadge => 'Datos de ejemplo';

  @override
  String get communityScreenTitle => 'Plaza de Obras';

  @override
  String get communityTabNew => 'Novedades';

  @override
  String get communityTabRanking => 'Ranking';

  @override
  String get communityTabFavoriteAuthors => 'Siguiendo';

  @override
  String get communitySearchHint => 'Buscar por título o nombre de usuario';

  @override
  String get communitySearchClearTooltip => 'Borrar búsqueda';

  @override
  String get communityEmptyState => 'No hay obras para mostrar';

  @override
  String get communityFilterNoResults =>
      'Ninguna obra coincide con los filtros';

  @override
  String get communityClearFilters => 'Quitar los filtros';

  @override
  String get communitySearchPendingHint =>
      'Aún no has buscado esto. Pulsa Buscar para actualizar los resultados';

  @override
  String communitySearchNoResults(String query) {
    return 'No se encontraron obras que coincidan con «$query»';
  }

  @override
  String get communityTagSearchHint => 'Buscar por etiqueta';

  @override
  String get communityAddTagButton => 'Añadir etiqueta';

  @override
  String get communityAddTagDialogTitle => 'Añadir etiqueta';

  @override
  String get communityAddTagDialogHint => 'Introduce un nombre de etiqueta';

  @override
  String get communityTagLockTooltip =>
      'Bloquear esta etiqueta (solo el autor)';

  @override
  String get communityTagUnlockTooltip =>
      'Desbloquear esta etiqueta (solo el autor)';

  @override
  String get communityRemoveTagTooltip => 'Eliminar esta etiqueta';

  @override
  String get communityPostButton => 'Publicar';

  @override
  String get communityRankingPeriodAllTime => 'Total';

  @override
  String get communityRankingPeriodYearly => 'Anual';

  @override
  String get communityRankingPeriodMonthly => 'Mensual';

  @override
  String get communityRankingPeriodWeekly => 'Semanal';

  @override
  String get communityRankingPeriodDaily => 'Diario';

  @override
  String get communityRankingSortBookmarks => 'Marcadores';

  @override
  String get communityRankingSortAscendingTooltip =>
      'Ascendente (menor primero)';

  @override
  String get communityRankingSortDescendingTooltip =>
      'Descendente (mayor primero)';

  @override
  String communityWorkDetailPostedLabel(String date) {
    return 'Publicado el $date';
  }

  @override
  String get communityWorkDetailViewOnYoutube => 'Ver en YouTube';

  @override
  String get communityWorkDetailViewOnYoutubeShort => 'YouTube';

  @override
  String get communityWorkDetailBookmarkAdd => 'Marcar';

  @override
  String get communityWorkDetailBookmarkAddShort => 'Marcar';

  @override
  String get communityWorkDetailBookmarkRemove => 'Marcado';

  @override
  String get communityWorkDetailBookmarkRemoveShort => 'Marcado';

  @override
  String get communityWorkDetailReportButton => 'Denunciar';

  @override
  String get communityWorkDetailBlockButton => 'Bloquear';

  @override
  String get communityVisibilityCardTitle => 'Visibilidad en la Plaza de Obras';

  @override
  String get communityVisibilityPublishedDesc =>
      'Visible: aparece en Novedades y en la lista de obras de este autor.';

  @override
  String get communityVisibilityHiddenDesc =>
      'Oculto: se elimina de Novedades, Rankings y la lista de obras de este autor (es un ajuste independiente de la visibilidad en YouTube).';

  @override
  String get communityVisibilityHiddenBadge => 'Oculto';

  @override
  String get communityWorkDetailTitle => 'Detalles de la obra';

  @override
  String get communityWorkHiddenByFilterMessage =>
      'Esta obra está oculta por tus filtros de visualización';

  @override
  String get communityWorkHiddenByMuteMessage =>
      'Esta obra no se muestra porque ocultaste a este creador';

  @override
  String get communityBookmarkAddedMessage => 'Marcaste esta obra';

  @override
  String get communityBookmarkRemovedMessage =>
      'Quitaste esta obra de tus marcadores';

  @override
  String get communityRecommendAddedMessage => 'Recomendaste esta obra';

  @override
  String get communityRecommendRemovedMessage => 'Retiraste tu recomendación';

  @override
  String get communityEditFailed =>
      'No se pudo guardar el cambio. Comprueba la conexión e inténtalo de nuevo.';

  @override
  String get communityEditSignInRequired =>
      'Inicia sesión con tu cuenta de Google para hacer este cambio';

  @override
  String get communityFloatingPreviewDetailButton => 'Detalles';

  @override
  String get communityFloatingPreviewResizeTooltip =>
      'Cambiar el tamaño de la vista previa';

  @override
  String get communityFloatingPreviewMoveHint =>
      'Arrastra para mover. También puedes usar Alt + las flechas.';

  @override
  String get communityFloatingPreviewCompactHint =>
      'Abre Detalles para ver esta obra.';

  @override
  String communityAuthorWorksCount(int count) {
    return '$count obras';
  }

  @override
  String communityAuthorFollowerCount(int count) {
    return '$count seguidores';
  }

  @override
  String communityAuthorFollowingCount(int count) {
    return 'Siguiendo a $count';
  }

  @override
  String get communityFollowNotificationsTooltip => 'Notificaciones';

  @override
  String get communityFollowNotificationsEmpty => 'No hay notificaciones';

  @override
  String get communityFollowNotificationsSignInRequired =>
      'Inicia sesión con Google para ver tus notificaciones de la Plaza de Obras.';

  @override
  String get communityNoWorksMessage => 'No hay obras';

  @override
  String get communityFavoriteAuthorFollow => 'Seguir';

  @override
  String get communityFavoriteAuthorFollowing => 'Siguiendo';

  @override
  String get communityFavoriteAuthorsEmptyTitle =>
      'Aún no sigues a ningún autor';

  @override
  String get communityFavoriteAuthorsEmptyBody =>
      'Sigue a un creador desde su página para ver aquí sus últimas obras.';

  @override
  String get communityRepostCount => 'Recomendaciones';

  @override
  String get communityViewCount => 'Visualizaciones';

  @override
  String get communityLikeCount => 'Me gusta';

  @override
  String get communityCommentCount => 'Comentarios';

  @override
  String get communityCountsFetching => 'Cargando';

  @override
  String get communityRepostButton => 'Recomendar';

  @override
  String get communityRepostButtonShort => 'Recomendar';

  @override
  String get communityRepostedButton => 'Recomendado';

  @override
  String get communityRepostedButtonShort => 'Recomendado';

  @override
  String communityRepostedByBadge(String name) {
    return 'Recomendado por $name';
  }

  @override
  String get communityAuthorSortPosted => 'Fecha de publicación';

  @override
  String get communityAuthorTabWorks => 'Obras';

  @override
  String get communityAuthorTabBookmarks => 'Marcadores';

  @override
  String get communityAuthorTabReposts => 'Recomendaciones';

  @override
  String get communityBookmarksHiddenMessage =>
      'Tus obras marcadas aún no se han cargado o ya no son públicas';

  @override
  String get communityBookmarksEmptyMessage => 'No hay obras marcadas';

  @override
  String get communityShortsBadge => 'Vertical';

  @override
  String get communityLandscapeBadge => 'Horizontal';

  @override
  String get communityShowPortraitWorks => 'Ver obras verticales';

  @override
  String get communityShowLandscapeWorks => 'Ver obras horizontales';

  @override
  String get communityNoPortraitWorksHere =>
      'No hay obras verticales en esta lista';

  @override
  String get communityNoLandscapeWorksHere =>
      'No hay obras horizontales en esta lista';

  @override
  String get communityVideoTypeFilterTooltip => 'Filtrar por tipo de vídeo';

  @override
  String get communityVideoTypeFilterAll => 'Todos';

  @override
  String get communityVideoTypeFilterShortOnly => 'Solo vertical';

  @override
  String get communityVideoTypeFilterLongOnly => 'Solo horizontal';

  @override
  String get communityShortsModeExitTooltip => 'Salir del modo vertical';

  @override
  String get communityShortsPrevious => 'Obra anterior';

  @override
  String get communityShortsNext => 'Obra siguiente';

  @override
  String get pixelColorModeLabel => 'Modo de color';

  @override
  String get pixelColorModeNone => 'No limitar colores';

  @override
  String get pixelColorModePalette => 'Elegir de una paleta';

  @override
  String get pixelColorModeExplicit => 'Especificar colores';

  @override
  String get pixelColorModeCount => 'Especificar número de colores';

  @override
  String get pixelColorChipDeleteTooltip => 'Eliminar este color';

  @override
  String get pixelColorChipAddButton => 'Añadir color';

  @override
  String get pixelArtPaletteNameRequiredError =>
      'Introduce un nombre de paleta';

  @override
  String get pixelArtPaletteEditTitle => 'Editar paleta';

  @override
  String get pixelArtPaletteAddTitle => 'Añadir paleta';

  @override
  String get pixelArtPaletteNameLabel => 'Nombre de la paleta';

  @override
  String get pixelArtPalettePickerTitle => 'Elegir paleta';

  @override
  String get pixelArtPalettePickerEmpty =>
      'Aún no hay paletas guardadas. Toca «Añadir» para crear una.';

  @override
  String get pixelArtPalettePickerApplyButton => 'Aplicar';

  @override
  String get storageScreenTitle => 'Liberar espacio';

  @override
  String get storageDeviceChartTitle => 'Almacenamiento del dispositivo';

  @override
  String get storageBreakdownChartTitle => 'Desglose de NIARIM';

  @override
  String get storageActionsTitle => 'Organizar';

  @override
  String get storageCalculating => 'Calculando…';

  @override
  String get storageBreakdownLoadFailed => 'No se pudo calcular el desglose';

  @override
  String get storageBreakdownIncomplete =>
      'No se pudieron leer algunos datos; los totales pueden ser inferiores al uso real';

  @override
  String get storageBreakdownEmpty =>
      'Todavía no hay datos. Cuando crees un proyecto, el desglose aparecerá aquí.';

  @override
  String get storageDeviceSpaceUnavailable =>
      'No se pudo consultar el almacenamiento del dispositivo';

  @override
  String get storageCategoryNiarimTotal => 'NIARIM';

  @override
  String get storageCategoryOtherApps => 'Otros';

  @override
  String get storageCategoryFree => 'Espacio libre';

  @override
  String get storageCategoryMaterials => 'Materiales';

  @override
  String get storageCategoryProjectData => 'Datos del proyecto';

  @override
  String get storageCategoryExports => 'Archivos exportados';

  @override
  String get storageCategoryCustomAssets =>
      'Recursos personalizados y modelos de voz';

  @override
  String get storageCategoryCache => 'Caché';

  @override
  String get storageCategoryTrash => 'Papelera';

  @override
  String get storageClearCacheButton => 'Borrar caché';

  @override
  String get storageRemoveUnusedMaterialsButton =>
      'Eliminar materiales sin usar (todos los proyectos)';

  @override
  String storageRemoveUnusedMaterialsConfirmBody(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count recursos sin usar',
      one: '$count recurso sin usar',
    );
    return '¿Eliminar $_temp0 ($size)? Esta acción no se puede deshacer.';
  }

  @override
  String get storageNoUnusedMaterials => 'No hay recursos sin usar.';

  @override
  String get storageEmptyTrashButton => 'Vaciar papelera';

  @override
  String storageEmptyTrashKeptUnreadFolders(String retry) {
    return 'No se vació la papelera. Las carpetas con proyectos que no se pudieron cargar no se pueden eliminar hasta que se carguen. Pulsa «$retry» en Inicio para volver a cargarlos.';
  }

  @override
  String get storageOrganizeProjectsButton => 'Organizar proyectos';

  @override
  String get storageEraseAllButton => 'Borrar todos los datos (restablecer)';

  @override
  String storageClearCacheDoneSnackbar(String size) {
    return 'Se liberaron $size de caché';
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
  String get storageEraseAllConfirmTitle => '¿Borrar todos los datos?';

  @override
  String get storageEraseAllConfirmBody =>
      'NIARIM vuelve al estado de recién instalada y se reinicia desde la pantalla de inicio. No se puede deshacer.';

  @override
  String get storageEraseAllErasedTitle => 'Se borra';

  @override
  String get storageEraseAllErasedItems =>
      'Proyectos y materiales (incluidos la papelera, los guardados y el guardado automático)\nArchivos exportados\nTus pinceles, tramas, sellos, paletas, temas, fuentes y macros\nTodos los ajustes (también se cierra la sesión de Google)';

  @override
  String get storageEraseAllKeptTitle => 'Se conserva';

  @override
  String get storageEraseAllKeptItems =>
      'Ópalos, misiones y tu suscripción Premium (se conservan en tu cuenta de Google; inicia sesión con la misma cuenta para recuperarlos)\nObras publicadas en la Plaza de Obras\nArchivos compartidos con otras apps y exportaciones anteriores en carpetas compartidas';

  @override
  String get storageEraseAllConfirmWord => 'BORRAR';

  @override
  String storageEraseAllConfirmPrompt(String word) {
    return 'Para confirmar, escribe $word';
  }

  @override
  String get storageEraseAllInProgress => 'Borrando todos los datos…';

  @override
  String get storageEraseAllDoneSnackbar =>
      'Se borraron todos los datos. Reinicia la app.';

  @override
  String get homeDrawerStorage => 'Liberar espacio';

  @override
  String get helpStorageTitle => 'Liberar espacio';

  @override
  String get helpStorageDesc =>
      'Consulta cuánto espacio usa NIARIM en tu dispositivo y un desglose de su contenido interno (proyectos, materiales, archivos exportados, pinceles/tramas/sellos/fuentes personalizados, caché y papelera) en gráficos circulares. Puedes borrar la caché, eliminar materiales sin usar en todos los proyectos, vaciar la papelera, organizar proyectos o borrar todos los datos (restablecer).';

  @override
  String get helpWidgetSettingsTitle => 'Widgets de la pantalla de inicio';

  @override
  String get helpWidgetSettingsDesc =>
      'Ajustes de los tres tipos de widget que puedes colocar en la pantalla de inicio del teléfono: «Arranque», «Crear una animación» y «Plaza de Obras». Los widgets en sí se añaden manteniendo pulsada la pantalla de inicio, no desde dentro de la app. En cada widget puedes elegir el aspecto entre «Seguir el tema de la app», «Elegir un color» y «Elegir una obra». «Elegir un color» te deja indicar el color de fondo y el color de texto e iconos. «Elegir una obra» usa el mismo orden, modo de visualización, búsqueda y filtro de favoritos que la pestaña de proyectos, y luego te deja elegir el fotograma exacto en una vista previa con controles de reproducción. Los widgets de la pantalla de inicio son una función de Android y no están en la versión de Windows.';

  @override
  String get colorPickerImportPaletteTooltip => 'Importar paleta';

  @override
  String get colorPickerSharePaletteTooltip => 'Compartir';

  @override
  String get colorPickerShareViaFile => 'Compartir como archivo';

  @override
  String colorPickerShareFailedSnackbar(String error) {
    return 'Error al compartir: $error';
  }

  @override
  String get colorPickerShareViaQr => 'Compartir como código QR';

  @override
  String get qrShareTooLargeHint =>
      'Los recursos con imágenes o demasiados datos para un QR deben compartirse como archivos.';

  @override
  String get colorPickerImportViaFile => 'Elegir un archivo';

  @override
  String colorPickerImportFailedSnackbar(String error) {
    return 'Error al importar: $error';
  }

  @override
  String get colorPickerImportViaQr => 'Pegar texto de código QR';

  @override
  String get qrImportFailedError =>
      'No se pudo importar. Comprueba que el texto sea correcto.';

  @override
  String get qrImportHint =>
      'Escanea el código QR mostrado en el otro dispositivo con una app de cámara estándar y pega aquí el texto copiado.';

  @override
  String get qrImportFieldHint => 'Pega el texto escaneado';

  @override
  String get qrImportPasteButton => 'Pegar desde el portapapeles';

  @override
  String get qrImportSubmitButton => 'Importar';

  @override
  String get qrShareHint =>
      'Escanea este código QR con una app de cámara estándar para copiar el texto. En el otro dispositivo, usa «Importar» para pegar el texto copiado.';

  @override
  String get qrShareCopiedSnackbar => 'Texto copiado';

  @override
  String get qrShareCopyButton => 'Copiar texto';

  @override
  String get toolbarItemBlur => 'Desenfoque gaussiano';

  @override
  String get toolbarItemMosaic => 'Mosaico';

  @override
  String get toolbarFingerSubtoolWarp => 'Deformar';

  @override
  String get brushSettingsEdgeJitterTitle => 'Sangrado de borde';

  @override
  String get filterNameInkPool => 'Acumulación de tinta';

  @override
  String get filterInkPoolColor => 'Color';

  @override
  String get filterInkPoolRange => 'Rango';

  @override
  String get filterInkPoolCenterWidth => 'Grosor central';

  @override
  String get filterInkPoolMaxAngle => 'Ángulo máximo';

  @override
  String get filterInkPoolMaxAngleHint =>
      'La tinta se acumula en los ángulos donde las líneas se encuentran con este ángulo o menos (90° abarca los agudos y rectos; 180°, también los obtusos).';

  @override
  String filterInkPoolLayerNameSuffix(String name) {
    return '$name (Acumulación de tinta)';
  }

  @override
  String get filterCanvasEyedropperTooltip => 'Elegir color del lienzo';

  @override
  String get filterInkPoolEyedropperHint =>
      'Toca el lienzo para elegir el color de acumulación de tinta';

  @override
  String get filterOutlineEyedropperHint =>
      'Toca el lienzo para elegir el color del contorno';

  @override
  String get filterNameAutoLineart => 'Entintado automático';

  @override
  String get filterAutoLineartRoughWidth => 'Grosor del boceto';

  @override
  String get filterAutoLineartOutputWidth => 'Grosor de línea';

  @override
  String get filterAutoLineartTaperLength => 'Longitud del afinado';

  @override
  String get filterAutoLineartTaper => 'Afinar los extremos';

  @override
  String get filterAutoLineartSmoothing => 'Suavizado';

  @override
  String filterAutoLineartLayerNameSuffix(String name) {
    return '$name (Entintado automático)';
  }

  @override
  String get customAutomationTitle => 'Macros';

  @override
  String get customAutomationAdd => 'Añadir automatización';

  @override
  String get customAutomationNewTitle => 'Nueva automatización';

  @override
  String get customAutomationNameLabel => 'Nombre';

  @override
  String get customAutomationStartRecording => 'Iniciar grabación';

  @override
  String get customAutomationStopRecording => 'Detener grabación';

  @override
  String get customAutomationRunConfirmTitle =>
      '¿Ejecutar esta automatización?';

  @override
  String get customAutomationCurrentFrame => 'Ejecutar en el fotograma actual';

  @override
  String get customAutomationAllFrames => 'Ejecutar en todos los fotogramas';

  @override
  String get customAutomationYes => 'Sí';

  @override
  String get customAutomationNo => 'No';

  @override
  String get customAutomationRenameTitle => 'Cambiar nombre';

  @override
  String get customAutomationDeleteTitle => '¿Eliminar esta automatización?';

  @override
  String get customAutomationImport => 'Importar automatización';

  @override
  String get customAutomationExport => 'Compartir / exportar';

  @override
  String get customAutomationRerecord => 'Volver a grabar';

  @override
  String get customAutomationImportInvalid =>
      'No se puede importar este archivo';

  @override
  String get customAutomationEmpty => 'No hay automatizaciones grabadas';

  @override
  String customAutomationStepCount(int count) {
    return '$count pasos';
  }

  @override
  String get customAutomationStopConfirmTitle =>
      '¿Dejar de registrar esta automatización?';

  @override
  String get customAutomationStopConfirmContinue => 'Continuar';

  @override
  String get customAutomationReviewHint =>
      'Reordena o elimina pasos antes de guardar';

  @override
  String get customAutomationNoRecordedSteps => 'No se grabaron acciones';

  @override
  String get customAutomationCanvasStep => 'Acción de lienzo';

  @override
  String get customAutomationTimelineStep => 'Acción de línea de tiempo';

  @override
  String get customAutomationBackToRecording => 'Volver a grabación';

  @override
  String get customAutomationStopConfirmStop => 'Dejar';

  @override
  String get filterNameVhsNoise => 'Ruido VHS';

  @override
  String get filterNameMosaic => 'Mosaico';

  @override
  String get filterNameGenericNoise => 'Ruido';

  @override
  String get filterVhsNoiseStrength => 'Ruido';

  @override
  String get filterVhsScanlineStrength => 'Líneas de barrido';

  @override
  String get filterVhsColorBleed => 'Sangrado de color';

  @override
  String get filterVhsTracking => 'Seguimiento';

  @override
  String get timelineEffectTypeVhsNoise => 'Ruido VHS';

  @override
  String get customAutomationSpecifiedFrames =>
      'Ejecutar en fotogramas especificados';

  @override
  String get customAutomationFrameFrom => 'Fotograma inicial';

  @override
  String get customAutomationFrameTo => 'Fotograma final';

  @override
  String get customAutomationFrameRangeInvalid =>
      'Introduce un intervalo de fotogramas válido.';

  @override
  String get customAutomationRunAction => 'Ejecutar';

  @override
  String get customAutomationFavoriteAction => 'Añadir a favoritos';

  @override
  String get customAutomationUnfavoriteAction => 'Quitar de favoritos';

  @override
  String get brushSettingsStrokeSection => 'Sensación del trazo';

  @override
  String get brushSettingsEffectsSection => 'Contorno, pliegue y repetición';

  @override
  String get brushSettingsPressureOnSection => 'Presión activada';

  @override
  String get brushSettingsPressureOffSection => 'Presión desactivada';

  @override
  String get brushSettingsWeakPressureLabel => 'Débil';

  @override
  String get brushSettingsStrongPressureLabel => 'Fuerte';

  @override
  String get helpCustomAutomationTitle =>
      'Automatización personalizada (grabación de acciones)';

  @override
  String get helpCustomAutomationDesc =>
      'Graba las acciones compatibles del lienzo o la línea de tiempo como una secuencia con nombre que puedes volver a ejecutar. Añade un elemento en Automatizaciones para iniciar la grabación y, antes de guardarlo, reordena o elimina pasos en la pantalla de revisión. Puedes cambiar el nombre, volver a grabar, eliminar, filtrar por favoritos, exportar e importar automatizaciones guardadas como archivos JSON. Si una automatización solo usa el lienzo y se grabó íntegramente en un fotograma, puedes ejecutarla en el fotograma actual, en un intervalo especificado o en todos los fotogramas. Las opciones de intervalo no aparecen en automatizaciones de la línea de tiempo ni en grabaciones que abarcan varios fotogramas. Grabar y ejecutar una automatización guardada requiere Premium o un beneficio de automatización activo. Al vencer el beneficio, las automatizaciones guardadas permanecen, pero ejecutarlas de nuevo requiere un beneficio activo.';

  @override
  String get tipsOfficialAutomationPresetsTitle =>
      'Adapta las macros oficiales a tu dibujo';

  @override
  String get tipsOfficialAutomationPresetsDesc =>
      'Los ajustes oficiales son «Dibujo lineal (digital)» (entintado automático → acumulación de tinta), «Extracción de dibujo lineal (analógico)» (ajuste de color → umbral → transparencia por brillo) y «Trazado de color del dibujo lineal» (se ejecuta sobre el dibujo lineal: los colores pintados debajo, en una capa nueva con recorte al dibujo lineal → desenfocar, duplicar y combinar → ajuste de trazado de color, para que cada línea tome un tono más profundo del color contiguo). Al volver a grabar se añaden acciones compatibles. En la pantalla de revisión puedes reordenar o eliminar pasos. Expórtalo antes de editarlo si quieres conservar una forma sencilla de volver a la configuración original. Los preajustes oficiales también son automatizaciones, así que ejecutarlos o editarlos requiere Premium o un beneficio de automatización activo.';

  @override
  String get tipsTexturePrismVhsTitle =>
      'Prueba Textura, Prisma y VHS en capas duplicadas';

  @override
  String get tipsTexturePrismVhsDesc =>
      'El filtro Cambio de textura parte de Holograma aurora, Oro muestreado, Plata platino, Perla luminosa, Pastel aurora o Arcoíris oscuro, y permite ajustar brillo y saturación. Prisma crea una banda de luz con el desenfoque y la dirección del arcoíris; Ruido VHS combina ruido, saturación, brillo y contraste para imitar una cinta antigua. Probar cada efecto en una capa duplicada facilita la comparación; marca como favoritos los ajustes que quieras reutilizar. El Relieve automático de Cambio de textura está desactivado por defecto, así que los colores siguen la luz y la sombra del dibujo y su sombreado se conserva; actívalo para añadir relieve y sombreado automáticamente según las formas.';

  @override
  String get customAutomationExecutionFailed =>
      'No se pudo completar la automatización. Revisa sus ajustes y la capa de destino.';

  @override
  String get brushLateralRepeat => 'Repetición lateral';

  @override
  String get brushLateralRepeatCount => 'Cantidad de repeticiones';

  @override
  String get brushLateralRepeatSpacing => 'Espaciado lateral';

  @override
  String get brushOutline => 'Contorno';

  @override
  String get brushOutlineWidth => 'Ancho del contorno';

  @override
  String get brushOutlineColor => 'Color del contorno';

  @override
  String get brushOutlineColorPicker => 'Selector de color';

  @override
  String get brushOutlineEyedropper => 'Cuentagotas';

  @override
  String get brushOutlineKeepOverlap => 'Mantener superposiciones';

  @override
  String get brushOutlineKeepOverlapHelp =>
      'Activado: también se dibuja el contorno donde los trazos se superponen. Desactivado: los trazos superpuestos se fusionan; donde se superponen no se dibujan contornos ni líneas de pliegue, y solo se contornea el exterior de la forma combinada.';

  @override
  String get brushOutlineAccent => 'Variación de grosor';

  @override
  String get brushOutlineAccentWidth => 'Ancho del contorno en el vértice';

  @override
  String get brushOutlineAccentHelp =>
      'Engrosa el contorno hacia el vértice de cada curva del trazo: conserva el ancho del contorno donde la curva empieza y termina, y alcanza poco a poco este ancho en el vértice (la presión y la entrada y salida nunca cambian el ancho del contorno, así que con esto el contorno tiene su propia variación). Se aplica al levantar el lápiz.';

  @override
  String get brushFold => 'Modo de pliegue';

  @override
  String get brushFoldCurveStart => 'Inicio de la curva de la línea de pliegue';

  @override
  String get brushFoldLength => 'Longitud del pliegue';

  @override
  String get brushFoldMode => 'Tipo de pliegue';

  @override
  String get brushFoldModeWaveTopView => 'Onda (vista superior)';

  @override
  String get brushFoldModeWaveLowAngle => 'Onda (contrapicado)';

  @override
  String get brushFoldModeCurlRight => 'Rizo a la derecha';

  @override
  String get brushFoldModeCurlLeft => 'Rizo a la izquierda';

  @override
  String get brushFoldModeCrescent => 'Rizo de media luna';

  @override
  String get helpBrushFoldTitle => 'Pliegues del pincel';

  @override
  String get helpBrushFoldDesc =>
      'Activa Contorno en los ajustes del pincel para usar el Modo de pliegue. Desactivado, el pincel dibuja igual que el lápiz de contorno normal. Activado, la propia línea del lápiz de contorno se pliega y se riza según la dirección y las curvas del trazo que dibujas; no genera ondas automáticamente. En cada curva, una línea de pliegue sale del borde interior, se curva y se desvanece. Si el trazo sigue girando en el mismo sentido, aparece una línea de pliegue más sutil cada 270°. Hay cinco tipos de pliegue. Onda (vista superior) pone delante la parte dibujada antes y Onda (contrapicado), la dibujada después. Rizo a la derecha decide qué queda delante como si se enrollara hacia la derecha de la dirección de dibujo, y Rizo a la izquierda, hacia la izquierda; siguen el trazo, no la pantalla. Rizo de media luna sigue las curvas en C que dibujas para formar medias lunas encadenadas. Longitud del pliegue ajusta la longitud de la línea de pliegue (se adapta al tamaño del pincel), Ángulo del pliegue ajusta cuánto sigue la curva del trazo (al 50 % la sigue de forma natural) e Inicio de la curva de la línea de pliegue ajusta el grosor aparente del material (al 0 % se curva justo desde donde se ramifica). En el lápiz de contorno, la presión y el Afinado (entrada y salida) solo cambian la forma general, contorno incluido; el contorno conserva su grosor y el color nunca se aclara. Desactiva Mantener superposiciones en Contorno para fusionar los trazos superpuestos: sus uniones no se contornean ni se dibujan líneas de pliegue donde se superponen; solo se contornea el exterior de la forma combinada. Activa Variación de grosor en Contorno para engrosar el contorno hacia el vértice de cada curva: conserva el ancho del contorno donde la curva empieza y termina, y alcanza poco a poco el Ancho del contorno en el vértice (se aplica al levantar el lápiz).';

  @override
  String get tipsBrushFoldTitle =>
      'Elige qué parte del pliegue del cabello queda delante';

  @override
  String get tipsBrushFoldDesc =>
      'Activa Contorno y Modo de pliegue y prueba primero un trazo suave en forma de S con los valores iniciales. Elige Onda (vista superior) para poner delante la parte dibujada antes, u Onda (contrapicado) para la dibujada después. Para mostrar un mechón que se enrolla, compara Rizo a la derecha, que se enrolla hacia la derecha de la dirección de dibujo, con Rizo a la izquierda, que lo hace hacia la izquierda. Cuando dibujes una serie de curvas en C, usa Rizo de media luna para dar forma a sus medias lunas encadenadas. Todos los tipos usan las curvas que dibujas; un trazo recto no se convierte en onda automáticamente. Si las líneas de pliegue son cortas, sube Longitud del pliegue; si no se curvan lo suficiente, sube Ángulo del pliegue; para que el cabello o la cinta parezcan más finos, sube Inicio de la curva de la línea de pliegue. Desactiva el Modo de pliegue para volver a un trazo normal.';

  @override
  String get tipsFourPanelBrushTitle =>
      'Combina el pincel de cuatro viñetas con la regla recta';

  @override
  String get tipsFourPanelBrushDesc =>
      'El pincel Manga de cuatro viñetas coloca marcos cuadrados de línea fina a lo largo del trazo. El tamaño del pincel controla el tamaño de las viñetas y su separación. Activa la regla recta para alinearlas en horizontal o en vertical.';

  @override
  String get canvasSelectionReferenceWorkingLayer => 'Solo capa de trabajo';

  @override
  String get canvasSelectionReferenceVisibleLayers =>
      'Todas las capas visibles';

  @override
  String get brushTipSettingsTitle => 'Punta e imágenes';

  @override
  String get brushTipShapeLabel => 'Forma de la punta';

  @override
  String get brushTipRound => 'Redonda';

  @override
  String get brushTipSquare => 'Cuadrado hueco';

  @override
  String get brushTipHexagon => 'Hexágono';

  @override
  String get brushTipChain => 'Eslabón';

  @override
  String get brushTipBallChain => 'Cadena de bolas';

  @override
  String get brushTipRelativeSpacing => 'Espaciado según tamaño';

  @override
  String get brushTipSpacingRatio => 'Espaciado / tamaño';

  @override
  String get brushChainAspect => 'Proporción del eslabón';

  @override
  String get brushChainThickness => 'Grosor del eslabón';

  @override
  String get brushNibFlat => 'Punta plana';

  @override
  String get brushNibAngle => 'Ángulo de la punta';

  @override
  String get brushImagesAdd => 'Añadir imágenes';

  @override
  String get brushImageInkLabel => 'Zona de tinta de la imagen';

  @override
  String get brushImageInkDark => 'Píxeles oscuros';

  @override
  String get brushImageInkLight => 'Píxeles claros';

  @override
  String get brushImageInkAlpha => 'Píxeles opacos';

  @override
  String get brushImageInkHelp =>
      'Dibuja las zonas seleccionadas con el color actual. Añade varias imágenes para alternarlas entre trazos.';

  @override
  String get brushImageOrderLabel => 'Selección de imagen';

  @override
  String get brushImageOrderRandom => 'Aleatoria';

  @override
  String get brushImageOrderSequential => 'En orden';

  @override
  String get brushImageOrderRandomPerStamp => 'Aleatoria en cada toque';

  @override
  String get brushImageMoveUp => 'Subir';

  @override
  String get brushImageMoveDown => 'Bajar';

  @override
  String get brushImageRemove => 'Quitar imagen';

  @override
  String get filterNoiseStyle => 'Tipo de ruido';

  @override
  String get filterNoiseColor => 'Ruido de color';

  @override
  String get filterNoiseSeed => 'Semilla del patrón';

  @override
  String get communityContentFilterTitle => 'Filtros de visualización';

  @override
  String get communityNotificationSettingsTitle => 'Ajustes de notificaciones';

  @override
  String get communityHideGenerativeAiImageVideo =>
      'Ocultar obras con imágenes o vídeo de IA generativa';

  @override
  String get communityMutedWords => 'Palabras ocultas del título';

  @override
  String get communityMutedWordsHint =>
      'Oculta las obras cuyos títulos contienen estas palabras (no se comprueban creadores ni etiquetas). Añade y edita cada palabra por separado.';

  @override
  String get communityMutedTags => 'Etiquetas ocultas';

  @override
  String get communityMutedTagsHint =>
      'Oculta las obras con etiquetas coincidentes en la Plaza de Obras. Añade cada etiqueta por separado; no hace falta #.';

  @override
  String get communityMuteAddNew => 'Añadir nuevo';

  @override
  String get communityScrollToTop => 'Volver arriba';

  @override
  String get communityPostPeriodTitle => 'Fecha de publicación';

  @override
  String get communityDurationFilterTitle => 'Duración del vídeo';

  @override
  String get communitySavedSearches => 'Búsquedas guardadas';

  @override
  String get communitySignInPromptTitle => 'Iniciar sesión con Google';

  @override
  String get communitySignInPromptBody =>
      'Necesitas vincular Google para publicar, gestionar obras, seguir autores, usar marcadores y denunciar contenido.';

  @override
  String get communitySignInPromptConnect => 'Vincular cuenta Google';

  @override
  String get communitySignInUnavailable =>
      'El inicio de sesión con Google no está disponible, por lo que no se puede vincular la cuenta.';

  @override
  String get communitySaveSearch => 'Guardar la búsqueda actual';

  @override
  String get communitySavedSearchName => 'Nombre de la búsqueda';

  @override
  String get communitySavedSearchLimit => 'Puedes guardar hasta 10 búsquedas';

  @override
  String get communitySavedSearchEmpty => 'No hay búsquedas guardadas';

  @override
  String get communityDurationAny => 'Cualquier duración';

  @override
  String get communityDurationUpTo => 'Hasta N minutos (control deslizante)';

  @override
  String get communityDurationRange => 'Entre N y N minutos (números)';

  @override
  String communityDurationUpToMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutos o menos',
      one: '$count minuto o menos',
    );
    return '$_temp0';
  }

  @override
  String get communityDurationMinimum => 'Mín. minutos';

  @override
  String get communityDurationMaximum => 'Máx. minutos';

  @override
  String get communityTagExactMatch =>
      'Coincidencia exacta (desactivar para parcial)';

  @override
  String get communityMinimumViews => 'Vistas';

  @override
  String get communityMinimumBookmarks => 'Marcadores';

  @override
  String get communityPostPeriodAll => 'Cualquier fecha';

  @override
  String get communityPostPeriodToday => 'Hoy';

  @override
  String get communityPostPeriodWeek => 'Esta semana';

  @override
  String get communityPostPeriodMonth => 'Este mes';

  @override
  String get communityPostPeriodYear => 'Este año';

  @override
  String get communityPostPeriodCustom => 'Intervalo personalizado';

  @override
  String get communityPostPeriodChooseRange => 'Elegir fechas';

  @override
  String get communityMutedAuthors => 'Creadores ocultos';

  @override
  String get communityMutedAuthorsEmpty => 'No hay creadores ocultos';

  @override
  String get communityUnmuteAuthor => 'Volver a mostrar este creador';

  @override
  String get communityMyWorksManagementHeading => 'Gestionar obras';

  @override
  String get communityWorkTagsTitle => 'Etiquetas de la obra';

  @override
  String get communityWorkTagsHint =>
      'Añade, edita o elimina etiquetas. El bloqueo impide cambios de otras personas. Desbloquéala antes de editarla o eliminarla.';

  @override
  String get communityWorkEditTag => 'Editar etiqueta';

  @override
  String get communityWorkTagChangeFailed => 'No se pudo cambiar la etiqueta';

  @override
  String get communityWorkTagNgWordsTitle => 'Palabras bloqueadas en etiquetas';

  @override
  String communityWorkTagNgWordsHint(int max) {
    return 'Nadie, ni siquiera tú, puede añadir a esta obra una etiqueta que contenga una palabra registrada, ni renombrar una etiqueta para que la contenga. Al registrar una palabra también se quitan las etiquetas coincidentes ya puestas, incluidas las bloqueadas. Solo tú puedes ver esta lista. Hasta $max palabras por obra.';
  }

  @override
  String get communityWorkTagNgWordsEmpty => 'No hay palabras bloqueadas';

  @override
  String get communityAddTagNgWordButton => 'Añadir palabra bloqueada';

  @override
  String get communityAddTagNgWordDialogTitle => 'Añadir palabra bloqueada';

  @override
  String get communityAddTagNgWordDialogHint =>
      'Escribe una palabra que no quieres en las etiquetas';

  @override
  String get communityRemoveTagNgWordTooltip => 'Eliminar palabra bloqueada';

  @override
  String get communityRemoveTagNgWordConfirm =>
      '¿Eliminar esta palabra bloqueada?';

  @override
  String get communityWorkTagNgWordChangeFailed =>
      'No se pudo cambiar la palabra bloqueada';

  @override
  String get communityErrorTagNgWordBlocked =>
      'Esa etiqueta no se puede usar en esta obra. Elige otra etiqueta.';

  @override
  String get communityErrorOperatorNgBlocked =>
      'Esto contiene una expresión que no se puede usar. Cámbiala, por favor.';

  @override
  String communityErrorTagNgWordLimitExceeded(int max) {
    return 'Una obra puede tener hasta $max palabras bloqueadas en etiquetas.';
  }

  @override
  String get communityContainsGenerativeAiImageVideo =>
      'Contiene imágenes o vídeo de IA generativa';

  @override
  String get communityContainsGenerativeAiImageVideoHelp =>
      'Actívalo si se utilizó IA generativa para crear imágenes o vídeo de la obra. El software de síntesis de voz no está incluido.';

  @override
  String get communityAiImageVideoUpdateFailed =>
      'No se pudo cambiar «Contiene imágenes o vídeo de IA generativa». Comprueba la conexión e inténtalo de nuevo.';

  @override
  String get communityRetry => 'Reintentar';

  @override
  String get communityPlazaLoading => 'Cargando obras…';

  @override
  String get communityPlazaLoadFailedTitle => 'No se pudieron cargar las obras';

  @override
  String get communityPlazaLoadFailedBody =>
      'Comprueba la conexión e inténtalo de nuevo.';

  @override
  String get communityPlazaEmptyTitle => 'Aún no hay obras';

  @override
  String get communityPlazaEmptyBody =>
      'Las animaciones hechas con NIARIM aparecerán aquí cuando se publiquen.';

  @override
  String get communityReloadTooltip => 'Recargar';

  @override
  String get communityGoogleSignInNotConfigured =>
      'No hay ninguna cuenta de Google vinculada';

  @override
  String get communityGoogleAccountBusy =>
      'Hay otra operación de la cuenta de Google en curso. Inténtalo de nuevo cuando termine.';

  @override
  String get communityMyWorksTitle => 'Mis publicaciones';

  @override
  String get communityMyWorksViewAuthorPage => 'Ver mi página de obras';

  @override
  String get communityMyWorksAccountRequired =>
      'Conecta tu cuenta de Google para ver tus obras';

  @override
  String get communityMyWorksSettingsTitle => 'Ajustes de la obra';

  @override
  String get communityMyWorksPublishInNiarim => 'Mostrar en la Plaza de Obras';

  @override
  String get communityMyWorksOpenYoutubeStudio =>
      'Gestionar vídeo en YouTube Studio';

  @override
  String get communityMyWorksYoutubeStudioHelp =>
      'Cambia el título, la descripción, la visibilidad, la miniatura y más de YouTube en «Ajustes del vídeo de YouTube». Para eliminar el vídeo o cambiar otros ajustes, usa YouTube Studio. La visibilidad en YouTube es independiente de la visibilidad en la Plaza de Obras. Sin embargo, si eliminas el vídeo o lo haces privado en YouTube, la obra también deja de aparecer en la Plaza de Obras (normalmente en un día si lo cambias en YouTube Studio). Si la obra está visible en la Plaza de Obras, vuelve a aparecer allí cuando el vídeo vuelve a ser público o no listado en YouTube. Si eliminas en YouTube el vídeo de una obra visible en la Plaza de Obras, la obra también se elimina de la Plaza de Obras en unos días y no se puede recuperar. Para retirar una obra de la Plaza de Obras, desactiva «Mostrar en la Plaza de Obras».';

  @override
  String get communityWorkYoutubeSettingsTitle =>
      'Ajustes del vídeo de YouTube';

  @override
  String get communityWorkYoutubeSettingsRowHelp =>
      'Cambia el título, la descripción, la visibilidad, la miniatura y más de YouTube.';

  @override
  String get communityWorkYoutubeSettingsNoPermission =>
      'No puedes cambiar los ajustes de este vídeo. Inicia sesión con la cuenta de Google con la que publicaste y permite editar vídeos de YouTube en la pantalla de Google.';

  @override
  String get communityWorkYoutubeSettingsNotFound =>
      'No se encuentra este vídeo en YouTube. Comprueba que has iniciado sesión con la cuenta de Google con la que publicaste.';

  @override
  String get communityWorkYoutubeSettingsRejected =>
      'YouTube no aceptó estos ajustes. Revisa el título, la descripción y la fecha de publicación.';

  @override
  String communityWorkYoutubeSettingsQuota(String date, String time) {
    return 'Hoy ya no puedes cambiar más ajustes de YouTube. Podrás volver a cambiarlos a partir del $date, $time.';
  }

  @override
  String get communityWorkYoutubeSettingsLoadFailed =>
      'No se pudieron cargar los ajustes del vídeo desde YouTube.';

  @override
  String get communityWorkYoutubeSettingsSaveFailed =>
      'No se pudieron guardar los ajustes en YouTube. Inténtalo de nuevo.';

  @override
  String get communityWorkYoutubeSettingsSaved =>
      'Ajustes del vídeo de YouTube guardados';

  @override
  String get communityWorkYoutubeSettingsSavedLater =>
      'Ajustes del vídeo de YouTube guardados. La Plaza de Obras los reflejará en un día.';

  @override
  String get communityWorkYoutubeSettingsThumbnailFailed =>
      'Se guardaron los ajustes del vídeo, pero no se pudo cambiar la miniatura.';

  @override
  String get communityWorkYoutubeSettingsScheduleOnlyPrivate =>
      'Solo se puede programar la publicación de un vídeo privado que nunca se haya publicado en YouTube.';

  @override
  String get communityWorkYoutubeSettingsThumbnailNote =>
      'Al guardar, la imagen elegida será la miniatura de YouTube.';

  @override
  String get communityMyWorksYoutubeOpenFailed =>
      'No se pudo abrir YouTube Studio';

  @override
  String communityMyWorksOperationFailed(String reason) {
    return 'Error de operación: $reason';
  }

  @override
  String get communityMyWorksBulkPublish => 'Publicar selección';

  @override
  String get communityMyWorksBulkHide => 'Ocultar selección';

  @override
  String communityMyWorksBulkResult(int success, int failed) {
    return 'Cambiadas: $success / Fallidas: $failed';
  }

  @override
  String get communityMyWorksAccountNotConnected =>
      'No hay ninguna cuenta de Google conectada';

  @override
  String get communityMyWorksAddAccount => 'Vincular cuenta Google';

  @override
  String get communityMyWorksSwitchAccount =>
      'Cambiar o añadir una cuenta de Google';

  @override
  String get communityMyWorksLoading => 'Cargando tus publicaciones…';

  @override
  String communityMyWorksLoadFailed(String reason) {
    return 'No se pudieron cargar tus publicaciones. $reason';
  }

  @override
  String communityAccountSwitchFailed(String reason) {
    return 'No se pudo cambiar de cuenta de Google. $reason';
  }

  @override
  String communitySignInFailed(String reason) {
    return 'No se pudo iniciar sesión con tu cuenta de Google. $reason';
  }

  @override
  String get communityMyWorksDeletedCannotPublish =>
      'Un vídeo eliminado de YouTube no se puede volver a mostrar en la Plaza de Obras';

  @override
  String get communityMyWorksStatusDeletedOnYoutube =>
      'Eliminado de YouTube • No se puede volver a mostrar';

  @override
  String get communityMyWorksStatusGoneOnYoutube =>
      'No se encuentra en YouTube • Saldrá de la Plaza de Obras en unos días';

  @override
  String get communityMyWorksGoneOnYoutubeNotice =>
      'Este vídeo no se encuentra en YouTube. La obra saldrá de la Plaza de Obras en unos días.';

  @override
  String get communityMyWorksStatusYoutubePrivate =>
      'Visible en la Plaza de Obras • Oculto temporalmente porque el vídeo de YouTube es privado';

  @override
  String get communityMyWorksStatusHiddenYoutubePrivate =>
      'Oculto en la Plaza de Obras • También privado en YouTube';

  @override
  String get communityVisibilityPublishedBadge => 'Visible';

  @override
  String communityYoutubeVideoIdLabel(String videoId) {
    return 'ID del vídeo de YouTube: $videoId';
  }

  @override
  String get communityPostTitleLabel => 'Título';

  @override
  String get communityPostPickVideo => 'Elegir un vídeo';

  @override
  String get communityPostVideoHint =>
      'Elige un vídeo que hayas exportado a Obras. Si un proyecto aún no es un vídeo, incluidos los proyectos compartidos, puedes exportarlo desde aquí.';

  @override
  String get communityPostChooseVideoTitle =>
      'Elige el vídeo que vas a publicar';

  @override
  String get communityPostExportedVideosHeading => 'Vídeos de Obras';

  @override
  String get communityPostNoExportedVideos =>
      'No hay vídeos en Obras. Usa «Exportar un proyecto como vídeo» y el vídeo aparecerá aquí.';

  @override
  String get communityPostExportProject => 'Exportar un proyecto como vídeo';

  @override
  String get communityPostExportProjectDesc =>
      'El vídeo exportado también queda en Obras';

  @override
  String get communityPostChooseProjectTitle =>
      'Elige el proyecto que vas a exportar';

  @override
  String get communityPostNoProjects => 'No hay proyectos';

  @override
  String get exportUseForPost => 'Publicar este vídeo';

  @override
  String get exportForPostNote =>
      'Puedes publicar el vídeo exportado enseguida. GIF no se puede subir a YouTube, así que aquí no está disponible.';

  @override
  String get communityPostOrientationDetected =>
      'Elegido automáticamente según la relación de aspecto del vídeo';

  @override
  String get communityOrientationTitle => 'Orientación de la pantalla';

  @override
  String get communityOrientationHelp =>
      'Elige si la obra aparece en Horizontal o en Vertical en la Plaza de Obras';

  @override
  String get communityPostOrientationDiffers =>
      'Distinta de la relación de aspecto del vídeo';

  @override
  String get communityErrorOrientationNotSaved =>
      'No se pudo cambiar la orientación. Inténtalo de nuevo más tarde.';

  @override
  String get communityPostShowInPlaza => 'Mostrar en la Plaza de Obras';

  @override
  String get communityPostShowInPlazaHelp =>
      'Su visibilidad en la Plaza de Obras se gestiona por separado de su visibilidad en YouTube.';

  @override
  String get communityPostUploadedHeading => 'Subido a YouTube';

  @override
  String communityPostUploadedAccount(String email) {
    return 'Cuenta de Google: $email';
  }

  @override
  String get communityPostNoReupload =>
      'Al reintentar, el vídeo no se volverá a subir.';

  @override
  String get communityPostDiscardPending =>
      'Cancelar el registro en la Plaza de Obras';

  @override
  String get communityPostDiscardPendingConfirm =>
      'Se borrarán el registro pendiente y los datos del formulario. No podrás reanudar aquí el registro de este vídeo. El vídeo subido seguirá en YouTube.';

  @override
  String get communityPostPendingDiscarded =>
      'Se ha descartado el registro pendiente en la Plaza de Obras. El vídeo de YouTube no se ha eliminado.';

  @override
  String get communityPostYoutubeSyntheticQuestion =>
      '¿Incluye el vídeo contenido alterado o sintético de aspecto realista para YouTube?';

  @override
  String get communityPostYoutubeSyntheticHelp =>
      'Por ejemplo, mostrar a una persona real haciendo algo que nunca hizo o recrear de forma realista algo que nunca ocurrió.';

  @override
  String get communityPostYoutubeKidsQuestion =>
      'Audiencia en YouTube: ¿se ha creado este vídeo para niños?';

  @override
  String get communityPostYoutubeKidsHelp =>
      'Selecciona Sí si los niños forman parte del público al que va dirigido.';

  @override
  String get communityPostYoutubeDeclarationsRequired =>
      'Responde a las dos preguntas de YouTube sobre el contenido alterado o sintético y la audiencia.';

  @override
  String get communityPostYoutubeDeclarationsStudio =>
      'Puedes revisar o cambiar la declaración y la audiencia del vídeo subido en YouTube Studio.';

  @override
  String get communityPostSubmitUpload => 'Subir a YouTube y publicar';

  @override
  String get communityPostSubmitRetry =>
      'Reintentar el registro en la Plaza de Obras';

  @override
  String communityPostErrorLabel(String message) {
    return 'Error: $message';
  }

  @override
  String communityPostDoneSnackbar(String videoId) {
    return 'Publicado (ID del vídeo de YouTube: $videoId)';
  }

  @override
  String communityPostRecoveredSnackbar(String videoId) {
    return 'Se ha recuperado tu obra publicada (ID del vídeo de YouTube: $videoId)';
  }

  @override
  String get communityPostStatusPendingRestored =>
      'Ya hay en YouTube un vídeo de tu intento anterior. Puedes reintentar solo el registro en la Plaza de Obras.';

  @override
  String get communityPostStatusPendingUnavailable =>
      'El vídeo de YouTube pendiente se eliminó o no se encuentra, por lo que no se puede recuperar. Elige un vídeo nuevo.';

  @override
  String get communityPostStatusRecovered =>
      'Se ha recuperado tu obra publicada';

  @override
  String get communityPostStatusCompleted => 'Publicación completada';

  @override
  String get communityPostStatusCheckingAccount =>
      'Comprobando tu cuenta de Google…';

  @override
  String get communityPostStatusCheckingRegistration =>
      'Comprobando el registro en la Plaza de Obras…';

  @override
  String get communityPostStatusSyncingAiFlag =>
      'Sincronizando «Contiene imágenes o vídeo de IA generativa» de la obra publicada…';

  @override
  String get communityPostStatusSyncingVisibility =>
      'Sincronizando la visibilidad de la obra publicada…';

  @override
  String get communityPostStatusUploading => 'Subiendo a YouTube…';

  @override
  String get communityPostCancelUpload => 'Cancelar la subida';

  @override
  String get communityPostKeepUploading => 'Continuar la subida';

  @override
  String get communityPostCancelUploadConfirm =>
      '¿Cancelar la subida? Tus datos se conservarán en esta pantalla.';

  @override
  String get communityPostStatusUploadCancelled =>
      'Se canceló la subida. Si estaba a punto de terminar, busca el vídeo en YouTube Studio antes de reintentar.';

  @override
  String get communityPostStatusRegistering =>
      'Subida a YouTube completada. Registrando en la Plaza de Obras…';

  @override
  String get communityPostStatusUploadFailed => 'No se pudo subir el vídeo';

  @override
  String get communityPostStatusRegistrationRetryable =>
      'El vídeo está guardado en YouTube. Puedes reintentar solo el registro en la Plaza de Obras.';

  @override
  String get communityPostStatusRegistrationClosed =>
      'Este vídeo no se puede registrar en la Plaza de Obras. Sigue en YouTube tal como se subió. Cancela el registro para elegir un vídeo nuevo.';

  @override
  String get communityPostErrorNoVideo => 'Elige un vídeo para publicar';

  @override
  String get communityPostErrorNoTitle => 'Introduce un título';

  @override
  String get communityPostErrorServerNotConfigured =>
      'No se puede publicar porque el servidor de la Plaza de Obras no está configurado';

  @override
  String get communityPostErrorPendingVideoUnavailable =>
      'No se encuentra el vídeo de YouTube. No se puede reintentar el registro de este vídeo en la Plaza de Obras.';

  @override
  String communityPostErrorUploadedByAccount(String email) {
    return 'Este vídeo se subió con $email. Cambia a esa cuenta de Google y vuelve a intentar el registro en la Plaza de Obras.';
  }

  @override
  String get communityPostErrorUploadedByAnotherAccount =>
      'Este vídeo se subió con otra cuenta de Google. Cambia a esa cuenta y vuelve a intentar el registro en la Plaza de Obras.';

  @override
  String communityPostErrorAccountChanged(String email) {
    return 'Tu cuenta de Google cambió durante el proceso. Vuelve a $email e inténtalo de nuevo.';
  }

  @override
  String get communityPostErrorYoutubePermission =>
      'No se pudo obtener permiso para publicar en YouTube';

  @override
  String get communityPostErrorNoVideoId =>
      'YouTube no devolvió un ID de vídeo';

  @override
  String get communityShortsEndBehaviorTooltip => 'Acción al terminar el vídeo';

  @override
  String get communityShortsEndBehaviorLoop => 'Repetir el mismo vídeo';

  @override
  String get communityShortsEndBehaviorAutoAdvance =>
      'Ir automáticamente al siguiente vídeo';

  @override
  String get communityErrorNetwork =>
      'No se pudo conectar. Comprueba la conexión e inténtalo de nuevo.';

  @override
  String get communityErrorSignInRequired =>
      'Debes iniciar sesión con tu cuenta de Google. Vuelve a iniciar sesión e inténtalo de nuevo.';

  @override
  String get communityErrorForbidden => 'No tienes permiso para hacer esto.';

  @override
  String get communityErrorNotFound =>
      'No se encontró. Es posible que se haya eliminado.';

  @override
  String get communityErrorRateLimited =>
      'Demasiadas solicitudes. Espera un momento e inténtalo de nuevo.';

  @override
  String get apiErrorTooManyActions =>
      'Demasiadas acciones en poco tiempo. Espera un momento e inténtalo de nuevo.';

  @override
  String get communityErrorServer =>
      'Se produjo un problema en el servidor. Espera un rato e inténtalo de nuevo.';

  @override
  String get communityErrorGeneric =>
      'Se produjo un problema. Inténtalo de nuevo.';

  @override
  String get fileFailureReasonAccess =>
      'No se pudo leer ni escribir el archivo';

  @override
  String get fileFailureReasonFormat =>
      'El archivo tiene otro formato o está dañado';

  @override
  String get fileFailureReasonOther => 'Se produjo un problema inesperado';

  @override
  String get fileFailureReasonEncoding =>
      'Este dispositivo no tiene lo necesario para codificar vídeo';

  @override
  String communityErrorTagLimitExceeded(int max) {
    return 'Una obra puede tener como máximo $max etiquetas.';
  }

  @override
  String get communityErrorTagTooLong =>
      'La etiqueta es demasiado larga. Acórtala e inténtalo de nuevo.';

  @override
  String get communityErrorTagUpdateConflict =>
      'Otra persona cambió las etiquetas al mismo tiempo. Inténtalo de nuevo.';

  @override
  String get communityErrorWorkChanged =>
      'La obra se actualizó con otro cambio. Inténtalo de nuevo.';

  @override
  String get communityErrorVideoNotFound =>
      'No se encontró el vídeo de YouTube.';

  @override
  String get communityErrorVideoNotRecent =>
      'En la Plaza de Obras solo se puede registrar un vídeo recién subido.';

  @override
  String get communityErrorVideoAgeRestricted =>
      'Este video tiene restricción de edad en YouTube, por lo que no se puede publicar en la plaza de obras.';

  @override
  String get communityErrorVideoAlreadyRegistered =>
      'Otro usuario ya registró este vídeo en la Plaza de Obras.';

  @override
  String get communityErrorWorkDeleted =>
      'Este vídeo se eliminó de la Plaza de Obras y no se puede volver a registrar.';

  @override
  String get communityErrorVideoRegistrationConflict =>
      'Otra solicitud estaba registrando este vídeo al mismo tiempo. Recarga tus publicaciones e inténtalo de nuevo.';

  @override
  String communityErrorPostQuotaUntil(String date, String time) {
    return 'Has alcanzado el límite diario de publicaciones. Podrás volver a publicar a partir del $date, $time.';
  }

  @override
  String get communityErrorPostingSuspended =>
      'Se ha suspendido tu publicación en la Plaza de Obras porque se publicó reiteradamente contenido contrario a los Términos de Servicio. Si no estás de acuerdo, escríbenos mediante el formulario de contacto o por correo electrónico (support@miranima-studio.com).';

  @override
  String get communityErrorSignInCanceled => 'Se canceló el inicio de sesión.';

  @override
  String get communityErrorGoogleSignIn =>
      'No se pudo completar el inicio de sesión con Google. Inténtalo de nuevo.';

  @override
  String get communityErrorYoutubeUpload =>
      'No se pudo subir a YouTube. Comprueba la conexión e inténtalo de nuevo.';

  @override
  String get communityErrorYoutubeThumbnail =>
      'No se pudo establecer la miniatura en YouTube. Elige otra imagen o usa la miniatura automática.';

  @override
  String get communityErrorVideoFile =>
      'No se pudo leer el archivo de vídeo. Vuelve a elegir el vídeo.';

  @override
  String get communityErrorUnsupported =>
      'Esto no es compatible con este dispositivo.';

  @override
  String get canvasLassoSnapToLines => 'Ajustar a las líneas';

  @override
  String get canvasLassoGapTolerance => 'Tolerancia de huecos';

  @override
  String get filterBackToList => 'Volver a los filtros';

  @override
  String get filterPanelCollapse => 'Reducir el panel';

  @override
  String get filterPanelExpand => 'Ampliar el panel';

  @override
  String get customAutomationShowAll => 'Mostrar todo';

  @override
  String get customAutomationFavoritesOnly => 'Solo favoritos';

  @override
  String get customAutomationBuiltinDraftToLineart => 'Dibujo lineal (digital)';

  @override
  String get customAutomationBuiltinAnalogLineart =>
      'Extracción de dibujo lineal (analógico)';

  @override
  String get customAutomationBuiltinLineartColorTrace =>
      'Trazado de color del dibujo lineal';

  @override
  String customAutomationStepFrame(int frame) {
    return 'Ir al fotograma $frame';
  }

  @override
  String get customAutomationStepAddFrame => 'Añadir un fotograma';

  @override
  String customAutomationStepBrushSize(String size) {
    return 'Tamaño del pincel ${size}px';
  }

  @override
  String customAutomationStepBrushOpacity(int opacity) {
    return 'Opacidad del pincel $opacity%';
  }

  @override
  String customAutomationStepToolStrength(int value) {
    return 'Intensidad de la herramienta $value';
  }

  @override
  String customAutomationStepTool(String tool) {
    return 'Herramienta: $tool';
  }

  @override
  String customAutomationStepColor(String color) {
    return 'Color de dibujo $color';
  }

  @override
  String customAutomationStepFilter(String name) {
    return 'Aplicar filtro: $name';
  }

  @override
  String get customAutomationStepColorsBelowClipped =>
      'Recortar al dibujo lineal los colores de debajo';

  @override
  String get customAutomationStepDuplicateLayer => 'Duplicar la capa';

  @override
  String get customAutomationStepMergeDown => 'Combinar con la capa inferior';

  @override
  String get customAutomationStepColorTraceAdjust =>
      'Ajuste de trazado de color';

  @override
  String get customAutomationStepVisibleComposite =>
      'Nueva capa superior con todas las capas visibles';

  @override
  String get brushFoldAngle => 'Ángulo del pliegue';

  @override
  String get brushFoldModeHelp =>
      'Elige cómo se pliega el trazo a lo largo de su recorrido.';

  @override
  String get brushFoldLengthHelp =>
      'Ajusta hasta dónde se extiende el pliegue. Se adapta al tamaño del pincel.';

  @override
  String get brushFoldAngleHelp =>
      'Ajusta con qué intensidad el pliegue sigue la curva del trazo. Al 50 % la sigue de forma natural.';

  @override
  String get brushFoldDepartureAngle =>
      'Ángulo de salida de la línea de pliegue';

  @override
  String get brushFoldDepartureAngleHelp =>
      'A 0°, la línea sigue la dirección del contorno. Los valores positivos la inclinan hacia dentro y los negativos, hacia fuera.';

  @override
  String get brushFoldCurveStartHelp =>
      'Ajusta dónde empieza a curvarse la línea de pliegue. Al 0 % se curva desde el inicio y al 100 % queda recta.';

  @override
  String get filterAutoLineartAddPointTooltip => 'Añadir punto de control';

  @override
  String get filterAutoLineartDeletePointTooltip => 'Eliminar punto de control';

  @override
  String get filterAutoLineartDeletePointConfirm =>
      '¿Eliminar este punto de control?';

  @override
  String get filterPrismDescription =>
      'Colorea el área opaca de la capa de referencia en seis franjas → desenfoque gaussiano → sobreexposición lineal';

  @override
  String get filterPrismBlurAmount => 'Cantidad de desenfoque';

  @override
  String get filterPrismColorDirection => 'Dirección del color';

  @override
  String get filterFisheyeRadius => 'Radio';

  @override
  String get filterNameSphereShading => 'Sombreado esférico';

  @override
  String get filterSphereModeSeparate => 'Sombra y luz por separado';

  @override
  String get filterSphereModeCombined => 'Ambas en una fusión';

  @override
  String get filterSphereCombinedHint =>
      'Aplica un degradado del color de sombra al de luz con un solo modo de fusión. Con Luz fuerte, los colores más oscuros que el gris medio oscurecen y los más claros iluminan.';

  @override
  String get filterSphereShadowColor => 'Color de sombra';

  @override
  String get filterSphereLightColor => 'Color de luz';

  @override
  String get filterSphereShadowBlend => 'Modo de fusión de la sombra';

  @override
  String get filterSphereLightBlend => 'Modo de fusión de la luz';

  @override
  String get filterSphereBlend => 'Modo de fusión';

  @override
  String get filterSphereLightX => 'Posición X de la luz';

  @override
  String get filterSphereLightY => 'Posición Y de la luz';

  @override
  String get filterSphereLightWidth => 'Tamaño X de la luz';

  @override
  String get filterSphereLightHeight => 'Tamaño Y de la luz';

  @override
  String get filterSphereLightBlur => 'Desenfoque hacia la luz';

  @override
  String get filterSphereShadowBlur => 'Desenfoque hacia la sombra';

  @override
  String get filterSphereCanvasHint =>
      'Arrastra el + del lienzo para mover la luz y los tiradores redondos para cambiar su tamaño. La sombra y la luz solo se aplican donde hay dibujo.';

  @override
  String get filterNameWatercolorBorder => 'Borde de acuarela';

  @override
  String get filterWatercolorBorderRange => 'Alcance';

  @override
  String get filterWatercolorBorderBlur => 'Ancho del desenfoque';

  @override
  String get filterWatercolorBorderDarken => 'Intensidad del borde';

  @override
  String get filterWatercolorBorderColorEdges =>
      'También en los límites de color';

  @override
  String get filterWatercolorBorderHint =>
      'El color se acumula solo en los bordes de las zonas pintadas y los intensifica, como una acuarela seca (se dibuja directamente en la capa de trabajo; dentro de los bordes, lo pintado queda tal cual). Alcance: hasta dónde se intensifica desde el borde hacia dentro. Intensidad del borde: cuánto color se acumula en el borde. Ancho del desenfoque: qué tan suave es la transición.';

  @override
  String get filterNameMonitor => 'Pantalla de monitor';

  @override
  String get filterMonitorSize => 'Tamaño de píxel';

  @override
  String get filterMonitorDistance => 'Distancia de visión';

  @override
  String get filterMonitorGlow => 'Resplandor';

  @override
  String get filterMonitorVignette => 'Viñeta';

  @override
  String get filterMonitorFlicker => 'Parpadeo';

  @override
  String get filterMonitorHint =>
      'Da al dibujo el aspecto de una imagen vista a través de una pantalla. Tamaño de píxel: pequeño, los píxeles finos de un monitor de PC o un televisor; grande, los puntos redondos de una gran pantalla LED de un concierto. Distancia de visión: de cerca, los puntos y los huecos entre ellos se ven nítidos y los colores se separan en rojo, verde y azul; de lejos, los puntos se funden y la luz de las zonas claras se extiende. Resplandor: cuánto se extiende la luz desde las zonas claras. Viñeta: cuánto se oscurecen las esquinas.';

  @override
  String get filterMonitorFlickerHint =>
      'Una franja brillante baja lentamente por la pantalla y el brillo vacila un poco. El mismo fotograma siempre se ve igual.';

  @override
  String get filterNameValue => 'Alineación de valor';

  @override
  String get filterValueTargetLuminance => 'Luminancia de referencia';

  @override
  String get filterValueAmount => 'Intensidad';

  @override
  String get filterValueDescription =>
      'Iguala la luminancia de toda la imagen a la luminancia de referencia definida, conservando el tono y el color en la medida posible. Al bajar la cantidad se conserva más la luminancia original, y la Saturación ajusta la fuerza de los colores.';

  @override
  String get filterFisheyeCanvasHint =>
      'Arrastra el + del lienzo para mover el centro y el tirador redondo del círculo para cambiar el radio.';

  @override
  String get filterCenterX => 'Centro X';

  @override
  String get filterCenterY => 'Centro Y';

  @override
  String get filterAxisX => 'Eje X';

  @override
  String get filterAxisY => 'Eje Y';

  @override
  String get filterAxisZ => 'Eje Z';

  @override
  String get filterBgBlendAutoLight =>
      'Detectar la dirección de la luz automáticamente';

  @override
  String get filterBgBlendStrength => 'Intensidad de integración';

  @override
  String get filterBgBlendLightStrength => 'Intensidad de la luz principal';

  @override
  String get filterBgBlendShadowStrength => 'Intensidad de la sombra';

  @override
  String get filterBgBlendAmbient => 'Luz ambiental';

  @override
  String get filterBgBlendBounce => 'Luz reflejada desde abajo';

  @override
  String get filterBgBlendColorSpill => 'Transferencia de color local';

  @override
  String get filterBgBlendSoftness => 'Suavidad de la luz';

  @override
  String get filterBgBlendSecondary => 'Luz secundaria';

  @override
  String get filterBgBlendMaterialProtection => 'Proteger el material';

  @override
  String get filterBgBlendToneMatch => 'Ajustar a los tonos del fondo';

  @override
  String get filterBgBlendSamplingBand => 'Franja de muestreo del entorno';

  @override
  String get canvasAutofillCheckView =>
      'Vista de comprobación del relleno automático';

  @override
  String get canvasAutofillCheckNormal => 'Normal';

  @override
  String get canvasAutofillCheckParts => 'Comprobar las partes';

  @override
  String get canvasAutofillCheckSilhouette => 'Comprobar la silueta';

  @override
  String get canvasBackgroundColorChoices =>
      'Blanco / Transparente / Otro color';

  @override
  String get canvasBackgroundColorHiddenWhileTransparent =>
      'Mientras el lienzo muestra la transparencia, el color de fondo no aparece en él (las exportaciones lo usan)';

  @override
  String get canvasBackgroundTransparent => 'Transparente';

  @override
  String get backgroundColorOther => 'Otro color';

  @override
  String get canvasTimelineModeTooltip => 'Modo línea de tiempo';

  @override
  String get startupFailedTitle => 'No se pudo iniciar NIARIM';

  @override
  String get startupFailedBody =>
      'Tus obras y ajustes guardados siguen intactos. Vuelve a intentarlo. Si sigue ocurriendo, copia los detalles y envíanoslos.';

  @override
  String get startupFailedRetry => 'Volver a intentarlo';

  @override
  String get startupFailedRetrying => 'Iniciando…';

  @override
  String get startupFailedCopyDetails => 'Copiar detalles';

  @override
  String get startupFailedDetailsCopied => 'Detalles copiados';

  @override
  String get startupFailedDetails => 'Detalles';

  @override
  String get errorViewTitle => 'Se produjo un error al mostrar esta parte';

  @override
  String get errorViewBody =>
      'Tu trabajo en curso se conserva. Vuelve a la pantalla anterior e inténtalo de nuevo. Si nos envías el texto de abajo, nos ayudarás a encontrar la causa.';

  @override
  String get homeWorksLoadFailed =>
      'No se pudieron cargar tus obras exportadas';

  @override
  String get newProjectCreating => 'Creando…';

  @override
  String get newProjectCreateFailed =>
      'No se pudo guardar el proyecto. Comprueba el espacio de almacenamiento y la ubicación de guardado e inténtalo de nuevo.';

  @override
  String get communityCreatorLabel => 'Creador';

  @override
  String get communityThresholdAny => 'Sin condición';

  @override
  String communityMinimumViewsOption(String count) {
    return 'Al menos $count vistas';
  }

  @override
  String communityMinimumBookmarksOption(String count) {
    return 'Al menos $count marcadores';
  }

  @override
  String get communityTileSize => 'Tamaño de las obras';

  @override
  String get communityMutedWordsEmpty => 'No hay palabras ocultas';

  @override
  String get communityMutedTagsEmpty => 'No hay etiquetas ocultas';

  @override
  String get communityMuteShort => 'Ocultar';

  @override
  String get communityMuteConfirmTitle => '¿Ocultar este creador?';

  @override
  String get communityMuteConfirmBody => 'Sus obras dejarán de mostrarse.';

  @override
  String get communityMuteConfirmAction => 'Ocultar';

  @override
  String get communityUnmuteConfirmTitle => '¿Volver a mostrar este creador?';

  @override
  String get communityUnmuteConfirmAction => 'Mostrar';

  @override
  String get communityMuteNo => 'No';

  @override
  String get communityMuteDone => 'Creador oculto';

  @override
  String get communityUnmuteDone => 'Creador visible de nuevo';

  @override
  String communityFollowerMilestone(String count) {
    return 'Has alcanzado $count seguidores';
  }

  @override
  String communityBookmarkMilestone(String title, String count) {
    return '«$title» alcanzó $count marcadores';
  }

  @override
  String communityNoticeRankingPlaced(
    String title,
    String period,
    String side,
    int place,
  ) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'daily': 'diaria',
      'weekly': 'semanal',
      'monthly': 'mensual',
      'other': 'anual',
    });
    String _temp1 = intl.Intl.selectLogic(side, {
      'portrait': 'vertical',
      'other': 'horizontal',
    });
    return '«$title» quedó en el puesto $place de la clasificación $_temp0 ($_temp1)';
  }

  @override
  String communityNoticeRankingPlacedNoTitle(
    String period,
    String side,
    int place,
  ) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'daily': 'diaria',
      'weekly': 'semanal',
      'monthly': 'mensual',
      'other': 'anual',
    });
    String _temp1 = intl.Intl.selectLogic(side, {
      'portrait': 'vertical',
      'other': 'horizontal',
    });
    return 'Tu obra quedó en el puesto $place de la clasificación $_temp0 ($_temp1)';
  }

  @override
  String get communityNoticeRankingPlacedGeneric =>
      'Tu obra entró en la clasificación';

  @override
  String get communityPushRankingLabel => 'Puestos en la clasificación';

  @override
  String get communitySearchHistory => 'Historial de búsqueda';

  @override
  String get communitySearchHistoryEmpty => 'No hay historial';

  @override
  String get communityDeleteSavedSearchConfirm =>
      '¿Eliminar esta búsqueda guardada?';

  @override
  String get communitySortLabel => 'Ordenar';

  @override
  String get homeTrashOperationFailed =>
      'No se pudo completar la operación. Revisa el almacenamiento e inténtalo de nuevo.';

  @override
  String get homeTrashWorking => 'Procesando…';

  @override
  String get commonShowExplanation => 'Mostrar explicación';

  @override
  String get homeViewModeTooltip => 'Diseño y tamaño';

  @override
  String homeMovedToTrashSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos movidos a la papelera',
      one: '$count elemento movido a la papelera',
    );
    return '$_temp0';
  }

  @override
  String get homeUndoAction => 'Deshacer';

  @override
  String homeTrashMoveUndone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos restaurados de la papelera',
      one: '$count elemento restaurado de la papelera',
    );
    return '$_temp0';
  }

  @override
  String homeCutSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count elementos cortados. Abre el destino y toca Pegar en la barra inferior de la pantalla.',
      one:
          '$count elemento cortado. Abre el destino y toca Pegar en la barra inferior de la pantalla.',
    );
    return '$_temp0';
  }

  @override
  String homeCopiedSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count elementos copiados. Abre el lugar de destino y toca Pegar en la barra inferior de la pantalla.',
      one:
          '$count elemento copiado. Abre el lugar de destino y toca Pegar en la barra inferior de la pantalla.',
    );
    return '$_temp0';
  }

  @override
  String homePastedSnackbar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se pegaron $count elementos.',
      one: 'Se pegó $count elemento.',
    );
    return '$_temp0';
  }

  @override
  String homePasteUndoneToTrash(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se deshizo el pegado. $count copias se movieron a la papelera.',
      one: 'Se deshizo el pegado. $count copia se movió a la papelera.',
    );
    return '$_temp0';
  }

  @override
  String homePasteUndoneMovedBack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se deshizo el pegado. $count elementos volvieron a su lugar.',
      one: 'Se deshizo el pegado. $count elemento volvió a su lugar.',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedIntoSelf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count carpetas no pueden moverse dentro de sí mismas ni de sus subcarpetas; siguen cortadas para pegarlas en otro lugar.',
      one:
          '$count carpeta no puede moverse dentro de sí misma ni de sus subcarpetas; sigue cortada para pegarla en otro lugar.',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'No se pudieron pegar $count elementos porque los originales ya no están (en la papelera o eliminados).',
      one:
          'No se pudo pegar $count elemento porque el original ya no está (en la papelera o eliminado).',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedFavorite(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count elementos son obras o carpetas favoritas (o carpetas que las contienen), así que no se movieron a la papelera. Quítalos de favoritos y vuelve a pegar.',
      one:
          '$count elemento es una obra o carpeta favorita (o una carpeta que la contiene), así que no se movió a la papelera. Quítalo de favoritos y vuelve a pegar.',
    );
    return '$_temp0';
  }

  @override
  String get homePasteToTrashKeepsFavorites =>
      'Estos elementos son obras o carpetas favoritas (o carpetas que las contienen), así que no se moverán a la papelera:';

  @override
  String get homeTrashFolderHoldsFavorite =>
      'Una carpeta que contiene una obra o carpeta favorita no se puede mover a la papelera. Quita primero de favoritos los elementos que contiene.';

  @override
  String homePasteSkippedFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'No se pudieron pegar $count elementos. Revisa el almacenamiento e inténtalo de nuevo.',
      one:
          'No se pudo pegar $count elemento. Revisa el almacenamiento e inténtalo de nuevo.',
    );
    return '$_temp0';
  }

  @override
  String homePasteSkippedPartial(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count elementos solo se pegaron en parte. Comprueba la lista e inténtalo de nuevo.',
      one:
          '$count elemento solo se pegó en parte. Comprueba la lista e inténtalo de nuevo.',
    );
    return '$_temp0';
  }

  @override
  String get homeCutPendingHint => 'Cortado, pendiente de pegar';

  @override
  String projectDuplicateName(String name) {
    return '$name (copia)';
  }

  @override
  String projectDuplicateNameNumbered(String name, int number) {
    return '$name (copia $number)';
  }

  @override
  String projectDuplicatedSnackbar(String name) {
    return 'Copia creada: $name';
  }

  @override
  String get homeSelectionOneAtATime =>
      'En esta pestaña, los elementos se cortan o se copian de uno en uno. Selecciona solo uno.';

  @override
  String homeTrashCutUnavailable(String restore) {
    return 'Los elementos de la papelera no se pueden cortar. Para devolver un elemento a su lugar, pulsa «$restore».';
  }

  @override
  String get homeTrashCopyOneAtATime =>
      'En la papelera, los elementos se copian de uno en uno. Selecciona solo uno.';

  @override
  String get homeShareFileNameTaken =>
      'Ya existe un archivo compartido con este nombre. Elige otro nombre.';

  @override
  String get homeShareFileRenameFailed =>
      'No se pudo cambiar el nombre. Inténtalo de nuevo.';

  @override
  String get homeWorkFileNameTaken =>
      'Ya existe un archivo de obra con ese nombre. Elige otro nombre.';

  @override
  String get homeDrawerTutorial => 'Cómo se usa';

  @override
  String get themeColorAccentText => 'Color del texto y los iconos de acento';

  @override
  String get projectDetailNotFoundBackToList => 'Ir a los proyectos';

  @override
  String projectListNoMatchTitle(String query) {
    return 'Nada coincide con «$query»';
  }

  @override
  String get projectListNoMatchNameHint =>
      'Se buscan los nombres en todas las carpetas. No se distinguen mayúsculas de minúsculas ni caracteres de ancho completo de los de medio ancho.';

  @override
  String get projectListNoMatchTagHint =>
      'Se buscan las etiquetas de las obras en todas las carpetas.';

  @override
  String get projectListClearSearch => 'Borrar búsqueda';

  @override
  String get projectListNoFavoritesTitle => 'No hay favoritos aquí';

  @override
  String get projectListNoFavoritesHint =>
      'Elige «Añadir a favoritos» en el menú de una obra o carpeta para verla aquí.';

  @override
  String get projectListShowAll => 'Mostrar todo';

  @override
  String get projectListEmptyFolderTitle => 'Esta carpeta está vacía';

  @override
  String projectListNoFavoriteMatchTitle(String query) {
    return 'Ningún favorito coincide con «$query»';
  }

  @override
  String get projectListNoFavoritesInFolderTitle =>
      'No hay favoritos en esta carpeta';

  @override
  String get projectListNoFavoritesOutsideFoldersTitle =>
      'No hay favoritos fuera de las carpetas';

  @override
  String projectListUpdatedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return 'Actualizado el $dateString';
  }

  @override
  String projectListFolderCreatedOn(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return 'Creada el $dateString';
  }

  @override
  String projectListInFolder(String path) {
    return 'En $path';
  }

  @override
  String get homeProjectsLoadFailed => 'No se pudieron cargar tus proyectos';

  @override
  String get homeOutgoingSharesLoadFailed =>
      'No se pudieron cargar los archivos compartidos que creaste';

  @override
  String get settingsErrorLogTitle => 'Registro de errores';

  @override
  String get settingsErrorLogSubtitle =>
      'Consulta y copia los errores de la app para incluirlos al informar de un problema';

  @override
  String get errorLogHint =>
      'Muestra hasta 20 errores desde que se abrió la app, del más reciente al más antiguo. Las direcciones de correo y los datos de inicio de sesión se ocultan.';

  @override
  String savedListUnreadableNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'No se pudieron leer $count elementos guardados. Sus datos originales se conservan y la app intentará leerlos de nuevo la próxima vez que se inicie.',
      one:
          'No se pudo leer 1 elemento guardado. Sus datos originales se conservan y la app intentará leerlo de nuevo la próxima vez que se inicie.',
    );
    return '$_temp0';
  }

  @override
  String get errorLogEmpty => 'No se ha registrado ningún error';

  @override
  String get errorLogCopyAll => 'Copiar todo';

  @override
  String get errorLogCopied => 'Registro de errores copiado';

  @override
  String get errorLogClear => 'Borrar registro';

  @override
  String get errorLogCleared => 'Se borró el registro de errores';

  @override
  String get tutorialSkip => 'Omitir';

  @override
  String get tutorialNext => 'Siguiente';

  @override
  String tutorialPageIndicator(int current, int total) {
    return 'Página $current de $total';
  }

  @override
  String get tutorialPage1Title => 'Te damos la bienvenida a NIARIM';

  @override
  String get tutorialPage1Step1 => 'Dibuja una imagen en un «fotograma».';

  @override
  String get tutorialPage1Step2 =>
      'Añade más fotogramas moviendo un poco el dibujo cada vez.';

  @override
  String get tutorialPage1Step3 =>
      'Al reproducirlos seguidos se convierten en una animación que puedes exportar como vídeo.';

  @override
  String get tutorialPage2Title => 'Crea un proyecto';

  @override
  String get tutorialPage2Step1 =>
      'En Inicio, toca el botón +.';

  @override
  String get tutorialPage2Step2 =>
      'Elige «Nuevo proyecto», indica el nombre y el tamaño y toca «Crear».';

  @override
  String get tutorialPage2Step3 =>
      'Tus proyectos aparecen en «Proyectos». Toca uno y luego «Empezar a editar» para seguir dibujando.';

  @override
  String get tutorialPage3Title => 'Dibuja en el lienzo';

  @override
  String get tutorialPage3Step1 =>
      'Elige una herramienta como el lápiz, la goma o el relleno en la barra de herramientas.';

  @override
  String get tutorialPage3Step2 =>
      'Toca el círculo de color para cambiar el color de dibujo.';

  @override
  String get tutorialPage3Step3 =>
      'Usa los botones de deshacer y rehacer para retroceder y avanzar.';

  @override
  String get tutorialPage4Title => 'Añade fotogramas para animar';

  @override
  String get tutorialPage4Step1 =>
      'La lista de fotogramas muestra en cuál estás dibujando.';

  @override
  String get tutorialPage4Step2 =>
      'Toca + para añadir el siguiente fotograma y dibújalo un poco desplazado.';

  @override
  String get tutorialPage4Step3 =>
      'Activa «Papel cebolla» para ver el fotograma anterior tenuemente debajo.';

  @override
  String get tutorialPage5Title => 'Reproduce y exporta';

  @override
  String get tutorialPage5Step1 =>
      'Abre la línea de tiempo con el botón de línea de tiempo.';

  @override
  String get tutorialPage5Step2 =>
      'Toca Reproducir para comprobar el movimiento.';

  @override
  String get tutorialPage5Step3 =>
      'Con «Exportar» puedes guardarla o compartirla como vídeo o GIF.';

  @override
  String get tutorialPage6Title => 'Si necesitas ayuda';

  @override
  String get tutorialPage6Step1 =>
      'Busca descripciones de funciones en «Ayuda», dentro de «Cómo usar», en el menú de Inicio.';

  @override
  String get tutorialPage6Step2 =>
      'La primera vez que uses una función aparecerá una breve explicación.';

  @override
  String get tutorialPage6Step3 =>
      'Vuelve a ver esta guía cuando quieras desde el menú de Inicio: «Cómo usar» y luego «Ver la guía».';

  @override
  String get helpTutorialSubtitle => 'Abrir la guía ilustrada de inicio';

  @override
  String get settingsTipsResetTitle => 'Volver a mostrar las explicaciones';

  @override
  String get settingsTipsResetSubtitle =>
      'Muestra de nuevo la breve explicación de cada función la próxima vez que la uses';

  @override
  String get settingsTipsResetDone =>
      'Las explicaciones volverán a aparecer la próxima vez que uses cada función';

  @override
  String get helpTutorialButton => 'Ver la guía';

  @override
  String get projectListTrashFolderConfirmTitle =>
      '¿Mover la carpeta a la papelera?';

  @override
  String homeFolderMovedToTrashSnackbar(String name) {
    return '«$name» movida a la papelera';
  }

  @override
  String homeRestoredFromTrashSnackbar(String name) {
    return 'Se restauró «$name» desde la papelera';
  }

  @override
  String homeRestoredFromTrashCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se restauraron $count elementos desde la papelera',
      one: 'Se restauró $count elemento desde la papelera',
    );
    return '$_temp0';
  }

  @override
  String homeMoveToTrashFolderContents(String contents) {
    return 'También se moverá el contenido de las carpetas: $contents.';
  }

  @override
  String get homeMoveToTrashUnreadNote =>
      'Si dentro hay proyectos que no se pudieron cargar, pasarán a la carpeta de la papelera cuando se carguen.';

  @override
  String homeTrashFolderPermanentDeleteBody(String name) {
    return '«$name» se eliminará de forma permanente. Esta acción no se puede deshacer.';
  }

  @override
  String homeFolderContents(int projects, int folders) {
    String _temp0 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: ' y $folders carpetas',
      one: ' y 1 carpeta',
      zero: '',
    );
    String _temp1 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: ' y $folders carpetas',
      one: ' y 1 carpeta',
      zero: '',
    );
    String _temp2 = intl.Intl.pluralLogic(
      folders,
      locale: localeName,
      other: '$folders carpetas',
      one: '1 carpeta',
      zero: 'Vacía',
    );
    String _temp3 = intl.Intl.pluralLogic(
      projects,
      locale: localeName,
      other: '$projects proyectos$_temp0',
      one: '1 proyecto$_temp1',
      zero: '$_temp2',
    );
    return '$_temp3';
  }

  @override
  String homeTrashFolderPermanentDeleteContents(String contents) {
    return 'También se eliminará el contenido de la carpeta: $contents.';
  }

  @override
  String newProjectNumberRangeError(int min, int max) {
    return 'Introduce un número entre $min y $max';
  }

  @override
  String get pcViewFit => 'Ajustar a la ventana';

  @override
  String pcStatusFrame(int current, int total) {
    return 'Fotograma $current/$total';
  }

  @override
  String pcStatusFps(int fps) {
    return '$fps fps';
  }

  @override
  String get communityChannelRefreshButton =>
      'Actualizar nombre e icono de YouTube (una vez al día)';

  @override
  String get communityChannelRefreshSuccess =>
      'Nombre e icono de YouTube actualizados';

  @override
  String get communityChannelRefreshNoToken =>
      'Se requiere autorización de YouTube';

  @override
  String get communityChannelRefreshUnavailable =>
      'Inicia sesión y conéctate al servidor';

  @override
  String communityChannelRefreshFailed(String error) {
    return 'No se pudo actualizar el canal de YouTube: $error';
  }

  @override
  String get communityPlazaMuteWork => 'Ocultar esta obra';

  @override
  String get communityPlazaUnmuteWork => 'Volver a mostrar esta obra';

  @override
  String get communityPlazaMutedPlaceholder => 'Esta obra está oculta';

  @override
  String get communityPlazaUnmuteQuestion => '¿Mostrar siempre esta obra?';

  @override
  String get communityPlazaUnmuteAlways => 'Siempre';

  @override
  String get communityPlazaUnmuteTemporary => 'Temporalmente';

  @override
  String get communityPlazaMuteSettings => 'Opciones de ocultación';

  @override
  String get communityPlazaPartialHint =>
      'Nota: si se desactiva, la búsqueda es por coincidencia parcial';

  @override
  String get communityPlazaDeleteHistory =>
      '¿Eliminar esta búsqueda del historial?';

  @override
  String get communityPlazaLocalData => 'Datos guardados en el dispositivo';

  @override
  String get communityPlazaExactTitle => 'Buscar coincidencias exactas';

  @override
  String get communityPlazaUnavailablePlaceholder =>
      'Esta obra no se puede mostrar';

  @override
  String get communityPlazaUnavailableNote =>
      'Se eliminó, es privada o la oculta un bloqueo';

  @override
  String get communityWorkDetailBlockedReadOnlyNote =>
      'Obra de una cuenta que bloqueaste. Hasta que desbloquees la cuenta, solo puedes ver la obra.';

  @override
  String get communityPlazaBlockedPlaceholder =>
      'Obra de una cuenta que bloqueaste';

  @override
  String get communityPlazaBlockedRevealQuestion =>
      '¿Mostrar esta obra de una cuenta que bloqueaste?';

  @override
  String get communityPlazaBlockedRevealNote =>
      'Mostrarla temporalmente no desbloquea la cuenta. Puedes abrir la obra, pero no marcarla, seguir la cuenta ni hacer acciones similares.';

  @override
  String get communityPlazaBlockedRevealTemporary => 'Mostrar temporalmente';

  @override
  String get communityPlazaSearchTab => 'Buscar';

  @override
  String get communityPlazaMutePrivacyNotice =>
      'La otra persona no recibirá una notificación si la ocultas.';

  @override
  String get communityPostVisibilityHeading => 'Visibilidad en YouTube';

  @override
  String get communityPostVisibilityUnlistedTitle =>
      'Publicar para NIARIM (no listado en YouTube)';

  @override
  String get communityPostVisibilityUnlistedHelp => 'Visible en NIARIM.';

  @override
  String get communityPostVisibilityPublicTitle =>
      'Publicar también en YouTube (público)';

  @override
  String get communityPostVisibilityPublicHelp =>
      'Puede aparecer en búsquedas y recomendaciones de YouTube.';

  @override
  String get communityPostVisibilityUnlistedDisclosure =>
      'Nota: no listado no significa privado. Cualquiera con el enlace puede ver y compartir el vídeo fuera de NIARIM.';

  @override
  String get communityRankingLayoutTitle => 'Vista de clasificación';

  @override
  String get communityRankingLayoutHorizontal => 'Filas compactas';

  @override
  String get communityRankingLayoutLargeThumbnail => 'Miniaturas grandes';

  @override
  String communityRankingLayoutRankedPlace(int rank) {
    return 'Puesto $rank';
  }

  @override
  String get communityRankingLayoutPeriodBookmarks => 'Marcadores del período';

  @override
  String get communityRankingLayoutPeriodReposts =>
      'Recomendaciones del período';

  @override
  String get communityWorkMetadataTitle => 'Título de la obra';

  @override
  String get communityWorkMetadataDescription => 'Descripción';

  @override
  String get communityWorkDescriptionReadMore => 'Leer más';

  @override
  String get communityWorkDescriptionShowLess => 'Mostrar menos';

  @override
  String get communityWorkMetadataDescriptionHint =>
      'Acerca de la obra (opcional)';

  @override
  String get communityWorkMetadataEdit => 'Editar título y descripción';

  @override
  String get communityWorkMetadataSaved => 'Título y descripción guardados';

  @override
  String get communityWorkMetadataInfo =>
      'Solo cambia los datos en NIARIM, no los de YouTube.';

  @override
  String get communityWorkMetadataLoadFailed =>
      'No se pudo cargar la descripción';

  @override
  String get communityWorkMetadataYoutubeDescription =>
      'Descripción de YouTube (opcional)';

  @override
  String get communityWorkMetadataYoutubeDescriptionHint =>
      'Se gestiona por separado de la descripción en NIARIM';

  @override
  String get communityWorkMetadataYoutubeDescriptionInvalid =>
      'La descripción de YouTube debe tener como máximo 5.000 bytes y no puede contener < ni >';

  @override
  String get communityWorkMetadataYoutubeTitle => 'Título de YouTube';

  @override
  String get communityWorkMetadataCopyTitleToYoutube =>
      'Copiar al título de YouTube';

  @override
  String get communityWorkMetadataCopyTitleToNiarim =>
      'Copiar al título de NIARIM';

  @override
  String get communityWorkMetadataCopyDescriptionToYoutube =>
      'Copiar a la descripción de YouTube';

  @override
  String get communityWorkMetadataCopyDescriptionToNiarim =>
      'Copiar a la descripción de NIARIM';

  @override
  String get communityWorkMetadataYoutubeTitleRequired =>
      'Introduce un título para YouTube';

  @override
  String get communityWorkMetadataCopyConfirmTitle =>
      '¿Sobrescribir el contenido de destino?';

  @override
  String get communityWorkMetadataCopyConfirmMessage =>
      'Se sobrescribirá todo el contenido actual del destino. ¿Deseas continuar?';

  @override
  String get communityWorkMetadataCopyCancel => 'Cancelar';

  @override
  String get communityWorkMetadataCopyConfirmAction => 'Copiar y sobrescribir';

  @override
  String get communityYoutubeCommentHeading => 'Ver comentarios de YouTube';

  @override
  String get communityYoutubeCommentLoadMore => 'Mostrar más';

  @override
  String get communityYoutubeCommentOpenYouTube => 'Ver más en YouTube';

  @override
  String get communityYoutubeCommentNoComments => 'Aún no hay comentarios';

  @override
  String get communityYoutubeCommentUnavailable =>
      'Comentarios de YouTube no disponibles';

  @override
  String get communityYoutubeCommentMadeForKids =>
      'Este video es para niños, por lo que los comentarios están desactivados.';

  @override
  String get communityYoutubeCommentRetry => 'Reintentar';

  @override
  String communityYoutubeCommentReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count respuestas',
      one: '1 respuesta',
    );
    return '$_temp0';
  }

  @override
  String get communityYoutubeCommentAttribution =>
      'Los comentarios vienen de YouTube. No se puede publicar ni responder.';

  @override
  String get creatorMissionTitle => 'Misiones de creación';

  @override
  String get creatorMissionGenericPublished => 'Publicar una obra';

  @override
  String get creatorMissionDetailsTitle => 'Requisitos';

  @override
  String get creatorMissionDetailsHint =>
      'Cada recompensa se reclama una vez por cuenta u obra.';

  @override
  String get creatorMissionNotAchieved => 'Sin completar';

  @override
  String get creatorMissionDetailsTooltip => 'Ver detalles';

  @override
  String get creatorMissionReviewing => 'Verificación pendiente';

  @override
  String get creatorMissionCoinReward => 'Recompensas';

  @override
  String get creatorMissionClaim => 'Reclamar';

  @override
  String get creatorMissionActivityTitle => 'Notificaciones';

  @override
  String get creatorMissionActivityObserved => 'Fecha de confirmación';

  @override
  String get creatorMissionActivityEmpty => 'Aún no hay logros';

  @override
  String get creatorMissionActivitySyncMore => 'Buscar más logros';

  @override
  String get creatorMissionActivityHistoryMore => 'Notificaciones anteriores';

  @override
  String get creatorMissionActivityError =>
      'No se pudieron cargar las notificaciones';

  @override
  String get creatorMissionActivitySignIn =>
      'Inicia sesión para ver los logros';

  @override
  String get creatorMissionDetailsDraftCount =>
      'El progreso es provisional; el servidor lo verifica antes del premio.';

  @override
  String get creatorMissionDetailsPerWorkRule =>
      'Una vez por obra. Otras obras pueden recibir su propio premio.';

  @override
  String get creatorMissionDetailsAccountRule => 'Una vez por cuenta.';

  @override
  String get creatorMissionDetailsTemplateRule =>
      'Cuando una obra alcance el objetivo, aparecerá arriba con su nombre. Esta plantilla permanece sin completar.';

  @override
  String get creatorMissionDetailsPending =>
      'Se está comprobando tu solicitud.';

  @override
  String get creatorMissionDetailsOffline =>
      'El cobro de esta recompensa está en pausa por ahora.';

  @override
  String get creatorMissionDrawerAttention => 'Misiones logradas sin reclamar';

  @override
  String get creatorMissionAchieved => 'Logrado';

  @override
  String get creatorMissionClaimReceived => 'Recompensa recibida';

  @override
  String get creatorMissionHoldStarted => 'Se está comprobando tu solicitud.';

  @override
  String get creatorMissionClaimFailed =>
      'No se pudo reclamar. Actualiza e inténtalo de nuevo.';

  @override
  String get creatorMissionWorkSection => 'Logros por obra';

  @override
  String get creatorMissionWorkWarning =>
      'Solo se muestran hitos alcanzados. Una vez por obra y misión.';

  @override
  String get creatorMissionNoAchievements => 'Sin hitos en esta página.';

  @override
  String get creatorMissionLoadMore => 'Ver otras 25 obras';

  @override
  String get creatorMissionWorkListError => 'Error al cargar logros de obras.';

  @override
  String get creatorMissionSubtitle =>
      'Gana ópalos creando obras y logrando hitos';

  @override
  String get creatorMissionPerWork => 'Una vez por obra';

  @override
  String get creatorMissionClaimed => 'Recibido';

  @override
  String get creatorMissionPending => 'En revisión';

  @override
  String get creatorMissionNotClaimed => 'Sin reclamar';

  @override
  String get creatorMissionUpcoming => 'En pausa';

  @override
  String get creatorMissionTemplateClaim =>
      'Se reclama cuando una obra cumple el objetivo';

  @override
  String get creatorMissionLogin =>
      'Inicia sesión con Google para ver las misiones.';

  @override
  String get creatorMissionOffline => 'Servidor de misiones no disponible.';

  @override
  String get creatorMissionRetry => 'Actualizar';

  @override
  String get creatorMissionLoading => 'Cargando misiones…';

  @override
  String get creatorMissionLoadError => 'No se pudieron cargar las misiones.';

  @override
  String get creatorMissionTimeWarning =>
      'El tiempo de edición es solo orientativo y no da ópalos.';

  @override
  String get creatorMissionBudget => 'Cada misión se reclama una sola vez.';

  @override
  String get loginBonusTitle => 'Bonos de acceso acumulado';

  @override
  String get loginBonusDaily => 'Bono de hoy';

  @override
  String get loginBonusClaim => 'Reclamar';

  @override
  String get loginBonusClaimed => 'Reclamado';

  @override
  String get loginBonusNotYet => 'Sin completar';

  @override
  String get loginBonusMilestones => 'Bonos por objetivos';

  @override
  String get loginBonusUnknown => 'No disponible';

  @override
  String get loginBonusUnavailable =>
      'El cobro de recompensas está en pausa por ahora';

  @override
  String get loginBonusUtc =>
      'El día cambia a medianoche de Japón (JST). Las pausas no borran el progreso.';

  @override
  String get loginBonusRetry => 'Actualizar';

  @override
  String get loginBonusFailed => 'No se pudo confirmar';

  @override
  String get loginBonusSuccess => 'Ópalos recibidos';

  @override
  String get loginBonusVisitMissing => 'Comprobando el acceso';

  @override
  String get loginBonusSignInPrompt =>
      'Inicia sesión para recibir tu bonus por iniciar sesión.';

  @override
  String get loginBonusMenuItem => 'Bono de inicio de sesión';

  @override
  String get loginBonusSignInInviteTitle =>
      '¿Iniciar sesión con tu cuenta de Google para recibir tu bono de inicio de sesión?';

  @override
  String get loginBonusSignInInviteBody =>
      'Al iniciar sesión, recibirás ópalos cada día que visites la plaza de obras. Puedes dibujar y explorar la plaza sin iniciar sesión.';

  @override
  String get loginBonusSignInInviteSignIn => 'Iniciar sesión con Google';

  @override
  String get loginBonusSignInInviteSkip => 'Ahora no';

  @override
  String get rewardNavigationExchange => 'Canjear ventajas';

  @override
  String get rewardNavigationHub => 'Ópalos y premios';

  @override
  String get rewardNavigationEarnTab => 'Ver anuncios por ópalos';

  @override
  String get rewardNavigationMissions => 'Misiones';

  @override
  String get rewardNavigationEarn => 'Ganar ópalos gratis';

  @override
  String get rewardNavigationMembership => 'Membresía y cuenta';

  @override
  String get membershipSignOut => 'Cerrar sesión';

  @override
  String get membershipDeleteAccount => 'Eliminar cuenta';

  @override
  String get rewardNavigationMembershipDetail => 'Conocer Premium';

  @override
  String get rewardNavigationMembershipFree => 'Miembro gratis';

  @override
  String get rewardNavigationMembershipMonthly => 'Premium mensual';

  @override
  String get rewardNavigationMembershipYearly => 'Premium anual';

  @override
  String get rewardNavigationMembershipPlay => 'Miembro Premium';

  @override
  String get rewardNavigationMembershipCoin => 'Activado con ópalos';

  @override
  String get rewardNavigationMembershipBenefit => 'Ventajas activas';

  @override
  String get rewardNavigationMembershipNoBenefit => 'Sin ventajas activas';

  @override
  String get rewardNavigationMembershipUpsell =>
      'Consulta los planes de Premium antes de unirte.';

  @override
  String rewardNavigationMembershipExpiresAt(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'Válido hasta el $expiryString';
  }

  @override
  String rewardNavigationMembershipCoinExpiresAt(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'Activado con ópalos · Válido hasta el $expiryString';
  }

  @override
  String get rewardNavigationMembershipUnavailable => 'Ventajas no disponibles';

  @override
  String get rewardNavigationMembershipLogin =>
      'Inicia sesión para ver ventajas';

  @override
  String get rewardNavigationPremiumCompare => 'Conocer Premium';

  @override
  String get rewardNavigationPremiumJoin => 'Unirse a Premium';

  @override
  String get rewardNavigationPremiumPlans => 'Elegir plan';

  @override
  String get rewardNavigationEarnDescription =>
      'Mira anuncios opcionales para ganar ópalos';

  @override
  String get rewardNavigationEarnUnavailable =>
      'Los anuncios con recompensa están en pausa por ahora';

  @override
  String get rewardUnlockTitle => 'Recompensas';

  @override
  String get rewardUnlockMissionTitle => 'Misiones';

  @override
  String get rewardUnlockMissionSubtitle =>
      'Gana ópalos al publicar y alcanzar objetivos';

  @override
  String get rewardUnlockLoading => 'Consultando saldo…';

  @override
  String get rewardUnlockRedeeming => 'Canjeando…';

  @override
  String get rewardUnlockPaused => 'En pausa (se conserva el tiempo restante)';

  @override
  String get rewardUnlockActiveUntil => 'Válido hasta';

  @override
  String get rewardUnlockSubscriptionBenefit =>
      'Consigue ópalos gratis viendo anuncios opcionales. Ahorra tiempo con Premium mensual o anual.';

  @override
  String get rewardUnlockActive => 'Ventajas activas';

  @override
  String get rewardUnlockActivePremium =>
      'Todas las ventajas activas con Premium';

  @override
  String get rewardUnlockDuration => 'Período de uso';

  @override
  String get rewardUnlockChooseDuration => 'Seleccionar duración';

  @override
  String get rewardUnlockChooseBenefits => 'Selecciona ventajas';

  @override
  String get rewardUnlockNotReady => 'No disponible para canje';

  @override
  String get rewardUnlockTotal => 'Total de ópalos';

  @override
  String get rewardUnlockUnavailable =>
      'Elige ventajas para ver el total de ópalos necesarios';

  @override
  String get rewardUnlockBalanceSignIn =>
      'Inicia sesión con Google para ver tu saldo de ópalos';

  @override
  String get rewardUnlockEarnSignIn =>
      'Inicia sesión con Google para ganar ópalos';

  @override
  String get rewardUnlockBalanceLoadFailed =>
      'No se pudo cargar tu saldo de ópalos';

  @override
  String get rewardUnlockRedeem => 'Canjear ópalos';

  @override
  String rewardUnlockOpalsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Consigue $countString ópalos más para canjear',
      one: 'Consigue $countString ópalo más para canjear',
    );
    return '$_temp0';
  }

  @override
  String get rewardUnlockWatchRewardedAd => 'Ver un anuncio para ganar ópalos';

  @override
  String get rewardUnlockRewardPending =>
      'Verificación pendiente. Los ópalos se añadirán después de la confirmación.';

  @override
  String get rewardUnlockRewardUnavailable =>
      'No se pudo mostrar el anuncio. Inténtalo más tarde.';

  @override
  String get rewardedAdLoadingTitle => 'Cargando el anuncio';

  @override
  String get rewardedAdLoadingBody =>
      'El anuncio puede no reproducirse si la conexión es deficiente o si usas una aplicación de bloqueo de anuncios.';

  @override
  String get rewardUnlockRewardClosedEarly =>
      'El anuncio se cerró antes de terminar, así que no se ganaron ópalos.';

  @override
  String get rewardUnlockRewardRefresh => 'Actualizar saldo';

  @override
  String get rewardUnlockCoinHistory => 'Historial de ópalos';

  @override
  String get rewardUnlockHistoryEmpty => 'Aún no hay movimientos';

  @override
  String get rewardUnlockHistoryError => 'No se pudo cargar el historial';

  @override
  String get rewardUnlockHistoryMore => 'Cargar más';

  @override
  String get rewardUnlockHistoryAd => 'Anuncio con recompensa';

  @override
  String get rewardUnlockHistoryMission => 'Misión';

  @override
  String get rewardUnlockHistoryRedemption => 'Canje de ópalos';

  @override
  String get rewardUnlockHistoryOther => 'Otro movimiento';

  @override
  String get rewardUnlockRewardQuotaReached => 'Límite diario alcanzado (UTC)';

  @override
  String get rewardUnlockRewardQuotaUncapped => 'Sin límite diario en NIARIM';

  @override
  String get rewardUnlockRewardQuotaCaution =>
      'La disponibilidad y los límites de AdMob pueden reducir los anuncios.';

  @override
  String get rewardUnlockRedemptionSuccess =>
      'Canje completado. La fecha de vencimiento se actualizó desde el servidor.';

  @override
  String get rewardUnlockRedemptionUncertain =>
      'No se pudo confirmar el canje. El reintento comprobará la misma transacción.';

  @override
  String get rewardUnlockFreeOnly => 'Gana ópalos con anuncios voluntarios';

  @override
  String get rewardUnlockSubscribe => 'Ver Premium mensual o anual';

  @override
  String get rewardUnlockBestValue => 'Mejor valor';

  @override
  String get rewardUnlockBestExplain =>
      'Reúne las mismas ventajas que Premium en un paquete con descuento';

  @override
  String get rewardUnlockEarning =>
      'Los miembros Premium también pueden acumular ópalos';

  @override
  String get rewardUnlockHour => 'Horas';

  @override
  String get rewardUnlockDay => 'Días';

  @override
  String get rewardUnlockWeek => 'Semanas';

  @override
  String get rewardUnlockMonth => 'Meses';

  @override
  String get rewardUnlockEndCardEdit =>
      'Editar o quitar la marca final y el logo de los GIF (también en los vídeos del proceso)';

  @override
  String get rewardUnlockWatermark => 'Añadir y editar tu propia marca de agua';

  @override
  String get rewardUnlockToneCurve => 'Curva de tonos';

  @override
  String get rewardUnlockLevelAdjustment => 'Niveles';

  @override
  String get rewardUnlockUnlimitedDuration => 'Proyectos de hasta 2 horas';

  @override
  String get rewardUnlockCustomAutomation =>
      'Automatización personalizada (grabación de acciones)';

  @override
  String get rewardUnlockCommunityPostQuota =>
      'Más publicaciones en la Plaza de Obras (3 al día en lugar de 1)';

  @override
  String get rewardUnlockProjectListAds => 'Sin anuncios en proyectos';

  @override
  String get rewardUnlockCanvasAds => 'Sin anuncios en el lienzo';

  @override
  String get rewardUnlockTimelineAds => 'Sin anuncios en la línea de tiempo';

  @override
  String get rewardUnlockProcessingAds => 'Sin anuncios al procesar';

  @override
  String get rewardUnlockAllAds => 'Sin anuncios';

  @override
  String get rewardUnlockFullPremium => 'Paquete completo (igual que Premium)';

  @override
  String get rewardUnlockChoose => 'Seleccionar';

  @override
  String get sharedArchiveReceived => 'Recibidos';

  @override
  String get sharedArchiveCreated => 'Creados';

  @override
  String get sharedArchiveShare => 'Compartir';

  @override
  String get sharedArchiveEmpty => 'Todavía no has creado archivos compartidos';

  @override
  String coinAmount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString ópalos',
      one: '$countString ópalo',
    );
    return '$_temp0';
  }

  @override
  String creatorMissionGenericRepost(int count) {
    return 'Una obra alcanza $count recomendaciones';
  }

  @override
  String creatorMissionGenericBookmark(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count marcadores',
      one: '$count marcador',
    );
    return 'Una obra alcanza $_temp0';
  }

  @override
  String creatorMissionNamedRepost(String title, int count) {
    return '$title alcanza $count recomendaciones';
  }

  @override
  String creatorMissionNamedBookmark(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count marcadores',
      one: '$count marcador',
    );
    return '$title alcanza $_temp0';
  }

  @override
  String creatorMissionNamedPublished(String title) {
    return '$title se publica';
  }

  @override
  String creatorMissionWorksGoal(int works, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count marcadores',
      one: '$count marcador',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count marcadores',
      one: '$count marcador',
    );
    String _temp2 = intl.Intl.pluralLogic(
      works,
      locale: localeName,
      other: '$works obras logran $_temp0 cada una',
      one: '$works obra logra $_temp1',
    );
    return '$_temp2';
  }

  @override
  String creatorMissionWorksPublished(int works) {
    String _temp0 = intl.Intl.pluralLogic(
      works,
      locale: localeName,
      other: '$works obras',
      one: '$works obra',
    );
    return 'Publicar $_temp0';
  }

  @override
  String creatorMissionActivityPublished(String title) {
    return 'Publicaste $title';
  }

  @override
  String creatorMissionActivityFollowers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seguidores',
      one: '$count seguidor',
    );
    return 'Alcanzaste $_temp0';
  }

  @override
  String creatorMissionActivityWorkReposts(String title, int count) {
    return '$title alcanzó $count recomendaciones';
  }

  @override
  String creatorMissionActivityWorkBookmarks(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count marcadores',
      one: '$count marcador',
    );
    return '$title alcanzó $_temp0';
  }

  @override
  String creatorMissionActivityWorksBookmarks(int works, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count marcadores',
      one: '$count marcador',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count marcadores',
      one: '$count marcador',
    );
    String _temp2 = intl.Intl.pluralLogic(
      works,
      locale: localeName,
      other: 'Tus $works obras alcanzaron $_temp0 cada una',
      one: 'Tu obra alcanzó $_temp1',
    );
    return '$_temp2';
  }

  @override
  String creatorMissionActivityWorksPublished(int works) {
    String _temp0 = intl.Intl.pluralLogic(
      works,
      locale: localeName,
      other: '$works obras',
      one: '$works obra',
    );
    return 'Publicaste $_temp0';
  }

  @override
  String creatorMissionDetailsRepostProgress(int progress, int goal) {
    return 'Recomendaciones actuales: $progress (necesarias: $goal)';
  }

  @override
  String creatorMissionDetailsWorkProgress(int progress, int goal) {
    return 'Marcadores actuales: $progress (necesarios: $goal)';
  }

  @override
  String creatorMissionDetailsWorksProgress(int progress, int goal) {
    return 'Obras válidas: $progress (necesarias: $goal)';
  }

  @override
  String creatorMissionDetailsFollowersProgress(int progress, int goal) {
    return 'Seguidores actuales: $progress (necesarios: $goal)';
  }

  @override
  String creatorMissionTime(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours horas de creación verificadas',
      one: '$hours hora de creación verificada',
    );
    return '$_temp0';
  }

  @override
  String creatorMissionFollowers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seguidores',
      one: '$count seguidor',
    );
    return '$_temp0';
  }

  @override
  String creatorMissionRank(int rank) {
    return 'Entre los primeros $rank en marcadores';
  }

  @override
  String creatorMissionLocalTime(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours horas',
      one: '$hours hora',
    );
    return 'Tiempo de edición local: $_temp0';
  }

  @override
  String creatorMissionCandidateMinutes(int minutes) {
    return 'Tiempo candidato registrado: $minutes min (sin verificar)';
  }

  @override
  String get creatorMissionClaimAll => 'Reclamar todo';

  @override
  String creatorMissionClaimAllResult(int received, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      received,
      locale: localeName,
      other: 'Se reclamaron $received recompensas',
      one: 'Se reclamó $received recompensa',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '; no se pudieron reclamar $failed',
      one: '; no se pudo reclamar $failed',
      zero: '',
    );
    return '$_temp0$_temp1';
  }

  @override
  String get creatorMissionClaimAllLoadFailed =>
      'No se pudo cargar lo que se puede reclamar. Inténtalo de nuevo.';

  @override
  String get creatorMissionRankOne =>
      'Primer puesto en la clasificación de marcadores';

  @override
  String get creatorMissionDetailsRepostRule =>
      'La obra debe ser tuya y estar publicada en NIARIM. Las recomendaciones se cuentan por obra.';

  @override
  String get creatorMissionDetailsBookmarkRule =>
      'MARCADORES: Debe ser una obra tuya publicada actualmente en NIARIM y contar con los marcadores de NIARIM requeridos. Cada obra se evalúa por separado; las obras ocultas o eliminadas no cuentan.';

  @override
  String get creatorMissionDetailsWorksRule =>
      'VARIAS OBRAS: Debes tener el número requerido de obras propias publicadas en NIARIM y cada una debe reunir el mínimo indicado de marcadores. Con objetivo cero solo cuenta la publicación. El servidor vuelve a verificar las obras.';

  @override
  String get creatorMissionDetailsFollowerRule =>
      'SEGUIDORES: Tu cuenta de NIARIM debe tener ahora el número requerido de seguidores según el servidor, no según datos enviados por el dispositivo.';

  @override
  String get creatorMissionDetailsTimeRule =>
      'TIEMPO DE EDICIÓN: El tiempo de edición se mide en tu dispositivo, por lo que no da ópalos. El tiempo mostrado es orientativo.';

  @override
  String get creatorMissionDetailsClaimRule =>
      'COBRO: Al pulsar Reclamar, el servidor comprueba tu progreso y abona la recompensa al instante si cumples los requisitos. Cada misión se puede cobrar una vez por cuenta u obra.';

  @override
  String get creatorMissionRankSelectWork =>
      'Selecciona una obra para comprobar si cumple los requisitos de la recompensa de clasificación';

  @override
  String creatorMissionNamedRank(String title, int rank) {
    String _temp0 = intl.Intl.pluralLogic(
      rank,
      locale: localeName,
      other:
          '$title entra entre los primeros $rank de la clasificación de marcadores',
      one: '$title alcanza el primer puesto en la clasificación de marcadores',
    );
    return '$_temp0';
  }

  @override
  String creatorMissionRankWindowDaily(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'la clasificación diaria del $dateString';
  }

  @override
  String creatorMissionRankWindowWeekly(DateTime start, DateTime end) {
    final intl.DateFormat startDateFormat = intl.DateFormat.yMMMd(localeName);
    final String startString = startDateFormat.format(start);
    final intl.DateFormat endDateFormat = intl.DateFormat.yMMMd(localeName);
    final String endString = endDateFormat.format(end);

    return 'la clasificación semanal del $startString al $endString';
  }

  @override
  String creatorMissionRankWindowMonthly(DateTime month) {
    final intl.DateFormat monthDateFormat = intl.DateFormat.yMMMM(localeName);
    final String monthString = monthDateFormat.format(month);

    return 'la clasificación mensual de $monthString';
  }

  @override
  String creatorMissionRankWindowYearly(DateTime year) {
    final intl.DateFormat yearDateFormat = intl.DateFormat.y(localeName);
    final String yearString = yearDateFormat.format(year);

    return 'la clasificación anual de $yearString';
  }

  @override
  String creatorMissionRankAchievedIn(String window, int place, int bookmarks) {
    String _temp0 = intl.Intl.pluralLogic(
      bookmarks,
      locale: localeName,
      other: '$bookmarks marcadores',
      one: '$bookmarks marcador',
    );
    return 'Logrado: puesto $place en $window ($_temp0 en ese periodo)';
  }

  @override
  String creatorMissionRankBestIn(String window, int place, int bookmarks) {
    String _temp0 = intl.Intl.pluralLogic(
      bookmarks,
      locale: localeName,
      other: '$bookmarks marcadores',
      one: '$bookmarks marcador',
    );
    return 'Mejor resultado hasta ahora: puesto $place en $window ($_temp0 en ese periodo)';
  }

  @override
  String creatorMissionRankAchievedShort(String period, int place) {
    return 'Logrado en el puesto $place ($period)';
  }

  @override
  String creatorMissionRankBestShort(String period, int place) {
    return 'Mejor puesto: $place ($period)';
  }

  @override
  String get creatorMissionRankNotPlaced =>
      'Esta obra aún no ha cumplido las condiciones en ningún periodo de clasificación ya terminado.';

  @override
  String get creatorMissionRankNotInRankings =>
      'Esta obra no aparece ahora en la clasificación. En la clasificación aparecen las obras visibles en la Plaza de Obras. Mientras no aparezca, no obtiene puesto y no puedes reclamar sus recompensas.';

  @override
  String creatorMissionRankRule(int rank, int bookmarks) {
    String _temp0 = intl.Intl.pluralLogic(
      rank,
      locale: localeName,
      other: 'está entre los primeros $rank',
      one: 'ocupa el primer puesto',
    );
    String _temp1 = intl.Intl.pluralLogic(
      bookmarks,
      locale: localeName,
      other: '$bookmarks marcadores',
      one: '$bookmarks marcador',
    );
    return 'CONDICIONES: Se logra si, en alguna de las clasificaciones de marcadores diaria, semanal, mensual o anual (divididas según la hora de Japón), la obra $_temp0 al terminar el periodo y recibió $_temp1 o más durante ese periodo. Los puestos siguen el mismo orden que la página de clasificación. Las obras horizontales y verticales se clasifican por separado, y las obras con el mismo número de marcadores comparten puesto. Los puestos son definitivos unos 10 minutos después de que termine el periodo.';
  }

  @override
  String get creatorMissionRankClaimRule =>
      'COBRO: Mientras la obra aparezca en la clasificación, pulsa Reclamar y el servidor comprobará el logro y abonará la recompensa al instante. Cada recompensa de puesto se puede cobrar una vez por obra.';

  @override
  String get creatorMissionRankNotShownButton => 'Fuera de la clasificación';

  @override
  String get creatorMissionEditTimeUnverified =>
      'El tiempo de edición se mide en tu dispositivo, por lo que no da ópalos. El tiempo mostrado es orientativo.';

  @override
  String creatorMissionVerifiedMinutes(int minutes) {
    return 'Tiempo de edición validado con el reloj del servidor: $minutes min';
  }

  @override
  String loginBonusDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '$days día',
    );
    return 'Total $_temp0';
  }

  @override
  String loginBonusDailyCoins(int coins) {
    String _temp0 = intl.Intl.pluralLogic(
      coins,
      locale: localeName,
      other: '$coins ópalos',
      one: '$coins ópalo',
    );
    return '$_temp0';
  }

  @override
  String loginBonusMilestone(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '$days día',
    );
    return '$_temp0 de acceso';
  }

  @override
  String loginBonusActivityMilestone(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '$days día',
    );
    return '¡Has alcanzado $_temp0 de acceso!';
  }

  @override
  String rewardUnlockRewardQuotaRemaining(int count) {
    return 'Recompensas restantes hoy: $count (UTC)';
  }

  @override
  String get rewardUnlockFixedPrice =>
      'Precio definitivo (conéctate para canjear)';

  @override
  String get missionClaimFailed => 'No se pudo reclamar';

  @override
  String get missionClaimUnconfirmed => 'No se pudo confirmar';

  @override
  String get missionClaimed => 'Reclamado';

  @override
  String get missionComingSoon => 'En pausa';

  @override
  String get missionClaim => 'Reclamar';

  @override
  String get missionNotYet => 'Sin completar';

  @override
  String get missionPeriodDaily => 'Diarias';

  @override
  String get missionPeriodWeekly => 'Semanales';

  @override
  String get missionPeriodMonthly => 'Mensuales';

  @override
  String get missionRefresh => 'Actualizar';

  @override
  String get missionPayoutPending =>
      'El cobro de ópalos está en pausa por ahora.';

  @override
  String get recurringMissionsPayoutPending =>
      'El cobro de ópalos está en pausa por ahora.';

  @override
  String missionDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count horas',
      one: '$count hora',
    );
    return '$_temp0';
  }

  @override
  String missionDurationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutos',
      one: '$count minuto',
    );
    return '$_temp0';
  }

  @override
  String get plazaMissionsTitle => 'Misiones de tiempo en la Plaza de Obras';

  @override
  String get plazaMissionsNote =>
      'No hace falta reproducir ni tocar nada. Se cuenta el tiempo con la Plaza de Obras abierta, en hora de Japón (JST).';

  @override
  String get plazaMissionsUnavailable =>
      'No se pudieron cargar las misiones de la Plaza de Obras';

  @override
  String plazaMissionGoal(String duration) {
    return 'Mantén abierta la Plaza de Obras $duration en total';
  }

  @override
  String get recurringMissionsTitle => 'Misiones semanales y mensuales';

  @override
  String get recurringMissionsNote =>
      'Se cuenta en hora de Japón; las semanas empiezan el lunes';

  @override
  String get recurringMissionsUnavailable =>
      'No se pudieron cargar las misiones semanales y mensuales';

  @override
  String recurringMissionProgress(int days, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal días',
      one: '$goal día',
    );
    return '$days / $_temp0';
  }

  @override
  String get missionDetailsTooltip => 'Ver los requisitos de la misión';

  @override
  String get missionDetailsTitle => 'Requisitos de la misión';

  @override
  String get missionDetailsClaimedThisPeriod =>
      'Ya reclamaste la recompensa de este periodo.';

  @override
  String get missionDetailsGoalCompleted => 'Objetivo cumplido.';

  @override
  String get missionDetailsGoalNotCompleted =>
      'Aún no has cumplido el objetivo.';

  @override
  String get missionDetailsPayoutUnavailable =>
      'El cobro de ópalos está en pausa por ahora.';

  @override
  String plazaMissionDetailsConditions(String period, String duration) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'en un mismo día',
      'week': 'en una misma semana',
      'other': 'en un mismo mes',
    });
    return 'REQUISITOS: mantén abierta la Plaza de Obras de NIARIM al menos $duration en total $_temp0. No hace falta reproducir vídeos ni tocar la pantalla.';
  }

  @override
  String get plazaMissionDetailsMeasurement =>
      'El tiempo se mide con señales periódicas autenticadas según la hora del servidor, no con los segundos que informa el dispositivo. No cuentan las interrupciones largas de conexión ni el tiempo con la página cerrada.';

  @override
  String get plazaMissionDetailsPeriods =>
      'Los periodos usan la hora de Japón (JST): los días se reinician a medianoche, las semanas empiezan el lunes y los meses, el día 1.';

  @override
  String plazaMissionDetailsProgress(String progress, String goal) {
    return 'Tiempo con la Plaza de Obras abierta: $progress / $goal';
  }

  @override
  String plazaMissionDetailsClaim(int coins) {
    String _temp0 = intl.Intl.pluralLogic(
      coins,
      locale: localeName,
      other: '$coins ópalos',
      one: '$coins ópalo',
    );
    return 'COBRO: al cumplir el objetivo recibes $_temp0. Cada misión se cobra una vez por periodo. Puedes volver a lograrla en el siguiente periodo, pero no cobrar la de un periodo ya terminado.';
  }

  @override
  String recurringMissionGoalWeek(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '$days día',
    );
    return 'Inicia sesión $_temp0 esta semana';
  }

  @override
  String recurringMissionGoalMonth(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '$days día',
    );
    return 'Inicia sesión $_temp0 este mes';
  }

  @override
  String recurringMissionDetailsConditionsWeek(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días distintos',
      one: '$days día distinto',
    );
    return 'REQUISITOS: inicia sesión $_temp0 dentro de una misma semana (de lunes a domingo), en hora de Japón (JST). No hace falta que sean seguidos; varios inicios de sesión el mismo día cuentan como uno. El servidor comprueba los días.';
  }

  @override
  String recurringMissionDetailsConditionsMonth(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días distintos',
      one: '$days día distinto',
    );
    return 'REQUISITOS: inicia sesión $_temp0 dentro de un mismo mes natural (del día 1 al último), en hora de Japón (JST). No hace falta que sean seguidos; varios inicios de sesión el mismo día cuentan como uno. El servidor comprueba los días.';
  }

  @override
  String recurringMissionDetailsProgress(int progress, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal días',
      one: '$goal día',
    );
    return 'Progreso actual: $progress / $_temp0';
  }

  @override
  String recurringMissionDetailsClaim(int coins) {
    String _temp0 = intl.Intl.pluralLogic(
      coins,
      locale: localeName,
      other: '$coins ópalos',
      one: '$coins ópalo',
    );
    return 'COBRO: al cumplir el objetivo recibes $_temp0. Cada nivel se cobra solo una vez por periodo. El progreso se reinicia con cada nueva semana o mes; las recompensas de un periodo anterior no se pueden cobrar después.';
  }

  @override
  String get missionCompletedTitle => '¡Misión completada!';

  @override
  String missionCompletedListItem(String title) {
    return '• $title';
  }

  @override
  String get missionCompletedBody =>
      'Ve a Misiones para reclamar tu recompensa.';

  @override
  String get missionCompletedGoToMissions => 'Ir a Misiones';

  @override
  String plazaMissionCompletedItem(String period, String goal) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'Misión diaria',
      'week': 'Misión semanal',
      'other': 'Misión mensual',
    });
    return '$_temp0: $goal';
  }

  @override
  String missionLoginWeek(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '$days día',
    );
    return 'Entra $_temp0 esta semana';
  }

  @override
  String missionLoginMonth(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '$days día',
    );
    return 'Entra $_temp0 este mes';
  }

  @override
  String missionLoginTotal(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '$days día',
    );
    return 'Entra $_temp0 en total';
  }

  @override
  String communityWorkMetadataCopyTooLong(int max) {
    return 'No se puede copiar: supera el límite de $max caracteres';
  }

  @override
  String rewardDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count horas',
      one: '$count hora',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días',
      one: '$count día',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count semanas',
      one: '$count semana',
    );
    return '$_temp0';
  }

  @override
  String rewardDurationMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count meses',
      one: '$count mes',
    );
    return '$_temp0';
  }

  @override
  String get rewardUnlockReviewButton => 'Revisar solapes y vigencia';

  @override
  String get rewardUnlockReviewTitle =>
      'Solapamientos y vigencia de las ventajas';

  @override
  String rewardUnlockRedeemExtendNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'Ya usas las ventajas Premium. Al canjear, se prevé ampliarlas hasta el $expiryString. ¿Continuar?';
  }

  @override
  String rewardUnlockRedeemExpiryNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'Vigencia tras el canje (estimada): $expiryString';
  }

  @override
  String rewardUnlockReviewPlayPremiumUntil(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'Eres miembro Premium (hasta el $expiryString).';
  }

  @override
  String get rewardUnlockReviewPlayPremiumUnknown =>
      'Eres miembro Premium. Aún no se ha confirmado cuándo termina la suscripción.';

  @override
  String rewardUnlockReviewCoinPremiumUntil(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'Estás usando las ventajas Premium (hasta el $expiryString).';
  }

  @override
  String rewardUnlockReviewFullIncludes(String bundle) {
    return '«$bundle» incluye las ventajas individuales. Las ventajas individuales que estás usando se detienen durante «$bundle» y continúan después con el tiempo que les quedaba.';
  }

  @override
  String rewardUnlockReviewAdsOverlap(String bundle) {
    return '«$bundle» incluye la eliminación de anuncios de cada lugar. La eliminación de anuncios de un lugar que estás usando se detiene durante «$bundle» y continúa después con el tiempo que le quedaba.';
  }

  @override
  String rewardUnlockReviewItem(String benefit, DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit: nueva vigencia estimada hasta el $expiryString';
  }

  @override
  String rewardUnlockReviewSelectionTogether(String bundle) {
    return 'Las ventajas incluidas en «$bundle» no se pueden canjear junto con ella.';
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

    return '$benefit: del $startString al $expiryString (empieza cuando termina la ventaja que estás usando)';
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

    return '$benefit: ahora hasta el $beforeString → hasta el $afterString';
  }

  @override
  String get rewardUnlockReviewIncludedInPlay =>
      'Está incluido en tu Premium de Google Play, así que no se puede canjear mientras estés suscrito.';

  @override
  String rewardUnlockRedeemedUntil(String benefit, DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return '$benefit: disponible hasta el $expiryString';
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

    return '$benefit: disponible del $startString al $expiryString';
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

    return 'Del $startString al $expiryString';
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

    return 'Del $startString al $expiryString (empieza cuando termina la ventaja que estás usando)';
  }

  @override
  String get rewardNavigationMembershipPausedByPlay =>
      'Mientras dure tu Premium de Google Play, tus ventajas de ópalos se detienen. Continúan después con el tiempo que les quedaba.';

  @override
  String premiumEndsDateLabel(String date) {
    return 'Disponible hasta: $date (la renovación automática está desactivada)';
  }

  @override
  String premiumCoinPremiumPausesNotice(DateTime expiry) {
    final intl.DateFormat expiryDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String expiryString = expiryDateFormat.format(expiry);

    return 'Tu Premium canjeado con ópalos dura hasta el $expiryString. Si te suscribes en Google Play, tu Premium de ópalos se detiene mientras estés suscrito y continúa después con el tiempo que le quedaba.';
  }

  @override
  String rewardUnlockReviewFixedTotal(String coins) {
    return 'Total según los precios unitarios definitivos: $coins. El servidor confirma la cotización oficial y la vigencia justo antes del canje.';
  }

  @override
  String get rewardUnlockRestoreLast => 'Restaurar la última combinación';

  @override
  String get rewardUnlockRestorePartial =>
      'Se restauró la última combinación, salvo las ventajas que ahora no se pueden canjear.';

  @override
  String get homeTrashKindCreatedProject => 'Proyecto creado';

  @override
  String get homeTrashKindReceivedShare => 'Compartido contigo';

  @override
  String get homeTrashKindCreatedShare => 'Compartido por ti';

  @override
  String get homeTrashKindExportedWork => 'Obra exportada';

  @override
  String get homeSharedReceivedFilter => 'Recibidos';

  @override
  String get homeSharedCreatedFilter => 'Creados por mí';

  @override
  String get homePasteRestrictionTitle => 'No se puede pegar aquí';

  @override
  String get homePasteCrossFormatBody =>
      'No se puede pegar en una pestaña o sección con un formato distinto. Pega las obras y los archivos en su pestaña o sección de origen. Solo las carpetas sin archivos pueden pegarse en otro lugar.';

  @override
  String get homePasteOutgoingNoFolders =>
      '«Creados por mí», en Compartidos, solo admite archivos, así que no se pueden pegar carpetas.';

  @override
  String get homePasteNestedFolders =>
      'Esta carpeta contiene subcarpetas. El destino no admite carpetas dentro de carpetas, así que se canceló el pegado para conservar su estructura.';

  @override
  String get homePasteFolderUnreadable =>
      'No se pudo comprobar el contenido de la carpeta. Se canceló el pegado para proteger tus datos.';

  @override
  String get homePasteFolderNotTrashable =>
      'Este tipo de carpeta no se puede mover a la papelera.';

  @override
  String get homePasteToTrashQuestion =>
      '¿Mover a la papelera las siguientes obras y carpetas?';

  @override
  String homeTrashAutoDeleteNotice(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other:
          'Los elementos de la papelera se eliminan definitivamente al cabo de $days días.',
      one:
          'Los elementos de la papelera se eliminan definitivamente al cabo de $days día.',
    );
    return '$_temp0';
  }

  @override
  String get homeTrashAutoDeleteOffNotice =>
      'La eliminación automática de la papelera está desactivada. Los elementos se conservan hasta que los elimines.';

  @override
  String get homeRestoreFromTrashTitle => 'Restaurar desde la papelera';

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
  String get homeFolderMenuTooltip => 'Menú de la carpeta';

  @override
  String homeClipboardCutStatus(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos cortados',
      one: '$count elemento cortado',
    );
    return '$_temp0';
  }

  @override
  String homeClipboardCopiedStatus(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos copiados',
      one: '$count elemento copiado',
    );
    return '$_temp0';
  }

  @override
  String get homeTrashPasteElsewhere =>
      'Abre la pestaña de origen y pulsa Pegar para restaurar el elemento.';

  @override
  String get homePasteRestoreOriginalQuestion =>
      '¿Restaurar este elemento a su ubicación original?';

  @override
  String get homePasteRestoredOriginalCollection =>
      'Se ha restaurado en su colección original.';

  @override
  String get homeClipboardClear => 'Cancelar';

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
      other: '$count obras',
      one: '1 obra',
      zero: 'Vacía',
    );
    return '$_temp0';
  }

  @override
  String get thumbnailChangeAction => 'Cambiar miniatura';

  @override
  String get thumbnailDefaultLatestWork => 'Por defecto (obra más reciente)';

  @override
  String get thumbnailHide => 'No mostrar miniatura';

  @override
  String get thumbnailChooseWork => 'Elegir una obra para la miniatura';

  @override
  String get thumbnailChooseDeviceImage => 'Usar una imagen del dispositivo';

  @override
  String get thumbnailChooseWorkInFolder =>
      'Elige entre las obras de esta carpeta';

  @override
  String get thumbnailFolderNoWorks => 'No hay obras en esta carpeta';

  @override
  String get thumbnailPickImage => 'Elegir imagen';

  @override
  String get thumbnailImageLoadFailed => 'No se pudo cargar la imagen';

  @override
  String get thumbnailPreviewFailed => 'No se pudo mostrar la vista previa';

  @override
  String get thumbnailSaveFailed => 'No se pudo guardar la miniatura';

  @override
  String get thumbnailVideoInfoFailed =>
      'No se pudieron leer los datos del vídeo';

  @override
  String thumbnailCurrentFrame(int current, int total) {
    return 'Fotograma actual: $current / $total';
  }

  @override
  String get thumbnailStillImageOneFrame =>
      'Una imagen fija tiene un solo fotograma.';

  @override
  String get thumbnailLastSavedFrame => 'Último fotograma guardado';

  @override
  String get thumbnailSelectFrame => 'Elegir un fotograma';

  @override
  String get commonApply => 'Aplicar';

  @override
  String get commonShare => 'Compartir';

  @override
  String get shareCardExportMenu => 'Exportar tarjeta para compartir';

  @override
  String get shareCardCreatedTitle => 'Tarjeta para compartir creada';

  @override
  String get shareCardKeepOriginalNote =>
      'Guarda o comparte el archivo PNG original tal cual.';

  @override
  String get shareCardSaveToDevice => 'Guardar en el dispositivo';

  @override
  String get shareCardSaveDialogTitle => 'Guardar tarjeta para compartir';

  @override
  String get shareCardSavedSnackbar => 'Tarjeta para compartir guardada';

  @override
  String shareCardSaveFailedSnackbar(String error) {
    return 'No se pudo guardar la tarjeta: $error';
  }

  @override
  String shareCardImportConfirmTitle(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': '¿Importar este pincel?',
      'tone': '¿Importar esta trama?',
      'other': '¿Importar este sello?',
    });
    return '$_temp0';
  }

  @override
  String shareCardAddedSnackbar(String kind, String name) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush': 'Se añadió el pincel «$name»',
      'tone': 'Se añadió la trama «$name»',
      'other': 'Se añadió el sello «$name»',
    });
    return '$_temp0';
  }

  @override
  String shareCardWrongKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'brush':
          'Esta es una tarjeta de pincel. Impórtala desde la lista de pinceles.',
      'tone':
          'Esta es una tarjeta de trama. Impórtala desde la lista de tramas.',
      'stamp':
          'Esta es una tarjeta de sello. Impórtala desde la lista de sellos.',
      'other':
          'Esta tarjeta no se puede importar desde esta lista. Impórtala desde la lista del tipo que muestra la tarjeta.',
    });
    return '$_temp0';
  }

  @override
  String shareCardImportFailedSnackbar(String error) {
    return 'No se pudo importar la tarjeta: $error';
  }

  @override
  String get shareCardSampleHeading => 'Muestra e imágenes de origen';

  @override
  String shareCardSourceImageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count imágenes de origen',
      one: '$count imagen de origen',
    );
    return '$_temp0';
  }

  @override
  String shareCardSourceImageCountFirst(int count, int shown) {
    return '$count imágenes de origen (se muestran las $shown primeras)';
  }

  @override
  String get shareCardBuiltInPattern =>
      'Patrón integrado, generado a partir de los ajustes';

  @override
  String get shareCardNoSourceImages => 'No usa imágenes externas';

  @override
  String get shareCardCompleteTitle => 'Tarjeta para compartir';

  @override
  String shareCardRestoreHint(String button) {
    return 'Elige esta imagen desde «$button» en NIARIM para restaurar sus ajustes e imágenes.';
  }

  @override
  String get shareCardQrNote => 'El código QR identifica esta tarjeta';

  @override
  String get shareCardQrCannotRestore =>
      'El código QR por sí solo no puede restaurar este elemento';

  @override
  String get communityUnfollowAction => 'Dejar de seguir';

  @override
  String get communityUnfollowedLabel => 'Ya no sigues esta cuenta';

  @override
  String get communityFollowersTitle => 'Seguidores';

  @override
  String get communityFollowersEmpty => 'Aún no tienes seguidores';

  @override
  String get communityFollowersLoadMore => 'Mostrar más';

  @override
  String get communityFollowingListEmpty => 'Todavía no sigues a nadie';

  @override
  String get communityRecentlyUnfollowedHeader =>
      'Cuentas que dejaste de seguir hace poco';

  @override
  String communityMyWorksStatusScheduled(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return 'Programado • $dateString';
  }

  @override
  String communityMyWorksStatusScheduledHidden(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return 'Programado • $dateString • Oculto en la Plaza de Obras';
  }

  @override
  String get communityMyWorksStatusSchedulePassed =>
      'Hora programada superada • Comprobando la publicación en YouTube';

  @override
  String get communityWorkDetailYoutubeOpenFailed =>
      'No se pudo abrir el vídeo en YouTube';

  @override
  String get communityPlayerNotLinked =>
      'No hay ningún vídeo de YouTube vinculado';

  @override
  String get communityPlayerPlaybackFailed =>
      'No se pudo reproducir el vídeo de YouTube';

  @override
  String get communityPlayerRuntimeMissing =>
      'Falta un componente necesario para reproducir (el entorno de ejecución WebView2)';

  @override
  String get communityPlayerRuntimeInstall => 'Instalar y reproducir';

  @override
  String get communityPlayerRuntimeInstalling => 'Instalando…';

  @override
  String get communityPlayerRuntimeInstallFailed =>
      'No se pudo instalar. Inténtalo de nuevo';

  @override
  String communityPlayerTooSmall(int size) {
    return 'Para reproducir el vídeo se necesita un espacio de al menos $size × $size px';
  }

  @override
  String get communityPlaybackDeletedTitle => 'Vídeo eliminado';

  @override
  String get communityPlaybackDeletedBody =>
      'Este vídeo se ha eliminado y no se puede reproducir.';

  @override
  String get communityPlaybackPrivateTitle => 'Vídeo privado';

  @override
  String get communityPlaybackPrivateBody =>
      'La configuración de privacidad impide reproducirlo.';

  @override
  String get communityPlaybackUnavailableTitle => 'Vídeo no disponible';

  @override
  String get communityPlaybackUnavailableBody =>
      'Se eliminó, es privado o lo oculta un bloqueo.';

  @override
  String get communityPlaybackUnknownTitle => 'No se pudo comprobar';

  @override
  String get communityPlaybackUnknownBody =>
      'Un error de conexión o del servicio impidió la comprobación.';

  @override
  String get communityPlaybackCheckingTitle => 'Comprobando el vídeo';

  @override
  String get communityPlaybackCheckingBody =>
      'Comprobando si se puede reproducir.';

  @override
  String get communityPlaybackRecheck => 'Reintentar';

  @override
  String get communityPlaybackLocalVideoMissingTitle =>
      'El video original ya no está en este dispositivo';

  @override
  String get communityPlaybackLocalVideoMissingBody =>
      'Esta obra no se puede reproducir en YouTube y el video que publicaste ya no está guardado en este dispositivo, así que no se puede reproducir aquí.';

  @override
  String get communityPostThumbnailHeading => 'Miniatura';

  @override
  String get communityPostThumbnailUnreadable =>
      'No se pudo cargar la imagen. Elige otra.';

  @override
  String get communityPostThumbnailApplied =>
      'Miniatura configurada en YouTube';

  @override
  String get communityPostThumbnailAutoHint =>
      'Si no eliges ninguna, se usará la miniatura automática de YouTube.';

  @override
  String get communityPostThumbnailPickImage => 'Elegir imagen';

  @override
  String get communityPostThumbnailPickFrame => 'Elegir un fotograma del vídeo';

  @override
  String get communityPostThumbnailUseAuto => 'Usar la miniatura automática';

  @override
  String get communityPostThumbnailWrongFormat => 'Elige una imagen PNG o JPEG';

  @override
  String communityPostThumbnailTooLarge(int mb) {
    return 'La imagen de la miniatura debe ocupar $mb MB como máximo';
  }

  @override
  String get communityPostThumbnailPickFailed =>
      'No se pudo usar la imagen. Elige otra imagen.';

  @override
  String get communityPostFramePickerTitle =>
      'Elige un fotograma para la miniatura';

  @override
  String get communityPostFramePickerTimeLabel => 'Posición';

  @override
  String communityPostFramePickerPosition(String current, String total) {
    return '$current / $total s';
  }

  @override
  String get communityPostFramePickerUse => 'Usar este fotograma';

  @override
  String get communityPostVideoLengthUnavailable =>
      'No se pudo leer este vídeo. Puede que el archivo esté dañado: vuelve a exportar la obra y elígela después.';

  @override
  String get communityPostFrameUnavailable =>
      'No se pudo obtener el fotograma del vídeo';

  @override
  String get communityPostFrameUnsupported =>
      'En este dispositivo no se pueden extraer fotogramas de vídeos. Elige una imagen.';

  @override
  String get communityPostFrameFailed =>
      'No se pudo obtener el fotograma. Elige otro fotograma o vuelve a intentarlo.';

  @override
  String communityPostScheduleTooSoon(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Elige una hora al menos $minutes minutos posterior a la actual',
      one: 'Elige una hora al menos $minutes minuto posterior a la actual',
    );
    return '$_temp0';
  }

  @override
  String get communityPostVisibilityPrivateTitle => 'Privado';

  @override
  String get communityPostVisibilityPrivateHelp =>
      'No se muestra al público ni en YouTube ni en la Plaza de Obras.';

  @override
  String get communityPostVisibilityScheduledTitle =>
      'Programar la publicación';

  @override
  String get communityPostVisibilityScheduledHelp =>
      'Privado en YouTube hasta la hora elegida; después también aparece en la Plaza de Obras.';

  @override
  String get communityPostScheduleUnset => 'No hay hora de publicación';

  @override
  String communityPostScheduleAt(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(
      localeName,
    ).add_jm();
    final String dateString = dateDateFormat.format(date);

    return 'Se publicará: $dateString';
  }

  @override
  String get communityPostScheduleChoose => 'Elegir hora';

  @override
  String get communityPostScheduleChange => 'Cambiar hora';

  @override
  String get fontDownloadNetworkError => 'No se puede conectar a la red.';

  @override
  String get fontDownloadUnavailable => 'No se puede descargar esta fuente.';

  @override
  String get fontDownloadCorrupted => 'El archivo de la fuente está dañado.';

  @override
  String get fontCategorySansSerif => 'Sin serifa';

  @override
  String get fontCategorySerif => 'Con serifa';

  @override
  String get fontCategoryDisplay => 'Decorativa';

  @override
  String get fontCategoryHandwriting => 'Manuscrita';

  @override
  String get fontCategoryMonospace => 'Monoespaciada';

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
  String get brushSettingsPaperGrain => 'Grano del papel';

  @override
  String get brushSettingsBristleStreaks => 'Marcas de cerdas';

  @override
  String get brushSettingsDryBrush => 'Pincel seco';

  @override
  String get colorPickerCurrentColorLabel => 'Color actual';

  @override
  String get helpShortcutSettingsDesc =>
      'Asigna teclas del teclado o de un dispositivo de mano izquierda a herramientas (hasta un pincel y un tamaño concretos) o a acciones como deshacer, rehacer, reproducir, avanzar fotograma a fotograma, seleccionar todo, copiar, cortar y pegar. Los atajos funcionan en el lienzo y en la línea de tiempo. Si una combinación ya se usa para otra acción, se te pregunta antes de sustituirla.';

  @override
  String get themePreviewCardTitle => 'Vista previa de pantallas';

  @override
  String get themePreviewCardSubtitle => 'Muestra de la lista de proyectos';

  @override
  String themePreviewCardViewAll(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Toca para ver las $count pantallas',
      one: 'Toca para ver $count pantalla',
    );
    return '$_temp0';
  }

  @override
  String themePreviewCardViewAllClick(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Haz clic para ver las $count pantallas',
      one: 'Haz clic para ver $count pantalla',
    );
    return '$_temp0';
  }

  @override
  String get themePreviewCloseTooltip => 'Cerrar la vista previa';

  @override
  String get themePreviewSampleCaption => 'Muestra de colores';

  @override
  String get themePreviewPreviousScreen => 'Pantalla anterior';

  @override
  String get themePreviewNextScreen => 'Pantalla siguiente';

  @override
  String get themePreviewHideControls => 'Ocultar los controles';

  @override
  String get themePreviewShowControls => 'Mostrar los controles';

  @override
  String get themePreviewThumbnailSemantics =>
      'Miniatura de la lista de proyectos con el tema actual';

  @override
  String get themePreviewScreenSplash => 'Pantalla de arranque';

  @override
  String get themePreviewScreenProjects => 'Lista de proyectos';

  @override
  String get themePreviewScreenProjectDetail => 'Detalles del proyecto';

  @override
  String get themePreviewScreenCanvas => 'Modo lienzo';

  @override
  String get themePreviewScreenTimeline => 'Modo línea de tiempo';

  @override
  String get themePreviewScreenExport => 'Exportar la obra';

  @override
  String get themePreviewScreenSaves => 'Gestión de guardados';

  @override
  String get themePreviewScreenWorkDetail =>
      'Plaza de Obras: detalles de la obra';

  @override
  String get themePreviewScreenPost => 'Plaza de Obras: publicar una obra';

  @override
  String get themePreviewScreenAuthor => 'Obras del autor';

  @override
  String get themePreviewScreenNotifications => 'Notificaciones';

  @override
  String get themePreviewSampleProjectName => 'Mi primera animación';

  @override
  String get themePreviewSampleWorkTitle1 => 'Una promesa tras la lluvia';

  @override
  String get themePreviewSampleWorkTitle2 => 'Aventura al amanecer';

  @override
  String get themePreviewSampleWorkTitle3 => 'La última melodía';

  @override
  String get themePreviewSampleArtist => 'Artista de ejemplo';

  @override
  String get themePreviewSampleStudio => 'Estudio Asakaze';

  @override
  String get themePreviewSampleDescriptionLabel => 'Descripción';

  @override
  String get themePreviewSampleDescriptionHint => 'Añade una descripción';

  @override
  String get workspaceToolbarSizeLabel =>
      'Tamaño de los iconos de herramientas';

  @override
  String get pcLayoutAutoFoldTitle =>
      'Plegar automáticamente las ventanas de herramientas';

  @override
  String get pcLayoutAutoFoldHelp =>
      'Solo cuando las ventanas no caben ni reduciendo su altura, se pliegan temporalmente las que llevan más tiempo sin usarse. La que estás usando sigue abierta y las plegadas vuelven cuando hay espacio. Si lo desactivas, la columna solo se desplaza.';

  @override
  String get pcLayoutResetWorkspace => 'Restablecer espacio de trabajo';

  @override
  String get pcLayoutInstruction =>
      'Arrastra el borde de una ventana en la vista previa para cambiar su ancho o alto. Mantén pulsada el asa de arriba a la izquierda para moverla o intercambiarla con otra. Pellizca para ampliar.';

  @override
  String get brushNibWidthRatio => 'Ancho de la punta respecto a la altura';

  @override
  String get brushFoldEndTaper => 'Estrechamiento de la punta plegada';

  @override
  String get timelineSelectionScenes => 'Escenas';

  @override
  String get timelineSelectionClips => 'Clips multimedia';

  @override
  String get helpShowAllTopics => 'Mostrar todos los temas';

  @override
  String get transferExportFileFailed =>
      'No se pudo crear el archivo de transferencia.';

  @override
  String get transferImportFileFailed =>
      'No se pudo leer el archivo de transferencia.';

  @override
  String get transferImportInterrupted =>
      'La importación se interrumpió. Los elementos ya importados siguen disponibles.';

  @override
  String get transferImportStepSettings => 'Ajustes, temas y paletas';

  @override
  String get transferImportStepDeviceData =>
      'Preferencias del dispositivo y elementos guardados';

  @override
  String get transferImportStepProjects => 'Proyectos';

  @override
  String get transferImportCompletedSteps => 'Pasos completados';

  @override
  String get transferImportFailedStep =>
      'Paso interrumpido (es posible que se hayan aplicado algunos cambios)';

  @override
  String get transferImportPendingSteps => 'Pasos que no se iniciaron';

  @override
  String get communityChannelRefreshRetry =>
      'No se pudo actualizar la información del canal de YouTube. Inténtalo de nuevo.';

  @override
  String get timelineAutofillBatchCancelled => 'Relleno automático cancelado.';

  @override
  String timelineAutofillFailedFrames(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'No se pudo completar el relleno automático de $count fotogramas.',
      one: 'No se pudo completar el relleno automático de 1 fotograma.',
    );
    return '$_temp0';
  }

  @override
  String get timelineAutofillFileError =>
      'No se pudo acceder a algunos datos de los archivos.';

  @override
  String get timelineAutofillProcessingError =>
      'Se produjo un error al procesar el dibujo.';

  @override
  String get timelineAutofillBatchFailed =>
      'El relleno automático se detuvo por un error.';

  @override
  String get pcBinEmpty => 'Aún no hay materiales';

  @override
  String pcBinSceneFrames(int count) {
    return '$count fotogramas';
  }

  @override
  String get pcInspectorHint =>
      'Selecciona un material en la línea de tiempo para ajustar aquí su posición, tamaño, opacidad y más.';

  @override
  String get pcPaneInspector => 'Detalles';

  @override
  String get pcPaneProgram => 'Vista previa';

  @override
  String get pcTimelineZoomIn => 'Ampliar la línea de tiempo';

  @override
  String get pcTimelineZoomOut => 'Reducir la línea de tiempo';

  @override
  String get communityTagLockedMessage =>
      'Esta etiqueta está bloqueada. Solo el autor puede editarla.';

  @override
  String get communityTagEditPrompt => '¿Editar esta etiqueta?';

  @override
  String get communityTagSearchAction => 'Buscar esta etiqueta';

  @override
  String get communityTagDeleteConfirm => '¿Eliminar esta etiqueta?';

  @override
  String get communityTagLockAction => 'Bloquear';

  @override
  String get communityTagUnlockAction => 'Desbloquear';

  @override
  String get communityTagUnlockBeforeDelete =>
      'El autor debe desbloquear esta etiqueta para poder eliminarla.';

  @override
  String get settingsSupportTitle => 'Ayuda y contacto';

  @override
  String get settingsSupportEmailCopied => 'Dirección de correo copiada';

  @override
  String get settingsGroupGeneral => 'Aplicación';

  @override
  String get settingsGroupDrawing => 'Dibujo y entrada';

  @override
  String get settingsGroupAppearance => 'Aspecto y pantalla';

  @override
  String get settingsGroupDataSupport => 'Datos y asistencia';

  @override
  String get settingsSupportForm => 'Abrir el formulario de contacto';

  @override
  String get settingsSupportLinkFailed =>
      'No se pudo abrir el formulario de contacto.';

  @override
  String get settingsRateAppTitle => 'Valorar la aplicación';

  @override
  String get settingsRateAppSubtitle =>
      'Escribe una valoración o reseña en la tienda';

  @override
  String get settingsRateAppLinkFailed => 'No se pudo abrir la tienda.';

  @override
  String get canvasToolbarToggleTooltip =>
      'Mostrar u ocultar la barra de herramientas';

  @override
  String get canvasFrameStripToggleTooltip =>
      'Mostrar u ocultar la tira de fotogramas';

  @override
  String get canvasFirstPanelsHint =>
      'Elige el pincel con «Ajustes del pincel» y el color con el círculo de color de la barra inferior. Si no ves estos botones, desplaza la barra hacia un lado.';

  @override
  String get canvasEdgeDoubleTapHint =>
      'Toca dos veces el borde de la pantalla para ir al fotograma anterior o siguiente';

  @override
  String get canvasFirstPanelsHintPc =>
      'Los paneles de pincel y color están abiertos. Puedes mostrar u ocultar paneles desde el botón «Ajustes de diseño para PC» en la parte superior derecha.';

  @override
  String get windowHeightRecommendation =>
      'La altura de la ventana es inferior a 800 px, por lo que es posible que algunas partes de la pantalla se corten. Te recomendamos aumentar la altura de la ventana.';

  @override
  String get layerPanelToggleFolderTooltip => 'Expandir o contraer la carpeta';

  @override
  String get layerPanelShowLayerTooltip => 'Mostrar capa';

  @override
  String get layerPanelHideLayerTooltip => 'Ocultar capa';

  @override
  String get layerPanelMergeDownTooltip => 'Combinar con la capa inferior';

  @override
  String get timelineVideoTrackShowingFrames =>
      'Mostrando fotogramas del vídeo (toca para ver la forma de onda del sonido)';

  @override
  String get timelineVideoTrackShowingWaveform =>
      'Mostrando la forma de onda del sonido (toca para ver los fotogramas del vídeo)';

  @override
  String get timelineVideoSoundFollowsSpeed =>
      'Reproducir el sonido a la misma velocidad';

  @override
  String get timelineVideoSoundFollowsSpeedHint =>
      'Si se desactiva, el sonido se reproduce a velocidad normal desde el inicio del clip y solo cambia la velocidad de la imagen.';

  @override
  String get timelinePitchLabel => 'Tono (semitonos)';

  @override
  String get timelinePitchHint =>
      'Al cambiar la velocidad, el tono no cambia. Aquí puedes subir o bajar solo el tono. Ajustar a la velocidad da el tono que tendría una cinta a esa velocidad.';

  @override
  String get timelinePitchMatchSpeed => 'Ajustar a la velocidad';

  @override
  String get timelinePitchReset => 'Tono original';

  @override
  String get timelinePitchInputLabel => 'Escribir semitonos';

  @override
  String get timelinePitchInvalid =>
      'Introduce un número de -24 a +24 (se admiten decimales).';

  @override
  String get keyframeRetimeTitle => 'Velocidad de los fotogramas clave';

  @override
  String get keyframeRetimeHint =>
      'Cambia la separación de las claves del rango elegido según la velocidad. Sus valores y su suavizado no cambian, y las claves fuera del rango no se mueven.';

  @override
  String get keyframeRetimeFrom => 'Primera clave del rango';

  @override
  String get keyframeRetimeTo => 'Última clave del rango';

  @override
  String get keyframeRetimeClash =>
      'Con esta velocidad dos claves quedarían en el mismo fotograma, una pasaría a una clave posterior al rango o saldría del final de la escena.';

  @override
  String keyframeRetimePreview(String before, String after) {
    return 'Posiciones de las claves: $before → $after';
  }

  @override
  String get keyframePreviewGestureHint =>
      'Arrastra la vista previa para mover. Pellizca o gira con dos dedos para cambiar el tamaño o rotar.';

  @override
  String get settingsAccountDeletionTitle => 'Eliminar tu cuenta de NIARIM';

  @override
  String get accountDeletionConfirmTitle => '¿Eliminar tu cuenta?';

  @override
  String get accountDeletionConfirmBody =>
      'Al eliminar tu cuenta perderás el acceso a los ópalos, las misiones y la suscripción premium vinculados a ella. Esta acción no se puede deshacer. Tras confirmar, se abrirá la página del procedimiento en el sitio oficial.';

  @override
  String get accountDeletionConfirmButton => 'Eliminar cuenta';

  @override
  String get settingsAccountDeletionSubtitle =>
      'Continuar en el sitio web oficial';

  @override
  String get settingsAccountDeletionLinkFailed =>
      'No se pudo abrir la página de eliminación de la cuenta.';

  @override
  String get settingsCommerceDisclosure =>
      'Aviso legal (Ley de Transacciones Comerciales Específicas)';

  @override
  String get settingsCommerceDisclosureLinkFailed =>
      'No se pudo abrir la página del aviso legal.';

  @override
  String get communitySampleReportUnavailable =>
      'No se pueden denunciar las obras ni los autores de muestra.';

  @override
  String get communityReportAuthor => 'Denunciar esta cuenta';

  @override
  String get communityReportReason =>
      'Motivo de la denuncia (solo visible para moderación). Para una preocupación de seguridad infantil, empieza con [CSAE].';

  @override
  String get communityReportSend => 'Enviar denuncia';

  @override
  String get communityReportSent => 'Denuncia enviada al equipo de moderación';

  @override
  String get communityChildSafetyStandards =>
      'Consultar las normas de seguridad infantil';

  @override
  String get communityModerationSaved => 'Cambios guardados';

  @override
  String get communityModerationFailed =>
      'No se pudo completar la acción. Vuelve a intentarlo más tarde.';

  @override
  String get communityBlockAuthor => 'Bloquear esta cuenta';

  @override
  String get communityUnblockAuthor => 'Desbloquear esta cuenta';

  @override
  String get communityBlockPrivacyNotice =>
      'Mientras haya una sesión iniciada en la Plaza de Obras, ninguna de las dos cuentas verá las publicaciones de la otra. También se eliminará el seguimiento entre ambas cuentas, que no se recuperará al desbloquear. No se enviará ninguna notificación.';

  @override
  String get communityBlockedUsers => 'Cuentas bloqueadas';

  @override
  String get communityBlockedUsersEmpty => 'No has bloqueado ninguna cuenta.';

  @override
  String get canvasViewActions => 'Vista del lienzo';

  @override
  String get canvasViewZoomIn => 'Acercar';

  @override
  String get canvasViewZoomOut => 'Alejar';

  @override
  String get canvasViewActualPixels => 'Tamaño real';

  @override
  String get canvasViewRotateLeft => 'Girar a la izquierda';

  @override
  String get canvasViewRotateRight => 'Girar a la derecha';

  @override
  String get canvasViewResetRotation => 'Restablecer giro';

  @override
  String get canvasViewFlipHorizontal => 'Voltear la vista horizontalmente';

  @override
  String get canvasViewFlipVertical => 'Voltear la vista verticalmente';

  @override
  String get projectDetailShowPlaybackControls =>
      'Mostrar controles de reproducción';

  @override
  String get projectDetailHidePlaybackControls =>
      'Ocultar controles de reproducción';

  @override
  String get filterSaveSettings => 'Guardar estos ajustes';

  @override
  String get filterLoadSettings => 'Aplicar ajustes guardados';

  @override
  String get filterSettingsName => 'Nombre de los ajustes';

  @override
  String get filterSettingsEmpty =>
      'No hay ajustes guardados para este filtro.';

  @override
  String get filterSettingsSaved => 'Ajustes del filtro guardados';

  @override
  String get filterSettingsOverwriteTitle =>
      'Ya existen ajustes con este nombre';

  @override
  String filterSettingsOverwriteBody(String name) {
    return '«$name» ya está guardado. ¿Sobrescribirlo con los ajustes actuales? Se perderán los ajustes guardados antes.';
  }

  @override
  String get makingRecordProject => 'Grabar el proceso de este proyecto';

  @override
  String get makingRecordProjectHint =>
      'Desactivado por defecto. Al activarlo, se guardan solo las partes que cambian cada vez que dibujas, deshaces o rehaces. Usa el almacenamiento del dispositivo.';

  @override
  String get makingStartFrame => 'Fotograma inicial';

  @override
  String get makingPlay => 'Reproducir el proceso';

  @override
  String get makingTitle => 'Proceso';

  @override
  String get makingEmpty =>
      'No hay historial de este proceso. Activa la grabación en los detalles del proyecto y sigue editando.';

  @override
  String get makingEmptyRecordingOn =>
      'La grabación está activada. Al dibujar en el lienzo, el proceso se graba aquí.';

  @override
  String get makingLoadFailed => 'No se pudo cargar el historial del proceso';

  @override
  String get makingStorageLimit =>
      'Se alcanzó el límite de 2 GB. Se detuvo el registro automático; el historial existente se conserva.';

  @override
  String get makingExportLength => 'Duración del vídeo';

  @override
  String makingExportLengthOriginal(String duration) {
    return 'Duración original ($duration)';
  }

  @override
  String get makingExportSpeedOriginal => 'Velocidad original';

  @override
  String makingExportSpeedTimes(int times) {
    return 'Velocidad ×$times';
  }

  @override
  String makingExportLengthWithSpeed(String duration, String speed) {
    return '$duration (velocidad ×$speed aprox.)';
  }

  @override
  String get makingFormatWebm => 'WebM';

  @override
  String get makingExportLabel => 'Exportar el proceso';

  @override
  String get makingExportComplete => 'Vídeo del proceso exportado.';

  @override
  String get makingExportFailed => 'No se pudo exportar el vídeo.';

  @override
  String get makingDeleteHistory => 'Eliminar historial';

  @override
  String get makingDeleteHistoryConfirm =>
      '¿Eliminar todas las capturas y el historial de este proyecto? No se puede deshacer.';

  @override
  String get makingDeleteFailed => 'No se pudo eliminar el historial.';

  @override
  String get makingHistoryDeleted => 'Historial eliminado.';

  @override
  String makingFrameCounter(int current, int total) {
    return 'Captura $current / $total';
  }

  @override
  String get makingSkipToFirst => 'Ir a la primera captura';

  @override
  String get makingStepBack => 'Retroceder una captura';

  @override
  String get makingStepForward => 'Avanzar una captura';

  @override
  String get makingSkipToLast => 'Ir a la última captura';

  @override
  String get opalGiftPresentBox => 'Buzón de regalos';

  @override
  String opalGiftUnclaimedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count regalos por recibir',
      one: '$count regalo por recibir',
    );
    return '$_temp0';
  }

  @override
  String get opalGiftPresentEmpty => 'No hay regalos por recibir';

  @override
  String get opalGiftPresentEmptyHint =>
      'Aquí llegan los regalos del equipo de NIARIM. Los regalos cuyo plazo ha vencido no se muestran.';

  @override
  String get opalGiftClaim => 'Recibir';

  @override
  String get opalGiftClaimed => 'Recibido';

  @override
  String opalGiftClaimUntil(DateTime deadline) {
    final intl.DateFormat deadlineDateFormat = intl.DateFormat.yMMMd(
      localeName,
    ).add_jm();
    final String deadlineString = deadlineDateFormat.format(deadline);

    return 'Recíbelo antes del $deadlineString';
  }

  @override
  String opalGiftReceived(String amount) {
    return 'Has recibido $amount.';
  }

  @override
  String get opalGiftPresentExpired => 'El plazo de este regalo ha vencido.';

  @override
  String get opalGiftPresentEnded => 'Este regalo ya no se puede recibir.';

  @override
  String get opalGiftLoadFailed => 'No se pudieron cargar tus regalos.';

  @override
  String get opalGiftReload => 'Reintentar';

  @override
  String get opalGiftClaimFailed =>
      'No se pudo recibir. Comprueba tu conexión e inténtalo de nuevo.';

  @override
  String get opalGiftSignInRequired =>
      'Tu sesión de Google ha caducado. Vuelve a iniciar sesión.';

  @override
  String get opalCouponEnter => 'Introducir un código de cupón';

  @override
  String get opalCouponIntro =>
      'Introduce un código de cupón compartido en redes sociales u otros sitios para recibir ópalos.';

  @override
  String get opalCouponOfferTitle => '¿Tienes un código de cupón?';

  @override
  String get opalCouponOfferBody =>
      'Introduce tu código de cupón para recibir ópalos. También puedes introducirlo más tarde en la pantalla Ópalos y ventajas.';

  @override
  String get opalCouponField => 'Código de cupón';

  @override
  String get opalCouponFieldHint => 'Ejemplo: ABCD-2345-EFGH';

  @override
  String get opalCouponFieldHelper =>
      'No importan las mayúsculas, los espacios ni los guiones';

  @override
  String get opalCouponLater => 'Más tarde';

  @override
  String get opalCouponErrorFormat =>
      'Un código tiene de 4 a 32 letras y números. Comprueba lo que has escrito.';

  @override
  String get opalCouponErrorNotFound =>
      'No se encontró este código de cupón. Comprueba lo que has escrito.';

  @override
  String get opalCouponErrorEnded => 'Este cupón ya no se reparte.';

  @override
  String get opalCouponErrorExpired => 'Este cupón ha caducado.';

  @override
  String get opalCouponErrorNotYet =>
      'Este cupón aún no se puede usar. Introdúcelo cuando empiece el reparto.';

  @override
  String get opalCouponErrorLimit => 'Este cupón ha alcanzado su límite.';

  @override
  String get opalCouponErrorUsed => 'Esta cuenta ya ha usado este cupón.';

  @override
  String get opalCouponErrorNewOnly =>
      'Este cupón es solo para cuentas registradas recientemente.';

  @override
  String get opalCouponErrorNotEligible =>
      'Esta cuenta no puede usar este cupón.';

  @override
  String get opalCouponErrorRateLimited =>
      'Demasiados intentos. Espera alrededor de una hora y vuelve a intentarlo.';

  @override
  String get rewardUnlockHistoryPresent => 'Regalo';

  @override
  String get rewardUnlockHistoryCoupon => 'Cupón';

  @override
  String loginAdDoubleEarned(String amount) {
    return 'Has ganado $amount';
  }

  @override
  String loginAdDoubleOffer(String amount) {
    return 'Mira un anuncio y gana $amount más, el doble que un anuncio normal';
  }

  @override
  String loginAdDoubleRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hoy puedes ver $count anuncios más con recompensa doble',
      one: 'Hoy puedes ver $count anuncio más con recompensa doble',
    );
    return '$_temp0';
  }

  @override
  String get loginAdDoubleWatch => 'Ver anuncio';

  @override
  String get loginAdDoubleCheckAgain => 'Comprobar de nuevo';

  @override
  String get loginAdDoubleEnded =>
      'Los anuncios con recompensa doble han terminado. Vuelven cuando cobres tu próximo bono de acceso.';

  @override
  String get loginAdDoublePaused =>
      'Los anuncios con recompensa doble están en pausa temporalmente';

  @override
  String get loginAdDoubleOfferChanged =>
      'La recompensa del anuncio ha cambiado. Comprueba la nueva cantidad e inténtalo de nuevo.';

  @override
  String get rewardUnlockHistoryAdDouble => 'Anuncio con recompensa (doble)';

  @override
  String opalEarnedMission(String mission) {
    return 'Misión completada: $mission';
  }

  @override
  String opalEarnedPeriodicMission(String mission, String period) {
    String _temp0 = intl.Intl.selectLogic(period, {
      'day': 'diaria',
      'week': 'semanal',
      'other': 'mensual',
    });
    return 'Misión completada: $mission ($_temp0)';
  }

  @override
  String opalEarnedLoginMilestone(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Bono por $days días de acceso acumulados',
      one: 'Bono por $days día de acceso acumulado',
    );
    return '$_temp0';
  }

  @override
  String get opalEarnedLoginDaily => 'Bono de acceso';

  @override
  String opalEarnedPresent(String title) {
    return 'Regalo: $title';
  }

  @override
  String opalEarnedCoupon(String code) {
    return 'Cupón: $code';
  }

  @override
  String get filterSelectionTargetNote =>
      'El objetivo es la propia selección. Solo se muestran los filtros que le cambian la forma. Los que solo cambian los colores o dibujan en una capa nueva no afectan a una selección, así que están ocultos.';

  @override
  String get filterNotForSelection =>
      'Este filtro no se puede usar en la propia selección. Elige un filtro que le cambie la forma, como un desenfoque, una deformación o el arte de píxeles.';

  @override
  String get layerPanelMenuSelectionFromLayer =>
      'Crear selección desde la capa';

  @override
  String get privacyPolicyOnlineLink =>
      'Abrir la política de privacidad en línea';

  @override
  String get licenseTermsOnlineLink => 'Abrir las condiciones de uso en línea';

  @override
  String get unsavedChangesDiscard => 'Descartar y volver';

  @override
  String get paletteColorRemoved => 'Se eliminó el color de la paleta';

  @override
  String paletteColorSemantics(String hex) {
    return 'Color $hex. Toca para seleccionar, mantén pulsado para eliminar';
  }

  @override
  String get communityPlazaMenuTooltip => 'Menú';

  @override
  String get communityPlazaMenuSwitchAccount => 'Cambiar de cuenta';

  @override
  String get communityPlazaMenuAddAccount => 'Añadir cuenta';

  @override
  String get communityPlazaMenuInUse => 'En uso';

  @override
  String get communityPlazaMenuFreePlan => 'Plan gratuito';

  @override
  String get communityPlazaMenuPremiumPlan => 'Premium';

  @override
  String communityPlazaMenuTapToSwitch(String plan) {
    return '$plan · Toca para cambiar';
  }

  @override
  String get communityPlazaMenuSwitchNote =>
      'Al cambiar, tus publicaciones y ópalos también pasan a ser los de esa cuenta.';

  @override
  String communityPlazaMenuBalance(int amount) {
    return 'Saldo $amount';
  }

  @override
  String get communityPlazaMenuPremiumCheck =>
      'Consultar el estado del contrato';

  @override
  String get communityPlazaMenuMuteSettingsSub =>
      'Palabras, etiquetas y usuarios';

  @override
  String get autofillReferenceImageTitle => 'Dibujo de referencia';

  @override
  String get autofillReferenceImageHint =>
      'Carga un dibujo con fondo transparente y toca dónde está cada parte. La zona tocada se pinta con el color de esa parte y el nombre aparece junto a la imagen.';

  @override
  String get autofillReferenceImageLoad => 'Cargar dibujo de referencia';

  @override
  String get autofillReferenceImageChange => 'Cambiar dibujo de referencia';

  @override
  String get autofillReferenceImageRemove => 'Quitar dibujo de referencia';

  @override
  String get autofillReferenceTapTransparent => 'Toca una zona transparente';

  @override
  String get autofillReferenceZoomIn => 'Acercar';

  @override
  String get autofillReferenceZoomOut => 'Alejar';

  @override
  String get autofillReferencePan => 'Mover';

  @override
  String get autofillReferenceOpenColorScreen => 'Definir colores tocando';

  @override
  String get crossPlatformMissionTitle => 'Misión de enlace móvil × Windows';

  @override
  String get crossPlatformMissionGoal =>
      'Inicia sesión con la misma cuenta en la app móvil y en la app de Windows';

  @override
  String get crossPlatformMissionMobile => 'App móvil';

  @override
  String get crossPlatformMissionWindows => 'App de Windows';

  @override
  String get crossPlatformMissionUnavailable =>
      'No se pudo cargar la misión de enlace';
}
