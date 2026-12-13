import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/downloadable_font.dart';
import '../models/font_asset.dart';
import '../utils/tolerant_preferences.dart';
import 'app_directories.dart';
import 'storage_info_service.dart';

/// フォント管理サービス（ユーザーフォント追加）。
/// アプリ全体で共有するFonts/フォルダにTTF/OTFを保存し、FontLoaderで
/// Flutterへ登録することでテキストツールのフォント選択に利用可能にする。
/// プロジェクトとは独立して管理する（引き継ぎ・フォント共有の対象）。
class FontService extends ChangeNotifier {
  final List<FontAsset> _fonts = [];
  int _counter = 0;
  List<DownloadableFontEntry> _catalog = const [];
  Future<List<DownloadableFontEntry>>? _catalogLoading;
  bool _catalogLoaded = false;
  final Map<String, Future<void>> _downloads = {};
  bool _disposed = false;

  List<FontAsset> get fonts => List.unmodifiable(_fonts);

  /// 追加フリーフォントカタログ（オンデマンドダウンロード対象、約2100書体。
  /// assets/font_catalog/font_catalog.jsonから読み込む）。[loadCatalog]が
  /// 終わるまでは空。
  List<DownloadableFontEntry> get catalog => List.unmodifiable(_catalog);

  /// [loadCatalog]が終わったか（読めなかったときも真。一覧は空のまま）。
  bool get catalogLoaded => _catalogLoaded;

  /// カタログを読む（初めて呼んだときだけ読み、終わったら知らせる）。
  ///
  /// 約0.7MBのJSONなので起動（[init]）では読まず、一覧を開いたときに読む。
  /// 読めなかったときは空の一覧で終わり、次に呼んだときに読み直す。
  Future<List<DownloadableFontEntry>> loadCatalog() {
    return _catalogLoading ??= () async {
      final list = await loadDownloadableFontCatalog();
      _catalog = list;
      _catalogLoaded = true;
      if (list.isEmpty) _catalogLoading = null;
      if (!_disposed) notifyListeners();
      return list;
    }();
  }

  /// [id]のカタログのフォントをダウンロードしている途中か。
  bool isDownloading(String id) => _downloads.containsKey(id);

  /// [displayName]からFontLoaderへ登録したファミリー名を得る（IDベースで一意）。
  String familyNameOf(FontAsset asset) => 'UserFont_${asset.id}';

  static const _prefsKey = 'user_fonts';
  static const _nextIdKey = 'user_font_next_id';

  /// Largest font file taken in (the catalog's largest is about 59MB).
  /// A download or shared bundle beyond this is not a font this app
  /// offered, and reading it whole would exhaust memory on low-end
  /// devices.
  static const int maxFontBytes = 96 * 1024 * 1024;

  /// A stored file name is a plain name inside the Fonts folder, never
  /// a path: a shared bundle or damaged save naming `../../x` must not
  /// write or delete outside that folder.
  static String? _safeFileName(String fileName) {
    final base = fileName.split(RegExp(r'[\\/]')).last.trim();
    if (base.isEmpty || base == '.' || base == '..') return null;
    final lower = base.toLowerCase();
    if (!lower.endsWith('.ttf') && !lower.endsWith('.otf')) return null;
    return base;
  }

  File? _fontFile(Directory dir, FontAsset font) {
    final safe = _safeFileName(font.fileName);
    return safe == null ? null : File('${dir.path}/$safe');
  }

