/// An error that can be shown to the farmer. [key] is a translation key
/// (see `strings_*.dart`), never a technical message.
class AppException implements Exception {
  const AppException(this.key, {this.detail});

  final String key;

  /// Optional technical detail for logs only. Never shown to the farmer.
  final String? detail;

  @override
  String toString() => 'AppException($key${detail == null ? '' : ': $detail'})';
}
