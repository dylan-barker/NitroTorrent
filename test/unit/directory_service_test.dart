import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_torrent/data/platform/directory_service.dart';
import 'package:path/path.dart' as p;

void main() {
  const service = PlatformDirectoryService();
  late Directory tempRoot;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp(
      'nitrotorrent_directory_service_test_',
    );
  });

  tearDown(() async {
    if (tempRoot.existsSync()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test(
    'accepts an existing writable folder and removes its probe file',
    () async {
      final folder = await Directory(p.join(tempRoot.path, 'downloads'))
          .create();

      final validation = await service.validate(folder.path);

      expect(validation.isValid, isTrue);
      final leftovers = await folder
          .list()
          .where(
            (entity) => p.basename(entity.path).startsWith('.nitrotorrent'),
          )
          .toList();
      expect(leftovers, isEmpty);
    },
  );

  test('rejects a blank path as missing', () async {
    final validation = await service.validate('   ');

    expect(validation.isValid, isFalse);
    expect(validation.problem, DirectoryProblem.missing);
  });

  test('rejects a folder that does not exist', () async {
    final missing = p.join(tempRoot.path, 'does-not-exist');

    final validation = await service.validate(missing);

    expect(validation.isValid, isFalse);
    expect(validation.problem, DirectoryProblem.missing);
    expect(validation.message, contains('doesn’t exist'));
  });

  test('rejects a file path rather than a folder', () async {
    final file = await File(p.join(tempRoot.path, 'not-a-folder.txt')).create();

    final validation = await service.validate(file.path);

    expect(validation.isValid, isFalse);
    expect(validation.problem, DirectoryProblem.notDirectory);
    expect(validation.message, contains('not a folder'));
  });
}
