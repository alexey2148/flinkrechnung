import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cryptography/cryptography.dart';

/// Thrown when an encrypted backup cannot be opened due to a wrong password
/// or tampered content.
class BackupWrongPasswordException implements Exception {
  BackupWrongPasswordException(this.message);

  final String message;

  @override
  String toString() => 'BackupWrongPasswordException: $message';
}

/// Encrypts and decrypts complete ZIP backups cross-platform
/// (Android ↔ iOS) using AES-256-GCM and PBKDF2-HMAC-SHA256.
class BackupCryptoService {
  const BackupCryptoService();

  static const int encryptionVersion = 1;
  static const int defaultIterations = 100000;
  static const int _saltLengthBytes = 16;
  static const int _nonceLengthBytes = 12;
  static const int _minAllowedIterations = 1000;
  static const String _appId = 'flinkrechnung';
  static const Set<String> _acceptedAppIds = {'flinkrechnung', 'rechnung_leicht'};
  static const String _manifestEntryName = 'manifest.json';
  static const String _payloadEntryName = 'payload.enc';

  static final AesGcm _aesGcm = AesGcm.with256bits();

  /// Detects via the outer ZIP manifest whether a backup is encrypted.
  bool isEncryptedArchive(Uint8List zipBytes) {
    try {
      final archive = ZipDecoder().decodeBytes(zipBytes);
      final manifestFile = archive.findFile(_manifestEntryName);
      if (manifestFile == null) return false;
      final manifest = jsonDecode(
        utf8.decode(manifestFile.content as List<int>),
      );
      return manifest is Map &&
          _acceptedAppIds.contains(manifest['app']) &&
          manifest['encrypted'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Wraps a complete inner backup ZIP inside an AES-256-GCM encrypted outer ZIP.
  /// The outer archive contains no plaintext client data or PDFs.
  Future<Uint8List> encryptZip({
    required Uint8List plainZipBytes,
    required String password,
    DateTime? createdAt,
    int iterations = defaultIterations,
  }) async {
    if (password.isEmpty) {
      throw ArgumentError.value(password, 'password', 'Passwort darf nicht leer sein.');
    }

    final random = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(_saltLengthBytes, (_) => random.nextInt(256)),
    );
    final nonce = Uint8List.fromList(
      List<int>.generate(_nonceLengthBytes, (_) => random.nextInt(256)),
    );

    final secretKey = await _deriveKey(
      password: password,
      salt: salt,
      iterations: iterations,
    );
    final secretBox = await _aesGcm.encrypt(
      plainZipBytes,
      secretKey: secretKey,
      nonce: nonce,
    );

    final manifest = <String, Object?>{
      'app': _appId,
      'encrypted': true,
      'encryption_version': encryptionVersion,
      'algorithm': 'AES-256-GCM',
      'kdf': 'PBKDF2-HMAC-SHA256',
      'iterations': iterations,
      'salt_b64': base64Encode(salt),
      'nonce_b64': base64Encode(nonce),
      'mac_b64': base64Encode(secretBox.mac.bytes),
      'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
    };
    final manifestBytes = utf8.encode(
      const JsonEncoder.withIndent('  ').convert(manifest),
    );

    final outer = Archive();
    outer.addFile(
      ArchiveFile(_manifestEntryName, manifestBytes.length, manifestBytes),
    );
    outer.addFile(
      ArchiveFile(
        _payloadEntryName,
        secretBox.cipherText.length,
        secretBox.cipherText,
      ),
    );

    return Uint8List.fromList(ZipEncoder().encode(outer));
  }

  /// Decrypts an AES-256-GCM encrypted backup ZIP and returns the inner ZIP bytes.
  Future<Uint8List> decryptZip({
    required Uint8List encryptedZipBytes,
    required String password,
  }) async {
    late final Archive outer;
    try {
      outer = ZipDecoder().decodeBytes(encryptedZipBytes);
    } catch (_) {
      throw BackupWrongPasswordException(
        'Die ausgewählte Datei ist kein gültiges ZIP-Archiv.',
      );
    }

    final manifestFile = outer.findFile(_manifestEntryName);
    final payloadFile = outer.findFile(_payloadEntryName);
    if (manifestFile == null || payloadFile == null) {
      throw BackupWrongPasswordException(
        'Verschlüsseltes Backup ist unvollständig oder beschädigt.',
      );
    }

    late final Map<String, Object?> manifest;
    try {
      manifest = Map<String, Object?>.from(
        jsonDecode(utf8.decode(manifestFile.content as List<int>)) as Map,
      );
    } catch (_) {
      throw BackupWrongPasswordException(
        'Verschlüsselungs-Header konnte nicht gelesen werden.',
      );
    }

    if (!_acceptedAppIds.contains(manifest['app']) ||
        manifest['encrypted'] != true) {
      throw BackupWrongPasswordException(
        'Dieses Archiv ist kein verschlüsseltes FlinkRechnung-Backup.',
      );
    }

    final version = (manifest['encryption_version'] as int?) ?? 0;
    if (version != encryptionVersion) {
      throw BackupWrongPasswordException(
        'Nicht unterstützte Verschlüsselungsversion ($version).',
      );
    }

    final iterations = (manifest['iterations'] as int?) ?? 0;
    if (iterations < _minAllowedIterations || iterations > 2000000) {
      throw BackupWrongPasswordException(
        'Ungültige Schlüsselableitungs-Parameter im Backup.',
      );
    }

    late final List<int> salt;
    late final List<int> nonce;
    late final List<int> macBytes;
    try {
      salt = base64Decode(manifest['salt_b64']! as String);
      nonce = base64Decode(manifest['nonce_b64']! as String);
      macBytes = base64Decode(manifest['mac_b64']! as String);
    } catch (_) {
      throw BackupWrongPasswordException(
        'Beschädigte Verschlüsselungs-Metadaten im Backup.',
      );
    }

    final secretKey = await _deriveKey(
      password: password,
      salt: salt,
      iterations: iterations,
    );
    final secretBox = SecretBox(
      payloadFile.content as List<int>,
      nonce: nonce,
      mac: Mac(macBytes),
    );

    try {
      final plainBytes = await _aesGcm.decrypt(
        secretBox,
        secretKey: secretKey,
      );
      return Uint8List.fromList(plainBytes);
    } on SecretBoxAuthenticationError {
      throw BackupWrongPasswordException(
        'Falsches Passwort oder beschädigtes Backup.',
      );
    } catch (_) {
      throw BackupWrongPasswordException(
        'Entschlüsselung fehlgeschlagen. Bitte Passwort prüfen.',
      );
    }
  }

  Future<SecretKey> _deriveKey({
    required String password,
    required List<int> salt,
    required int iterations,
  }) {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    return pbkdf2.deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );
  }
}
