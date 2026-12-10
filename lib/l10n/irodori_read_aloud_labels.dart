import 'package:flutter/widgets.dart';

/// Localized wording for the standalone Irodori editor. Kept separate from
/// generated app strings so the editor can evolve without hand-editing the
/// generated localization classes.
class IrodoriReadAloudLabels {
  const IrodoriReadAloudLabels._(this._values);

  final Map<String, String> _values;

  static const Map<String, String> _ja = {
    'drawerMenuTitle': '自動読み上げの編集',
    'editorTitle': '自動読み上げの編集',
    'editorIntro': 'キャラクターの声を登録・切り替えたり、Irodori-TTSの読み上げ方や生成の細かい設定を、作品を開かずにまとめて管理できます。ここで保存した設定はタイムラインの自動読み上げにも反映されます。',
    'charactersTitle': 'キャラクター・声の管理',
    'addCharacter': 'キャラクターを追加',
    'characterEmpty': 'キャラクターがまだ登録されていません。録音またはWAVの読み込みから声を登録してください。',
    'characterActive': '現在の読み上げに使用中',
    'characterInactive': 'タップして使用する声に切り替え',
    'renameCharacter': 'キャラクター名を変更',
    'deleteCharacter': 'キャラクターを削除',
    'deleteCharacterBody': '「{name}」を削除しますか？このキャラクターの音声プロフィールと保存している元音声も端末から削除されます。この操作は取り消せません。',
    'moreActions': 'キャラクターの操作',
    'speechOptionsTitle': '読み上げ設定',
    'saveSpeechOptions': '読み上げ設定を保存',
    'settingsSaved': '読み上げ設定を保存しました。',
    'unsavedChanges': '設定に未保存の変更があります。',
    'previewTitle': '試し読み',
    'previewTextLabel': '試聴する文章',
    'previewTextHint': 'ここに文章を入力します。',
    'previewButton': 'この設定で試聴',
    'previewStopButton': '再生を停止',
    'previewPreparing': '音声を準備しています…',
    'previewRequiresCharacter': '試聴するには、先にキャラクターを1人以上登録してください。',
    'previewDownloadNotice': 'Irodori-TTS v5の音声モデルを初回だけ端末にダウンロードします。準備後はオフラインで試聴・読み上げできます。',
    'continue': '続ける',
    'saving': '保存中…',
  };

  static const Map<String, String> _en = {
    'drawerMenuTitle': 'Read-aloud editor',
    'editorTitle': 'Read-aloud editor',
    'editorIntro': 'Create and switch character voices, then adjust Irodori-TTS speaking style and generation settings without opening a project. Saved settings are also used as the starting point for timeline read-aloud.',
    'charactersTitle': 'Characters and voices',
    'addCharacter': 'Add character',
    'characterEmpty': 'No characters have been added yet. Create a voice by recording or importing WAV files.',
    'characterActive': 'Currently selected for read-aloud',
    'characterInactive': 'Tap to use this voice',
    'characterSelected': 'Character voice selected.',
    'renameCharacter': 'Rename character',
    'deleteCharacter': 'Delete character',
    'deleteCharacterBody': 'Delete “{name}”? Its voice profile and any retained source recordings will also be removed from this device. This cannot be undone.',
    'moreActions': 'Character actions',
    'speechOptionsTitle': 'Read-aloud settings',
    'saveSpeechOptions': 'Save read-aloud settings',
    'settingsSaved': 'Read-aloud settings saved.',
    'unsavedChanges': 'You have unsaved setting changes.',
    'previewTitle': 'Audition',
    'previewTextLabel': 'Text to audition',
    'previewTextHint': 'Type a sentence to try.',
    'previewButton': 'Preview with these settings',
    'previewStopButton': 'Stop playback',
    'previewPreparing': 'Preparing audio…',
    'previewRequiresCharacter': 'Add at least one character before previewing.',
    'previewDownloadNotice': 'Irodori-TTS v5 needs to download its voice model to this device the first time. After setup, audition and read-aloud work offline.',
    'continue': 'Continue',
    'saving': 'Saving…',
  };

