import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../single/rest_steps.dart';

void main() {
  test('host runs REST steps without returning credentials or HTTP bodies',
      () async {
    final dir = await Directory.systemTemp.createTemp('rest-steps-');
    addTearDown(() => dir.delete(recursive: true));
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final paths = <String>[];
    final bodies = <Map>[];
    final headers = <String?>[];
    server.listen((request) async {
      final path = request.uri.path;
      final body = await utf8.decoder.bind(request).join();
      if (path.endsWith('/token')) {
        request.response.write(jsonEncode({'access_token': 'test-only'}));
      } else {
        paths.add('${request.method} $path');
        headers.add(request.headers.value(HttpHeaders.authorizationHeader));
        if (body.isNotEmpty) bodies.add(jsonDecode(body) as Map);
        if (path.contains('missing')) request.response.statusCode = 404;
        request.response.write(jsonEncode({'error': 'private-response'}));
      }
      await request.response.close();
    });
    final config = File('${dir.path}/fixture.json');
    await config.writeAsString(jsonEncode({
      'restApi': 'http://127.0.0.1:${server.port}',
      'appKey': 'org#app',
    }));
    const context = {
      'config': {
        'appKey': 'org#app',
        'accounts': [
          {'id': 'member'}
        ],
      },
      'prev': {'group': 'group1'},
      'step': {'join': 'room1'},
    };
    expect(
      await runRestStep(
          'rest.addGroupMember',
          {'groupId': r'$prev.group', 'userId': r'$config.accounts.0.id'},
          context,
          config),
      {'success': true},
    );
    for (final announcement in ['changed', '']) {
      expect(
        await runRestStep(
            'rest.updateChatRoomAnnouncement',
            {'roomId': r'$step.join', 'announcement': announcement},
            context,
            config),
        {'success': true},
      );
    }
    expect(paths, [
      'DELETE /org/app/chatgroups/group1/users/member',
      'POST /org/app/chatgroups/group1/users',
      'POST /org/app/chatrooms/room1/announcement',
      'POST /org/app/chatrooms/room1/announcement',
    ]);
    expect(headers, everyElement('Bearer test-only'));
    expect(bodies, [
      {
        'usernames': ['member']
      },
      {'announcement': 'changed'},
      {'announcement': ''},
    ]);
    final failure = await runRestStep('rest.updateChatRoomAnnouncement',
        {'roomId': 'missing'}, context, config);
    expect(failure['success'], false);
    expect(failure['error']['code'], 404);
    expect(jsonEncode(failure), isNot(contains('private-response')));
  });
}
