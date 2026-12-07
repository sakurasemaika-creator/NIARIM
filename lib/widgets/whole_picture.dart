import 'package:flutter/widgets.dart';

/// A picture shown whole inside its box: scaled to fit, centred, nothing
/// cut off. The rest of the box is left as it is (the card's own surface).
///
/// [paper] is laid behind the picture's own rectangle only (a work's paper:
/// its background colour, or the checkerboard where it is transparent), and
/// [cornerRadius] rounds that rectangle. The rectangle's shape is the
/// picture's own, known once it is decoded; until then it is [aspectRatio]
/// (the shape the picture is expected to have, such as the work's canvas).
///
/// [image] is resolved the way [Image] resolves it (deferred while the list
/// flings), so the same provider shares one decode with the image cache and
/// anything that precached it.
class WholePicture extends StatefulWidget {
  const WholePicture({
    super.key,
    required this.image,
    this.paper,
    this.aspectRatio,
    this.cornerRadius = 0,
    this.errorBuilder,
  });

  final ImageProvider image;

  /// Laid behind the picture's rectangle (null: nothing).
  final Widget? paper;

  /// The picture's expected width ÷ height before it is decoded (null: the
  /// rectangle is not drawn until it is).
  final double? aspectRatio;

  /// The corners of the picture's rectangle: this radius, but no more than
  /// a quarter of its shorter side (a wide picture in a square box stays a
  /// rectangle with rounded corners, not a capsule).
  final double cornerRadius;

  /// What fills the whole box when the picture cannot be read (null:
  /// nothing).
  final WidgetBuilder? errorBuilder;

  @override
  State<WholePicture> createState() => _WholePictureState();
}

class _WholePictureState extends State<WholePicture> {
  late final DisposableBuildContext<State<WholePicture>> _scrollAwareContext =
      DisposableBuildContext<State<WholePicture>>(this);
  late final ImageStreamListener _listener = ImageStreamListener(
    _onImage,
    onError: _onError,
  );
  ImageStream? _stream;
  double? _ratio;
  bool _failed = false;

  /// While listening starts: a picture or an error already there arrives
  /// at once, while the widget is about to build anyway.
  bool _resolving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(WholePicture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) {
      _ratio = null;
      _failed = false;
      _resolve();
    }
  }

  void _resolve() {
    final stream = ScrollAwareImageProvider<Object>(
      context: _scrollAwareContext,
      imageProvider: widget.image,
    ).resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _resolving = true;
    try {
      _stream = stream..addListener(_listener);
    } finally {
      _resolving = false;
    }
  }

  void _update(VoidCallback change) {
    if (_resolving || !mounted) {
      change();
    } else {
      setState(change);
    }
  }

  void _onImage(ImageInfo info, bool synchronousCall) {
    final ratio = info.image.width / info.image.height;
    info.dispose();
    if (!ratio.isFinite || ratio <= 0 || (ratio == _ratio && !_failed)) return;
    _update(() {
      _ratio = ratio;
      _failed = false;
    });
  }

  void _onError(Object error, StackTrace? stackTrace) {
    if (_failed) return;
    _update(() => _failed = true);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _scrollAwareContext.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return widget.errorBuilder?.call(context) ?? const SizedBox();
    final picture = Image(
      image: widget.image,
      fit: BoxFit.contain,
      // Errors are shown by [errorBuilder] over the whole box.
      errorBuilder: (_, _, _) => const SizedBox(),
    );
    final ratio = _ratio ?? widget.aspectRatio;
    if (ratio == null || !ratio.isFinite || ratio <= 0) {
      return const SizedBox();
    }
    Widget framed = Stack(
      fit: StackFit.expand,
      children: [?widget.paper, picture],
    );
    if (widget.cornerRadius > 0) {
      framed = ClipRRect(
        clipper: _CornerClipper(widget.cornerRadius),
        child: framed,
      );
    }
    return Center(
      child: AspectRatio(aspectRatio: ratio, child: framed),
    );
  }
}

class _CornerClipper extends CustomClipper<RRect> {
  const _CornerClipper(this.radius);

  final double radius;

  @override
  RRect getClip(Size size) => RRect.fromRectAndRadius(
    Offset.zero & size,
    Radius.circular(
      radius < size.shortestSide / 4 ? radius : size.shortestSide / 4,
    ),
  );

  @override
  bool shouldReclip(_CornerClipper oldClipper) => oldClipper.radius != radius;
}
