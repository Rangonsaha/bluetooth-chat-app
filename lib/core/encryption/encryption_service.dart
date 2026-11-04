import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

class EncryptionService {
  static const String _prefix = 'E2EE:';

  /// Generates a 256-bit AES key from optional custom passphrase or shared salt
  static List<int> deriveKey([String customPassphrase = '']) {
    final combined = 'SALT_BLUETOOTH_CHAT_E2EE_SECURE_KEY_$customPassphrase';
    return sha256.convert(utf8.encode(combined)).bytes;
  }

  /// Encrypts plaintext using AES-256-CBC + HMAC-SHA256
  static String encrypt(String plainText, List<int> keyBytes) {
    if (plainText.isEmpty) return plainText;

    final random = Random.secure();
    final ivBytes = Uint8List.fromList(List<int>.generate(16, (_) => random.nextInt(256)));
    final inputBytes = utf8.encode(plainText);

    final cipherText = _aesCbcEncrypt(Uint8List.fromList(inputBytes), Uint8List.fromList(keyBytes), ivBytes);

    final hmac = Hmac(sha256, keyBytes);
    final macBytes = hmac.convert([...ivBytes, ...cipherText]).bytes;

    final payload = {
      'iv': base64.encode(ivBytes),
      'ct': base64.encode(cipherText),
      'mac': base64.encode(macBytes),
    };

    final jsonStr = jsonEncode(payload);
    return '$_prefix${base64.encode(utf8.encode(jsonStr))}';
  }

  /// Decrypts encrypted string payload. Returns plain text or fallback string if not encrypted/invalid.
  static String decrypt(String rawMessage, List<int> keyBytes) {
    if (!rawMessage.startsWith(_prefix)) {
      return rawMessage; // Legacy / unencrypted fallback
    }

    try {
      final base64Payload = rawMessage.substring(_prefix.length);
      final jsonStr = utf8.decode(base64.decode(base64Payload));
      final Map<String, dynamic> map = jsonDecode(jsonStr);

      final ivBytes = Uint8List.fromList(base64.decode(map['iv'] as String));
      final cipherText = Uint8List.fromList(base64.decode(map['ct'] as String));
      final macBytes = base64.decode(map['mac'] as String);

      // Verify HMAC
      final hmac = Hmac(sha256, keyBytes);
      final expectedMac = hmac.convert([...ivBytes, ...cipherText]).bytes;
      if (!_constantTimeEquals(macBytes, expectedMac)) {
        return '⚠️ [Decryption Failed: Invalid Passphrase or Key]';
      }

      final plainBytes = _aesCbcDecrypt(cipherText, Uint8List.fromList(keyBytes), ivBytes);
      return utf8.decode(plainBytes);
    } catch (_) {
      return '⚠️ [Encrypted Message - Unable to Decrypt]';
    }
  }

  /// Encrypts raw bytes. Output layout: iv(16) | hmac(32) | ciphertext.
  /// Used for file chunks, where the text format's JSON + double base64 would
  /// more than double the bytes sent over Bluetooth.
  static Uint8List encryptBytes(Uint8List data, List<int> keyBytes) {
    final random = Random.secure();
    final ivBytes = Uint8List.fromList(List<int>.generate(16, (_) => random.nextInt(256)));
    final cipherText = _aesCbcEncrypt(data, Uint8List.fromList(keyBytes), ivBytes);
    final macBytes = Hmac(sha256, keyBytes).convert([...ivBytes, ...cipherText]).bytes;

    final out = Uint8List(16 + 32 + cipherText.length);
    out.setRange(0, 16, ivBytes);
    out.setRange(16, 48, macBytes);
    out.setRange(48, out.length, cipherText);
    return out;
  }

  /// Reverses [encryptBytes]. Returns null if the data was tampered with or
  /// the passphrase differs.
  static Uint8List? decryptBytes(Uint8List data, List<int> keyBytes) {
    if (data.length < 48 + 16 || (data.length - 48) % 16 != 0) return null;
    final ivBytes = Uint8List.sublistView(data, 0, 16);
    final macBytes = Uint8List.sublistView(data, 16, 48);
    final cipherText = Uint8List.sublistView(data, 48);

    final expectedMac = Hmac(sha256, keyBytes).convert([...ivBytes, ...cipherText]).bytes;
    if (!_constantTimeEquals(macBytes, expectedMac)) return null;

    return _aesCbcDecrypt(cipherText, Uint8List.fromList(keyBytes), ivBytes);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var result = 0;
    for (var i = 0; i < a.length; i++) {
      result |= a[i] ^ b[i];
    }
    return result == 0;
  }

