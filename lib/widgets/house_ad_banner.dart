import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/font_fallback.dart';
import '../l10n/app_localizations.dart';

/// PCソフト版（Windows）の自社宣伝バナー。
///
/// スマホ版でAdMobバナーを出している枠（上部728×90／468×60／320×50、
/// 処理中ダイアログ300×250）をそのまま使い、中身だけ自社宣伝に
/// 差し替える。将来外部広告サービスが使えるようになったら、この
/// ウィジェットを枠ごと外部広告へ差し替えられるよう、枠側
/// （ad_banner_mock_widget.dart）は中身を知らない形にしてある。
///
/// ロゴの扱い（2026-12-18調査・ユーザー決定）:
/// - YouTube／X／TikTokはロゴを使わず、文字表記＋色帯の安全側。
///   TikTokは書面許可の明文、YouTubeは最小サイズ規定のため。
/// - Instagramのみ公式グリフを無改変で使う（最小29px・周囲に半分の
///   余白。守れない320×50では文字表記のみ）。
enum HouseAdDestination {
  premium,
  youtube,
  x,
  tiktok,
  instagram,
  niarimHp,
  miranimaHp,
}

/// 宣伝先の設定。URLが空の宣伝先はローテーションに入らない
/// （X・TikTok・Instagramはアカウント作成後にURLを入れて有効化する）。
class HouseAdConfig {
  const HouseAdConfig({this.urls = defaultUrls});

  static const Map<HouseAdDestination, String> defaultUrls = {
    HouseAdDestination.youtube: 'https://www.youtube.com/@MIRANIMA_App',
    // アカウント未作成。作成後にURLを設定すると有効化される。
    HouseAdDestination.x: '',
    HouseAdDestination.tiktok: '',
    HouseAdDestination.instagram: '',
    HouseAdDestination.niarimHp: 'https://niarim.miranima-studio.com/',
    HouseAdDestination.miranimaHp: 'https://miranima-studio.com/',
  };

  final Map<HouseAdDestination, String> urls;

  bool isEnabled(HouseAdDestination destination) =>
      destination == HouseAdDestination.premium ||
      (urls[destination]?.isNotEmpty ?? false);
}

/// 表示できる宣伝先の一覧。プレミアム加入者（または広告非表示特典中）には
/// プレミアム宣伝を出さず、SNS／HPだけを出す。
List<HouseAdDestination> houseAdRotation({
  required bool hidePremiumPromotion,
  HouseAdConfig config = const HouseAdConfig(),
}) {
  return HouseAdDestination.values
      .where(config.isEnabled)
      .where(
        (destination) =>
            !(hidePremiumPromotion &&
                destination == HouseAdDestination.premium),
      )
      .toList(growable: false);
}

/// 自社宣伝バナー本体。[size]は枠の実寸（728×90等、300×250）。
class HouseAdBanner extends StatefulWidget {
  const HouseAdBanner({
    super.key,
    required this.size,
    required this.hidePremiumPromotion,
    this.config = const HouseAdConfig(),
    this.initialIndex,
    this.rotationInterval = const Duration(seconds: 20),
    this.onTapDestination,
  });

  final Size size;
  final bool hidePremiumPromotion;
  final HouseAdConfig config;

  /// テスト・キャプチャ用に表示する宣伝先を固定する。
  final int? initialIndex;
  final Duration rotationInterval;

  /// テスト用にタップ遷移を差し替える。
  final void Function(HouseAdDestination destination)? onTapDestination;

  @override
  State<HouseAdBanner> createState() => _HouseAdBannerState();
}

class _HouseAdBannerState extends State<HouseAdBanner> {
  Timer? _timer;
  int _index = 0;

  List<HouseAdDestination> get _rotation => houseAdRotation(
    hidePremiumPromotion: widget.hidePremiumPromotion,
    config: widget.config,
  );

