import 'package:flutter/material.dart';
import 'package:flutter_svga/flutter_svga.dart';

/// Looping dock mark. Muted, same player as the gift and PK buttons.
///
/// Artwork is Microsoft Fluent Emoji (MIT): a clover for Lucky, a smile for
/// Emoji, and a controller for Games.
class DockSvgaIcon extends StatefulWidget {
  const DockSvgaIcon({
    super.key,
    required this.asset,
    required this.size,
    required this.fallback,
    this.fallbackColor = Colors.white,
  });

  final String asset;
  final double size;
  final IconData fallback;
  final Color fallbackColor;

  static const lucky = 'assets/icons/dock_lucky.svga';
  static const emoji = 'assets/icons/dock_emoji.svga';
  static const games = 'assets/icons/dock_games.svga';

  @override
  State<DockSvgaIcon> createState() => _DockSvgaIconState();
}

class _DockSvgaIconState extends State<DockSvgaIcon>
    with SingleTickerProviderStateMixin {
  SVGAAnimationController? _controller;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller?.dispose();
    _controller = null;
    super.dispose();
  }

  Future<void> _load() async {
    final controller = SVGAAnimationController(vsync: this);
    _controller = controller;
    try {
      final video = await SVGAParser.shared.decodeFromAssets(widget.asset);
      if (!mounted || _controller != controller) {
        video.dispose();
        return;
      }
      controller.videoItem = video;
      controller
        ..muted = true
        ..volume = 0
        ..repeat();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted && _controller == controller) {
        setState(() => _failed = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_failed || controller?.videoItem == null) {
      return Icon(
        widget.fallback,
        color: widget.fallbackColor,
        size: widget.size * 0.62,
      );
    }
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: SVGAImage(
        controller!,
        fit: BoxFit.contain,
        preferredSize: Size(widget.size, widget.size),
        clearsAfterStop: false,
      ),
    );
  }
}
