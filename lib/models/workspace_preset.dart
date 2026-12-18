import 'toolbar_item.dart';

/// 名前を付けて保存するワークスペース設定。
/// UIテーマとは独立して、左利きモード・PC/DeXモードに加え、ツールバーの
/// 表示ツール・並び順・ツール早替え登録内容までをまとめて保存する
/// （切り替えると表示ツール・早替えツール・パネル配置が一括で変わる）。
class WorkspacePreset {
  final String id;
  final String name;
  final bool isLeftHanded;
  final bool? forcePcMode; // null=自動
  // ツールバー編集の並び順・非表示項目（空リストは「保存時点の全項目デフォルト」）
  final List<String> toolbarOrder;
  final List<String> hiddenToolbarItems;
  // ツール早替え登録内容（QuickToolEntry.toJson()のリスト）
  final List<Map<String, dynamic>> quickToolEntries;
  // PC/DeXモードでキャンバスを開いた際に既定でドッキング表示するパネル
  // （CanvasDockPanel.nameのリスト）。空リストは「未設定＝アプリの既定値
  // を使う」を意味する（保存時点で0枚選択していた場合と区別しないが、
  // 実運用上ワークスペースを保存する場面で意図的に0枚にすることは
  // 想定していない）。
  final List<String> defaultDockedPanels;
  // PC専用ワークスペースUIのドッキング領域の横幅（null＝未設定＝アプリの
  // 既定値を使う）。
  final double? desktopPanelWidth;
  final double? desktopToolPanelWidth;
  // ツールオプション系ドッキング領域・カラーピッカー/レイヤー/プレビュー
  // ドッキング領域それぞれの積み重ね順（CanvasDockPanel.nameのリスト、
  // 空リストは「未設定＝アプリの既定順を使う」を意味する）。
  final List<String> toolOptionDockOrder;
  final List<String> rightDockOrder;
  // 左ドックのツール別配置（ツール名→ToolDockLayout.toJson()）。
  // 左ドックはツールに連動するので、プリセットでもツールごとに保存する。
  // 右ドックは共通の1設定（rightDockOrder/defaultDockedPanels）のまま。
  // 空は「未設定＝アプリの既定生成を使う」（旧プリセットには無い）。
  final Map<String, Map<String, dynamic>> toolDockLayouts;

  const WorkspacePreset({
    required this.id,
    required this.name,
    required this.isLeftHanded,
    this.forcePcMode,
    this.toolbarOrder = const [],
    this.hiddenToolbarItems = const [],
    this.quickToolEntries = const [],
    this.defaultDockedPanels = const [],
    this.desktopPanelWidth,
    this.desktopToolPanelWidth,
    this.toolOptionDockOrder = const [],
    this.rightDockOrder = const [],
    this.toolDockLayouts = const {},
  });

  List<ToolbarItemId> get toolbarOrderIds {
    final map = ToolbarItemId.values.asNameMap();
    return toolbarOrder.map((n) => map[n]).whereType<ToolbarItemId>().toList();
  }

  Set<ToolbarItemId> get hiddenToolbarItemIds {
    final map = ToolbarItemId.values.asNameMap();
    return hiddenToolbarItems
        .map((n) => map[n])
        .whereType<ToolbarItemId>()
        .toSet();
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'isLeftHanded': isLeftHanded,
    'forcePcMode': forcePcMode,
    'toolbarOrder': toolbarOrder,
    'hiddenToolbarItems': hiddenToolbarItems,
    'quickToolEntries': quickToolEntries,
    'defaultDockedPanels': defaultDockedPanels,
    'desktopPanelWidth': desktopPanelWidth,
    'desktopToolPanelWidth': desktopToolPanelWidth,
    'toolOptionDockOrder': toolOptionDockOrder,
    'rightDockOrder': rightDockOrder,
    'toolDockLayouts': toolDockLayouts,
  };

  factory WorkspacePreset.fromJson(Map<String, dynamic> json) =>
      WorkspacePreset(
        id: json['id'] as String,
        name: json['name'] as String,
        isLeftHanded: json['isLeftHanded'] as bool? ?? false,
        forcePcMode: json['forcePcMode'] as bool?,
        toolbarOrder: _texts(json['toolbarOrder']),
        hiddenToolbarItems: _texts(json['hiddenToolbarItems']),
        quickToolEntries:
            (json['quickToolEntries'] as List?)
                ?.map((e) => Map<String, dynamic>.from(e as Map))
                .toList() ??
            const [],
        defaultDockedPanels: _texts(json['defaultDockedPanels']),
        desktopPanelWidth: _width(json['desktopPanelWidth']),
        desktopToolPanelWidth: _width(json['desktopToolPanelWidth']),
        toolOptionDockOrder: _texts(json['toolOptionDockOrder']),
        rightDockOrder: _texts(json['rightDockOrder']),
        toolDockLayouts: _toolDockLayouts(json['toolDockLayouts']),
      );

  /// ツール別配置を読む。旧JSONに無ければ空。ツール名でないキーや
  /// 配置でない値は読み捨てる（壊れた項目でプリセット全体を失わない）。
  static Map<String, Map<String, dynamic>> _toolDockLayouts(Object? value) {
    if (value is! Map) return const {};
    return {
      for (final entry in value.entries)
        if (entry.key is String && entry.value is Map)
          entry.key as String: {
            for (final field in (entry.value as Map).entries)
              if (field.key is String) field.key as String: field.value,
          },
    };
  }

  /// 文字列の一覧を読む。文字列でない項目があれば、ここで型の違いとして
  /// 扱う（`cast`は使うときまで確かめないので、読み込みは通って、後で
  /// 適用・保存するときに例外になる）。
  static List<String> _texts(Object? value) =>
      value == null ? const [] : List<String>.from(value as List);

  /// A dock width inside the range the settings keep it in; a
  /// non-finite value (1e999 in a hand-made file) would throw when
  /// the preset is saved again as JSON.
  static double? _width(Object? value) {
    if (value is! num || !value.isFinite) return null;
    return value.toDouble().clamp(200.0, 480.0);
  }
}
