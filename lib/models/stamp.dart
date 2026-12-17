import 'asset_tags.dart';

/// ベタ塗りを有効にしたスタンプは、画像の形を描画色で塗る。
class Stamp {
  final String id;
  final String name;
  final String? imagePath;
  final bool isFavorite;
  final String? folderId;
  final bool rotation;
  final double density;

  /// Maximum sideways offset as a ratio of the stamp size (0–1).
  final double scatter;
  // スタンプ全体の不透明度（1〜100%）。画像自身のalphaへ乗算して描画する。
  // 旧データにはこのキーが存在しないため、fromJsonでは100を既定値にする。
  final int opacity;
  // ピクセルモード：ONの場合、このスタンプの
  // テクスチャをドット絵風（モザイク低解像度化＋色数削減）に加工してから
  // 描画する（procedural_texture.dartのgenerateBuiltInStampTexture参照）。
  final bool pixelMode;
  final bool flatFill;
  // 分類用の自由入力タグ。お気に入り・フォルダとは別軸で、1つの素材へ
  // 複数の観点（用途・雰囲気・案件名など）を付けて絞り込めるようにする。
  // 一覧画面の検索欄は「キーワード検索」と「タグ検索」を切り替えられる。
  final List<String> tags;

  const Stamp({
    required this.id,
    required this.name,
    this.imagePath,
    this.isFavorite = false,
    this.folderId,
    this.rotation = false,
    this.density = 1.0,
    this.scatter = 0.0,
    this.opacity = 100,
    this.pixelMode = false,
    this.flatFill = false,
    this.tags = const [],
  });

  Stamp copyWith({
    String? id,
    String? name,
    String? imagePath,
    bool? isFavorite,
    String? folderId,
    bool clearFolder = false,
    bool? rotation,
    double? density,
    double? scatter,
    int? opacity,
    bool? pixelMode,
    bool? flatFill,
    List<String>? tags,
  }) {
    return Stamp(
      id: id ?? this.id,
      name: name ?? this.name,
      imagePath: imagePath ?? this.imagePath,
      isFavorite: isFavorite ?? this.isFavorite,
      folderId: clearFolder ? null : (folderId ?? this.folderId),
      rotation: rotation ?? this.rotation,
      density: density ?? this.density,
      scatter: scatter ?? this.scatter,
      opacity: opacity ?? this.opacity,
      pixelMode: pixelMode ?? this.pixelMode,
      flatFill: flatFill ?? this.flatFill,
      tags: tags ?? this.tags,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'imagePath': imagePath,
    'isFavorite': isFavorite,
    'folderId': folderId,
    'rotation': rotation,
    'density': density,
    'scatter': scatter,
    'opacity': opacity,
    'pixelMode': pixelMode,
    if (flatFill) 'flatFill': true,
    'tags': tags,
  };

  static double _readScatter(Object? stored) {
    final value = stored is num ? stored.toDouble() : 0.0;
    // Early vegetation presets saved a percent although the editor used ratios.
    return (value > 1 ? value / 100 : value).clamp(0.0, 1.0);
  }

  /// A received stamp's density (the editor offers 0.1–5, a share card
  /// accepts up to 10): a non-finite value (1e999 in JSON reads as
  /// infinity, which then cannot be written back as JSON) or a value of
  /// another type is a damaged file, not a density to keep.
  static double _readDensity(Object? stored) {
    if (stored == null) return 1.0;
    if (stored is! num || !stored.isFinite) {
      throw const FormatException('Invalid stamp density');
    }
    return stored.toDouble().clamp(0.1, 10.0).toDouble();
  }

  static int _readOpacity(Object? stored) {
    if (stored == null) return 100;
    if (stored is! num || !stored.isFinite) {
      throw const FormatException('Invalid stamp opacity');
    }
    return stored.round().clamp(1, 100);
  }

  factory Stamp.fromJson(Map<String, dynamic> j) =>
      readAssetJson('Stamp', () => Stamp._fromJson(j));

  static Stamp _fromJson(Map<String, dynamic> j) => Stamp(
    id: j['id'] as String,
    name: j['name'] as String,
    imagePath: j['imagePath'] as String?,
    isFavorite: j['isFavorite'] as bool? ?? false,
    folderId: j['folderId'] as String?,
    rotation: j['rotation'] as bool? ?? false,
    density: _readDensity(j['density']),
    scatter: _readScatter(j['scatter']),
    opacity: _readOpacity(j['opacity']),
    pixelMode: j['pixelMode'] as bool? ?? false,
    flatFill: j['flatFill'] as bool? ?? false,
    tags: parseTags(j['tags']),
  );
}
