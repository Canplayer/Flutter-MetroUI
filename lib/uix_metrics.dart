/// UIX design metrics shared by the reconstructed controls.
library;

import 'dart:math' as math;

/// 480-wide design units -> Flutter logical pixels (480 -> 384).
const double uixScale = 0.8;

/// UIX's default perspective at the 480 × 800 design resolution.
const double uixPerspective = 1 / (2 * 800 * uixScale);

/// Perspective for a centered, front-facing UIX camera.
///
/// UIXRender scales layout XYZ by -Eye.z / (2 * Zn) before applying the view
/// matrix. With Eye translated by half the viewport's long side, Eye.z cancels
/// in the homogeneous divide and the effective distance is Zn * longSide.
double uixCameraPerspective(double width, double height, {double zn = 2}) {
  final extent = math.max(width, height);
  return extent > 0 ? 1 / (zn * extent) : 0;
}

/// UIX point sizes to Flutter logical pixels. Use [uixScale] alone for
/// geometry defined in 480-wide design units.
const double uixFontScale = (96 / 72) * uixScale;

/// Converts a UIX `FontSize` value to a Flutter `fontSize`.
///
/// The value stored in the UIX resources is a point size: the renderer
/// multiplies it by 4/3 (96/72) before creating the text format
/// (`UIXRender.dll` VA 0x10035cf7 and 0x10035995 load the float at object+8,
/// multiply it by the double at 0x10019bc8 = 4/3 and pass it together with a
/// 700 font weight). The project then applies [uixScale].
///
/// Cross-check: the WP8 panorama title is 128 points; 128 * 4/3 * 0.8 =
/// 136.5, matching the 135 measured from device screenshots
/// (`WP8与Flutter的Panorama字号差异.md`).
double uixFontSize(double points) => points * uixFontScale;
