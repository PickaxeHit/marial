import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../services/appearance_service.dart';
import '../../services/greetd_service.dart';
import '../../services/greeter_discovery_service.dart';
import '../../services/host_window_service.dart';
import '../theme/marial_theme.dart';
import 'greeter_panel.dart';

/// Standalone root widget for `marial --greeter` (greetd Wayland frontend).
/// Runs without desktop shell services (bar, dock, tray, notifications, niri IPC)
/// and exits cleanly once `greetd` accepts `start_session`.
class MarialGreeterRoot extends StatefulWidget {
  const MarialGreeterRoot({super.key});

  @override
  State<MarialGreeterRoot> createState() => _MarialGreeterRootState();
}

class _MarialGreeterRootState extends State<MarialGreeterRoot>
    with WidgetsBindingObserver {
  final HostWindowService _windowService = HostWindowService();
  final GreetdService _greetd = GreetdService();
  final GreeterDiscoveryService _discovery = GreeterDiscoveryService();
  final MarialLocaleController _localeController = MarialLocaleController();

  List<GreeterUser> _users = const [];
  GreeterUser? _selectedUser;
  bool _customUsernameMode = false;
  List<GreeterSession> _sessions = const [];
  GreeterSession? _selectedSession;
  AppearanceConfig _systemAppearance = const AppearanceConfig();
  GreeterSystemStatus _status = const GreeterSystemStatus();
  Timer? _statusTimer;

  late ThemeData _darkTheme;
  int _cachedSeedValue = 0;

  AppearanceConfig get _activeAppearance =>
      (!_customUsernameMode ? _selectedUser?.appearance : null) ??
      _systemAppearance;

  void _syncTheme(Color seedColor) {
    final val = seedColor.toARGB32();
    if (val == _cachedSeedValue) return;
    _cachedSeedValue = val;
    _darkTheme = MarialTheme.build(
      brightness: Brightness.dark,
      seedColor: seedColor,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncTheme(_systemAppearance.effectiveSeedColor);
    _localeController.addListener(_onLocaleChanged);
    unawaited(_bootstrap());
    _statusTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => unawaited(_refreshStatus()),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _statusTimer?.cancel();
    _localeController.removeListener(_onLocaleChanged);
    _localeController.dispose();
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    _localeController.handleSystemLocalesChanged();
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _bootstrap() async {
    await _localeController.start();
    final results = await Future.wait([
      _discovery.discoverUsers(),
      _discovery.discoverSessions(),
      _discovery.loadSavedState(),
      _discovery.loadSystemAppearance(),
      _discovery.readSystemStatus(),
    ]);
    if (!mounted) return;

    final users = results[0] as List<GreeterUser>;
    final sessions = results[1] as List<GreeterSession>;
    final saved = results[2] as GreeterSavedState;
    final sysAppearance = results[3] as AppearanceConfig?;
    final status = results[4] as GreeterSystemStatus;

    GreeterUser? initialUser;
    if (users.isNotEmpty) {
      initialUser = users
              .where((u) => u.username == saved.lastUsername)
              .firstOrNull ??
          users.first;
    }

    GreeterSession? initialSession;
    if (sessions.isNotEmpty) {
      initialSession = sessions
              .where((s) => s.id == saved.lastSessionId)
              .firstOrNull ??
          sessions.first;
    }

    setState(() {
      _users = users;
      _selectedUser = initialUser;
      _customUsernameMode = users.isEmpty;
      _sessions = sessions;
      _selectedSession = initialSession;
      if (sysAppearance != null) _systemAppearance = sysAppearance;
      _status = status;
      _syncTheme(_activeAppearance.effectiveSeedColor);
    });
  }

  Future<void> _refreshStatus() async {
    final next = await _discovery.readSystemStatus();
    if (!mounted) return;
    if (next.batteryPercent != _status.batteryPercent ||
        next.batteryCharging != _status.batteryCharging ||
        next.hasBattery != _status.hasBattery ||
        next.networkConnected != _status.networkConnected) {
      setState(() => _status = next);
    }
  }

  void _selectUser(GreeterUser user) {
    setState(() {
      _customUsernameMode = false;
      _selectedUser = user;
      _syncTheme(_activeAppearance.effectiveSeedColor);
    });
  }

  void _enterCustomUserMode() {
    setState(() {
      _customUsernameMode = true;
      _syncTheme(_activeAppearance.effectiveSeedColor);
    });
  }

  void _selectSession(GreeterSession session) {
    setState(() => _selectedSession = session);
  }

  List<String> _wrapWithDbusSession(List<String> cmd) {
    if (cmd.isEmpty) return cmd;
    final first = cmd.first;
    if (first == 'dbus-run-session' || first.endsWith('/dbus-run-session')) {
      return cmd;
    }
    if (Directory('/run/systemd/system').existsSync()) {
      return cmd;
    }
    const dbusRunSession = '/usr/bin/dbus-run-session';
    if (File(dbusRunSession).existsSync()) {
      return [dbusRunSession, '--', ...cmd];
    }
    return cmd;
  }

  Future<GreetdAuthResult> _handleSubmitLogin(
    String username,
    String password,
  ) async {
    final session = _selectedSession;
    final rawCmd = session?.cmd ?? const ['/usr/bin/niri', '--session'];
    final cmd = _wrapWithDbusSession(rawCmd);
    final env = session?.buildEnv() ?? const ['XDG_SESSION_TYPE=wayland'];

    final result = await _greetd.authenticateAndStart(
      username: username,
      password: password,
      cmd: cmd,
      env: env,
    );
    if (result.success) {
      await _discovery.saveState(
        username: username,
        sessionId: session?.id ?? '',
      );
    }
    return result;
  }

  Future<void> _exitGreeter() async {
    await _windowService.requestClose(viewId: 0);
    // Fallback in case the host loop hasn't exited yet.
    Timer(const Duration(milliseconds: 250), () => exit(0));
  }

  @override
  Widget build(BuildContext context) {
    final appearance = _activeAppearance;
    _syncTheme(appearance.effectiveSeedColor);

    return View(
      view: ui.PlatformDispatcher.instance.views.first,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _darkTheme,
        darkTheme: _darkTheme,
        themeMode: ThemeMode.dark,
        locale: _localeController.locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        onGenerateTitle: (ctx) => AppLocalizations.of(ctx).greeterTitle,
        home: GreeterPanel(
          users: _users,
          selectedUser: _selectedUser,
          customUsernameMode: _customUsernameMode,
          sessions: _sessions,
          selectedSession: _selectedSession,
          appearance: appearance,
          brightness: Brightness.dark,
          status: _status,
          isPreview: !_greetd.isAvailable,
          onSelectUser: _selectUser,
          onEnterCustomUserMode: _enterCustomUserMode,
          onSelectSession: _selectSession,
          onSubmitLogin: _handleSubmitLogin,
          onLoginSuccessExit: _exitGreeter,
          onPowerAction: _discovery.performPowerAction,
          onExitPreview: () => unawaited(_exitGreeter()),
        ),
      ),
    );
  }
}
