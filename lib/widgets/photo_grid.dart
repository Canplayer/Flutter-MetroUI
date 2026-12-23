import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter/material.dart' show Theme;

import '../uix_metrics.dart';
import 'tile.dart';

// Gallery!ListLayouts 0x4b12, 0x4b3d. At WVGA both layouts occupy 432 units.
class MetroPhotoGrid extends StatelessWidget {
  const MetroPhotoGrid({
    super.key,
    required this.children,
    this.columns = 4,
    this.side = 99,
  }) : assert(columns > 0 && side > 0);
  const MetroPhotoGrid.albums({super.key, required this.children})
    : columns = 2,
      side = 210;
  const MetroPhotoGrid.favorites({super.key, required this.children})
    : columns = 2,
      side = 173;
  final List<Widget> children;
  final int columns;
  final double side;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const gap = 12 * uixScale;
      final size = math.min(
        side * uixScale,
        math.max(0.0, (c.maxWidth - gap * (columns - 1)) / columns),
      );
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children)
            SizedBox.square(dimension: size, child: child),
        ],
      );
    },
  );
}

/// A square image tile with a first-frame fade and selection overlay.
class MetroPhotoTile extends StatelessWidget {
  const MetroPhotoTile({
    super.key,
    required this.image,
    required this.onTap,
    this.selecting = false,
    this.selected = false,
    this.checkmark,
    this.selectionColor,
  });
  final ImageProvider image;
  final VoidCallback? onTap;
  final Widget? checkmark;
  final Color? selectionColor;
  final bool selecting, selected;
  @override
  Widget build(BuildContext context) {
    final accent = selectionColor ?? Theme.of(context).colorScheme.primary;
    final child = Tile(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image(
            image: image,
            fit: BoxFit.cover,
            width: 210 * uixScale,
            frameBuilder: (_, child, frame, synchronous) {
              if (synchronous || frame == null) return child;
              // GalleryAnimations.FadeFromBlack, 0x5871..0x5889.
              return TweenAnimationBuilder<double>(
                tween: Tween(begin: .3, end: 1),
                duration: const Duration(milliseconds: 300),
                child: child,
                builder: (_, alpha, photo) =>
                    Opacity(opacity: alpha, child: photo),
              );
            },
          ),
          if (selected)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(width: 4 * uixScale, color: accent),
              ),
            ),
          if (selecting)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                width: 32 * uixScale,
                height: 32 * uixScale,
                decoration: BoxDecoration(
                  color: selected ? accent : const Color(0x77000000),
                  border: Border.all(
                    color: const Color(0xffffffff),
                    width: 2 * uixScale,
                  ),
                ),
                child: selected
                    ? checkmark ??
                          Image.asset(
                            'assets/photo_check.png',
                            package: 'metro_ui',
                          )
                    : null,
              ),
            ),
        ],
      ),
    );
    return child;
  }
}
