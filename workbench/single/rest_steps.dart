import 'dart:convert';
import 'dart:io';

import 'package:example/auto/script_values.dart';

import '../tool/rest_resource_client.dart';

/// Host-only actions. Never send a raw response or exception to device logs.
Future<Map<String, dynamic>> runRestStep(
  String action,
  Map<String, dynamic> params,
  Map<String, Object?> context,
  File configFile,
) async {
  try {
    final config =
        jsonDecode(await configFile.readAsString()) as Map<String, dynamic>;
    if (config['appKey'] != (context['config'] as Map)['appKey']) {
      throw StateError('Environment mismatch');
    }
    final values = resolveValue(params, context) as Map;
    String id(String key) {
      final value = values[key];
      if (value is! String || value.isEmpty || value == '.' || value == '..') {
        throw const FormatException('Invalid REST resource ID');
      }
      return value;
    }

    final client = await RestResourceClient.fromConfig(config)
        .timeout(const Duration(seconds: 10));
    try {
      final operation = switch (action) {
        'rest.addGroupMember' =>
          client.reAddGroupMember(id('groupId'), id('userId')),
        'rest.updateChatRoomAnnouncement' => client.updateRoomAnnouncement(
            id('roomId'),
            values['announcement'] as String? ?? '',
          ),
        _ => throw const FormatException('Unknown REST step'),
      };
      await operation.timeout(const Duration(seconds: 15));
      return {'success': true};
    } finally {
      client.close();
    }
  } catch (error) {
    final status = error is HttpException
        ? RegExp(r'^HTTP ([0-9]{3}):').firstMatch(error.message)?.group(1)
        : null;
    return {
      'success': false,
      'error': {
        'code': int.tryParse(status ?? '') ?? -1,
        'message': '$action failed. Check host config and REST access.',
      },
    };
  }
}
