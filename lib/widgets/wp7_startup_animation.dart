import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../animations.dart';
import 'progress_bar.dart';

/// WP7 ShellFrame!StartupShutdown.uix layers on a centered 480×800 canvas.
/// Return a Positioned child for each layer. Multiply design units by scale.
/// The duration before exit is fixed for the lifetime of this widget.
class Wp7StartupAnimation extends StatefulWidget {
  const Wp7StartupAnimation({
    super.key,
    required this.layerBuilder,
    this.onCompleted,
    this.exitAfter = const Duration(seconds: 2),
  });
  final Widget Function(
    BuildContext context,
    Wp7StartupLayer layer,
    double scale,
  )
  layerBuilder;
  final VoidCallback? onCompleted;
  final Duration exitAfter;
  @override
  State<Wp7StartupAnimation> createState() => _StartupState();
}

class _StartupState extends State<Wp7StartupAnimation>
    with SingleTickerProviderStateMixin {
  late final int _readyMs = math.max(1500, widget.exitAfter.inMilliseconds);
  static const _outMs = 167;
  late final AnimationController _clock;

  @override
  void initState() {
    super.initState();
    _clock =
        AnimationController(
            vsync: this,
            duration: Duration(milliseconds: _readyMs + _outMs),
          )
          ..forward().whenComplete(() {
            if (!mounted) return;
            widget.onCompleted?.call();
          });
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Center the original 480 × 800 canvas without stretching the images.
      final scale = math.min(
        constraints.maxWidth / 480,
        constraints.maxHeight / 800,
      );
      final layers = [
        for (final track in Wp7StartupLayer.values)
          widget.layerBuilder(context, track, scale),
      ];
      return Center(
        child: SizedBox(
          width: 480 * scale,
          height: 800 * scale,
          child: AnimatedBuilder(
            animation: _clock,
            builder: (context, _) {
              final ms = _clock.value * (_readyMs + _outMs);
              return Stack(
                fit: StackFit.expand,
                children: [
                  for (final track in Wp7StartupLayer.values)
                    track._build(ms, scale, _readyMs, layers[track.index]),
                  // 0x1f4 and 0x240: the indeterminate indicator runs invisibly
                  // until OpeningPic3Animation completes.
                  Positioned(
                    top: 500 * scale,
                    left: 0,
                    right: 0,
                    child: Opacity(
                      opacity: ms >= 1500 && ms < _readyMs ? 1 : 0,
                      child: ProgressBar(
                        height: 4 * scale,
                        minWidth: 4 * scale,
                        background: const Color(0x00000000),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
    },
  );
}

enum Wp7StartupLayer {
  jewel(0, 1100, 100, 100),
  title(200, 1200, 400, 150),
  subtitle(400, 1400, 600, 200);

  const Wp7StartupLayer(
    this.delay,
    this.rotateEnd,
    this.slideStart,
    this.distance,
  );
  final double delay, rotateEnd, slideStart, distance;

  Widget _build(double ms, double scale, int readyMs, Widget child) {
    double interval(double from, double to) =>
        ((ms - from) / (to - from)).clamp(0.0, 1.0);
    final entering = ms < readyMs;
    final rotate = interval(delay + 100, rotateEnd);
    final curve = this == jewel ? const UixLog(300) : const UixLog(10);
    final angle = entering
        ? (curve.transform(rotate) - 1) * math.pi / 2
        : 50 *
              math.pi /
              180 *
              const UixExp(150)
                  .transform(interval(readyMs.toDouble(), readyMs + 167.0));
    final pivot = this == jewel && entering ? 0.0 : -48 * scale;
    final slide =
        distance *
        scale *
        (1 - const UixLog(10).transform(interval(slideStart, 1500)));
    // Both the parent panel and its image own the same 100 ms alpha ramp.
    final fade = interval(delay, delay + 100);
    final alpha = fade * fade;
    return Transform(
      transform: Matrix4.identity()
        ..translateByDouble(
          pivot,
          0,
          this == jewel && entering ? .5 * scale : 0,
          1,
        )
        ..rotateY(angle)
        ..translateByDouble(
          slide - pivot,
          0,
          this == jewel && entering ? -.5 * scale : 0,
          1,
        ),
      child: Opacity(
        opacity: alpha * (1 - interval(readyMs + 166.0, readyMs + 167.0)),
        child: Stack(clipBehavior: Clip.none, children: [child]),
      ),
    );
  }
}
