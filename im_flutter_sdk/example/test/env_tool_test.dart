import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/env_tool.dart';

void main() {
  group('environment generation', () {
    test('keeps host credentials out of device data at every level', () {
      final data = buildEnvironment(
        config: {
          'appKey': 'org#app',
          'clientId': 'host-only',
          'clientSecret': 'host-only',
          'chatOptions': {'client_id': 'host-only'},
          'rooms': [
            {
              'metadata': {'appToken': 'host-only'}
            }
          ],
          'groups': [
            {'client-secret': 'host-only'}
          ],
        },
        accounts: [
          {'id': 'u1', 'token': 'user-token', 'clientSecret': 'host-only'}
        ],
      );
      final source = renderEnvironmentDart(data);
      expect(source, isNot(contains('host-only')));
      expect(source, contains('user-token'));
    });

    test('creates only the placeholder in the example', () async {
      final temporary = await Directory.systemTemp.createTemp('env-tool-');
      addTearDown(() => temporary.delete(recursive: true));
      final paths = EnvPaths(Directory('${temporary.path}/app'),
          File('${temporary.path}/outside/test.json'));
      await paths.configTemplate.parent.create(recursive: true);
      await paths.configTemplate.writeAsString('{}');
      await paths.envTemplate.writeAsString('// placeholder');
      await ensureLocalFiles(paths);
      expect(await paths.localConfig.readAsString(), '{}');
      expect(await paths.activeEnv.readAsString(), '// placeholder');
      expect(await File('${paths.exampleDir.path}/config.local.json').exists(),
          isFalse);
    });
  });
}
