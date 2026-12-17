import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color, Offset, TextAlign;

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:image/image.dart' as thumbnail_image;

import '../models/audio_clip.dart';
import '../models/autofill_preset.dart';
import '../models/video_track_display.dart';
import '../services/app_directories.dart';
import 'clip_speed.dart';
import '../models/camera_keyframe.dart';
import '../models/custom_scatter_settings.dart';
import '../models/effect_filter_instance.dart';
import '../models/layer.dart';
import '../models/bone_rig.dart';
import '../models/layer_group.dart';
import '../models/layer_keyframe.dart';
import '../models/layer_crop.dart';
import '../models/layer_mask.dart';
import '../models/layer_region_edit.dart';
import '../models/pixel_color_mode.dart';
import '../models/project.dart';
import '../models/timeline_marker.dart';
import '../models/scene.dart';
import '../models/smart_autofill.dart';
import '../models/scene_stack.dart';
import '../models/text_object.dart';
import 'filter_engine.dart' show EffectFilterType;
import 'tile_manager.dart';
import 'archive_security.dart';
import 'same_bytes.dart';
import '../utils/app_error_reporter.dart';
import '../utils/portable_file_name.dart';
import '../utils/share_metadata_strip.dart';

/// .niapro ファイルの保存・読み込み。
/// 形式：ZIP アーカイブ
///   manifest.json
///   Scene/Scene0001/frames.json
///   Scene/Scene0001/tiles/Layer0001_0,0.bin
class NiaproSerializer {
  static const String _manifestFile = 'manifest.json';
  static const String _framesFile = 'frames.json';
  static const String _tilesDir = 'tiles'; // 旧形式（Scene毎重複保存）の読み込み互換用
  static const String _rootTilesDir = 'Tiles'; // 新形式：プロジェクト全体で1箇所のみ保存
  static const String _materialsArchiveDir = 'Materials'; // 同梱素材（.niashareのみ）
  static const String _fontsArchiveDir = 'Fonts'; // 同梱フォント（.niashareのみ）

  /// 同梱の自動塗り設定（.niashareで「自動塗り設定を含める」を選んだときだけ）。
  static const String autofillPresetsEntry = 'Autofill/presets.json';

  // アプリの.niaproフォーマットバージョン（内部データManifest）。
  // manifest.jsonへ書き込み、読み込み時は_migrateManifestJson()で過去バージョンとの
  // 差異を吸収する拡張点として使う。現在はv1.0.0のみが存在するため実際の変換処理は
  // まだ発生しないが、将来フォーマットが変わった際にここへ分岐を追加する。
  static const String currentAppVersion = '1.0.0';

  /// A tile key is the tile's column and row ("x,y").
  static final RegExp _tileKeyPattern = RegExp(r'^-?\d+,-?\d+$');

  /// Numbers in the manifest that this app never writes outside these ranges.
  /// A damaged file with fps 0 opened, then playing it divided by zero.
  static const int _maxFps = 240;
  static const int _maxExportEdge = 16384;

  /// The longest duration the app itself keeps (the frame-count sync
  /// clamps to this; the creation UI offers at most 7200). A received
  /// manifest past it is damaged, and keeping it would carry a value no
  /// later step expects into display and re-saving.
  static const int _maxDurationSeconds = 1 << 30;

  /// The widest drawing-area scale the settings offer (1.0–10.0). Past
  /// it, `exportWidth * scale` saturates or throws when rounded.
  static const double _maxDrawingAreaScale = 10.0;

  /// The widest drawing edge the app itself can create: the creation
  /// UI's largest export edge (1920) at the widest scale (10). The
  /// export edge and the scale are each capped above, but their
  /// product was not: a received manifest with a 16384 export edge at
  /// scale 10 named a 163840px drawing canvas, and opening it asked
  /// for whole-canvas buffers of that size.
  static const int _maxDrawingEdge = 1920 * 10;

  /// セマンティックバージョン文字列（例："1.2.3"）を比較する。
  /// aがbより新しければ正、古ければ負、同じなら0を返す。パースできない
  /// 部分（不正・破損データ）は0として扱い、例外を投げず安全に処理する。
  static int _compareVersions(String a, String b) {
    final pa = a.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    final pb = b.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (int i = 0; i < len; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va - vb;
    }
    return 0;
  }

  /// [json]（manifest.json由来）のappVersionを確認し、旧バージョン形式との差異を
  /// 現行フォーマットへ変換する（AppVersionによる将来バージョンの
  /// 自動変換に対応するための仕組み）。
  ///
  /// 将来フォーマットを変更する際は、下の「旧バージョン」分岐へ
  /// `if (_compareVersions(version, 'X.Y.Z') < 0) { json = ...; }` の形で
  /// 変換ステップを追加していく（バージョンが上がるごとに積み上げる）。
  /// 現時点ではv1.0.0のみが存在し、これより古いバージョンは存在しないため
  /// 実際の変換ステップはまだ無いが、バージョン比較・ログ出力の基盤は
  /// 今回整備した。
  static Map<String, dynamic> _migrateManifestJson(Map<String, dynamic> json) {
    final version = json['appVersion'] as String? ?? '1.0.0';
    if (version == currentAppVersion) return json;

    final cmp = _compareVersions(version, currentAppVersion);
    if (cmp < 0) {
      // 保存時のバージョンが現行より古い：ここに将来、バージョンごとの
      // 変換ステップを追加していく。現状は変換対象がないためフィールド構成は
      // そのまま引き継ぐ（欠落フィールドは各_deserialize*側の`??`デフォルトで
      // 補完される）。
      debugPrint(
        '[NiaproSerializer] 旧バージョン($version)のプロジェクトを読み込みました'
        '（現行:$currentAppVersion）。既知の変換ステップはありません。',
      );
    } else if (cmp > 0) {
      // 保存時のバージョンが現行より新しい：このアプリより新しいバージョンで
      // 保存されたファイルを開こうとしている（アプリの更新忘れ等）。未知の
      // 追加フィールドはJSONデコード時に単に無視されるため致命的ではないが、
      // 診断用にログへ残す。
      debugPrint(
        '[NiaproSerializer] 現行より新しいバージョン($version)のプロジェクトです'
        '（現行:$currentAppVersion）。アプリの更新が必要な可能性があります。',
      );
    }
    return json;
  }

  // ─── 保存 ─────────────────────────────────────────────────────────────

  /// プロジェクトを保存する。既存の.niaproがある場合は差分保存（変更されたタイルのみ
  /// 再書き込みし、未変更タイルは前回保存分をそのまま引き継ぐ）差分保存を行う。
  static final Map<String, Future<void>> _pendingSaves = {};

  /// [updatedAt]を渡すと、マニフェストの最終保存の日時をその値にする
  /// （渡さなければ今。作品を変えずに書くだけの保存〔ゴミ箱へ移す前〕で、
  /// 並び順に使う日時を変えないため）。
  /// [rewrite] rebuilds a damaged archive without reusing any old entries.
  ///
  /// [keepStoredTiles] writes the project and its scenes and keeps every
  /// picture tile of the existing file as it is (for a work whose tiles were
  /// not read since it was listed, see [loadFromBytes]); [tileManager] is not
  /// read then.
  static Future<File> save({
    required Project project,
    required List<Scene> scenes,
    required TileManager tileManager,
    DateTime? updatedAt,
    bool rewrite = false,
    bool keepStoredTiles = false,
  }) {
    return _queueSave(project.id, () async {
      final dir = await _projectDir(project.id);
      final filePath = '${dir.path}/${project.id}.niapro';
      return !rewrite && File(filePath).existsSync()
          ? _writeArchiveDiff(
              filePath,
              project,
              scenes,
              tileManager,
              updatedAt: updatedAt,
              keepStoredTiles: keepStoredTiles,
            )
          : _writeArchive(
              filePath,
              project,
              scenes,
              tileManager,
              clearDirty: true,
              updatedAt: updatedAt,
            );
    });
  }

  /// 始まっている・並んでいる保存がすべて終わるまで待つ（全データを削除する
  /// 前。削除の後に書き終わると、消した作品のファイルが戻る）。
  static Future<void> settlePendingSaves() async {
    while (_pendingSaves.isNotEmpty) {
      await Future.wait(List.of(_pendingSaves.values));
    }
  }

  static Future<T> _queueSave<T>(String projectId, Future<T> Function() write) {
    final previous = _pendingSaves[projectId] ?? Future<void>.value();
    final result = previous.then((_) => write());
    final settled = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _pendingSaves[projectId] = settled;
    return result.whenComplete(() {
      if (identical(_pendingSaves[projectId], settled)) {
        _pendingSaves.remove(projectId);
      }
    });
  }

  /// Change only folder membership, including for projects in the trash.
  /// Keep every other manifest field and archive entry, including unknown ones.
  /// Use the same queue and atomic replacement as regular project saves.
  static Future<void> saveFolderMembership({
    required String projectId,
    required String? folderId,
    bool shared = false,
  }) => _saveManifestFields(projectId, {
    shared ? 'sharedFolderId' : 'folderId': folderId,
  });

  /// お気に入りの印だけを変える（[saveFolderMembership]と同じ書き方）。
  /// お気に入りは作品の変更ではないので、最終保存の日時（ホームの「更新日時」の
  /// 並び・プロジェクト詳細の「最終保存」）も作品の中身もそのまま残す。
  static Future<void> saveFavorite({
    required String projectId,
    required bool isFavorite,
  }) => _saveManifestFields(projectId, {'isFavorite': isFavorite});

  static Future<void> _saveManifestFields(
    String projectId,
    Map<String, Object?> fields,
  ) => _queueSave(projectId, () async {
    final dir = await _projectDir(projectId);
    final path = '${dir.path}/$projectId.niapro';
    final source = File(path);
    final archive = ArchiveSecurity.decodeZip(
      await source.readAsBytes(),
      limits: ArchiveLimits.ownWork,
    );
    final manifest = archive.findFile(_manifestFile);
    if (manifest == null) {
      throw const FormatException('Missing project manifest');
    }
    final json =
        jsonDecode(utf8.decode(manifest.content as List<int>))
            as Map<String, dynamic>;
    if (json['id'] != projectId) {
      throw const FormatException('Project ID mismatch');
    }
    json.addAll(fields);
    _writeArchiveAtomically(path, (encoder) {
      for (final entry in archive.files) {
        // Every entry, the rewritten manifest too, keeps the date it had.
        final stored = _storedModTime(entry);
        encoder.addArchiveFile(
          entry.name == _manifestFile
              ? (ArchiveFile(_manifestFile, 0, utf8.encode(jsonEncode(json)))
                  ..lastModTime = stored)
              : (entry..lastModTime = stored),
        );
      }
    });
  });

  /// The date a read zip entry was stored with, in the form the zip encoder
  /// writes ([ArchiveFile.lastModTime] as seconds since 1970, local time).
  /// Reading a zip leaves the date in that field as the zip stores it (the
  /// DOS date and time packed into one number), and the encoder reads the
  /// field as seconds: an entry copied as it was got a date years away, so a
  /// rewrite that only changed a manifest field changed every entry's date.
  /// A stored value that is not a date (some writers leave it zero) becomes
  /// 1980-01-01, the first date a zip can hold.
  static int _storedModTime(ArchiveFile entry) {
    final date = (entry.lastModTime >> 16) & 0xffff;
    final time = entry.lastModTime & 0xffff;
    final month = (date >> 5) & 0x0f;
    final day = date & 0x1f;
    final hour = time >> 11;
    final minute = (time >> 5) & 0x3f;
    final second = (time & 0x1f) * 2;
    final valid =
        month >= 1 &&
        month <= 12 &&
        day >= 1 &&
        hour < 24 &&
        minute < 60 &&
        second < 60;
    final stored = valid
        ? DateTime((date >> 9) + 1980, month, day, hour, minute, second)
        : DateTime(1980);
    return stored.millisecondsSinceEpoch ~/ 1000;
  }

  /// テスト・明示的な書き出し先向けに、通常の.niaproと同じ内容を指定パスへ保存する。
  /// path_providerを経由しないため、serializerの実round-tripを独立して検証できる。
  static Future<File> saveToPath({
    required String filePath,
    required Project project,
    required List<Scene> scenes,
    required TileManager tileManager,
  }) async {
    return _writeArchive(filePath, project, scenes, tileManager);
  }

  /// .niashare として保存する（内容は.niaproと同一形式、拡張子のみ異なる）。
  /// 共有用ファイル。受信側で複製して通常プロジェクトとして追加する。
  ///
  /// [materialFiles]・[materialsManifest] を渡すと、選択した種類の素材の実ファイルを
  /// Materials/ として同梱する（共有時の素材同梱チェックボックス）。
  /// 画像・動画レイヤーはピクセルタイルへラスタライズ済みのため同梱がなくても表示は
  /// 崩れないが、音声はMaterialService経由でファイルを都度再生するため、同梱しないと
  /// 受信側で「不足素材」となり再生できない。
  static Future<File> saveShare({
    required Project project,
    required List<Scene> scenes,
    required TileManager tileManager,
    String? outputDir,
    Map<String, Uint8List>? materialFiles,
    String? materialsManifest,
    Map<String, Uint8List>? fontFiles,
    String? fontsManifest,
    List<AutofillPreset>? autofillPresets,
  }) async {
    final dir = outputDir ?? (await _projectDir(project.id)).path;
    final safeName = portableFileStem(project.name, fallback: 'niarim');
    final filePath = '$dir/$safeName.niashare';
    // The cover file itself is not in the share, and its path on this
    // device (which can carry the Windows user name) means nothing on
    // the receiving device, whose import discards it. Do not hand it
    // over in the manifest.
    return _writeArchive(
      filePath,
      project.copyWith(thumbnailPath: null),
      scenes,
      tileManager,
      materialFiles: materialFiles,
      materialsManifest: materialsManifest,
      fontFiles: fontFiles,
      fontsManifest: fontsManifest,
      autofillPresets: autofillPresets,
    );
  }

