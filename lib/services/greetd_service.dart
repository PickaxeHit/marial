import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

enum GreetdResponseType {
  success,
  error,
  authMessage,
}

enum GreetdAuthMessageType {
  visible,
  secret,
  info,
  error,
}

class GreetdResponse {
  const GreetdResponse({
    required this.type,
    this.errorType,
    this.description,
    this.authMessageType,
    this.authMessage,
  });

  final GreetdResponseType type;
  final String? errorType;
  final String? description;
  final GreetdAuthMessageType? authMessageType;
  final String? authMessage;

  static GreetdResponse fromJson(Map<String, dynamic> map) {
    final typeStr = map['type'] as String? ?? 'error';
    switch (typeStr) {
      case 'success':
        return const GreetdResponse(type: GreetdResponseType.success);
      case 'auth_message':
        final msgTypeStr = map['auth_message_type'] as String? ?? 'secret';
        final msgType = switch (msgTypeStr) {
          'visible' => GreetdAuthMessageType.visible,
          'info' => GreetdAuthMessageType.info,
          'error' => GreetdAuthMessageType.error,
          _ => GreetdAuthMessageType.secret,
        };
        return GreetdResponse(
          type: GreetdResponseType.authMessage,
          authMessageType: msgType,
          authMessage: map['auth_message'] as String? ?? '',
        );
      default:
        return GreetdResponse(
          type: GreetdResponseType.error,
          errorType: map['error_type'] as String? ?? 'error',
          description: map['description'] as String? ?? 'Unknown greetd error',
        );
    }
  }
}

class GreetdAuthResult {
  const GreetdAuthResult({
    required this.success,
    this.errorMessage,
    this.infoMessage,
    this.isPreview = false,
  });

  final bool success;
  final String? errorMessage;
  final String? infoMessage;
  final bool isPreview;
}

/// Pure-Dart client for the `greetd` Unix domain socket IPC protocol
/// (4-byte native-endian length prefix + UTF-8 JSON payload).
class GreetdService {
  GreetdService({String? socketPath})
      : _socketPath = socketPath ?? Platform.environment['GREETD_SOCK']?.trim();

  final String? _socketPath;

  String? get socketPath =>
      (_socketPath != null && _socketPath.isNotEmpty) ? _socketPath : null;

  bool get isAvailable => socketPath != null;

  Future<GreetdAuthResult> authenticateAndStart({
    required String username,
    required String password,
    required List<String> cmd,
    List<String> env = const [],
  }) async {
    final path = socketPath;
    if (path == null) {
      // Preview mode when launched outside greetd (no GREETD_SOCK).
      await Future<void>.delayed(const Duration(milliseconds: 220));
      return const GreetdAuthResult(success: true, isPreview: true);
    }

    if (cmd.isEmpty) {
      return const GreetdAuthResult(
        success: false,
        errorMessage: 'No session command configured',
      );
    }

    _GreetdConnection? conn;
    try {
      conn = await _GreetdConnection.connect(path);
      var resp = await conn.send({
        'type': 'create_session',
        'username': username,
      });

      var sentPassword = false;
      String? lastInfo;
      String? lastError;

      // PAM conversation loop (capped to avoid runaway loops).
      for (var step = 0; step < 12; step++) {
        if (resp.type == GreetdResponseType.success) {
          break;
        }
        if (resp.type == GreetdResponseType.error) {
          await _safeCancel(conn);
          return GreetdAuthResult(
            success: false,
            errorMessage: lastError ?? resp.description,
            infoMessage: lastInfo,
          );
        }

        // auth_message
        switch (resp.authMessageType) {
          case GreetdAuthMessageType.secret:
          case GreetdAuthMessageType.visible:
            if (sentPassword) {
              await _safeCancel(conn);
              return GreetdAuthResult(
                success: false,
                errorMessage: lastError ?? resp.authMessage,
                infoMessage: lastInfo,
              );
            }
            sentPassword = true;
            resp = await conn.send({
              'type': 'post_auth_message_response',
              'response': password,
            });
            break;
          case GreetdAuthMessageType.info:
            if (resp.authMessage != null && resp.authMessage!.isNotEmpty) {
              lastInfo = resp.authMessage;
            }
            resp = await conn.send(const {
              'type': 'post_auth_message_response',
            });
            break;
          case GreetdAuthMessageType.error:
            if (resp.authMessage != null && resp.authMessage!.isNotEmpty) {
              lastError = resp.authMessage;
            }
            resp = await conn.send(const {
              'type': 'post_auth_message_response',
            });
            break;
          case null:
            await _safeCancel(conn);
            return const GreetdAuthResult(
              success: false,
              errorMessage: 'Invalid auth message from greetd',
            );
        }
      }

      if (resp.type != GreetdResponseType.success) {
        await _safeCancel(conn);
        return GreetdAuthResult(
          success: false,
          errorMessage: lastError ?? resp.description ?? 'Authentication failed',
        );
      }

      final startResp = await conn.send({
        'type': 'start_session',
        'cmd': cmd,
        'env': env,
      });

      if (startResp.type == GreetdResponseType.success) {
        return GreetdAuthResult(success: true, infoMessage: lastInfo);
      }

      await _safeCancel(conn);
      return GreetdAuthResult(
        success: false,
        errorMessage: startResp.description ?? 'Failed to start session',
      );
    } catch (e) {
      if (conn != null) {
        await _safeCancel(conn);
      }
      return GreetdAuthResult(
        success: false,
        errorMessage: e.toString(),
      );
    } finally {
      await conn?.close();
    }
  }

