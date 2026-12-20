import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @launcherCategoryRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get launcherCategoryRecent;

  /// No description provided for @launcherCategoryAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get launcherCategoryAll;

  /// No description provided for @launcherCategoryOffice.
  ///
  /// In en, this message translates to:
  /// **'Office'**
  String get launcherCategoryOffice;

  /// No description provided for @launcherCategoryGame.
  ///
  /// In en, this message translates to:
  /// **'Games'**
  String get launcherCategoryGame;

  /// No description provided for @launcherCategoryNetwork.
  ///
  /// In en, this message translates to:
  /// **'Internet'**
  String get launcherCategoryNetwork;

  /// No description provided for @launcherCategoryAudioVideo.
  ///
  /// In en, this message translates to:
  /// **'Media'**
  String get launcherCategoryAudioVideo;

  /// No description provided for @launcherCategoryGraphics.
  ///
  /// In en, this message translates to:
  /// **'Graphics'**
  String get launcherCategoryGraphics;

  /// No description provided for @launcherCategoryDevelopment.
  ///
  /// In en, this message translates to:
  /// **'Develop'**
  String get launcherCategoryDevelopment;

  /// No description provided for @launcherCategoryEducation.
  ///
  /// In en, this message translates to:
  /// **'Education'**
  String get launcherCategoryEducation;

  /// No description provided for @launcherCategoryScience.
  ///
  /// In en, this message translates to:
  /// **'Science'**
  String get launcherCategoryScience;

  /// No description provided for @launcherCategoryHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get launcherCategoryHealth;

  /// No description provided for @launcherCategoryAndroid.
  ///
  /// In en, this message translates to:
  /// **'Android'**
  String get launcherCategoryAndroid;

  /// No description provided for @launcherCategorySettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get launcherCategorySettings;

  /// No description provided for @launcherCategorySystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get launcherCategorySystem;

  /// No description provided for @launcherCategoryUtility.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get launcherCategoryUtility;

  /// No description provided for @launcherSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search in {category}…'**
  String launcherSearchHint(String category);

  /// No description provided for @launcherNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching apps on this page'**
  String get launcherNoMatches;

  /// No description provided for @launcherLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading apps...'**
  String get launcherLoading;

  /// No description provided for @launcherEmptyRecent.
  ///
  /// In en, this message translates to:
  /// **'No recently opened apps'**
  String get launcherEmptyRecent;

  /// No description provided for @launcherEmptyCategory.
  ///
  /// In en, this message translates to:
  /// **'No apps in this category'**
  String get launcherEmptyCategory;

  /// No description provided for @pagerEmptyWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get pagerEmptyWorkspace;

  /// No description provided for @pagerWindowFallback.
  ///
  /// In en, this message translates to:
  /// **'Window'**
  String get pagerWindowFallback;

  /// No description provided for @trayHideInTray.
  ///
  /// In en, this message translates to:
  /// **'Hide in tray'**
  String get trayHideInTray;

  /// No description provided for @trayShowInBar.
  ///
  /// In en, this message translates to:
  /// **'Show in bar'**
  String get trayShowInBar;

  /// No description provided for @trayStatusAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs Attention'**
  String get trayStatusAttention;

  /// No description provided for @trayStatusPassive.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get trayStatusPassive;

  /// No description provided for @trayStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get trayStatusActive;

  /// No description provided for @hudMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get hudMute;

  /// No description provided for @hudRotateScreen.
  ///
  /// In en, this message translates to:
  /// **'Rotate screen'**
  String get hudRotateScreen;

  /// No description provided for @vkbTextEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Text Edit'**
  String get vkbTextEditTitle;

  /// No description provided for @vkbCompactChip.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get vkbCompactChip;

  /// No description provided for @vkbReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get vkbReset;

  /// No description provided for @vkbWordSep.
  ///
  /// In en, this message translates to:
  /// **'\'Sep'**
  String get vkbWordSep;

  /// No description provided for @vkbSpacePinyin.
  ///
  /// In en, this message translates to:
  /// **'Pinyin'**
  String get vkbSpacePinyin;

  /// No description provided for @vkbSpaceEnglish.
  ///
  /// In en, this message translates to:
  /// **'QWERTY'**
  String get vkbSpaceEnglish;

  /// No description provided for @vkbSpaceTklEnglish.
  ///
  /// In en, this message translates to:
  /// **'Space'**
  String get vkbSpaceTklEnglish;

  /// No description provided for @vkbSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get vkbSelect;

  /// No description provided for @vkbSelectAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get vkbSelectAll;

  /// No description provided for @vkbCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get vkbCopy;

  /// No description provided for @vkbPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get vkbPaste;

  /// No description provided for @vkbReturn.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get vkbReturn;

  /// No description provided for @vkbLangToggle.
  ///
  /// In en, this message translates to:
  /// **'Zh/En'**
  String get vkbLangToggle;

  /// No description provided for @qsTileInternet.
  ///
  /// In en, this message translates to:
  /// **'Internet'**
  String get qsTileInternet;

  /// No description provided for @qsTileBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth'**
  String get qsTileBluetooth;

  /// No description provided for @qsTileDnd.
  ///
  /// In en, this message translates to:
  /// **'Do Not Disturb'**
  String get qsTileDnd;

  /// No description provided for @qsTileDarkTheme.
  ///
  /// In en, this message translates to:
  /// **'Dark Theme'**
  String get qsTileDarkTheme;

  /// No description provided for @qsTileAutoRotate.
  ///
  /// In en, this message translates to:
  /// **'Auto-Rotate'**
  String get qsTileAutoRotate;

  /// No description provided for @qsTileNightLight.
  ///
  /// In en, this message translates to:
  /// **'Night Light'**
  String get qsTileNightLight;

  /// No description provided for @qsTileBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get qsTileBattery;

  /// No description provided for @qsTileAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get qsTileAudio;

  /// No description provided for @qsNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get qsNotConnected;

  /// No description provided for @qsConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get qsConnected;

  /// No description provided for @qsDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get qsDisconnected;

  /// No description provided for @qsConnectedExtra.
  ///
  /// In en, this message translates to:
  /// **'Connected · +{count}'**
  String qsConnectedExtra(int count);

  /// No description provided for @qsBluetoothDevicesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} devices'**
  String qsBluetoothDevicesCount(int count);

  /// No description provided for @qsBatteryPercentTitle.
  ///
  /// In en, this message translates to:
  /// **'Battery · {percent}%'**
  String qsBatteryPercentTitle(int percent);

  /// No description provided for @qsOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get qsOff;

  /// No description provided for @qsScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning...'**
  String get qsScanning;

  /// No description provided for @qsEditEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Tap + below to add tiles'**
  String get qsEditEmptyHint;

  /// No description provided for @qsEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit tiles'**
  String get qsEditTitle;

  /// No description provided for @qsEditRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get qsEditRemove;

  /// No description provided for @qsEditHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to select & resize · Long-press to drag'**
  String get qsEditHint;

  /// No description provided for @qsEditReleaseToHide.
  ///
  /// In en, this message translates to:
  /// **'Release to hide tile'**
  String get qsEditReleaseToHide;

  /// No description provided for @qsEditHiddenTiles.
  ///
  /// In en, this message translates to:
  /// **'Hidden tiles'**
  String get qsEditHiddenTiles;

  /// No description provided for @qsEditHiddenEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Drag tiles here or tap Remove to hide'**
  String get qsEditHiddenEmptyHint;

  /// No description provided for @qsResetAutoCurve.
  ///
  /// In en, this message translates to:
  /// **'Reset Auto Curve'**
  String get qsResetAutoCurve;

  /// No description provided for @qsResetAutoCurveSub.
  ///
  /// In en, this message translates to:
  /// **'Restore default brightness curve'**
  String get qsResetAutoCurveSub;

  /// No description provided for @qsLightBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'Built-in Display'**
  String get qsLightBuiltIn;

  /// No description provided for @qsLightExternal.
  ///
  /// In en, this message translates to:
  /// **'External Monitor'**
  String get qsLightExternal;

  /// No description provided for @qsLightFlashlight.
  ///
  /// In en, this message translates to:
  /// **'Flashlight'**
  String get qsLightFlashlight;

  /// No description provided for @qsLightKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Keyboard Backlight'**
  String get qsLightKeyboard;

  /// No description provided for @qsLightAutoPct.
  ///
  /// In en, this message translates to:
  /// **'Auto · {percent}%'**
  String qsLightAutoPct(int percent);

  /// No description provided for @qsLightInternalPct.
  ///
  /// In en, this message translates to:
  /// **'Internal · {percent}%'**
  String qsLightInternalPct(int percent);

  /// No description provided for @qsLightExternalPct.
  ///
  /// In en, this message translates to:
  /// **'USB-C Display · {percent}%'**
  String qsLightExternalPct(int percent);

  /// No description provided for @qsLightTorchOff.
  ///
  /// In en, this message translates to:
  /// **'Torch · Off'**
  String get qsLightTorchOff;

  /// No description provided for @qsLightTorchPct.
  ///
  /// In en, this message translates to:
  /// **'Torch · {percent}%'**
  String qsLightTorchPct(int percent);

  /// No description provided for @qsLightBacklightPct.
  ///
  /// In en, this message translates to:
  /// **'Backlight · {percent}%'**
  String qsLightBacklightPct(int percent);

  /// No description provided for @qsPowerOff.
  ///
  /// In en, this message translates to:
  /// **'Power Off'**
  String get qsPowerOff;

  /// No description provided for @qsPowerOffSub.
  ///
  /// In en, this message translates to:
  /// **'Shut down device'**
  String get qsPowerOffSub;

  /// No description provided for @qsReboot.
  ///
  /// In en, this message translates to:
  /// **'Reboot'**
  String get qsReboot;

  /// No description provided for @qsRebootSub.
  ///
  /// In en, this message translates to:
  /// **'Restart system'**
  String get qsRebootSub;

  /// No description provided for @qsSuspend.
  ///
  /// In en, this message translates to:
  /// **'Suspend'**
  String get qsSuspend;

  /// No description provided for @qsSuspendSub.
  ///
  /// In en, this message translates to:
  /// **'Sleep & save power'**
  String get qsSuspendSub;

  /// No description provided for @qsLock.
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get qsLock;

  /// No description provided for @qsLockSub.
  ///
  /// In en, this message translates to:
  /// **'Lock current session'**
  String get qsLockSub;

  /// No description provided for @qsLogOut.
  ///
  /// In en, this message translates to:
  /// **'Log Out'**
  String get qsLogOut;

  /// No description provided for @qsLogOutSub.
  ///
  /// In en, this message translates to:
  /// **'End current session'**
  String get qsLogOutSub;

  /// No description provided for @qsPowerConfirm.
  ///
  /// In en, this message translates to:
  /// **'Tap again to confirm'**
  String get qsPowerConfirm;

  /// No description provided for @settingsEditDevice.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get settingsEditDevice;

  /// No description provided for @settingsWifiAutoConnect.
  ///
  /// In en, this message translates to:
  /// **'Auto-connect'**
  String get settingsWifiAutoConnect;

  /// No description provided for @settingsWifiPriority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get settingsWifiPriority;

  /// No description provided for @settingsWifiIpMode.
  ///
  /// In en, this message translates to:
  /// **'IPv4 settings'**
  String get settingsWifiIpMode;

  /// No description provided for @settingsWifiIpDhcp.
  ///
  /// In en, this message translates to:
  /// **'Automatic (DHCP)'**
  String get settingsWifiIpDhcp;

  /// No description provided for @settingsWifiIpManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get settingsWifiIpManual;

  /// No description provided for @settingsWifiIpAddress.
  ///
  /// In en, this message translates to:
  /// **'IPv4 address / prefix (e.g. 192.168.1.50/24)'**
  String get settingsWifiIpAddress;

  /// No description provided for @settingsWifiNewPassword.
  ///
  /// In en, this message translates to:
  /// **'New password (leave empty to keep)'**
  String get settingsWifiNewPassword;

  /// No description provided for @settingsBtAlias.
  ///
  /// In en, this message translates to:
  /// **'Device name'**
  String get settingsBtAlias;

  /// No description provided for @settingsBtTrusted.
  ///
  /// In en, this message translates to:
  /// **'Trusted device'**
  String get settingsBtTrusted;

  /// No description provided for @settingsBtBlocked.
  ///
  /// In en, this message translates to:
  /// **'Block device'**
  String get settingsBtBlocked;

  /// No description provided for @settingsBtAudioProfile.
  ///
  /// In en, this message translates to:
  /// **'Audio profile'**
  String get settingsBtAudioProfile;

  /// No description provided for @settingsActionSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get settingsActionSave;

  /// No description provided for @settingsSystemIme.
  ///
  /// In en, this message translates to:
  /// **'Input method'**
  String get settingsSystemIme;

  /// No description provided for @settingsSystemImeSub.
  ///
  /// In en, this message translates to:
  /// **'Manage fcitx5 input methods and layouts'**
  String get settingsSystemImeSub;

  /// No description provided for @settingsImeEnabled.
  ///
  /// In en, this message translates to:
  /// **'Input method active'**
  String get settingsImeEnabled;

  /// No description provided for @settingsImeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'fcitx5 is not running'**
  String get settingsImeUnavailable;

  /// No description provided for @settingsImeReload.
  ///
  /// In en, this message translates to:
  /// **'Reload fcitx5 configuration'**
  String get settingsImeReload;

  /// No description provided for @settingsImeActiveGroup.
  ///
  /// In en, this message translates to:
  /// **'Active input methods'**
  String get settingsImeActiveGroup;

  /// No description provided for @settingsImeAddMethod.
  ///
  /// In en, this message translates to:
  /// **'Add input method'**
  String get settingsImeAddMethod;

  /// No description provided for @settingsImeSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search input methods or languages...'**
  String get settingsImeSearchHint;

  /// No description provided for @settingsImeLayoutOverride.
  ///
  /// In en, this message translates to:
  /// **'Keyboard layout override'**
  String get settingsImeLayoutOverride;

  /// No description provided for @settingsImeLayoutHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty for group default (e.g. us, dvorak)'**
  String get settingsImeLayoutHint;

  /// No description provided for @settingsImeGlobalConfig.
  ///
  /// In en, this message translates to:
  /// **'Global fcitx5 settings'**
  String get settingsImeGlobalConfig;

  /// No description provided for @settingsImeGlobalConfigSub.
  ///
  /// In en, this message translates to:
  /// **'Shortcuts, page size, sharing & preedit'**
  String get settingsImeGlobalConfigSub;

  /// No description provided for @settingsImePopupSection.
  ///
  /// In en, this message translates to:
  /// **'Physical keyboard candidate popup'**
  String get settingsImePopupSection;

  /// No description provided for @settingsImePopupEnabled.
  ///
  /// In en, this message translates to:
  /// **'Cursor-following candidate bar'**
  String get settingsImePopupEnabled;

  /// No description provided for @settingsImePopupEnabledSub.
  ///
  /// In en, this message translates to:
  /// **'Show native Wayland popup near cursor when VKB is closed'**
  String get settingsImePopupEnabledSub;

  /// No description provided for @settingsImePopupDirection.
  ///
  /// In en, this message translates to:
  /// **'Candidate layout'**
  String get settingsImePopupDirection;

  /// No description provided for @settingsImePopupHorizontal.
  ///
  /// In en, this message translates to:
  /// **'Horizontal'**
  String get settingsImePopupHorizontal;

  /// No description provided for @settingsImePopupVertical.
  ///
  /// In en, this message translates to:
  /// **'Vertical'**
  String get settingsImePopupVertical;

  /// No description provided for @settingsImePageSize.
  ///
  /// In en, this message translates to:
  /// **'Candidates per page'**
  String get settingsImePageSize;

  /// No description provided for @settingsImeAddons.
  ///
  /// In en, this message translates to:
  /// **'Addons & extensions'**
  String get settingsImeAddons;

  /// No description provided for @settingsImeConfigure.
  ///
  /// In en, this message translates to:
  /// **'Configure'**
  String get settingsImeConfigure;

  /// No description provided for @settingsShortcutCapture.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get settingsShortcutCapture;

  /// No description provided for @settingsShortcutUnset.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get settingsShortcutUnset;

  /// No description provided for @settingsShortcutPressHint.
  ///
  /// In en, this message translates to:
  /// **'Press desired key combination...'**
  String get settingsShortcutPressHint;

  /// No description provided for @settingsShortcutCapturedHint.
  ///
  /// In en, this message translates to:
  /// **'Key released — confirm or record again'**
  String get settingsShortcutCapturedHint;

  /// No description provided for @settingsShortcutRetry.
  ///
  /// In en, this message translates to:
  /// **'Re-record'**
  String get settingsShortcutRetry;

  /// No description provided for @settingsShortcutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get settingsShortcutConfirm;

  /// No description provided for @settingsCatWallpaper.
  ///
  /// In en, this message translates to:
  /// **'Wallpaper & style'**
  String get settingsCatWallpaper;

  /// No description provided for @settingsCatWallpaperSub.
  ///
  /// In en, this message translates to:
  /// **'Wallpapers & colors'**
  String get settingsCatWallpaperSub;

  /// No description provided for @settingsWallpaperColorSection.
  ///
  /// In en, this message translates to:
  /// **'Theme color'**
  String get settingsWallpaperColorSection;

  /// No description provided for @settingsWallpaperColorDynamic.
  ///
  /// In en, this message translates to:
  /// **'Wallpaper colors'**
  String get settingsWallpaperColorDynamic;

  /// No description provided for @settingsWallpaperColorFixed.
  ///
  /// In en, this message translates to:
  /// **'Basic colors'**
  String get settingsWallpaperColorFixed;

  /// No description provided for @settingsWallpaperPresetsSection.
  ///
  /// In en, this message translates to:
  /// **'Preset wallpapers'**
  String get settingsWallpaperPresetsSection;

  /// No description provided for @settingsWallpaperCustomSection.
  ///
  /// In en, this message translates to:
  /// **'Local wallpapers'**
  String get settingsWallpaperCustomSection;

  /// No description provided for @settingsWallpaperCustomPath.
  ///
  /// In en, this message translates to:
  /// **'Local image path'**
  String get settingsWallpaperCustomPath;

  /// No description provided for @settingsWallpaperApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get settingsWallpaperApply;

  /// No description provided for @settingsWallpaperResetPreset.
  ///
  /// In en, this message translates to:
  /// **'Use preset wallpaper'**
  String get settingsWallpaperResetPreset;

  /// No description provided for @settingsWallpaperFileMissing.
  ///
  /// In en, this message translates to:
  /// **'File not found'**
  String get settingsWallpaperFileMissing;

  /// No description provided for @notifCenterTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifCenterTitle;

  /// No description provided for @notifClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get notifClearAll;

  /// No description provided for @notifEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notifications'**
  String get notifEmpty;

  /// No description provided for @notifJustNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get notifJustNow;

  /// No description provided for @notifMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}m ago'**
  String notifMinutesAgo(int count);

  /// No description provided for @notifHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}h ago'**
  String notifHoursAgo(int count);

  /// No description provided for @calendarToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get calendarToday;

  /// No description provided for @calendarDaysFromNow.
  ///
  /// In en, this message translates to:
  /// **'In {count}d'**
  String calendarDaysFromNow(int count);

  /// No description provided for @calendarDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}d ago'**
  String calendarDaysAgo(int count);

  /// No description provided for @lockSwipeUpHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe up to unlock'**
  String get lockSwipeUpHint;

  /// No description provided for @settingsTimeTitle.
  ///
  /// In en, this message translates to:
  /// **'Date & time'**
  String get settingsTimeTitle;

  /// No description provided for @settingsTimeSub.
  ///
  /// In en, this message translates to:
  /// **'Timezone, NTP auto-sync & clock'**
  String get settingsTimeSub;

  /// No description provided for @settingsTimeAutoNtp.
  ///
  /// In en, this message translates to:
  /// **'Set time automatically (NTP)'**
  String get settingsTimeAutoNtp;

  /// No description provided for @settingsTimeAutoNtpSub.
  ///
  /// In en, this message translates to:
  /// **'Sync system clock via network'**
  String get settingsTimeAutoNtpSub;

  /// No description provided for @settingsTimeNtpSynced.
  ///
  /// In en, this message translates to:
  /// **'NTP synced'**
  String get settingsTimeNtpSynced;

  /// No description provided for @settingsTimeNtpSyncing.
  ///
  /// In en, this message translates to:
  /// **'NTP enabled'**
  String get settingsTimeNtpSyncing;

  /// No description provided for @settingsTimeManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get settingsTimeManual;

  /// No description provided for @settingsTimeTimezone.
  ///
  /// In en, this message translates to:
  /// **'Time zone'**
  String get settingsTimeTimezone;

  /// No description provided for @settingsTimeSetDate.
  ///
  /// In en, this message translates to:
  /// **'Set date'**
  String get settingsTimeSetDate;

  /// No description provided for @settingsTimeSetTime.
  ///
  /// In en, this message translates to:
  /// **'Set time'**
  String get settingsTimeSetTime;

  /// No description provided for @settingsTimeUse24Hour.
  ///
  /// In en, this message translates to:
  /// **'Use 24-hour format'**
  String get settingsTimeUse24Hour;

  /// No description provided for @settingsTimeMapHint.
  ///
  /// In en, this message translates to:
  /// **'Tap map or search below'**
  String get settingsTimeMapHint;

  /// No description provided for @settingsTimeRegion.
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get settingsTimeRegion;

  /// No description provided for @settingsTimeZoneCity.
  ///
  /// In en, this message translates to:
  /// **'Zone'**
  String get settingsTimeZoneCity;

  /// No description provided for @lockTapToUnlock.
  ///
  /// In en, this message translates to:
  /// **'Tap to unlock'**
  String get lockTapToUnlock;

  /// No description provided for @lockPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Enter password'**
  String get lockPasswordHint;

  /// No description provided for @lockPwEmpty.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password'**
  String get lockPwEmpty;

  /// No description provided for @lockPwWrong.
  ///
  /// In en, this message translates to:
  /// **'Incorrect password, try again'**
  String get lockPwWrong;

  /// No description provided for @lockSwitchUser.
  ///
  /// In en, this message translates to:
  /// **'Switch user'**
  String get lockSwitchUser;

  /// No description provided for @lockSwitchUserFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to switch to display manager'**
  String get lockSwitchUserFailed;

  /// No description provided for @lockSoftKeyboard.
  ///
  /// In en, this message translates to:
  /// **'On-screen keyboard'**
  String get lockSoftKeyboard;

  /// No description provided for @settingsLockProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Lock screen'**
  String get settingsLockProfileTitle;

  /// No description provided for @settingsLockProfileSub.
  ///
  /// In en, this message translates to:
  /// **'Unlock password & lock screen security'**
  String get settingsLockProfileSub;

  /// No description provided for @settingsLockSecuritySection.
  ///
  /// In en, this message translates to:
  /// **'Lock screen security'**
  String get settingsLockSecuritySection;

  /// No description provided for @settingsLockRequirePassword.
  ///
  /// In en, this message translates to:
  /// **'Require password to unlock'**
  String get settingsLockRequirePassword;

  /// No description provided for @settingsLockRequirePasswordOnSub.
  ///
  /// In en, this message translates to:
  /// **'Tap lock screen and enter Linux password'**
  String get settingsLockRequirePasswordOnSub;

  /// No description provided for @settingsLockRequirePasswordOffSub.
  ///
  /// In en, this message translates to:
  /// **'Swipe up directly to unlock'**
  String get settingsLockRequirePasswordOffSub;

  /// No description provided for @settingsLockDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get settingsLockDisplayName;

  /// No description provided for @settingsLockSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get settingsLockSaved;

  /// No description provided for @settingsLockAvatarSection.
  ///
  /// In en, this message translates to:
  /// **'Avatar'**
  String get settingsLockAvatarSection;

  /// No description provided for @settingsLockAvatarPath.
  ///
  /// In en, this message translates to:
  /// **'Local image path'**
  String get settingsLockAvatarPath;

  /// No description provided for @settingsLockAvatarClear.
  ///
  /// In en, this message translates to:
  /// **'Use initial'**
  String get settingsLockAvatarClear;

  /// No description provided for @qsAudioOutputs.
  ///
  /// In en, this message translates to:
  /// **'Output Devices'**
  String get qsAudioOutputs;

  /// No description provided for @qsAudioInputs.
  ///
  /// In en, this message translates to:
  /// **'Input Devices'**
  String get qsAudioInputs;

  /// No description provided for @audioTransportBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth'**
  String get audioTransportBluetooth;

  /// No description provided for @audioTransportUsb.
  ///
  /// In en, this message translates to:
  /// **'USB'**
  String get audioTransportUsb;

  /// No description provided for @audioTransportBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get audioTransportBuiltIn;

  /// No description provided for @audioDirInput.
  ///
  /// In en, this message translates to:
  /// **'Input'**
  String get audioDirInput;

  /// No description provided for @audioDirOutput.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get audioDirOutput;

  /// No description provided for @qsTooltipDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get qsTooltipDisconnect;

  /// No description provided for @qsTooltipHideDetails.
  ///
  /// In en, this message translates to:
  /// **'Hide details'**
  String get qsTooltipHideDetails;

  /// No description provided for @qsTooltipDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get qsTooltipDetails;

  /// No description provided for @qsTooltipScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get qsTooltipScan;

  /// No description provided for @qsActionForget.
  ///
  /// In en, this message translates to:
  /// **'Forget'**
  String get qsActionForget;

  /// No description provided for @qsWifiTurnOnHint.
  ///
  /// In en, this message translates to:
  /// **'Turn on Wi-Fi to scan networks'**
  String get qsWifiTurnOnHint;

  /// No description provided for @qsBtTurnOnHint.
  ///
  /// In en, this message translates to:
  /// **'Turn on Bluetooth to discover devices'**
  String get qsBtTurnOnHint;

  /// No description provided for @qsWifiScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning for networks...'**
  String get qsWifiScanning;

  /// No description provided for @qsBtScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning for nearby devices...'**
  String get qsBtScanning;

  /// No description provided for @qsWifiNoneFound.
  ///
  /// In en, this message translates to:
  /// **'No other networks found'**
  String get qsWifiNoneFound;

  /// No description provided for @qsBtNoneFound.
  ///
  /// In en, this message translates to:
  /// **'No nearby devices found'**
  String get qsBtNoneFound;

  /// No description provided for @qsWifiPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get qsWifiPasswordHint;

  /// No description provided for @qsActionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get qsActionCancel;

  /// No description provided for @qsActionConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get qsActionConnect;

  /// No description provided for @qsBtEnterPasskeyOn.
  ///
  /// In en, this message translates to:
  /// **'Enter passkey on {device}'**
  String qsBtEnterPasskeyOn(String device);

  /// No description provided for @qsBtEnterPinFor.
  ///
  /// In en, this message translates to:
  /// **'Enter PIN for {device}'**
  String qsBtEnterPinFor(String device);

  /// No description provided for @qsBtPairWithConfirm.
  ///
  /// In en, this message translates to:
  /// **'Pair with {device}?'**
  String qsBtPairWithConfirm(String device);

  /// No description provided for @qsBtPasskeyHint.
  ///
  /// In en, this message translates to:
  /// **'6-digit passkey'**
  String get qsBtPasskeyHint;

  /// No description provided for @qsBtPinHint.
  ///
  /// In en, this message translates to:
  /// **'PIN code'**
  String get qsBtPinHint;

  /// No description provided for @qsActionDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get qsActionDismiss;

  /// No description provided for @qsActionPair.
  ///
  /// In en, this message translates to:
  /// **'Pair'**
  String get qsActionPair;

  /// No description provided for @qsStatusPairing.
  ///
  /// In en, this message translates to:
  /// **'Pairing...'**
  String get qsStatusPairing;

  /// No description provided for @qsStatusConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting...'**
  String get qsStatusConnecting;

  /// No description provided for @batteryProfilePowerSaver.
  ///
  /// In en, this message translates to:
  /// **'Power Saver'**
  String get batteryProfilePowerSaver;

  /// No description provided for @batteryProfilePerformance.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get batteryProfilePerformance;

  /// No description provided for @batteryProfileBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get batteryProfileBalanced;

  /// No description provided for @batteryNoneDetected.
  ///
  /// In en, this message translates to:
  /// **'No battery detected'**
  String get batteryNoneDetected;

  /// No description provided for @batteryPowerMode.
  ///
  /// In en, this message translates to:
  /// **'Power Mode'**
  String get batteryPowerMode;

  /// No description provided for @batteryNoDevices.
  ///
  /// In en, this message translates to:
  /// **'No power devices'**
  String get batteryNoDevices;

  /// No description provided for @batteryHealth.
  ///
  /// In en, this message translates to:
  /// **'Health {percent}%'**
  String batteryHealth(int percent);

  /// No description provided for @batteryCycles.
  ///
  /// In en, this message translates to:
  /// **'{count} cycles'**
  String batteryCycles(int count);

  /// No description provided for @batteryCharging.
  ///
  /// In en, this message translates to:
  /// **'Charging'**
  String get batteryCharging;

  /// No description provided for @batteryChargingEta.
  ///
  /// In en, this message translates to:
  /// **'Charging · {duration} to full'**
  String batteryChargingEta(String duration);

  /// No description provided for @batteryDischarging.
  ///
  /// In en, this message translates to:
  /// **'Discharging'**
  String get batteryDischarging;

  /// No description provided for @batteryDischargingEta.
  ///
  /// In en, this message translates to:
  /// **'Discharging · {duration} left'**
  String batteryDischargingEta(String duration);

  /// No description provided for @batteryFullyCharged.
  ///
  /// In en, this message translates to:
  /// **'Fully charged'**
  String get batteryFullyCharged;

  /// No description provided for @batteryPendingCharge.
  ///
  /// In en, this message translates to:
  /// **'Plugged in · Not charging'**
  String get batteryPendingCharge;

  /// No description provided for @batteryPendingDischarge.
  ///
  /// In en, this message translates to:
  /// **'On battery'**
  String get batteryPendingDischarge;

  /// No description provided for @batteryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get batteryEmpty;

  /// No description provided for @batteryDurationHoursMins.
  ///
  /// In en, this message translates to:
  /// **'{hours}h {minutes}m'**
  String batteryDurationHoursMins(int hours, int minutes);

  /// No description provided for @batteryDurationHours.
  ///
  /// In en, this message translates to:
  /// **'{hours}h'**
  String batteryDurationHours(int hours);

  /// No description provided for @batteryDurationMins.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m'**
  String batteryDurationMins(int minutes);

  /// No description provided for @batteryWirelessCharger.
  ///
  /// In en, this message translates to:
  /// **'Wireless Charger'**
  String get batteryWirelessCharger;

  /// No description provided for @batteryUsbCPower.
  ///
  /// In en, this message translates to:
  /// **'USB-C Power'**
  String get batteryUsbCPower;

  /// No description provided for @batteryMainBattery.
  ///
  /// In en, this message translates to:
  /// **'Main Battery'**
  String get batteryMainBattery;

  /// No description provided for @batteryStylus.
  ///
  /// In en, this message translates to:
  /// **'Stylus'**
  String get batteryStylus;

  /// No description provided for @btKindAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get btKindAudio;

  /// No description provided for @btKindMouse.
  ///
  /// In en, this message translates to:
  /// **'Mouse'**
  String get btKindMouse;

  /// No description provided for @btKindKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Keyboard'**
  String get btKindKeyboard;

  /// No description provided for @btKindStylus.
  ///
  /// In en, this message translates to:
  /// **'Stylus'**
  String get btKindStylus;

  /// No description provided for @btKindPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get btKindPhone;

  /// No description provided for @btKindController.
  ///
  /// In en, this message translates to:
  /// **'Controller'**
  String get btKindController;

  /// No description provided for @btKindInput.
  ///
  /// In en, this message translates to:
  /// **'Input'**
  String get btKindInput;

  /// No description provided for @btKindOther.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth'**
  String get btKindOther;

  /// No description provided for @btStatusConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get btStatusConnected;

  /// No description provided for @btStatusPaired.
  ///
  /// In en, this message translates to:
  /// **'Paired'**
  String get btStatusPaired;

  /// No description provided for @btStatusAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get btStatusAvailable;

  /// No description provided for @btDetailAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get btDetailAddress;

  /// No description provided for @btDetailType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get btDetailType;

  /// No description provided for @btDetailBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get btDetailBattery;

  /// No description provided for @btDetailStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get btDetailStatus;

  /// No description provided for @btErrPairingCancelled.
  ///
  /// In en, this message translates to:
  /// **'Pairing cancelled for {name}'**
  String btErrPairingCancelled(String name);

  /// No description provided for @btErrPairingFailed.
  ///
  /// In en, this message translates to:
  /// **'Pairing failed for {name}'**
  String btErrPairingFailed(String name);

  /// No description provided for @btErrTimeout.
  ///
  /// In en, this message translates to:
  /// **'Connection timed out for {name}'**
  String btErrTimeout(String name);

  /// No description provided for @btErrConnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to {name}'**
  String btErrConnectFailed(String name);

  /// No description provided for @netEthernetName.
  ///
  /// In en, this message translates to:
  /// **'Ethernet ({iface})'**
  String netEthernetName(String iface);

  /// No description provided for @netWiredConnected.
  ///
  /// In en, this message translates to:
  /// **'Wired · Connected'**
  String get netWiredConnected;

  /// No description provided for @netWiredIface.
  ///
  /// In en, this message translates to:
  /// **'Wired · {iface}'**
  String netWiredIface(String iface);

  /// No description provided for @netDetailIp.
  ///
  /// In en, this message translates to:
  /// **'IP Address'**
  String get netDetailIp;

  /// No description provided for @netDetailInterface.
  ///
  /// In en, this message translates to:
  /// **'Interface'**
  String get netDetailInterface;

  /// No description provided for @netDetailGateway.
  ///
  /// In en, this message translates to:
  /// **'Gateway'**
  String get netDetailGateway;

  /// No description provided for @netDetailBandLink.
  ///
  /// In en, this message translates to:
  /// **'Band / Link'**
  String get netDetailBandLink;

  /// No description provided for @netDetailBand.
  ///
  /// In en, this message translates to:
  /// **'Band'**
  String get netDetailBand;

  /// No description provided for @netDetailSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get netDetailSecurity;

  /// No description provided for @netSignalExcellent.
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get netSignalExcellent;

  /// No description provided for @netSignalGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get netSignalGood;

  /// No description provided for @netSignalWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get netSignalWeak;

  /// No description provided for @netSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get netSaved;

  /// No description provided for @netSecurityOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get netSecurityOpen;

  /// No description provided for @netSecurityEnterprise.
  ///
  /// In en, this message translates to:
  /// **'WPA2-Enterprise'**
  String get netSecurityEnterprise;

  /// No description provided for @netErrEnterprise.
  ///
  /// In en, this message translates to:
  /// **'Enterprise (802.1X) networks require manual setup'**
  String get netErrEnterprise;

  /// No description provided for @netErrPassword.
  ///
  /// In en, this message translates to:
  /// **'Failed to connect to {ssid} (check password)'**
  String netErrPassword(String ssid);

  /// No description provided for @netErrPermission.
  ///
  /// In en, this message translates to:
  /// **'Permission denied for {ssid}'**
  String netErrPermission(String ssid);

  /// No description provided for @netErrConnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to {ssid}'**
  String netErrConnectFailed(String ssid);

  /// No description provided for @netErrHandshakePmf.
  ///
  /// In en, this message translates to:
  /// **'Authentication/handshake failed for {ssid} (reason 7/8 - check password or router PMF)'**
  String netErrHandshakePmf(String ssid);

  /// No description provided for @netErrIpConfig.
  ///
  /// In en, this message translates to:
  /// **'IP configuration failed for {ssid} (reason {reason})'**
  String netErrIpConfig(String ssid, int reason);

  /// No description provided for @netErrAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed for {ssid} (reason 7 - check password)'**
  String netErrAuthFailed(String ssid);

  /// No description provided for @netErrDisconnectedByAp.
  ///
  /// In en, this message translates to:
  /// **'Disconnected by AP for {ssid} (reason 8)'**
  String netErrDisconnectedByAp(String ssid);

  /// No description provided for @netErrSupplicant.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi handshake/supplicant failed for {ssid} (reason {reason})'**
  String netErrSupplicant(String ssid, int reason);

  /// No description provided for @netErrAuthTimeout.
  ///
  /// In en, this message translates to:
  /// **'Authentication timed out for {ssid} (reason 11)'**
  String netErrAuthTimeout(String ssid);

  /// No description provided for @netErrApNotFound.
  ///
  /// In en, this message translates to:
  /// **'Access point {ssid} not found (reason 53)'**
  String netErrApNotFound(String ssid);

  /// No description provided for @netErrFailedReason.
  ///
  /// In en, this message translates to:
  /// **'Failed to connect to {ssid} (reason {reason})'**
  String netErrFailedReason(String ssid, int reason);

  /// No description provided for @clipboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Clipboard'**
  String get clipboardTitle;

  /// No description provided for @clipboardSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search...'**
  String get clipboardSearchHint;

  /// No description provided for @clipboardAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get clipboardAll;

  /// No description provided for @clipboardPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get clipboardPinned;

  /// No description provided for @clipboardClearUnpinned.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clipboardClearUnpinned;

  /// No description provided for @clipboardEmpty.
  ///
  /// In en, this message translates to:
  /// **'Clipboard history is empty'**
  String get clipboardEmpty;

  /// No description provided for @clipboardNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching clipboard entries'**
  String get clipboardNoMatches;

  /// No description provided for @clipboardUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Wayland data-control protocol unavailable'**
  String get clipboardUnavailable;

  /// No description provided for @clipboardPasteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get clipboardPasteTooltip;

  /// No description provided for @clipboardCopyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get clipboardCopyTooltip;

  /// No description provided for @clipboardEditTooltip.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get clipboardEditTooltip;

  /// No description provided for @clipboardEditHint.
  ///
  /// In en, this message translates to:
  /// **'Edit clipboard text...'**
  String get clipboardEditHint;

  /// No description provided for @clipboardSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get clipboardSave;

  /// No description provided for @clipboardCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get clipboardCancel;

  /// No description provided for @clipboardAutoPasteHint.
  ///
  /// In en, this message translates to:
  /// **'Keyboard open: tap to auto-paste'**
  String get clipboardAutoPasteHint;

  /// No description provided for @clipboardPinTooltip.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get clipboardPinTooltip;

  /// No description provided for @clipboardUnpinTooltip.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get clipboardUnpinTooltip;

  /// No description provided for @clipboardDeleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get clipboardDeleteTooltip;

  /// No description provided for @clipboardImageLabel.
  ///
  /// In en, this message translates to:
  /// **'Image · {size}'**
  String clipboardImageLabel(String size);

  /// No description provided for @clipboardCharsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} chars'**
  String clipboardCharsCount(int count);

  /// No description provided for @qsTileProxy.
  ///
  /// In en, this message translates to:
  /// **'System Proxy'**
  String get qsTileProxy;

  /// No description provided for @qsProxyOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get qsProxyOff;

  /// No description provided for @qsProxyManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get qsProxyManual;

  /// No description provided for @qsProxyAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto (PAC)'**
  String get qsProxyAuto;

  /// No description provided for @qsProxyMode.
  ///
  /// In en, this message translates to:
  /// **'Proxy Mode'**
  String get qsProxyMode;

  /// No description provided for @qsProxyUseSame.
  ///
  /// In en, this message translates to:
  /// **'Use HTTP proxy for HTTPS & SOCKS'**
  String get qsProxyUseSame;

  /// No description provided for @qsProxyHttp.
  ///
  /// In en, this message translates to:
  /// **'HTTP'**
  String get qsProxyHttp;

  /// No description provided for @qsProxyHttps.
  ///
  /// In en, this message translates to:
  /// **'HTTPS'**
  String get qsProxyHttps;

  /// No description provided for @qsProxySocks.
  ///
  /// In en, this message translates to:
  /// **'SOCKS'**
  String get qsProxySocks;

  /// No description provided for @qsProxyHost.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get qsProxyHost;

  /// No description provided for @qsProxyPort.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get qsProxyPort;

  /// No description provided for @qsProxyPacUrl.
  ///
  /// In en, this message translates to:
  /// **'PAC Script URL'**
  String get qsProxyPacUrl;

  /// No description provided for @qsProxyIgnoreHosts.
  ///
  /// In en, this message translates to:
  /// **'Bypass Hosts'**
  String get qsProxyIgnoreHosts;

  /// No description provided for @qsProxyApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get qsProxyApply;

  /// No description provided for @qsProxyNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Switch to Manual or Auto to configure a proxy'**
  String get qsProxyNotConfigured;

  /// No description provided for @qsProxyProtocolGsettings.
  ///
  /// In en, this message translates to:
  /// **'GSettings'**
  String get qsProxyProtocolGsettings;

  /// No description provided for @qsProxyProtocolKde.
  ///
  /// In en, this message translates to:
  /// **'KDE KIO'**
  String get qsProxyProtocolKde;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search settings'**
  String get settingsSearchHint;

  /// No description provided for @settingsNoSearchResults.
  ///
  /// In en, this message translates to:
  /// **'No matching settings found'**
  String get settingsNoSearchResults;

  /// No description provided for @settingsCatNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network & internet'**
  String get settingsCatNetwork;

  /// No description provided for @settingsCatNetworkSub.
  ///
  /// In en, this message translates to:
  /// **'WLAN, system proxy, Ethernet'**
  String get settingsCatNetworkSub;

  /// No description provided for @settingsCatBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Connected devices'**
  String get settingsCatBluetooth;

  /// No description provided for @settingsCatBluetoothSub.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth, pairing'**
  String get settingsCatBluetoothSub;

  /// No description provided for @settingsCatApps.
  ///
  /// In en, this message translates to:
  /// **'Apps'**
  String get settingsCatApps;

  /// No description provided for @settingsCatAppsSub.
  ///
  /// In en, this message translates to:
  /// **'Installed apps, default browser'**
  String get settingsCatAppsSub;

  /// No description provided for @settingsCatSound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get settingsCatSound;

  /// No description provided for @settingsCatSoundSub.
  ///
  /// In en, this message translates to:
  /// **'Volume, output & input devices, system sounds'**
  String get settingsCatSoundSub;

  /// No description provided for @settingsCatModes.
  ///
  /// In en, this message translates to:
  /// **'Notifications & DND'**
  String get settingsCatModes;

  /// No description provided for @settingsCatModesSub.
  ///
  /// In en, this message translates to:
  /// **'Do Not Disturb, test notification'**
  String get settingsCatModesSub;

  /// No description provided for @settingsCatDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get settingsCatDisplay;

  /// No description provided for @settingsCatDisplaySub.
  ///
  /// In en, this message translates to:
  /// **'Brightness, dark theme, refresh rate, scale'**
  String get settingsCatDisplaySub;

  /// No description provided for @settingsCatStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get settingsCatStorage;

  /// No description provided for @settingsCatStorageSub.
  ///
  /// In en, this message translates to:
  /// **'Partitions, clipboard database'**
  String get settingsCatStorageSub;

  /// No description provided for @settingsCatBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get settingsCatBattery;

  /// No description provided for @settingsCatBatterySub.
  ///
  /// In en, this message translates to:
  /// **'Power profile, charging & attached devices'**
  String get settingsCatBatterySub;

  /// No description provided for @settingsCatSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsCatSystem;

  /// No description provided for @settingsCatSystemSub.
  ///
  /// In en, this message translates to:
  /// **'Language, power button, date & time'**
  String get settingsCatSystemSub;

  /// No description provided for @settingsCatAbout.
  ///
  /// In en, this message translates to:
  /// **'About device'**
  String get settingsCatAbout;

  /// No description provided for @settingsCatAboutSub.
  ///
  /// In en, this message translates to:
  /// **'Model, kernel, hardware & compositor'**
  String get settingsCatAboutSub;

  /// No description provided for @settingsNetworkWifi.
  ///
  /// In en, this message translates to:
  /// **'WLAN'**
  String get settingsNetworkWifi;

  /// No description provided for @settingsNetworkWifiSub.
  ///
  /// In en, this message translates to:
  /// **'Enable or disable wireless networking'**
  String get settingsNetworkWifiSub;

  /// No description provided for @settingsNetworkScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get settingsNetworkScan;

  /// No description provided for @settingsNetworkConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get settingsNetworkConnected;

  /// No description provided for @settingsNetworkAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available networks'**
  String get settingsNetworkAvailable;

  /// No description provided for @settingsNetworkEmpty.
  ///
  /// In en, this message translates to:
  /// **'No networks discovered'**
  String get settingsNetworkEmpty;

  /// No description provided for @settingsNetworkDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get settingsNetworkDisconnect;

  /// No description provided for @settingsNetworkForget.
  ///
  /// In en, this message translates to:
  /// **'Forget'**
  String get settingsNetworkForget;

  /// No description provided for @settingsNetworkPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Enter Wi-Fi password'**
  String get settingsNetworkPasswordHint;

  /// No description provided for @settingsNetworkConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get settingsNetworkConnect;

  /// No description provided for @settingsProxySection.
  ///
  /// In en, this message translates to:
  /// **'System Proxy'**
  String get settingsProxySection;

  /// No description provided for @settingsProxySaved.
  ///
  /// In en, this message translates to:
  /// **'Proxy settings applied'**
  String get settingsProxySaved;

  /// No description provided for @settingsProxyProtocols.
  ///
  /// In en, this message translates to:
  /// **'Synced Targets'**
  String get settingsProxyProtocols;

  /// No description provided for @settingsBtToggleSub.
  ///
  /// In en, this message translates to:
  /// **'Enable Bluetooth and connect peripherals'**
  String get settingsBtToggleSub;

  /// No description provided for @settingsBtScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get settingsBtScan;

  /// No description provided for @settingsBtStopScan.
  ///
  /// In en, this message translates to:
  /// **'Stop scan'**
  String get settingsBtStopScan;

  /// No description provided for @settingsBtConnectedGroup.
  ///
  /// In en, this message translates to:
  /// **'Active devices'**
  String get settingsBtConnectedGroup;

  /// No description provided for @settingsBtPairedGroup.
  ///
  /// In en, this message translates to:
  /// **'Saved devices'**
  String get settingsBtPairedGroup;

  /// No description provided for @settingsBtAvailableGroup.
  ///
  /// In en, this message translates to:
  /// **'Available devices'**
  String get settingsBtAvailableGroup;

  /// No description provided for @settingsBtEmpty.
  ///
  /// In en, this message translates to:
  /// **'No Bluetooth devices nearby'**
  String get settingsBtEmpty;

  /// No description provided for @settingsBtPairAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get settingsBtPairAccept;

  /// No description provided for @settingsBtPairReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get settingsBtPairReject;

  /// No description provided for @settingsBtPairSubmit.
  ///
  /// In en, this message translates to:
  /// **'Pair'**
  String get settingsBtPairSubmit;

  /// No description provided for @settingsBtPinHint.
  ///
  /// In en, this message translates to:
  /// **'Enter PIN / Passkey'**
  String get settingsBtPinHint;

  /// No description provided for @settingsAppsDefaultBrowser.
  ///
  /// In en, this message translates to:
  /// **'Default browser'**
  String get settingsAppsDefaultBrowser;

  /// No description provided for @settingsAppsDefaultBrowserNone.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get settingsAppsDefaultBrowserNone;

  /// No description provided for @settingsAppsInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed applications'**
  String get settingsAppsInstalled;

  /// No description provided for @settingsAppsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} apps'**
  String settingsAppsCount(int count);

  /// No description provided for @settingsAppsFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Filter apps...'**
  String get settingsAppsFilterHint;

  /// No description provided for @settingsAppsLaunch.
  ///
  /// In en, this message translates to:
  /// **'Launch'**
  String get settingsAppsLaunch;

  /// No description provided for @settingsSoundMaster.
  ///
  /// In en, this message translates to:
  /// **'Master volume'**
  String get settingsSoundMaster;

  /// No description provided for @settingsSoundFeedback.
  ///
  /// In en, this message translates to:
  /// **'System sounds'**
  String get settingsSoundFeedback;

  /// No description provided for @settingsSoundEventSounds.
  ///
  /// In en, this message translates to:
  /// **'Play UI event sounds'**
  String get settingsSoundEventSounds;

  /// No description provided for @settingsSoundTheme.
  ///
  /// In en, this message translates to:
  /// **'Sound theme'**
  String get settingsSoundTheme;

  /// No description provided for @settingsSoundTest.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get settingsSoundTest;

  /// No description provided for @settingsModesDndDesc.
  ///
  /// In en, this message translates to:
  /// **'Silence incoming notification banners and alerts across desktop.'**
  String get settingsModesDndDesc;

  /// No description provided for @settingsDisplayBrightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get settingsDisplayBrightness;

  /// No description provided for @settingsDisplayAutoBrightness.
  ///
  /// In en, this message translates to:
  /// **'Adaptive brightness'**
  String get settingsDisplayAutoBrightness;

  /// No description provided for @settingsDisplayAutoBrightnessSub.
  ///
  /// In en, this message translates to:
  /// **'Adjust brightness automatically from ambient light sensor'**
  String get settingsDisplayAutoBrightnessSub;

  /// No description provided for @settingsDisplayResetCurve.
  ///
  /// In en, this message translates to:
  /// **'Reset adaptive curve'**
  String get settingsDisplayResetCurve;

  /// No description provided for @settingsDisplayDarkTheme.
  ///
  /// In en, this message translates to:
  /// **'Dark theme'**
  String get settingsDisplayDarkTheme;

  /// No description provided for @settingsDisplayDarkThemeSub.
  ///
  /// In en, this message translates to:
  /// **'Syncs across Marial Shell and GTK/GNOME apps'**
  String get settingsDisplayDarkThemeSub;

  /// No description provided for @settingsDisplayNightLight.
  ///
  /// In en, this message translates to:
  /// **'Night Light'**
  String get settingsDisplayNightLight;

  /// No description provided for @settingsDisplayNightLightSub.
  ///
  /// In en, this message translates to:
  /// **'Tint display warmer (4200K) to reduce blue light'**
  String get settingsDisplayNightLightSub;

  /// No description provided for @settingsDisplayAutoRotate.
  ///
  /// In en, this message translates to:
  /// **'Auto-rotate screen'**
  String get settingsDisplayAutoRotate;

  /// No description provided for @settingsDisplayAutoRotateSub.
  ///
  /// In en, this message translates to:
  /// **'Follow tablet orientation sensor'**
  String get settingsDisplayAutoRotateSub;

  /// No description provided for @settingsDisplayOrientation.
  ///
  /// In en, this message translates to:
  /// **'Screen orientation'**
  String get settingsDisplayOrientation;

  /// No description provided for @settingsDisplayOrientNormal.
  ///
  /// In en, this message translates to:
  /// **'0°'**
  String get settingsDisplayOrientNormal;

  /// No description provided for @settingsDisplayOrient90.
  ///
  /// In en, this message translates to:
  /// **'90°'**
  String get settingsDisplayOrient90;

  /// No description provided for @settingsDisplayOrient180.
  ///
  /// In en, this message translates to:
  /// **'180°'**
  String get settingsDisplayOrient180;

  /// No description provided for @settingsDisplayOrient270.
  ///
  /// In en, this message translates to:
  /// **'270°'**
  String get settingsDisplayOrient270;

  /// No description provided for @settingsDisplayRefreshRate.
  ///
  /// In en, this message translates to:
  /// **'Refresh rate'**
  String get settingsDisplayRefreshRate;

  /// No description provided for @settingsDisplayScale.
  ///
  /// In en, this message translates to:
  /// **'Display scale'**
  String get settingsDisplayScale;

  /// No description provided for @settingsDisplayUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Compositor output metadata unavailable'**
  String get settingsDisplayUnavailable;

  /// No description provided for @settingsStorageUsed.
  ///
  /// In en, this message translates to:
  /// **'Used {used} of {total}'**
  String settingsStorageUsed(String used, String total);

  /// No description provided for @settingsStorageFree.
  ///
  /// In en, this message translates to:
  /// **'{free} free'**
  String settingsStorageFree(String free);

  /// No description provided for @settingsStoragePartitions.
  ///
  /// In en, this message translates to:
  /// **'Filesystems'**
  String get settingsStoragePartitions;

  /// No description provided for @settingsStorageClipboard.
  ///
  /// In en, this message translates to:
  /// **'Clipboard database'**
  String get settingsStorageClipboard;

  /// No description provided for @settingsStorageClipboardSub.
  ///
  /// In en, this message translates to:
  /// **'SQLite store size: {size}'**
  String settingsStorageClipboardSub(String size);

  /// No description provided for @settingsStorageClearClipboard.
  ///
  /// In en, this message translates to:
  /// **'Clear unpinned'**
  String get settingsStorageClearClipboard;

  /// No description provided for @settingsStorageClipboardCleared.
  ///
  /// In en, this message translates to:
  /// **'Cleared unpinned clipboard entries'**
  String get settingsStorageClipboardCleared;

  /// No description provided for @settingsBatteryLevel.
  ///
  /// In en, this message translates to:
  /// **'{pct}%'**
  String settingsBatteryLevel(int pct);

  /// No description provided for @settingsBatteryPowerRate.
  ///
  /// In en, this message translates to:
  /// **'Power draw'**
  String get settingsBatteryPowerRate;

  /// No description provided for @settingsBatteryTemp.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get settingsBatteryTemp;

  /// No description provided for @settingsBatteryHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get settingsBatteryHealth;

  /// No description provided for @settingsBatteryProfile.
  ///
  /// In en, this message translates to:
  /// **'Power mode'**
  String get settingsBatteryProfile;

  /// No description provided for @settingsBatteryChargeLimit.
  ///
  /// In en, this message translates to:
  /// **'Charge limit'**
  String get settingsBatteryChargeLimit;

  /// No description provided for @settingsBatteryChargeThresholds.
  ///
  /// In en, this message translates to:
  /// **'Charge thresholds'**
  String get settingsBatteryChargeThresholds;

  /// No description provided for @settingsBatteryChargeRangeSub.
  ///
  /// In en, this message translates to:
  /// **'Start below {start}%, stop at {end}%'**
  String settingsBatteryChargeRangeSub(int start, int end);

  /// No description provided for @settingsBatteryChargeEndSub.
  ///
  /// In en, this message translates to:
  /// **'Stop charging at {end}%'**
  String settingsBatteryChargeEndSub(int end);

  /// No description provided for @settingsBatteryChargeApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get settingsBatteryChargeApply;

  /// No description provided for @settingsBatteryChargeApplying.
  ///
  /// In en, this message translates to:
  /// **'Applying…'**
  String get settingsBatteryChargeApplying;

  /// No description provided for @settingsBatteryChargeReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get settingsBatteryChargeReset;

  /// No description provided for @settingsBatteryChargeApplied.
  ///
  /// In en, this message translates to:
  /// **'Charge thresholds updated'**
  String get settingsBatteryChargeApplied;

  /// No description provided for @settingsBatteryChargeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update thresholds'**
  String get settingsBatteryChargeFailed;

  /// No description provided for @settingsBatteryScaleToLimit.
  ///
  /// In en, this message translates to:
  /// **'Scale percentage to charge limit'**
  String get settingsBatteryScaleToLimit;

  /// No description provided for @settingsBatteryScaleToLimitSub.
  ///
  /// In en, this message translates to:
  /// **'Map max threshold ({end}%) to 100%'**
  String settingsBatteryScaleToLimitSub(int end);

  /// No description provided for @settingsBatteryDevices.
  ///
  /// In en, this message translates to:
  /// **'Attached batteries'**
  String get settingsBatteryDevices;

  /// No description provided for @settingsSystemLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsSystemLanguage;

  /// No description provided for @settingsSystemLangSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get settingsSystemLangSystem;

  /// No description provided for @settingsSystemLangZh.
  ///
  /// In en, this message translates to:
  /// **'中文 (简体)'**
  String get settingsSystemLangZh;

  /// No description provided for @settingsSystemLangEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsSystemLangEn;

  /// No description provided for @settingsSystemPowerKey.
  ///
  /// In en, this message translates to:
  /// **'Power button short press'**
  String get settingsSystemPowerKey;

  /// No description provided for @settingsSystemPowerScreen.
  ///
  /// In en, this message translates to:
  /// **'Toggle screen'**
  String get settingsSystemPowerScreen;

  /// No description provided for @settingsSystemPowerSuspend.
  ///
  /// In en, this message translates to:
  /// **'Suspend'**
  String get settingsSystemPowerSuspend;

  /// No description provided for @settingsSystemPowerLock.
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get settingsSystemPowerLock;

  /// No description provided for @settingsSystemPowerMenu.
  ///
  /// In en, this message translates to:
  /// **'Power menu'**
  String get settingsSystemPowerMenu;

  /// No description provided for @settingsSystemDateTime.
  ///
  /// In en, this message translates to:
  /// **'Date & time'**
  String get settingsSystemDateTime;

  /// No description provided for @settingsSystemTimezone.
  ///
  /// In en, this message translates to:
  /// **'Time zone'**
  String get settingsSystemTimezone;

  /// No description provided for @settingsAboutModel.
  ///
  /// In en, this message translates to:
  /// **'Device model'**
  String get settingsAboutModel;

  /// No description provided for @settingsAboutOs.
  ///
  /// In en, this message translates to:
  /// **'Operating system'**
  String get settingsAboutOs;

  /// No description provided for @settingsAboutKernel.
  ///
  /// In en, this message translates to:
  /// **'Kernel'**
  String get settingsAboutKernel;

  /// No description provided for @settingsAboutCpu.
  ///
  /// In en, this message translates to:
  /// **'Processor'**
  String get settingsAboutCpu;

  /// No description provided for @settingsAboutMemory.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get settingsAboutMemory;

  /// No description provided for @settingsAboutDisplayInfo.
  ///
  /// In en, this message translates to:
  /// **'Primary display'**
  String get settingsAboutDisplayInfo;

  /// No description provided for @settingsAboutDesktop.
  ///
  /// In en, this message translates to:
  /// **'Desktop shell'**
  String get settingsAboutDesktop;

  /// No description provided for @settingsAboutHostname.
  ///
  /// In en, this message translates to:
  /// **'Host name'**
  String get settingsAboutHostname;

  /// No description provided for @settingsAboutUptime.
  ///
  /// In en, this message translates to:
  /// **'Up time'**
  String get settingsAboutUptime;

  /// No description provided for @settingsSystemInteraction.
  ///
  /// In en, this message translates to:
  /// **'Input & gestures'**
  String get settingsSystemInteraction;

  /// No description provided for @settingsSystemInteractionSub.
  ///
  /// In en, this message translates to:
  /// **'Manage mouse and touch input behavior'**
  String get settingsSystemInteractionSub;

  /// No description provided for @settingsInteractionMappingTitle.
  ///
  /// In en, this message translates to:
  /// **'Unified cross-input mapping'**
  String get settingsInteractionMappingTitle;

  /// No description provided for @settingsInteractionMapPrimary.
  ///
  /// In en, this message translates to:
  /// **'Primary · Left click ↔ Touch tap'**
  String get settingsInteractionMapPrimary;

  /// No description provided for @settingsInteractionMapSecondary.
  ///
  /// In en, this message translates to:
  /// **'Secondary · Right click ↔ Touch long-press'**
  String get settingsInteractionMapSecondary;

  /// No description provided for @settingsInteractionMapScroll.
  ///
  /// In en, this message translates to:
  /// **'Scroll & scrub · Mouse wheel ↔ Touch swipe'**
  String get settingsInteractionMapScroll;

  /// No description provided for @settingsInteractionSectionSecondary.
  ///
  /// In en, this message translates to:
  /// **'Secondary actions'**
  String get settingsInteractionSectionSecondary;

  /// No description provided for @settingsInteractionRightClick.
  ///
  /// In en, this message translates to:
  /// **'Right-click triggers secondary action'**
  String get settingsInteractionRightClick;

  /// No description provided for @settingsInteractionRightClickSub.
  ///
  /// In en, this message translates to:
  /// **'Open menus, tile details, or settings via mouse right-click'**
  String get settingsInteractionRightClickSub;

  /// No description provided for @settingsInteractionLongPress.
  ///
  /// In en, this message translates to:
  /// **'Touch long-press triggers secondary action'**
  String get settingsInteractionLongPress;

  /// No description provided for @settingsInteractionLongPressSub.
  ///
  /// In en, this message translates to:
  /// **'Use touch/stylus hold as the equivalent of right-click'**
  String get settingsInteractionLongPressSub;

  /// No description provided for @settingsInteractionLongPressDelay.
  ///
  /// In en, this message translates to:
  /// **'Long-press delay'**
  String get settingsInteractionLongPressDelay;

  /// No description provided for @settingsInteractionDelayFast.
  ///
  /// In en, this message translates to:
  /// **'Fast (300 ms)'**
  String get settingsInteractionDelayFast;

  /// No description provided for @settingsInteractionDelayDefault.
  ///
  /// In en, this message translates to:
  /// **'Default (450 ms)'**
  String get settingsInteractionDelayDefault;

  /// No description provided for @settingsInteractionDelaySlow.
  ///
  /// In en, this message translates to:
  /// **'Long (650 ms)'**
  String get settingsInteractionDelaySlow;

  /// No description provided for @settingsInteractionSectionWheel.
  ///
  /// In en, this message translates to:
  /// **'Mouse wheel & touch drag'**
  String get settingsInteractionSectionWheel;

  /// No description provided for @settingsInteractionWheelControls.
  ///
  /// In en, this message translates to:
  /// **'Wheel adjusts sliders & workspace pager'**
  String get settingsInteractionWheelControls;

  /// No description provided for @settingsInteractionWheelControlsSub.
  ///
  /// In en, this message translates to:
  /// **'Adjust brightness/volume sliders and switch workspaces via wheel'**
  String get settingsInteractionWheelControlsSub;

  /// No description provided for @settingsInteractionWheelReverse.
  ///
  /// In en, this message translates to:
  /// **'Reverse wheel direction'**
  String get settingsInteractionWheelReverse;

  /// No description provided for @settingsInteractionWheelReverseSub.
  ///
  /// In en, this message translates to:
  /// **'Invert wheel step direction on sliders and workspace strips'**
  String get settingsInteractionWheelReverseSub;

  /// No description provided for @settingsInteractionWheelSensitivity.
  ///
  /// In en, this message translates to:
  /// **'Slider wheel sensitivity'**
  String get settingsInteractionWheelSensitivity;

  /// No description provided for @settingsInteractionSectionGestures.
  ///
  /// In en, this message translates to:
  /// **'Touchscreen gestures'**
  String get settingsInteractionSectionGestures;

  /// No description provided for @settingsInteractionEdgeBack.
  ///
  /// In en, this message translates to:
  /// **'Left-edge swipe back'**
  String get settingsInteractionEdgeBack;

  /// No description provided for @settingsInteractionEdgeBackSub.
  ///
  /// In en, this message translates to:
  /// **'Swipe inward from left edge in narrow layouts to navigate back'**
  String get settingsInteractionEdgeBackSub;

  /// No description provided for @settingsInteractionSectionVirtualKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Virtual keyboard'**
  String get settingsInteractionSectionVirtualKeyboard;

  /// No description provided for @settingsInteractionVirtualKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Enable virtual keyboard'**
  String get settingsInteractionVirtualKeyboard;

  /// No description provided for @settingsInteractionVirtualKeyboardSub.
  ///
  /// In en, this message translates to:
  /// **'Hide the top bar keyboard button and disable auto-popup when turned off'**
  String get settingsInteractionVirtualKeyboardSub;

  /// No description provided for @settingsInteractionReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to defaults'**
  String get settingsInteractionReset;

  /// No description provided for @netDetailIpv4.
  ///
  /// In en, this message translates to:
  /// **'IPv4 Address'**
  String get netDetailIpv4;

  /// No description provided for @netDetailIpv6.
  ///
  /// In en, this message translates to:
  /// **'IPv6 Address'**
  String get netDetailIpv6;

  /// No description provided for @netDetailDns.
  ///
  /// In en, this message translates to:
  /// **'DNS'**
  String get netDetailDns;

  /// No description provided for @netDetailMac.
  ///
  /// In en, this message translates to:
  /// **'MAC Address'**
  String get netDetailMac;

  /// No description provided for @netDetailBssid.
  ///
  /// In en, this message translates to:
  /// **'Router BSSID'**
  String get netDetailBssid;

  /// No description provided for @netDetailSignal.
  ///
  /// In en, this message translates to:
  /// **'Signal strength'**
  String get netDetailSignal;

  /// No description provided for @netDetailLinkSpeed.
  ///
  /// In en, this message translates to:
  /// **'Link speed'**
  String get netDetailLinkSpeed;

  /// No description provided for @netDetailFrequency.
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get netDetailFrequency;

  /// No description provided for @netChannel.
  ///
  /// In en, this message translates to:
  /// **'Ch {channel}'**
  String netChannel(int channel);

  /// No description provided for @netGlanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Connection overview'**
  String get netGlanceTitle;

  /// No description provided for @netGlanceSignal.
  ///
  /// In en, this message translates to:
  /// **'Signal'**
  String get netGlanceSignal;

  /// No description provided for @netGlanceSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get netGlanceSpeed;

  /// No description provided for @netGlanceBand.
  ///
  /// In en, this message translates to:
  /// **'Band'**
  String get netGlanceBand;

  /// No description provided for @netCopiedValue.
  ///
  /// In en, this message translates to:
  /// **'Copied {label}'**
  String netCopiedValue(String label);

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @polkitTitle.
  ///
  /// In en, this message translates to:
  /// **'Administrator authentication required'**
  String get polkitTitle;

  /// No description provided for @polkitAuthenticate.
  ///
  /// In en, this message translates to:
  /// **'Authenticate'**
  String get polkitAuthenticate;

  /// No description provided for @polkitDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get polkitDetails;

  /// No description provided for @settingsCatAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsCatAccount;

  /// No description provided for @settingsCatAccountSub.
  ///
  /// In en, this message translates to:
  /// **'Avatar, display name and password'**
  String get settingsCatAccountSub;

  /// No description provided for @settingsAccountPickAvatar.
  ///
  /// In en, this message translates to:
  /// **'Choose avatar'**
  String get settingsAccountPickAvatar;

  /// No description provided for @settingsAccountPickFile.
  ///
  /// In en, this message translates to:
  /// **'Choose file'**
  String get settingsAccountPickFile;

  /// No description provided for @settingsAccountChangePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get settingsAccountChangePassword;

  /// No description provided for @settingsAccountChangePasswordSub.
  ///
  /// In en, this message translates to:
  /// **'Change current account password'**
  String get settingsAccountChangePasswordSub;

  /// No description provided for @settingsAccountNewPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get settingsAccountNewPassword;

  /// No description provided for @settingsAccountConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm new password'**
  String get settingsAccountConfirmPassword;

  /// No description provided for @settingsAccountPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get settingsAccountPasswordMismatch;

  /// No description provided for @settingsAccountPasswordChanged.
  ///
  /// In en, this message translates to:
  /// **'Password updated'**
  String get settingsAccountPasswordChanged;

  /// No description provided for @settingsAccountPasswordChangeFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update password'**
  String get settingsAccountPasswordChangeFailed;

  /// No description provided for @settingsAppsDefaultFileManager.
  ///
  /// In en, this message translates to:
  /// **'Default file manager'**
  String get settingsAppsDefaultFileManager;

  /// No description provided for @greeterTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get greeterTitle;

  /// No description provided for @greeterSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get greeterSignIn;

  /// No description provided for @greeterSession.
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get greeterSession;

  /// No description provided for @greeterNoSessions.
  ///
  /// In en, this message translates to:
  /// **'No sessions found'**
  String get greeterNoSessions;

  /// No description provided for @greeterSwitchUser.
  ///
  /// In en, this message translates to:
  /// **'Switch account'**
  String get greeterSwitchUser;

  /// No description provided for @greeterOtherUser.
  ///
  /// In en, this message translates to:
  /// **'Other user'**
  String get greeterOtherUser;

  /// No description provided for @greeterUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get greeterUsernameHint;

  /// No description provided for @greeterAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed, try again'**
  String get greeterAuthFailed;

  /// No description provided for @greeterPreviewBadge.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get greeterPreviewBadge;

  /// No description provided for @greeterPower.
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get greeterPower;

  /// No description provided for @greeterSuspend.
  ///
  /// In en, this message translates to:
  /// **'Suspend'**
  String get greeterSuspend;

  /// No description provided for @greeterReboot.
  ///
  /// In en, this message translates to:
  /// **'Reboot'**
  String get greeterReboot;

  /// No description provided for @greeterPowerOff.
  ///
  /// In en, this message translates to:
  /// **'Power off'**
  String get greeterPowerOff;

  /// No description provided for @greeterConfirmPrompt.
  ///
  /// In en, this message translates to:
  /// **'Tap again to {action}'**
  String greeterConfirmPrompt(String action);

  /// No description provided for @settingsDisplayMultiMode.
  ///
  /// In en, this message translates to:
  /// **'Multi-display mode'**
  String get settingsDisplayMultiMode;

  /// No description provided for @settingsDisplayModeExtend.
  ///
  /// In en, this message translates to:
  /// **'Extend'**
  String get settingsDisplayModeExtend;

  /// No description provided for @settingsDisplayModeMirror.
  ///
  /// In en, this message translates to:
  /// **'Mirror'**
  String get settingsDisplayModeMirror;

  /// No description provided for @settingsDisplayModeInternalOnly.
  ///
  /// In en, this message translates to:
  /// **'Built-in only'**
  String get settingsDisplayModeInternalOnly;

  /// No description provided for @settingsDisplayModeExternalOnly.
  ///
  /// In en, this message translates to:
  /// **'External only'**
  String get settingsDisplayModeExternalOnly;

  /// No description provided for @settingsDisplayArrangement.
  ///
  /// In en, this message translates to:
  /// **'Arrangement & position'**
  String get settingsDisplayArrangement;

  /// No description provided for @settingsDisplayArrangementHint.
  ///
  /// In en, this message translates to:
  /// **'Drag displays to arrange; snaps to edges and midpoints'**
  String get settingsDisplayArrangementHint;

  /// No description provided for @settingsDisplayPosLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get settingsDisplayPosLeft;

  /// No description provided for @settingsDisplayPosRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get settingsDisplayPosRight;

  /// No description provided for @settingsDisplayPosAbove.
  ///
  /// In en, this message translates to:
  /// **'Above'**
  String get settingsDisplayPosAbove;

  /// No description provided for @settingsDisplayPosBelow.
  ///
  /// In en, this message translates to:
  /// **'Below'**
  String get settingsDisplayPosBelow;

  /// No description provided for @settingsDisplayAlignStart.
  ///
  /// In en, this message translates to:
  /// **'Align start'**
  String get settingsDisplayAlignStart;

  /// No description provided for @settingsDisplayAlignCenter.
  ///
  /// In en, this message translates to:
  /// **'Center'**
  String get settingsDisplayAlignCenter;

  /// No description provided for @settingsDisplayAlignEnd.
  ///
  /// In en, this message translates to:
  /// **'Align end'**
  String get settingsDisplayAlignEnd;

  /// No description provided for @settingsDisplayResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get settingsDisplayResolution;

  /// No description provided for @settingsDisplayInternal.
  ///
  /// In en, this message translates to:
  /// **'Built-in display'**
  String get settingsDisplayInternal;

  /// No description provided for @settingsDisplayExternal.
  ///
  /// In en, this message translates to:
  /// **'External display'**
  String get settingsDisplayExternal;

  /// No description provided for @settingsDisplayDisabled.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsDisplayDisabled;

  /// No description provided for @settingsDisplayMirrorHint.
  ///
  /// In en, this message translates to:
  /// **'Mirroring built-in display to external monitor'**
  String get settingsDisplayMirrorHint;

  /// No description provided for @settingsDisplayPrimary.
  ///
  /// In en, this message translates to:
  /// **'Primary display'**
  String get settingsDisplayPrimary;

  /// No description provided for @settingsDisplayPrimarySub.
  ///
  /// In en, this message translates to:
  /// **'Sets the main display for the Marial bar'**
  String get settingsDisplayPrimarySub;

  /// No description provided for @settingsDisplayShellOnSecondary.
  ///
  /// In en, this message translates to:
  /// **'Show Marial bar on secondary displays'**
  String get settingsDisplayShellOnSecondary;

  /// No description provided for @settingsDisplayShellOnSecondarySub.
  ///
  /// In en, this message translates to:
  /// **'Display the top bar on connected secondary screens'**
  String get settingsDisplayShellOnSecondarySub;

  /// No description provided for @settingsWallpaperBarBlur.
  ///
  /// In en, this message translates to:
  /// **'Top bar background blur'**
  String get settingsWallpaperBarBlur;

  /// No description provided for @settingsWallpaperBarBlurSub.
  ///
  /// In en, this message translates to:
  /// **'Use solid dynamic theme surfaces on the top bar when off'**
  String get settingsWallpaperBarBlurSub;

  /// No description provided for @settingsWallpaperPanelBlur.
  ///
  /// In en, this message translates to:
  /// **'Panel background blur'**
  String get settingsWallpaperPanelBlur;

  /// No description provided for @settingsWallpaperPanelBlurSub.
  ///
  /// In en, this message translates to:
  /// **'Use solid dynamic theme surfaces on control center and popups when off'**
  String get settingsWallpaperPanelBlurSub;

  /// No description provided for @settingsWallpaperSyncSecondary.
  ///
  /// In en, this message translates to:
  /// **'Sync primary wallpaper to secondary displays'**
  String get settingsWallpaperSyncSecondary;

  /// No description provided for @settingsWallpaperSyncSecondarySub.
  ///
  /// In en, this message translates to:
  /// **'Use the same wallpaper across connected secondary displays'**
  String get settingsWallpaperSyncSecondarySub;

  /// No description provided for @settingsDisplayConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep display changes?'**
  String get settingsDisplayConfirmTitle;

  /// No description provided for @settingsDisplayConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Reverting to previous settings in {seconds}s if not confirmed.'**
  String settingsDisplayConfirmBody(int seconds);

  /// No description provided for @settingsDisplayKeepChanges.
  ///
  /// In en, this message translates to:
  /// **'Keep changes'**
  String get settingsDisplayKeepChanges;

  /// No description provided for @settingsDisplayRevert.
  ///
  /// In en, this message translates to:
  /// **'Revert'**
  String get settingsDisplayRevert;

  /// No description provided for @settingsDisplaySaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get settingsDisplaySaveChanges;

  /// No description provided for @settingsDisplayDiscardChanges.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get settingsDisplayDiscardChanges;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
