import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Encodes RGBA pixels with the browser's native JPEG encoder, which doesn't
/// block the page. Returns null if the browser can't do it.
Future<Uint8List?> encodeJpeg(Uint8List rgba, int width, int height) async {
  try {
    final canvas = web.HTMLCanvasElement()
      ..width = width
      ..height = height;
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
    final pixels = rgba.buffer.asUint8ClampedList(
      rgba.offsetInBytes,
      rgba.lengthInBytes,
    );
    ctx.putImageData(web.ImageData(pixels.toJS, width, height.toJS), 0, 0);
    final done = Completer<web.Blob?>();
    canvas.toBlob(
      ((web.Blob? blob) => done.complete(blob)).toJS,
      'image/jpeg',
      0.92.toJS,
    );
    final blob = await done.future.timeout(const Duration(seconds: 10));
    if (blob == null || blob.type != 'image/jpeg') return null;
    return (await blob.arrayBuffer().toDart).toDart.asUint8List();
  } catch (_) {
    return null;
  }
}
