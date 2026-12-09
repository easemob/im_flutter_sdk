import 'dart:convert';
import 'dart:io';

import 'package:im_flutter_sdk/im_flutter_sdk.dart';
import 'package:path_provider/path_provider.dart';

import '../env.dart';
import '../listeners.dart';
import '../log/log_store.dart';
import '../options_codec.dart';
import '../registry/api_entry.dart';
import '../registry/registry.dart';
import '../sdk_state.dart';
import 'step_dependencies.dart';
import 'step_expectation.dart';

/// AI automation script mode: enter via `--dart-define=API_SCRIPT=<host file absolute path>`.
/// Automatically executes init -> login -> sequential steps; all results go through the same structured log channel;
/// independent step failures do not interrupt the flow; steps that reference failed
/// producers are skipped; outputs script.done on completion; App keeps running.
///
/// Test data defaults to the generated env.dart. An external JSON file passed with
/// `--dart-define=API_CONFIG=<absolute path>` overrides the generated environment.
/// - init: ChatOptions keys in the environment as base, script init overrides;
/// - login: script login takes priority, otherwise the first environment account is used.
///
/// Parameter string references (replaced only on exact full-string match, preserving original value types):
/// - `$config.key` / `$config.key.sub`: value from env.dart or API_CONFIG;
/// - `$prev` / `$prev.a.b`: data returned by the previous step, dot path for nesting (numeric index for lists);
/// - `$step.id` / `$step.id.a.b`: data from a step with "id", cross-step reference.
class AutoMode {
  static const String scriptPath = String.fromEnvironment(
    'API_SCRIPT',
    defaultValue: '',
  );
  static const String configPath = String.fromEnvironment(
    'API_CONFIG',
    defaultValue: '',
  );

  static bool get enabled => scriptPath.isNotEmpty;

  /// Default per-step timeout (can be overridden by step's "timeoutMs").
  static const int defaultStepTimeoutMs = 30000;

  static Object? _dig(Object? v, List<String> path) {
    var cur = v;
    for (final key in path) {
      if (cur is Map) {
        cur = cur[key];
      } else if (cur is List) {
        final i = int.tryParse(key);
        if (i == null || i < 0 || i >= cur.length) return null;
        cur = cur[i];
      } else {
        return null;
      }
    }
    return cur;
  }

  static Object? _resolveRefs(
    Object? v,
    Object? prev,
    Map<String, dynamic> config,
    Map<String, Object?> stepData,
  ) {
    if (v is String) {
      if (v == r'$prev') return prev;
      if (v.startsWith(r'$prev.')) return _dig(prev, v.substring(6).split('.'));
      if (v == r'$config') return config;
      if (v.startsWith(r'$config.')) {
        return _dig(config, v.substring(8).split('.'));
      }
      if (v.startsWith(r'$step.')) {
        final parts = v.substring(6).split('.');
        return _dig(stepData[parts.first], parts.sublist(1));
      }
      return v;
    }
    if (v is Map) {
      return v.map(
        (k, val) => MapEntry(k, _resolveRefs(val, prev, config, stepData)),
      );
    }
    if (v is List) {
      return v.map((e) => _resolveRefs(e, prev, config, stepData)).toList();
    }
    return v;
  }

  static Future<Map<String, dynamic>> _loadJsonFile(String path) async {
    return Map<String, dynamic>.from(
      jsonDecode(await File(path).readAsString()) as Map,
    );
  }

