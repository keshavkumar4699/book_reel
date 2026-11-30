import 'dart:io';

/// Whether [error] means the phone's storage is full ("No space left on
/// device": ENOSPC, error 28 on Android). Downloads say so, instead of
/// blaming the connection (PREMIUM_AUDIT, break it on purpose #4).
bool isOutOfSpace(Object error) {
  if (error is FileSystemException && error.osError?.errorCode == 28) return true;
  final s = '$error';
  return s.contains('No space left on device') || s.contains('ENOSPC');
}
