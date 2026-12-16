import 'dart:typed_data';

/// Web has no file system access; downloads are handled by the browser.
Future<void> writeBytesToPath(String path, Uint8List bytes) async {
  throw UnsupportedError('No file system on this platform');
}