  @override
  void initState() {
    super.initState();
    _index =
        widget.initialIndex ?? (DateTime.now().millisecondsSinceEpoch ~/ 20000);
    _timer = Timer.periodic(widget.rotationInterval, (_) {
      if (mounted) setState(() => _index++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _open(HouseAdDestination destination) async {
    if (widget.onTapDestination != null) {
      widget.onTapDestination!(destination);
      return;
    }
    if (destination == HouseAdDestination.premium) {
      context.go('/premium');
      return;
    }
    final url = widget.config.urls[destination];
    if (url == null || url.isEmpty) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final rotation = _rotation;
    if (rotation.isEmpty) return const SizedBox.shrink();
    final destination = rotation[_index % rotation.length];
    return Semantics(
      button: true,
      label: _title(AppLocalizations.of(context)!, destination),
      child: GestureDetector(
        key: Key('house-ad-${destination.name}'),
        onTap: () => _open(destination),
        child: SizedBox(
          width: widget.size.width,
          height: widget.size.height,
          child: _HouseAdFace(
            destination: destination,
            size: widget.size,
            config: widget.config,
          ),
        ),
      ),
    );
  }
}

String _title(AppLocalizations l10n, HouseAdDestination destination) =>
    switch (destination) {
      HouseAdDestination.premium => l10n.houseAdPremiumTitle,
      HouseAdDestination.youtube => l10n.houseAdYoutubeTitle,
      HouseAdDestination.x => l10n.houseAdXTitle,
      HouseAdDestination.tiktok => l10n.houseAdTiktokTitle,
      HouseAdDestination.instagram => l10n.houseAdInstagramTitle,
      HouseAdDestination.niarimHp => l10n.houseAdNiarimHpTitle,
      HouseAdDestination.miranimaHp => l10n.houseAdMiranimaHpTitle,
    };

String _subtitle(AppLocalizations l10n, HouseAdDestination destination) =>
    switch (destination) {
      HouseAdDestination.premium => l10n.houseAdPremiumSubtitle,
      HouseAdDestination.youtube => l10n.houseAdYoutubeSubtitle,
      HouseAdDestination.x => l10n.houseAdXSubtitle,
      HouseAdDestination.tiktok => l10n.houseAdTiktokSubtitle,
      HouseAdDestination.instagram => l10n.houseAdInstagramSubtitle,
      HouseAdDestination.niarimHp => l10n.houseAdNiarimHpSubtitle,
      HouseAdDestination.miranimaHp => l10n.houseAdMiranimaHpSubtitle,
    };

String _cta(AppLocalizations l10n, HouseAdDestination destination) =>
    switch (destination) {
      HouseAdDestination.premium => l10n.houseAdPremiumCta,
      HouseAdDestination.youtube => l10n.houseAdYoutubeCta,
      HouseAdDestination.x => l10n.houseAdXCta,
      HouseAdDestination.tiktok => l10n.houseAdTiktokCta,
      HouseAdDestination.instagram => l10n.houseAdInstagramCta,
      HouseAdDestination.niarimHp ||
      HouseAdDestination.miranimaHp => l10n.houseAdHpCta,
    };

/// 宣伝先ごとの色。地の色そのものを宣伝先の色にして、
/// 文字を読まなくても区別できる形にする。
class _Palette {
  const _Palette({
    required this.background,
    required this.foreground,
    required this.subForeground,
    required this.ctaBackground,
    required this.ctaForeground,
    this.accentBand,
  });

  final Color background;
  final Color foreground;
  final Color subForeground;
  final Color ctaBackground;
  final Color ctaForeground;

  /// 左端（横長）／上端（300×250）の色帯。
  final Color? accentBand;
}

_Palette _paletteFor(HouseAdDestination destination) => switch (destination) {
  HouseAdDestination.premium => const _Palette(
    background: Color(0xFF3B1747),
    foreground: Colors.white,
    subForeground: Color(0xFFFFE3A3),
    ctaBackground: Color(0xFFFFC440),
    ctaForeground: Color(0xFF3B1747),
  ),
  HouseAdDestination.youtube => const _Palette(
    background: Colors.white,
    foreground: Color(0xFF141216),
    subForeground: Color(0xFF5A5560),
    ctaBackground: Color(0xFFFF0033),
    ctaForeground: Colors.white,
    accentBand: Color(0xFFFF0033),
  ),
  HouseAdDestination.x => const _Palette(
    background: Colors.black,
    foreground: Colors.white,
    subForeground: Color(0xFFC9C9C9),
    ctaBackground: Colors.white,
    ctaForeground: Colors.black,
  ),
  HouseAdDestination.tiktok => const _Palette(
    background: Color(0xFF0B0B0F),
    foreground: Colors.white,
    subForeground: Color(0xFFC9C9C9),
    ctaBackground: Color(0xFFFE2C55),
    ctaForeground: Colors.white,
  ),
  HouseAdDestination.instagram => const _Palette(
    background: Colors.white,
    foreground: Color(0xFF141216),
    subForeground: Color(0xFF5A5560),
    ctaBackground: Color(0xFFC13584),
    ctaForeground: Colors.white,
  ),
  HouseAdDestination.niarimHp => const _Palette(
    background: Color(0xFFFFF1F3),
    foreground: Color(0xFFD6264E),
    subForeground: Color(0xFF5A4A44),
    ctaBackground: Color(0xFFFF5C7A),
    ctaForeground: Colors.white,
  ),
  HouseAdDestination.miranimaHp => const _Palette(
    background: Color(0xFFFFFDF8),
    foreground: Color(0xFF26334D),
    subForeground: Color(0xFF5A5560),
    ctaBackground: Color(0xFF1D4FB0),
    ctaForeground: Colors.white,
  ),
};

/// プレミアム／HPの実キャプチャ。言語ごとに差し替えられる形にし、
/// 用意のない言語は日本語版へ落とす（HPは現状日本語版のみ）。
String? _captureAsset(HouseAdDestination destination, Locale locale) {
  // HPキャプチャは現状日本語版のみ。言語版を用意したらここで出し分ける。
  final _ = locale;
  // プレミアムはキャプチャなし（特典の列挙で伝える）。
  return switch (destination) {
    HouseAdDestination.niarimHp => 'assets/house_ads/niarim_hp_capture_ja.jpg',
    HouseAdDestination.miranimaHp =>
      'assets/house_ads/miranima_hp_capture_ja.jpg',
    _ => null,
  };
}

class _HouseAdFace extends StatelessWidget {
  const _HouseAdFace({
    required this.destination,
    required this.size,
    required this.config,
  });

  final HouseAdDestination destination;
  final Size size;
  final HouseAdConfig config;

  bool get _rectangle => size.height >= 200;

  @override
  Widget build(BuildContext context) {
    final palette = _paletteFor(destination);
    final face = ColoredBox(
      color: palette.background,
      child: _rectangle
          ? _buildRectangle(context, palette)
          : _buildLeaderboard(context, palette),
    );
    // TikTokのシアン／マゼンタ帯とInstagramのグラデーション帯は
    // ロゴから離れた自社装飾として帯だけに使う。
    return switch (destination) {
      HouseAdDestination.tiktok => Stack(
        children: [
          Positioned.fill(child: face),
          const Positioned(right: 0, top: 0, bottom: 0, child: _TiktokBands()),
        ],
      ),
      HouseAdDestination.instagram => Stack(
        children: [
          Positioned.fill(child: face),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SizedBox(height: 5, child: _InstagramGradientBand()),
          ),
        ],
      ),
      HouseAdDestination.x => Stack(
        children: [
          Positioned.fill(child: face),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SizedBox(
              height: 3,
              child: ColoredBox(color: Color(0xFF1DA1F2)),
            ),
          ),
        ],
      ),
      _ => face,
    };
  }

  Widget _buildLeaderboard(BuildContext context, _Palette palette) {
    final l10n = AppLocalizations.of(context)!;
    final compact = size.height <= 50;
    final capture = _captureAsset(destination, Localizations.localeOf(context));
    // 320×50のプレミアムはキャプチャを落とし、王冠＋金で示す。
    final showCapture = capture != null && !compact;
    final showGlyph =
        destination == HouseAdDestination.instagram && size.height >= 60;
    return Row(
      children: [
        if (palette.accentBand != null)
          SizedBox(
            width: compact ? 8 : 12,
            height: size.height,
            child: ColoredBox(color: palette.accentBand!),
          ),
        if (showCapture)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 0, 6),
            child: _CaptureImage(asset: capture, height: size.height - 12),
          ),
        if (destination == HouseAdDestination.premium)
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Icon(
              Icons.workspace_premium,
              color: const Color(0xFFFFC440),
              size: compact ? 28 : 40,
            ),
          ),
        if (showGlyph)
          // 公式グリフ最小29px＋周囲に半分の余白。
          Padding(
            padding: EdgeInsets.all(size.height >= 90 ? 19 : 15),
            child: Image.asset(
              'assets/house_ads/instagram_glyph_gradient.png',
              width: size.height >= 90 ? 38 : 30,
              height: size.height >= 90 ? 38 : 30,
            ),
          ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FittedText(
                  _title(l10n, destination),
                  style: localizedHeadingStyle(
                    context,
                    TextStyle(
                      color: palette.foreground,
                      fontSize: compact ? 15 : (size.height >= 90 ? 26 : 19),
                      height: 1.1,
                    ),
                  ),
                ),
                if (!compact || size.width >= 468)
                  _FittedText(
                    _subtitle(l10n, destination),
                    style: TextStyle(
                      color: palette.subForeground,
                      fontSize: size.height >= 90 ? 14 : 11,
                      height: 1.2,
                    ),
                  ),
              ],
            ),
          ),
        ),
        // プレミアムはCTAを一番右に置き、その左隣に限定機能を列挙する。
        if (destination == HouseAdDestination.premium && !compact)
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(right: 14),
              child: _PremiumFeatures(
                text: l10n.houseAdPremiumFeatures,
                color: palette.subForeground,
                fontSize: size.height >= 90 ? 14 : 11,
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.only(right: compact ? 8 : 16),
          child: compact
              ? _CtaChip(palette: palette, label: null)
              : _CtaChip(palette: palette, label: _cta(l10n, destination)),
        ),
        // TikTokの帯とCTAが重ならないよう右に逃がす。
        if (destination == HouseAdDestination.tiktok) const SizedBox(width: 56),
      ],
    );
  }

  Widget _buildRectangle(BuildContext context, _Palette palette) {
    final l10n = AppLocalizations.of(context)!;
    final capture = _captureAsset(destination, Localizations.localeOf(context));
    return Column(
      children: [
        if (palette.accentBand != null)
          SizedBox(
            height: 10,
            width: double.infinity,
            child: ColoredBox(color: palette.accentBand!),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (capture != null)
                  Flexible(child: _CaptureImage(asset: capture, height: 118)),
                if (destination == HouseAdDestination.instagram)
                  Padding(
                    // 公式グリフ64px＋周囲32pxの余白。
                    padding: const EdgeInsets.all(32),
                    child: Image.asset(
                      'assets/house_ads/instagram_glyph_gradient.png',
                      width: 64,
                      height: 64,
                    ),
                  ),
                if (destination == HouseAdDestination.premium)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Icon(
                      Icons.workspace_premium,
                      color: Color(0xFFFFC440),
                      size: 30,
                    ),
                  ),
                const SizedBox(height: 8),
                _FittedText(
                  _title(l10n, destination),
                  textAlign: TextAlign.center,
                  style: localizedHeadingStyle(
                    context,
                    TextStyle(
                      color: palette.foreground,
                      fontSize: 24,
                      height: 1.15,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                _FittedText(
                  _subtitle(l10n, destination),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.subForeground,
                    fontSize: 13,
                    height: 1.25,
                  ),
                ),
                if (destination == HouseAdDestination.premium) ...[
                  const SizedBox(height: 10),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: 252,
                        child: _PremiumFeatures(
                          text: l10n.houseAdPremiumFeatures,
                          color: palette.subForeground,
                          fontSize: 13,
                          centered: true,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _CtaChip(palette: palette, label: _cta(l10n, destination)),
        ),
      ],
    );
  }
}

/// プレミアム限定機能の列挙（実際の比較表にある特典のみ）。
class _PremiumFeatures extends StatelessWidget {
  const _PremiumFeatures({
    required this.text,
    required this.color,
    required this.fontSize,
    this.centered = false,
  });

  final String text;
  final Color color;
  final double fontSize;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    // 区切りは7言語とも「 · 」にそろえてある（houseAdPremiumFeatures）。
    final items = text.split(' · ');
    return Wrap(
      alignment: centered ? WrapAlignment.center : WrapAlignment.start,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final item in items)
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: color.withValues(alpha: 0.55)),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              child: Text(
                item.trim(),
                maxLines: 1,
                style: TextStyle(color: color, fontSize: fontSize, height: 1.2),
              ),
            ),
          ),
      ],
    );
  }
}

