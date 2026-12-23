import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/core/format/speed_limit_format.dart';

void main() {
  group('formatSpeedLimitMb', () {
    test('returns an empty string for unlimited', () {
      expect(formatSpeedLimitMb(0), '');
      expect(formatSpeedLimitMb(-1), '');
    });

    test('formats whole and fractional MB/s without trailing zeros', () {
      expect(formatSpeedLimitMb(bytesPerMb), '1');
      expect(formatSpeedLimitMb(bytesPerMb * 2 + bytesPerMb ~/ 2), '2.5');
      expect(formatSpeedLimitMb((bytesPerMb * 1.25).round()), '1.25');
    });
  });

  group('parseSpeedLimitMb', () {
    test('accepts positive numbers with dot or comma decimals', () {
      expect(parseSpeedLimitMb('10'), 10);
      expect(parseSpeedLimitMb('2.5'), 2.5);
      expect(parseSpeedLimitMb(' 2,5 '), 2.5);
    });

    test('rejects empty, non-positive and non-finite input', () {
      for (final input in <String>[
        '',
        '   ',
        '0',
        '-1',
        'abc',
        'NaN',
        'Infinity',
      ]) {
        expect(parseSpeedLimitMb(input), isNull, reason: input);
      }
    });
  });

  test('speedLimitMbToBytes converts and never rounds a limit to zero', () {
    expect(speedLimitMbToBytes(1), bytesPerMb);
    expect(speedLimitMbToBytes(2.5), (2.5 * bytesPerMb).round());
    expect(speedLimitMbToBytes(0.000001), 1);
  });

  group('validateSpeedLimitInput', () {
    test('skips validation while unlimited', () {
      expect(validateSpeedLimitInput(null, unlimited: true), isNull);
      expect(validateSpeedLimitInput('garbage', unlimited: true), isNull);
    });

    test('requires a value when limited', () {
      for (final input in <String?>[null, '', '   ']) {
        expect(
          validateSpeedLimitInput(input, unlimited: false),
          'Enter a speed limit, or turn on Unlimited.',
          reason: '$input',
        );
      }
    });

    test('requires a positive number', () {
      for (final input in <String>['0', '0.0', '-2', 'fast']) {
        expect(
          validateSpeedLimitInput(input, unlimited: false),
          'Enter a number greater than 0.',
          reason: input,
        );
      }
    });

    test('caps the accepted value', () {
      expect(
        validateSpeedLimitInput('1000001', unlimited: false),
        'Enter 1,000,000 MB/s or less.',
      );
      expect(validateSpeedLimitInput('1000000', unlimited: false), isNull);
    });

    test('accepts valid values', () {
      expect(validateSpeedLimitInput('2.5', unlimited: false), isNull);
      expect(validateSpeedLimitInput('2,5', unlimited: false), isNull);
    });
  });
}
