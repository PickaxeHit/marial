import 'package:dbus/dbus.dart';

/// Shared D-Bus connection hub for the Marial process.
///
/// Consolidates all services onto at most one Session bus connection and one
/// System bus connection instead of opening a separate socket per service.
///
/// Borrowed clients MUST NOT be closed by individual services; unregister
/// exported [DBusObject]s, release well-known names, and cancel signal
/// subscriptions in service `dispose()`, and let [MarialDbusHub.dispose]
/// close the shared connections on full process shutdown.
class MarialDbusHub {
  MarialDbusHub._();

  static DBusClient? _session;
  static DBusClient? _system;

  /// Shared Session D-Bus client (lazily connected).
  static DBusClient get session => _session ??= DBusClient.session();

  /// Shared System D-Bus client (lazily connected).
  static DBusClient get system => _system ??= DBusClient.system();

  /// Close shared connections on process shutdown or test teardown.
  static Future<void> dispose() async {
    final s = _session;
    final sys = _system;
    _session = null;
    _system = null;
    await Future.wait([
      if (s != null) s.close().catchError((_) {}),
      if (sys != null) sys.close().catchError((_) {}),
    ]);
  }
}
