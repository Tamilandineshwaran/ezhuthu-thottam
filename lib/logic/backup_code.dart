/// A child's progress as a short text a grown-up can copy to another phone.
/// Nothing is sent anywhere: the grown-up decides where the text goes.
library;

import 'dart:convert';
import 'dart:io';

import 'progress.dart';

enum BackupProblem {
  /// Not a backup code, or part of it is missing or changed.
  damaged,

  /// Made by a newer version of the app than this one.
  newerApp,
}

class BackupException implements Exception {
  const BackupException(this.problem);
  final BackupProblem problem;
}

const String _prefix = 'KUTTI1-';

/// Far longer than a full garden's code, so a huge paste is turned away.
const int maxBackupLength = 20000;

/// FNV-1a, to notice a code that was cut short or changed on the way.
String _checksum(String s) {
  var h = 0x811C9DC5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

String makeBackupCode(Progress p) {
  final data = p.toJson()..remove('settings'); // settings belong to the phone
  final body = base64Url.encode(gzip.encode(utf8.encode(jsonEncode(data))));
  return '$_prefix${_checksum(body)}-$body';
}

/// Reads a code made by [makeBackupCode]. Spaces and line breaks that a
/// messaging app added are ignored; any other change is noticed.
Progress readBackupCode(String input) {
  const damaged = BackupException(BackupProblem.damaged);
  if (input.length > maxBackupLength) throw damaged;
  final code = input.replaceAll(RegExp(r'\s'), '');
  const bodyAt = _prefix.length + 9; // 8 checksum digits and a dash
  if (!code.startsWith(_prefix) || code.length <= bodyAt) throw damaged;
  final body = code.substring(bodyAt);
  if (code.substring(_prefix.length, bodyAt) != '${_checksum(body)}-') {
    throw damaged;
  }
  final Object? data;
  try {
    data = jsonDecode(utf8.decode(gzip.decode(base64Url.decode(body))));
  } on Exception {
    throw damaged;
  }
  if (data is! Map || data['v'] is! int || data['letters'] is! Map) {
    throw damaged;
  }
  if ((data['v'] as int) > Progress.schemaVersion) {
    throw const BackupException(BackupProblem.newerApp);
  }
  return Progress.fromJson(Map<String, Object?>.from(data));
}