  /// Auto-mode only (not registered): writes base64 content to the documents directory,
  /// for use as localPath when constructing image/voice messages.
  static Future<Map<String, dynamic>> _writeBase64File(
    Map<String, dynamic> p,
  ) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final fileName = p['fileName'] as String;
      final bytes = base64Decode(p['base64'] as String);
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);
      return {
        'success': true,
        'data': {'path': file.path, 'bytes': bytes.length},
      };
    } catch (e) {
      return {'success': false, 'error': errorToJson(e)};
    }
  }

  /// Auto-mode only: waits for a delegate event logged by [registerAllListeners]
  /// under [source] (e.g. `ChatRoomEventHandler.onAnnouncementChangedFromChatRoom`).
  /// Only events logged after this step starts are considered; the expectation
  /// machinery (`checks` against the event payload) works exactly like API steps.
  static Future<Map<String, dynamic>> _waitEvent(
    LogStore store,
    String source,
    Map<String, dynamic> step,
  ) async {
    final timeoutMs = step['timeoutMs'] as int? ?? 15000;
    final fromIndex = store.lines.length;
    final deadline = DateTime.now().add(Duration(milliseconds: timeoutMs));
    while (true) {
      Map<String, dynamic>? latest;
      final lines = store.lines;
      for (var i = fromIndex; i < lines.length; i++) {
        try {
          final decoded = jsonDecode(lines[i]);
          if (decoded is Map && decoded['source'] == source) {
            latest = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {}
      }
      if (latest != null) {
        return {
          'success': true,
          'data': latest['payload'],
          'ts': latest['ts'],
          'seq': latest['seq'],
        };
      }
      if (!DateTime.now().isBefore(deadline)) {
        return {
          'success': false,
          'error': {
            'code': -2,
            'message': 'event $source not received within ${timeoutMs}ms',
          },
        };
      }
      await Future.delayed(const Duration(milliseconds: 500));
    }
  }

  static Future<Map<String, String>> _restPost(
    HttpClient http,
    String base,
    String path,
    Map<String, Object?> body, {
    String? bearer,
  }) async {
    final req = await http.postUrl(Uri.parse('$base$path'));
    req.headers.contentType = ContentType.json;
    if (bearer != null) {
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $bearer');
    }
    req.write(jsonEncode(body));
    final resp = await req.close();
    final text = await resp.transform(utf8.decoder).join();
    return {'status': '${resp.statusCode}', 'body': text};
  }

  static Future<Map<String, String>> _restDelete(
    HttpClient http,
    String base,
    String path, {
    String? bearer,
  }) async {
    final req = await http.deleteUrl(Uri.parse('$base$path'));
    if (bearer != null) {
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $bearer');
    }
    final resp = await req.close();
    final text = await resp.transform(utf8.decoder).join();
    return {'status': '${resp.statusCode}', 'body': text};
  }

  /// Auto-mode only: adds [userId] to [groupId] through the Easemob REST API
  /// with the app credentials from the environment config, so a single device
  /// can trigger member-side group events (e.g. onAutoAcceptInvitationFromGroup).
  static Future<Map<String, dynamic>> _restAddGroupMember(
    Map<String, dynamic> config,
    Map<String, dynamic> p,
  ) async {
    try {
      final base = (config['restApi'] as String?) ?? '';
      final appKey = config['appKey'] as String? ?? '';
      final clientId = config['clientId'] as String? ?? '';
      final clientSecret = config['clientSecret'] as String? ?? '';
      final groupId = p['groupId'] as String? ?? '';
      final userId = p['userId'] as String? ?? '';
      if (base.isEmpty ||
          !appKey.contains('#') ||
          clientId.isEmpty ||
          clientSecret.isEmpty ||
          groupId.isEmpty ||
          userId.isEmpty) {
        return {
          'success': false,
          'error': {
            'code': -1,
            'message': 'restAddGroupMember needs restApi/appKey/clientId/'
                'clientSecret/groupId/userId',
          },
        };
      }
      final org = appKey.split('#').first;
      final app = appKey.substring(org.length + 1);
      final http = HttpClient();
      try {
        final tokenResp = await _restPost(
          http,
          base,
          '/$org/$app/token',
          {
            'grant_type': 'client_credentials',
            'client_id': clientId,
            'client_secret': clientSecret,
          },
        );
        final tokenBody = jsonDecode(tokenResp['body']!);
        final token = tokenBody is Map ? tokenBody['access_token'] : null;
        if (token == null) {
          return {
            'success': false,
            'error': {'code': -1, 'message': 'no access_token: $tokenBody'},
          };
        }
        // Remove first (ignore errors such as "not a member") so a leftover
        // membership from an earlier interrupted run cannot suppress the
        // auto-accept invitation event on the re-add.
        await _restDelete(
          http,
          base,
          '/$org/$app/chatgroups/$groupId/users/$userId',
          bearer: token as String,
        );
        final addResp = await _restPost(
          http,
          base,
          '/$org/$app/chatgroups/$groupId/users',
          {
            'usernames': [userId]
          },
          bearer: token,
        );
        final status = int.tryParse(addResp['status']!) ?? 0;
        if (status >= 200 && status < 300) {
          return {'success': true, 'data': jsonDecode(addResp['body']!)};
        }
        return {
          'success': false,
          'error': {
            'code': status,
            'message': addResp['body'],
          },
        };
      } finally {
        http.close();
      }
    } catch (e) {
      return {'success': false, 'error': errorToJson(e)};
    }
  }

  /// Auto-mode only: updates the chat room announcement through the Easemob
  /// REST API, so a single device can receive the announcement event as a
  /// plain member (the operator's own SDK update is not broadcast back).
  static Future<Map<String, dynamic>> _restUpdateChatRoomAnnouncement(
    Map<String, dynamic> config,
    Map<String, dynamic> p,
  ) async {
    try {
      final base = (config['restApi'] as String?) ?? '';
      final appKey = config['appKey'] as String? ?? '';
      final clientId = config['clientId'] as String? ?? '';
      final clientSecret = config['clientSecret'] as String? ?? '';
      final roomId = p['roomId'] as String? ?? '';
      final announcement = p['announcement'] as String? ?? '';
      if (base.isEmpty ||
          !appKey.contains('#') ||
          clientId.isEmpty ||
          clientSecret.isEmpty ||
          roomId.isEmpty) {
        return {
          'success': false,
          'error': {
            'code': -1,
            'message': 'restUpdateChatRoomAnnouncement needs restApi/appKey/'
                'clientId/clientSecret/roomId',
          },
        };
      }
      final org = appKey.split('#').first;
      final app = appKey.substring(org.length + 1);
      final http = HttpClient();
      try {
        final tokenResp = await _restPost(
          http,
          base,
          '/$org/$app/token',
          {
            'grant_type': 'client_credentials',
            'client_id': clientId,
            'client_secret': clientSecret,
          },
        );
        final tokenBody = jsonDecode(tokenResp['body']!);
        final token = tokenBody is Map ? tokenBody['access_token'] : null;
        if (token == null) {
          return {
            'success': false,
            'error': {'code': -1, 'message': 'no access_token: $tokenBody'},
          };
        }
        final resp = await _restPost(
          http,
          base,
          '/$org/$app/chatrooms/$roomId/announcement',
          {'announcement': announcement},
          bearer: token as String,
        );
        final status = int.tryParse(resp['status']!) ?? 0;
        if (status >= 200 && status < 300) {
          return {'success': true, 'data': jsonDecode(resp['body']!)};
        }
        return {
          'success': false,
          'error': {
            'code': status,
            'message': resp['body'],
          },
        };
      } finally {
        http.close();
      }
    } catch (e) {
      return {'success': false, 'error': errorToJson(e)};
    }
  }

  static Future<void> run() async {
    final store = LogStore.instance;

    // Generated env.dart is the default source for init/login and $config refs.
    var config = Map<String, dynamic>.from(environment);
    if (configPath.isNotEmpty) {
      try {
        config = await _loadJsonFile(configPath);
        store.log('config.load', {
          'path': configPath,
          'keys': config.keys.toList(),
        });
      } catch (e) {
        store.log('config.load', {
          'path': configPath,
          'error': errorToJson(e),
        });
      }
    } else {
      store.log('config.load', {
        'source': 'env.dart',
        'keys': config.keys.toList(),
      });
    }

    Map<String, dynamic> script;
    try {
      script = await _loadJsonFile(scriptPath);
    } catch (e) {
      store.log('script.error', {'stage': 'read', 'error': errorToJson(e)});
      store.log('script.done', {'total': 0, 'failed': 0});
      return;
    }
    store.log('script.start', {'path': scriptPath});

    // init: ChatOptions keys from config as base, script init overrides.
    try {
      final initJson = chatOptionsJsonFromEnvironment(config);
      final sInit = script['init'];
      if (sInit is Map) initJson.addAll(Map<String, dynamic>.from(sInit));
      final resolved = Map<String, dynamic>.from(
        _resolveRefs(initJson, null, config, const {}) as Map,
      );
      await ChatClient.getInstance.init(emOptionsFromJson(resolved));
      // SDK contract: open the native event gate (see agentInitHandler note).
      await ChatClient.getInstance.startCallback();
      registerAllListeners();
      SdkState.instance.markInitialized(jsonEncode(resolved));
      store.log('api.ChatClient.init', {'success': true});
    } catch (e) {
      store.log('api.ChatClient.init', {
        'success': false,
        'error': errorToJson(e),
      });
    }

    // login: script login takes priority; otherwise use the first generated account.
    // Observed in 4.22: SDK internals not ready after native init method channel returns
    //(login reports "SDK has not initialize" 2ms after init succeeds); auto-retry on failure.
    const maxLoginAttempts = 5;
    for (var attempt = 1; attempt <= maxLoginAttempts; attempt++) {
      try {
        Map<String, dynamic> loginJson;
        final sLogin = script['login'];
        if (sLogin is Map) {
          loginJson = Map<String, dynamic>.from(sLogin);
        } else {
          final accounts = config['accounts'];
          final account = accounts is List && accounts.isNotEmpty
              ? accounts.first
              : const <String, dynamic>{};
          loginJson = account is Map
              ? {
                  'userId': account['id'] ?? '',
                  'token': account['token'] ?? '',
                }
              : {'userId': '', 'token': ''};
        }
        final resolved = Map<String, dynamic>.from(
          _resolveRefs(loginJson, null, config, const {}) as Map,
        );
        final userId = resolved['userId'] as String? ?? '';
        final token = resolved['token'] as String?;
        await ChatClient.getInstance.loginWithToken(userId, token ?? '');
        SdkState.instance.markLoggedIn(userId);
        store.log('api.ChatClient.login', {
          'success': true,
          if (attempt > 1) 'attempt': attempt,
        });
        break;
      } catch (e) {
        store.log('api.ChatClient.login', {
          'success': false,
          'attempt': attempt,
          'error': errorToJson(e),
        });
        if (attempt < maxLoginAttempts) {
          await Future.delayed(const Duration(seconds: 1));
        }
      }
    }

    // steps
    final rawSteps = script['steps'];
    final steps = rawSteps is List ? rawSteps : const [];
    var failed = 0;
    var blocked = 0;
    Object? prev;
    final stepData = <String, Object?>{};
    final stepSucceeded = <String, bool>{};
    for (final raw in steps) {
      var name = '';
      String? id;
      try {
        final step = Map<String, dynamic>.from(raw as Map);
        name = step['api'] as String? ?? '';
        id = step['id'] as String?;
        final rawParams = step['params'] as Map? ?? {};
        final blockedBy = failedStepDependency(rawParams, stepSucceeded);
        Map<String, dynamic> result;
        if (blockedBy != null) {
          result = skippedStepResult(blockedBy);
          blocked++;
        } else {
          final params = Map<String, dynamic>.from(
            _resolveRefs(rawParams, prev, config, stepData) as Map,
          );
          final eventName = step['event'] as String?;
          final restAdd = step['restAddGroupMember'];
          final restAnnouncement = step['restUpdateChatRoomAnnouncement'];
          if (eventName != null) {
            name = 'event.$eventName';
            final timeoutMs = step['timeoutMs'] as int? ?? 15000;
            result = await _waitEvent(store, eventName, step)
                .timeout(Duration(milliseconds: timeoutMs + 1000));
          } else if (restAdd is Map) {
            name = 'rest.addGroupMember';
            final resolved = Map<String, dynamic>.from(
              _resolveRefs(restAdd, prev, config, stepData) as Map,
            );
            result = await _restAddGroupMember(config, resolved);
          } else if (restAnnouncement is Map) {
            name = 'rest.updateChatRoomAnnouncement';
            final resolved = Map<String, dynamic>.from(
              _resolveRefs(restAnnouncement, prev, config, stepData) as Map,
            );
            result = await _restUpdateChatRoomAnnouncement(config, resolved);
          } else if (name == 'TestUtil.writeBase64File') {
            result = await _writeBase64File(params);
          } else {
            final entry = findApi(name);
            if (entry == null) {
              result = {
                'success': false,
                'error': {
                  'code': -1,
                  'message': '未注册的 API：$name',
                },
              };
            } else {
              // Per-step timeout guard: native may never call back in certain states
              //(e.g. subscribeUsersInfo hangs when not logged in); prevents the entire script from stalling.
              // Timeout does not cancel the underlying call; just logs and continues.
              final timeoutMs =
                  step['timeoutMs'] as int? ?? defaultStepTimeoutMs;
              result = await runApi(entry, params).timeout(
                Duration(milliseconds: timeoutMs),
                onTimeout: () => {
                  'success': false,
                  'error': {
                    'code': -2,
                    'message': 'timeout after ${timeoutMs}ms',
                  },
                },
              );
            }
          }
        }
        store.log('api.$name', result);
        prev = result['data'];
        if (id != null) {
          stepData[id] = result['data'];
          stepSucceeded[id] = result['success'] == true;
        }
        if (blockedBy == null &&
            !stepResultMatchesExpectation(
              result,
              _resolveRefs(step['expect'], prev, config, stepData),
            )) {
          failed++;
        }
        final delay = step['delayAfterMs'] as int?;
        if (delay != null && delay > 0) {
          await Future.delayed(Duration(milliseconds: delay));
        }
      } catch (e) {
        // Per-step parse/execution errors do not interrupt the script; counted as failed.
        failed++;
        if (id != null) stepSucceeded[id] = false;
        store.log('api.$name', {'success': false, 'error': errorToJson(e)});
      }
    }
    store.log('script.done', {
      'total': steps.length,
      'failed': failed,
      'blocked': blocked,
    });
  }
}