  static const Map<String, String> _es = {
    'drawerMenuTitle': 'Editor de lectura en voz alta',
    'editorTitle': 'Editor de lectura en voz alta',
    'editorIntro': 'Crea y cambia voces de personajes y ajusta la forma de hablar y la generación de Irodori-TTS sin abrir un proyecto. Los ajustes guardados también se usan al iniciar la lectura en la línea de tiempo.',
    'charactersTitle': 'Personajes y voces',
    'addCharacter': 'Añadir personaje',
    'characterEmpty': 'Todavía no hay personajes. Graba una voz o importa archivos WAV para crear uno.',
    'characterActive': 'Voz seleccionada para la lectura',
    'characterInactive': 'Toca para usar esta voz',
    'characterSelected': 'Se seleccionó la voz del personaje.',
    'renameCharacter': 'Cambiar nombre del personaje',
    'deleteCharacter': 'Eliminar personaje',
    'deleteCharacterBody': '¿Eliminar «{name}»? También se borrarán de este dispositivo su perfil de voz y las grabaciones originales conservadas. Esta acción no se puede deshacer.',
    'moreActions': 'Acciones del personaje',
    'speechOptionsTitle': 'Ajustes de lectura',
    'saveSpeechOptions': 'Guardar ajustes de lectura',
    'settingsSaved': 'Se guardaron los ajustes de lectura.',
    'unsavedChanges': 'Hay cambios de ajustes sin guardar.',
    'previewTitle': 'Prueba de voz',
    'previewTextLabel': 'Texto de prueba',
    'previewTextHint': 'Escribe una frase para probarla.',
    'previewButton': 'Escuchar con estos ajustes',
    'previewStopButton': 'Detener reproducción',
    'previewPreparing': 'Preparando el audio…',
    'previewRequiresCharacter': 'Añade al menos un personaje para poder escuchar la prueba.',
    'previewDownloadNotice': 'La primera vez se descargará el modelo de voz Irodori-TTS v5 en este dispositivo. Después podrás probar y generar voz sin conexión.',
    'continue': 'Continuar',
    'saving': 'Guardando…',
  };

  static const Map<String, String> _fr = {
    'drawerMenuTitle': 'Éditeur de lecture vocale',
    'editorTitle': 'Éditeur de lecture vocale',
    'editorIntro': 'Créez et sélectionnez les voix des personnages, puis réglez la manière de parler et la génération Irodori-TTS sans ouvrir de projet. Les réglages enregistrés servent aussi de valeurs initiales pour la lecture vocale dans la timeline.',
    'charactersTitle': 'Personnages et voix',
    'addCharacter': 'Ajouter un personnage',
    'characterEmpty': 'Aucun personnage pour le moment. Enregistrez une voix ou importez des fichiers WAV pour en créer un.',
    'characterActive': 'Voix actuellement utilisée',
    'characterInactive': 'Touchez pour utiliser cette voix',
    'characterSelected': 'La voix du personnage a été sélectionnée.',
    'renameCharacter': 'Renommer le personnage',
    'deleteCharacter': 'Supprimer le personnage',
    'deleteCharacterBody': 'Supprimer « {name} » ? Son profil vocal et les enregistrements sources conservés seront également supprimés de cet appareil. Cette action est irréversible.',
    'moreActions': 'Actions du personnage',
    'speechOptionsTitle': 'Réglages de lecture vocale',
    'saveSpeechOptions': 'Enregistrer les réglages',
    'settingsSaved': 'Les réglages de lecture vocale ont été enregistrés.',
    'unsavedChanges': 'Des modifications ne sont pas encore enregistrées.',
    'previewTitle': 'Écouter un aperçu',
    'previewTextLabel': 'Texte à écouter',
    'previewTextHint': 'Saisissez une phrase pour faire un essai.',
    'previewButton': 'Écouter avec ces réglages',
    'previewStopButton': 'Arrêter la lecture',
    'previewPreparing': 'Préparation de l’audio…',
    'previewRequiresCharacter': 'Ajoutez au moins un personnage avant de lancer l’aperçu.',
    'previewDownloadNotice': 'Le modèle vocal Irodori-TTS v5 sera téléchargé sur cet appareil lors de la première utilisation. Ensuite, l’aperçu et la lecture fonctionneront hors ligne.',
    'continue': 'Continuer',
    'saving': 'Enregistrement…',
  };