/// キャプチャ全体が枠内に収まる形（拡大・切り取りで帯を消さない）。
class _CaptureImage extends StatelessWidget {
  const _CaptureImage({required this.asset, required this.height});

  final String asset;
  final double height;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0x33000000)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Image.asset(asset, height: height, fit: BoxFit.contain),
      ),
    );
  }
}

class _CtaChip extends StatelessWidget {
  const _CtaChip({required this.palette, required this.label});

  final _Palette palette;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.ctaBackground,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: label == null ? 8 : 16,
          vertical: 8,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (label != null)
              Flexible(
                child: Text(
                  label!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: localizedHeadingStyle(
                    context,
                    TextStyle(
                      color: palette.ctaForeground,
                      fontSize: 15,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
            if (label != null) const SizedBox(width: 4),
            Icon(Icons.arrow_forward, color: palette.ctaForeground, size: 16),
          ],
        ),
      ),
    );
  }
}

/// 長い見出し（最長言語）でも1行に収める。
class _FittedText extends StatelessWidget {
  const _FittedText(this.text, {required this.style, this.textAlign});

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: textAlign == TextAlign.center
          ? Alignment.center
          : Alignment.centerLeft,
      child: Text(text, maxLines: 1, style: style, textAlign: textAlign),
    );
  }
}

