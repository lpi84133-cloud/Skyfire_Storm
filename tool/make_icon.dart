import 'dart:io';
import 'package:image/image.dart' as img;

/// Builds a clean, full-bleed adaptive icon from the framed icon.png.
///
/// The original icon has a decorative golden frame that gets chopped by the
/// launcher's adaptive mask. We crop the frame away so the edges become the
/// inner blue/lightning scene, which the mask can round off cleanly. The
/// cropped scene is used as a full-bleed adaptive background; the foreground
/// is fully transparent.
void main() {
  final src = img.decodePng(File('assets/icon.png').readAsBytesSync());
  if (src == null) {
    stderr.writeln('could not decode assets/icon.png');
    exit(1);
  }

  const keep = 0.82; // keep the central 82% -> removes the ~9% golden frame
  final cropW = (src.width * keep).round();
  final cropH = (src.height * keep).round();
  final x0 = ((src.width - cropW) / 2).round();
  final y0 = ((src.height - cropH) / 2).round();

  final cropped = img.copyCrop(src, x: x0, y: y0, width: cropW, height: cropH);
  final full = img.copyResize(cropped,
      width: 1024, height: 1024, interpolation: img.Interpolation.cubic);
  File('assets/icon_full.png').writeAsBytesSync(img.encodePng(full));

  final transparent = img.Image(width: 1024, height: 1024, numChannels: 4);
  img.fill(transparent, color: img.ColorRgba8(0, 0, 0, 0));
  File('assets/icon_transparent.png')
      .writeAsBytesSync(img.encodePng(transparent));

  stdout.writeln('wrote assets/icon_full.png and assets/icon_transparent.png');
}
