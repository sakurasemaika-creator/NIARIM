import 'dart:async';
import 'dart:io';

import 'package:disk_space_2/disk_space_2.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/making_log.dart';
import '../utils/app_error_reporter.dart';
import '../utils/saved_list_reader.dart';
import '../utils/tolerant_preferences.dart';
import 'advertising_service.dart';
import 'app_directories.dart';
import 'export_storage.dart';
import 'layer_clipboard_service.dart';
import 'local_file_trash_service.dart';

/// 容量削減画面（ホーム画面ハンバーガーメニュー）で表示するNIARIMの
/// 内部データ内訳カテゴリ。
enum StorageCategory {
  /// 全プロジェクトのMaterials/フォルダ（画像・動画・音声素材の実体）。
  materials,

  /// プロジェクト本体（Materials除く。タイル絵・レイヤーデータ等）。
  /// ゴミ箱に入っているプロジェクトは含まない（[trash]で別集計する）。
  projectData,

  /// ゴミ箱（プロジェクトと、移動済みの書き出し・共有ファイル）。
  trash,

  /// アプリ管理の書き出し済み動画・GIF・画像と共有ファイル。
  exports,

  /// 自作ブラシ・トーン・スタンプ・フォント・透かし・自動塗りの見本。
  customAssets,

  /// アプリ専用キャッシュ。OS共用の一時ディレクトリは含めない。
  cache,
}

/// NIARIMのデータ内訳の集計結果。
class StorageBreakdown {
  final Map<StorageCategory, int> bytesByCategory;

  /// 読めない所があった分類。その分類の値は読めた分だけの合計なので、
  /// 実際より少ない。
  final Set<StorageCategory> incomplete;

  const StorageBreakdown(this.bytesByCategory, {this.incomplete = const {}});

  int bytesOf(StorageCategory c) => bytesByCategory[c] ?? 0;

  int get totalBytes => bytesByCategory.values.fold(0, (a, b) => a + b);

  /// 中身のある分類（内訳のグラフに棒が並ぶ分類）。
  Set<StorageCategory> get nonEmptyCategories => {
    for (final c in StorageCategory.values)
      if (bytesOf(c) > 0) c,
  };

  /// 中身のある分類の数（内訳のグラフに並ぶ棒の本数）。
  int get nonEmptyCategoryCount =>
      StorageCategory.values.where((c) => bytesOf(c) > 0).length;

  /// どの分類も読めなかった（＝内訳として出せるものが無い）。
  bool get isUnreadable => StorageCategory.values.every(incomplete.contains);
}

/// 端末の空き容量情報（取得できない場合はnull。実機以外・プラグイン未対応
/// プラットフォームでは失敗しうるため、呼び出し側は必ずnullを想定する）。
class DeviceSpaceInfo {
  /// 端末の総容量（バイト）。
  final int totalBytes;

  /// 端末の空き容量（バイト）。
  final int freeBytes;

  const DeviceSpaceInfo({required this.totalBytes, required this.freeBytes});

  int get usedByOthersBytes =>
      (totalBytes - freeBytes).clamp(0, totalBytes).toInt();
}

/// 走っている集計を、後から来た呼び出しと分け合う長さの上限。これより前に
/// 始まってまだ終わらない集計（返らない問い合わせ・止まったマウント）を
/// いつまでも渡し続けると、画面を開き直しても集計中のまま戻れない。
const storageScanShareLimit = Duration(seconds: 30);

/// 容量削減画面が使う、ディスク使用量の集計・キャッシュ削除サービス。
/// 集計は呼ぶたびにディスクを走査する（ChangeNotifierではない）。
///
/// 画面を開き直したとき、新しい集計が終わるまで前回の値を出せるように、
/// 直近の結果だけをプロセスの中で覚えている（[lastBreakdown]・
/// [lastDeviceSpace]）。大きさを変える操作の後は[invalidate]で捨てること
/// （容量削減の画面の外でファイルを消す所も含む）。
///
/// 画面の並びの見込み（内訳の中身のあった分類と、読めなかった分類の知らせの
/// 有無）だけは保存して、次の起動でも使う（[restoreSavedLayout]）。プロセスの
/// 中だけで覚えていた頃は、起動して最初に開いた画面だけが分類の数だけの高さを
/// 取り、2回目以降と操作の行の位置が100px前後違った。
class StorageInfoService {
  static StorageBreakdown? _lastBreakdown;

