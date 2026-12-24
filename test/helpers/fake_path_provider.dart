import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

/// path_providerのプラットフォーム実装の代わり。
///
/// Linuxではpath_provider_linuxがDart実装のため、MethodChannelの
/// モック（`plugins.flutter.io/path_provider`）は効かず、本物の
/// 書類フォルダを指してしまう（Linux実機e2eで作品一覧が空になった）。
/// プラットフォーム実装そのものを差し替えて、ウィジェットテストでも
/// 実機でも同じ一時フォルダを指すようにする。
class FakePathProvider extends PathProviderPlatform {
  FakePathProvider(this._path, {this.onDocuments});

  final String Function() _path;

  /// 書類フォルダを返す前に呼ばれる（待たせる・失敗させる再現用）。
  final Future<void> Function()? onDocuments;

  @override
  Future<String?> getApplicationDocumentsPath() async {
    await onDocuments?.call();
    return _path();
  }

  @override
  Future<String?> getApplicationSupportPath() async => _path();

  @override
  Future<String?> getApplicationCachePath() async => _path();

  @override
  Future<String?> getTemporaryPath() async => _path();

  @override
  Future<String?> getDownloadsPath() async => _path();

  @override
  Future<String?> getLibraryPath() async => _path();

  @override
  Future<String?> getExternalStoragePath() async => _path();

  @override
  Future<List<String>?> getExternalCachePaths() async => [_path()];

  @override
  Future<List<String>?> getExternalStoragePaths({
    StorageDirectory? type,
  }) async => [_path()];
}

/// [path]を返す偽のpath_providerを入れる。
void installFakePathProvider(
  String Function() path, {
  Future<void> Function()? onDocuments,
}) {
  PathProviderPlatform.instance = FakePathProvider(
    path,
    onDocuments: onDocuments,
  );
}
