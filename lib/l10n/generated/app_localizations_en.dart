// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get launcherCategoryRecent => 'Recent';

  @override
  String get launcherCategoryAll => 'All';

  @override
  String get launcherCategoryOffice => 'Office';

  @override
  String get launcherCategoryGame => 'Games';

  @override
  String get launcherCategoryNetwork => 'Internet';

  @override
  String get launcherCategoryAudioVideo => 'Media';

  @override
  String get launcherCategoryGraphics => 'Graphics';

  @override
  String get launcherCategoryDevelopment => 'Develop';

  @override
  String get launcherCategoryEducation => 'Education';

  @override
  String get launcherCategoryScience => 'Science';

  @override
  String get launcherCategoryHealth => 'Health';

  @override
  String get launcherCategoryAndroid => 'Android';

  @override
  String get launcherCategorySettings => 'Settings';

  @override
  String get launcherCategorySystem => 'System';

  @override
  String get launcherCategoryUtility => 'Utilities';

  @override
  String launcherSearchHint(String category) {
    return 'Search in $category…';
  }

  @override
  String get launcherNoMatches => 'No matching apps on this page';

  @override
  String get launcherLoading => 'Loading apps...';

  @override
  String get launcherEmptyRecent => 'No recently opened apps';

  @override
  String get launcherEmptyCategory => 'No apps in this category';

  @override
  String get pagerEmptyWorkspace => 'Empty';

  @override
  String get pagerWindowFallback => 'Window';

  @override
  String get trayHideInTray => 'Hide in tray';

  @override
  String get trayShowInBar => 'Show in bar';

  @override
  String get trayStatusAttention => 'Needs Attention';

  @override
  String get trayStatusPassive => 'Background';

  @override
  String get trayStatusActive => 'Active';

  @override
  String get hudMute => 'Mute';

  @override
  String get hudRotateScreen => 'Rotate screen';

  @override
  String get vkbTextEditTitle => 'Text Edit';

  @override
  String get vkbCompactChip => 'Compact';

  @override
  String get vkbReset => 'Reset';

  @override
  String get vkbWordSep => '\'Sep';

  @override
  String get vkbSpacePinyin => 'Pinyin';

  @override
  String get vkbSpaceEnglish => 'QWERTY';

  @override
  String get vkbSpaceTklEnglish => 'Space';

  @override
  String get vkbSelect => 'Select';

  @override
  String get vkbSelectAll => 'All';

  @override
  String get vkbCopy => 'Copy';

  @override
  String get vkbPaste => 'Paste';

  @override
  String get vkbReturn => 'Back';

  @override
  String get vkbLangToggle => 'Zh/En';

  @override
  String get qsTileInternet => 'Internet';

  @override
  String get qsTileBluetooth => 'Bluetooth';

  @override
  String get qsTileDnd => 'Do Not Disturb';

  @override
  String get qsTileDarkTheme => 'Dark Theme';

  @override
  String get qsTileAutoRotate => 'Auto-Rotate';

  @override
  String get qsTileNightLight => 'Night Light';

  @override
  String get qsTileBattery => 'Battery';

  @override
  String get qsTileAudio => 'Audio';

  @override
  String get qsNotConnected => 'Not connected';

  @override
  String get qsConnected => 'Connected';

  @override
  String get qsDisconnected => 'Disconnected';

  @override
  String qsConnectedExtra(int count) {
    return 'Connected · +$count';
  }

  @override
  String qsBluetoothDevicesCount(int count) {
    return '$count devices';
  }

  @override
  String qsBatteryPercentTitle(int percent) {
    return 'Battery · $percent%';
  }

  @override
  String get qsOff => 'Off';

  @override
  String get qsScanning => 'Scanning...';

  @override
  String get qsEditEmptyHint => 'Tap + below to add tiles';

  @override
  String get qsEditTitle => 'Edit tiles';

  @override
  String get qsEditRemove => 'Remove';

  @override
  String get qsEditHint => 'Tap to select & resize · Long-press to drag';

  @override
  String get qsEditReleaseToHide => 'Release to hide tile';

  @override
  String get qsEditHiddenTiles => 'Hidden tiles';

  @override
  String get qsEditHiddenEmptyHint => 'Drag tiles here or tap Remove to hide';

  @override
  String get qsResetAutoCurve => 'Reset Auto Curve';

  @override
  String get qsResetAutoCurveSub => 'Restore default brightness curve';

  @override
  String get qsLightBuiltIn => 'Built-in Display';

  @override
  String get qsLightExternal => 'External Monitor';

  @override
  String get qsLightFlashlight => 'Flashlight';

  @override
  String get qsLightKeyboard => 'Keyboard Backlight';

  @override
  String qsLightAutoPct(int percent) {
    return 'Auto · $percent%';
  }

  @override
  String qsLightInternalPct(int percent) {
    return 'Internal · $percent%';
  }

  @override
  String qsLightExternalPct(int percent) {
    return 'USB-C Display · $percent%';
  }

  @override
  String get qsLightTorchOff => 'Torch · Off';

  @override
  String qsLightTorchPct(int percent) {
    return 'Torch · $percent%';
  }

  @override
  String qsLightBacklightPct(int percent) {
    return 'Backlight · $percent%';
  }

  @override
  String get qsPowerOff => 'Power Off';

  @override
  String get qsPowerOffSub => 'Shut down device';

  @override
  String get qsReboot => 'Reboot';

  @override
  String get qsRebootSub => 'Restart system';

  @override
  String get qsSuspend => 'Suspend';

  @override
  String get qsSuspendSub => 'Sleep & save power';

  @override
  String get qsLock => 'Lock';

  @override
  String get qsLockSub => 'Lock current session';

  @override
  String get qsLogOut => 'Log Out';

  @override
  String get qsLogOutSub => 'End current session';

  @override
  String get qsPowerConfirm => 'Tap again to confirm';

  @override
  String get settingsEditDevice => 'Edit';

  @override
  String get settingsWifiAutoConnect => 'Auto-connect';

  @override
  String get settingsWifiPriority => 'Priority';

  @override
  String get settingsWifiIpMode => 'IPv4 settings';

  @override
  String get settingsWifiIpDhcp => 'Automatic (DHCP)';

  @override
  String get settingsWifiIpManual => 'Manual';

  @override
  String get settingsWifiIpAddress =>
      'IPv4 address / prefix (e.g. 192.168.1.50/24)';

  @override
  String get settingsWifiNewPassword => 'New password (leave empty to keep)';

  @override
  String get settingsBtAlias => 'Device name';

  @override
  String get settingsBtTrusted => 'Trusted device';

  @override
  String get settingsBtBlocked => 'Block device';

  @override
  String get settingsBtAudioProfile => 'Audio profile';

  @override
  String get settingsActionSave => 'Save';

  @override
  String get settingsSystemIme => 'Input method';

  @override
  String get settingsSystemImeSub => 'Manage fcitx5 input methods and layouts';

  @override
  String get settingsImeEnabled => 'Input method active';

  @override
  String get settingsImeUnavailable => 'fcitx5 is not running';

  @override
  String get settingsImeReload => 'Reload fcitx5 configuration';

  @override
  String get settingsImeActiveGroup => 'Active input methods';

  @override
  String get settingsImeAddMethod => 'Add input method';

  @override
  String get settingsImeSearchHint => 'Search input methods or languages...';

  @override
  String get settingsImeLayoutOverride => 'Keyboard layout override';

  @override
  String get settingsImeLayoutHint =>
      'Leave empty for group default (e.g. us, dvorak)';

  @override
  String get settingsImeGlobalConfig => 'Global fcitx5 settings';

  @override
  String get settingsImeGlobalConfigSub =>
      'Shortcuts, page size, sharing & preedit';

  @override
  String get settingsImePopupSection => 'Physical keyboard candidate popup';

  @override
  String get settingsImePopupEnabled => 'Cursor-following candidate bar';

  @override
  String get settingsImePopupEnabledSub =>
      'Show native Wayland popup near cursor when VKB is closed';

  @override
  String get settingsImePopupDirection => 'Candidate layout';

  @override
  String get settingsImePopupHorizontal => 'Horizontal';

  @override
  String get settingsImePopupVertical => 'Vertical';

  @override
  String get settingsImePageSize => 'Candidates per page';

  @override
  String get settingsImeAddons => 'Addons & extensions';

  @override
  String get settingsImeConfigure => 'Configure';

  @override
  String get settingsShortcutCapture => 'Record';

  @override
  String get settingsShortcutUnset => 'Not set';

  @override
  String get settingsShortcutPressHint => 'Press desired key combination...';

  @override
  String get settingsShortcutCapturedHint =>
      'Key released — confirm or record again';

  @override
  String get settingsShortcutRetry => 'Re-record';

  @override
  String get settingsShortcutConfirm => 'Confirm';

  @override
  String get settingsCatWallpaper => 'Wallpaper & style';

  @override
  String get settingsCatWallpaperSub => 'Wallpapers & colors';

  @override
  String get settingsWallpaperColorSection => 'Theme color';

  @override
  String get settingsWallpaperColorDynamic => 'Wallpaper colors';

  @override
  String get settingsWallpaperColorFixed => 'Basic colors';

  @override
  String get settingsWallpaperPresetsSection => 'Preset wallpapers';

  @override
  String get settingsWallpaperCustomSection => 'Local wallpapers';

  @override
  String get settingsWallpaperCustomPath => 'Local image path';

  @override
  String get settingsWallpaperApply => 'Apply';

  @override
  String get settingsWallpaperResetPreset => 'Use preset wallpaper';

  @override
  String get settingsWallpaperFileMissing => 'File not found';

  @override
  String get notifCenterTitle => 'Notifications';

  @override
  String get notifClearAll => 'Clear all';

  @override
  String get notifEmpty => 'No notifications';

  @override
  String get notifJustNow => 'Just now';

  @override
  String notifMinutesAgo(int count) {
    return '${count}m ago';
  }

  @override
  String notifHoursAgo(int count) {
    return '${count}h ago';
  }

  @override
  String get calendarToday => 'Today';

  @override
  String calendarDaysFromNow(int count) {
    return 'In ${count}d';
  }

  @override
  String calendarDaysAgo(int count) {
    return '${count}d ago';
  }

  @override
  String get lockSwipeUpHint => 'Swipe up to unlock';

  @override
  String get settingsTimeTitle => 'Date & time';

  @override
  String get settingsTimeSub => 'Timezone, NTP auto-sync & clock';

  @override
  String get settingsTimeAutoNtp => 'Set time automatically (NTP)';

  @override
  String get settingsTimeAutoNtpSub => 'Sync system clock via network';

  @override
  String get settingsTimeNtpSynced => 'NTP synced';

  @override
  String get settingsTimeNtpSyncing => 'NTP enabled';

  @override
  String get settingsTimeManual => 'Manual';

  @override
  String get settingsTimeTimezone => 'Time zone';

  @override
  String get settingsTimeSetDate => 'Set date';

  @override
  String get settingsTimeSetTime => 'Set time';

  @override
  String get settingsTimeUse24Hour => 'Use 24-hour format';

  @override
  String get settingsTimeMapHint => 'Tap map or search below';

  @override
  String get settingsTimeRegion => 'Region';

  @override
  String get settingsTimeZoneCity => 'Zone';

  @override
  String get lockTapToUnlock => 'Tap to unlock';

  @override
  String get lockPasswordHint => 'Enter password';

  @override
  String get lockPwEmpty => 'Please enter your password';

  @override
  String get lockPwWrong => 'Incorrect password, try again';

  @override
  String get lockSwitchUser => 'Switch user';

  @override
  String get lockSwitchUserFailed => 'Unable to switch to display manager';

  @override
  String get lockSoftKeyboard => 'On-screen keyboard';

  @override
  String get settingsLockProfileTitle => 'Lock screen';

  @override
  String get settingsLockProfileSub => 'Unlock password & lock screen security';

  @override
  String get settingsLockSecuritySection => 'Lock screen security';

  @override
  String get settingsLockRequirePassword => 'Require password to unlock';

  @override
  String get settingsLockRequirePasswordOnSub =>
      'Tap lock screen and enter Linux password';

  @override
  String get settingsLockRequirePasswordOffSub => 'Swipe up directly to unlock';

  @override
  String get settingsLockDisplayName => 'Display name';

  @override
  String get settingsLockSaved => 'Saved';

  @override
  String get settingsLockAvatarSection => 'Avatar';

  @override
  String get settingsLockAvatarPath => 'Local image path';

  @override
  String get settingsLockAvatarClear => 'Use initial';

  @override
  String get qsAudioOutputs => 'Output Devices';

  @override
  String get qsAudioInputs => 'Input Devices';

  @override
  String get audioTransportBluetooth => 'Bluetooth';

  @override
  String get audioTransportUsb => 'USB';

  @override
  String get audioTransportBuiltIn => 'Built-in';

  @override
  String get audioDirInput => 'Input';

  @override
  String get audioDirOutput => 'Output';

  @override
  String get qsTooltipDisconnect => 'Disconnect';

  @override
  String get qsTooltipHideDetails => 'Hide details';

  @override
  String get qsTooltipDetails => 'Details';

  @override
  String get qsTooltipScan => 'Scan';

  @override
  String get qsActionForget => 'Forget';

  @override
  String get qsWifiTurnOnHint => 'Turn on Wi-Fi to scan networks';

  @override
  String get qsBtTurnOnHint => 'Turn on Bluetooth to discover devices';

  @override
  String get qsWifiScanning => 'Scanning for networks...';

  @override
  String get qsBtScanning => 'Scanning for nearby devices...';

  @override
  String get qsWifiNoneFound => 'No other networks found';

  @override
  String get qsBtNoneFound => 'No nearby devices found';

  @override
  String get qsWifiPasswordHint => 'Password';

  @override
  String get qsActionCancel => 'Cancel';

  @override
  String get qsActionConnect => 'Connect';

  @override
  String qsBtEnterPasskeyOn(String device) {
    return 'Enter passkey on $device';
  }

  @override
  String qsBtEnterPinFor(String device) {
    return 'Enter PIN for $device';
  }

  @override
  String qsBtPairWithConfirm(String device) {
    return 'Pair with $device?';
  }

  @override
  String get qsBtPasskeyHint => '6-digit passkey';

  @override
  String get qsBtPinHint => 'PIN code';

  @override
  String get qsActionDismiss => 'Dismiss';

  @override
  String get qsActionPair => 'Pair';

  @override
  String get qsStatusPairing => 'Pairing...';

  @override
  String get qsStatusConnecting => 'Connecting...';

  @override
  String get batteryProfilePowerSaver => 'Power Saver';

  @override
  String get batteryProfilePerformance => 'Performance';

  @override
  String get batteryProfileBalanced => 'Balanced';

  @override
  String get batteryNoneDetected => 'No battery detected';

  @override
  String get batteryPowerMode => 'Power Mode';

  @override
  String get batteryNoDevices => 'No power devices';

  @override
  String batteryHealth(int percent) {
    return 'Health $percent%';
  }

  @override
  String batteryCycles(int count) {
    return '$count cycles';
  }

  @override
  String get batteryCharging => 'Charging';

  @override
  String batteryChargingEta(String duration) {
    return 'Charging · $duration to full';
  }

  @override
  String get batteryDischarging => 'Discharging';

  @override
  String batteryDischargingEta(String duration) {
    return 'Discharging · $duration left';
  }

  @override
  String get batteryFullyCharged => 'Fully charged';

  @override
  String get batteryPendingCharge => 'Plugged in · Not charging';

  @override
  String get batteryPendingDischarge => 'On battery';

  @override
  String get batteryEmpty => 'Empty';

  @override
  String batteryDurationHoursMins(int hours, int minutes) {
    return '${hours}h ${minutes}m';
  }

  @override
  String batteryDurationHours(int hours) {
    return '${hours}h';
  }

  @override
  String batteryDurationMins(int minutes) {
    return '${minutes}m';
  }

  @override
  String get batteryWirelessCharger => 'Wireless Charger';

  @override
  String get batteryUsbCPower => 'USB-C Power';

  @override
  String get batteryMainBattery => 'Main Battery';

  @override
  String get batteryStylus => 'Stylus';

  @override
  String get btKindAudio => 'Audio';

  @override
  String get btKindMouse => 'Mouse';

  @override
  String get btKindKeyboard => 'Keyboard';

  @override
  String get btKindStylus => 'Stylus';

  @override
  String get btKindPhone => 'Phone';

  @override
  String get btKindController => 'Controller';

  @override
  String get btKindInput => 'Input';

  @override
  String get btKindOther => 'Bluetooth';

  @override
  String get btStatusConnected => 'Connected';

  @override
  String get btStatusPaired => 'Paired';

  @override
  String get btStatusAvailable => 'Available';

  @override
  String get btDetailAddress => 'Address';

  @override
  String get btDetailType => 'Type';

  @override
  String get btDetailBattery => 'Battery';

  @override
  String get btDetailStatus => 'Status';

  @override
  String btErrPairingCancelled(String name) {
    return 'Pairing cancelled for $name';
  }

  @override
  String btErrPairingFailed(String name) {
    return 'Pairing failed for $name';
  }

  @override
  String btErrTimeout(String name) {
    return 'Connection timed out for $name';
  }

  @override
  String btErrConnectFailed(String name) {
    return 'Could not connect to $name';
  }

  @override
  String netEthernetName(String iface) {
    return 'Ethernet ($iface)';
  }

  @override
  String get netWiredConnected => 'Wired · Connected';

  @override
  String netWiredIface(String iface) {
    return 'Wired · $iface';
  }

  @override
  String get netDetailIp => 'IP Address';

  @override
  String get netDetailInterface => 'Interface';

  @override
  String get netDetailGateway => 'Gateway';

  @override
  String get netDetailBandLink => 'Band / Link';

  @override
  String get netDetailBand => 'Band';

  @override
  String get netDetailSecurity => 'Security';

  @override
  String get netSignalExcellent => 'Excellent';

  @override
  String get netSignalGood => 'Good';

  @override
  String get netSignalWeak => 'Weak';

  @override
  String get netSaved => 'Saved';

  @override
  String get netSecurityOpen => 'Open';

  @override
  String get netSecurityEnterprise => 'WPA2-Enterprise';

  @override
  String get netErrEnterprise =>
      'Enterprise (802.1X) networks require manual setup';

  @override
  String netErrPassword(String ssid) {
    return 'Failed to connect to $ssid (check password)';
  }

  @override
  String netErrPermission(String ssid) {
    return 'Permission denied for $ssid';
  }

  @override
  String netErrConnectFailed(String ssid) {
    return 'Could not connect to $ssid';
  }

  @override
  String netErrHandshakePmf(String ssid) {
    return 'Authentication/handshake failed for $ssid (reason 7/8 - check password or router PMF)';
  }

  @override
  String netErrIpConfig(String ssid, int reason) {
    return 'IP configuration failed for $ssid (reason $reason)';
  }

  @override
  String netErrAuthFailed(String ssid) {
    return 'Authentication failed for $ssid (reason 7 - check password)';
  }

  @override
  String netErrDisconnectedByAp(String ssid) {
    return 'Disconnected by AP for $ssid (reason 8)';
  }

  @override
  String netErrSupplicant(String ssid, int reason) {
    return 'Wi-Fi handshake/supplicant failed for $ssid (reason $reason)';
  }

  @override
  String netErrAuthTimeout(String ssid) {
    return 'Authentication timed out for $ssid (reason 11)';
  }

  @override
  String netErrApNotFound(String ssid) {
    return 'Access point $ssid not found (reason 53)';
  }

  @override
  String netErrFailedReason(String ssid, int reason) {
    return 'Failed to connect to $ssid (reason $reason)';
  }

  @override
  String get clipboardTitle => 'Clipboard';

  @override
  String get clipboardSearchHint => 'Search...';

  @override
  String get clipboardAll => 'All';

  @override
  String get clipboardPinned => 'Pinned';

  @override
  String get clipboardClearUnpinned => 'Clear';

  @override
  String get clipboardEmpty => 'Clipboard history is empty';

  @override
  String get clipboardNoMatches => 'No matching clipboard entries';

  @override
  String get clipboardUnavailable =>
      'Wayland data-control protocol unavailable';

  @override
  String get clipboardPasteTooltip => 'Paste';

  @override
  String get clipboardCopyTooltip => 'Copy';

  @override
  String get clipboardEditTooltip => 'Edit';

  @override
  String get clipboardEditHint => 'Edit clipboard text...';

  @override
  String get clipboardSave => 'Save';

  @override
  String get clipboardCancel => 'Cancel';

  @override
  String get clipboardAutoPasteHint => 'Keyboard open: tap to auto-paste';

  @override
  String get clipboardPinTooltip => 'Pin';

  @override
  String get clipboardUnpinTooltip => 'Unpin';

  @override
  String get clipboardDeleteTooltip => 'Delete';

  @override
  String clipboardImageLabel(String size) {
    return 'Image · $size';
  }

  @override
  String clipboardCharsCount(int count) {
    return '$count chars';
  }

  @override
  String get qsTileProxy => 'System Proxy';

  @override
  String get qsProxyOff => 'Off';

  @override
  String get qsProxyManual => 'Manual';

  @override
  String get qsProxyAuto => 'Auto (PAC)';

  @override
  String get qsProxyMode => 'Proxy Mode';

  @override
  String get qsProxyUseSame => 'Use HTTP proxy for HTTPS & SOCKS';

  @override
  String get qsProxyHttp => 'HTTP';

  @override
  String get qsProxyHttps => 'HTTPS';

  @override
  String get qsProxySocks => 'SOCKS';

  @override
  String get qsProxyHost => 'Host';

  @override
  String get qsProxyPort => 'Port';

  @override
  String get qsProxyPacUrl => 'PAC Script URL';

  @override
  String get qsProxyIgnoreHosts => 'Bypass Hosts';

  @override
  String get qsProxyApply => 'Apply';

  @override
  String get qsProxyNotConfigured =>
      'Switch to Manual or Auto to configure a proxy';

  @override
  String get qsProxyProtocolGsettings => 'GSettings';

  @override
  String get qsProxyProtocolKde => 'KDE KIO';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSearchHint => 'Search settings';

  @override
  String get settingsNoSearchResults => 'No matching settings found';

  @override
  String get settingsCatNetwork => 'Network & internet';

  @override
  String get settingsCatNetworkSub => 'WLAN, system proxy, Ethernet';

  @override
  String get settingsCatBluetooth => 'Connected devices';

  @override
  String get settingsCatBluetoothSub => 'Bluetooth, pairing';

  @override
  String get settingsCatApps => 'Apps';

  @override
  String get settingsCatAppsSub => 'Installed apps, default browser';

  @override
  String get settingsCatSound => 'Sound';

  @override
  String get settingsCatSoundSub =>
      'Volume, output & input devices, system sounds';

  @override
  String get settingsCatModes => 'Notifications & DND';

  @override
  String get settingsCatModesSub => 'Do Not Disturb, test notification';

  @override
  String get settingsCatDisplay => 'Display';

  @override
  String get settingsCatDisplaySub =>
      'Brightness, dark theme, refresh rate, scale';

  @override
  String get settingsCatStorage => 'Storage';

  @override
  String get settingsCatStorageSub => 'Partitions, clipboard database';

  @override
  String get settingsCatBattery => 'Battery';

  @override
  String get settingsCatBatterySub =>
      'Power profile, charging & attached devices';

  @override
  String get settingsCatSystem => 'System';

  @override
  String get settingsCatSystemSub => 'Language, power button, date & time';

  @override
  String get settingsCatAbout => 'About device';

  @override
  String get settingsCatAboutSub => 'Model, kernel, hardware & compositor';

  @override
  String get settingsNetworkWifi => 'WLAN';

  @override
  String get settingsNetworkWifiSub => 'Enable or disable wireless networking';

  @override
  String get settingsNetworkScan => 'Scan';

  @override
  String get settingsNetworkConnected => 'Connected';

  @override
  String get settingsNetworkAvailable => 'Available networks';

  @override
  String get settingsNetworkEmpty => 'No networks discovered';

  @override
  String get settingsNetworkDisconnect => 'Disconnect';

  @override
  String get settingsNetworkForget => 'Forget';

  @override
  String get settingsNetworkPasswordHint => 'Enter Wi-Fi password';

  @override
  String get settingsNetworkConnect => 'Connect';

  @override
  String get settingsProxySection => 'System Proxy';

  @override
  String get settingsProxySaved => 'Proxy settings applied';

  @override
  String get settingsProxyProtocols => 'Synced Targets';

  @override
  String get settingsBtToggleSub => 'Enable Bluetooth and connect peripherals';

  @override
  String get settingsBtScan => 'Scan';

  @override
  String get settingsBtStopScan => 'Stop scan';

  @override
  String get settingsBtConnectedGroup => 'Active devices';

  @override
  String get settingsBtPairedGroup => 'Saved devices';

  @override
  String get settingsBtAvailableGroup => 'Available devices';

  @override
  String get settingsBtEmpty => 'No Bluetooth devices nearby';

  @override
  String get settingsBtPairAccept => 'Accept';

  @override
  String get settingsBtPairReject => 'Reject';

  @override
  String get settingsBtPairSubmit => 'Pair';

  @override
  String get settingsBtPinHint => 'Enter PIN / Passkey';

  @override
  String get settingsAppsDefaultBrowser => 'Default browser';

  @override
  String get settingsAppsDefaultBrowserNone => 'Not set';

  @override
  String get settingsAppsInstalled => 'Installed applications';

  @override
  String settingsAppsCount(int count) {
    return '$count apps';
  }

  @override
  String get settingsAppsFilterHint => 'Filter apps...';

  @override
  String get settingsAppsLaunch => 'Launch';

  @override
  String get settingsSoundMaster => 'Master volume';

  @override
  String get settingsSoundFeedback => 'System sounds';

  @override
  String get settingsSoundEventSounds => 'Play UI event sounds';

  @override
  String get settingsSoundTheme => 'Sound theme';

  @override
  String get settingsSoundTest => 'Test';

  @override
  String get settingsModesDndDesc =>
      'Silence incoming notification banners and alerts across desktop.';

  @override
  String get settingsDisplayBrightness => 'Brightness';

  @override
  String get settingsDisplayAutoBrightness => 'Adaptive brightness';

  @override
  String get settingsDisplayAutoBrightnessSub =>
      'Adjust brightness automatically from ambient light sensor';

  @override
  String get settingsDisplayResetCurve => 'Reset adaptive curve';

  @override
  String get settingsDisplayDarkTheme => 'Dark theme';

  @override
  String get settingsDisplayDarkThemeSub =>
      'Syncs across Marial Shell and GTK/GNOME apps';

  @override
  String get settingsDisplayNightLight => 'Night Light';

  @override
  String get settingsDisplayNightLightSub =>
      'Tint display warmer (4200K) to reduce blue light';

  @override
  String get settingsDisplayAutoRotate => 'Auto-rotate screen';

  @override
  String get settingsDisplayAutoRotateSub => 'Follow tablet orientation sensor';

  @override
  String get settingsDisplayOrientation => 'Screen orientation';

  @override
  String get settingsDisplayOrientNormal => '0°';

  @override
  String get settingsDisplayOrient90 => '90°';

  @override
  String get settingsDisplayOrient180 => '180°';

  @override
  String get settingsDisplayOrient270 => '270°';

  @override
  String get settingsDisplayRefreshRate => 'Refresh rate';

  @override
  String get settingsDisplayScale => 'Display scale';

  @override
  String get settingsDisplayUnavailable =>
      'Compositor output metadata unavailable';

  @override
  String settingsStorageUsed(String used, String total) {
    return 'Used $used of $total';
  }

  @override
  String settingsStorageFree(String free) {
    return '$free free';
  }

  @override
  String get settingsStoragePartitions => 'Filesystems';

  @override
  String get settingsStorageClipboard => 'Clipboard database';

  @override
  String settingsStorageClipboardSub(String size) {
    return 'SQLite store size: $size';
  }

  @override
  String get settingsStorageClearClipboard => 'Clear unpinned';

  @override
  String get settingsStorageClipboardCleared =>
      'Cleared unpinned clipboard entries';

  @override
  String settingsBatteryLevel(int pct) {
    return '$pct%';
  }

  @override
  String get settingsBatteryPowerRate => 'Power draw';

  @override
  String get settingsBatteryTemp => 'Temperature';

  @override
  String get settingsBatteryHealth => 'Health';

  @override
  String get settingsBatteryProfile => 'Power mode';

  @override
  String get settingsBatteryChargeLimit => 'Charge limit';

  @override
  String get settingsBatteryChargeThresholds => 'Charge thresholds';

  @override
  String settingsBatteryChargeRangeSub(int start, int end) {
    return 'Start below $start%, stop at $end%';
  }

  @override
  String settingsBatteryChargeEndSub(int end) {
    return 'Stop charging at $end%';
  }

  @override
  String get settingsBatteryChargeApply => 'Apply';

  @override
  String get settingsBatteryChargeApplying => 'Applying…';

  @override
  String get settingsBatteryChargeReset => 'Reset';

  @override
  String get settingsBatteryChargeApplied => 'Charge thresholds updated';

  @override
  String get settingsBatteryChargeFailed => 'Failed to update thresholds';

  @override
  String get settingsBatteryScaleToLimit => 'Scale percentage to charge limit';

  @override
  String settingsBatteryScaleToLimitSub(int end) {
    return 'Map max threshold ($end%) to 100%';
  }

  @override
  String get settingsBatteryDevices => 'Attached batteries';

  @override
  String get settingsSystemLanguage => 'Language';

  @override
  String get settingsSystemLangSystem => 'Follow system';

  @override
  String get settingsSystemLangZh => '中文 (简体)';

  @override
  String get settingsSystemLangEn => 'English';

  @override
  String get settingsSystemPowerKey => 'Power button short press';

  @override
  String get settingsSystemPowerScreen => 'Toggle screen';

  @override
  String get settingsSystemPowerSuspend => 'Suspend';

  @override
  String get settingsSystemPowerLock => 'Lock';

  @override
  String get settingsSystemPowerMenu => 'Power menu';

  @override
  String get settingsSystemDateTime => 'Date & time';

  @override
  String get settingsSystemTimezone => 'Time zone';

  @override
  String get settingsAboutModel => 'Device model';

  @override
  String get settingsAboutOs => 'Operating system';

  @override
  String get settingsAboutKernel => 'Kernel';

  @override
  String get settingsAboutCpu => 'Processor';

  @override
  String get settingsAboutMemory => 'Memory';

  @override
  String get settingsAboutDisplayInfo => 'Primary display';

  @override
  String get settingsAboutDesktop => 'Desktop shell';

  @override
  String get settingsAboutHostname => 'Host name';

  @override
  String get settingsAboutUptime => 'Up time';

  @override
  String get settingsSystemInteraction => 'Input & gestures';

  @override
  String get settingsSystemInteractionSub =>
      'Manage mouse and touch input behavior';

  @override
  String get settingsInteractionMappingTitle => 'Unified cross-input mapping';

  @override
  String get settingsInteractionMapPrimary =>
      'Primary · Left click ↔ Touch tap';

  @override
  String get settingsInteractionMapSecondary =>
      'Secondary · Right click ↔ Touch long-press';

  @override
  String get settingsInteractionMapScroll =>
      'Scroll & scrub · Mouse wheel ↔ Touch swipe';

  @override
  String get settingsInteractionSectionSecondary => 'Secondary actions';

  @override
  String get settingsInteractionRightClick =>
      'Right-click triggers secondary action';

  @override
  String get settingsInteractionRightClickSub =>
      'Open menus, tile details, or settings via mouse right-click';

  @override
  String get settingsInteractionLongPress =>
      'Touch long-press triggers secondary action';

  @override
  String get settingsInteractionLongPressSub =>
      'Use touch/stylus hold as the equivalent of right-click';

  @override
  String get settingsInteractionLongPressDelay => 'Long-press delay';

  @override
  String get settingsInteractionDelayFast => 'Fast (300 ms)';

  @override
  String get settingsInteractionDelayDefault => 'Default (450 ms)';

  @override
  String get settingsInteractionDelaySlow => 'Long (650 ms)';

  @override
  String get settingsInteractionSectionWheel => 'Mouse wheel & touch drag';

  @override
  String get settingsInteractionWheelControls =>
      'Wheel adjusts sliders & workspace pager';

  @override
  String get settingsInteractionWheelControlsSub =>
      'Adjust brightness/volume sliders and switch workspaces via wheel';

  @override
  String get settingsInteractionWheelReverse => 'Reverse wheel direction';

  @override
  String get settingsInteractionWheelReverseSub =>
      'Invert wheel step direction on sliders and workspace strips';

  @override
  String get settingsInteractionWheelSensitivity => 'Slider wheel sensitivity';

  @override
  String get settingsInteractionSectionGestures => 'Touchscreen gestures';

  @override
  String get settingsInteractionEdgeBack => 'Left-edge swipe back';

  @override
  String get settingsInteractionEdgeBackSub =>
      'Swipe inward from left edge in narrow layouts to navigate back';

  @override
  String get settingsInteractionSectionVirtualKeyboard => 'Virtual keyboard';

  @override
  String get settingsInteractionVirtualKeyboard => 'Enable virtual keyboard';

  @override
  String get settingsInteractionVirtualKeyboardSub =>
      'Hide the top bar keyboard button and disable auto-popup when turned off';

  @override
  String get settingsInteractionReset => 'Reset to defaults';

  @override
  String get netDetailIpv4 => 'IPv4 Address';

  @override
  String get netDetailIpv6 => 'IPv6 Address';

  @override
  String get netDetailDns => 'DNS';

  @override
  String get netDetailMac => 'MAC Address';

  @override
  String get netDetailBssid => 'Router BSSID';

  @override
  String get netDetailSignal => 'Signal strength';

  @override
  String get netDetailLinkSpeed => 'Link speed';

  @override
  String get netDetailFrequency => 'Frequency';

  @override
  String netChannel(int channel) {
    return 'Ch $channel';
  }

  @override
  String get netGlanceTitle => 'Connection overview';

  @override
  String get netGlanceSignal => 'Signal';

  @override
  String get netGlanceSpeed => 'Speed';

  @override
  String get netGlanceBand => 'Band';

  @override
  String netCopiedValue(String label) {
    return 'Copied $label';
  }

  @override
  String get commonCancel => 'Cancel';

  @override
  String get polkitTitle => 'Administrator authentication required';

  @override
  String get polkitAuthenticate => 'Authenticate';

  @override
  String get polkitDetails => 'Details';

  @override
  String get settingsCatAccount => 'Account';

  @override
  String get settingsCatAccountSub => 'Avatar, display name and password';

  @override
  String get settingsAccountPickAvatar => 'Choose avatar';

  @override
  String get settingsAccountPickFile => 'Choose file';

  @override
  String get settingsAccountChangePassword => 'Change password';

  @override
  String get settingsAccountChangePasswordSub =>
      'Change current account password';

  @override
  String get settingsAccountNewPassword => 'New password';

  @override
  String get settingsAccountConfirmPassword => 'Confirm new password';

  @override
  String get settingsAccountPasswordMismatch => 'Passwords do not match';

  @override
  String get settingsAccountPasswordChanged => 'Password updated';

  @override
  String get settingsAccountPasswordChangeFailed => 'Could not update password';

  @override
  String get settingsAppsDefaultFileManager => 'Default file manager';

  @override
  String get greeterTitle => 'Sign in';

  @override
  String get greeterSignIn => 'Sign in';

  @override
  String get greeterSession => 'Session';

  @override
  String get greeterNoSessions => 'No sessions found';

  @override
  String get greeterSwitchUser => 'Switch account';

  @override
  String get greeterOtherUser => 'Other user';

  @override
  String get greeterUsernameHint => 'Username';

  @override
  String get greeterAuthFailed => 'Authentication failed, try again';

  @override
  String get greeterPreviewBadge => 'Preview';

  @override
  String get greeterPower => 'Power';

  @override
  String get greeterSuspend => 'Suspend';

  @override
  String get greeterReboot => 'Reboot';

  @override
  String get greeterPowerOff => 'Power off';

  @override
  String greeterConfirmPrompt(String action) {
    return 'Tap again to $action';
  }

  @override
  String get settingsDisplayMultiMode => 'Multi-display mode';

  @override
  String get settingsDisplayModeExtend => 'Extend';

  @override
  String get settingsDisplayModeMirror => 'Mirror';

  @override
  String get settingsDisplayModeInternalOnly => 'Built-in only';

  @override
  String get settingsDisplayModeExternalOnly => 'External only';

  @override
  String get settingsDisplayArrangement => 'Arrangement & position';

  @override
  String get settingsDisplayArrangementHint =>
      'Drag displays to arrange; snaps to edges and midpoints';

  @override
  String get settingsDisplayPosLeft => 'Left';

  @override
  String get settingsDisplayPosRight => 'Right';

  @override
  String get settingsDisplayPosAbove => 'Above';

  @override
  String get settingsDisplayPosBelow => 'Below';

  @override
  String get settingsDisplayAlignStart => 'Align start';

  @override
  String get settingsDisplayAlignCenter => 'Center';

  @override
  String get settingsDisplayAlignEnd => 'Align end';

  @override
  String get settingsDisplayResolution => 'Resolution';

  @override
  String get settingsDisplayInternal => 'Built-in display';

  @override
  String get settingsDisplayExternal => 'External display';

  @override
  String get settingsDisplayDisabled => 'Off';

  @override
  String get settingsDisplayMirrorHint =>
      'Mirroring built-in display to external monitor';

  @override
  String get settingsDisplayPrimary => 'Primary display';

  @override
  String get settingsDisplayPrimarySub =>
      'Sets the main display for the Marial bar';

  @override
  String get settingsDisplayShellOnSecondary =>
      'Show Marial bar on secondary displays';

  @override
  String get settingsDisplayShellOnSecondarySub =>
      'Display the top bar on connected secondary screens';

  @override
  String get settingsWallpaperBarBlur => 'Top bar background blur';

  @override
  String get settingsWallpaperBarBlurSub =>
      'Use solid dynamic theme surfaces on the top bar when off';

  @override
  String get settingsWallpaperPanelBlur => 'Panel background blur';

  @override
  String get settingsWallpaperPanelBlurSub =>
      'Use solid dynamic theme surfaces on control center and popups when off';

  @override
  String get settingsWallpaperSyncSecondary =>
      'Sync primary wallpaper to secondary displays';

  @override
  String get settingsWallpaperSyncSecondarySub =>
      'Use the same wallpaper across connected secondary displays';

  @override
  String get settingsDisplayConfirmTitle => 'Keep display changes?';

  @override
  String settingsDisplayConfirmBody(int seconds) {
    return 'Reverting to previous settings in ${seconds}s if not confirmed.';
  }

  @override
  String get settingsDisplayKeepChanges => 'Keep changes';

  @override
  String get settingsDisplayRevert => 'Revert';

  @override
  String get settingsDisplaySaveChanges => 'Save changes';

  @override
  String get settingsDisplayDiscardChanges => 'Discard';
}
