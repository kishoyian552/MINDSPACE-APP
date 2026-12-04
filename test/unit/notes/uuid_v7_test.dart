import 'package:flutter_test/flutter_test.dart';
import 'package:mindspace/features/notes/domain/uuid_v7.dart';

void main() {
  group('UuidV7', () {
    test('mints a canonically formatted UUID', () {
      final id = UuidV7.mint();

      expect(
        id,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-'
            r'[0-9a-f]{12}$',
          ),
        ),
      );
    });

    test('mints a different id each time', () {
      final ids = {for (var i = 0; i < 100; i++) UuidV7.mint()};
      expect(ids, hasLength(100));
    });

    test('the ids are time-ordered across milliseconds', () async {
      final first = UuidV7.mint();

      // Within one millisecond the random part decides the order, so the
      // ordering guarantee is only meaningful across milliseconds.
      await Future<void>.delayed(const Duration(milliseconds: 3));

      final second = UuidV7.mint();

      expect(first.compareTo(second), isNegative);
    });

    test('ids minted in the same millisecond are still distinct', () {
      final ids = {for (var i = 0; i < 50; i++) UuidV7.mint()};
      expect(ids, hasLength(50));
    });

    test('the version nibble is 7 and the variant bits are RFC 4122', () {
      final id = UuidV7.mint();

      // The version is the first hex digit of the third group, and the
      // variant is the first hex digit of the fourth group.
      final groups = id.split('-');
      expect(groups[2][0], '7');
      expect('89ab'.contains(groups[3][0]), isTrue);
    });
  });
}