  // --- Pure Dart AES-256 CBC Implementation ---

  static Uint8List _aesCbcEncrypt(Uint8List data, Uint8List key, Uint8List iv) {
    final padded = _pkcs7Pad(data, 16);
    final aes = _Aes(key);
    final result = Uint8List(padded.length);
    var previousBlock = Uint8List.fromList(iv);

    for (var i = 0; i < padded.length; i += 16) {
      final block = Uint8List(16);
      for (var j = 0; j < 16; j++) {
        block[j] = padded[i + j] ^ previousBlock[j];
      }
      final encryptedBlock = aes.encryptBlock(block);
      result.setRange(i, i + 16, encryptedBlock);
      previousBlock = encryptedBlock;
    }
    return result;
  }

  static Uint8List _aesCbcDecrypt(Uint8List data, Uint8List key, Uint8List iv) {
    final aes = _Aes(key);
    final result = Uint8List(data.length);
    var previousBlock = Uint8List.fromList(iv);

    for (var i = 0; i < data.length; i += 16) {
      final block = Uint8List.sublistView(data, i, i + 16);
      final decryptedBlock = aes.decryptBlock(block);
      for (var j = 0; j < 16; j++) {
        result[i + j] = decryptedBlock[j] ^ previousBlock[j];
      }
      previousBlock = block;
    }
    return _pkcs7Unpad(result, 16);
  }

  static Uint8List _pkcs7Pad(Uint8List src, int blockSize) {
    final padLen = blockSize - (src.length % blockSize);
    final padded = Uint8List(src.length + padLen);
    padded.setRange(0, src.length, src);
    for (var i = src.length; i < padded.length; i++) {
      padded[i] = padLen;
    }
    return padded;
  }

  static Uint8List _pkcs7Unpad(Uint8List src, int blockSize) {
    if (src.isEmpty) return src;
    final padLen = src.last;
    if (padLen <= 0 || padLen > blockSize || padLen > src.length) return src;
    for (var i = src.length - padLen; i < src.length; i++) {
      if (src[i] != padLen) return src;
    }
    return Uint8List.sublistView(src, 0, src.length - padLen);
  }
}

// Compact AES-256 Block Cipher Implementation
class _Aes {
  late final List<Uint32List> _w;
  late final List<Uint32List> _decW;

