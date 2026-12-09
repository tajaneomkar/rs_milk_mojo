class DairyException implements Exception {
  DairyException(this.message);
  final String message;

  @override
  String toString() => message;
}

class AuthException extends DairyException {
  AuthException(super.message);
}

class PermissionDeniedException extends DairyException {
  PermissionDeniedException(super.message);
}

class OfflineBlockedException extends DairyException {
  OfflineBlockedException(super.message);
}

class ValidationException extends DairyException {
  ValidationException(super.message);
}

class ConflictException extends DairyException {
  ConflictException(super.message);
}
