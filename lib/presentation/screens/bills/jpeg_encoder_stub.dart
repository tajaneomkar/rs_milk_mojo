import 'dart:typed_data';

/// Only the web has a browser encoder; other platforms compress the pixels
/// in a background isolate instead.
Future<Uint8List?> encodeJpeg(Uint8List rgba, int width, int height) async =>
    null;
