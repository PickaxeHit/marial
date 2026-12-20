// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get launcherCategoryRecent => '最近';

  @override
  String get launcherCategoryAll => '全部';

  @override
  String get launcherCategoryOffice => '办公';

  @override
  String get launcherCategoryGame => '游戏';

  @override
  String get launcherCategoryNetwork => '网络';

  @override
  String get launcherCategoryAudioVideo => '影音';

  @override
  String get launcherCategoryGraphics => '图像';

  @override
  String get launcherCategoryDevelopment => '开发';

  @override
  String get launcherCategoryEducation => '教育';

  @override
  String get launcherCategoryScience => '科学';

  @override
  String get launcherCategoryHealth => '健康';

  @override
  String get launcherCategoryAndroid => 'Android';

  @override
  String get launcherCategorySettings => '设置';

  @override
  String get launcherCategorySystem => '系统';

  @override
  String get launcherCategoryUtility => '工具';

  @override
  String launcherSearchHint(String category) {
    return '在「$category」中搜索…';
  }

  @override
  String get launcherNoMatches => '当前页未找到匹配应用';

  @override
  String get launcherLoading => '正在加载应用...';

  @override
  String get launcherEmptyRecent => '暂无最近打开的应用';

  @override
  String get launcherEmptyCategory => '该分类下暂无应用';

  @override
  String get pagerEmptyWorkspace => '空白工作区';

  @override
  String get pagerWindowFallback => '窗口';

  @override
  String get trayHideInTray => '隐藏到托盘';

  @override
  String get trayShowInBar => '显示到顶栏';

  @override
  String get trayStatusAttention => '需要关注';

  @override
  String get trayStatusPassive => '后台运行';

  @override
  String get trayStatusActive => '运行中';

  @override
  String get hudMute => '静音';

  @override
  String get hudRotateScreen => '旋转屏幕';

  @override
  String get vkbTextEditTitle => '文本编辑';

  @override
  String get vkbCompactChip => '简';

  @override
  String get vkbReset => '重置';

  @override
  String get vkbWordSep => '\'词';

  @override
  String get vkbSpacePinyin => '拼音';

  @override
  String get vkbSpaceEnglish => 'QWERTY';

  @override
  String get vkbSpaceTklEnglish => 'Space';

  @override
  String get vkbSelect => '选择';

  @override
  String get vkbSelectAll => '全选';

  @override
  String get vkbCopy => '复制';

  @override
  String get vkbPaste => '粘贴';

  @override
  String get vkbReturn => '返回';

  @override
  String get vkbLangToggle => '中/En';

  @override
  String get qsTileInternet => '网络';

  @override
  String get qsTileBluetooth => '蓝牙';

  @override
  String get qsTileDnd => '勿扰模式';

  @override
  String get qsTileDarkTheme => '深色主题';

  @override
  String get qsTileAutoRotate => '自动旋转';

  @override
  String get qsTileNightLight => '夜间护眼';

  @override
  String get qsTileBattery => '电池';

  @override
  String get qsTileAudio => '声音';

  @override
  String get qsNotConnected => '未连接';

  @override
  String get qsConnected => '已连接';

  @override
  String get qsDisconnected => '未连接';

  @override
  String qsConnectedExtra(int count) {
    return '已连接 · +$count';
  }

  @override
  String qsBluetoothDevicesCount(int count) {
    return '$count 台设备';
  }

  @override
  String qsBatteryPercentTitle(int percent) {
    return '电池 · $percent%';
  }

  @override
  String get qsOff => '已关闭';

  @override
  String get qsScanning => '正在扫描...';

  @override
  String get qsEditEmptyHint => '点击下方 + 添加磁贴';

  @override
  String get qsEditTitle => '编辑磁贴';

  @override
  String get qsEditRemove => '移除';

  @override
  String get qsEditHint => '点按选中调整大小 · 长按拖动排序';

  @override
  String get qsEditReleaseToHide => '松手隐藏磁贴';

  @override
  String get qsEditHiddenTiles => '已隐藏磁贴';

  @override
  String get qsEditHiddenEmptyHint => '拖到此处或点击移除以隐藏';

  @override
  String get qsResetAutoCurve => '重置自动曲线';

  @override
  String get qsResetAutoCurveSub => '恢复默认亮度调节曲线';

  @override
  String get qsLightBuiltIn => '内屏亮度';

  @override
  String get qsLightExternal => '外接显示器';

  @override
  String get qsLightFlashlight => '手电筒';

  @override
  String get qsLightKeyboard => '键盘背光';

  @override
  String qsLightAutoPct(int percent) {
    return '自动 · $percent%';
  }

  @override
  String qsLightInternalPct(int percent) {
    return '内屏 · $percent%';
  }

  @override
  String qsLightExternalPct(int percent) {
    return 'USB-C 显示器 · $percent%';
  }

  @override
  String get qsLightTorchOff => '手电 · 已关闭';

  @override
  String qsLightTorchPct(int percent) {
    return '手电 · $percent%';
  }

  @override
  String qsLightBacklightPct(int percent) {
    return '背光 · $percent%';
  }

  @override
  String get qsPowerOff => '关机';

  @override
  String get qsPowerOffSub => '关闭设备电源';

  @override
  String get qsReboot => '重启';

  @override
  String get qsRebootSub => '重新启动系统';

  @override
  String get qsSuspend => '休眠';

  @override
  String get qsSuspendSub => '睡眠并节省电量';

  @override
  String get qsLock => '锁屏';

  @override
  String get qsLockSub => '锁定当前会话';

  @override
  String get qsLogOut => '注销';

  @override
  String get qsLogOutSub => '结束当前会话';

  @override
  String get qsPowerConfirm => '再次点击以确认';

  @override
  String get settingsEditDevice => '编辑';

  @override
  String get settingsWifiAutoConnect => '自动连接';

  @override
  String get settingsWifiPriority => '连接优先级';

  @override
  String get settingsWifiIpMode => 'IPv4 设置';

  @override
  String get settingsWifiIpDhcp => '自动（DHCP）';

  @override
  String get settingsWifiIpManual => '手动';

  @override
  String get settingsWifiIpAddress => 'IPv4 地址/掩码（如 192.168.1.50/24）';

  @override
  String get settingsWifiNewPassword => '新密码（留空则保持不变）';

  @override
  String get settingsBtAlias => '设备名称';

  @override
  String get settingsBtTrusted => '信任此设备';

  @override
  String get settingsBtBlocked => '屏蔽此设备';

  @override
  String get settingsBtAudioProfile => '音频配置文件';

  @override
  String get settingsActionSave => '保存';

  @override
  String get settingsSystemIme => '输入法';

  @override
  String get settingsSystemImeSub => '管理 fcitx5 输入方案与键盘布局';

  @override
  String get settingsImeEnabled => '启用输入法';

  @override
  String get settingsImeUnavailable => '未检测到正在运行的 fcitx5';

  @override
  String get settingsImeReload => '重载 fcitx5 配置';

  @override
  String get settingsImeActiveGroup => '已启用的输入方案';

  @override
  String get settingsImeAddMethod => '添加输入方案';

  @override
  String get settingsImeSearchHint => '搜索输入方案或语言...';

  @override
  String get settingsImeLayoutOverride => '键盘布局覆盖';

  @override
  String get settingsImeLayoutHint => '留空则使用分组默认布局（如 us、dvorak）';

  @override
  String get settingsImeGlobalConfig => '全局输入法设置';

  @override
  String get settingsImeGlobalConfigSub => '切换快捷键、共享状态、预编辑等';

  @override
  String get settingsImePopupSection => '实体键盘候选框';

  @override
  String get settingsImePopupEnabled => '光标跟随候选框';

  @override
  String get settingsImePopupEnabledSub => '未打开虚拟键盘时在光标处显示候选词';

  @override
  String get settingsImePopupDirection => '候选词排列方向';

  @override
  String get settingsImePopupHorizontal => '横向';

  @override
  String get settingsImePopupVertical => '纵向';

  @override
  String get settingsImePageSize => '每页候选词数量';

  @override
  String get settingsImeAddons => '附加组件（云拼音、标点等）';

  @override
  String get settingsImeConfigure => '配置';

  @override
  String get settingsShortcutCapture => '捕获按键';

  @override
  String get settingsShortcutUnset => '未设置';

  @override
  String get settingsShortcutPressHint => '请按下要设置的快捷键组合...';

  @override
  String get settingsShortcutCapturedHint => '已松开按键，可确认或重新捕获';

  @override
  String get settingsShortcutRetry => '重新捕获';

  @override
  String get settingsShortcutConfirm => '确认';

  @override
  String get settingsCatWallpaper => '壁纸与风格';

  @override
  String get settingsCatWallpaperSub => '壁纸与主题色';

  @override
  String get settingsWallpaperColorSection => '主题配色';

  @override
  String get settingsWallpaperColorDynamic => '跟随壁纸';

  @override
  String get settingsWallpaperColorFixed => '固定主题色';

  @override
  String get settingsWallpaperPresetsSection => '预设壁纸';

  @override
  String get settingsWallpaperCustomSection => '本地壁纸';

  @override
  String get settingsWallpaperCustomPath => '本地图片路径';

  @override
  String get settingsWallpaperApply => '应用';

  @override
  String get settingsWallpaperResetPreset => '恢复预设壁纸';

  @override
  String get settingsWallpaperFileMissing => '未找到该图片文件';

  @override
  String get notifCenterTitle => '通知';

  @override
  String get notifClearAll => '全部清除';

  @override
  String get notifEmpty => '暂无通知';

  @override
  String get notifJustNow => '刚刚';

  @override
  String notifMinutesAgo(int count) {
    return '$count分钟前';
  }

  @override
  String notifHoursAgo(int count) {
    return '$count小时前';
  }

  @override
  String get calendarToday => '今天';

  @override
  String calendarDaysFromNow(int count) {
    return '$count天后';
  }

  @override
  String calendarDaysAgo(int count) {
    return '$count天前';
  }

  @override
  String get lockSwipeUpHint => '向上滑动解锁';

  @override
  String get settingsTimeTitle => '日期与时间';

  @override
  String get settingsTimeSub => '时区、NTP 自动同步与系统时钟';

  @override
  String get settingsTimeAutoNtp => '自动通过网络同步时间 (NTP)';

  @override
  String get settingsTimeAutoNtpSub => '使用网络时间服务器自动校准';

  @override
  String get settingsTimeNtpSynced => 'NTP 已同步';

  @override
  String get settingsTimeNtpSyncing => 'NTP 已开启';

  @override
  String get settingsTimeManual => '手动';

  @override
  String get settingsTimeTimezone => '时区';

  @override
  String get settingsTimeSetDate => '设置日期';

  @override
  String get settingsTimeSetTime => '设置时间';

  @override
  String get settingsTimeUse24Hour => '使用 24 小时制';

  @override
  String get settingsTimeMapHint => '点击世界地图或搜索选择时区';

  @override
  String get settingsTimeRegion => '地域';

  @override
  String get settingsTimeZoneCity => '时区';

  @override
  String get lockTapToUnlock => '轻触解锁';

  @override
  String get lockPasswordHint => '输入密码';

  @override
  String get lockPwEmpty => '请输入密码';

  @override
  String get lockPwWrong => '密码错误，请重试';

  @override
  String get lockSwitchUser => '切换用户';

  @override
  String get lockSwitchUserFailed => '无法切换到登录管理器';

  @override
  String get lockSoftKeyboard => '软键盘';

  @override
  String get settingsLockProfileTitle => '锁屏';

  @override
  String get settingsLockProfileSub => '解锁密码与锁屏安全';

  @override
  String get settingsLockSecuritySection => '锁屏安全';

  @override
  String get settingsLockRequirePassword => '需要密码解锁';

  @override
  String get settingsLockRequirePasswordOnSub => '轻触锁屏后输入系统密码解锁';

  @override
  String get settingsLockRequirePasswordOffSub => '直接上滑即可解锁';

  @override
  String get settingsLockDisplayName => '显示名';

  @override
  String get settingsLockSaved => '已保存';

  @override
  String get settingsLockAvatarSection => '头像';

  @override
  String get settingsLockAvatarPath => '本地图片路径';

  @override
  String get settingsLockAvatarClear => '使用首字母占位';

  @override
  String get qsAudioOutputs => '输出设备';

  @override
  String get qsAudioInputs => '输入设备';

  @override
  String get audioTransportBluetooth => '蓝牙';

  @override
  String get audioTransportUsb => 'USB';

  @override
  String get audioTransportBuiltIn => '内置';

  @override
  String get audioDirInput => '输入';

  @override
  String get audioDirOutput => '输出';

  @override
  String get qsTooltipDisconnect => '断开连接';

  @override
  String get qsTooltipHideDetails => '收起详情';

  @override
  String get qsTooltipDetails => '详情';

  @override
  String get qsTooltipScan => '扫描';

  @override
  String get qsActionForget => '忘记';

  @override
  String get qsWifiTurnOnHint => '打开 Wi-Fi 以扫描网络';

  @override
  String get qsBtTurnOnHint => '打开蓝牙以发现设备';

  @override
  String get qsWifiScanning => '正在扫描网络...';

  @override
  String get qsBtScanning => '正在搜索附近设备...';

  @override
  String get qsWifiNoneFound => '未发现其他网络';

  @override
  String get qsBtNoneFound => '未发现附近设备';

  @override
  String get qsWifiPasswordHint => '输入密码';

  @override
  String get qsActionCancel => '取消';

  @override
  String get qsActionConnect => '连接';

  @override
  String qsBtEnterPasskeyOn(String device) {
    return '请在 $device 上输入配对码';
  }

  @override
  String qsBtEnterPinFor(String device) {
    return '请输入 $device 的 PIN 码';
  }

  @override
  String qsBtPairWithConfirm(String device) {
    return '是否与 $device 配对？';
  }

  @override
  String get qsBtPasskeyHint => '6 位配对码';

  @override
  String get qsBtPinHint => 'PIN 码';

  @override
  String get qsActionDismiss => '忽略';

  @override
  String get qsActionPair => '配对';

  @override
  String get qsStatusPairing => '配对中...';

  @override
  String get qsStatusConnecting => '连接中...';

  @override
  String get batteryProfilePowerSaver => '省电';

  @override
  String get batteryProfilePerformance => '性能';

  @override
  String get batteryProfileBalanced => '均衡';

  @override
  String get batteryNoneDetected => '未检测到电池';

  @override
  String get batteryPowerMode => '电源模式';

  @override
  String get batteryNoDevices => '暂无电源设备';

  @override
  String batteryHealth(int percent) {
    return '健康度 $percent%';
  }

  @override
  String batteryCycles(int count) {
    return '$count 次循环';
  }

  @override
  String get batteryCharging => '正在充电';

  @override
  String batteryChargingEta(String duration) {
    return '充电中 · 约 $duration 充满';
  }

  @override
  String get batteryDischarging => '使用电池';

  @override
  String batteryDischargingEta(String duration) {
    return '剩余可用 · $duration';
  }

  @override
  String get batteryFullyCharged => '已充满';

  @override
  String get batteryPendingCharge => '已接通电源 · 暂停充电';

  @override
  String get batteryPendingDischarge => '正在使用电池';

  @override
  String get batteryEmpty => '电量耗尽';

  @override
  String batteryDurationHoursMins(int hours, int minutes) {
    return '$hours 小时 $minutes 分钟';
  }

  @override
  String batteryDurationHours(int hours) {
    return '$hours 小时';
  }

  @override
  String batteryDurationMins(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get batteryWirelessCharger => '无线充电';

  @override
  String get batteryUsbCPower => 'USB-C 电源';

  @override
  String get batteryMainBattery => '主电池';

  @override
  String get batteryStylus => '手写笔';

  @override
  String get btKindAudio => '音频';

  @override
  String get btKindMouse => '鼠标';

  @override
  String get btKindKeyboard => '键盘';

  @override
  String get btKindStylus => '手写笔';

  @override
  String get btKindPhone => '手机';

  @override
  String get btKindController => '手柄';

  @override
  String get btKindInput => '输入设备';

  @override
  String get btKindOther => '蓝牙设备';

  @override
  String get btStatusConnected => '已连接';

  @override
  String get btStatusPaired => '已配对';

  @override
  String get btStatusAvailable => '可配对';

  @override
  String get btDetailAddress => '地址';

  @override
  String get btDetailType => '类型';

  @override
  String get btDetailBattery => '电量';

  @override
  String get btDetailStatus => '状态';

  @override
  String btErrPairingCancelled(String name) {
    return '已取消与 $name 配对';
  }

  @override
  String btErrPairingFailed(String name) {
    return '与 $name 配对失败';
  }

  @override
  String btErrTimeout(String name) {
    return '连接 $name 超时';
  }

  @override
  String btErrConnectFailed(String name) {
    return '无法连接到 $name';
  }

  @override
  String netEthernetName(String iface) {
    return '有线网络 ($iface)';
  }

  @override
  String get netWiredConnected => '有线 · 已连接';

  @override
  String netWiredIface(String iface) {
    return '有线 · $iface';
  }

  @override
  String get netDetailIp => 'IP 地址';

  @override
  String get netDetailInterface => '网络接口';

  @override
  String get netDetailGateway => '默认网关';

  @override
  String get netDetailBandLink => '频段 / 速率';

  @override
  String get netDetailBand => '频段';

  @override
  String get netDetailSecurity => '加密方式';

  @override
  String get netSignalExcellent => '信号极强';

  @override
  String get netSignalGood => '信号良好';

  @override
  String get netSignalWeak => '信号较弱';

  @override
  String get netSaved => '已保存';

  @override
  String get netSecurityOpen => '开放';

  @override
  String get netSecurityEnterprise => 'WPA2 企业';

  @override
  String get netErrEnterprise => '企业 (802.1X) 网络需要手动配置';

  @override
  String netErrPassword(String ssid) {
    return '连接 $ssid 失败（请检查密码）';
  }

  @override
  String netErrPermission(String ssid) {
    return '连接 $ssid 权限不足';
  }

  @override
  String netErrConnectFailed(String ssid) {
    return '无法连接到 $ssid';
  }

  @override
  String netErrHandshakePmf(String ssid) {
    return '$ssid 认证/握手失败（原因 7/8，请检查密码或路由器 PMF 设置）';
  }

  @override
  String netErrIpConfig(String ssid, int reason) {
    return '$ssid 获取 IP 配置失败（原因 $reason）';
  }

  @override
  String netErrAuthFailed(String ssid) {
    return '$ssid 身份验证失败（原因 7，请检查密码）';
  }

  @override
  String netErrDisconnectedByAp(String ssid) {
    return '已被 $ssid 接入点断开（原因 8）';
  }

  @override
  String netErrSupplicant(String ssid, int reason) {
    return '$ssid Wi-Fi 握手失败（原因 $reason）';
  }

  @override
  String netErrAuthTimeout(String ssid) {
    return '连接 $ssid 身份验证超时（原因 11）';
  }

  @override
  String netErrApNotFound(String ssid) {
    return '未找到接入点 $ssid（原因 53）';
  }

  @override
  String netErrFailedReason(String ssid, int reason) {
    return '连接 $ssid 失败（原因 $reason）';
  }

  @override
  String get clipboardTitle => '剪贴板';

  @override
  String get clipboardSearchHint => '搜索剪贴板...';

  @override
  String get clipboardAll => '全部';

  @override
  String get clipboardPinned => '已置顶';

  @override
  String get clipboardClearUnpinned => '清空';

  @override
  String get clipboardEmpty => '剪贴板历史为空';

  @override
  String get clipboardNoMatches => '无匹配剪贴板记录';

  @override
  String get clipboardUnavailable => 'Wayland 数据控制协议不可用';

  @override
  String get clipboardPasteTooltip => '粘贴';

  @override
  String get clipboardCopyTooltip => '复制';

  @override
  String get clipboardEditTooltip => '编辑';

  @override
  String get clipboardEditHint => '编辑剪贴板文本...';

  @override
  String get clipboardSave => '保存';

  @override
  String get clipboardCancel => '取消';

  @override
  String get clipboardAutoPasteHint => '虚拟键盘已展开：点按自动粘贴';

  @override
  String get clipboardPinTooltip => '置顶';

  @override
  String get clipboardUnpinTooltip => '取消置顶';

  @override
  String get clipboardDeleteTooltip => '删除';

  @override
  String clipboardImageLabel(String size) {
    return '图片 · $size';
  }

  @override
  String clipboardCharsCount(int count) {
    return '$count 字符';
  }

  @override
  String get qsTileProxy => '系统代理';

  @override
  String get qsProxyOff => '已关闭';

  @override
  String get qsProxyManual => '手动';

  @override
  String get qsProxyAuto => '自动 (PAC)';

  @override
  String get qsProxyMode => '代理模式';

  @override
  String get qsProxyUseSame => 'HTTPS 与 SOCKS 共用 HTTP 代理';

  @override
  String get qsProxyHttp => 'HTTP';

  @override
  String get qsProxyHttps => 'HTTPS';

  @override
  String get qsProxySocks => 'SOCKS';

  @override
  String get qsProxyHost => '主机';

  @override
  String get qsProxyPort => '端口';

  @override
  String get qsProxyPacUrl => 'PAC 脚本地址';

  @override
  String get qsProxyIgnoreHosts => '忽略主机';

  @override
  String get qsProxyApply => '应用';

  @override
  String get qsProxyNotConfigured => '切换至手动或自动模式以配置代理';

  @override
  String get qsProxyProtocolGsettings => 'GSettings';

  @override
  String get qsProxyProtocolKde => 'KDE KIO';

  @override
  String get settingsTitle => '设置';

  @override
  String get settingsSearchHint => '搜索设置';

  @override
  String get settingsNoSearchResults => '未找到匹配的设置项';

  @override
  String get settingsCatNetwork => '网络和互联网';

  @override
  String get settingsCatNetworkSub => 'WLAN、系统代理、有线网络';

  @override
  String get settingsCatBluetooth => '已连接的设备';

  @override
  String get settingsCatBluetoothSub => '蓝牙、配对';

  @override
  String get settingsCatApps => '应用';

  @override
  String get settingsCatAppsSub => '已安装应用、默认浏览器';

  @override
  String get settingsCatSound => '提示音和声音';

  @override
  String get settingsCatSoundSub => '音量、输入输出设备、系统提示音';

  @override
  String get settingsCatModes => '通知与勿扰';

  @override
  String get settingsCatModesSub => '勿扰、测试通知';

  @override
  String get settingsCatDisplay => '显示';

  @override
  String get settingsCatDisplaySub => '亮度、深色主题、刷新率、缩放';

  @override
  String get settingsCatStorage => '存储空间';

  @override
  String get settingsCatStorageSub => '磁盘分区、剪贴板数据库';

  @override
  String get settingsCatBattery => '电池';

  @override
  String get settingsCatBatterySub => '电源模式、充电状态、外设电量';

  @override
  String get settingsCatSystem => '系统';

  @override
  String get settingsCatSystemSub => '语言、电源键、日期和时间';

  @override
  String get settingsCatAbout => '关于本机';

  @override
  String get settingsCatAboutSub => '设备型号、内核、硬件与合成器';

  @override
  String get settingsNetworkWifi => 'WLAN';

  @override
  String get settingsNetworkWifiSub => '开启或关闭无线局域网';

  @override
  String get settingsNetworkScan => '扫描';

  @override
  String get settingsNetworkConnected => '已连接';

  @override
  String get settingsNetworkAvailable => '可用网络';

  @override
  String get settingsNetworkEmpty => '未扫描到可用网络';

  @override
  String get settingsNetworkDisconnect => '断开连接';

  @override
  String get settingsNetworkForget => '忘记网络';

  @override
  String get settingsNetworkPasswordHint => '输入无线网络密码';

  @override
  String get settingsNetworkConnect => '连接';

  @override
  String get settingsProxySection => '系统代理';

  @override
  String get settingsProxySaved => '代理配置已应用';

  @override
  String get settingsProxyProtocols => '协议同步状态';

  @override
  String get settingsBtToggleSub => '启用蓝牙并连接周边设备';

  @override
  String get settingsBtScan => '扫描';

  @override
  String get settingsBtStopScan => '停止扫描';

  @override
  String get settingsBtConnectedGroup => '当前已连接';

  @override
  String get settingsBtPairedGroup => '已保存设备';

  @override
  String get settingsBtAvailableGroup => '可用设备';

  @override
  String get settingsBtEmpty => '附近未发现蓝牙设备';

  @override
  String get settingsBtPairAccept => '确认';

  @override
  String get settingsBtPairReject => '拒绝';

  @override
  String get settingsBtPairSubmit => '配对';

  @override
  String get settingsBtPinHint => '输入配对 PIN / 密钥';

  @override
  String get settingsAppsDefaultBrowser => '默认浏览器';

  @override
  String get settingsAppsDefaultBrowserNone => '未设置';

  @override
  String get settingsAppsInstalled => '已安装应用';

  @override
  String settingsAppsCount(int count) {
    return '$count 个应用';
  }

  @override
  String get settingsAppsFilterHint => '筛选应用...';

  @override
  String get settingsAppsLaunch => '打开';

  @override
  String get settingsSoundMaster => '主音量';

  @override
  String get settingsSoundFeedback => '系统提示音';

  @override
  String get settingsSoundEventSounds => '播放界面提示音';

  @override
  String get settingsSoundTheme => '音效主题';

  @override
  String get settingsSoundTest => '试听';

  @override
  String get settingsModesDndDesc => '开启后将屏蔽桌面横幅通知与提示音。';

  @override
  String get settingsDisplayBrightness => '屏幕亮度';

  @override
  String get settingsDisplayAutoBrightness => '自适应亮度';

  @override
  String get settingsDisplayAutoBrightnessSub => '根据环境光传感器自动调节屏幕亮度';

  @override
  String get settingsDisplayResetCurve => '重置亮度学习曲线';

  @override
  String get settingsDisplayDarkTheme => '深色主题';

  @override
  String get settingsDisplayDarkThemeSub => '同步应用至 Marial 桌面与 GTK/GNOME 应用';

  @override
  String get settingsDisplayNightLight => '护眼模式';

  @override
  String get settingsDisplayNightLightSub => '启用暖色护眼色温 (4200K)';

  @override
  String get settingsDisplayAutoRotate => '自动旋转屏幕';

  @override
  String get settingsDisplayAutoRotateSub => '跟随平板重力感应自动切换横竖屏';

  @override
  String get settingsDisplayOrientation => '屏幕方向';

  @override
  String get settingsDisplayOrientNormal => '0°';

  @override
  String get settingsDisplayOrient90 => '90°';

  @override
  String get settingsDisplayOrient180 => '180°';

  @override
  String get settingsDisplayOrient270 => '270°';

  @override
  String get settingsDisplayRefreshRate => '屏幕刷新率';

  @override
  String get settingsDisplayScale => '显示缩放';

  @override
  String get settingsDisplayUnavailable => '未获取到 Niri 显示输出信息';

  @override
  String settingsStorageUsed(String used, String total) {
    return '已用 $used / 共 $total';
  }

  @override
  String settingsStorageFree(String free) {
    return '剩余 $free';
  }

  @override
  String get settingsStoragePartitions => '文件系统分区';

  @override
  String get settingsStorageClipboard => '剪贴板历史数据库';

  @override
  String settingsStorageClipboardSub(String size) {
    return 'SQLite 占用：$size';
  }

  @override
  String get settingsStorageClearClipboard => '清理未置顶';

  @override
  String get settingsStorageClipboardCleared => '已清理未置顶剪贴板记录';

  @override
  String settingsBatteryLevel(int pct) {
    return '$pct%';
  }

  @override
  String get settingsBatteryPowerRate => '当前功耗';

  @override
  String get settingsBatteryTemp => '电池温度';

  @override
  String get settingsBatteryHealth => '电池健康度';

  @override
  String get settingsBatteryProfile => '电源模式';

  @override
  String get settingsBatteryChargeLimit => '充电保护';

  @override
  String get settingsBatteryChargeThresholds => '充电阈值';

  @override
  String settingsBatteryChargeRangeSub(int start, int end) {
    return '低于 $start% 开始充电，达到 $end% 停止充电';
  }

  @override
  String settingsBatteryChargeEndSub(int end) {
    return '达到 $end% 时停止充电';
  }

  @override
  String get settingsBatteryChargeApply => '确认';

  @override
  String get settingsBatteryChargeApplying => '应用中…';

  @override
  String get settingsBatteryChargeReset => '重置';

  @override
  String get settingsBatteryChargeApplied => '充电阈值已更新';

  @override
  String get settingsBatteryChargeFailed => '更新充电阈值失败';

  @override
  String get settingsBatteryScaleToLimit => '按充电上限缩放电量';

  @override
  String settingsBatteryScaleToLimitSub(int end) {
    return '将最高充电阈值（$end%）映射为 100%';
  }

  @override
  String get settingsBatteryDevices => '设备电池明细';

  @override
  String get settingsSystemLanguage => '系统语言';

  @override
  String get settingsSystemLangSystem => '跟随系统';

  @override
  String get settingsSystemLangZh => '中文 (简体)';

  @override
  String get settingsSystemLangEn => 'English';

  @override
  String get settingsSystemPowerKey => '电源键短按动作';

  @override
  String get settingsSystemPowerScreen => '息屏 / 亮屏';

  @override
  String get settingsSystemPowerSuspend => '休眠';

  @override
  String get settingsSystemPowerLock => '锁屏';

  @override
  String get settingsSystemPowerMenu => '电源菜单';

  @override
  String get settingsSystemDateTime => '日期与时间';

  @override
  String get settingsSystemTimezone => '当前时区';

  @override
  String get settingsAboutModel => '设备型号';

  @override
  String get settingsAboutOs => '操作系统';

  @override
  String get settingsAboutKernel => '内核版本';

  @override
  String get settingsAboutCpu => '处理器';

  @override
  String get settingsAboutMemory => '运行内存';

  @override
  String get settingsAboutDisplayInfo => '主屏幕规格';

  @override
  String get settingsAboutDesktop => '桌面环境';

  @override
  String get settingsAboutHostname => '主机名';

  @override
  String get settingsAboutUptime => '已运行时间';

  @override
  String get settingsSystemInteraction => '输入与手势';

  @override
  String get settingsSystemInteractionSub => '管理鼠标与触摸的输入行为';

  @override
  String get settingsInteractionMappingTitle => '跨输入统一映射';

  @override
  String get settingsInteractionMapPrimary => '主操作 · 鼠标左键 ↔ 触屏轻触';

  @override
  String get settingsInteractionMapSecondary => '次要操作 · 鼠标右键 ↔ 触屏长按';

  @override
  String get settingsInteractionMapScroll => '滚动与调节 · 鼠标滚轮 ↔ 触屏滑动';

  @override
  String get settingsInteractionSectionSecondary => '次要操作';

  @override
  String get settingsInteractionRightClick => '鼠标右键触发次要操作';

  @override
  String get settingsInteractionRightClickSub => '右键开启托盘菜单、剪贴板操作栏或磁贴设置';

  @override
  String get settingsInteractionLongPress => '触屏长按触发次要操作';

  @override
  String get settingsInteractionLongPressSub => '使用触摸屏或手写笔长按替代鼠标右键';

  @override
  String get settingsInteractionLongPressDelay => '长按触发延迟';

  @override
  String get settingsInteractionDelayFast => '较快 (300 ms)';

  @override
  String get settingsInteractionDelayDefault => '标准 (450 ms)';

  @override
  String get settingsInteractionDelaySlow => '较长 (650 ms)';

  @override
  String get settingsInteractionSectionWheel => '滚轮与滑动';

  @override
  String get settingsInteractionWheelControls => '滚轮调节滑块与工作区';

  @override
  String get settingsInteractionWheelControlsSub => '使用滚轮直接调节亮度/音量滑块及切换工作区';

  @override
  String get settingsInteractionWheelReverse => '反转滚轮方向';

  @override
  String get settingsInteractionWheelReverseSub => '翻转控件滑块与工作区条的滚轮响应方向';

  @override
  String get settingsInteractionWheelSensitivity => '滑块滚轮灵敏度';

  @override
  String get settingsInteractionSectionGestures => '触摸手势';

  @override
  String get settingsInteractionEdgeBack => '左边缘右滑返回';

  @override
  String get settingsInteractionEdgeBackSub => '在窄屏或子页面中从左边缘向右滑动以返回上一页';

  @override
  String get settingsInteractionSectionVirtualKeyboard => '虚拟键盘';

  @override
  String get settingsInteractionVirtualKeyboard => '启用虚拟键盘';

  @override
  String get settingsInteractionVirtualKeyboardSub =>
      '关闭后将隐藏顶栏虚拟键盘按钮，并禁止输入框自动弹出虚拟键盘';

  @override
  String get settingsInteractionReset => '恢复默认设置';

  @override
  String get netDetailIpv4 => 'IPv4 地址';

  @override
  String get netDetailIpv6 => 'IPv6 地址';

  @override
  String get netDetailDns => 'DNS 服务器';

  @override
  String get netDetailMac => 'MAC 地址';

  @override
  String get netDetailBssid => '路由器 BSSID';

  @override
  String get netDetailSignal => '信号强度';

  @override
  String get netDetailLinkSpeed => '连接速度';

  @override
  String get netDetailFrequency => '工作频率';

  @override
  String netChannel(int channel) {
    return '信道 $channel';
  }

  @override
  String get netGlanceTitle => '连接速览';

  @override
  String get netGlanceSignal => '信号';

  @override
  String get netGlanceSpeed => '速率';

  @override
  String get netGlanceBand => '频段';

  @override
  String netCopiedValue(String label) {
    return '已复制 $label';
  }

  @override
  String get commonCancel => '取消';

  @override
  String get polkitTitle => '需要管理员权限';

  @override
  String get polkitAuthenticate => '认证';

  @override
  String get polkitDetails => '详细信息';

  @override
  String get settingsCatAccount => '账户';

  @override
  String get settingsCatAccountSub => '头像、显示名与密码';

  @override
  String get settingsAccountPickAvatar => '选择头像';

  @override
  String get settingsAccountPickFile => '选择文件';

  @override
  String get settingsAccountChangePassword => '更改密码';

  @override
  String get settingsAccountChangePasswordSub => '更改当前账户密码';

  @override
  String get settingsAccountNewPassword => '新密码';

  @override
  String get settingsAccountConfirmPassword => '确认新密码';

  @override
  String get settingsAccountPasswordMismatch => '两次输入的密码不一致';

  @override
  String get settingsAccountPasswordChanged => '密码已更新';

  @override
  String get settingsAccountPasswordChangeFailed => '密码修改失败';

  @override
  String get settingsAppsDefaultFileManager => '默认文件管理器';

  @override
  String get greeterTitle => '登录';

  @override
  String get greeterSignIn => '登录';

  @override
  String get greeterSession => '会话';

  @override
  String get greeterNoSessions => '未找到可用会话';

  @override
  String get greeterSwitchUser => '切换账户';

  @override
  String get greeterOtherUser => '其他用户';

  @override
  String get greeterUsernameHint => '输入用户名';

  @override
  String get greeterAuthFailed => '认证失败，请重试';

  @override
  String get greeterPreviewBadge => '预览模式';

  @override
  String get greeterPower => '电源';

  @override
  String get greeterSuspend => '休眠';

  @override
  String get greeterReboot => '重启';

  @override
  String get greeterPowerOff => '关机';

  @override
  String greeterConfirmPrompt(String action) {
    return '再次点击以确认$action';
  }

  @override
  String get settingsDisplayMultiMode => '多屏模式';

  @override
  String get settingsDisplayModeExtend => '扩展';

  @override
  String get settingsDisplayModeMirror => '镜像';

  @override
  String get settingsDisplayModeInternalOnly => '仅内屏';

  @override
  String get settingsDisplayModeExternalOnly => '仅外屏';

  @override
  String get settingsDisplayArrangement => '屏幕排列与位置';

  @override
  String get settingsDisplayArrangementHint => '拖动屏幕卡片调整位置，靠近两端或中点自动吸附';

  @override
  String get settingsDisplayPosLeft => '左侧';

  @override
  String get settingsDisplayPosRight => '右侧';

  @override
  String get settingsDisplayPosAbove => '上方';

  @override
  String get settingsDisplayPosBelow => '下方';

  @override
  String get settingsDisplayAlignStart => '对齐首端';

  @override
  String get settingsDisplayAlignCenter => '居中对齐';

  @override
  String get settingsDisplayAlignEnd => '对齐末端';

  @override
  String get settingsDisplayResolution => '分辨率';

  @override
  String get settingsDisplayInternal => '内置屏幕';

  @override
  String get settingsDisplayExternal => '外接显示器';

  @override
  String get settingsDisplayDisabled => '已关闭';

  @override
  String get settingsDisplayMirrorHint => '正在将内置屏幕镜像至外接显示器';

  @override
  String get settingsDisplayPrimary => '主屏幕';

  @override
  String get settingsDisplayPrimarySub => '指定默认显示 Marial 顶栏的屏幕';

  @override
  String get settingsDisplayShellOnSecondary => '在副屏显示 Marial 顶栏';

  @override
  String get settingsDisplayShellOnSecondarySub => '在已连接的副屏顶部同步显示状态栏';

  @override
  String get settingsWallpaperBarBlur => '顶栏背景模糊';

  @override
  String get settingsWallpaperBarBlurSub => '关闭后顶栏改用实心动态主题色，可降低 GPU 开销';

  @override
  String get settingsWallpaperPanelBlur => '面板背景模糊';

  @override
  String get settingsWallpaperPanelBlurSub => '关闭后控制中心与弹出面板改用实心动态主题色';

  @override
  String get settingsWallpaperSyncSecondary => '同步主屏壁纸到副屏';

  @override
  String get settingsWallpaperSyncSecondarySub => '在已连接的副屏上使用相同壁纸';

  @override
  String get settingsDisplayConfirmTitle => '保留当前显示设置？';

  @override
  String settingsDisplayConfirmBody(int seconds) {
    return '若未确认，将在 $seconds 秒后自动恢复原设置。';
  }

  @override
  String get settingsDisplayKeepChanges => '保留更改';

  @override
  String get settingsDisplayRevert => '还原';

  @override
  String get settingsDisplaySaveChanges => '保存更改';

  @override
  String get settingsDisplayDiscardChanges => '放弃';
}