  /// [_lastBreakdown]を集計したときに、ゴミ箱の分として数えた作品。
  static Set<String>? _lastBreakdownTrashedIds;
  static DeviceSpaceInfo? _lastDeviceSpace;

  /// 直近に集計できた内訳で、中身のあった分類。値ではなく画面の並びの
  /// 見込みなので、[invalidate]でも忘れない（[eraseAllData]では忘れる）。
  static Set<StorageCategory>? _lastNonEmptyCategories;

  /// 直近に集計できた内訳に、読めなかった分類があったか（画面がその知らせの
  /// 高さも取っておくため。[_lastNonEmptyCategories]と同じ見込み）。
  static bool _lastBreakdownIncomplete = false;

  /// 並びの見込みの保存（この端末の記録。設定の引き継ぎでは移さない）。
  /// 分類は[StorageCategory]の名前の一覧。
  static const _savedCategoriesKey = 'storage_breakdown_categories';
  static const _savedIncompleteKey = 'storage_breakdown_incomplete';

  static final Stopwatch _sinceStart = Stopwatch()..start();
  static Duration _elapsedSinceStart() => _sinceStart.elapsed;

  /// 走っている集計の古さを計る時計（進むだけで、端末の時刻合わせでは
  /// 動かない）。テストは差し替えて、実時間を待たずに進める。
  @visibleForTesting
  static Duration Function() scanClock = _elapsedSinceStart;

  /// 大きさを変える操作のたびに進む。進む前に始めた集計・問い合わせは
  /// 操作の前のディスクを見ているので、結果を覚えず、後から来た呼び出しとも
  /// 共有しない。
  static int _epoch = 0;

  static _RunningScan? _running;

  /// 直近の集計結果。まだ集計していない・[invalidate]の後はnull。
  StorageBreakdown? get lastBreakdown => _lastBreakdown;

  /// [trashedProjectIds]をゴミ箱として集計した、直近の結果。その後に作品を
  /// ゴミ箱へ移した・戻したなら、どの作品をゴミ箱の分に数えたかが今と違う
  /// （ゴミ箱の大きさも、作品データの大きさも合わない）のでnull。
  StorageBreakdown? lastBreakdownFor(Set<String> trashedProjectIds) {
    final countedAsTrash = _lastBreakdownTrashedIds;
    if (countedAsTrash == null ||
        !setEquals(countedAsTrash, trashedProjectIds)) {
      return null;
    }
    return _lastBreakdown;
  }

  /// 直近に集計できた内訳で、中身のあった分類（まだ一度も集計できて
  /// いなければnull）。起動してまだ集計していなければ、前の起動で保存した
  /// 分類。画面は[expectedBarCount]で、集計中の欄に取っておく高さを決める。
  Set<StorageCategory>? get lastNonEmptyCategories => _lastNonEmptyCategories;

  /// [lastNonEmptyCategories]の数（内訳のグラフに並んだ棒の本数）。
  int? get lastNonEmptyCategoryCount => lastNonEmptyCategories?.length;

  /// [lastNonEmptyCategories]の内訳に、読めなかった分類があったか（その
  /// 内訳には「一部を読み取れなかった」の知らせが付いた）。
  bool get lastBreakdownIncomplete => _lastBreakdownIncomplete;

