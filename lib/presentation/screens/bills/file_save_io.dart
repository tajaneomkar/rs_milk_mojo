import 'dart:io';
import 'dart:typed_data';

/// Writes [bytes] to [path] (desktop "Save as" result).
Future<void> writeBytesToPath(String path, Uint8List bytes) async {
  await File(path).writeAsBytes(bytes, flush: true);
}
