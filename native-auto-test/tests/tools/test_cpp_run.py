"""Behavior of the local Linux-only entry point. All config here is synthetic."""
import json
import os
from pathlib import Path
import subprocess
import sys

import pytest
import yaml

ROOT = Path(__file__).resolve().parents[2]
RUN = ROOT / 'scripts/run.sh'
USER = 'tests/client/test_client.py::test_client_get_current_user'
CHAT = 'tests/chat/test_chat_crud.py::test_chat_send_and_received'


def run(*args, env=None):
    return subprocess.run(['bash', str(RUN), *map(str, args)], cwd=ROOT,
                          capture_output=True, text=True, timeout=90,
                          env={**os.environ, 'PYTHON': sys.executable,
                               'IM_TEST_CONFIG': '', 'IM_BRIDGE_CONFIG': '',
                               'PYTEST_ADDOPTS': '', **(env or {})})


def test_cpp_only_help_and_old_option_rejection():
    result = run('--help')
    assert result.returncode == 0
    assert 'Linux' in result.stdout and '--lanes' in result.stdout
    assert '--keep-emulator' not in result.stdout
    for obsolete in ('--keep-emulator', '--refresh-apk', '--build'):
        refused = run(obsolete)
        assert refused.returncode != 0 and obsolete in refused.stderr


def test_collect_without_credentials_or_sdk(tmp_path):
    result = run('--collect-only', '--lanes', '4', CHAT, USER, env={'HOME': str(tmp_path)})
    assert result.returncode == 0, result.stderr
    assert [line for line in result.stdout.splitlines() if '::test_' in line] == [CHAT, USER]
    assert not list(tmp_path.glob('*.db'))


def test_selection_error_starts_no_host(tmp_path):
    binary = tmp_path / 'host'
    flag = tmp_path / 'executed'
    binary.write_text('#!/bin/sh\ntouch "' + str(flag) + '"\n')
    binary.chmod(0o700)
    result = run('--host', binary, '--config', ROOT / 'config/env.yaml.template',
                 'tests/client/test_client.py::test_missing')
    assert result.returncode != 0
    assert not flag.exists()
    assert 'collect' in result.stderr.lower()


def test_no_expansion_no_duplicate_selection():
    from src.cpp_runner.plan import shards
    assert shards([USER, CHAT], 4) == [[USER], [CHAT]]
    assert shards(['a', 'b', 'c'], 2) == [['a', 'c'], ['b']]
    for items, count in [([], 1), ([USER], 0), ([USER, USER], 2), ([''], 3)]:
        with pytest.raises(ValueError):
            shards(items, count)


def test_incomplete_or_overbroad_attempt_must_never_pass(tmp_path):
    from src.cpp_runner.plan import attempt_result
    output = tmp_path / 'result.json'
    def attempt(results, exitcode=0, rc=0):
        output.write_text(json.dumps(dict(schema_version=1, exitstatus=exitcode, results=results)))
        return attempt_result(output, [USER], rc)
    assert attempt({USER: 'passed'}) == {USER: 'passed'}
    assert attempt({USER: 'failed'}, 1, 1) == {USER: 'failed'}
    for results, code, rc in [({}, 0, 0), ({USER: 'passed', CHAT: 'passed'}, 0, 0),
                              ({USER: 'passed'}, 0, 1), ({USER: 'passed'}, 1, 1),
                              ({USER: 'passed'}, 2, 2), ({USER: 'unknown'}, 0, 0)]:
        with pytest.raises(ValueError):
            attempt(results, code, rc)


@pytest.fixture
def app():
    return {'appkey': 'offline#bridge', 'sdk': {
        'rest_host': 'https://api.example.test',
        'msync': {'protocol': 'websocket', 'websocket_host': 'chat.example.test',
                  'websocket_port': '443', 'use_ssl': '1'},
        'user_login_password': 'never forward'},
        'server': {'base_url': 'https://rest.example.test', 'client_id': 'fixture',
                   'client_secret': 'sensitive-server-secret'}}


