class BackupException implements Exception {
  BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}
