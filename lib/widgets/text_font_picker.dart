import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/accent_text_theme.dart';
import '../config/font_fallback.dart';
import '../l10n/app_localizations.dart';
import '../models/bundled_fonts.dart';
import '../models/downloadable_font.dart';
import '../models/font_asset.dart';
import '../screens/settings/font_catalog_tab.dart';
import '../services/font_service.dart';
import '../utils/file_size_label.dart';
import '../utils/name_collation.dart';
import 'icon_notice.dart';
import 'keep_together_text.dart';
import 'list_ink_clip.dart';
import 'typing_dialog_inset.dart';

/// 文字（テキストレイヤー・タイムラインの文字・文字のウォーターマーク）の
/// 標準のフォントのファミリー名。
const kStandardTextFontFamily = 'Roboto';

/// [family]（`TextObject.fontFamily`の値）を一覧に出す名前。
///
/// 標準・同梱の書体は表示の言語の名前、ダウンロード・読み込んだ書体は
/// 付けた名前。この端末に無い書体（受け取った作品の書体など）は、カタログに
/// あればその名前、無ければファミリー名をそのまま返す。
String textFontNameOf(
  AppLocalizations l10n,
  FontService? fonts,
  String family,
) {
  if (family == kStandardTextFontFamily) return l10n.canvasTextStandardFont;
  // 同梱をやめた源ノ明朝（2026-12-07、オンデマンド化）。以前の作品で
  // 選んだ文字は白光明朝で描くが、欄に表示する名前は今までどおり
  // 「源ノ明朝」にする（カタログの「Noto Serif JP ExtraLight」が
  // 同じ太さの書体）。
  if (family == 'NotoSerifJP') return l10n.textFontBundledNotoSerifJp;
  for (final bundled in kBundledFonts) {
    if (bundled.family == family) return bundled.nameIn(l10n);
  }
  if (fonts != null) {
    for (final font in fonts.fonts) {
      if (fonts.familyNameOf(font) == family) return font.displayName;
    }
    const prefix = 'UserFont_';
    if (family.startsWith(prefix)) {
      final id = family.substring(prefix.length);
      for (final entry in fonts.catalog) {
        if (entry.id == id) return entry.displayName;
      }
      return id;
    }
  }
  return family;
}

/// 文字のフォントを選ぶ欄。押すと[showTextFontPicker]を開き、選んだ
/// ファミリー名を[onChanged]へ渡す。欄の名前はその書体で描く。
class TextFontField extends StatelessWidget {
  const TextFontField({
    super.key,
    required this.family,
    required this.onChanged,
  });

  /// 選んでいるファミリー名（`TextObject.fontFamily`の値）。
  final String family;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final fonts = Provider.of<FontService?>(context);
    final name = textFontNameOf(l10n, fonts, family);
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: () async {
          final picked = await showTextFontPicker(context, current: family);
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: l10n.canvasTextFontLabel,
            isDense: true,
            suffixIcon: const Icon(Icons.arrow_drop_down),
          ),
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: family == kStandardTextFontFamily
                ? null
                : TextStyle(fontFamily: family),
          ),
        ),
      ),
    );
  }
}

/// 文字のフォントを選ぶダイアログを開き、選んだファミリー名を返す
/// （閉じただけならnull）。
///
/// すぐ使えるフォント（標準・同梱・ダウンロード済み・読み込んだ書体）と、
/// 端末のフォントファイル（TTF/OTF）の読み込み、ダウンロードできるフォント
/// （カタログ）を1つの一覧に並べる。ダウンロード・読み込みが終わると、その
/// フォントを選んで閉じる（設定の「フォント管理」へ行かずに済む）。
Future<String?> showTextFontPicker(
  BuildContext context, {
  required String current,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => TextFontPickerDialog(current: current),
  );
}

class TextFontPickerDialog extends StatefulWidget {
  const TextFontPickerDialog({super.key, required this.current});

  /// 選んでいるファミリー名。
  final String current;

  @override
  State<TextFontPickerDialog> createState() => _TextFontPickerDialogState();
}

class _TextFontPickerDialogState extends State<TextFontPickerDialog> {
  final _search = TextEditingController();
  String _query = '';
  FontScript? _script;
  bool _scriptChosen = false;
  String? _category;
  String? _notice;
  bool _importing = false;

  /// 最後に押したダウンロード（終わったときにまだこれなら選んで閉じる）。
  String? _wanted;

  /// カタログの名前をそろえたもの（打つたびに2000件をそろえ直さない）。
  List<DownloadableFontEntry>? _foldedFor;
  List<String> _folded = const [];