def test_lite_shared_config_uses_dns_and_tls_without_overriding_discovered_hosts(app):
    from src.cpp_runner.plan import sdk_options
    app['sdk'].update(rest_host=app['server']['base_url'])
    app['sdk']['msync'].update(websocket_host='', websocket_port='', tcp_host='', tcp_port='',
                                enable_lz4='1', compress_algorimth='COMPRESS_NONE')
    app['datasync'] = dict(websocket_host='', websocket_port='', websocket_path='/ws', use_ssl='1')
    assert sdk_options(app) == {'appKey': 'offline#bridge', 'dnsTls': True}
    app['sdk']['msync'].update(use_ssl='0', websocket_host='  ')
    assert sdk_options(app) == {'appKey': 'offline#bridge'}
    app['sdk']['msync'].update(tcp_port='6717')
    with pytest.raises(ValueError, match='port'):
        sdk_options(app)
    app['sdk']['msync'].update(tcp_port='')
    app['sdk']['rest_host'] = 'https://different.example.test'
    with pytest.raises(ValueError, match='REST'):
        sdk_options(app)


def test_contact_sync_is_off_by_default_and_explicitly_validated(app):
    from src.cpp_runner.plan import sdk_options
    assert sdk_options(app).get("syncContacts", False) is False
    app["sdk"]["enable_auto_sync_contacts"] = True
    assert sdk_options(app)["syncContacts"] is True
    app["sdk"]["enable_auto_sync_contacts"] = "nope"
    with pytest.raises(ValueError, match="enable_auto_sync_contacts"):
        sdk_options(app)


def test_only_sdk_fields_cross_boundary_and_distinct_roles(app, tmp_path):
    from src.cpp_runner.plan import sdk_options, host_config
    opts = sdk_options(app)
    assert opts['endpoint'] == {'host':'chat.example.test', 'port':443, 'transport':'websocket',
                                'tls':True, 'restUrl':'https://api.example.test'}
    a, b = [host_config(opts, tmp_path, role) for role in ('deviceA', 'deviceB')]
    assert a['deviceId'] != b['deviceId']
    assert a['dataDirectory'] != b['dataDirectory']
    assert 'never forward' not in str(a) and 'sensitive-server-secret' not in str(a)
    assert not (Path(a['dataDirectory']).stat().st_mode & 0o077)
    app['sdk']['msync'].update(protocol='tcp', tcp_host='tcp.example.test',
                               tcp_port=6717, use_ssl=False)
    assert sdk_options(app)['endpoint']['tls'] is False


@pytest.mark.parametrize('change', [
    {'protocol':'bogus'}, {'websocket_port':0}, {'websocket_port':True},
    {'websocket_port':65536}, {'websocket_host':'user@localhost'},
    {'websocket_host':'bad/path'}, {'use_ssl':'yes'}, {'websocket_host':''},
])
def test_invalid_endpoint_fails_before_creation(app, change):
    from src.cpp_runner.plan import sdk_options
    app['sdk']['msync'].update(change)
    with pytest.raises(ValueError):
        sdk_options(app)


def test_bridge_is_private_ephemeral_and_preserves_timeouts(tmp_path):
    from src.cpp_runner.plan import bridge_config
    source = yaml.safe_load((ROOT / 'config/bridge.yaml').read_text())
    one = bridge_config(source, 12345)
    two = bridge_config(source, 23456)
    assert one['websocket']['base_url'] == 'ws://127.0.0.1:12345/iov/websocket/dual'
    assert one['websocket']['default_topic'] == one['topics']['deviceA']
    assert one['websocket']['response_timeout'] == source['websocket']['response_timeout']
    assert len(set(one['topics'].values()) | set(two['topics'].values())) == 4
    assert source['topics']['deviceA'] != one['topics']['deviceA']


SCRIPTS = RUN.parent


def test_pytest_configs_do_not_override_native_output_defaults():
    import configparser
    import tomllib
    root = ROOT
    ini = configparser.ConfigParser()
    ini.read(root / 'pytest.ini')
    assert not ini['pytest'].get('addopts', '').strip()
    config = tomllib.loads((root / 'pyproject.toml').read_text())
    assert not config['tool']['pytest']['ini_options'].get('addopts', '').strip()


def _result(history_id, status, stop):
    return json.dumps({'uuid': f'{history_id}-{stop}', 'historyId': history_id,
                       'name': history_id, 'status': status, 'start': stop - 5, 'stop': stop})