  static const List<int> _sBox = [
    0x63, 0x7c, 0x77, 0x7b, 0xf2, 0x6b, 0x6f, 0xc5, 0x30, 0x01, 0x67, 0x2b, 0xfe, 0xd7, 0xab, 0x76,
    0xca, 0x82, 0xc9, 0x7d, 0xfa, 0x59, 0x47, 0xf0, 0xad, 0xd4, 0xa2, 0xaf, 0x9c, 0xa4, 0x72, 0xc0,
    0xb7, 0xfd, 0x93, 0x26, 0x36, 0x3f, 0xf7, 0xcc, 0x34, 0xa5, 0xe5, 0xf1, 0x71, 0xd8, 0x31, 0x15,
    0x04, 0xc7, 0x23, 0xc3, 0x18, 0x96, 0x05, 0x9a, 0x07, 0x12, 0x80, 0xe2, 0xeb, 0x27, 0xb2, 0x75,
    0x09, 0x83, 0x2c, 0x1a, 0x1b, 0x6e, 0x5a, 0xa0, 0x52, 0x3b, 0xd6, 0xb3, 0x29, 0xe3, 0x2f, 0x84,
    0x53, 0xd1, 0x00, 0xed, 0x20, 0xfc, 0xb1, 0x5b, 0x6a, 0xcb, 0xbe, 0x39, 0x4a, 0x4c, 0x58, 0xcf,
    0xd0, 0xef, 0xaa, 0xfb, 0x43, 0x4d, 0x33, 0x85, 0x45, 0xf9, 0x02, 0x7f, 0x50, 0x3c, 0x9f, 0xa8,
    0x51, 0xa3, 0x40, 0x8f, 0x92, 0x9d, 0x38, 0xf5, 0xbc, 0xb6, 0xda, 0x21, 0x10, 0xff, 0xf3, 0xd2,
    0xcd, 0x0c, 0x13, 0xec, 0x5f, 0x97, 0x44, 0x17, 0xc4, 0xa7, 0x7e, 0x3d, 0x64, 0x5d, 0x19, 0x73,
    0x60, 0x81, 0x4f, 0xdc, 0x22, 0x2a, 0x90, 0x88, 0x46, 0xee, 0xb8, 0x14, 0xde, 0x5e, 0x0b, 0xdb,
    0xe0, 0x32, 0x3a, 0x0a, 0x49, 0x06, 0x24, 0x5c, 0xc2, 0xd3, 0xac, 0x62, 0x91, 0x95, 0xe4, 0x79,
    0xe7, 0xc8, 0x37, 0x6d, 0x8d, 0xd5, 0x4e, 0xa9, 0x6c, 0x56, 0xf4, 0xea, 0x65, 0x7a, 0xae, 0x08,
    0xba, 0x78, 0x25, 0x2e, 0x1c, 0xa6, 0xb4, 0xc6, 0xe8, 0xdd, 0x74, 0x1f, 0x4b, 0xbd, 0x8b, 0x8a,
    0x70, 0x3e, 0xb5, 0x66, 0x48, 0x03, 0xf6, 0x0e, 0x61, 0x35, 0x57, 0xb9, 0x86, 0xc1, 0x1d, 0x9e,
    0xe1, 0xf8, 0x98, 0x11, 0x69, 0xd9, 0x8e, 0x94, 0x9b, 0x1e, 0x87, 0xe9, 0xce, 0x55, 0x28, 0xdf,
    0x8c, 0xa1, 0x89, 0x0d, 0xbf, 0xe6, 0x42, 0x68, 0x41, 0x99, 0x2d, 0x0f, 0xb0, 0x54, 0xbb, 0x16
  ];

  static const List<int> _rsBox = [
    0x52, 0x09, 0x6a, 0xd5, 0x30, 0x36, 0xa5, 0x38, 0xbf, 0x40, 0xa3, 0x9e, 0x81, 0xf3, 0xd7, 0xfb,
    0x7c, 0xe3, 0x39, 0x82, 0x9b, 0x2f, 0xff, 0x87, 0x34, 0x8e, 0x43, 0x44, 0xc4, 0xde, 0xe9, 0xcb,
    0x54, 0x7b, 0x94, 0x32, 0xa6, 0xc2, 0x23, 0x3d, 0xee, 0x4c, 0x95, 0x0b, 0x42, 0xfa, 0xc3, 0x4e,
    0x08, 0x2e, 0xa1, 0x66, 0x28, 0xd9, 0x24, 0xb2, 0x76, 0x5b, 0xa2, 0x49, 0x6d, 0x8b, 0xd1, 0x25,
    0x72, 0xf8, 0xf6, 0x64, 0x86, 0x68, 0x98, 0x16, 0xd4, 0xa4, 0x5c, 0xcc, 0x5d, 0x65, 0xb6, 0x92,
    0x6c, 0x70, 0x48, 0x50, 0xfd, 0xed, 0xb9, 0xda, 0x5e, 0x15, 0x46, 0x57, 0xa7, 0x8d, 0x9d, 0x84,
    0x90, 0xd8, 0xab, 0x00, 0x8c, 0xbc, 0xd3, 0x0a, 0xf7, 0xe4, 0x58, 0x05, 0xb8, 0xb3, 0x45, 0x06,
    0xd0, 0x2c, 0x1e, 0x8f, 0xca, 0x3f, 0x0f, 0x02, 0xc1, 0xaf, 0xbd, 0x03, 0x01, 0x13, 0x8a, 0x6b,
    0x3a, 0x91, 0x11, 0x41, 0x4f, 0x67, 0xdc, 0xea, 0x97, 0xf2, 0xcf, 0xce, 0xf0, 0xb4, 0xe6, 0x73,
    0x96, 0xac, 0x74, 0x22, 0xe7, 0xad, 0x35, 0x85, 0xe2, 0xf9, 0x37, 0xe8, 0x1c, 0x75, 0xdf, 0x6e,
    0x47, 0xf1, 0x1a, 0x71, 0x1d, 0x29, 0xc5, 0x89, 0x6f, 0xb7, 0x62, 0x0e, 0xaa, 0x18, 0xbe, 0x1b,
    0xfc, 0x56, 0x3e, 0x4b, 0xc6, 0xd2, 0x79, 0x20, 0x9a, 0xdb, 0xc0, 0xfe, 0x78, 0xcd, 0x5a, 0xf4,
    0x1f, 0xdd, 0xa8, 0x33, 0x88, 0x07, 0xc7, 0x31, 0xb1, 0x12, 0x10, 0x59, 0x27, 0x80, 0xec, 0x5f,
    0x60, 0x51, 0x7f, 0xa9, 0x19, 0xb5, 0x4a, 0x0d, 0x2d, 0xe5, 0x7a, 0x9f, 0x93, 0xc9, 0x9c, 0xef,
    0xa0, 0xe0, 0x3b, 0x4d, 0xae, 0x2a, 0xf5, 0xb0, 0xc8, 0xeb, 0xbb, 0x3c, 0x83, 0x53, 0x99, 0x61,
    0x17, 0x2b, 0x04, 0x7e, 0xba, 0x77, 0xd6, 0x26, 0xe1, 0x69, 0x14, 0x63, 0x55, 0x21, 0x0c, 0x7d
  ];