  /// 次に届く内訳の棒の本数の見込み（画面が、結果が届く前の欄に取っておく
  /// 高さ）。覚えている内訳（前の起動の分も）が無ければnull（画面は分類の
  /// 数だけ取る）。
  ///
  /// 覚えている内訳の後でひとりでに中身の有無が変わる分類は、覚えた値では
  /// なく今の様子で見込む（覚えた本数のままだと、最初に開いた画面の行が
  /// 結果が届いたときに動く・2回目に開いた画面と違う）：
  /// - キャッシュは、いつもあるものとする。アプリ（サムネイル・書き出しの
  ///   一時ファイル）とOSが絶えず書くので、消した後の起動でもたいてい戻る。
  /// - ゴミ箱は、いまゴミ箱に作品があるか（[hasTrash]）で決まる（集計は
  ///   ゴミ箱の作品のフォルダだけをゴミ箱に数える）。開く前にゴミ箱へ移した・
  ///   起動時の自動削除で空になったのも、これで合う。
  /// - 作品データは、ゴミ箱の外に作品があれば（[hasLiveProjects]）あるものと
  ///   する。読めていない作品のフォルダも数えるので、作品が無くても減らさない。
  /// それ以外（素材・書き出し・自作の素材）は覚えた値のまま。これらは利用者の
  /// 操作でしか変わらないが、覚えた集計の後で中身ができた・無くなったときは、
  /// その後に初めて開いた画面だけ、結果が届くと行が動く・2回目と違う。
  int? expectedBarCount({
    required bool hasTrash,
    required bool hasLiveProjects,
  }) {
    final last = lastNonEmptyCategories;
    if (last == null) return null;
    final expected = {...last, StorageCategory.cache};
    if (hasTrash) {
      expected.add(StorageCategory.trash);
    } else {
      expected.remove(StorageCategory.trash);
    }
    if (hasLiveProjects) expected.add(StorageCategory.projectData);
    return expected.length;
  }