  static const Map<String, String> _ko = {
    'drawerMenuTitle': '자동 읽기 편집',
    'editorTitle': '자동 읽기 편집',
    'editorIntro': '작품을 열지 않고 캐릭터 음성을 만들고 전환하며 Irodori-TTS의 말투와 생성 설정을 조정할 수 있습니다. 저장한 설정은 타임라인의 자동 읽기에도 기본값으로 적용됩니다.',
    'charactersTitle': '캐릭터 및 음성 관리',
    'addCharacter': '캐릭터 추가',
    'characterEmpty': '등록된 캐릭터가 없습니다. 직접 녹음하거나 WAV 파일을 가져와 음성을 등록하세요.',
    'characterActive': '현재 읽기에 사용 중',
    'characterInactive': '탭하여 이 음성 사용',
    'characterSelected': '캐릭터 음성을 선택했습니다.',
    'renameCharacter': '캐릭터 이름 변경',
    'deleteCharacter': '캐릭터 삭제',
    'deleteCharacterBody': '“{name}”을(를) 삭제할까요? 이 캐릭터의 음성 프로필과 보관된 원본 녹음도 이 기기에서 삭제됩니다. 이 작업은 되돌릴 수 없습니다.',
    'moreActions': '캐릭터 작업',
    'speechOptionsTitle': '읽기 설정',
    'saveSpeechOptions': '읽기 설정 저장',
    'settingsSaved': '읽기 설정을 저장했습니다.',
    'unsavedChanges': '저장하지 않은 설정 변경 사항이 있습니다.',
    'previewTitle': '미리 듣기',
    'previewTextLabel': '미리 들을 문장',
    'previewTextHint': '시험할 문장을 입력하세요.',
    'previewButton': '현재 설정으로 미리 듣기',
    'previewStopButton': '재생 중지',
    'previewPreparing': '음성을 준비하는 중…',
    'previewRequiresCharacter': '미리 듣기 전에 캐릭터를 하나 이상 등록하세요.',
    'previewDownloadNotice': '처음 사용할 때 Irodori-TTS v5 음성 모델을 이 기기에 다운로드합니다. 준비가 끝나면 오프라인에서도 미리 듣고 읽을 수 있습니다.',
    'continue': '계속',
    'saving': '저장 중…',
  };

  static const Map<String, String> _zh = {
    'drawerMenuTitle': '自动朗读编辑器',
    'editorTitle': '自动朗读编辑器',
    'editorIntro': '无需打开作品，即可创建和切换角色声音，并调整 Irodori-TTS 的说话方式与生成设置。保存的设置也会作为时间轴自动朗读的默认值。',
    'charactersTitle': '角色与声音管理',
    'addCharacter': '添加角色',
    'characterEmpty': '尚未添加角色。请录音或导入 WAV 文件来创建声音。',
    'characterActive': '当前朗读使用的声音',
    'characterInactive': '点按以使用此声音',
    'characterSelected': '已选择角色声音。',
    'renameCharacter': '重命名角色',
    'deleteCharacter': '删除角色',
    'deleteCharacterBody': '确定删除“{name}”吗？此角色的声音配置及保留的原始录音也会从此设备中删除。此操作无法撤销。',
    'moreActions': '角色操作',
    'speechOptionsTitle': '朗读设置',
    'saveSpeechOptions': '保存朗读设置',
    'settingsSaved': '朗读设置已保存。',
    'unsavedChanges': '有尚未保存的设置更改。',
    'previewTitle': '试听',
    'previewTextLabel': '试听文本',
    'previewTextHint': '输入一句话进行试听。',
    'previewButton': '使用这些设置试听',
    'previewStopButton': '停止播放',
    'previewPreparing': '正在准备音频…',
    'previewRequiresCharacter': '请先添加至少一个角色，再进行试听。',
    'previewDownloadNotice': '首次使用时会将 Irodori-TTS v5 声音模型下载到此设备。准备完成后即可离线试听和朗读。',
    'continue': '继续',
    'saving': '正在保存…',
  };