  static const List<int> _rCon = [
    0x00, 0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80, 0x1b, 0x36
  ];

  _Aes(Uint8List key) {
    _expandKey(key);
  }

  void _expandKey(Uint8List key) {
    const nk = 8;
    const nr = 14;
    _w = List.generate(nr + 1, (_) => Uint32List(4));

    final tempW = Uint32List(4 * (nr + 1));
    for (var i = 0; i < nk; i++) {
      tempW[i] = (key[4 * i] << 24) | (key[4 * i + 1] << 16) | (key[4 * i + 2] << 8) | key[4 * i + 3];
    }

    for (var i = nk; i < 4 * (nr + 1); i++) {
      var temp = tempW[i - 1];
      if (i % nk == 0) {
        temp = _subWord(_rotWord(temp)) ^ (_rCon[i ~/ nk] << 24);
      } else if (i % nk == 4) {
        temp = _subWord(temp);
      }
      tempW[i] = tempW[i - nk] ^ temp;
    }

    for (var r = 0; r <= nr; r++) {
      for (var c = 0; c < 4; c++) {
        _w[r][c] = tempW[r * 4 + c];
      }
    }

    _decW = List.generate(nr + 1, (_) => Uint32List(4));
    _decW[0] = _w[nr];
    _decW[nr] = _w[0];
    for (var r = 1; r < nr; r++) {
      for (var c = 0; c < 4; c++) {
        _decW[r][c] = _invMixColumn(_w[nr - r][c]);
      }
    }
  }

  static int _rotWord(int w) => ((w << 8) & 0xFFFFFFFF) | ((w >> 24) & 0xFF);

  static int _subWord(int w) =>
      (_sBox[(w >> 24) & 0xFF] << 24) |
      (_sBox[(w >> 16) & 0xFF] << 16) |
      (_sBox[(w >> 8) & 0xFF] << 8) |
      _sBox[w & 0xFF];

  Uint8List encryptBlock(Uint8List src) {
    var state = Uint32List(4);
    for (var i = 0; i < 4; i++) {
      state[i] = (src[4 * i] << 24) | (src[4 * i + 1] << 16) | (src[4 * i + 2] << 8) | src[4 * i + 3];
    }

    state = _addRoundKey(state, _w[0]);

    for (var round = 1; round < 14; round++) {
      state = _subBytes(state);
      state = _shiftRows(state);
      state = _mixColumns(state);
      state = _addRoundKey(state, _w[round]);
    }

    state = _subBytes(state);
    state = _shiftRows(state);
    state = _addRoundKey(state, _w[14]);

    final out = Uint8List(16);
    for (var i = 0; i < 4; i++) {
      out[4 * i] = (state[i] >> 24) & 0xFF;
      out[4 * i + 1] = (state[i] >> 16) & 0xFF;
      out[4 * i + 2] = (state[i] >> 8) & 0xFF;
      out[4 * i + 3] = state[i] & 0xFF;
    }
    return out;
  }

