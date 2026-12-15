import 'audio_clip.dart';
import 'bone_rig.dart';
import 'camera_keyframe.dart';
import 'effect_filter_instance.dart';
import 'layer.dart';
import 'layer_group.dart';
import 'scene_stack.dart';
import 'timeline_marker.dart';
import 'video_track_display.dart';

class Scene {
  final String id;
  final int index;
  final List<Frame> frames;
  // ユーザーが変更したシーン名（シーン名変更ダイアログ）。
  // 未設定の場合はdisplayNameがindexから自動生成する。
  final String? name;
  // カメラのXY移動・拡大・回転キーフレーム。シーンごとに管理する。
  final List<CameraKeyframe> cameraKeyframes;
  // 演出フィルター。シーンごとに管理し、プレビュー再生・書き出し時のみ適用する非破壊編集。
  final List<EffectFilterInstance> effectFilters;
  // 音声トラックのクリップ。シーンごとに管理する（音声はレイヤーを持たない）。
  final List<AudioClip> audioClips;
  // 画像・動画・音源タイムライン行のカスタム名（素材種別ごとに複数行の
  // タイムライン行を追加/削除できる。行名はタップでユーザーがテキスト
  // 変更できる）。リストの長さ＝行数（最低1）。
  // 要素がnullの行は既定表示（種別名＋行番号）を使う。
  final List<String?> imageRowNames;
  final List<String?> videoRowNames;
  final List<String?> audioRowNames;
  final List<String?> textRowNames;

  /// What each video row shows in its clips (index = row). Rows past the
  /// end of the list show [VideoTrackDisplay.frames].
  final List<VideoTrackDisplay> videoRowDisplays;

  /// 重なり順（フレーム（イラスト）と素材の列の前後）とフレームのマスク。
  final SceneStack stack;
  // 複数レイヤーをまとめて1つのキーフレームで動かすグループ
  // （パーツ単位アニメーションの拡張）。シーンごとに管理する。
  final List<LayerGroup> groups;
  // タイムスタンプ（特定フレームへのワンタップ移動＋コメント）。シーンが
  // 「範囲」を単位にするのに対し、こちらは「瞬間」を指すためのもので、
  // 同じシーンの範囲内に複数打てる。
  final List<TimelineMarker> markers;
  // ボーン（パーツを関節で動かすリグ＋姿勢キー）。シーンごとに管理する。
  final BoneRig boneRig;

  const Scene({
    required this.id,
    required this.index,
    this.frames = const [],
    this.name,
    this.cameraKeyframes = const [],
    this.effectFilters = const [],
    this.audioClips = const [],
    this.imageRowNames = const [],
    this.videoRowNames = const [],
    this.audioRowNames = const [],
    this.textRowNames = const [],
    this.videoRowDisplays = const [],
    this.stack = const SceneStack(),
    this.groups = const [],
    this.markers = const [],
    this.boneRig = const BoneRig(),
  });

  String get displayName => name ?? 'Scene${index + 1}';

  /// What video row [row] shows in its clips.
  VideoTrackDisplay videoRowDisplayOf(int row) =>
      row >= 0 && row < videoRowDisplays.length
      ? videoRowDisplays[row]
      : VideoTrackDisplay.frames;

