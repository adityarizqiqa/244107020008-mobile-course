import 'package:clean_architecture/core/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Core Format & Parsing Pure Function Tests', () {
    test('Normal: formatDate memformat DateTime dengan padding nol tepat', () {
      // Arrange
      final dt = DateTime(2026, 9, 5, 8, 4);

      // Act
      final formatted = formatDate(dt);

      // Assert
      expect(formatted, '2026-09-05 08:04');
    });

    test(
      'Normal: formatRelativeDate menghasilkan teks waktu relatif benar',
      () {
        // Arrange
        final base = DateTime(2026, 10, 12, 12, 0, 0);

        // Act & Assert
        expect(
          formatRelativeDate(
            base.subtract(const Duration(seconds: 30)),
            now: base,
          ),
          'Baru saja',
        );
        expect(
          formatRelativeDate(
            base.subtract(const Duration(minutes: 15)),
            now: base,
          ),
          '15 menit lalu',
        );
        expect(
          formatRelativeDate(
            base.subtract(const Duration(hours: 3)),
            now: base,
          ),
          '3 jam lalu',
        );
        expect(
          formatRelativeDate(base.subtract(const Duration(days: 1)), now: base),
          'Kemarin',
        );
        expect(
          formatRelativeDate(base.subtract(const Duration(days: 4)), now: base),
          '4 hari lalu',
        );
      },
    );

    test('Kasus Tepi: formatRelativeDate mengembalikan formatDate untuk masa depan atau >7 hari', () {
      // Arrange
      final base = DateTime(2026, 10, 12, 12, 0, 0);
      final future = base.add(const Duration(minutes: 5));
      final old = base.subtract(const Duration(days: 10));

      // Act
      final futureFormatted = formatRelativeDate(future, now: base);
      final oldFormatted = formatRelativeDate(old, now: base);

      // Assert
      expect(futureFormatted, '2026-10-12 12:05');
      expect(oldFormatted, '2026-10-02 12:00');
    });

    test('Normal & Kasus Tepi: parseIdFromRoute mengekstrak ID atau null', () {
      // Arrange & Act & Assert
      expect(parseIdFromRoute('/announcements/42'), 42);
      expect(parseIdFromRoute('/notes/100'), 100);
      expect(parseIdFromRoute('/invalid/abc'), isNull);
      expect(parseIdFromRoute(''), isNull);
      expect(parseIdFromRoute('/'), isNull);
    });

    test(
      'Normal & Kasus Tepi: parseRouteParam mengekstrak placeholder tepat',
      () {
        // Arrange & Act & Assert
        expect(
          parseRouteParam('/announcements/99', '/announcements/:id', 'id'),
          '99',
        );
        expect(
          parseRouteParam('/notes/456', '/notes/:noteId', 'noteId'),
          '456',
        );
        expect(parseRouteParam('/other/123/extra', '/other/:id', 'id'), isNull);
        expect(
          parseRouteParam('/notes/12', '/announcements/:id', 'id'),
          isNull,
        );
      },
    );
  });
}