  static String? encodeFontNames(Map<String, String> names) => names.isEmpty
      ? null
      : jsonEncode([
          for (final entry in names.entries)
            {'id': entry.key, 'displayName': entry.value},
        ]);

  /// 名前だけを記録した共有と、フォントを同梱していた旧版の両方を読む。
  static Map<String, String> fontNames(String? manifest) {
    if (manifest == null) return const {};
    try {
      final entries = jsonDecode(manifest);
      if (entries is! List) return const {};
      return {
        for (final entry in entries)
          if (entry case {
            'id': final String id,
            'displayName': final String name,
          } when name.trim().isNotEmpty)
            id: name,
      };
    } on FormatException {
      return const {};
    }
  }

  /// 旧共有の作品データ・同梱素材を保ち、フォント領域は名前だけで作り直す。
  /// 同梱素材の個人メタデータ（EXIFの位置情報等）もここで落とす：この
  /// 関数を通るのは保存済み共有の再共有で、旧版が作ったファイルや
  /// 受け取ったファイルの素材は未除去のまま入っていることがある。
  /// どちらも不要なら元のファイルをそのまま共有できる（null）。
  static Future<Uint8List?> withoutBundledFontFiles(File source) async {
    final archive = ArchiveSecurity.decodeZip(
      await source.readAsBytes(),
      limits: ArchiveLimits.ownWork,
    );
    const manifestPath = '$_fontsArchiveDir/fonts.json';
    final originalManifest = archive.findFile(manifestPath);
    final names = fontNames(
      originalManifest == null
          ? null
          : utf8.decode(
              originalManifest.content as List<int>,
              allowMalformed: true,
            ),
    );
    final encodedNames = encodeFontNames(names);
    final fontEntries = archive.files.where(
      (file) =>
          file.name.replaceAll('\\', '/').startsWith('$_fontsArchiveDir/'),
    );
    final fontsAlreadyNamesOnly =
        fontEntries.isEmpty ||
        (fontEntries.length == 1 &&
            originalManifest != null &&
            utf8.decode(
                  originalManifest.content as List<int>,
                  allowMalformed: true,
                ) ==
                encodedNames);
    // Bundled materials with personal metadata stripped, keyed by
    // archive entry name; only entries that actually change.
    final strippedMaterials = <String, Uint8List>{};
    for (final entry in archive.files) {
      final name = entry.name.replaceAll('\\', '/');
      if (!name.startsWith('$_materialsArchiveDir/') ||
          name == '$_materialsArchiveDir/materials.json' ||
          !entry.isFile) {
        continue;
      }
      final original = Uint8List.fromList(entry.content as List<int>);
      final stripped = stripShareMetadata(original);
      // MP4-family stripping keeps the length (free boxes), so this
      // compares content, not size.
      if (!sameBytes(stripped, original)) {
        strippedMaterials[entry.name] = stripped;
      }
    }
    if (fontsAlreadyNamesOnly && strippedMaterials.isEmpty) {
      return null;
    }
    final cleaned = Archive();
    for (final entry in archive.files) {
      if (entry.name.replaceAll('\\', '/').startsWith('$_fontsArchiveDir/')) {
        continue;
      }
      final stripped = strippedMaterials[entry.name];
      if (stripped != null) {
        cleaned.addFile(
          ArchiveFile(entry.name, stripped.length, stripped)
            ..lastModTime = _storedModTime(entry),
        );
      } else if (entry.name.replaceAll('\\', '/') ==
              '$_materialsArchiveDir/materials.json' &&
          strippedMaterials.isNotEmpty) {
        cleaned.addFile(
          ArchiveFile(
            entry.name,
            0,
            utf8.encode(_materialsManifestWithSizes(entry, strippedMaterials)),
          )..lastModTime = _storedModTime(entry),
        );
      } else {
        cleaned.addFile(entry..lastModTime = _storedModTime(entry));
      }
    }
    if (encodedNames != null) {
      final bytes = utf8.encode(encodedNames);
      cleaned.addFile(ArchiveFile(manifestPath, bytes.length, bytes));
    }
    // The rewritten share is received elsewhere as a work.
    final limits = ArchiveLimits.receivedWork;
    ArchiveSecurity.validateExport(cleaned, limits: limits);
    final bytes = Uint8List.fromList(ZipEncoder().encode(cleaned)!);
    ArchiveSecurity.validateFileSize(bytes.length, limits: limits);
    return bytes;
  }

