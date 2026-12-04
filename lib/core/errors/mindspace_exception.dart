/// The fixed failure taxonomy (AD-18).
///
/// Exactly one canonical type exists per failure kind, declared here in
/// `core/`. Every epic imports these rather than declaring its own, so two
/// builders cannot produce incompatible error shapes and the presentation
/// layer has one mapping from kind to surface.
library;

/// A local read or write failed.
class StorageException implements Exception {
  const StorageException({this.operation = 'unknown'});

  /// Which storage operation failed — a name, never the data.
  final String operation;

  @override
  String toString() => 'StorageException($operation)';
}

/// A schema migration failed. Not retryable — the install needs attention.
class MigrationException implements Exception {
  const MigrationException({this.version = 0});

  /// The schema version the migration was moving to.
  final int version;

  @override
  String toString() => 'MigrationException(version $version)';
}

/// A remote request failed before the server answered.
class NetworkException implements Exception {
  const NetworkException({this.endpoint = 'unknown'});

  /// The endpoint name, never the request body.
  final String endpoint;

  @override
  String toString() => 'NetworkException($endpoint)';
}

/// The server rejected the request.
class ApiException implements Exception {
  const ApiException({this.code = 'unknown'});

  /// The error code from the proxy's error envelope.
  final String code;

  @override
  String toString() => 'ApiException($code)';
}

/// The user is not signed in.
class AuthRequiredException implements Exception {
  const AuthRequiredException();

  @override
  String toString() => 'AuthRequiredException()';
}

/// The session expired and must be renewed by signing in again.
class SessionExpiredException implements Exception {
  const SessionExpiredException();

  @override
  String toString() => 'SessionExpiredException()';
}

/// A permission was refused — microphone, or another.
class PermissionDeniedException implements Exception {
  const PermissionDeniedException({this.permission = 'unknown'});

  /// The permission that was refused.
  final String permission;

  @override
  String toString() => 'PermissionDeniedException($permission)';
}

/// The AI provider failed.
class AiProviderException implements Exception {
  const AiProviderException({this.code = 'unknown'});

  /// The error code from the proxy's error envelope.
  final String code;

  @override
  String toString() => 'AiProviderException($code)';
}

/// The speech provider failed.
class SpeechProviderException implements Exception {
  const SpeechProviderException({this.code = 'unknown'});

  /// The error code from the proxy's error envelope.
  final String code;

  @override
  String toString() => 'SpeechProviderException($code)';
}

/// A sync conflict is awaiting the user's attention.
class SyncConflictException implements Exception {
  const SyncConflictException({this.noteId = ''});

  /// The id of the note that conflicted. An id, never content.
  final String noteId;

  @override
  String toString() => 'SyncConflictException()';
}