  @override
  void initState() {
    super.initState();
    Provider.of<FontService?>(context, listen: false)?.loadCatalog();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_scriptChosen) return;
    _scriptChosen = true;
    // 表示の言語の文字を収録した書体から見せる（日本語の表示なら日本語の
    // 書体）。チップを外せばどの書体も出る。
    _script = switch (Localizations.localeOf(context).languageCode) {
      'ja' => FontScript.japanese,
      'ko' => FontScript.korean,
      'zh' => FontScript.chinese,
      _ => null,
    };
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<String> _foldedNames(List<DownloadableFontEntry> catalog) {
    if (!identical(_foldedFor, catalog)) {
      _foldedFor = catalog;
      _folded = [for (final entry in catalog) foldName(entry.displayName)];
    }
    return _folded;
  }

  void _choose(String family) => Navigator.of(context).pop(family);

  /// 検索欄のヒント。書体の数を添えた文がいつもの大きさで1行に入るときだけ
  /// それを出し、入らなければ「検索」だけにする（折り返すと欄が高くなり、
  /// 大きな文字では一覧の場所が無くなった）。
  String _searchHint(BuildContext context, String? full, double width) {
    final l10n = AppLocalizations.of(context)!;
    if (full == null) return l10n.commonSearch;
    final painter = TextPainter(
      text: TextSpan(text: full, style: Theme.of(context).textTheme.bodyLarge),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout();
    // 欄の左の印（48px）と右の余白（12px）を除いた幅。
    final fits = !painter.didExceedMaxLines && painter.width <= width - 60;
    painter.dispose();
    return fits ? full : l10n.commonSearch;
  }

  Future<void> _download(FontService fonts, DownloadableFontEntry entry) async {
    setState(() {
      _notice = null;
      _wanted = entry.id;
    });
    final l10n = AppLocalizations.of(context)!;
    try {
      await fonts.downloadCatalogFont(entry);
    } on FontDownloadException catch (error) {
      if (!mounted) return;
      setState(() => _notice = fontDownloadFailureText(l10n, error));
      return;
    }
    if (!mounted || _wanted != entry.id) return;
    final asset = fonts.fonts.where((f) => f.id == entry.id).firstOrNull;
    if (asset != null) _choose(fonts.familyNameOf(asset));
  }

  Future<void> _import(FontService fonts) async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _notice = null;
      _wanted = null;
    });
    final FilePickerResult? result;
    try {
      result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['ttf', 'otf'],
      );
    } catch (_) {
      if (mounted) setState(() => _notice = l10n.fontUnsupportedSnackbar);
      return;
    }
    final file = result?.files.firstOrNull;
    final path = file?.path;
    if (!mounted || file == null || path == null) return;
    final name = file.name.replaceAll(RegExp(r'\.[^.]+$'), '');
    setState(() => _importing = true);
    try {
      final asset = await fonts.addFont(path, name);
      if (!mounted) return;
      if (asset == null) {
        setState(() => _notice = l10n.fontUnsupportedSnackbar);
      } else {
        _choose(fonts.familyNameOf(asset));
      }
    } on FontCorruptedException {
      if (mounted) setState(() => _notice = l10n.fontCorruptedSnackbar);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fonts = Provider.of<FontService?>(context);
    final folded = foldName(_query.trim());
    bool shown(String name) => folded.isEmpty || nameMatches(name, folded);

    final ready =
        <({String family, String name, bool preview, FontAsset? asset})>[
          (
            family: kStandardTextFontFamily,
            name: l10n.canvasTextStandardFont,
            preview: false,
            asset: null,
          ),
          for (final bundled in kBundledFonts)
            (
              family: bundled.family,
              name: bundled.nameIn(l10n),
              preview: true,
              asset: null,
            ),
          if (fonts != null)
            for (final font in [
              ...fonts.fonts.where((f) => f.isFavorite),
              ...fonts.fonts.where((f) => !f.isFavorite),
            ])
              (
                family: fonts.familyNameOf(font),
                name: font.displayName,
                preview: true,
                asset: font,
              ),
        ].where((font) => shown(font.name)).toList();

    final catalog = fonts?.catalog ?? const <DownloadableFontEntry>[];
    final names = _foldedNames(catalog);
    final offered = <DownloadableFontEntry>[
      for (var i = 0; i < catalog.length; i++)
        if ((_script == null || catalog[i].covers(_script!)) &&
            (_category == null || catalog[i].category == _category) &&
            (folded.isEmpty || names[i].contains(folded)))
          catalog[i],
    ];

    final sectionStyle = localizedHeadingStyle(
      context,
      TextStyle(
        fontSize: 14,
        height: kHeadingLineHeight,
        letterSpacing: 0.5,
        color: scheme.onSurfaceVariant,
      ),
    );
    Widget section(String title) => Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 24, 4),
      child: Semantics(
        header: true,
        child: wordsText(context, title, style: sectionStyle),
      ),
    );

    Widget readyRow(
      ({String family, String name, bool preview, FontAsset? asset}) font,
    ) {
      final selected = font.family == widget.current;
      return ListTile(
        key: ValueKey('textFontReady-${font.family}'),
        selected: selected,
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        title: Text(
          font.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: font.preview ? TextStyle(fontFamily: font.family) : null,
        ),
        trailing: selected ? const Icon(Icons.check) : null,
        onTap: () => _choose(font.family),
      );
    }

    Widget catalogRow(FontService fonts, DownloadableFontEntry entry) {
      final downloaded = fonts.isCatalogFontDownloaded(entry);
      final downloading = fonts.isDownloading(entry.id);
      final size = entry.sizeBytes;
      final category = fontCategoryLabel(l10n, entry.category);
      final Widget trailing;
      if (downloaded) {
        trailing = Icon(Icons.check_circle, color: AccentTextTheme.of(context));
      } else if (downloading) {
        trailing = const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      } else {
        trailing = Icon(
          Icons.download_outlined,
          color: scheme.onSurfaceVariant,
          semanticLabel: l10n.fontCatalogDownloadTooltip,
        );
      }
      return ListTile(
        key: ValueKey('textFontCatalog-${entry.id}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        title: Text(entry.displayName),
        subtitle: Text(
          size == null
              ? l10n.fontCatalogEntrySubtitle(category, entry.license)
              : l10n.fontCatalogEntrySubtitleWithSize(
                  category,
                  entry.license,
                  fileSizeLabel(l10n, size),
                ),
        ),
        trailing: trailing,
        onTap: downloading
            ? null
            : downloaded
            ? () {
                final asset = fonts.fonts
                    .where((f) => f.id == entry.id)
                    .firstOrNull;
                if (asset != null) _choose(fonts.familyNameOf(asset));
              }
            : () => _download(fonts, entry),
      );
    }

    Widget chip(String label, bool selected, VoidCallback onTap) => Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );

    final scripts = {
      FontScript.japanese: l10n.fontScriptJapanese,
      FontScript.korean: l10n.fontScriptKorean,
      FontScript.chinese: l10n.fontScriptChinese,
    };

    return Dialog(
      insetPadding: typingDialogInsetPadding(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 760),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(24, 12, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.canvasTextFontLabel,
                      style:
                          theme.dialogTheme.titleTextStyle ??
                          theme.textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('textFontPickerClose'),
                    tooltip: l10n.commonClose,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: LayoutBuilder(
                builder: (context, constraints) => TextField(
                  key: const ValueKey('textFontPickerSearch'),
                  controller: _search,
                  // Enterで欄から抜けない（続けて打てる）。
                  onEditingComplete: () {},
                  decoration: InputDecoration(
                    hintText: _searchHint(
                      context,
                      fonts == null || !fonts.catalogLoaded
                          ? null
                          : l10n.fontCatalogSearchHint(catalog.length),
                      constraints.maxWidth,
                    ),
                    hintMaxLines: 1,
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
            ),
            if (fonts != null)
              SingleChildScrollView(
                key: const ValueKey('textFontPickerFilters'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: Row(
                  children: [
                    for (final script in scripts.entries)
                      chip(
                        script.value,
                        _script == script.key,
                        () => setState(
                          () => _script = _script == script.key
                              ? null
                              : script.key,
                        ),
                      ),
                    for (final category in kFontCategories)
                      chip(
                        fontCategoryLabel(l10n, category),
                        _category == category,
                        () => setState(
                          () => _category = _category == category
                              ? null
                              : category,
                        ),
                      ),
                  ],
                ),
              ),
            if (_notice != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: IconNotice.caution(_notice!, liveRegion: true),
              ),
            const SizedBox(height: 4),
            Flexible(
              child: CustomScrollView(
                key: const ValueKey('textFontPickerList'),
                slivers: [
                  SliverToBoxAdapter(child: section(l10n.textFontPickerReady)),
                  SliverList.builder(
                    itemCount: ready.length,
                    itemBuilder: (context, index) => readyRow(ready[index]),
                  ),
                  if (fonts != null)
                    SliverToBoxAdapter(
                      child: ListTile(
                        key: const ValueKey('textFontPickerImport'),
                        enabled: !_importing,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 24,
                        ),
                        leading: _importing
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: Padding(
                                  padding: EdgeInsets.all(2),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : const Icon(Icons.file_open_outlined),
                        title: wordsText(context, l10n.fontImportTitle),
                        subtitle: Text(l10n.fontImportFormats),
                        onTap: () => _import(fonts),
                      ),
                    ),
                  if (fonts != null) ...[
                    SliverToBoxAdapter(
                      child: section(l10n.textFontPickerDownloadable),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
                        child: wordsText(
                          context,
                          l10n.textFontPickerDownloadableNote,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    if (fonts.catalogLoaded && offered.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                          child: IconNotice(
                            l10n.fontCatalogNoResults,
                            icon: Icons.search_off_outlined,
                          ),
                        ),
                      ),
                    SliverList.builder(
                      itemCount: offered.length,
                      itemBuilder: (context, index) =>
                          catalogRow(fonts, offered[index]),
                    ),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 12)),
                ],
              ).clipListInk(),
            ),
          ],
        ),
      ),
    );
  }
}