  Future<Directory> _fontsDir() async {
    final base = await appDocumentsDirectory();
    final dir = Directory('${base.path}/niarim/Fonts');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _counter = (prefs.readInt(_nextIdKey) ?? 0).clamp(0, 1 << 53);
      final raw = prefs.readString(_prefsKey);
      if (raw != null) {
        // One damaged entry must not lose every other font (it used to
        // throw here and skip registration for the whole list).
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final seen = <String>{};
          for (final entry in decoded) {
            try {
              if (entry is! Map<String, dynamic>) continue;
              final font = FontAsset.fromJson(entry);
              if (_safeFileName(font.fileName) == null) continue;
              if (!seen.add(font.id)) continue;
              _fonts.add(font);
            } catch (_) {
              continue;
            }
          }
        }
        for (final f in _fonts) {
          final n = int.tryParse(f.id.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
          if (n >= _counter) _counter = n + 1;
        }
      }
      // 起動のたびにFontLoaderへ再登録する（登録状態はプロセス単位で消えるため）。
      // 1件が破損していても他のフォントの登録は継続する。
      final dir = await _fontsDir();
      for (final font in _fonts) {
        final file = _fontFile(dir, font);
        if (file == null || !file.existsSync()) continue;
        try {
          await _registerFont(font, file);
        } catch (_) {
          // 破損フォント：このフォントの登録のみスキップして続行
        }
      }
    } catch (_) {
      // 読み込み失敗時はフォントなしとして続行
    }
  }

  Future<void> _registerFont(FontAsset asset, File file) async {
    final bytes = await file.readAsBytes();
    // FontLoader.load()は壊れたバイト列でも必ず例外を投げるとは限らない
    // （プラットフォーム／実行環境依存）。素通りすると「追加できたのに
    // その字だけ別のフォントで描かれる」状態になり、ユーザーからは
    // 原因が分からない。先にsfntの構造だけ自前で確かめる。
    if (!_looksLikeSfnt(bytes)) throw FontCorruptedException();
    final loader = FontLoader(familyNameOf(asset))
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  }

  /// TTF/OTFとして最低限の体裁が整っているかを見る。
  ///
  /// 先頭のsfntVersionと、テーブルディレクトリの各エントリが実ファイル長の
  /// 内側を指しているかだけを確認する簡易チェック。字形の中身までは見ない
  /// （拡張子を付け替えただけのファイル・途中で切れたファイルを弾くのが
  /// 目的）。
  static bool _looksLikeSfnt(Uint8List bytes) {
    if (bytes.length < 12) return false;
    final data = ByteData.sublistView(bytes);
    final version = data.getUint32(0);
    const trueType = 0x00010000;
    const otto = 0x4F54544F; // 'OTTO'（CFFアウトライン）
    const trueTag = 0x74727565; // 'true'（旧Mac系TrueType）
    const ttcf = 0x74746366; // 'ttcf'（コレクション）
    if (version == ttcf) return bytes.length >= 16;
    if (version != trueType && version != otto && version != trueTag) {
      return false;
    }
    final numTables = data.getUint16(4);
    if (numTables == 0) return false;
    final directoryEnd = 12 + numTables * 16;
    if (bytes.length < directoryEnd) return false;
    for (var i = 0; i < numTables; i++) {
      final entry = 12 + i * 16;
      final offset = data.getUint32(entry + 8);
      final length = data.getUint32(entry + 12);
      if (offset > bytes.length || length > bytes.length - offset) {
        return false;
      }
    }
    return true;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_nextIdKey, _counter);
      await prefs.setString(
        _prefsKey,
        jsonEncode(_fonts.map((f) => f.toJson()).toList()),
      );
    } catch (_) {
      // 保存失敗時も続行
    }
  }

  /// TTF/OTFファイルを追加する。対応形式以外はnullを返す
  /// （「このフォントは読み込めません。」）。読み込みはできても登録（パース）に
  /// 失敗した場合は[FontCorruptedException]を投げる
  /// （「フォントが破損しています。」）。
  Future<FontAsset?> addFont(String sourcePath, String displayName) async {
    final ext = sourcePath.split('.').last.toLowerCase();
    if (ext != 'ttf' && ext != 'otf') return null;
    try {
      if (await File(sourcePath).length() > maxFontBytes) return null;
    } catch (_) {
      return null;
    }
    final dir = await _fontsDir();
    final id = 'Font${(_counter++).toString().padLeft(4, '0')}';
    final fileName = '$id.$ext';
    final destFile = File('${dir.path}/$fileName');
    try {
      await File(sourcePath).copy(destFile.path);
    } catch (_) {
      return null;
    }
    final asset = FontAsset(
      id: id,
      displayName: displayName,
      fileName: fileName,
      sizeBytes: await destFile.length(),
      addedAt: DateTime.now(),
    );
    try {
      await _registerFont(asset, destFile);
    } catch (_) {
      // 破損フォント：コピーしたファイルを片付けてから通知する
      try {
        if (destFile.existsSync()) await destFile.delete();
      } catch (_) {}
      throw FontCorruptedException();
    }
    _fonts.add(asset);
    await _persist();
    notifyListeners();
    return asset;
  }

  /// フォントファイルの生データを取得する（プロジェクト共有時のフォント同梱に使用）。
  Future<Uint8List?> readFontBytes(FontAsset asset) async {
    final dir = await _fontsDir();
    final file = _fontFile(dir, asset);
    if (file == null || !file.existsSync()) return null;
    return file.readAsBytes();
  }

  /// 共有ファイル（.niashare）に同梱されたフォントを取り込む
  /// （「フォントを含める」を選択した場合のみフォントを同梱）。
  /// [id]・[fileName]を送信元と同じものに保つことで、familyNameOf()が
  /// 生成するファミリー名（インポートしたテキストレイヤーのfontFamilyが
  /// 参照する値）が送信元と一致し、正しくフォントが解決されるようにする。
  /// 既に同じIDのフォントが登録済みの場合は何もしない（重複防止）。
  Future<void> importBundledFont({
    required String id,
    required String displayName,
    required String fileName,
    required Uint8List bytes,
    String? licenseNotice,
  }) async {
    if (_fonts.any((f) => f.id == id)) return;
    if (bytes.isEmpty || bytes.length > maxFontBytes) return;
    // 受け取ったファイル名はフォルダの外を指すことがある（共有ファイルは
    // 他の人が作る）。名前だけを取り、TTF/OTF以外は受け取らない。
    final safeName = _safeFileName(fileName);
    if (safeName == null) return;
    // 別のフォントが同じファイル名を使っていれば（配布元の別のフォルダに同じ
    // 名前のファイルがある書体）、IDを付けた名前で保存する。上書きすると
    // 先に入れたフォントのファイルが入れ替わる。受け取ったファイルのIDは
    // 英数字だけにしてから付ける（フォルダの外を指す名前にしない）。
    final lower = safeName.toLowerCase();
    final storedName = _fonts.any((f) => f.fileName.toLowerCase() == lower)
        ? '${id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}_$safeName'
        : safeName;
    final dir = await _fontsDir();
    final destFile = File('${dir.path}/$storedName');
    try {
      await destFile.writeAsBytes(bytes);
    } catch (_) {
      return;
    }
    final asset = FontAsset(
      id: id,
      displayName: displayName,
      fileName: storedName,
      sizeBytes: bytes.length,
      addedAt: DateTime.now(),
      licenseNotice: licenseNotice,
    );
    try {
      await _registerFont(asset, destFile);
    } catch (_) {
      try {
        if (destFile.existsSync()) await destFile.delete();
      } catch (_) {}
      return;
    }
    _fonts.add(asset);
    final n = int.tryParse(id.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    if (n >= _counter) _counter = n + 1;
    await _persist();
    notifyListeners();
  }

  /// [entry]が既にダウンロード・登録済みかどうか（追加フリーフォント一覧の
  /// ダウンロードボタン表示に使用）。
  bool isCatalogFontDownloaded(DownloadableFontEntry entry) =>
      _fonts.any((f) => f.id == entry.id);

  /// カタログの追加フリーフォント（[DownloadableFontEntry]）をネットワーク
  /// 経由で取得し、[importBundledFont]と同じ仕組みで端末内に保存・登録する。
  /// 一度ダウンロードすれば以降はオフラインでも利用できる。
  /// 失敗時は[FontDownloadException]を投げる。同じフォントをダウンロード
  /// している途中に呼ぶと、その途中のダウンロードを待つ（設定の一覧と
  /// 文字の入力のフォントの選択の両方から押しても1回だけ取る）。
  Future<void> downloadCatalogFont(DownloadableFontEntry entry) {
    if (isCatalogFontDownloaded(entry)) return Future<void>.value();
    final running = _downloads[entry.id];
    if (running != null) return running;
    final download = _download(entry).whenComplete(() {
      _downloads.remove(entry.id);
      if (!_disposed) notifyListeners();
    });
    _downloads[entry.id] = download;
    notifyListeners();
    return download;
  }

  /// Reads [url] whole, giving up past [limit] bytes instead of
  /// holding an unbounded response in memory.
  static Future<Uint8List?> _readCapped(Uri url, int limit) async {
    final client = http.Client();
    try {
      final response = await client
          .send(http.Request('GET', url))
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) return null;
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 30),
      )) {
        builder.add(chunk);
        if (builder.length > limit) return null;
      }
      return builder.takeBytes();
    } finally {
      client.close();
    }
  }

  Future<void> _download(DownloadableFontEntry entry) async {
    final Uint8List? body;
    try {
      body = await _readCapped(Uri.parse(entry.sourceUrl), maxFontBytes);
    } catch (_) {
      throw const FontDownloadException(FontDownloadFailure.network);
    }
    if (body == null || body.isEmpty) {
      throw const FontDownloadException(FontDownloadFailure.unavailable);
    }
    try {
      await importBundledFont(
        id: entry.id,
        displayName: entry.displayName,
        fileName: entry.fileName,
        bytes: body,
        licenseNotice: await _readCatalogLicense(entry),
      );
    } catch (_) {
      throw const FontDownloadException(FontDownloadFailure.corrupted);
    }
    if (!isCatalogFontDownloaded(entry)) {
      // importBundledFont内部でパース失敗した場合は例外を投げず静かに
      // スキップされるため、登録できたかどうかをここで確認する。
      throw const FontDownloadException(FontDownloadFailure.corrupted);
    }
  }

  /// Keep the original family-specific copyright and license with the font.
  /// Older downloads need their bytes matched against the catalog source once.
  Future<String?> licenseNoticeForShare(FontAsset font, Uint8List bytes) async {
    final saved = font.licenseNotice;
    if (saved != null && saved.trim().isNotEmpty) return saved;
    final catalog = font.id.startsWith('dlfont_')
        ? await loadCatalog()
        : _catalog;
    final entry = catalog.where((entry) => entry.id == font.id).firstOrNull;
    if (entry == null) {
      if (font.id.startsWith('dlfont_')) {
        throw const CatalogFontNoticeException();
      }
      return null;
    }
    try {
      final body = await _readCapped(Uri.parse(entry.sourceUrl), bytes.length);
      if (body != null && listEquals(body, bytes)) {
        final notice = await _readCatalogLicense(entry);
        if (notice != null) {
          final index = _fonts.indexWhere((asset) => asset.id == font.id);
          if (index >= 0) {
            _fonts[index] = _fonts[index].copyWith(licenseNotice: notice);
            await _persist();
          }
          return notice;
        }
      }
    } catch (_) {
      // The caller can offer to share the project without font files.
    }
    throw const CatalogFontNoticeException();
  }

  Future<String?> _readCatalogLicense(DownloadableFontEntry entry) async {
    final source = Uri.parse(entry.sourceUrl);
    final licenseUrl = entry.licenseUrl;
    if (licenseUrl != null) {
      // 配布元がライセンス文の場所を別に決めている書体（noto-cjkの太さ違い）。
      final licenseSource = Uri.parse(licenseUrl);
      try {
        final response = await http
            .get(licenseSource)
            .timeout(const Duration(seconds: 10));
        final license = _licenseDocument(response);
        if (license == null) return null;
        return '${entry.displayName}\n${entry.sourceUrl}\n'
            '$licenseSource\n\n$license';
      } catch (_) {
        return null;
      }
    }
    final paths = source.pathSegments;
    if (paths.length < 6) return null;
    final licenseFile = switch (paths[3]) {
      'ofl' => 'OFL.txt',
      'apache' => 'LICENSE.txt',
      'ufl' => 'UFL.txt',
      _ => null,
    };
    if (licenseFile == null) return null;
    try {
      final response = await http
          .get(source.resolve(licenseFile))
          .timeout(const Duration(seconds: 10));
      final license = _licenseDocument(response);
      if (license == null) return null;
      String? attribution;
      if (paths[3] == 'apache') {
        final notice = await http
            .get(source.resolve('NOTICE.txt'))
            .timeout(const Duration(seconds: 10));
        if (notice.statusCode != 404) {
          attribution = _licenseDocument(notice);
          if (attribution == null) return null;
        }
      }
      return '${entry.displayName}\n${entry.sourceUrl}\n'
          '${source.resolve(licenseFile)}\n\n$license'
          '${attribution == null ? '' : '\n\nNOTICE.txt\n$attribution'}';
    } catch (_) {
      return null;
    }
  }

  String? _licenseDocument(http.Response response) {
    if (response.statusCode != 200 || response.bodyBytes.length > 32 * 1024) {
      return null;
    }
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    return text.trim().isEmpty ? null : text;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> renameFont(String id, String newName) async {
    final idx = _fonts.indexWhere((f) => f.id == id);
    if (idx < 0 || newName.trim().isEmpty) return;
    _fonts[idx] = _fonts[idx].copyWith(displayName: newName.trim());
    await _persist();
    notifyListeners();
  }

  /// お気に入り登録／解除を切り替える（フォント選択画面「ダウンロード済み」
  /// タブでの絞り込みに使用）。
  Future<void> toggleFavorite(String id) async {
    final idx = _fonts.indexWhere((f) => f.id == id);
    if (idx < 0) return;
    _fonts[idx] = _fonts[idx].copyWith(isFavorite: !_fonts[idx].isFavorite);
    await _persist();
    notifyListeners();
  }

  /// ピクセルモードのON/OFFを切り替える（フォント選択画面「ダウンロード済み」
  /// タブのトグルボタンから呼ぶ）。
  Future<void> togglePixelMode(String id) async {
    final idx = _fonts.indexWhere((f) => f.id == id);
    if (idx < 0) return;
    _fonts[idx] = _fonts[idx].copyWith(pixelMode: !_fonts[idx].pixelMode);
    await _persist();
    notifyListeners();
  }

  /// [family]（TextObject.fontFamilyの値。familyNameOf()の戻り値と同じ表現）
  /// に該当するFontAssetのピクセルモードがONかどうかを返す。テキスト
  /// ラスタライズ時（text_render.dart呼び出し元）にこの結果を渡すことで、
  /// フォント側の設定だけでピクセルモードを反映できるようにする
  /// （テキストレイヤーごとに個別設定を持たせない設計。DL済のフォント
  /// 一覧画面で各フォントにそれぞれピクセルモードをon/offする）。
  /// built-in同梱フォント（familyNameOf()を経由しない
  /// ものはFontAssetが無いためfalseを返す。
  bool pixelModeForFamily(String family) =>
      _fonts.any((f) => familyNameOf(f) == family && f.pixelMode);

  Future<void> removeFont(String id) async {
    final idx = _fonts.indexWhere((f) => f.id == id);
    if (idx < 0) return;
    final font = _fonts.removeAt(idx);
    try {
      final dir = await _fontsDir();
      final file = _fontFile(dir, font);
      // Another font may point at the same file; keep it for that one.
      final shared = _fonts.any(
        (f) => _safeFileName(f.fileName) == _safeFileName(font.fileName),
      );
      if (file != null && !shared && file.existsSync()) {
        await file.delete();
        // 容量削減の画面が覚えている集計結果は、消す前のもの。
        StorageInfoService().invalidate();
      }
    } catch (_) {
      // ファイル削除失敗時も一覧からは除去する
    }
    await _persist();
    notifyListeners();
    // 注：FlutterのFontLoaderには登録解除APIが無いため、削除後もプロセス内では
    // 引き続き描画可能（既存テキストが壊れて表示されることを防ぐ副次的な効果）。
  }
}

/// フォントファイルの読み込み（パース）に失敗した場合の例外
/// （「フォントが破損しています。」）。拡張子は正しいが内容が壊れているケースを表す。
class FontCorruptedException implements Exception {}

class CatalogFontNoticeException implements Exception {
  const CatalogFontNoticeException();
}

/// 追加フリーフォントのダウンロードに失敗した場合の例外（[FontService.
/// downloadCatalogFont]用）。[message]はそのままユーザーへ表示できる文言。
/// Why a catalog font could not be downloaded. The screen shows the
/// localized text for it (fontDownloadFailureText).
enum FontDownloadFailure { network, unavailable, corrupted }

class FontDownloadException implements Exception {
  final FontDownloadFailure failure;
  const FontDownloadException(this.failure);

  @override
  String toString() => 'FontDownloadException(${failure.name})';
}
