// Renders the QueueLess app icon as PNG so flutter_launcher_icons and
// flutter_native_splash (which require raster images) can consume the
// same artwork as the in-app SVG logo.
//
// Run from the project root:
//
//   dart run tool/generate_app_icon.dart
//
// Output: assets/logo/app_icon.png (1024×1024) — used as both the app
// launcher icon and the splash screen logo.

import 'dart:io';
import 'package:image/image.dart';

const _canvas = 1024;
final _iconBg = ColorRgb8(0x0D, 0x47, 0xA1); // brand primary
final _white = ColorRgb8(0xFF, 0xFF, 0xFF);

void main() {
  final dir = Directory('assets/logo');
  if (!dir.existsSync()) dir.createSync(recursive: true);

  // Two variants: the full app-icon (rounded background, used for launcher
  // icons and splash) and a transparent splash variant for the native splash
  // foreground layer.
  _writePng(_renderAppIcon(), 'assets/logo/app_icon.png');
  _writePng(_renderSplashLogo(), 'assets/logo/splash_logo.png');

  // ignore: avoid_print
  print('Generated assets/logo/app_icon.png and assets/logo/splash_logo.png');
}

/// Rounded-square brand icon used for launcher icons and the native splash
/// background composition.
Image _renderAppIcon() {
  final img = Image(width: _canvas, height: _canvas, numChannels: 4);
  // Transparent canvas first; iOS and adaptive-Android masks honour alpha.
  fill(img, color: ColorRgba8(0, 0, 0, 0));

  // 22.5% rounded square — iOS app-icon convention.
  fillRect(
    img,
    x1: 0,
    y1: 0,
    x2: _canvas - 1,
    y2: _canvas - 1,
    color: _iconBg,
    radius: 230,
  );

  _paintQueueMark(img);
  return img;
}

/// Same mark, transparent background — for the native splash foreground
/// when we want it to sit on a solid coloured screen.
Image _renderSplashLogo() {
  final img = Image(width: _canvas, height: _canvas, numChannels: 4);
  fill(img, color: ColorRgba8(0, 0, 0, 0));
  _paintQueueMark(img);
  return img;
}

void _paintQueueMark(Image img) {
  // Four stacked rounded bars — each shorter than the previous so the queue
  // visibly shrinks (the "less" in QueueLess).
  _drawBar(img, x: 232, y: 288, w: 500, h: 64, alpha: 140); // 0.55
  _drawBar(img, x: 232, y: 392, w: 430, h: 64, alpha: 191); // 0.75
  _drawBar(img, x: 232, y: 496, w: 350, h: 64, alpha: 230); // 0.90
  _drawBar(img, x: 232, y: 600, w: 270, h: 64, alpha: 255); // 1.00

  // Forward chevron at the head of the line — same vertices as the SVG.
  fillPolygon(
    img,
    vertices: [
      Point(612, 530),
      Point(760, 632),
      Point(612, 734),
      Point(612, 670),
      Point(564, 670),
      Point(564, 594),
      Point(612, 594),
    ],
    color: _white,
  );

  // Subtle "Q" accent dot.
  fillCircle(
    img,
    x: 794,
    y: 708,
    radius: 22,
    color: ColorRgba8(0xFF, 0xFF, 0xFF, 230),
  );
}

void _drawBar(
  Image img, {
  required int x,
  required int y,
  required int w,
  required int h,
  required int alpha,
}) {
  fillRect(
    img,
    x1: x,
    y1: y,
    x2: x + w - 1,
    y2: y + h - 1,
    color: ColorRgba8(0xFF, 0xFF, 0xFF, alpha),
    radius: 32,
  );
}

void _writePng(Image img, String path) {
  File(path).writeAsBytesSync(encodePng(img));
}