def test_mark_flaky_flags_only_reran_passed_cases(tmp_path):
    d = tmp_path / 'allure-results'
    d.mkdir()
    # Recovered: failed then passed -> flaky on the latest (passed) result.
    (d / 'x0-result.json').write_text(_result('HX', 'failed', 110))
    (d / 'x1-result.json').write_text(_result('HX', 'passed', 210))
    # Passed once, no retry -> untouched.
    (d / 'y0-result.json').write_text(_result('HY', 'passed', 110))
    # Never recovered: failed both attempts -> untouched (a real failure).
    (d / 'z0-result.json').write_text(_result('HZ', 'failed', 110))
    (d / 'z1-result.json').write_text(_result('HZ', 'broken', 210))
    result = subprocess.run([sys.executable, str(SCRIPTS / 'mark_flaky.py'), str(d)],
                            capture_output=True, text=True)
    assert result.returncode == 0, result.stderr
    assert 'Flaky-marked 1' in result.stdout

    recovered = json.loads((d / 'x1-result.json').read_text())
    assert recovered['statusDetails']['flaky'] is True
    assert {'name': 'tag', 'value': 'reran-passed'} in recovered['labels']
    # The earlier failed attempt of the recovered case is left as-is.
    earlier = json.loads((d / 'x0-result.json').read_text())
    assert not (earlier.get('statusDetails') or {}).get('flaky')
    # A single-run pass and a never-recovered failure are untouched.
    assert not (json.loads((d / 'y0-result.json').read_text()).get('statusDetails') or {}).get('flaky')
    assert not (json.loads((d / 'z1-result.json').read_text()).get('statusDetails') or {}).get('flaky')


@pytest.mark.parametrize('section,settings', [
    ('msync', {'enable_lz4': '1'}),
    ('msync', {'compress_algorimth': 'COMPRESS_LZ4'}),
    ('datasync', {'websocket_host': 'alt.example.test'}),
])
def test_unsupported_transport_overrides_are_not_silently_ignored(app, section, settings):
    from src.cpp_runner.plan import sdk_options
    if section == 'msync':
        app['sdk']['msync'].update(settings)
    else:
        app[section] = settings
    with pytest.raises(ValueError, match='Desktop'):
        sdk_options(app)


def test_partial_failure_retains_only_observed_cases(tmp_path):
    from src.cpp_runner.plan import attempt_result
    output = tmp_path / 'result.json'
    output.write_text(json.dumps(dict(schema_version=1, exitstatus=1, results={USER: 'failed'})))
    assert attempt_result(output, [USER, CHAT], 1) == {USER: 'failed'}


def test_catching_an_adapter_error_cannot_produce_a_green_case(tmp_path):
    source = tmp_path / 'test_swallow.py'
    source.write_text("""from src.tools.ws_client import _checked_response
def test_swallow():
    try:
        _checked_response(dict(manager='Client', cmd='noSuchCommand', bridgeError=True))
    except RuntimeError:
        pass
""")
    result = tmp_path / 'attempt.json'
    run = subprocess.run([sys.executable, '-m', 'pytest', '-p', 'scripts.pytest_lane', '-q', str(source)],
                         cwd=ROOT, capture_output=True, text=True, timeout=45,
                         env={**os.environ, 'IM_CPP_ACCOUNTS': 'synthetic',
                              'IM_FLUTTER_LANE_RESULT': str(result)})
    assert run.returncode == 1 and 'Client.noSuchCommand' in run.stdout
    assert list(json.loads(result.read_text())['results'].values()) == ['error']


def test_collection_retains_long_parameter_identity(tmp_path):
    value = 'https://example.test/' + 'a' * 5000
    source = tmp_path / 'test_long.py'
    source.write_text("import pytest\n@pytest.mark.parametrize('url', [" + repr(value)
                      + "])\ndef test_url(url): pass\n")
    result = run('--collect-only', source)
    assert result.returncode == 0, result.stderr
    assert result.stdout.strip().endswith('::test_url[' + value + ']')


def test_inventory_distinguishes_events_settings_and_handler_gaps(tmp_path):
    from scripts.check_cpp_commands import command_usage, host_commands
    enums = {'updateAcceptInvitationAlways': 'acceptInvitationAlways', 'onConnected': 'onConnected',
             'unknown': 'unmapped'}
    example = tmp_path / 'example.py'
    example.write_text("""
device.call("ContactManager", "getContact", info={})
other(Cmd.updateAcceptInvitationAlways.value)
other(Cmd.onConnected.value)
other(Cmd.unknown.value)
""")
    used = command_usage(example, enums)
    assert set(used) == {'getContact', 'acceptInvitationAlways', 'unmapped'}
    mapped = host_commands('if (cmd == "getContact") {}\n{"acceptInvitationAlways", "x", &OptionsSnapshot::x}')
    assert set(used) - mapped == {'unmapped'}


def test_partial_rest_credential_pair_cannot_fall_back_to_open_registration(app):
    from src.cpp_runner.plan import sdk_options
    app['server'].update(client_id='fixture', client_secret='')
    with pytest.raises(ValueError, match='client_id'):
        sdk_options(app)
