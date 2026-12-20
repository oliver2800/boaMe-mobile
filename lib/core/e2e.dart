import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:pointycastle/export.dart' as pc;
import 'package:shared_preferences/shared_preferences.dart';

/// End-to-end encryption for incident content.
///
/// The citizen's description, location note, coordinates and accuracy are
/// sealed on the device with a random AES-256-GCM content key. That content
/// key is then wrapped for each response agency (P-256 ECDH + HKDF-SHA256) and
/// for this device, so the app can show its own history. The API only ever
/// receives ciphertext and public keys; the agency private keys live in the
/// responder browsers, never here.
class E2E {
  E2E._();

  static final E2E instance = E2E._();

  static const envelopeVersion = 1;
  static const _salt = 'boame-envelope';
  static const _deviceKeyPref = 'boame_e2e_device_key';

  final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  final _aes = AesGcm.with256bits();
  final _random = Random.secure();
  final pc.ECDomainParameters _domain = pc.ECCurve_secp256r1();

  pc.ECCurve get _curve => _domain.curve;

  DeviceKey? _deviceKey;

  /// A stable per-device keypair. Losing it (or moving to a new phone) means
  /// older incidents can no longer be opened on that device.
  Future<DeviceKey> deviceKey() async {
    final cached = _deviceKey;
    if (cached != null) return cached;
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_deviceKeyPref);
    if (stored != null) {
      try {
        final map = Map<String, dynamic>.from(jsonDecode(stored) as Map);
        final key = DeviceKey(
          _privateKey(_bigIntFromBytes(base64Decode(map['d'] as String))),
          _publicKey(base64Decode(map['point'] as String)),
        );
        _deviceKey = key;
        return key;
      } catch (_) {
        // Regenerate a broken or unreadable key.
      }
    }
    final generated = _generateKeyPair();
    _deviceKey = generated;
    await prefs.setString(
      _deviceKeyPref,
      jsonEncode({
        'd': base64Encode(_bigIntBytes(generated.privateKey.d!, 32)),
        'point': base64Encode(_point(generated.publicKey)),
      }),
    );
    return generated;
  }

  /// Seals incident content for the agencies that published a key, plus this
  /// device. Returns null when no agency key is available, which lets the app
  /// fall back to a server-side encrypted alert rather than blocking an SOS.
  Future<Map<String, dynamic>?> seal({
    required String description,
    required String locationNote,
    required double lat,
    required double lng,
    required double accuracy,
    required Map<String, String> agencyKeys,
  }) async {
    final recipients = <String, Uint8List>{};
    for (final entry in agencyKeys.entries) {
      final raw = _decode(entry.value);
      if (raw != null && raw.length == 65 && raw[0] == 0x04) {
        recipients[entry.key] = raw;
      }
    }
    if (recipients.isEmpty) return null;
    try {
      final device = await deviceKey();
      recipients['citizen'] = _point(device.publicKey);

      final contentKey = await _aes.newSecretKey();
      final contentKeyBytes = await contentKey.extractBytes();
      final iv = _randomBytes(12);
      final body = await _aes.encrypt(
        utf8.encode(
          jsonEncode({
            'description': description,
            'location_note': locationNote,
            'lat': lat,
            'lng': lng,
            'accuracy': accuracy,
          }),
        ),
        secretKey: contentKey,
        nonce: iv,
      );

      final wrapped = <String, dynamic>{};
      for (final recipient in recipients.entries) {
        wrapped[recipient.key] = await _wrap(
          recipient.key,
          recipient.value,
          contentKeyBytes,
        );
      }
      return {
        'v': envelopeVersion,
        'body': {
          'iv': base64Encode(iv),
          'ct': base64Encode(_boxBytes(body)),
        },
        'keys': wrapped,
      };
    } catch (_) {
      return null;
    }
  }

  /// Opens the device's own copy of a sealed incident. Responders use the same
  /// format, but with their agency's recipient entry and private key.
  Future<Map<String, dynamic>?> open(Map<String, dynamic>? envelope) async {
    if (envelope == null) return null;
    try {
      final keys = envelope['keys'];
      final body = envelope['body'];
      if (keys is! Map || body is! Map) return null;
      final wrapped = keys['citizen'];
      if (wrapped is! Map) return null;
      final device = await deviceKey();
      final contentKey = await _unwrap(
        'citizen',
        device.privateKey,
        Map<String, dynamic>.from(wrapped),
      );
      if (contentKey == null) return null;
      final plain = await _aes.decrypt(
        _secretBox(
          _decode(body['ct'] as String? ?? ''),
          _decode(body['iv'] as String? ?? ''),
        ),
        secretKey: SecretKey(contentKey),
      );
      return Map<String, dynamic>.from(jsonDecode(utf8.decode(plain)) as Map);
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _wrap(
    String recipient,
    Uint8List publicPoint,
    List<int> contentKey,
  ) async {
    final ephemeral = _generateKeyPair();
    final wrappingKey = await _wrapKey(_sharedSecret(ephemeral.privateKey, publicPoint), recipient);
    final iv = _randomBytes(12);
    final box = await _aes.encrypt(contentKey, secretKey: wrappingKey, nonce: iv);
    return {
      'epk': base64Encode(_point(ephemeral.publicKey)),
      'iv': base64Encode(iv),
      'ct': base64Encode(_boxBytes(box)),
    };
  }

  Future<List<int>?> _unwrap(
    String recipient,
    pc.ECPrivateKey privateKey,
    Map<String, dynamic> wrapped,
  ) async {
    final epk = _decode(wrapped['epk'] as String? ?? '');
    final iv = _decode(wrapped['iv'] as String? ?? '');
    final sealed = _decode(wrapped['ct'] as String? ?? '');
    if (epk == null || iv == null || sealed == null) return null;
    final wrappingKey = await _wrapKey(_sharedSecret(privateKey, epk), recipient);
    return _aes.decrypt(_secretBox(sealed, iv), secretKey: wrappingKey);
  }

  Future<SecretKey> _wrapKey(Uint8List shared, String recipient) => _hkdf.deriveKey(
    secretKey: SecretKey(shared),
    nonce: utf8.encode(_salt),
    info: utf8.encode('$_salt-v1:$recipient'),
  );

  // ------------------------------------------------------------ P-256 helpers

  DeviceKey _generateKeyPair() {
    final random = pc.FortunaRandom()
      ..seed(pc.KeyParameter(_randomBytes(32)));
    final generator = pc.ECKeyGenerator()
      ..init(pc.ParametersWithRandom(pc.ECKeyGeneratorParameters(_domain), random));
    final pair = generator.generateKeyPair();
    return DeviceKey(pair.privateKey, pair.publicKey);
  }

  Uint8List _sharedSecret(pc.ECPrivateKey privateKey, Uint8List peerPoint) {
    final agreement = pc.ECDHBasicAgreement()..init(privateKey);
    final shared = agreement.calculateAgreement(
      pc.ECPublicKey(_curve.decodePoint(peerPoint)!, _domain),
    );
    return _bigIntBytes(shared, 32);
  }

  pc.ECPrivateKey _privateKey(BigInt d) => pc.ECPrivateKey(d, _domain);

  pc.ECPublicKey _publicKey(Uint8List point) =>
      pc.ECPublicKey(_curve.decodePoint(point)!, _domain);

  Uint8List _point(pc.ECPublicKey key) =>
      Uint8List.fromList(key.Q!.getEncoded(false));

  Uint8List _bigIntBytes(BigInt value, int length) {
    final out = Uint8List(length);
    var remaining = value;
    for (var i = length - 1; i >= 0; i--) {
      out[i] = (remaining & BigInt.from(0xff)).toInt();
      remaining = remaining >> 8;
    }
    return out;
  }

  BigInt _bigIntFromBytes(List<int> bytes) {
    var value = BigInt.zero;
    for (final byte in bytes) {
      value = (value << 8) | BigInt.from(byte);
    }
    return value;
  }

  // ------------------------------------------------------------------ utility

  Uint8List _randomBytes(int length) =>
      Uint8List.fromList(List<int>.generate(length, (_) => _random.nextInt(256)));

  List<int> _boxBytes(SecretBox box) => [...box.cipherText, ...box.mac.bytes];

  SecretBox _secretBox(Uint8List? sealed, Uint8List? iv) {
    if (sealed == null || iv == null || sealed.length < 16) {
      throw const FormatException('Sealed data is incomplete.');
    }
    return SecretBox(
      sealed.sublist(0, sealed.length - 16),
      nonce: iv,
      mac: Mac(sealed.sublist(sealed.length - 16)),
    );
  }

  Uint8List? _decode(String value) {
    try {
      return base64Decode(value);
    } catch (_) {
      return null;
    }
  }
}

class DeviceKey {
  const DeviceKey(this.privateKey, this.publicKey);
  final pc.ECPrivateKey privateKey;
  final pc.ECPublicKey publicKey;
}
