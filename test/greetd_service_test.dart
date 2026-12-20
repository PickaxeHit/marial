import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:marial/services/greetd_service.dart';
import 'package:marial/services/greeter_discovery_service.dart';

class _MockGreetdServer {
  _MockGreetdServer._(this._server, this.sockPath);

  final ServerSocket _server;
  final String sockPath;
  final List<Map<String, dynamic>> received = [];

  static Future<_MockGreetdServer> start(
    Map<String, dynamic> Function(Map<String, dynamic> req) handler,
  ) async {
    final dir = await Directory.systemTemp.createTemp('marial_greetd_test_');
    final sockPath = '${dir.path}/greetd.sock';
    final server = await ServerSocket.bind(
      InternetAddress(sockPath, type: InternetAddressType.unix),
      0,
    );
    final mock = _MockGreetdServer._(server, sockPath);
    server.listen((client) {
      final buf = BytesBuilder(copy: false);
      client.listen((chunk) {
        buf.add(chunk);
        while (true) {
          final bytes = buf.toBytes();
          if (bytes.length < 4) break;
          final len = ByteData.sublistView(bytes).getUint32(0, Endian.host);
          if (bytes.length < 4 + len) break;
          final body = bytes.sublist(4, 4 + len);
          final rem = bytes.sublist(4 + len);
          buf.clear();
          if (rem.isNotEmpty) buf.add(rem);

          final req = jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
          mock.received.add(req);
          final resp = handler(req);
          final respBytes = utf8.encode(jsonEncode(resp));
          final hdr = ByteData(4)..setUint32(0, respBytes.length, Endian.host);
          client.add(hdr.buffer.asUint8List());
          client.add(respBytes);
        }
      });
    });
    return mock;
  }

  Future<void> close() async {
    await _server.close();
    try {
      await File(sockPath).parent.delete(recursive: true);
    } catch (_) {}
  }
}

void main() {
  test('GreetdService completes create -> secret -> start_session handshake',
      () async {
    final mock = await _MockGreetdServer.start((req) {
      switch (req['type']) {
        case 'create_session':
          return {
            'type': 'auth_message',
            'auth_message_type': 'secret',
            'auth_message': 'Password:',
          };
        case 'post_auth_message_response':
          if (req['response'] == 'correct-horse') {
            return {'type': 'success'};
          }
          return {
            'type': 'error',
            'error_type': 'auth_error',
            'description': 'Authentication failed',
          };
        case 'start_session':
          return {'type': 'success'};
        default:
          return {'type': 'success'};
      }
    });
    addTearDown(mock.close);

    final service = GreetdService(socketPath: mock.sockPath);
    final res = await service.authenticateAndStart(
      username: 'pickaxehit',
      password: 'correct-horse',
      cmd: const ['/usr/bin/dbus-run-session', '/usr/bin/niri', '--session'],
      env: const ['XDG_SESSION_TYPE=wayland', 'XDG_CURRENT_DESKTOP=niri'],
    );

    expect(res.success, isTrue);
    expect(mock.received.map((e) => e['type']).toList(), [
      'create_session',
      'post_auth_message_response',
      'start_session',
    ]);
    expect(mock.received[0]['username'], 'pickaxehit');
    expect(mock.received[2]['cmd'],
        ['/usr/bin/dbus-run-session', '/usr/bin/niri', '--session']);
  });

  test('GreetdService cancels session cleanly on auth error', () async {
    final mock = await _MockGreetdServer.start((req) {
      switch (req['type']) {
        case 'create_session':
          return {
            'type': 'auth_message',
            'auth_message_type': 'secret',
            'auth_message': 'Password:',
          };
        case 'post_auth_message_response':
          return {
            'type': 'error',
            'error_type': 'auth_error',
            'description': 'Wrong password',
          };
        case 'cancel_session':
          return {'type': 'success'};
        default:
          return {'type': 'error', 'description': 'unexpected'};
      }
    });
    addTearDown(mock.close);

    final service = GreetdService(socketPath: mock.sockPath);
    final res = await service.authenticateAndStart(
      username: 'pickaxehit',
      password: 'wrong',
      cmd: const ['/usr/bin/niri', '--session'],
    );

    expect(res.success, isFalse);
    expect(res.errorMessage, 'Wrong password');
    expect(mock.received.map((e) => e['type']).toList(), [
      'create_session',
      'post_auth_message_response',
      'cancel_session',
    ]);
  });

  test('splitExecCommand parses quoted arguments and strips field codes', () {
    expect(
      GreeterDiscoveryService.splitExecCommand(
        '/usr/bin/dbus-run-session "/usr/bin/niri" --session %u',
      ),
      ['/usr/bin/dbus-run-session', '/usr/bin/niri', '--session'],
    );
  });
}