  Future<void> _safeCancel(_GreetdConnection conn) async {
    try {
      await conn.send(const {'type': 'cancel_session'}).timeout(
        const Duration(seconds: 2),
      );
    } catch (_) {}
  }
}

class _GreetdConnection {
  _GreetdConnection._(this._socket) {
    _sub = _socket.listen(
      _onData,
      onError: _onError,
      onDone: _onDone,
      cancelOnError: true,
    );
  }

  final Socket _socket;
  late final StreamSubscription<Uint8List> _sub;
  final BytesBuilder _buffer = BytesBuilder(copy: false);
  Completer<GreetdResponse>? _pending;
  bool _closed = false;

  static Future<_GreetdConnection> connect(String path) async {
    final socket = await Socket.connect(
      InternetAddress(path, type: InternetAddressType.unix),
      0,
      timeout: const Duration(seconds: 5),
    );
    return _GreetdConnection._(socket);
  }

  Future<GreetdResponse> send(Map<String, dynamic> payload) async {
    if (_closed) {
      throw StateError('greetd socket is closed');
    }
    final jsonBytes = utf8.encode(jsonEncode(payload));
    final header = ByteData(4)..setUint32(0, jsonBytes.length, Endian.host);

    final completer = Completer<GreetdResponse>();
    _pending = completer;

    _socket.add(header.buffer.asUint8List());
    _socket.add(jsonBytes);
    await _socket.flush();

    return completer.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        if (_pending == completer) _pending = null;
        throw TimeoutException('Timed out waiting for greetd response');
      },
    );
  }

  void _onData(Uint8List chunk) {
    _buffer.add(chunk);
    _tryConsume();
  }

  void _tryConsume() {
    final bytes = _buffer.toBytes();
    if (bytes.length < 4) return;
    final bd = ByteData.sublistView(bytes);
    final len = bd.getUint32(0, Endian.host);
    if (len > 1024 * 1024) {
      _failPending(FormatException('Oversized greetd frame: $len bytes'));
      return;
    }
    if (bytes.length < 4 + len) return;

    final body = bytes.sublist(4, 4 + len);
    final remainder = bytes.sublist(4 + len);
    _buffer.clear();
    if (remainder.isNotEmpty) {
      _buffer.add(remainder);
    }

    try {
      final decoded = jsonDecode(utf8.decode(body));
      if (decoded is Map<String, dynamic>) {
        final completer = _pending;
        _pending = null;
        completer?.complete(GreetdResponse.fromJson(decoded));
      } else {
        _failPending(const FormatException('Invalid JSON object from greetd'));
      }
    } catch (e) {
      _failPending(e);
    }
  }

  void _onError(Object error) {
    _closed = true;
    _failPending(error);
  }

  void _onDone() {
    _closed = true;
    _failPending(StateError('greetd socket closed unexpectedly'));
  }

  void _failPending(Object error) {
    final completer = _pending;
    _pending = null;
    if (completer != null && !completer.isCompleted) {
      completer.completeError(error);
    }
  }

  Future<void> close() async {
    _closed = true;
    await _sub.cancel();
    try {
      await _socket.close();
    } catch (_) {}
  }
}