class _TiktokBands extends StatelessWidget {
  const _TiktokBands();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(72, double.infinity),
      painter: _TiktokBandsPainter(),
    );
  }
}

class _TiktokBandsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cyan = Paint()..color = const Color(0xFF25F4EE);
    final magenta = Paint()..color = const Color(0xFFFE2C55);
    final slant = size.height * 0.45;
    canvas.drawPath(
      Path()
        ..moveTo(size.width - 34 + slant * 0.4, 0)
        ..lineTo(size.width - 16 + slant * 0.4, 0)
        ..lineTo(size.width - 16 - slant * 0.6, size.height)
        ..lineTo(size.width - 34 - slant * 0.6, size.height)
        ..close(),
      cyan,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width - 12 + slant * 0.4, 0)
        ..lineTo(size.width + 6 + slant * 0.4, 0)
        ..lineTo(size.width + 6 - slant * 0.6, size.height)
        ..lineTo(size.width - 12 - slant * 0.6, size.height)
        ..close(),
      magenta,
    );
  }

  @override
  bool shouldRepaint(_TiktokBandsPainter oldDelegate) => false;
}

class _InstagramGradientBand extends StatelessWidget {
  const _InstagramGradientBand();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF405DE6),
            Color(0xFF833AB4),
            Color(0xFFC13584),
            Color(0xFFF56040),
            Color(0xFFFCAF45),
          ],
        ),
      ),
    );
  }
}