  Scene copyWith({
    String? id,
    int? index,
    List<Frame>? frames,
    Object? name = _sentinel,
    List<CameraKeyframe>? cameraKeyframes,
    List<EffectFilterInstance>? effectFilters,
    List<AudioClip>? audioClips,
    List<String?>? imageRowNames,
    List<String?>? videoRowNames,
    List<String?>? audioRowNames,
    List<String?>? textRowNames,
    List<VideoTrackDisplay>? videoRowDisplays,
    SceneStack? stack,
    List<LayerGroup>? groups,
    List<TimelineMarker>? markers,
    BoneRig? boneRig,
  }) {
    return Scene(
      id: id ?? this.id,
      index: index ?? this.index,
      frames: frames ?? this.frames,
      name: name == _sentinel ? this.name : name as String?,
      cameraKeyframes: cameraKeyframes ?? this.cameraKeyframes,
      effectFilters: effectFilters ?? this.effectFilters,
      audioClips: audioClips ?? this.audioClips,
      imageRowNames: imageRowNames ?? this.imageRowNames,
      videoRowNames: videoRowNames ?? this.videoRowNames,
      audioRowNames: audioRowNames ?? this.audioRowNames,
      textRowNames: textRowNames ?? this.textRowNames,
      videoRowDisplays: videoRowDisplays ?? this.videoRowDisplays,
      stack: stack ?? this.stack,
      groups: groups ?? this.groups,
      markers: markers ?? this.markers,
      boneRig: boneRig ?? this.boneRig,
    );
  }
}

const Object _sentinel = Object();

final Expando<Object> _frameIdentities = Expando('frame identity');

/// The index of the frame whose drawing shows at [index]: [index] itself, or
/// for a held cell the drawing it holds (the nearest earlier frame that is
/// not held). The first frame is never held.
int drawnFrameIndexIn(List<Frame> frames, int index) {
  if (index <= 0 || index >= frames.length) return index;
  var drawn = index;
  while (drawn > 0 && frames[drawn].held) {
    drawn--;
  }
  return drawn;
}

/// How many cells the drawing of the frame at [index] lasts: the frame and
/// the held cells right after it (at least 1).
int holdLengthIn(List<Frame> frames, int index) {
  if (index < 0 || index >= frames.length) return 1;
  final drawn = drawnFrameIndexIn(frames, index);
  var end = drawn + 1;
  while (end < frames.length && frames[end].held) {
    end++;
  }
  return end - drawn;
}

class Frame {
  final int index;
  final List<Layer> layers;

  /// A held cell (保持セル): a time slot that shows the drawing of the frame
  /// before it ([drawnFrameIndexIn]) for one more cell. It keeps no drawing
  /// of its own; [layers] only holds the range layers (common layers,
  /// timeline materials, watermarks) placed at this cell. The frame before a
  /// run of held cells sets the drawing's 保持セル数 ([holdLengthIn]).
  final bool held;

  /// Where this frame puts common layers kept in other frames, counted from
  /// the top (a layer not listed uses its [Layer.commonSlot]). Set when the
  /// layer is moved in this frame.
  final Map<String, int> commonSlots;

  /// Common layers taken out of this frame only ("delete from this frame"):
  /// they still show in the other frames of their range.
  final Set<String> hiddenCommon;

  const Frame({
    required this.index,
    this.layers = const [],
    this.held = false,
    this.commonSlots = const {},
    this.hiddenCommon = const {},
  });

  /// Which frame this is while the work is open. [copyWith] keeps it, so it
  /// follows the frame when frames are inserted, removed or reordered (and
  /// when its layers change); a frame made with the constructor (a new or a
  /// duplicated frame, a frame read from a file) has its own. Not saved.
  Object get identity => _frameIdentities[this] ??= Object();

  Frame copyWith({
    int? index,
    List<Layer>? layers,
    bool? held,
    Map<String, int>? commonSlots,
    Set<String>? hiddenCommon,
  }) {
    final copy = Frame(
      index: index ?? this.index,
      layers: layers ?? this.layers,
      held: held ?? this.held,
      commonSlots: commonSlots ?? this.commonSlots,
      hiddenCommon: hiddenCommon ?? this.hiddenCommon,
    );
    _frameIdentities[copy] = identity;
    return copy;
  }
}

/// How changing a drawing's 保持セル数 treats the frames after it.
enum FrameHoldChange {
  /// Moves the frames after it later (or earlier): the scene gets longer
  /// (shorter).
  shift,

  /// Overwrites the frames after it (or leaves empty frames when holding
  /// it shorter): the scene keeps its length.
  overwrite,
}
