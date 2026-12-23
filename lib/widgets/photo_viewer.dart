import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kMinFlingVelocity;
import 'package:flutter/widgets.dart';

import '../animations.dart';
import '../metro_scroll_behavior.dart';
import '../uix_metrics.dart';

/// WP8 PhotoEntLib SPVScroller. Supply the oriented size of each image
/// and paint it with BoxFit.contain. The parent owns navigation and menus.
class MetroPhotoViewer extends StatefulWidget {
  const MetroPhotoViewer({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.itemSize,
    this.initialIndex = 0,
    this.onChanged,
    this.onFilmstripChanged,
    this.onTap,
    this.onLongPress,
  }) : assert(itemCount > 0 && initialIndex >= 0 && initialIndex < itemCount);
  final int itemCount, initialIndex;
  final IndexedWidgetBuilder itemBuilder;
  final Size Function(int index) itemSize;
  final ValueChanged<int>? onChanged;
  final ValueChanged<bool>? onFilmstripChanged;
  final VoidCallback? onTap, onLongPress;
  @override
  MetroPhotoViewerState createState() => MetroPhotoViewerState();
}

class MetroPhotoViewerState extends State<MetroPhotoViewer>
    with TickerProviderStateMixin {
  late int _index = widget.initialIndex;
  int get index => _index;
  double get scale => _scale;
  bool get isFilmstrip => _strip;

  /// Returns true when the viewer consumed Back by restoring the fitted photo.
  bool restoreFit() {
    if (_scale == 1) return false;
    _zoom(1, _size.center(Offset.zero));
    return true;
  }

  @override
  void didUpdateWidget(MetroPhotoViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemCount != widget.itemCount) {
      _stop();
      _inertia.stop();
      _index = math.min(_index, widget.itemCount - 1);
      _dx = 0;
      if (widget.itemCount == 1 && _strip) _scale = 1;
    }
  }

  void _update(VoidCallback action) {
    final previous = _index;
    final strip = _strip;
    setState(action);
    if (previous != _index) widget.onChanged?.call(_index);
    if (strip != _strip) widget.onFilmstripChanged?.call(_strip);
  }

  VoidCallback? _listener;
  void _stop() {
    _clock.stop();
    if (_listener case final listener?) _clock.removeListener(listener);
    _listener = null;
  }

  late final _clock = AnimationController(vsync: this);
  // SPVScroller 0x33a / 0x432: use the default Dragger friction
  // in filmstrip mode, without the one-picture HandleScroll snap.
  late final AnimationController _inertia = AnimationController.unbounded(
    vsync: this,
  )..addListener(() => _update(() => _positionStrip(_inertia.value)));
  double get _position => _index * _step - _dx;
  double get _limit => (widget.itemCount - 1) * _step;
  void _positionStrip(double x) {
    final offset = x.clamp(0.0, _limit);
    _index = (offset / _step).round();
    _dx = _index * _step - offset;
  }

  void _coast(double speed) {
    final motion = const MetroScrollPhysics().createBallisticSimulation(
      FixedScrollMetrics(
        minScrollExtent: 0,
        maxScrollExtent: _limit,
        pixels: _position,
        viewportDimension: _size.width,
        axisDirection: AxisDirection.right,
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      ),
      -speed,
    );
    if (motion != null) _inertia.animateWith(motion);
  }

  Size _size = Size.zero;
  double _scale = 1, _baseScale = 1, _dx = 0;
  Offset _pan = Offset.zero,
      _basePan = Offset.zero,
      _origin = Offset.zero,
      _doubleTap = Offset.zero;
  bool _pinch = false;

  bool get _strip => _scale <= .96;
  double get _step => (_size.width + 12 * uixScale) * math.min(1.0, _scale);
  @override
  void dispose() {
    _inertia.dispose();
    _clock.dispose();
    super.dispose();
  }

  Offset _bound(Offset pos, double scale) {
    final source = widget.itemSize(_index);
    final fit = applyBoxFit(BoxFit.contain, source, _size).destination;
    final x = math.max(0.0, (fit.width * scale - _size.width) / 2);
    final y = math.max(0.0, (fit.height * scale - _size.height) / 2);
    return Offset(pos.dx.clamp(-x, x), pos.dy.clamp(-y, y));
  }

  void _animate(
    Duration duration,
    Curve curve,
    void Function(double t) update,
  ) {
    _stop();
    _clock.duration = duration;
    void tick() => _update(() => update(curve.transform(_clock.value)));
    _listener = tick;
    _clock.addListener(tick);
    _clock.forward(from: 0);
  }

  void _zoom(double target, Offset focal) {
    _inertia.stop();
    final from = _scale, pan = _pan, dx = _dx;
    final point = focal - _size.center(Offset.zero);
    final end = _bound(point - (point - pan) * (target / from), target);
    _animate(const Duration(milliseconds: 500), const UixEaseIn(10, .5), (t) {
      _scale = from + (target - from) * t;
      _pan = Offset.lerp(pan, end, t)!;
      _dx = dx * (1 - t);
    });
  }

  void _start(ScaleStartDetails d) {
    _stop();
    _inertia.stop();
    _origin = d.localFocalPoint;
    _baseScale = _scale;
    _basePan = _pan;
    _pinch = d.pointerCount > 1;
  }

  void _move(ScaleUpdateDetails d) {
    _update(() {
      if (d.pointerCount > 1 || _pinch) {
        _pinch = true;
        _scale = (_baseScale * d.scale).clamp(
          widget.itemCount > 1 ? 0.6 : 1.0,
          4.0,
        );
        final center = _size.center(Offset.zero);
        _pan = _bound(
          d.localFocalPoint -
              center -
              (_origin - center - _basePan) * (_scale / _baseScale),
          _scale,
        );
        _dx = 0;
      } else if (_scale > 1) {
        _pan = _bound(_pan + d.focalPointDelta, _scale);
      } else if (_strip) {
        _positionStrip(_position - d.focalPointDelta.dx);
      } else {
        _dx = (_dx + d.focalPointDelta.dx).clamp(
          _index == widget.itemCount - 1 ? 0.0 : -_step,
          _index == 0 ? 0.0 : _step,
        );
      }
    });
  }

  void _end(ScaleEndDetails d) {
    if (_pinch) {
      if (_scale > .96 && _scale < 1.04) _zoom(1, _origin);
      return;
    }
    if (_scale > 1) return;
    final speed = d.velocity.pixelsPerSecond.dx;
    if (_strip) {
      _coast(speed);
      return;
    }
    final flick = speed.abs() > kMinFlingVelocity;
    final threshold = (_size.width > _size.height ? 50 : 30) * uixScale;
    final delta = flick
        ? -speed.sign.toInt()
        : _dx.abs() >= threshold
        ? -_dx.sign.toInt()
        : 0;
    _snap(
      (_index + delta).clamp(0, widget.itemCount - 1),
      flick ? speed : null,
    );
  }

  // SPVScroller 0x407 / 0x4ba overwrite the nominal 250 ms move time.
  void _snap(int target, double? speed) {
    final from = _dx, to = (_index - target) * _step;
    final duration = speed == null
        ? 1200
        : (400000 * uixScale / speed.abs()).round().clamp(1, 1200);
    _animate(Duration(milliseconds: duration), const UixLog(100), (t) {
      _dx = from + (to - from) * t;
      if (t == 1) {
        _index = target;
        _dx = 0;
        _pan = Offset.zero;
      }
    });
  }

  void _tap(TapUpDetails details) {
    if (_strip) {
      final offset = (details.localPosition.dx - _size.width / 2 - _dx) / _step;
      final next = (_index + offset.round()).clamp(0, widget.itemCount - 1);
      _dx += (next - _index) * _step;
      _update(() => _index = next);
      _zoom(1, details.localPosition);
    } else {
      widget.onTap?.call();
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      _size = c.biggest;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: _tap,
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                if (_scale == 1) widget.onLongPress!();
              },
        onDoubleTapDown: (d) => _doubleTap = d.localPosition,
        onDoubleTap: () => _zoom(_scale == 1 ? 2 : 1, _doubleTap),
        onScaleStart: _start,
        onScaleUpdate: _move,
        onScaleEnd: _end,
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (
                var i = math.max(0, _index - (_strip ? 2 : 1));
                i <= math.min(widget.itemCount - 1, _index + (_strip ? 2 : 1));
                i++
              )
                if (_scale <= 1 || i == _index)
                  Transform.translate(
                    key: ValueKey(i),
                    offset:
                        Offset((i - _index) * _step + _dx, 0) +
                        (i == _index ? _pan : Offset.zero),
                    child: Transform.scale(
                      scale: _scale,
                      child: ExcludeSemantics(
                        excluding: i != _index,
                        child: widget.itemBuilder(context, i),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      );
    },
  );
}