  Uint8List decryptBlock(Uint8List src) {
    var state = Uint32List(4);
    for (var i = 0; i < 4; i++) {
      state[i] = (src[4 * i] << 24) | (src[4 * i + 1] << 16) | (src[4 * i + 2] << 8) | src[4 * i + 3];
    }

    state = _addRoundKey(state, _decW[0]);

    for (var round = 1; round < 14; round++) {
      state = _invSubBytes(state);
      state = _invShiftRows(state);
      state = _invMixColumns(state);
      state = _addRoundKey(state, _decW[round]);
    }

    state = _invSubBytes(state);
    state = _invShiftRows(state);
    state = _addRoundKey(state, _decW[14]);

    final out = Uint8List(16);
    for (var i = 0; i < 4; i++) {
      out[4 * i] = (state[i] >> 24) & 0xFF;
      out[4 * i + 1] = (state[i] >> 16) & 0xFF;
      out[4 * i + 2] = (state[i] >> 8) & 0xFF;
      out[4 * i + 3] = state[i] & 0xFF;
    }
    return out;
  }

  Uint32List _addRoundKey(Uint32List state, Uint32List key) {
    final res = Uint32List(4);
    for (var i = 0; i < 4; i++) {
      res[i] = state[i] ^ key[i];
    }
    return res;
  }

  Uint32List _subBytes(Uint32List state) {
    final res = Uint32List(4);
    for (var i = 0; i < 4; i++) {
      res[i] = (_sBox[(state[i] >> 24) & 0xFF] << 24) |
          (_sBox[(state[i] >> 16) & 0xFF] << 16) |
          (_sBox[(state[i] >> 8) & 0xFF] << 8) |
          _sBox[state[i] & 0xFF];
    }
    return res;
  }

  Uint32List _invSubBytes(Uint32List state) {
    final res = Uint32List(4);
    for (var i = 0; i < 4; i++) {
      res[i] = (_rsBox[(state[i] >> 24) & 0xFF] << 24) |
          (_rsBox[(state[i] >> 16) & 0xFF] << 16) |
          (_rsBox[(state[i] >> 8) & 0xFF] << 8) |
          _rsBox[state[i] & 0xFF];
    }
    return res;
  }

  Uint32List _shiftRows(Uint32List state) {
    final res = Uint32List(4);
    final b = Uint8List(16);
    for (var i = 0; i < 4; i++) {
      b[4 * i] = (state[i] >> 24) & 0xFF;
      b[4 * i + 1] = (state[i] >> 16) & 0xFF;
      b[4 * i + 2] = (state[i] >> 8) & 0xFF;
      b[4 * i + 3] = state[i] & 0xFF;
    }

    final s = Uint8List(16);
    s[0] = b[0]; s[4] = b[4]; s[8] = b[8]; s[12] = b[12];
    s[1] = b[5]; s[5] = b[9]; s[9] = b[13]; s[13] = b[1];
    s[2] = b[10]; s[6] = b[14]; s[10] = b[2]; s[14] = b[6];
    s[3] = b[15]; s[7] = b[3]; s[11] = b[7]; s[15] = b[11];

    for (var i = 0; i < 4; i++) {
      res[i] = (s[4 * i] << 24) | (s[4 * i + 1] << 16) | (s[4 * i + 2] << 8) | s[4 * i + 3];
    }
    return res;
  }

