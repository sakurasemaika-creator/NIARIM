class MaterialAsset {
  final String id;
  final String originalFileName;
  final MaterialType type;
  final int sizeBytes;
  final DateTime addedAt;
  final int? width;
  final int? height;
  final Duration? duration;

  const MaterialAsset({
    required this.id,
    required this.originalFileName,
    required this.type,
    required this.sizeBytes,
    required this.addedAt,
    this.width,
    this.height,
    this.duration,
  });

  String get extension => originalFileName.split('.').last.toLowerCase();

  /// The file name inside the project's Materials folder. The id and the
  /// original file name come from a received work's materials manifest
  /// as they are, so neither may carry a path into this name: an id of
  /// `../../x` (or an extension holding `/`) used to make every read,
  /// delete and re-share of the material follow that path out of the
  /// Materials folder, and a quote or space in it reached the FFmpeg
  /// command line. Names this app writes (`Material0001.mp3`) are
  /// unchanged.
  String get storageName {
    String plain(String value) =>
        value.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return '${plain(id)}.${plain(extension)}';
  }
}

enum MaterialType { image, audio, video }
