import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cryptography/cryptography.dart';

import '../core/compute_runner.dart';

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
  const BackupCryptoService({
    this.maxCompressedBytes = maxCompressedZipBytes,
    this.maxOuterEntries = _maxOuterEntries,
    this.maxManifestBytes = _maxManifestBytes,
    this.maxPayloadBytes = _maxPayloadBytes,
  });

  final int maxCompressedBytes;
  final int maxOuterEntries;
  final int maxManifestBytes;
  final int maxPayloadBytes;

  static const int encryptionVersion = 1;
  static const int defaultIterations = 210000;
  static const int maxCompressedZipBytes = 100 * 1024 * 1024;
  static const int _maxOuterEntries = 10;
  static const int _maxManifestBytes = 64 * 1024;
  static const int _maxPayloadBytes = 120 * 1024 * 1024;
  static const int _saltLengthBytes = 16;
  static const int _nonceLengthBytes = 12;
  static const int _macLengthBytes = 16;
  static const int _minAllowedIterations = 10000;
  static const String _appId = 'flinkrechnung';
  static const Set<String> _acceptedAppIds = {'flinkrechnung', 'rechnung_leicht'};
  static const String _manifestEntryName = 'manifest.json';
  static const String _payloadEntryName = 'payload.enc';

  static final AesGcm _aesGcm = AesGcm.with256bits();

  /// Detects via the outer ZIP manifest whether a backup is encrypted.
  bool isEncryptedArchive(Uint8List zipBytes) {
    if (zipBytes.length > maxCompressedBytes) return false;
    try {
      final archive = ZipDecoder().decodeBytes(zipBytes);
      if (archive.length > maxOuterEntries) return false;
      final manifestFile = archive.findFile(_manifestEntryName);
      if (manifestFile == null || manifestFile.size > maxManifestBytes) {
        return false;
      }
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

    final secretKey = await _deriveKeyInIsolate(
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
    if (encryptedZipBytes.length > maxCompressedBytes) {
      throw BackupWrongPasswordException(
        'Das verschlüsselte Backup überschreitet das zulässige Größenlimit.',
      );
    }

    late final Archive outer;
    try {
      outer = ZipDecoder().decodeBytes(encryptedZipBytes);
    } catch (_) {
      throw BackupWrongPasswordException(
        'Die ausgewählte Datei ist kein gültiges ZIP-Archiv.',
      );
    }

    if (outer.length > maxOuterEntries) {
      throw BackupWrongPasswordException(
        'Das verschlüsselte Backup enthält unerwartet viele Dateien.',
      );
    }

    final manifestFile = outer.findFile(_manifestEntryName);
    final payloadFile = outer.findFile(_payloadEntryName);
    if (manifestFile == null || payloadFile == null) {
      throw BackupWrongPasswordException(
        'Verschlüsseltes Backup ist unvollständig oder beschädigt.',
      );
    }

    if (manifestFile.size > maxManifestBytes ||
        payloadFile.size > maxPayloadBytes) {
      throw BackupWrongPasswordException(
        'Das verschlüsselte Backup überschreitet das zulässige Größenlimit.',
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

    if (salt.length != _saltLengthBytes ||
        nonce.length != _nonceLengthBytes ||
        macBytes.length != _macLengthBytes) {
      throw BackupWrongPasswordException(
        'Ungültige Verschlüsselungs-Metadaten im Backup.',
      );
    }

    final secretKey = await _deriveKeyInIsolate(
      password: password,
      salt: Uint8List.fromList(salt),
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

  static Future<SecretKey> _deriveKeyInIsolate({
    required String password,
    required Uint8List salt,
    required int iterations,
  }) async {
    final keyBytes = await runCompute(
      () => _deriveKeyBytes(password, salt, iterations),
    );
    return SecretKey(keyBytes);
  }

  static Future<Uint8List> _deriveKeyBytes(
    String password,
    Uint8List salt,
    int iterations,
  ) async {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    final secretKey = await pbkdf2.deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );
    final bytes = await secretKey.extractBytes();
    return Uint8List.fromList(bytes);
  }
}