  Uint32List _invShiftRows(Uint32List state) {
    final res = Uint32List(4);
    final b = Uint8List(16);
    for (var i = 0; i < 4; i++) {
      b[4 * i] = (state[i] >> 24) & 0xFF;
      b[4 * i + 1] = (state[i] >> 16) & 0xFF;
      b[4 * i + 2] = (state[i] >> 8) & 0xFF;
      b[4 * i + 3] = state[i] & 0xFF;
    }

    final s = Uint8List(16);
    s[0] = b[0]; s[4] = b[4]; s[8] = b[8]; s[12] = b[12];
    s[1] = b[13]; s[5] = b[1]; s[9] = b[5]; s[13] = b[9];
    s[2] = b[10]; s[6] = b[14]; s[10] = b[2]; s[14] = b[6];
    s[3] = b[7]; s[7] = b[11]; s[11] = b[15]; s[15] = b[3];

    for (var i = 0; i < 4; i++) {
      res[i] = (s[4 * i] << 24) | (s[4 * i + 1] << 16) | (s[4 * i + 2] << 8) | s[4 * i + 3];
    }
    return res;
  }

  Uint32List _mixColumns(Uint32List state) {
    final res = Uint32List(4);
    for (var i = 0; i < 4; i++) {
      final a0 = (state[i] >> 24) & 0xFF;
      final a1 = (state[i] >> 16) & 0xFF;
      final a2 = (state[i] >> 8) & 0xFF;
      final a3 = state[i] & 0xFF;

      final r0 = _gMul(a0, 2) ^ _gMul(a1, 3) ^ a2 ^ a3;
      final r1 = a0 ^ _gMul(a1, 2) ^ _gMul(a2, 3) ^ a3;
      final r2 = a0 ^ a1 ^ _gMul(a2, 2) ^ _gMul(a3, 3);
      final r3 = _gMul(a0, 3) ^ a1 ^ a2 ^ _gMul(a3, 2);

      res[i] = (r0 << 24) | (r1 << 16) | (r2 << 8) | r3;
    }
    return res;
  }

  Uint32List _invMixColumns(Uint32List state) {
    final res = Uint32List(4);
    for (var i = 0; i < 4; i++) {
      final a0 = (state[i] >> 24) & 0xFF;
      final a1 = (state[i] >> 16) & 0xFF;
      final a2 = (state[i] >> 8) & 0xFF;
      final a3 = state[i] & 0xFF;

      final r0 = _gMul(a0, 0x0e) ^ _gMul(a1, 0x0b) ^ _gMul(a2, 0x0d) ^ _gMul(a3, 0x09);
      final r1 = _gMul(a0, 0x09) ^ _gMul(a1, 0x0e) ^ _gMul(a2, 0x0b) ^ _gMul(a3, 0x0d);
      final r2 = _gMul(a0, 0x0d) ^ _gMul(a1, 0x09) ^ _gMul(a2, 0x0e) ^ _gMul(a3, 0x0b);
      final r3 = _gMul(a0, 0x0b) ^ _gMul(a1, 0x0d) ^ _gMul(a2, 0x09) ^ _gMul(a3, 0x0e);

      res[i] = (r0 << 24) | (r1 << 16) | (r2 << 8) | r3;
    }
    return res;
  }

  int _invMixColumn(int col) {
    final a0 = (col >> 24) & 0xFF;
    final a1 = (col >> 16) & 0xFF;
    final a2 = (col >> 8) & 0xFF;
    final a3 = col & 0xFF;

    final r0 = _gMul(a0, 0x0e) ^ _gMul(a1, 0x0b) ^ _gMul(a2, 0x0d) ^ _gMul(a3, 0x09);
    final r1 = _gMul(a0, 0x09) ^ _gMul(a1, 0x0e) ^ _gMul(a2, 0x0b) ^ _gMul(a3, 0x0d);
    final r2 = _gMul(a0, 0x0d) ^ _gMul(a1, 0x09) ^ _gMul(a2, 0x0e) ^ _gMul(a3, 0x0b);
    final r3 = _gMul(a0, 0x0b) ^ _gMul(a1, 0x0d) ^ _gMul(a2, 0x09) ^ _gMul(a3, 0x0e);

    return (r0 << 24) | (r1 << 16) | (r2 << 8) | r3;
  }

  static int _gMul(int a, int b) {
    var p = 0;
    for (var counter = 0; counter < 8; counter++) {
      if ((b & 1) != 0) {
        p ^= a;
      }
      final hiBitSet = (a & 0x80) != 0;
      a = (a << 1) & 0xFF;
      if (hiBitSet) {
        a ^= 0x1b;
      }
      b >>= 1;
    }
    return p;
  }
}