  static const Map<String, String> _zhHant = {
    'drawerMenuTitle': '自動朗讀編輯器',
    'editorTitle': '自動朗讀編輯器',
    'editorIntro': '不必開啟作品，就能建立及切換角色聲音，並調整 Irodori-TTS 的說話方式與生成設定。儲存的設定也會作為時間軸自動朗讀的預設值。',
    'charactersTitle': '角色與聲音管理',
    'addCharacter': '新增角色',
    'characterEmpty': '尚未新增角色。請錄音或匯入 WAV 檔案來建立聲音。',
    'characterActive': '目前朗讀使用的聲音',
    'characterInactive': '點按以使用此聲音',
    'characterSelected': '已選取角色聲音。',
    'renameCharacter': '重新命名角色',
    'deleteCharacter': '刪除角色',
    'deleteCharacterBody': '確定要刪除「{name}」嗎？此角色的聲音設定檔及保留的原始錄音也會從此裝置刪除。這項操作無法復原。',
    'moreActions': '角色操作',
    'speechOptionsTitle': '朗讀設定',
    'saveSpeechOptions': '儲存朗讀設定',
    'settingsSaved': '朗讀設定已儲存。',
    'unsavedChanges': '有尚未儲存的設定變更。',
    'previewTitle': '試聽',
    'previewTextLabel': '試聽文字',
    'previewTextHint': '輸入一句話進行試聽。',
    'previewButton': '使用這些設定試聽',
    'previewStopButton': '停止播放',
    'previewPreparing': '正在準備音訊…',
    'previewRequiresCharacter': '請先新增至少一個角色，再進行試聽。',
    'previewDownloadNotice': '首次使用時會將 Irodori-TTS v5 聲音模型下載到此裝置。準備完成後即可離線試聽及朗讀。',
    'continue': '繼續',
    'saving': '正在儲存…',
  };

  factory IrodoriReadAloudLabels.of(BuildContext context) {
    final locale = Localizations.localeOf(context);
    final values = switch (locale.languageCode) {
      'ja' => _ja,
      'es' => _es,
      'fr' => _fr,
      'ko' => _ko,
      'zh' => locale.scriptCode == 'Hant' ||
              const {'TW', 'HK', 'MO'}.contains(locale.countryCode)
          ? _zhHant
          : _zh,
      _ => _en,
    };
    return IrodoriReadAloudLabels._(values);
  }

  String get drawerMenuTitle => _values['drawerMenuTitle']!;
  String get editorTitle => _values['editorTitle']!;
  String get editorIntro => _values['editorIntro']!;
  String get charactersTitle => _values['charactersTitle']!;
  String get addCharacter => _values['addCharacter']!;
  String get characterEmpty => _values['characterEmpty']!;
  String get characterActive => _values['characterActive']!;
  String get characterInactive => _values['characterInactive']!;
  String get characterSelected => _values['characterSelected']!;
  String get renameCharacter => _values['renameCharacter']!;
  String get deleteCharacter => _values['deleteCharacter']!;
  String deleteCharacterBody(String name) =>
      _values['deleteCharacterBody']!.replaceAll('{name}', name);
  String get moreActions => _values['moreActions']!;
  String get speechOptionsTitle => _values['speechOptionsTitle']!;
  String get saveSpeechOptions => _values['saveSpeechOptions']!;
  String get settingsSaved => _values['settingsSaved']!;
  String get unsavedChanges => _values['unsavedChanges']!;
  String get previewTitle => _values['previewTitle']!;
  String get previewTextLabel => _values['previewTextLabel']!;
  String get previewTextHint => _values['previewTextHint']!;
  String get previewButton => _values['previewButton']!;
  String get previewStopButton => _values['previewStopButton']!;
  String get previewPreparing => _values['previewPreparing']!;
  String get previewRequiresCharacter => _values['previewRequiresCharacter']!;
  String get previewDownloadNotice => _values['previewDownloadNotice']!;
  String get continueLabel => _values['continue']!;
  String get saving => _values['saving']!;
}