  /// 前の起動で保存した並びの見込みを読む（起動処理が1度呼ぶ）。投げない。
  /// 保存が無い・読めない・知らない分類の名前があるなら何もしない（画面は
  /// いちばん高い場合を取っておく）。
  Future<void> restoreSavedLayout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final names = prefs.readStringList(_savedCategoriesKey);
      if (names == null) return;
      final byName = StorageCategory.values.asNameMap();
      if (!names.every(byName.containsKey)) return;
      _lastNonEmptyCategories = Set.unmodifiable({
        for (final name in names) byName[name]!,
      });
      _lastBreakdownIncomplete = prefs.readBool(_savedIncompleteKey) ?? false;
    } catch (error, stack) {
      AppErrorReporter.record(error, stack);
    }
  }

  /// 集計できた内訳から並びの見込みを覚え、変わったときだけ保存する。
  static void _rememberLayout(StorageBreakdown breakdown) {
    final categories = breakdown.nonEmptyCategories;
    final incomplete = breakdown.incomplete.isNotEmpty;
    if (setEquals(categories, _lastNonEmptyCategories) &&
        incomplete == _lastBreakdownIncomplete) {
      return;
    }
    _lastNonEmptyCategories = Set.unmodifiable(categories);
    _lastBreakdownIncomplete = incomplete;
    unawaited(_saveLayout(categories, incomplete));
  }

  /// 起動の後で走らせた[probeLayoutIfUnknown]（テストが終わるのを待つため）。
  @visibleForTesting
  static Future<void>? get layoutProbe => _layoutProbe;
  static Future<void>? _layoutProbe;

  /// 覚えている並びの見込みを忘れる（テストが「何も覚えていない端末」を
  /// 作るため）。
  @visibleForTesting
  static void forgetLayoutForTesting() {
    _lastNonEmptyCategories = null;
    _lastBreakdownIncomplete = false;
    _layoutProbe = null;
  }

  /// 並びの見込みを覚えていない（入れたばかり・見込みを保存する前の版から
  /// 更新した）とき、起動の後で、中身のある分類だけを軽く調べて見込みにする
  /// （起動処理が待たずに1度呼ぶ）。覚えていないまま初めて開いた画面は分類の
  /// 数（6本）だけの高さを取って待ち、2回目に開いた画面（集計で覚えた本数）と
  /// 操作の行の位置が違った（1280×800で62px・360幅で42px、一度だけ）。
  ///
  /// 大きさは数えず、分類ごとに大きさのある最初のファイルで止める（作品の
  /// 多い端末でも、各作品のフォルダを1つずつ見るだけ）。数える所と振り分けは
  /// 集計（[computeBreakdown]）と同じ。ゴミ箱・作品データ・キャッシュは
  /// [expectedBarCount]が開いたときの様子で決めるので、ここでは素材・書き出し・
  /// 自作の素材を見る。調べられなければ何も覚えない（画面はいちばん高い場合を
  /// 取る）。見込みは保存しない（集計で覚えたものだけを保存する）。調べて
  /// いる間に集計が終わって見込みを覚えたら、そちらを残す。
  void probeLayoutIfUnknown(Set<String> trashedProjectIds) {
    if (_lastNonEmptyCategories != null) return;
    _layoutProbe = _probeLayout(Set.of(trashedProjectIds));
  }

  static Future<void> _probeLayout(Set<String> trashedProjectIds) async {
    final epoch = _epoch;
    try {
      final docs = await appDocumentsDirectory();
      final niarim = '${docs.path}/niarim';
      final found = <StorageCategory>{StorageCategory.cache};

      final projectsDir = Directory('$niarim/projects');
      final projects = projectsDir.existsSync()
          ? projectsDir.listSync()
          : const <FileSystemEntity>[];
      for (final entry in projects) {
        if (entry is! Directory) continue;
        final id = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
        if (trashedProjectIds.contains(id)) continue;
        final root = entry.path;
        if (!found.contains(StorageCategory.materials) &&
            await _hasContent(Directory('$root/Materials'))) {
          found.add(StorageCategory.materials);
        }
        if (!found.contains(StorageCategory.projectData) &&
            await _hasContent(
              entry,
              skip: (path) => path.startsWith(_materialsFolder, root.length),
            )) {
          found.add(StorageCategory.projectData);
        }
        if (found.contains(StorageCategory.materials) &&
            found.contains(StorageCategory.projectData)) {
          break;
        }
      }

      if (await _hasContent(ExportStorage.managedDirectoryIn(docs)) ||
          await _hasContent(Directory('$niarim/shared/outgoing'))) {
        found.add(StorageCategory.exports);
      }

      for (final name in [
        'Brushes',
        'Tones',
        'Stamps',
        'Fonts',
        'watermarks',
        'autofill_thumbnails',
      ]) {
        if (await _hasContent(Directory('$niarim/$name'))) {
          found.add(StorageCategory.customAssets);
          break;
        }
      }
      // Irodori keeps models and retained reference audio under filesDir,
      // not documents/niarim. Include that private directory in the same
      // storage category so capacity estimates do not omit TTS data.
      try {
        final support = await getApplicationSupportDirectory();
        if (await _hasContent(Directory('${support.path}/niarim_tts'))) {
          found.add(StorageCategory.customAssets);
        }
      } catch (_) {
        // Irodori is Android-only; unsupported platforms may not expose an
        // application-support path and should not invalidate the layout probe.
      }

      if (_lastNonEmptyCategories != null || epoch != _epoch) return;
      _lastNonEmptyCategories = Set.unmodifiable(found);
      _lastBreakdownIncomplete = false;
    } catch (_) {
      // 見込みを覚えないだけ（画面はいちばん高い場合を取る）。集計ではない
      // ので、エラーの記録には残さない（開いた画面の集計が記録する）。
    }
  }

  /// [dir]の下に、大きさが0でないファイルが1つでもあるか（[skip]が真の
  /// ファイルは見ない）。読めない所は飛ばす。
  static Future<bool> _hasContent(
    Directory dir, {
    bool Function(String path)? skip,
  }) async {
    try {
      if (!dir.existsSync()) return false;
      final entries = dir
          .list(recursive: true, followLinks: false)
          .handleError((Object _) {});
      await for (final entry in entries) {
        if (entry is! File) continue;
        if (skip != null && skip(entry.path)) continue;
        try {
          if (await entry.length() > 0) return true;
        } catch (_) {
          // 一覧を取った後に消えた・読めないファイルは数えない。
        }
      }
    } catch (_) {
      // 調べられない所は中身なしと見る（集計が確かめる）。
    }
    return false;
  }

  static Future<void> _saveLayout(
    Set<StorageCategory> categories,
    bool incomplete,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_savedCategoriesKey, [
        for (final category in StorageCategory.values)
          if (categories.contains(category)) category.name,
      ]);
      await prefs.setBool(_savedIncompleteKey, incomplete);
    } catch (error, stack) {
      // 見込みが古いままになるだけ（次の起動の最初の画面の高さが違う）。
      AppErrorReporter.record(error, stack);
    }
  }

  /// 直近に取得できた端末の容量。
  DeviceSpaceInfo? get lastDeviceSpace => _lastDeviceSpace;

  /// 覚えている結果を捨てる。ファイルを消す・増やす操作の後に呼ぶ
  /// （[clearCache]・[eraseAllData]は自分で呼ぶ）。
  void invalidate() {
    _epoch++;
    _lastBreakdown = null;
    _lastBreakdownTrashedIds = null;
    _lastDeviceSpace = null;
  }

  /// NIARIMのデータ内訳を集計する。[trashedProjectIds]はProjectServiceの
  /// `trash`（ゴミ箱）に入っているプロジェクトIDの集合で、これに応じて
  /// 各プロジェクトフォルダを[StorageCategory.trash]か
  /// [StorageCategory.materials]/[StorageCategory.projectData]かに
  /// 振り分ける。
  ///
  /// 1か所が読めなくても残りの分類は返し、読めない所があった分類を
  /// [StorageBreakdown.incomplete]に入れる（原因は[AppErrorReporter]へ
  /// 記録する）。
  ///
  /// 同じ条件の集計がまだ走っていれば、新しく走査を始めずにその結果を待つ
  /// （画面を開き直すたびに走査が重なって、互いに遅くなるのを防ぐ）。
  /// ただし[storageScanShareLimit]より前に始まった集計は待たない。[fresh]を
  /// 渡すと、走っている集計があっても新しく始める（終わらない集計を待って
  /// いた画面が、利用者の操作で取り直すとき）。
  Future<StorageBreakdown> computeBreakdown(
    Set<String> trashedProjectIds, {
    bool fresh = false,
  }) {
    final running = _running;
    if (!fresh && running != null && running.serves(trashedProjectIds)) {
      return running.result;
    }
    final scan = _RunningScan(
      Set.of(trashedProjectIds),
      _epoch,
      Zone.current,
      scanClock(),
    );
    _running = scan;
    Future<StorageBreakdown> run() async {
      try {
        final breakdown = await _scanBreakdown(scan.trashedProjectIds);
        // 大きさを変える操作の前に始めた集計は、操作の前のディスクを見て
        // いる。後から終わっても、並びの見込みも結果も覚えない（後で始めた
        // 集計が先に終わっていると、見込みが操作の前の中身へ戻った）。
        if (!breakdown.isUnreadable && scan.epoch == _epoch) {
          _rememberLayout(breakdown);
          if (identical(_running, scan)) {
            _lastBreakdown = breakdown;
            _lastBreakdownTrashedIds = scan.trashedProjectIds;
          }
        }
        return breakdown;
      } finally {
        if (identical(_running, scan)) _running = null;
      }
    }

    return scan.result = run();
  }

  Future<StorageBreakdown> _scanBreakdown(Set<String> trashedProjectIds) async {
    int materials = 0;
    int projectData = 0;
    int trash = 0;
    int exportsBytes = 0;
    int customAssets = 0;
    int cacheBytes = 0;
    final incomplete = <StorageCategory>{};

    // 読めないファイルが多いとエラーの記録がそれだけで埋まるので、
    // 分類ごとに最初の1件だけ記録する。
    void unreadable(
      List<StorageCategory> categories,
      Object error,
      StackTrace? stack,
    ) {
      var first = false;
      for (final category in categories) {
        if (incomplete.add(category)) first = true;
      }
      if (first) AppErrorReporter.record(error, stack);
    }

    Future<int> sizeOf(Directory dir, List<StorageCategory> categories) async {
      try {
        if (!dir.existsSync()) return 0;
      } catch (error, stack) {
        // あるかどうかも調べられない所は、その分類だけを「読めない所がある」に
        // する（ここで投げると、ほかの分類まで集計できなくなる）。
        if (!_vanished(error)) unreadable(categories, error, stack);
        return 0;
      }
      final size = await _measure(dir);
      if (size.error != null) unreadable(categories, size.error!, size.stack);
      return size.bytes;
    }

    Directory? docs;
    try {
      docs = await appDocumentsDirectory();
    } catch (error, stack) {
      unreadable(_documentsCategories, error, stack);
    }
    if (docs != null) {
      final niarimDir = Directory('${docs.path}/niarim');

      final projectsDir = Directory('${niarimDir.path}/projects');
      var projects = const <FileSystemEntity>[];
      try {
        if (projectsDir.existsSync()) projects = projectsDir.listSync();
      } catch (error, stack) {
        if (!_vanished(error)) unreadable(_projectCategories, error, stack);
      }
      for (final entry in projects) {
        if (entry is! Directory) continue;
        final projectId = entry.uri.pathSegments
            .where((s) => s.isNotEmpty)
            .last;
        final trashed = trashedProjectIds.contains(projectId);
        final size = await _measure(entry, splitMaterials: true);
        if (trashed) {
          trash += size.bytes;
        } else {
          materials += size.materialsBytes;
          projectData += size.bytes - size.materialsBytes;
        }
        if (size.error != null) {
          unreadable(
            trashed ? const [StorageCategory.trash] : _liveProjectCategories,
            size.error!,
            size.stack,
          );
        }
      }

      exportsBytes = await sizeOf(
        ExportStorage.managedDirectoryIn(docs),
        const [StorageCategory.exports],
      );
      exportsBytes += await sizeOf(
        Directory('${niarimDir.path}/shared/outgoing'),
        const [StorageCategory.exports],
      );
      // Only the Trash items the Trash shows are counted
      // ([LocalFileTrashService.listedSize]): a folder of a move still copying
      // or with an unreadable record cannot be emptied from the Trash, and kept
      // the Trash above 0 after it was emptied.
      try {
        final files = await LocalFileTrashService.listedSize(documents: docs);
        trash += files.bytes;
        final error = files.error;
        if (error != null) {
          unreadable(const [StorageCategory.trash], error, null);
        }
      } catch (error, stack) {
        if (!_vanished(error)) {
          unreadable(const [StorageCategory.trash], error, stack);
        }
      }

      for (final name in [
        'Brushes',
        'Tones',
        'Stamps',
        'Fonts',
        'watermarks',
        'autofill_thumbnails',
      ]) {
        customAssets += await sizeOf(
          Directory('${niarimDir.path}/$name'),
          const [StorageCategory.customAssets],
        );
      }
    }

    try {
      final support = await getApplicationSupportDirectory();
      customAssets += await sizeOf(
        Directory('${support.path}/niarim_tts'),
        const [StorageCategory.customAssets],
      );
    } catch (error, stack) {
      if (Platform.isAndroid && !_vanished(error)) {
        unreadable(const [StorageCategory.customAssets], error, stack);
      }
    }

    try {
      cacheBytes = await sizeOf(await getApplicationCacheDirectory(), const [
        StorageCategory.cache,
      ]);
    } catch (error, stack) {
      unreadable(const [StorageCategory.cache], error, stack);
    }

    return StorageBreakdown({
      StorageCategory.materials: materials,
      StorageCategory.projectData: projectData,
      StorageCategory.trash: trash,
      StorageCategory.exports: exportsBytes,
      StorageCategory.customAssets: customAssets,
      StorageCategory.cache: cacheBytes,
    }, incomplete: incomplete);
  }

  /// 端末の総容量・空き容量を取得する（disk_space_2プラグイン経由）。
  /// プラグインが利用できない環境（単体テスト・非対応プラットフォーム等）
  /// では例外を握りつぶしてnullを返す。
  Future<DeviceSpaceInfo?> deviceSpace() async {
    final epoch = _epoch;
    try {
      final freeMb = await DiskSpace.getFreeDiskSpace;
      final totalMb = await DiskSpace.getTotalDiskSpace;
      if (freeMb == null || totalMb == null) return null;
      const mib = 1024 * 1024;
      final info = DeviceSpaceInfo(
        totalBytes: (totalMb * mib).round(),
        freeBytes: (freeMb * mib).round(),
      );
      if (epoch == _epoch) _lastDeviceSpace = info;
      return info;
    } catch (_) {
      return null;
    }
  }

  /// アプリ専用キャッシュの中身を削除する（フォルダ自体は残す）。
  /// OS共用の一時領域には触れない。削除できた項目のバイト数を返す。
  /// 一部でも削除できない場合は例外を返し、全量削除の成功とはしない。
  Future<int> clearCache() async {
    try {
      final cacheDir = await getApplicationCacheDirectory();
      if (!cacheDir.existsSync()) return 0;
      var freed = 0;
      var failed = false;
      await for (final entry in cacheDir.list(followLinks: false)) {
        try {
          final bytes = entry is File
              ? await entry.length()
              : entry is Directory
              ? (await _measure(entry)).bytes
              : 0;
          await entry.delete(recursive: true);
          freed += bytes;
        } on FileSystemException {
          // 他の項目は削除を続け、残った分はUIから再試行できるようにする。
          failed = true;
        }
      }
      if (failed) {
        throw const FileSystemException(
          'Could not clear all application cache',
        );
      }
      return freed;
    } finally {
      // 一部だけ消えた場合も含め、前の集計はもう合っていない。
      invalidate();
    }
  }

  /// NIARIMの全データを削除する（初期化・入れたばかりの状態に戻す）。
  ///
  /// 消すもの：
  /// - 書類のフォルダの`niarim/`（作品・ゴミ箱・セーブ・自動保存・素材・
  ///   アプリが持つ書き出し・自作のブラシ／トーン／スタンプ・フォント・
  ///   ウォーターマーク・自動塗りの見本・共有の控え）
  /// - 書類のフォルダの直下に共有のために書いた`.niabrush`等（[_shareFileExtensions]）
  /// - アプリの領域の表紙・サムネイルの控え（[_supportFolders]）
  /// - キャッシュのフォルダの中身
  /// - SharedPreferences（全Serviceの設定・自作のパレット・テーマ・自動操作・
  ///   ショートカット・初回の案内を見た記録など）
  /// - 広告の同意の記録（次の起動で、対象の地域では同意フォームを出し直す）
  /// - メモリの中の、削除した物を書き戻しうる覚え（読めなかった一覧の項目・
  ///   写したレイヤー・ゴミ箱の有無・書き出しの一覧）
  ///
  /// 以前の共有の`exports/`は消さない（書類のフォルダはほかのアプリと共有の
  /// 端末があり、ほかのアプリのファイルが入りうる）。
  ///
  /// 動いている各Serviceはメモリに古い内容を持ったままなので、呼ぶ前に
  /// Serviceを止め、呼んだ後に起動し直すこと（アプリでは`AppRunner`が行う）。
  /// 消せなかったファイルは記録して残りを続ける。
  Future<void> eraseAllData() async {
    Future<void> remove(FileSystemEntity entity) async {
      try {
        if (await entity.exists()) await entity.delete(recursive: true);
      } catch (error, stack) {
        // 一部のファイルが使用中等で消せなくても、できる所まで続ける。
        AppErrorReporter.record(error, stack);
      }
    }

    try {
      final docs = await appDocumentsDirectory();
      await remove(Directory('${docs.path}/niarim'));
      try {
        await for (final entry in docs.list(followLinks: false)) {
          if (entry is! File) continue;
          final name = entry.uri.pathSegments.last.toLowerCase();
          if (_shareFileExtensions.any(name.endsWith)) await remove(entry);
        }
      } catch (error, stack) {
        AppErrorReporter.record(error, stack);
      }
      ExportStorage.invalidate();
      try {
        final support = await appSupportDirectory();
        for (final folder in _supportFolders) {
          await remove(Directory('${support.path}/$folder'));
        }
      } catch (error, stack) {
        AppErrorReporter.record(error, stack);
      }
      final cacheDir = await getApplicationCacheDirectory();
      if (cacheDir.existsSync()) {
        for (final entry in cacheDir.listSync()) {
          await remove(entry);
        }
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      try {
        await AdvertisingService.forgetConsent();
      } catch (error, stack) {
        AppErrorReporter.record(error, stack);
      }
    } finally {
      SavedListCarryOver.forgetAll();
      MakingLogWriter.forgetAll();
      LayerClipboardService.instance.clear();
      LocalFileTrashService.forgetAfterErase();
      invalidate();
      // 並びの見込みの保存も消えたので、覚えも捨てる。削除の後の集計は、
      // 前に覚えていた見込みと同じでも保存し直す（同じなら保存しないままに
      // すると、その時に覚えていた見込みしだいで、次の起動の最初の画面が
      // 分類の数だけの高さを取るか、削除の後の集計の高さを取るかが変わった）。
      _lastNonEmptyCategories = null;
      _lastBreakdownIncomplete = false;
    }
  }

  /// 共有のために書類のフォルダの直下へ書くファイル（ブラシ・トーン・
  /// スタンプ・パレット・ドット絵のパレット・ワークスペース）。
  static const _shareFileExtensions = [
    '.niabrush',
    '.niatone',
    '.niastamp',
    '.niapalette',
    '.niapixelpalette',
    '.niaworkspace',
  ];

  /// アプリの領域（getApplicationSupportDirectory）の、表紙・サムネイルの控え。
  static const _supportFolders = [
    'post_thumbnails',
    'exported_covers',
    'folder_thumbnails',
  ];

  /// [dir]の中のファイルの大きさを、リンクをたどらずに合計する。
  /// 読めないフォルダ・ファイルは飛ばして残りを数え、最初のエラーを
  /// [_FolderSize.error]に残す。[splitMaterials]なら直下の`Materials/`の
  /// 中の分を[_FolderSize.materialsBytes]にも数える（同じフォルダを2回
  /// 走査しないため）。
  Future<_FolderSize> _measure(
    Directory dir, {
    bool splitMaterials = false,
  }) async {
    final size = _FolderSize();
    void failed(Object error, StackTrace stack) {
      // 一覧を取った後に消えた項目は、読めなかったうちに入れない
      // （無いものを数えないのは正しい合計）。
      if (_vanished(error)) return;
      size.error ??= error;
      size.stack ??= stack;
    }

    final root = dir.path;
    final rootLength = root.endsWith('/') || root.endsWith(r'\')
        ? root.length - 1
        : root.length;
    try {
      // 一覧のエラー（読めない下位フォルダ）はストリームのエラーとして届き、
      // 走査自体はその先へ続く。ここで受けないと最初の1件でループが終わる。
      final entries = dir
          .list(recursive: true, followLinks: false)
          .handleError(failed);
      await for (final entry in entries) {
        if (entry is! File) continue;
        try {
          final length = await entry.length();
          size.bytes += length;
          if (splitMaterials &&
              entry.path.startsWith(_materialsFolder, rootLength)) {
            size.materialsBytes += length;
          }
        } catch (error, stack) {
          failed(error, stack);
        }
      }
    } catch (error, stack) {
      failed(error, stack);
    }
    return size;
  }
}

const _projectCategories = [
  StorageCategory.materials,
  StorageCategory.projectData,
  StorageCategory.trash,
];
const _liveProjectCategories = [
  StorageCategory.materials,
  StorageCategory.projectData,
];
const _documentsCategories = [
  ..._projectCategories,
  StorageCategory.exports,
  StorageCategory.customAssets,
];

/// プロジェクトのフォルダから見た、素材フォルダの中のパスの先頭。
final _materialsFolder = RegExp(r'[/\\]Materials[/\\]');

bool _vanished(Object error) => error is PathNotFoundException;

class _FolderSize {
  int bytes = 0;
  int materialsBytes = 0;
  Object? error;
  StackTrace? stack;
}

/// 走っている途中の集計。
class _RunningScan {
  _RunningScan(this.trashedProjectIds, this.epoch, this.zone, this.startedAt);

  final Set<String> trashedProjectIds;
  final int epoch;

  /// 始めたときの[StorageInfoService.scanClock]の値。
  final Duration startedAt;

  /// 始めたゾーン。Futureの続きは作ったゾーンで動くので、別のゾーン
  /// （テストごとの偽の時計）で始まった集計を待つと、そのゾーンが
  /// 止まった後は二度と終わらない。同じゾーンの呼び出しとだけ共有する。
  final Zone zone;
  late final Future<StorageBreakdown> result;

  bool serves(Set<String> trashedProjectIds) =>
      epoch == StorageInfoService._epoch &&
      identical(zone, Zone.current) &&
      StorageInfoService.scanClock() - startedAt < storageScanShareLimit &&
      setEquals(this.trashedProjectIds, trashedProjectIds);
}
