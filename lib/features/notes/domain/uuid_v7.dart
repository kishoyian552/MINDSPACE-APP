import 'dart:math';

/// Mints the device-generated UUIDv7 primary keys the notes epic uses
/// (AD-11).
///
/// A UUIDv7 is time-ordered: the first 48 bits are the Unix timestamp in
/// milliseconds, so ids minted later sort later. The remaining 74 bits are
/// random. The id is minted on the device and never reassigned — the cloud
/// stores it verbatim.
///
/// The generator is seeded from the system entropy source, so two ids minted
/// in the same millisecond differ in their random part.
abstract final class UuidV7 {
  static final Random _random = Random.secure();

  /// Mints a new UUIDv7 in the canonical hyphenated form.
  static String mint() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;

    // 48 bits of Unix milliseconds.
    final bytes = List<int>.filled(16, 0);
    _writeUint48(bytes, 0, timestamp);

    // 74 random bits, spread over bytes 6..15.
    for (var index = 6; index < 16; index++) {
      bytes[index] = _random.nextInt(256);
    }

    // Version 7 in the high nibble of byte 6.
    bytes[6] = (bytes[6] & 0x0f) | 0x70;

    // RFC 4122 variant in the two high bits of byte 8.
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    return _format(bytes);
  }

  static void _writeUint48(List<int> bytes, int offset, int value) {
    bytes[offset] = (value >> 40) & 0xff;
    bytes[offset + 1] = (value >> 32) & 0xff;
    bytes[offset + 2] = (value >> 24) & 0xff;
    bytes[offset + 3] = (value >> 16) & 0xff;
    bytes[offset + 4] = (value >> 8) & 0xff;
    bytes[offset + 5] = value & 0xff;
  }

  static String _format(List<int> bytes) {
    final buffer = StringBuffer();
    for (var index = 0; index < 16; index++) {
      if (index == 4 || index == 6 || index == 8 || index == 10) {
        buffer.write('-');
      }
      buffer.write(bytes[index].toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}
