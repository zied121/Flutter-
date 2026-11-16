import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Local password hash. The password itself is never stored.
class PasswordHasher {
  static const iterations = 10000;
  static const keyLength = 32;

  static List<int> newSalt() {
    final random = Random.secure();
    return List<int>.generate(16, (_) => random.nextInt(256));
  }

  static String hash(
    String password,
    List<int> salt, {
    int rounds = iterations,
  }) {
    return base64Encode(
      _pbkdf2(utf8.encode(password), salt, rounds, keyLength),
    );
  }

  static bool verify({
    required String password,
    required String saltBase64,
    required String hashBase64,
    required int rounds,
  }) {
    final actual = _pbkdf2(
      utf8.encode(password),
      base64Decode(saltBase64),
      rounds,
      keyLength,
    );
    final expected = base64Decode(hashBase64);
    if (actual.length != expected.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual[i] ^ expected[i];
    }
    return diff == 0;
  }

  static Uint8List _pbkdf2(
    List<int> password,
    List<int> salt,
    int rounds,
    int length,
  ) {
    final hmac = Hmac(sha256, password);
    const digestLength = 32;
    final blockCount = (length / digestLength).ceil();
    final out = BytesBuilder(copy: false);
    for (var block = 1; block <= blockCount; block++) {
      var u = hmac.convert([...salt, ..._int32be(block)]).bytes;
      final mixed = List<int>.from(u);
      for (var i = 1; i < rounds; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < mixed.length; j++) {
          mixed[j] ^= u[j];
        }
      }
      out.add(mixed);
    }
    return Uint8List.fromList(out.takeBytes().sublist(0, length));
  }

  static List<int> _int32be(int value) => [
    (value >> 24) & 0xff,
    (value >> 16) & 0xff,
    (value >> 8) & 0xff,
    value & 0xff,
  ];
}