  /// The bundled-materials manifest with `sizeBytes` corrected to the
  /// stripped files actually written. An unreadable manifest is kept
  /// as it was; the sizes are a deduplication hint, not load-bearing.
  static String _materialsManifestWithSizes(
    ArchiveFile manifest,
    Map<String, Uint8List> strippedMaterials,
  ) {
    final text = utf8.decode(
      manifest.content as List<int>,
      allowMalformed: true,
    );
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      final materials = json['materials'];
      if (materials is List) {
        for (final material in materials) {
          if (material is! Map<String, dynamic>) continue;
          final id = material['id'];
          final originalFileName = material['originalFileName'];
          if (id is! String || originalFileName is! String) continue;
          final extension = originalFileName.split('.').last.toLowerCase();
          final stripped =
              strippedMaterials['$_materialsArchiveDir/$id.$extension'];
          if (stripped != null) material['sizeBytes'] = stripped.length;
        }
      }
      return jsonEncode(json);
    } on FormatException {
      return text;
    }
  }

  /// .niashare を読み込む（.niaproと同一形式なので load() をそのまま利用できる）。
  static Future<NiaproData> loadShare(String filePath) =>
      load(filePath, limits: ArchiveLimits.receivedWork, storeTiles: true);

  /// .niashareに同梱された素材ファイルを、新規プロジェクトのMaterials/フォルダへ
  /// 書き出す（共有時の素材同梱）。同梱がない場合は何もしない。
  static Future<void> restoreBundledMaterials(
    String projectId,
    NiaproData data,
  ) async {
    if (data.materialFiles.isEmpty && data.materialsManifest == null) return;
    final dir = await _projectDir(projectId);
    final materialsDir = Directory('${dir.path}/Materials');
    if (!materialsDir.existsSync()) materialsDir.createSync(recursive: true);
    for (final entry in data.materialFiles.entries) {
      // A plain file name only: the key is a received archive's entry
      // name, and a separator or colon in it would write into a
      // subfolder, a Windows alternate stream or out of Materials/.
      // What this app bundles is a storage name (Material0001.mp3).
      if (entry.key.isEmpty ||
          entry.key == '.' ||
          entry.key == '..' ||
          entry.key.contains(RegExp(r'[/\\:\x00-\x1f]'))) {
        throw FileSystemException(
          'Invalid bundled material file name',
          entry.key,
        );
      }
      await File('${materialsDir.path}/${entry.key}').writeAsBytes(entry.value);
    }
    if (data.materialsManifest != null) {
      await File(
        '${materialsDir.path}/materials.json',
      ).writeAsString(data.materialsManifest!);
    }
  }

  /// .niashareに同梱されたフォントのメタデータ・実データ一覧を取得する
  /// （プロジェクト共有時の「フォントを含める」）。実際の登録
  /// （FontLoaderへの読み込み・一覧への追加）はFontServiceが行うため、
  /// engine層であるここではアーカイブのパースのみ行う。
  static List<
    ({
      String id,
      String displayName,
      String fileName,
      Uint8List bytes,
      String? licenseNotice,
    })
  >
  bundledFonts(NiaproData data) {
    if (data.fontsManifest == null) return const [];
    final list = jsonDecode(data.fontsManifest!) as List<dynamic>;
    final result =
        <
          ({
            String id,
            String displayName,
            String fileName,
            Uint8List bytes,
            String? licenseNotice,
          })
        >[];
    for (final e in list) {
      final map = e as Map<String, dynamic>;
      final fileName = map['fileName'] as String?;
      final bytes = fileName != null ? data.fontFiles[fileName] : null;
      if (fileName == null || bytes == null) continue;
      final notice = data.fontFiles['$fileName.license.txt'];
      result.add((
        id: map['id'] as String,
        displayName: map['displayName'] as String,
        fileName: fileName,
        bytes: bytes,
        licenseNotice: notice != null && notice.length <= 66 * 1024
            ? utf8.decode(notice, allowMalformed: true)
            : null,
      ));
    }
    return result;
  }

  // ─── 自動保存（クラッシュ復元専用・最大3件固定） ────────────────────

  static Future<String> _autosaveDir(String projectId) async {
    final dir = await _projectDir(projectId);
    final autosaveDir = Directory('${dir.path}/autosave');
    if (!autosaveDir.existsSync()) autosaveDir.createSync(recursive: true);
    return autosaveDir.path;
  }

  static Future<File> saveAutosave({
    required Project project,
    required List<Scene> scenes,
    required TileManager tileManager,
    required int slotIndex,
  }) => saveAutosaveFrom(
    project: project,
    scenes: scenes,
    tileManager: tileManager,
    slotIndex: slotIndex,
    base: null,
  );

  /// The automatic save of an open work, written from [base] (the work's
  /// last automatic save of this session, or its work file; null for none):
  /// the tiles not changed since [base] are copied from it as stored, the
  /// others are compressed anew. Without a readable [base] every tile is
  /// written. Compressing every tile of a large work took seconds on the
  /// screen's thread and stopped the pen each time the drawing paused.
  ///
  /// Queued with the work file's saves: a save of the work file between
  /// reading [base] and writing would leave the changed tiles counted from a
  /// different file.
  static Future<File> saveAutosaveFrom({
    required Project project,
    required List<Scene> scenes,
    required TileManager tileManager,
    required int slotIndex,
    required AutosaveBase? base,
  }) => _queueSave(project.id, () async {
    final dir = await _autosaveDir(project.id);
    final path = '$dir/slot_$slotIndex.niapro';
    final baseSlot = base?.slotIndex;
    final basePath = base == null
        ? null
        : baseSlot == null
        ? '${(await _projectDir(project.id)).path}/${project.id}.niapro'
        : '$dir/slot_$baseSlot.niapro';
    Map<String, ArchiveFile>? stored;
    if (basePath != null) {
      try {
        final bytes = await File(basePath).readAsBytes();
        stored = {
          for (final f in ZipDecoder().decodeBytes(bytes).files)
            if (f.isFile) f.name: f,
        };
      } catch (_) {
        stored = null; // Missing or unreadable: write every tile.
      }
    }
    final changed = baseSlot == null
        ? tileManager.isTileDirty
        : tileManager.isTileAutosaveDirty;
    return _writeArchiveAtomically(path, (encoder) {
      _addManifestAndScenes(encoder, project, scenes);
      final used = _usedTileLayers(scenes);
      for (final layerKey in tileManager.layerKeys.toList()) {
        if (!used(layerKey)) continue;
        for (final tileKey in tileManager.tileKeysOf(layerKey)) {
          final name = _tilePath(layerKey, tileKey);
          final copy = stored?[name];
          encoder.addArchiveFile(
            copy != null && !changed(layerKey, tileKey)
                ? _storedAsIs(copy)
                : _tileEntry(name, tileManager, layerKey, tileKey),
          );
        }
      }
    }, onWritten: tileManager.consumeAutosaveDirtyTiles);
  });

  static Future<NiaproData> loadAutosave(
    String projectId,
    int slotIndex,
  ) async {
    final base = await projectsBasePath();
    return load(
      '$base/$projectId/autosave/slot_$slotIndex.niapro',
      limits: ArchiveLimits.ownWork,
      storeTiles: true,
    );
  }

  // ─── セーブツリー／スロット（手動保存） ───────────────────────────────
  // 自動保存とは完全に別領域（SaveTree/）へ、ノードID単位でスナップショットを保存する。

  static Future<String> _saveTreeDir(String projectId) async {
    final dir = await _projectDir(projectId);
    final saveTreeDir = Directory('${dir.path}/SaveTree');
    if (!saveTreeDir.existsSync()) saveTreeDir.createSync(recursive: true);
    return saveTreeDir.path;
  }

  static Future<File> saveSaveTreeNode({
    required Project project,
    required List<Scene> scenes,
    required TileManager tileManager,
    required String nodeId,
  }) async {
    final dir = await _saveTreeDir(project.id);
    return _writeArchive('$dir/$nodeId.niapro', project, scenes, tileManager);
  }

  static Future<NiaproData> loadSaveTreeNode(
    String projectId,
    String nodeId,
  ) async {
    final dir = await _saveTreeDir(projectId);
    return load(
      '$dir/$nodeId.niapro',
      limits: ArchiveLimits.ownWork,
      storeTiles: true,
    );
  }

  /// セーブノードのサムネイル画像（PNG）を保存し、保存先パスを返す。
  static Future<String> saveSaveTreeThumbnail(
    String projectId,
    String nodeId,
    Uint8List pngBytes,
  ) async {
    final dir = await _saveTreeDir(projectId);
    final path = '$dir/${nodeId}_thumb.png';
    await File(path).writeAsBytes(pngBytes);
    return path;
  }

  /// プロジェクトカード表示用のサムネイル画像（PNG）を保存し、保存先パスを返す
  /// （プロジェクト一覧のカードサムネイル）。
  static Future<String> saveProjectThumbnail(
    String projectId,
    Uint8List pngBytes,
  ) async {
    // Cache a compact standalone thumbnail, never an original-sized image.
    // PNG is lossless: transparent brush strokes and thin lines stay intact.
    // Existing .png paths remain compatible with prior project archives.
    var storedBytes = pngBytes;
    final source = thumbnail_image.decodeImage(pngBytes);
    if (source != null) {
      const maxEdge = 420;
      final longest = math.max(source.width, source.height);
      final factor = longest > maxEdge ? maxEdge / longest : 1.0;
      final optimized = factor < 1
          ? thumbnail_image.copyResize(
              source,
              width: math.max(1, (source.width * factor).round()),
              height: math.max(1, (source.height * factor).round()),
              interpolation: thumbnail_image.Interpolation.average,
            )
          : source;
      final encoded = Uint8List.fromList(
        thumbnail_image.encodePng(optimized, level: 6),
      );
      if (factor < 1 || encoded.length < pngBytes.length) {
        storedBytes = encoded;
      }
    }
    final dir = await _projectDir(projectId);
    // 作り直すたびに別の名前で保存する。画像はパスごとにキャッシュされる
    // ので、同じ名前へ上書きすると一覧には古い絵が出続けた。
    final path =
        '${dir.path}/thumbnail_${DateTime.now().microsecondsSinceEpoch}.png';
    await File(path).writeAsBytes(storedBytes, flush: true);
    return path;
  }

  /// 作品の複製で、素材フォルダ（Materials/）とサムネイルを複製先の作品の
  /// フォルダへ写す。写したサムネイルのパス（無ければnull）を返す。
  /// 写せないファイルは飛ばす（複製そのものは続ける）。[includeMaterials]が
  /// falseならサムネイルだけを写す。
  static Future<String?> copyProjectFiles({
    required String fromProjectId,
    required String toProjectId,
    String? thumbnailPath,
    bool includeMaterials = true,
  }) async {
    try {
      final from = await _projectDir(fromProjectId);
      final to = await _projectDir(toProjectId);
      final materials = Directory('${from.path}/Materials');
      if (includeMaterials && materials.existsSync()) {
        final target = Directory('${to.path}/Materials')
          ..createSync(recursive: true);
        for (final entity in materials.listSync()) {
          if (entity is! File) continue;
          final name = entity.uri.pathSegments.last;
          try {
            await entity.copy('${target.path}/$name');
          } on FileSystemException {
            // 読めない素材は飛ばす（素材一覧で「不足」と表示される）。
          }
        }
      }
      if (thumbnailPath == null || !File(thumbnailPath).existsSync()) {
        return null;
      }
      final copied =
          '${to.path}/thumbnail_${DateTime.now().microsecondsSinceEpoch}.png';
      await File(thumbnailPath).copy(copied);
      return copied;
    } on FileSystemException {
      // 写せなかったものは無いものとして続ける（作品自体の複製は止めない）。
      return null;
    }
  }

  /// ノードの実データ（.niapro）とサムネイル画像を両方削除する。
  static Future<void> deleteSaveTreeNode(
    String projectId,
    String nodeId,
  ) async {
    final dir = await _saveTreeDir(projectId);
    final file = File('$dir/$nodeId.niapro');
    if (await file.exists()) await file.delete();
    final thumb = File('$dir/${nodeId}_thumb.png');
    if (await thumb.exists()) await thumb.delete();
  }

  /// セーブツリー（SaveTree/、アーカイブ含む）が実際にディスク上で占めている
  /// 合計バイト数を取得する（容量が大きくなる場合はユーザーへ通知するために使う）。
  /// ツリー方式は各ノードが差分ではなく完全なアーカイブとして保存されるため、
  /// 保存件数に比例して単純に増え続ける点に注意。
  static Future<int> saveTreeSizeBytes(String projectId) async {
    final dir = await _saveTreeDir(projectId);
    final saveTreeDir = Directory(dir);
    if (!saveTreeDir.existsSync()) return 0;
    var total = 0;
    for (final entity in saveTreeDir.listSync(recursive: true)) {
      if (entity is File) {
        try {
          total += entity.lengthSync();
        } catch (_) {
          // 削除競合等で読めない場合はスキップ
        }
      }
    }
    return total;
  }

  /// フル書き出し：manifest・全シーンのframes.json・全タイルを新規に書き込む。
  /// タイルはプロジェクト全体で1箇所（$_rootTilesDir/）にのみ保存する。
  static Future<File> _writeArchive(
    String filePath,
    Project project,
    List<Scene> scenes,
    TileManager tileManager, {
    bool clearDirty = false,
    Map<String, Uint8List>? materialFiles,
    String? materialsManifest,
    Map<String, Uint8List>? fontFiles,
    String? fontsManifest,
    List<AutofillPreset>? autofillPresets,
    DateTime? updatedAt,
  }) async {
    return _writeArchiveAtomically(filePath, modified: updatedAt, (encoder) {
      encoder.addArchiveFile(
        ArchiveFile(
          _manifestFile,
          0,
          utf8.encode(
            jsonEncode(_serializeManifest(project, updatedAt: updatedAt)),
          ),
        ),
      );

      for (final scene in scenes) {
        encoder.addArchiveFile(
          ArchiveFile(
            'Scene/${scene.id}/$_framesFile',
            0,
            utf8.encode(jsonEncode(_serializeScene(scene))),
          ),
        );
      }

      final used = _usedTileLayers(scenes);
      for (final layerKey in tileManager.layerKeys.toList()) {
        if (!used(layerKey)) continue;
        for (final tileKey in tileManager.tileKeysOf(layerKey)) {
          encoder.addArchiveFile(
            _tileEntry(
              _tilePath(layerKey, tileKey),
              tileManager,
              layerKey,
              tileKey,
            ),
          );
        }
      }

      // 同梱素材（.niashare作成時に選択した画像/動画/音声）
      if (materialFiles != null) {
        for (final entry in materialFiles.entries) {
          encoder.addArchiveFile(
            ArchiveFile(
              '$_materialsArchiveDir/${entry.key}',
              entry.value.length,
              entry.value,
            ),
          );
        }
      }
      if (materialsManifest != null) {
        final bytes = utf8.encode(materialsManifest);
        encoder.addArchiveFile(
          ArchiveFile(
            '$_materialsArchiveDir/materials.json',
            bytes.length,
            bytes,
          ),
        );
      }

      // 同梱フォント（.niashare作成時に選択した「フォントを含める」）
      if (fontFiles != null) {
        for (final entry in fontFiles.entries) {
          encoder.addArchiveFile(
            ArchiveFile(
              '$_fontsArchiveDir/${entry.key}',
              entry.value.length,
              entry.value,
            ),
          );
        }
      }
      if (fontsManifest != null) {
        final bytes = utf8.encode(fontsManifest);
        encoder.addArchiveFile(
          ArchiveFile('$_fontsArchiveDir/fonts.json', bytes.length, bytes),
        );
      }

      // 同梱の自動塗り設定（IDのまま。受け取った端末で、レイヤーが同じIDの
      // パーツを見つける）。
      if (autofillPresets != null && autofillPresets.isNotEmpty) {
        final bytes = utf8.encode(
          jsonEncode([for (final p in autofillPresets) p.toSharedJson()]),
        );
        encoder.addArchiveFile(
          ArchiveFile(autofillPresetsEntry, bytes.length, bytes),
        );
      }
    }, savedTiles: clearDirty ? tileManager : null);
  }

  /// Whether the tiles under a TileManager layer key belong in the file: a
  /// layer removed from its frame (a deleted layer or timeline clip) keeps
  /// its tiles in memory so that Undo can bring it back, but they are not
  /// written (they made every later save and autosave larger). Keys in no
  /// frame-layer form are kept.
  static bool Function(String layerKey) _usedTileLayers(List<Scene> scenes) {
    final used = <String>{};
    for (final scene in scenes) {
      for (var i = 0; i < scene.frames.length; i++) {
        final frame = scene.frames[i];
        for (final layer in frame.layers) {
          used.add(frameLayerKey(scene.id, i, layer.id));
          used.add(frameLayerKey(scene.id, frame.index, layer.id));
        }
      }
    }
    return (key) => parseFrameLayerKey(key) == null || used.contains(key);
  }

  /// TileManagerの合成キー（[frameLayerKey]形式）とタイル座標キーから、
  /// アーカイブ内のファイルパスを生成する。
  /// 新形式：Tiles/{sceneId}/{frameIndex}/{layerId}_{tileKey}.bin
  /// キーがframeLayerKey形式でない場合（想定外）はフラットな旧形式にフォールバックする。
  static String _tilePath(String compositeKey, String tileKey) {
    final parsed = parseFrameLayerKey(compositeKey);
    if (parsed == null) {
      return '$_rootTilesDir/${compositeKey}_$tileKey.bin';
    }
    return '$_rootTilesDir/${parsed.sceneId}/${parsed.frameIndex}/${parsed.layerId}_$tileKey.bin';
  }

  /// 差分書き出し：manifest・frames.jsonは毎回書き直す（軽量なため）が、
  /// タイルは前回保存（dirtyでないもの）から流用し、変更されたタイルのみ新規に書き込む。
  static Future<File> _writeArchiveDiff(
    String filePath,
    Project project,
    List<Scene> scenes,
    TileManager tileManager, {
    DateTime? updatedAt,
    bool keepStoredTiles = false,
  }) async {
    final oldBytes = await File(filePath).readAsBytes();
    final oldArchive = ZipDecoder().decodeBytes(oldBytes);
    final oldFilesByName = {for (final f in oldArchive.files) f.name: f};

    return _writeArchiveAtomically(filePath, modified: updatedAt, (encoder) {
      encoder.addArchiveFile(
        ArchiveFile(
          _manifestFile,
          0,
          utf8.encode(
            jsonEncode(_serializeManifest(project, updatedAt: updatedAt)),
          ),
        ),
      );

      for (final scene in scenes) {
        encoder.addArchiveFile(
          ArchiveFile(
            'Scene/${scene.id}/$_framesFile',
            0,
            utf8.encode(jsonEncode(_serializeScene(scene))),
          ),
        );
      }

      if (keepStoredTiles) {
        // The tiles were not read since the work was listed, so they are the
        // ones in the file: every entry but the project and the scenes stays.
        for (final entry in oldArchive.files) {
          if (!entry.isFile ||
              entry.name == _manifestFile ||
              _isScenesEntry(entry.name)) {
            continue;
          }
          encoder.addArchiveFile(_storedAsIs(entry));
        }
        return;
      }
      final used = _usedTileLayers(scenes);
      for (final layerId in tileManager.layerKeys.toList()) {
        if (!used(layerId)) continue;
        for (final tileKey in tileManager.tileKeysOf(layerId)) {
          final entryName = _tilePath(layerId, tileKey);
          final oldEntry = oldFilesByName[entryName];
          // 変更されたタイル（非破壊：グローバルなdirty集合は消費しない）
          if (tileManager.isTileDirty(layerId, tileKey) || oldEntry == null) {
            // 変更あり、または旧ファイルに存在しない（新規タイル・旧形式からの移行）→再書き込み
            encoder.addArchiveFile(
              _tileEntry(entryName, tileManager, layerId, tileKey),
            );
          } else {
            // 未変更タイル：前回保存分を圧縮されたまま引き継ぐ（展開して
            // 圧縮し直すと、保存のたびに全タイルを圧縮し直すことになった）。
            encoder.addArchiveFile(_storedAsIs(oldEntry));
          }
        }
      }
    }, savedTiles: keepStoredTiles ? null : tileManager);
  }

  /// An entry read from a saved archive, to be written again as it is stored
  /// (still compressed, with its checksum: nothing is expanded or compressed
  /// again). Its date is the one it was stored with (see [_storedModTime]).
  static ArchiveFile _storedAsIs(ArchiveFile entry) =>
      entry..lastModTime = _storedModTime(entry);

  /// A tile's zip entry, compressed already (raw DEFLATE at the level the
  /// zip encoder uses, 6) by the platform's zlib ([TileManager.tileCodec]),
  /// with its checksum: the encoder writes a compressed entry as it is, and
  /// without the checksum it would inflate the entry again to count it. The
  /// encoder's own Dart deflate and CRC took about 7 ms a tile; any inflater
  /// reads either back to the same pixels. A tile the manager keeps
  /// compressed with the same codec is written as it is kept.
  static ArchiveFile _tileEntry(
    String name,
    TileManager tiles,
    String layerKey,
    String tileKey,
  ) {
    final tile = tiles.deflatedTile(layerKey, tileKey);
    return ArchiveFile(
      name,
      tile.size,
      InputStream(tile.deflated),
      ArchiveFile.DEFLATE,
    )..crc32 = tile.crc;
  }

  static void _addManifestAndScenes(
    ZipFileEncoder encoder,
    Project project,
    List<Scene> scenes,
  ) {
    encoder.addArchiveFile(
      ArchiveFile(
        _manifestFile,
        0,
        utf8.encode(jsonEncode(_serializeManifest(project))),
      ),
    );
    for (final scene in scenes) {
      encoder.addArchiveFile(
        ArchiveFile(
          'Scene/${scene.id}/$_framesFile',
          0,
          utf8.encode(jsonEncode(_serializeScene(scene))),
        ),
      );
    }
  }

  /// Whether [name] is a scene's frame list (`Scene/{sceneId}/frames.json`).
  static bool _isScenesEntry(String name) {
    final parts = name.split('/');
    return parts.length == 3 && parts[0] == 'Scene' && parts[2] == _framesFile;
  }

  /// Finish a ZIP beside its destination before replacing the last good save.
  /// Synchronous close/rename/dirty acknowledgement form one uninterrupted
  /// step: newer drawing changes cannot be acknowledged without being saved.
  ///
  /// [modified]を渡すと、保存の中の全項目の更新日時をその値にする（渡さな
  /// ければ項目ごとに今）。作品の保存では最終保存の日時を渡し、同じ作品を
  /// 書き直したら同じファイルになるようにする（zipの日時は2秒刻みなので、
  /// 今の日時では書き直すたびにファイルが変わった）。
  static File _writeArchiveAtomically(
    String filePath,
    void Function(ZipFileEncoder encoder) write, {
    TileManager? savedTiles,
    DateTime? modified,
    void Function()? onWritten,
  }) {
    final temporary = File(filePath).parent.createTempSync('.niarim-save-');
    try {
      final staging = File('${temporary.path}/archive.tmp');
      final encoder = ZipFileEncoder();
      encoder.create(staging.path, modified: modified);
      try {
        write(encoder);
      } finally {
        encoder.closeSync();
      }
      // Same-filesystem replacement; never delete the destination beforehand.
      final result = staging.renameSync(filePath);
      savedTiles?.consumeDirtyTiles();
      onWritten?.call();
      return result;
    } finally {
      try {
        temporary.deleteSync(recursive: true);
      } on FileSystemException {
        debugPrint(
          '[NiaproSerializer] Could not remove temporary save directory',
        );
      }
    }
  }

  // ─── 読み込み ─────────────────────────────────────────────────────────

  /// [onlyUse]: [file] gives no other tile, so its expanded bytes become the
  /// tile itself instead of a copy (a work's tiles are then held once while
  /// it is read, not twice).
  static Uint8List _readTilePixels(
    ArchiveFile file, {
    void Function()? onRepaired,
    bool onlyUse = false,
  }) {
    final content = file.content as List<int>;
    final bytes =
        onlyUse &&
            content is Uint8List &&
            content.offsetInBytes == 0 &&
            content.lengthInBytes == content.buffer.lengthInBytes
        ? content
        : Uint8List.fromList(content);
    _repairTilePixels(bytes, onRepaired);
    return bytes;
  }

  /// Repairs, in place, the pixels of [bytes] (a tile as stored) that
  /// [_readTilePixels] repairs.
  static void _repairTilePixels(Uint8List bytes, void Function()? onRepaired) {
    // Older paint writers sometimes saved straight RGB in a premultiplied
    // tile. Only pixels that violate RGB <= alpha can be identified safely.
    // Already-valid values are ambiguous in old files and must stay exact.
    void repair(int i) {
      final alpha = bytes[i + 3];
      bytes[i] = (bytes[i] * alpha + 127) ~/ 255;
      bytes[i + 1] = (bytes[i + 1] * alpha + 127) ~/ 255;
      bytes[i + 2] = (bytes[i + 2] * alpha + 127) ~/ 255;
      onRepaired?.call();
    }

    if (Endian.host == Endian.little && bytes.offsetInBytes % 4 == 0) {
      // One word per pixel (R in the low byte, A in the high byte). Most
      // pixels are fully transparent (0) or opaque, which always satisfy
      // RGB <= alpha.
      final pixels = bytes.buffer.asUint32List(
        bytes.offsetInBytes,
        bytes.length >> 2,
      );
      for (var p = 0; p < pixels.length; p++) {
        final pixel = pixels[p];
        if (pixel == 0) continue;
        final alpha = pixel >>> 24;
        if (alpha == 0xff) continue;
        if ((pixel & 0xff) <= alpha &&
            ((pixel >> 8) & 0xff) <= alpha &&
            ((pixel >> 16) & 0xff) <= alpha) {
          continue;
        }
        repair(p << 2);
      }
      return;
    }
    for (var i = 0; i + 3 < bytes.length; i += 4) {
      final alpha = bytes[i + 3];
      if (bytes[i] <= alpha && bytes[i + 1] <= alpha && bytes[i + 2] <= alpha) {
        continue;
      }
      repair(i);
    }
  }

  /// Expands [file] (a compressed tile entry) into [into] with the
  /// platform's zlib, as [ArchiveFile.content] expands it, without keeping
  /// the expanded bytes in the entry. False when it does not expand to
  /// exactly [into]'s length.
  static bool _inflateInto(ArchiveFile file, Uint8List into) {
    if (file.compressionType != ArchiveFile.DEFLATE) return false;
    final raw = file.rawContent?.toUint8List();
    if (raw == null) return false;
    try {
      final filter = RawZLibFilter.inflateFilter(raw: true);
      var at = 0;
      filter.process(raw, 0, raw.length);
      for (final end in const [false, true]) {
        for (
          var chunk = filter.processed(end: end);
          chunk != null;
          chunk = filter.processed(end: end)
        ) {
          if (at + chunk.length > into.length) return false;
          into.setRange(at, at + chunk.length, chunk);
          at += chunk.length;
        }
      }
      return at == into.length;
    } catch (_) {
      return false;
    }
  }

  /// [scratch]: a buffer to expand [file] into (a tile about to be kept
  /// compressed: its expanded bytes are only looked at once).
  static _ReadTile _readTile(
    ArchiveFile file, {
    bool onlyUse = false,
    Uint8List? scratch,
  }) {
    var repaired = false;
    if (scratch != null && _inflateInto(file, scratch)) {
      _repairTilePixels(scratch, () => repaired = true);
      return _ReadTile(file, scratch, repaired);
    }
    final pixels = _readTilePixels(
      file,
      onRepaired: () => repaired = true,
      onlyUse: onlyUse,
    );
    return _ReadTile(file, pixels, repaired);
  }

  /// The pixels of [file] as [_readTile] gives them, as the buffer of an
  /// identical tile read before when there is one ([read] holds the tiles
  /// read so far by their CRC-32 [crc]). The same stored bytes (and way of
  /// storing) expand to the same pixels, so such an entry is not expanded.
  static _ReadTile _readSharedTile(
    ArchiveFile file,
    int crc,
    Map<int, List<_ReadTile>> read, {
    bool onlyUse = false,
    Uint8List? scratch,
  }) {
    final same = read[crc];
    if (same != null) {
      final stored = file.rawContent?.toUint8List();
      if (stored != null) {
        for (final earlier in same) {
          if (earlier.file.compressionType != file.compressionType) continue;
          final earlierStored = earlier.file.rawContent?.toUint8List();
          if (earlierStored != null && sameBytes(earlierStored, stored)) {
            return earlier;
          }
        }
      }
    }
    final fresh = _readTile(file, onlyUse: onlyUse, scratch: scratch);
    if (same != null) {
      for (final earlier in same) {
        if (sameBytes(earlier.pixels, fresh.pixels)) {
          return _ReadTile.sharing(file, earlier, fresh.repaired);
        }
      }
    }
    // Tiles that differ but share a CRC-32 are rare; keeping only a few
    // bounds the comparisons each later tile makes.
    final kept = read[crc] ??= [];
    if (kept.length < 4) kept.add(fresh);
    return fresh;
  }

  /// [withTiles] false leaves the picture tiles in the file (the returned
  /// data has no tiles and [NiaproData.tilesLeftIn] is [filePath]); read them
  /// with [loadTilesSync] when the work is opened.
  /// [limits] is [ArchiveLimits.received] for a file from outside the app
  /// (a .niashare) and [ArchiveLimits.ownWork] for the app's own work files,
  /// autosaves and saves.
  /// [storeTiles]: see [loadFromBytes].
  static Future<NiaproData> load(
    String filePath, {
    bool withTiles = true,
    ArchiveLimits limits = ArchiveLimits.received,
    bool storeTiles = false,
  }) async {
    if (storeTiles && withTiles) {
      return _loadStoredInBackground(filePath, limits);
    }
    final source = File(filePath);
    ArchiveSecurity.validateFileSize(await source.length(), limits: limits);
    final data = loadFromBytes(
      await source.readAsBytes(),
      withTiles: withTiles,
      limits: limits,
      storeTiles: storeTiles,
    );
    return withTiles ? data : data.withTilesLeftIn(filePath);
  }

  /// [load] with `storeTiles` in a background isolate: reading a save checks
  /// and expands every tile (about 2 seconds for 2400 tiles), which stopped
  /// the screen. The tiles kept expanded are decided here, by the room left
  /// in this isolate's budget ([TileManager.expandedTileRoom]); the background
  /// isolate only reads. Its result is the same as reading here.
  static Future<NiaproData> _loadStoredInBackground(
    String filePath,
    ArchiveLimits limits,
  ) async {
    final room = TileManager.expandedTileRoom();
    final share = debugShareIdenticalTiles;
    final dartOnly = ArchiveSecurity.inflateSetting;
    final read = await Isolate.run(
      () => _readStoredTiles(filePath, limits, room, share, dartOnly),
    );
    TileManager.adoptReadTiles(read.tiles);
    AppErrorReporter.addRecorded(read.errors);
    final data = read.data;
    return NiaproData(
      project: data.project,
      scenes: data.scenes,
      tileData: StoredTileData(read.tiles),
      materialFiles: data.materialFiles,
      materialsManifest: data.materialsManifest,
      fontFiles: data.fontFiles,
      fontsManifest: data.fontsManifest,
      autofillPresets: data.autofillPresets,
    );
  }

  /// The work file at [filePath] read in a background isolate for
  /// [_loadStoredInBackground]: the work without its tiles, its tiles as
  /// [StoredTile]s (at most [room] of them expanded), and the errors
  /// [AppErrorReporter] recorded while reading.
  static ({
    NiaproData data,
    Map<String, Map<String, StoredTile>> tiles,
    List<String> errors,
  })
  _readStoredTiles(
    String filePath,
    ArchiveLimits limits,
    int room,
    bool shareIdenticalTiles,
    bool dartInflateOnly,
  ) {
    // The flags of the isolate that asked (tests compare the ways of reading).
    debugShareIdenticalTiles = shareIdenticalTiles;
    ArchiveSecurity.useInflateSetting(dartInflateOnly);
    final source = File(filePath);
    ArchiveSecurity.validateFileSize(source.lengthSync(), limits: limits);
    final tiles = <String, Map<String, StoredTile>>{};
    final data = _dataFrom(
      ArchiveSecurity.decodeZip(source.readAsBytesSync(), limits: limits),
      shareIdenticalTiles: shareIdenticalTiles,
      storedTiles: tiles,
      expandedRoom: room,
    );
    return (
      data: data,
      tiles: tiles,
      errors: AppErrorReporter.recentErrors.toList(),
    );
  }

  /// The picture tiles of the work file at [filePath], read at once (a work
  /// listed with `withTiles: false` is opened).
  /// [crcs] receives the archive's CRC-32 of each tile read as stored
  /// (`layerKey:tileKey`; not tiles repaired on reading).
  /// Tiles with the same pixels come back as one shared buffer (see
  /// [loadFromBytes]'s `shareIdenticalTiles`): the result is only for
  /// [TileManager.importAll] with `asStoredInWorkFile`, which keeps shared
  /// buffers copy-on-write.
  static Map<String, Map<String, Uint8List>> loadTilesSync(
    String filePath, {
    Map<String, int>? crcs,
  }) {
    // Only ever the app's own work file.
    return loadFromBytes(
      File(filePath).readAsBytesSync(),
      tileCrcs: crcs,
      limits: ArchiveLimits.ownWork,
      shareIdenticalTiles: debugShareIdenticalTiles,
    ).tileData;
  }

  /// [loadTilesSync] for [TileManager.importStoredTiles]: the same tiles,
  /// as [StoredTile]s. While the tiles every manager keeps expanded fit
  /// [TileManager.expandedTileBudget], a tile is kept expanded; past it, a
  /// tile is kept as the entry's compressed stream (copied from the file)
  /// and expanded when it is used. Each tile is still expanded once while it
  /// is read (to repair older tiles and find identical ones, as
  /// [loadTilesSync] does), one at a time.
  static Map<String, Map<String, StoredTile>> loadStoredTilesSync(
    String filePath, {
    Map<String, int>? crcs,
  }) {
    final stored = <String, Map<String, StoredTile>>{};
    loadFromBytes(
      File(filePath).readAsBytesSync(),
      tileCrcs: crcs,
      limits: ArchiveLimits.ownWork,
      shareIdenticalTiles: debugShareIdenticalTiles,
      storedTiles: stored,
    );
    return stored;
  }

  /// False reads every tile of [loadTilesSync], [loadStoredTilesSync] and a
  /// `storeTiles` load into a buffer of its own (the way every other load
  /// reads them), to compare the two in tests.
  @visibleForTesting
  static bool debugShareIdenticalTiles = true;

  /// [shareIdenticalTiles]: tile entries with the same pixels give one
  /// buffer, put under each of their keys (copied frames and scenes keep
  /// many identical tiles: they are expanded once and held once). An entry
  /// whose CRC-32 and stored bytes are those of an entry read before is not
  /// expanded at all; one with the same CRC-32 but other stored bytes is
  /// expanded and shares only when its pixels are the same. Only for a
  /// caller that never writes into the buffers in place.
  ///
  /// [storeTiles]: the tiles come back as a [StoredTileData] (in
  /// [NiaproData.tileData]): kept expanded while the expanded tiles fit
  /// [TileManager.expandedTileBudget], the rest kept as the entries'
  /// compressed streams, identical tiles held once, for
  /// [TileManager.importAll] to take as they are. Read as pixels, they are
  /// the same as without it. For a work read whole to be restored or added
  /// (an automatic or manual save, a received work): reading every tile
  /// expanded, then copying every one into the work, held a large work's
  /// picture several times over at once.
  static NiaproData loadFromBytes(
    List<int> bytes, {
    bool withTiles = true,
    Map<String, int>? tileCrcs,
    ArchiveLimits limits = ArchiveLimits.received,
    bool shareIdenticalTiles = false,
    Map<String, Map<String, StoredTile>>? storedTiles,
    bool storeTiles = false,
  }) {
    final archive = ArchiveSecurity.decodeZip(bytes, limits: limits);
    if (!storeTiles || !withTiles || storedTiles != null) {
      return _dataFrom(
        archive,
        withTiles: withTiles,
        tileCrcs: tileCrcs,
        shareIdenticalTiles: shareIdenticalTiles,
        storedTiles: storedTiles,
      );
    }
    final stored = <String, Map<String, StoredTile>>{};
    final data = _dataFrom(
      archive,
      tileCrcs: tileCrcs,
      shareIdenticalTiles: debugShareIdenticalTiles,
      storedTiles: stored,
    );
    return NiaproData(
      project: data.project,
      scenes: data.scenes,
      tileData: StoredTileData(stored),
      materialFiles: data.materialFiles,
      materialsManifest: data.materialsManifest,
      fontFiles: data.fontFiles,
      fontsManifest: data.fontsManifest,
      autofillPresets: data.autofillPresets,
    );
  }

  /// Lists the app's own work file at [filePath] as
  /// `load(filePath, withTiles: false, limits: ArchiveLimits.ownWork)` does,
  /// reading only its central directory and the entries a listing reads (the
  /// project, the scenes and anything bundled), not the picture tiles: a
  /// work's tiles are nearly all of its file, and expanding every one of
  /// them to check its size made start-up wait on every work's whole
  /// picture. The tiles are checked by [checkListedTiles] before they are
  /// used ([NiaproData.tilesUnchecked] says which file and when it was
  /// listed). A file not laid out the way the app writes it is read and
  /// checked whole, as before (and its tiles count as checked).
  static NiaproData listWorkFile(String filePath) {
    final file = File(filePath);
    final size = file.lengthSync();
    final modified = file.lastModifiedSync();
    final opened = file.openSync();
    try {
      final length = opened.lengthSync();
      final archive = length == size
          ? ArchiveSecurity.decodeZipFileEntries(
              opened,
              length,
              expand: _readWhenListed,
            )
          : null;
      if (archive == null) {
        opened.setPositionSync(0);
        return loadFromBytes(
          opened.readSync(length),
          withTiles: false,
          limits: ArchiveLimits.ownWork,
        ).withTilesLeftIn(filePath);
      }
      return _dataFrom(archive, withTiles: false).withTilesLeftIn(
        filePath,
        unchecked: UncheckedWorkFile(filePath, length, modified),
      );
    } finally {
      opened.closeSync();
    }
  }

  /// The entries [listWorkFile] reads: what [_dataFrom] reads without tiles.
  static bool _readWhenListed(String name) =>
      name == _manifestFile ||
      (name.startsWith('Scene/') && name.endsWith('/$_framesFile')) ||
      name.startsWith('$_materialsArchiveDir/') ||
      name.startsWith('$_fontsArchiveDir/') ||
      name == autofillPresetsEntry;

  /// Checks the entries [listWorkFile] left unread in [listed]: the whole
  /// file is read as when a work is opened ([ArchiveSecurity.decodeZip],
  /// every entry expanded once to its declared size), so whether listing and
  /// this check pass together is whether the full read at start-up would
  /// have passed. Runs in a background isolate.
  static ListedTilesCheck checkListedTiles(UncheckedWorkFile listed) {
    final Uint8List bytes;
    try {
      final file = File(listed.path);
      if (!listed.sameAs(file)) return ListedTilesCheck.changed;
      bytes = file.readAsBytesSync();
    } on FileSystemException {
      return ListedTilesCheck.unreadable;
    }
    if (bytes.length != listed.size) return ListedTilesCheck.changed;
    try {
      ArchiveSecurity.decodeZip(bytes, limits: ArchiveLimits.ownWork);
      return ListedTilesCheck.whole;
    } catch (_) {
      return ListedTilesCheck.damaged;
    }
  }

  /// [_dataFromChecked], with the failures a damaged or crafted file
  /// causes in the JSON readers (a value of the wrong type cast with
  /// `as`, an unknown enum name, an index past a list, a non-finite
  /// number rounded) reported as the [FormatException] callers already
  /// handle for an unreadable work, instead of leaking as a TypeError,
  /// ArgumentError or UnsupportedError.
  static NiaproData _dataFrom(
    Archive archive, {
    bool withTiles = true,
    Map<String, int>? tileCrcs,
    bool shareIdenticalTiles = false,
    Map<String, Map<String, StoredTile>>? storedTiles,
    int? expandedRoom,
  }) {
    try {
      return _dataFromChecked(
        archive,
        withTiles: withTiles,
        tileCrcs: tileCrcs,
        shareIdenticalTiles: shareIdenticalTiles,
        storedTiles: storedTiles,
        expandedRoom: expandedRoom,
      );
    } on FormatException {
      rethrow;
    } on TypeError {
      throw const FormatException('Work file has a value of the wrong type');
    } on ArgumentError {
      throw const FormatException('Work file has an invalid value');
    } on UnsupportedError {
      throw const FormatException('Work file has an invalid value');
    }
  }

  static NiaproData _dataFromChecked(
    Archive archive, {
    bool withTiles = true,
    Map<String, int>? tileCrcs,
    bool shareIdenticalTiles = false,
    Map<String, Map<String, StoredTile>>? storedTiles,
    int? expandedRoom,
  }) {
    final manifestFile = archive.findFile(_manifestFile);
    if (manifestFile == null) {
      throw const FormatException('manifest.json not found');
    }
    final manifestJson = _migrateManifestJson(
      jsonDecode(utf8.decode(manifestFile.content as List<int>))
          as Map<String, dynamic>,
    );
    final project = _deserializeManifest(manifestJson);

    final scenes = <Scene>[];
    final sceneIds = archive.files
        .map((f) => f.name)
        .where((n) => n.startsWith('Scene/') && n.endsWith('/$_framesFile'))
        .map((n) => n.split('/')[1])
        .toSet();
    for (final sceneId in sceneIds) {
      final framesFile = archive.findFile('Scene/$sceneId/$_framesFile');
      if (framesFile == null) continue;
      final decoded = jsonDecode(utf8.decode(framesFile.content as List<int>));
      final (
        name,
        frames,
        cameraKeyframes,
        effectFilters,
        audioClips,
        imageRowNames,
        videoRowNames,
        audioRowNames,
        groups,
        markers,
        boneRig,
      ) = _deserializeScene(
        decoded,
      );
      final sceneIndex =
          int.tryParse(sceneId.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
      final sceneJson = decoded is Map<String, dynamic>
          ? decoded
          : const <String, dynamic>{};
      scenes.add(
        Scene(
          id: sceneId,
          index: sceneJson['index'] as int? ?? sceneIndex - 1,
          frames: frames,
          name: name,
          cameraKeyframes: cameraKeyframes,
          effectFilters: effectFilters,
          audioClips: audioClips,
          groups: groups,
          markers: markers,
          boneRig: boneRig,
          imageRowNames: imageRowNames,
          videoRowNames: videoRowNames,
          audioRowNames: audioRowNames,
          textRowNames:
              (sceneJson['textRowNames'] as List<dynamic>? ?? const [])
                  .map((e) => e as String?)
                  .toList(),
          videoRowDisplays: [
            if (sceneJson['videoRowDisplays'] case final List<dynamic> list)
              for (final name in list) VideoTrackDisplay.fromName(name),
          ],
          stack: SceneStack.fromJson(sceneJson['stack']),
        ),
      );
    }
    scenes.sort((a, b) => a.index.compareTo(b.index));

    // layerIdがどのシーン・どのフレームで使われているかの索引。
    // 旧形式（フレーム非依存で保存されたタイル）を、フレームごとに独立した
    // 新形式へ移行する際に使用する。
    final framesByLayerId = <String, List<(String sceneId, int frameIndex)>>{};
    for (final scene in scenes) {
      for (final frame in scene.frames) {
        for (final layer in frame.layers) {
          framesByLayerId.putIfAbsent(layer.id, () => []).add((
            scene.id,
            frame.index,
          ));
        }
      }
    }

    final tileData = <String, Map<String, Uint8List>>{};
    var skippedTiles = 0;
    if (withTiles) {
      final readByCrc = <int, List<_ReadTile>>{};
      // With [storedTiles]: how many more tiles may stay expanded, and whether
      // the whole work fits (then the tiles keep no compressed stream, as
      // before; otherwise an expanded tile keeps the file's stream too, so
      // that compressing it later costs nothing).
      var room = 0;
      var fits = true;
      Uint8List? scratch;
      if (storedTiles != null) {
        room = expandedRoom ?? TileManager.expandedTileRoom();
        var entries = 0;
        for (final file in archive.files) {
          if (file.name.startsWith('$_rootTilesDir/') ||
              (file.name.startsWith('Scene/') &&
                  file.name.contains('/$_tilesDir/'))) {
            entries++;
          }
        }
        fits = entries <= room;
      }
      StoredTile store(_ReadTile read) {
        final file = read.file;
        final keepExpanded = room > 0;
        if (keepExpanded) room--;
        final Uint8List? deflated;
        if ((!keepExpanded || !fits) &&
            !read.repaired &&
            file.compressionType == ArchiveFile.DEFLATE) {
          final raw = file.rawContent?.toUint8List();
          deflated = raw == null ? null : Uint8List.fromList(raw);
        } else {
          deflated = null;
        }
        final tile = TileManager.readTile(
          read.pixels,
          deflated: deflated,
          keepExpanded: keepExpanded,
        );
        read._pixels = null;
        return tile;
      }

      void addTile(
        String compositeKey,
        String tileKey,
        ArchiveFile file, {
        bool onlyUse = false,
      }) {
        // A tile of the wrong size or with a key that is not "x,y" cannot be
        // drawn: one such tile made every composite of its layer throw, so
        // the whole layer vanished from the canvas. Only that tile is left out.
        if (!_tileKeyPattern.hasMatch(tileKey) ||
            file.size != TileManager.tileSize * TileManager.tileSize * 4) {
          skippedTiles++;
          return;
        }
        final crc = file.crc32;
        // A tile that will be kept compressed is expanded into one buffer
        // used again for each (to repair it and compare it), not into a
        // buffer of its own.
        final into = storedTiles != null && onlyUse && room <= 0
            ? (scratch ??= Uint8List(
                TileManager.tileSize * TileManager.tileSize * 4,
              ))
            : null;
        final read = shareIdenticalTiles && crc != null
            ? _readSharedTile(
                file,
                crc,
                readByCrc,
                onlyUse: onlyUse,
                scratch: into,
              )
            : _readTile(file, onlyUse: onlyUse, scratch: into);
        if (storedTiles != null) {
          storedTiles.putIfAbsent(compositeKey, () => {})[tileKey] =
              read.stored ??= store(read);
          // The archive entry keeps the expanded bytes it gave: let them go
          // (the tile holds them, or only its compressed stream). An entry
          // of the older forms gives several tiles and is read again.
          if (onlyUse) file.clear();
        } else {
          tileData.putIfAbsent(compositeKey, () => {})[tileKey] = read.pixels;
        }
        if (tileCrcs != null && crc != null && !read.repaired) {
          tileCrcs['$compositeKey:$tileKey'] = crc;
        }
      }

      // 新形式：Tiles/{sceneId}/{frameIndex}/{layerId}_{tileKey}.bin
      // 旧形式（プロジェクト全体で1箇所・フレーム非依存）：Tiles/{layerId}_{tileKey}.bin
      //   → 当時はフレーム間で描画データが共有されていたため、該当layerIdを
      //     使用する全フレームへ同じ内容を複製することで見た目を保ったまま
      //     新形式（フレーム独立）へ移行する。
      for (final file in archive.files) {
        if (!file.name.startsWith('$_rootTilesDir/')) continue;
        final rel = file.name.substring(_rootTilesDir.length + 1);
        final segments = rel.split('/');
        if (segments.length == 3) {
          final sceneId = segments[0];
          final frameIndex = int.tryParse(segments[1]);
          if (frameIndex == null) continue;
          final withoutExt = segments[2].replaceAll('.bin', '');
          final underscoreIdx = withoutExt.lastIndexOf('_');
          if (underscoreIdx < 0) continue;
          final layerId = withoutExt.substring(0, underscoreIdx);
          final tileKey = withoutExt.substring(underscoreIdx + 1);
          addTile(
            frameLayerKey(sceneId, frameIndex, layerId),
            tileKey,
            file,
            onlyUse: true,
          );
        } else {
          final withoutExt = segments.last.replaceAll('.bin', '');
          final underscoreIdx = withoutExt.lastIndexOf('_');
          if (underscoreIdx < 0) continue;
          final layerId = withoutExt.substring(0, underscoreIdx);
          final tileKey = withoutExt.substring(underscoreIdx + 1);
          final targets = framesByLayerId[layerId];
          if (targets == null) continue;
          for (final target in targets) {
            addTile(
              frameLayerKey(target.$1, target.$2, layerId),
              tileKey,
              file,
            );
          }
        }
      }

      // さらに古い旧々形式（Scene毎重複保存）：Scene/{sceneId}/tiles/{layerId}_{tileKey}.bin
      // 同一シーン内で該当layerIdを使う全フレームへ複製する。
      for (final scene in scenes) {
        for (final file in archive.files) {
          if (!file.name.startsWith('Scene/${scene.id}/$_tilesDir/')) continue;
          final fileName = file.name.split('/').last;
          final withoutExt = fileName.replaceAll('.bin', '');
          final underscoreIdx = withoutExt.lastIndexOf('_');
          if (underscoreIdx < 0) continue;
          final layerId = withoutExt.substring(0, underscoreIdx);
          final tileKey = withoutExt.substring(underscoreIdx + 1);
          for (final frame in scene.frames) {
            if (!frame.layers.any((l) => l.id == layerId)) continue;
            addTile(
              frameLayerKey(scene.id, frame.index, layerId),
              tileKey,
              file,
            );
          }
        }
      }
      if (skippedTiles > 0) {
        debugPrint('[NiaproSerializer] 大きさ・名前の壊れたタイルを$skippedTiles枚読み飛ばしました。');
      }
    }

    // 同梱素材（.niashare作成時に選択した画像/動画/音声の実ファイル）。
    // 画像・動画レイヤーの表示自体はタイルへラスタライズ済みのため同梱がなくても
    // 崩れないが、音声はタイル化されずMaterialService経由でファイルを都度再生する
    // ため、同梱しないと受信側で音声が再生できなくなる。
    final materialFiles = <String, Uint8List>{};
    String? materialsManifest;
    for (final file in archive.files) {
      if (!file.name.startsWith('$_materialsArchiveDir/')) continue;
      final name = file.name.substring(_materialsArchiveDir.length + 1);
      if (name.contains('/')) {
        throw const FormatException('Materials内のファイル名が不正です');
      }
      if (name == 'materials.json') {
        materialsManifest = utf8.decode(file.content as List<int>);
      } else if (name.isNotEmpty) {
        materialFiles[name] = Uint8List.fromList(file.content as List<int>);
      }
    }

    // 同梱フォント（.niashare作成時に選択した「フォントを含める」）
    final fontFiles = <String, Uint8List>{};
    String? fontsManifest;
    for (final file in archive.files) {
      if (!file.name.startsWith('$_fontsArchiveDir/')) continue;
      final name = file.name.substring(_fontsArchiveDir.length + 1);
      if (name.contains('/')) throw const FormatException('Fonts内のファイル名が不正です');
      if (name == 'fonts.json') {
        fontsManifest = utf8.decode(file.content as List<int>);
      } else if (name.isNotEmpty) {
        fontFiles[name] = Uint8List.fromList(file.content as List<int>);
      }
    }

    return NiaproData(
      project: project,
      scenes: scenes,
      tileData: tileData,
      materialFiles: materialFiles,
      materialsManifest: materialsManifest,
      fontFiles: fontFiles,
      fontsManifest: fontsManifest,
      autofillPresets: _bundledAutofillPresets(archive),
    );
  }

  /// 共有ファイルに同梱した自動塗り設定（[autofillPresetsEntry]）。無ければ
  /// 空（以前の版の共有ファイル・「自動塗り設定を含める」を外した共有
  /// ファイル）。読めない設定は記録して飛ばす（作品は読める。読めない1件の
  /// ために作品を受け取れなくしない）。
  static List<AutofillPreset> _bundledAutofillPresets(Archive archive) {
    final entry = archive.findFile(autofillPresetsEntry);
    if (entry == null) return const [];
    try {
      final list = jsonDecode(utf8.decode(entry.content as List<int>));
      if (list is! List) throw const FormatException('自動塗り設定の形が不正です');
      final presets = <AutofillPreset>[];
      for (final json in list) {
        try {
          presets.add(AutofillPreset.fromJson(json as Map<String, dynamic>));
        } catch (error, stackTrace) {
          AppErrorReporter.record(error, stackTrace);
        }
      }
      return presets;
    } catch (error, stackTrace) {
      AppErrorReporter.record(error, stackTrace);
      return const [];
    }
  }

  // ─── シリアライズ ─────────────────────────────────────────────────────

  /// The work's settings and scenes as [sameContent] compares them (all of
  /// the content but the picture tiles).
  static String contentSignature(Project project, List<Scene> scenes) =>
      jsonEncode({
        'fps': project.fps,
        'durationSeconds': project.durationSeconds,
        'backgroundColor': project.backgroundColor,
        'exportWidth': project.exportWidth,
        'exportHeight': project.exportHeight,
        'drawingAreaScale': project.drawingAreaScale,
        'enabledAutofillPresetIds': project.enabledAutofillPresetIds,
        'makingEnabled': project.makingEnabled,
        if (project.smartAutofillGuide != null)
          'smartAutofillGuide': project.smartAutofillGuide!.toJson(),
        if (project.hideEndCard != null) 'hideEndCard': project.hideEndCard,
        'scenes': [
          for (final scene in [
            ...scenes,
          ]..sort((x, y) => x.index.compareTo(y.index)))
            {'id': scene.id, ..._serializeScene(scene)},
        ],
      });

  /// [contentSignature] of the work file of [projectId] (its settings and
  /// scenes; the tiles are not read). Null when the file cannot be read.
  static Future<String?> workFileContentSignature(String projectId) async {
    try {
      final dir = await _projectDir(projectId);
      final data = await load(
        '${dir.path}/$projectId.niapro',
        withTiles: false,
        limits: ArchiveLimits.ownWork,
      );
      return contentSignature(data.project, data.scenes);
    } catch (_) {
      return null;
    }
  }

  /// 2つの作品の中身（作品の設定・シーン・絵）が同じか。名前・ID・日時・
  /// 整理（お気に入り・フォルダ・タグ・共有の印・サムネイル）・制作時間・
  /// 同梱素材・フォントは比べない（引き継ぎで、同じ作品をもう一度足さない
  /// ために使う）。
  static bool sameContent(NiaproData a, NiaproData b) {
    String settingsAndScenes(NiaproData d) =>
        contentSignature(d.project, d.scenes);
    if (settingsAndScenes(a) != settingsAndScenes(b)) return false;
    // 絵の無いレイヤー（タイルが空）は保存に書かれないので数えない。
    Map<String, Map<String, Uint8List>> painted(
      Map<String, Map<String, Uint8List>> tiles,
    ) => {
      for (final entry in tiles.entries)
        if (entry.value.isNotEmpty) entry.key: entry.value,
    };
    final tilesA = painted(a.tileData);
    final tilesB = painted(b.tileData);
    if (tilesA.length != tilesB.length) return false;
    for (final entry in tilesA.entries) {
      final other = tilesB[entry.key];
      if (other == null || other.length != entry.value.length) return false;
      for (final tile in entry.value.entries) {
        final bytes = other[tile.key];
        if (bytes == null || bytes.length != tile.value.length) return false;
        for (var i = 0; i < bytes.length; i++) {
          if (bytes[i] != tile.value[i]) return false;
        }
      }
    }
    return true;
  }

  static Map<String, dynamic> _serializeManifest(
    Project p, {
    DateTime? updatedAt,
  }) => {
    'id': p.id,
    'name': p.name,
    'fps': p.fps,
    'durationSeconds': p.durationSeconds,
    'backgroundColor': p.backgroundColor,
    'exportWidth': p.exportWidth,
    'exportHeight': p.exportHeight,
    'drawingAreaScale': p.drawingAreaScale,
    'makingEnabled': p.makingEnabled,
    'createdAt': p.createdAt.toIso8601String(),
    'updatedAt': (updatedAt ?? DateTime.now()).toIso8601String(),
    'totalWorkSeconds': p.totalWorkSeconds,
    'appVersion': currentAppVersion,
    // お気に入り登録・フォルダ管理・タグはホーム画面の永続状態の
    // 一部であり、マニフェストへ保存しないとアプリ再起動のたびに失われる。
    'isFavorite': p.isFavorite,
    'folderId': p.folderId,
    'sharedFolderId': p.sharedFolderId,
    'isSharedImport': p.isSharedImport,
    'enabledAutofillPresetIds': p.enabledAutofillPresetIds,
    if (p.smartAutofillGuide != null)
      'smartAutofillGuide': p.smartAutofillGuide!.toJson(),
    if (p.hideEndCard != null) 'hideEndCard': p.hideEndCard,
    'tags': p.tags,
    'thumbnailPath': p.thumbnailPath,
    'thumbnailMode': p.thumbnailMode,
    'thumbnailFrameSceneId': p.thumbnailFrameSceneId,
    'thumbnailFrameIndex': p.thumbnailFrameIndex,
    'thumbnailLastSceneId': p.thumbnailLastSceneId,
    'thumbnailLastFrameIndex': p.thumbnailLastFrameIndex,
  };

  static Map<String, dynamic> _serializeScene(Scene scene) => {
    'name': scene.name,
    'frames': _serializeFrames(scene.frames),
    'cameraKeyframes': scene.cameraKeyframes
        .map(
          (k) => {
            'frameIndex': k.frameIndex,
            'x': k.x,
            'y': k.y,
            'zoom': k.zoom,
            'rotation': k.rotation,
            if (k.easing != LayerKeyframeEasing.linear) 'easing': k.easing.name,
            if (k.exactFrame case final exact?
                when exact.isFinite && exact != k.frameIndex)
              'exactFrame': exact,
          },
        )
        .toList(),
    'effectFilters': scene.effectFilters
        .map(
          (e) => {
            'id': e.id,
            'type': e.type.name,
            if (e.name != null) 'name': e.name,
            'startFrame': e.startFrame,
            'endFrame': e.endFrame,
            'enabled': e.enabled,
            'param1': e.param1,
            'param2': e.param2,
            'param3': e.param3,
            'param4': e.param4,
            'param5': e.param5,
            'fadeColor': e.fadeColor.toARGB32(),
            'pixelColorMode': e.pixelColorMode.name,
            'pixelExplicitColors': e.pixelExplicitColors,
            'pixelDither': e.pixelDither,
            'fadeIn': e.fadeIn,
            'hologramAutoRelief': e.hologramAutoRelief,
            if (e.type == EffectFilterType.customScatter)
              'scatter': e.scatter.toJson(),
            if (e.keyframes.isNotEmpty)
              'keyframes': e.keyframes.map((k) => k.toJson()).toList(),
          },
        )
        .toList(),
    'audioClips': scene.audioClips
        .map(
          (a) => {
            'id': a.id,
            'label': a.label,
            'materialId': a.materialId,
            'startFrame': a.startFrame,
            'lengthFrames': a.lengthFrames,
            'volume': a.volume,
            'fadeIn': a.fadeIn,
            'fadeOut': a.fadeOut,
            'sourceStartFrame': a.sourceStartFrame,
            if (a.sourceStartFraction != 0)
              'sourceStartFraction': a.sourceStartFraction,
            if (a.playbackRate != 1.0) 'playbackRate': a.playbackRate,
            if (a.pitchSemitones != 0) 'pitchSemitones': a.pitchSemitones,
            'trackRow': a.trackRow,
          },
        )
        .toList(),
    'imageRowNames': scene.imageRowNames,
    'videoRowNames': scene.videoRowNames,
    'audioRowNames': scene.audioRowNames,
    if (scene.textRowNames.isNotEmpty) 'textRowNames': scene.textRowNames,
    if (scene.videoRowDisplays.contains(VideoTrackDisplay.waveform))
      'videoRowDisplays': [for (final d in scene.videoRowDisplays) d.name],
    if (!scene.stack.isEmpty) 'stack': scene.stack.toJson(),
    // The scene's place in the project (moving a scene changes it; the id
    // keeps the number it was made with).
    'index': scene.index,
    'groups': scene.groups.map((g) => g.toJson()).toList(),
    'markers': scene.markers.map((m) => m.toJson()).toList(),
    if (scene.boneRig.bones.isNotEmpty ||
        scene.boneRig.poseKeyframes.isNotEmpty)
      'boneRig': scene.boneRig.toJson(),
  };

  static List<dynamic> _serializeFrames(List<Frame> frames) => frames
      .map(
        (f) => {
          'index': f.index,
          'layers': f.layers.map(_serializeLayer).toList(),
          if (f.held) 'held': true,
          if (f.commonSlots.isNotEmpty) 'commonSlots': f.commonSlots,
          if (f.hiddenCommon.isNotEmpty)
            'hiddenCommon': f.hiddenCommon.toList()..sort(),
        },
      )
      .toList();

  /// A layer as the work file writes it (the making records the layers of
  /// each step this way).
  static Map<String, dynamic> layerToJson(Layer layer) =>
      _serializeLayer(layer);

  /// A layer written by [layerToJson].
  static Layer layerFromJson(Map<String, dynamic> json) =>
      _deserializeLayer(json);

  static Map<String, dynamic> _serializeLayer(Layer l) => {
    'id': l.id,
    'name': l.name,
    if (l.id == 'Layer0001' || l.localizedStarterName)
      'localizedStarterName': l.localizedStarterName,
    'type': l.type.name,
    'opacity': l.opacity,
    'blendMode': l.blendMode.name,
    'isVisible': l.isVisible,
    'isLocked': l.isLocked,
    'opacityLocked': l.opacityLocked,
    'hasClipping': l.hasClipping,
    'parentFolderId': l.parentFolderId,
    if (l.parentLayerId != null) 'parentLayerId': l.parentLayerId,
    'needsAutofillUpdate': l.needsAutofillUpdate,
    'partId': l.partId,
    if (l.smartAutofill) 'smartAutofill': true,
    'rangeMode': l.rangeMode.name,
    'rangeStart': l.rangeStart,
    'rangeEnd': l.rangeEnd,
    'rangeSceneId': l.rangeSceneId,
    'isExpanded': l.isExpanded,
    'materialId': l.materialId,
    'sourceTrimStart': l.sourceTrimStart,
    'sourceTrimEnd': l.sourceTrimEnd,
    if (l.sourceTrimStartFraction != 0)
      'sourceTrimStartFraction': l.sourceTrimStartFraction,
    if (l.playbackRate != 1.0) 'playbackRate': l.playbackRate,
    if (!l.videoSoundFollowsSpeed) 'videoSoundFollowsSpeed': false,
    if (l.videoPitchSemitones != 0)
      'videoPitchSemitones': l.videoPitchSemitones,
    'videoVolume': l.videoVolume,
    'watermarkAssetId': l.watermarkAssetId,
    'watermarkAngle': l.watermarkAngle,
    'watermarkScale': l.watermarkScale,
    if (l.watermarkSource case final source?)
      'watermarkSource': source.toJson(),
    'trackRow': l.trackRow,
    if (l.commonSlot != null) 'commonSlot': l.commonSlot,
    if (l.keyframes.isNotEmpty)
      'keyframes': l.keyframes.map((k) => k.toJson()).toList(),
    if (l.textObject != null) 'textObject': _serializeTextObject(l.textObject!),
    if (l.mask != null) 'mask': l.mask!.toJson(),
    if (l.crop case final crop? when !crop.isFull) 'crop': crop.toJson(),
    if (l.regionEdits.isNotEmpty)
      'regionEdits': [for (final e in l.regionEdits) e.toJson()],
  };

  static Map<String, dynamic> _serializeTextObject(TextObject t) => {
    'id': t.id,
    'text': t.text,
    'fontFamily': t.fontFamily,
    'fontSize': t.fontSize,
    'color': t.color.toARGB32(),
    'isBold': t.isBold,
    'isItalic': t.isItalic,
    'lineHeight': t.lineHeight,
    'letterSpacing': t.letterSpacing,
    'direction': t.direction.name,
    'align': t.align.name,
    'positionX': t.position.dx,
    'positionY': t.position.dy,
    'rotation': t.rotation,
    'scale': t.scale,
    'opacity': t.opacity,
    if (t.outline != null)
      'outline': {
        'enabled': t.outline!.enabled,
        'color': t.outline!.color.toARGB32(),
        'width': t.outline!.width,
      },
  };

  // ─── デシリアライズ ───────────────────────────────────────────────────

  static Project _deserializeManifest(Map<String, dynamic> j) {
    final project = _projectFromManifest(j);
    final scale = project.drawingAreaScale;
    if (project.id.isEmpty ||
        project.fps < 1 ||
        project.fps > _maxFps ||
        project.durationSeconds < 0 ||
        project.durationSeconds > _maxDurationSeconds ||
        project.totalWorkSeconds < 0 ||
        project.totalWorkSeconds > _maxDurationSeconds ||
        project.exportWidth < 1 ||
        project.exportWidth > _maxExportEdge ||
        project.exportHeight < 1 ||
        project.exportHeight > _maxExportEdge ||
        !scale.isFinite ||
        scale <= 0 ||
        scale > _maxDrawingAreaScale ||
        project.drawingWidth > _maxDrawingEdge ||
        project.drawingHeight > _maxDrawingEdge) {
      throw const FormatException('manifest.json has an invalid value');
    }
    return project;
  }

  /// [restored] (a work as an automatic save holds it) with the changes made
  /// to the work since it was listed as [listed] (it is [current] now) kept:
  /// each field the manifest stores is [current]'s where it differs from
  /// [listed], [restored]'s otherwise. [sizeBytes] and [updatedAt] are given.
  static Project carryEditsSinceListing({
    required Project listed,
    required Project current,
    required Project restored,
    required int sizeBytes,
    required DateTime updatedAt,
  }) {
    final at = DateTime.fromMillisecondsSinceEpoch(0);
    final before = _serializeManifest(listed, updatedAt: at);
    final now = _serializeManifest(current, updatedAt: at);
    final merged = _serializeManifest(restored, updatedAt: at);
    for (final key in {...before.keys, ...now.keys}) {
      if (jsonEncode(now[key]) == jsonEncode(before[key])) continue;
      if (now.containsKey(key)) {
        merged[key] = now[key];
      } else {
        merged.remove(key);
      }
    }
    return _projectFromManifest(
      merged,
    ).copyWith(sizeBytes: sizeBytes, updatedAt: updatedAt);
  }

  static Project _projectFromManifest(Map<String, dynamic> j) => Project(
    id: j['id'] as String,
    name: j['name'] as String,
    hideEndCard: j['hideEndCard'] is bool ? j['hideEndCard'] as bool : null,
    fps: j['fps'] as int,
    durationSeconds: j['durationSeconds'] as int,
    backgroundColor: j['backgroundColor'] as int,
    exportWidth: j['exportWidth'] as int? ?? 1920,
    exportHeight: j['exportHeight'] as int? ?? 1080,
    drawingAreaScale: (j['drawingAreaScale'] as num?)?.toDouble() ?? 1.0,
    makingEnabled: j['makingEnabled'] as bool? ?? false,
    createdAt: DateTime.parse(j['createdAt'] as String),
    updatedAt: DateTime.parse(j['updatedAt'] as String),
    totalWorkSeconds: j['totalWorkSeconds'] as int? ?? 0,
    isFavorite: j['isFavorite'] as bool? ?? false,
    folderId: j['folderId'] as String?,
    sharedFolderId: j['sharedFolderId'] as String?,
    isSharedImport: j['isSharedImport'] as bool? ?? false,
    enabledAutofillPresetIds: (j['enabledAutofillPresetIds'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    smartAutofillGuide: SmartAutofillGuide.fromJson(j['smartAutofillGuide']),
    tags: (j['tags'] as List<dynamic>? ?? const [])
        .map((e) => e as String)
        .toList(),
    thumbnailPath: j['thumbnailPath'] as String?,
    thumbnailMode: j['thumbnailMode'] as String? ?? 'latest',
    thumbnailFrameSceneId: j['thumbnailFrameSceneId'] as String?,
    thumbnailFrameIndex: j['thumbnailFrameIndex'] as int?,
    thumbnailLastSceneId: j['thumbnailLastSceneId'] as String?,
    thumbnailLastFrameIndex: j['thumbnailLastFrameIndex'] as int?,
  );

  /// シーンファイル（frames.json）を読み込む。新形式は
  /// `{'name': ..., 'frames': [...]}`、旧形式（nameフィールド追加前）は
  /// フレーム配列そのもの。どちらも読み込めるようにする。
  static (
    String?,
    List<Frame>,
    List<CameraKeyframe>,
    List<EffectFilterInstance>,
    List<AudioClip>,
    List<String?>,
    List<String?>,
    List<String?>,
    List<LayerGroup>,
    List<TimelineMarker>,
    BoneRig,
  )
  _deserializeScene(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      final name = decoded['name'] as String?;
      final frames = _deserializeFrames(decoded['frames'] as List<dynamic>);
      final cameraJson =
          decoded['cameraKeyframes'] as List<dynamic>? ?? const [];
      final cameraKeyframes = cameraJson
          .map(
            (j) => CameraKeyframe(
              frameIndex: (j as Map<String, dynamic>)['frameIndex'] as int,
              x: _finiteValue(j['x'], 0),
              y: _finiteValue(j['y'], 0),
              zoom: _finiteValue(j['zoom'], 1.0, min: 0.001, max: 1000),
              rotation: _finiteValue(j['rotation'], 0),
              easing: LayerKeyframeEasing.values.firstWhere(
                (e) => e.name == j['easing'],
                orElse: () => LayerKeyframeEasing.linear,
              ),
              exactFrame: switch (j['exactFrame']) {
                final num exact when exact.isFinite => exact.toDouble(),
                _ => null,
              },
            ),
          )
          .toList();
      final effectJson = decoded['effectFilters'] as List<dynamic>? ?? const [];
      final effectFilters = effectJson.map((j) {
        final m = j as Map<String, dynamic>;
        return EffectFilterInstance(
          id: m['id'] as String,
          type: EffectFilterType.values.byName(m['type'] as String),
          name: m['name'] is String ? m['name'] as String : null,
          startFrame: m['startFrame'] as int,
          endFrame: m['endFrame'] as int,
          enabled: m['enabled'] as bool? ?? true,
          param1: _effectParam(m['param1'], 5.0),
          param2: _effectParam(m['param2'], 50.0),
          param3: _effectParam(m['param3'], 2.0),
          param4: _effectParam(m['param4'], 0.0),
          param5: _effectParam(m['param5'], 255.0),
          fadeColor: Color(m['fadeColor'] as int? ?? 0xFF000000),
          pixelColorMode: PixelColorMode.values.firstWhere(
            (e) => e.name == m['pixelColorMode'],
            orElse: () => PixelColorMode.count,
          ),
          pixelExplicitColors: switch (m['pixelExplicitColors']) {
            final List list => [
              for (final e in list.take(4096))
                if (e is num && e.isFinite) e.toInt() & 0xFFFFFFFF,
            ],
            _ => const [0xFF000000],
          },
          pixelDither: m['pixelDither'] as bool? ?? true,
          fadeIn: m['fadeIn'] == true,
          hologramAutoRelief: m['hologramAutoRelief'] == true,
          // Projects saved before the star colour rode in the scatter
          // settings keep it in fadeColor alone; adopt it so the colour
          // row and presets show the colour actually drawn.
          scatter: m['scatter'] is Map
              ? () {
                  final parsed = CustomScatterSettings.fromJson(
                    m['scatter'] as Map,
                  );
                  return (m['scatter'] as Map).containsKey('colorArgb')
                      ? parsed
                      : parsed.copyWith(
                          colorArgb: m['fadeColor'] as int? ?? 0xFFFFC94A,
                        );
                }()
              : const CustomScatterSettings(),
          keyframes: switch (m['keyframes']) {
            final List list => [
              for (final k in list.take(512)) ?FilterKeyframe.fromJson(k),
            ]..sort((a, b) => a.frameIndex.compareTo(b.frameIndex)),
            _ => const <FilterKeyframe>[],
          },
        );
      }).toList();
      final audioJson = decoded['audioClips'] as List<dynamic>? ?? const [];
      final audioClips = audioJson.map((j) {
        final m = j as Map<String, dynamic>;
        return AudioClip(
          id: m['id'] as String,
          label: m['label'] as String,
          materialId: m['materialId'] as String?,
          startFrame: m['startFrame'] as int,
          lengthFrames: m['lengthFrames'] as int,
          volume: _clipValue(m['volume'], 1.0, 1.0),
          fadeIn: _clipValue(m['fadeIn'], 0.0, 5.0),
          fadeOut: _clipValue(m['fadeOut'], 0.0, 5.0),
          sourceStartFrame: m['sourceStartFrame'] as int? ?? 0,
          sourceStartFraction: _sourceFraction(m['sourceStartFraction']),
          playbackRate: _playbackRate(m['playbackRate']),
          pitchSemitones: _pitchSemitones(m['pitchSemitones']),
          trackRow: m['trackRow'] as int? ?? 0,
        );
      }).toList();
      final imageRowNames =
          (decoded['imageRowNames'] as List<dynamic>? ?? const [])
              .map((e) => e as String?)
              .toList();
      final videoRowNames =
          (decoded['videoRowNames'] as List<dynamic>? ?? const [])
              .map((e) => e as String?)
              .toList();
      final audioRowNames =
          (decoded['audioRowNames'] as List<dynamic>? ?? const [])
              .map((e) => e as String?)
              .toList();
      final groupsJson = decoded['groups'] as List<dynamic>? ?? const [];
      final groups = groupsJson
          .map((j) => LayerGroup.fromJson(j as Map<String, dynamic>))
          .toList();
      final markersJson = decoded['markers'] as List<dynamic>? ?? const [];
      final markers = markersJson
          .map((j) => TimelineMarker.fromJson(j as Map<String, dynamic>))
          .toList();
      final boneRigJson = decoded['boneRig'];
      final boneRig = boneRigJson is Map<String, dynamic>
          ? BoneRig.fromJson(boneRigJson)
          : const BoneRig();
      return (
        name,
        frames,
        cameraKeyframes,
        effectFilters,
        audioClips,
        imageRowNames,
        videoRowNames,
        audioRowNames,
        groups,
        markers,
        boneRig,
      );
    }
    return (
      null,
      _deserializeFrames(decoded as List<dynamic>),
      const <CameraKeyframe>[],
      const <EffectFilterInstance>[],
      const <AudioClip>[],
      const <String?>[],
      const <String?>[],
      const <String?>[],
      const <LayerGroup>[],
      const <TimelineMarker>[],
      const BoneRig(),
    );
  }

  static List<Frame> _deserializeFrames(List<dynamic> json) => [
    for (final (position, f) in json.indexed) _deserializeFrame(f, position),
  ];

  static Frame _deserializeFrame(dynamic f, int position) {
    final map = f as Map<String, dynamic>;
    return Frame(
      index: map['index'] as int,
      layers: (map['layers'] as List<dynamic>)
          .map((l) => _deserializeLayer(l as Map<String, dynamic>))
          .toList(),
      // The first frame has no drawing before it to hold.
      held: position > 0 && map['held'] == true,
      commonSlots: {
        if (map['commonSlots'] case final Map<String, dynamic> slots)
          for (final MapEntry(:key, :value) in slots.entries)
            if (value is num && value.isFinite) key: value.toInt(),
      },
      hiddenCommon: {
        if (map['hiddenCommon'] case final List<dynamic> hidden)
          for (final id in hidden)
            if (id is String) id,
      },
    );
  }

  static Layer _deserializeLayer(Map<String, dynamic> j) => Layer(
    id: j['id'] as String,
    name: j['name'] as String,
    localizedStarterName:
        j['localizedStarterName'] as bool? ??
        (j['id'] == 'Layer0001' &&
            j['name'] == 'レイヤー1' &&
            j['type'] == 'normal'),
    type: LayerType.values.firstWhere(
      (e) => e.name == j['type'],
      orElse: () => LayerType.normal,
    ),
    opacity: (j['opacity'] as int? ?? 100).clamp(0, 100),
    blendMode: LayerBlendMode.values.firstWhere(
      (e) => e.name == j['blendMode'],
      orElse: () => LayerBlendMode.normal,
    ),
    isVisible: j['isVisible'] as bool? ?? true,
    isLocked: j['isLocked'] as bool? ?? false,
    opacityLocked: j['opacityLocked'] as bool? ?? false,
    hasClipping: j['hasClipping'] as bool? ?? false,
    parentFolderId: j['parentFolderId'] as String?,
    parentLayerId: j['parentLayerId'] as String?,
    needsAutofillUpdate: j['needsAutofillUpdate'] as bool? ?? false,
    partId: j['partId'] as String?,
    smartAutofill: j['smartAutofill'] == true,
    rangeMode: LayerRangeMode.values.firstWhere(
      (e) => e.name == j['rangeMode'],
      orElse: () => LayerRangeMode.allFrames,
    ),
    rangeStart: j['rangeStart'] as int?,
    rangeEnd: j['rangeEnd'] as int?,
    rangeSceneId: j['rangeSceneId'] as String?,
    isExpanded: j['isExpanded'] as bool? ?? true,
    materialId: j['materialId'] as String?,
    sourceTrimStart: j['sourceTrimStart'] as int?,
    sourceTrimEnd: j['sourceTrimEnd'] as int?,
    sourceTrimStartFraction: _sourceFraction(j['sourceTrimStartFraction']),
    playbackRate: _playbackRate(j['playbackRate']),
    videoSoundFollowsSpeed: j['videoSoundFollowsSpeed'] != false,
    videoPitchSemitones: _pitchSemitones(j['videoPitchSemitones']),
    videoVolume: _finiteValue(j['videoVolume'], 1.0, min: 0, max: 1),
    watermarkAssetId: j['watermarkAssetId'] as String?,
    watermarkAngle: _finiteValue(j['watermarkAngle'], 0, min: -180, max: 180),
    watermarkScale: _finiteValue(j['watermarkScale'], 0.25, min: 0.05, max: 1),
    watermarkSource: PlacedWatermarkSource.fromJson(j['watermarkSource']),
    trackRow: j['trackRow'] as int? ?? 0,
    commonSlot: switch (j['commonSlot']) {
      final num slot when slot.isFinite && slot >= 0 => slot.toInt(),
      _ => null,
    },
    keyframes: (j['keyframes'] as List<dynamic>? ?? const [])
        .map((k) => LayerKeyframe.fromJson(k as Map<String, dynamic>))
        .toList(),
    textObject: j['textObject'] != null
        ? _deserializeTextObject(j['textObject'] as Map<String, dynamic>)
        : null,
    mask: LayerMask.fromJson(j['mask']),
    crop: LayerCrop.fromJson(j['crop']),
    regionEdits: LayerRegionEdit.listFromJson(j['regionEdits']),
  );

  static TextObject _deserializeTextObject(Map<String, dynamic> j) {
    final outlineMap = j['outline'] as Map<String, dynamic>?;
    return TextObject(
      id: j['id'] as String,
      text: j['text'] as String,
      fontFamily: j['fontFamily'] as String? ?? 'Roboto',
      fontSize: _finiteValue(j['fontSize'], 24, min: 0.1, max: 10000),
      color: Color(j['color'] as int),
      isBold: j['isBold'] as bool? ?? false,
      isItalic: j['isItalic'] as bool? ?? false,
      lineHeight: _finiteValue(j['lineHeight'], 1.2, min: 0, max: 100),
      letterSpacing: _finiteValue(
        j['letterSpacing'],
        0,
        min: -10000,
        max: 10000,
      ),
      direction: TextWritingDirection.values.firstWhere(
        (e) => e.name == j['direction'],
        orElse: () => TextWritingDirection.horizontal,
      ),
      align: TextAlign.values.firstWhere(
        (e) => e.name == j['align'],
        orElse: () => TextAlign.left,
      ),
      position: Offset(
        _finiteValue(j['positionX'], 0),
        _finiteValue(j['positionY'], 0),
      ),
      rotation: _finiteValue(j['rotation'], 0),
      scale: _finiteValue(j['scale'], 1.0, min: 0.001, max: 1000),
      opacity: _finiteValue(j['opacity'], 1.0, min: 0, max: 1),
      outline: outlineMap != null
          ? TextOutline(
              enabled: outlineMap['enabled'] as bool? ?? false,
              color: Color(outlineMap['color'] as int),
              width: _finiteValue(outlineMap['width'], 3, min: 0, max: 1000),
            )
          : null,
    );
  }

  // ─── ヘルパー ─────────────────────────────────────────────────────────

  static Future<Directory> _projectDir(String projectId) async {
    final base = await appDocumentsDirectory();
    final dir = Directory('${base.path}/niarim/projects/$projectId');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  static Future<String> projectsBasePath() async {
    final base = await appDocumentsDirectory();
    return '${base.path}/niarim/projects';
  }
}

/// Where an automatic save copies its unchanged tiles from
/// ([NiaproSerializer.saveAutosaveFrom]).
class AutosaveBase {
  const AutosaveBase.slot(int this.slotIndex);
  const AutosaveBase._workFile() : slotIndex = null;

  /// The work file (its tiles are the ones not changed since it was saved).
  static const workFile = AutosaveBase._workFile();

  /// The automatic save slot copied from; null for the work file.
  final int? slotIndex;
}

/// A tile entry read from a work file: its pixels and whether reading them
/// had to repair them.
class _ReadTile {
  _ReadTile(this.file, Uint8List pixels, this.repaired) : _pixels = pixels;

  /// [file] read as [earlier] was (the same pixels), with its own [repaired].
  _ReadTile.sharing(this.file, _ReadTile earlier, this.repaired)
    : _pixels = earlier._pixels,
      stored = earlier.stored;

  final ArchiveFile file;
  final bool repaired;

  /// The pixels, or null once they are held by [stored] only.
  Uint8List? _pixels;

  /// The tile made of these pixels for [TileManager.importStoredTiles].
  StoredTile? stored;

  /// The pixels (expanded again from [stored] when it keeps them compressed;
  /// not kept).
  Uint8List get pixels => _pixels ?? TileManager.readTilePixels(stored!);
}

class NiaproData {
  final Project project;
  final List<Scene> scenes;
  final Map<String, Map<String, Uint8List>> tileData;
  // 同梱素材（.niashareに同梱された画像/動画/音声の実ファイル）。
  // 通常の.niapro読み込みでは常に空。
  final Map<String, Uint8List> materialFiles;
  final String? materialsManifest;
  // 同梱フォント（.niashareに同梱されたユーザー追加フォントの実
  // ファイル）。通常の.niapro読み込みでは常に空。
  final Map<String, Uint8List> fontFiles;
  final String? fontsManifest;

  /// .niashareに同梱した自動塗り設定（IDのまま）。通常の.niapro・同梱しない
  /// 共有ファイルでは空。
  final List<AutofillPreset> autofillPresets;

  /// The file whose picture tiles were not read ([tileData] is empty then),
  /// or null when [tileData] holds the tiles.
  final String? tilesLeftIn;

  /// The file listed by [NiaproSerializer.listWorkFile] whose picture tiles
  /// are still to be checked ([NiaproSerializer.checkListedTiles]); null when
  /// every entry was checked.
  final UncheckedWorkFile? tilesUnchecked;

  bool get hasEditableFrames =>
      scenes.isNotEmpty && scenes.every((scene) => scene.frames.isNotEmpty);

  const NiaproData({
    required this.project,
    required this.scenes,
    required this.tileData,
    this.materialFiles = const {},
    this.materialsManifest,
    this.fontFiles = const {},
    this.fontsManifest,
    this.autofillPresets = const [],
    this.tilesLeftIn,
    this.tilesUnchecked,
  });

  /// [project]・[scenes]・[autofillPresets]を替えた写し（ほかはそのまま）。
  NiaproData copyWith({
    Project? project,
    List<Scene>? scenes,
    List<AutofillPreset>? autofillPresets,
  }) => NiaproData(
    project: project ?? this.project,
    scenes: scenes ?? this.scenes,
    tileData: tileData,
    materialFiles: materialFiles,
    materialsManifest: materialsManifest,
    fontFiles: fontFiles,
    fontsManifest: fontsManifest,
    autofillPresets: autofillPresets ?? this.autofillPresets,
    tilesLeftIn: tilesLeftIn,
    tilesUnchecked: tilesUnchecked,
  );

  NiaproData withTilesLeftIn(String filePath, {UncheckedWorkFile? unchecked}) =>
      NiaproData(
        project: project,
        scenes: scenes,
        tileData: tileData,
        materialFiles: materialFiles,
        materialsManifest: materialsManifest,
        fontFiles: fontFiles,
        fontsManifest: fontsManifest,
        autofillPresets: autofillPresets,
        tilesLeftIn: filePath,
        tilesUnchecked: unchecked,
      );
}

/// A work file listed before its picture tiles were checked
/// ([NiaproSerializer.listWorkFile]): where it is, and its size and time of
/// change when it was listed.
class UncheckedWorkFile {
  UncheckedWorkFile(this.path, this.size, DateTime modified)
    : modifiedMicros = modified.microsecondsSinceEpoch;

  final String path;
  final int size;
  final int modifiedMicros;

  /// Whether [file] is as it was listed (nothing wrote it since). Throws
  /// when it cannot be looked at.
  bool sameAs(File file) =>
      file.lengthSync() == size &&
      file.lastModifiedSync().microsecondsSinceEpoch == modifiedMicros;
}

/// What [NiaproSerializer.checkListedTiles] found.
enum ListedTilesCheck {
  /// Every entry expands to the size it declares.
  whole,

  /// An entry does not: the file is damaged as it was listed.
  damaged,

  /// The file is not the one listed any more.
  changed,

  /// The file could not be read.
  unreadable,
}

/// A saved playback speed; a missing, non-numeric or out-of-range value
/// (an older project, a damaged file) plays at normal speed.
double _playbackRate(Object? value) {
  final rate = value is num ? value.toDouble() : 1.0;
  return isValidPlaybackRate(rate) ? rate : 1.0;
}

/// A saved pitch change; a missing, non-numeric or out-of-range value (an
/// older project, a damaged file) keeps the sound's own pitch.
double _pitchSemitones(Object? value) {
  final semitones = value is num ? value.toDouble() : 0.0;
  return isValidPitchSemitones(semitones) ? semitones : 0.0;
}

/// A saved fraction of a source frame, 0 when missing or outside [0, 1).
double _sourceFraction(Object? value) {
  final fraction = value is num ? value.toDouble() : 0.0;
  return fraction.isFinite && fraction >= 0 && fraction < 1 ? fraction : 0.0;
}

/// A saved effect parameter: a non-numeric or non-finite value (1e999 in
/// a hand-edited file reads as infinity) takes [fallback], and a huge
/// finite one is brought to where rounding it cannot overflow. The
/// sliders and the engine clamp to each effect's own range from there.
double _effectParam(Object? value, double fallback) {
  if (value is! num || !value.isFinite) return fallback;
  return value.toDouble().clamp(-1000000, 1000000).toDouble();
}

/// A saved clip volume or fade, in the range its slider offers.
double _clipValue(Object? value, double fallback, double max) {
  if (value is! num || !value.isFinite) return fallback;
  return value.toDouble().clamp(0, max).toDouble();
}

/// A saved scene/layer/text number: a non-numeric or non-finite value
/// (1e999 in a hand-edited file reads as infinity, which then cannot be
/// written back as JSON and stops every later save) takes [fallback], and
/// a finite one is brought into [min]..[max], the range the app writes.
double _finiteValue(
  Object? value,
  double fallback, {
  double min = -1000000,
  double max = 1000000,
}) {
  if (value is! num || !value.isFinite) return fallback;
  return value.toDouble().clamp(min, max).toDouble();
}
