/// PC/DeXモードでキャンバス画面に常設ドッキング表示できるパネルの種類。
/// どれを既定でドッキング表示しておくかは`SettingsService`に保存され、
/// ワークスペースプリセット（`WorkspacePreset`）にも含めて保存・復元
/// できる。スマホ表示ではこの一覧は使わない（誤タップ防止のため常に
/// 全パネル非表示スタートのまま）。
enum CanvasDockPanel {
  brush,
  colorPicker,
  layer,
  tone,
  stamp,
  penSubTool,
  // 太さ・不透明度（指・ぼかし・モザイクでは範囲・度合い）の窓。
  // 以前はドック列下部に固定されていたが、ほかの窓と同じく並び・
  // 開閉・折り畳み・移動・保存ができるドック窓にした
  // （所有者の依頼、2026-12-18）。
  brushParams,
  bucket,
  // 「やること」単位の専用窓（所有者の依頼、2026-12-18）。手法は
  // それぞれの窓の中で選ぶ。bucketは旧保存値として読み、fillへ寄せる。
  eraser,
  fill,
  selection,
  transform,
  blur,
  shape,
  text,
  onionSkin,
  ruler,
  filter,
  quickTool,
  colorAdjust,
  canvasPreview,
  reference,
}

/// Legacy per-material dock IDs remain readable in existing saved
/// workspaces. Their UI now lives inside the one tabbed pen-subtool window.
bool isLegacyMaterialDock(CanvasDockPanel value) =>
    value == CanvasDockPanel.brush ||
    value == CanvasDockPanel.tone ||
    value == CanvasDockPanel.stamp;

CanvasDockPanel canonicalCanvasDock(CanvasDockPanel value) =>
    isLegacyMaterialDock(value)
    ? CanvasDockPanel.penSubTool
    : value == CanvasDockPanel.bucket
    ? CanvasDockPanel.fill
    : value;

/// 一覧系の窓だけ、列の余った高さで伸ばす。設定系の窓は内容の高さで
/// 固定し、空いた分はキャンバスが広がる（所有者の依頼、2026-12-18）。
bool dockPanelGrowsWithSurplus(CanvasDockPanel panel) => switch (panel) {
  CanvasDockPanel.penSubTool ||
  CanvasDockPanel.layer ||
  CanvasDockPanel.filter ||
  CanvasDockPanel.reference ||
  CanvasDockPanel.quickTool => true,
  _ => false,
};

List<CanvasDockPanel> uniqueCanonicalCanvasDocks(
  Iterable<CanvasDockPanel> panels,
) {
  final seen = <CanvasDockPanel>{};
  return [
    for (final panel in panels)
      if (seen.add(canonicalCanvasDock(panel))) canonicalCanvasDock(panel),
  ];
}

/// 左ドック（ツールオプションドック）の、ツール1つ分の配置。
///
/// 左ドック全体がツールに連動する（所有者の依頼、2026-12-18）ため、
/// パネルの並び・表示/非表示・列幅をツールごとに保存する。右ドックは
/// ツールによらない共通の1設定のままなので、ここには含めない。
/// [width]がnullのときは、共通の左列幅（`desktopToolPanelWidth`）を使う。
class ToolDockLayout {
  /// 左ドックに積む順番。表示していないパネルも順番だけは保持する。
  final List<CanvasDockPanel> order;

  /// [order]のうち表示するパネル。
  final Set<CanvasDockPanel> visible;

  /// 左列の幅。nullは未設定（共通の左列幅を使う）。
  final double? width;

  const ToolDockLayout({
    required this.order,
    required this.visible,
    this.width,
  });

  ToolDockLayout copyWith({
    List<CanvasDockPanel>? order,
    Set<CanvasDockPanel>? visible,
    double? width,
  }) => ToolDockLayout(
    order: order ?? this.order,
    visible: visible ?? this.visible,
    width: width ?? this.width,
  );

  Map<String, dynamic> toJson() => {
    'order': order.map((panel) => panel.name).toList(),
    // 表示集合は並び順に沿って書く（保存のたびに順序がぶれないように）。
    'visible': [
      for (final panel in order)
        if (visible.contains(panel)) panel.name,
      for (final panel in visible)
        if (!order.contains(panel)) panel.name,
    ],
    'width': width,
  };

  /// 保存された配置を読む。知らないパネル名・重複・旧素材パネル
  /// （brush/tone/stamp）は読み捨て／正規化し、型の違う項目は
  /// 未設定として扱う（壊れた保存で起動を止めない）。
  factory ToolDockLayout.fromJson(Map<String, dynamic> json) {
    final byName = CanvasDockPanel.values.asNameMap();
    List<CanvasDockPanel> panels(Object? value) => value is List
        ? uniqueCanonicalCanvasDocks(
            value
                .whereType<String>()
                .map((name) => byName[name])
                .whereType<CanvasDockPanel>(),
          )
        : const [];
    final order = List<CanvasDockPanel>.of(panels(json['order']));
    final visible = panels(json['visible']).toSet();
    // 表示するのに並びに無いパネルは末尾へ補う（表示指定を失わない）。
    for (final panel in visible) {
      if (!order.contains(panel)) order.add(panel);
    }
    final rawWidth = json['width'];
    return ToolDockLayout(
      order: order,
      visible: visible,
      width: rawWidth is num && rawWidth.isFinite
          ? rawWidth.toDouble().clamp(200.0, 480.0)
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ToolDockLayout &&
      other.width == width &&
      other.order.length == order.length &&
      other.visible.length == visible.length &&
      other.visible.containsAll(visible) &&
      [
        for (var i = 0; i < order.length; i++) other.order[i] == order[i],
      ].every((same) => same);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(order),
    Object.hashAllUnordered(visible),
    width,
  );
}
