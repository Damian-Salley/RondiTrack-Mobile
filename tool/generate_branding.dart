import 'dart:io';

import 'package:image/image.dart' as img;

void main() {
  const themes = {
    'dev': (72, 54, 130, 172, 149, 255, 1),
    'staging': (111, 62, 15, 255, 193, 104, 2),
    'prod': (14, 82, 68, 100, 228, 176, 3),
  };
  for (final entry in themes.entries) {
    final (r, g, b, ar, ag, ab, marks) = entry.value;
    final base = img.ColorRgb8(r, g, b);
    final accent = img.ColorRgb8(ar, ag, ab);
    final white = img.ColorRgb8(255, 255, 255);
    final canvas = img.Image(width: 512, height: 512);
    img.fill(canvas, color: base);
    // The stacked marks distinguish flavours even in grayscale.
    img.fillCircle(canvas, x: 256, y: 248, radius: 150, color: accent);
    img.fillCircle(canvas, x: 256, y: 248, radius: 128, color: base);
    img.drawLine(
      canvas,
      x1: 201,
      y1: 194,
      x2: 201,
      y2: 302,
      color: white,
      thickness: 18,
    );
    img.drawLine(
      canvas,
      x1: 201,
      y1: 194,
      x2: 270,
      y2: 194,
      color: white,
      thickness: 18,
    );
    img.drawLine(
      canvas,
      x1: 270,
      y1: 194,
      x2: 296,
      y2: 224,
      color: white,
      thickness: 18,
    );
    img.drawLine(
      canvas,
      x1: 296,
      y1: 224,
      x2: 270,
      y2: 251,
      color: white,
      thickness: 18,
    );
    img.drawLine(
      canvas,
      x1: 270,
      y1: 251,
      x2: 201,
      y2: 251,
      color: white,
      thickness: 18,
    );
    img.drawLine(
      canvas,
      x1: 250,
      y1: 251,
      x2: 300,
      y2: 302,
      color: white,
      thickness: 18,
    );
    for (var i = 0; i < marks; i++) {
      img.fillCircle(
        canvas,
        x: 256 + (i * 24) - (marks - 1) * 12,
        y: 347,
        radius: 7,
        color: accent,
      );
    }
    File('assets/branding/${entry.key}.png')
        .writeAsBytesSync(img.encodePng(canvas));
  }
}
