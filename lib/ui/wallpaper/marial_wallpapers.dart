import 'package:material_ui/material_ui.dart';

/// Android 16/17 Material 3 Expressive preset seed palette + dual Light/Dark
/// SVG wallpaper definition built exclusively from smooth Material 3 shapes
/// (4/6/7/9-sided cookies, 4-leaf clover, soft gem, pill, oval, fan, clamshell).
class MarialWallpaperPreset {
  const MarialWallpaperPreset({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.seedColor,
    required this.accentColor,
    required this.lightSvg,
    required this.darkSvg,
  });

  final String id;
  final String nameEn;
  final String nameZh;
  final Color seedColor;
  final Color accentColor;
  final String lightSvg;
  final String darkSvg;

  String labelForLocale(String languageCode) =>
      languageCode.startsWith('zh') ? nameZh : nameEn;

  String svgForBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? darkSvg : lightSvg;
}

class MarialWallpapers {
  MarialWallpapers._();

  static const String defaultPresetId = 'periwinkle';

  static const String _cookie4Path =
      'M 1467.8 645.2 C 1460.8 671.2 1440.4 697.4 1420.2 716.0 C 1400.0 734.6 1369.9 744.9 1346.6 756.6 C 1323.3 768.2 1301.3 774.0 1280.5 786.0 C 1259.7 798.0 1243.7 814.2 1222.0 828.5 C 1200.2 842.9 1176.2 863.8 1150.0 872.0 C 1123.8 880.2 1090.8 884.8 1064.8 877.8 C 1038.8 870.8 1012.6 850.4 994.0 830.2 C 975.4 810.0 965.1 779.9 953.4 756.6 C 941.8 733.3 936.0 711.3 924.0 690.5 C 912.0 669.7 895.8 653.7 881.5 632.0 C 867.1 610.2 846.2 586.2 838.0 560.0 C 829.8 533.8 825.2 500.8 832.2 474.8 C 839.2 448.8 859.6 422.6 879.8 404.0 C 900.0 385.4 930.1 375.1 953.4 363.4 C 976.7 351.8 998.7 346.0 1019.5 334.0 C 1040.3 322.0 1056.3 305.8 1078.0 291.5 C 1099.8 277.1 1123.8 256.2 1150.0 248.0 C 1176.2 239.8 1209.2 235.2 1235.2 242.2 C 1261.2 249.2 1287.4 269.6 1306.0 289.8 C 1324.6 310.0 1334.9 340.1 1346.6 363.4 C 1358.2 386.7 1364.0 408.7 1376.0 429.5 C 1388.0 450.3 1404.2 466.3 1418.5 488.0 C 1432.9 509.8 1453.8 533.8 1462.0 560.0 C 1470.2 586.2 1474.8 619.2 1467.8 645.2 Z';

  static const String _cookie6Path =
      'M 1488.7 759.9 C 1484.8 778.1 1472.3 796.4 1459.5 811.0 C 1446.7 825.6 1426.6 835.9 1411.9 847.4 C 1397.1 858.9 1382.6 867.3 1371.1 880.0 C 1359.5 892.8 1352.8 908.2 1342.9 924.0 C 1332.9 939.9 1324.8 960.9 1311.6 975.2 C 1298.5 989.4 1281.6 1003.8 1263.8 1009.6 C 1246.0 1015.3 1224.0 1013.6 1205.0 1009.9 C 1185.9 1006.1 1167.0 993.8 1149.6 986.8 C 1132.3 979.8 1117.8 971.4 1101.0 967.8 C 1084.1 964.2 1067.4 966.0 1048.7 965.4 C 1030.1 964.7 1007.8 968.2 988.8 963.9 C 969.9 959.6 949.1 952.2 935.2 939.7 C 921.3 927.2 911.7 907.2 905.5 888.9 C 899.2 870.5 900.4 847.9 897.8 829.4 C 895.2 810.9 895.2 794.1 889.9 777.8 C 884.6 761.4 874.7 747.8 865.9 731.3 C 857.1 714.8 843.0 697.3 837.2 678.7 C 831.4 660.2 827.5 638.4 831.3 620.1 C 835.2 601.9 847.7 583.6 860.5 569.0 C 873.3 554.4 893.4 544.1 908.1 532.6 C 922.9 521.1 937.4 512.7 948.9 500.0 C 960.5 487.2 967.2 471.8 977.1 456.0 C 987.1 440.1 995.2 419.1 1008.4 404.8 C 1021.5 390.6 1038.4 376.2 1056.2 370.4 C 1074.0 364.7 1096.0 366.4 1115.0 370.1 C 1134.1 373.9 1153.0 386.2 1170.4 393.2 C 1187.7 400.2 1202.2 408.6 1219.0 412.2 C 1235.9 415.8 1252.6 414.0 1271.3 414.6 C 1289.9 415.3 1312.2 411.8 1331.2 416.1 C 1350.1 420.4 1370.9 427.8 1384.8 440.3 C 1398.7 452.8 1408.3 472.8 1414.5 491.1 C 1420.8 509.5 1419.6 532.1 1422.2 550.6 C 1424.8 569.1 1424.8 585.9 1430.1 602.2 C 1435.4 618.6 1445.3 632.2 1454.1 648.7 C 1462.9 665.2 1477.0 682.7 1482.8 701.3 C 1488.6 719.8 1492.5 741.6 1488.7 759.9 Z';

  static const String _cookie7Path =
      'M 768.7 607.6 C 765.4 631.1 744.2 654.3 729.0 673.9 C 713.9 693.6 691.1 705.7 677.9 725.4 C 664.7 745.1 662.3 770.9 650.0 792.4 C 637.7 813.9 624.4 842.4 603.9 854.5 C 583.5 866.5 552.2 864.4 527.4 864.8 C 502.6 865.2 478.9 854.9 455.2 856.9 C 431.6 858.9 410.0 873.1 385.5 876.9 C 361.0 880.7 330.4 888.0 308.2 879.6 C 286.1 871.1 268.2 845.3 252.4 826.2 C 236.6 807.1 229.9 782.1 213.6 764.9 C 197.3 747.6 172.7 739.6 154.5 722.8 C 136.3 706.0 111.4 686.7 104.2 664.1 C 97.0 641.5 106.0 611.4 111.1 587.1 C 116.3 562.8 131.6 542.0 134.9 518.5 C 138.2 495.0 129.2 470.8 131.0 446.1 C 132.7 421.3 132.3 389.9 145.5 370.2 C 158.7 350.4 187.9 338.7 210.0 327.6 C 232.2 316.5 258.0 315.5 278.4 303.4 C 298.9 291.4 312.2 269.2 332.6 255.2 C 353.1 241.1 377.4 221.2 401.0 219.2 C 424.7 217.2 452.0 232.7 474.5 243.1 C 497.0 253.5 513.9 273.1 536.1 281.5 C 558.3 290.0 583.9 286.6 607.6 293.8 C 631.3 301.0 662.1 307.7 678.4 324.9 C 694.7 342.1 699.6 373.2 705.5 397.2 C 711.4 421.3 706.6 446.7 713.9 469.3 C 721.1 491.9 739.7 509.9 748.9 532.9 C 758.0 556.0 772.0 584.1 768.7 607.6 Z';

  static const String _cookie9Path =
      'M 1518.0 340.0 C 1518.0 358.5 1504.2 378.4 1495.1 395.6 C 1486.1 412.8 1470.1 425.9 1463.8 443.3 C 1457.5 460.7 1461.3 481.0 1457.1 500.0 C 1453.0 519.0 1450.8 543.1 1438.9 557.3 C 1427.0 571.5 1403.7 577.8 1385.7 585.1 C 1367.7 592.5 1347.0 592.3 1331.0 601.5 C 1315.0 610.8 1304.8 628.8 1289.4 640.7 C 1274.1 652.6 1256.9 669.6 1238.7 672.9 C 1220.5 676.1 1198.5 665.9 1180.0 660.0 C 1161.5 654.1 1145.8 640.6 1127.6 637.4 C 1109.3 634.2 1090.0 641.5 1070.6 640.7 C 1051.1 639.9 1027.0 642.0 1011.0 632.7 C 995.0 623.5 984.7 601.6 974.3 585.1 C 963.9 568.7 960.6 548.3 948.7 534.1 C 936.7 519.9 917.3 513.1 902.9 500.0 C 888.5 486.9 868.7 473.0 862.4 455.6 C 856.0 438.2 862.3 414.8 864.9 395.6 C 867.5 376.3 878.0 358.5 878.0 340.0 C 878.0 321.5 867.5 303.7 864.9 284.4 C 862.3 265.2 856.0 241.8 862.4 224.4 C 868.7 207.0 888.5 193.1 902.9 180.0 C 917.3 166.9 936.7 160.1 948.7 145.9 C 960.6 131.7 963.9 111.3 974.3 94.9 C 984.7 78.4 995.0 56.5 1011.0 47.3 C 1027.0 38.0 1051.1 40.1 1070.6 39.3 C 1090.0 38.5 1109.3 45.8 1127.6 42.6 C 1145.8 39.4 1161.5 25.9 1180.0 20.0 C 1198.5 14.1 1220.5 3.9 1238.7 7.1 C 1256.9 10.4 1274.1 27.4 1289.4 39.3 C 1304.8 51.2 1315.0 69.2 1331.0 78.5 C 1347.0 87.7 1367.7 87.5 1385.7 94.9 C 1403.7 102.2 1427.0 108.5 1438.9 122.7 C 1450.8 136.9 1453.0 161.0 1457.1 180.0 C 1461.3 199.0 1457.5 219.3 1463.8 236.7 C 1470.1 254.1 1486.1 267.2 1495.1 284.4 C 1504.2 301.6 1518.0 321.5 1518.0 340.0 Z';

  static const String _clover4Path =
      'M 1043.8 773.8 C 1022.8 794.7 983.6 805.8 952.0 807.9 C 920.4 810.0 882.7 793.1 854.0 786.3 C 825.4 779.4 804.7 767.0 780.0 767.0 C 755.3 767.0 734.6 779.4 706.0 786.3 C 677.3 793.1 639.6 810.0 608.0 807.9 C 576.4 805.8 537.2 794.7 516.2 773.8 C 495.3 752.8 484.2 713.6 482.1 682.0 C 480.0 650.4 496.9 612.7 503.7 584.0 C 510.6 555.4 523.0 534.7 523.0 510.0 C 523.0 485.3 510.6 464.6 503.7 436.0 C 496.9 407.3 480.0 369.6 482.1 338.0 C 484.2 306.4 495.3 267.2 516.2 246.2 C 537.2 225.3 576.4 214.2 608.0 212.1 C 639.6 210.0 677.3 226.9 706.0 233.7 C 734.6 240.6 755.3 253.0 780.0 253.0 C 804.7 253.0 825.4 240.6 854.0 233.7 C 882.7 226.9 920.4 210.0 952.0 212.1 C 983.6 214.2 1022.8 225.3 1043.8 246.2 C 1064.7 267.2 1075.8 306.4 1077.9 338.0 C 1080.0 369.6 1063.1 407.3 1056.3 436.0 C 1049.4 464.6 1037.0 485.3 1037.0 510.0 C 1037.0 534.7 1049.4 555.4 1056.3 584.0 C 1063.1 612.7 1080.0 650.4 1077.9 682.0 C 1075.8 713.6 1064.7 752.8 1043.8 773.8 Z';

  static const String _gem6Path =
      'M 1404.1 584.0 C 1390.7 607.2 1362.2 624.4 1339.2 639.2 C 1316.2 654.0 1289.2 659.5 1266.0 672.9 C 1242.8 686.3 1224.6 706.9 1200.2 719.4 C 1175.9 732.0 1146.7 748.0 1120.0 748.0 C 1093.3 748.0 1064.1 732.0 1039.8 719.4 C 1015.4 706.9 997.2 686.3 974.0 672.9 C 950.8 659.5 923.8 654.0 900.8 639.2 C 877.8 624.4 849.3 607.2 835.9 584.0 C 822.6 560.8 821.9 527.6 820.6 500.2 C 819.2 472.9 828.0 446.7 828.0 420.0 C 828.0 393.3 819.2 367.1 820.6 339.8 C 821.9 312.4 822.6 279.2 835.9 256.0 C 849.3 232.8 877.8 215.6 900.8 200.8 C 923.8 186.0 950.8 180.5 974.0 167.1 C 997.2 153.7 1015.4 133.1 1039.8 120.6 C 1064.1 108.0 1093.3 92.0 1120.0 92.0 C 1146.7 92.0 1175.9 108.0 1200.2 120.6 C 1224.6 133.1 1242.8 153.7 1266.0 167.1 C 1289.2 180.5 1316.2 186.0 1339.2 200.8 C 1362.2 215.6 1390.7 232.8 1404.1 256.0 C 1417.4 279.2 1418.1 312.4 1419.4 339.8 C 1420.8 367.1 1412.0 393.3 1412.0 420.0 C 1412.0 446.7 1420.8 472.9 1419.4 500.2 C 1418.1 527.6 1417.4 560.8 1404.1 584.0 Z';

  static final List<MarialWallpaperPreset> presets = [
    // 1. Iris Violet — 4-sided cookie + Pill + Soft Oval
    MarialWallpaperPreset(
      id: 'periwinkle',
      nameEn: 'Iris Violet',
      nameZh: '鸢尾紫',
      seedColor: const Color(0xFF6750A4),
      accentColor: const Color(0xFF8B9CF4),
      lightSvg: _periwinkleLightSvg,
      darkSvg: _periwinkleDarkSvg,
    ),
    // 2. Sky Blue — 6-sided cookie + Large Orb + Pill
    MarialWallpaperPreset(
      id: 'sky',
      nameEn: 'Sky Blue',
      nameZh: '晴空蓝',
      seedColor: const Color(0xFF2B6CB0),
      accentColor: const Color(0xFF60A5FA),
      lightSvg: _skyLightSvg,
      darkSvg: _skyDarkSvg,
    ),
    // 3. Lagoon Teal — Rounded Fan + Soft Circles + Oval
    MarialWallpaperPreset(
      id: 'teal',
      nameEn: 'Lagoon Teal',
      nameZh: '青碧',
      seedColor: const Color(0xFF006A6A),
      accentColor: const Color(0xFFE0B84C),
      lightSvg: _tealLightSvg,
      darkSvg: _tealDarkSvg,
    ),
    // 4. Sage Moss — 7-sided cookie + Stacked Pills + Oval
    MarialWallpaperPreset(
      id: 'sage',
      nameEn: 'Sage Moss',
      nameZh: '苔藓绿',
      seedColor: const Color(0xFF386A20),
      accentColor: const Color(0xFF86C58D),
      lightSvg: _sageLightSvg,
      darkSvg: _sageDarkSvg,
    ),
    // 5. Terracotta — Soft Gem + Clamshell Pill + Orb
    MarialWallpaperPreset(
      id: 'terracotta',
      nameEn: 'Terracotta',
      nameZh: '陶土橙',
      seedColor: const Color(0xFF9C4221),
      accentColor: const Color(0xFFF09A67),
      lightSvg: _terracottaLightSvg,
      darkSvg: _terracottaDarkSvg,
    ),
    // 6. Orchid Rose — 4-leaf clover + Soft Orbs
    MarialWallpaperPreset(
      id: 'blossom',
      nameEn: 'Orchid Rose',
      nameZh: '樱花粉',
      seedColor: const Color(0xFFB43B6E),
      accentColor: const Color(0xFFF39AC3),
      lightSvg: _blossomLightSvg,
      darkSvg: _blossomDarkSvg,
    ),
    // 7. Sunlit Amber — 9-sided cookie + Arch Pill + Circle
    MarialWallpaperPreset(
      id: 'amber',
      nameEn: 'Sunlit Amber',
      nameZh: '琥珀金',
      seedColor: const Color(0xFF8A6000),
      accentColor: const Color(0xFFF4C553),
      lightSvg: _amberLightSvg,
      darkSvg: _amberDarkSvg,
    ),
    // 8. Graphite — Clamshell + 4-sided cookie + Soft Oval
    MarialWallpaperPreset(
      id: 'graphite',
      nameEn: 'Graphite',
      nameZh: '岩灰',
      seedColor: const Color(0xFF54606E),
      accentColor: const Color(0xFF94A3B8),
      lightSvg: _graphiteLightSvg,
      darkSvg: _graphiteDarkSvg,
    ),
  ];

  static MarialWallpaperPreset byId(String id) {
    for (final p in presets) {
      if (p.id == id) return p;
    }
    return presets.first;
  }

  // 1. Iris Violet (4-sided cookie + tilted Pill + soft Oval)
  static const String _periwinkleLightSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#E3E5FD"/>
      <stop offset="100%" stop-color="#CDD2FA"/>
    </linearGradient>
    <linearGradient id="c4" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#98A4F8"/>
      <stop offset="100%" stop-color="#7684F2"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <ellipse cx="260" cy="790" rx="460" ry="340" transform="rotate(-16 260 790)" fill="#A9B3F8" opacity="0.88"/>
  <rect x="210" y="130" width="430" height="220" rx="110" transform="rotate(24 425 240)" fill="#BAC6FC" opacity="0.92"/>
  <path d="$_cookie4Path" fill="url(#c4)" opacity="0.92"/>
  <circle cx="790" cy="240" r="88" fill="#6F7DF0" opacity="0.58"/>
</svg>
''';

  static const String _periwinkleDarkSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#131122"/>
      <stop offset="100%" stop-color="#1B1836"/>
    </linearGradient>
    <linearGradient id="c4" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#5B4BB3"/>
      <stop offset="100%" stop-color="#372D78"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <ellipse cx="260" cy="790" rx="460" ry="340" transform="rotate(-16 260 790)" fill="#292356" opacity="0.92"/>
  <rect x="210" y="130" width="430" height="220" rx="110" transform="rotate(24 425 240)" fill="#352E6E" opacity="0.88"/>
  <path d="$_cookie4Path" fill="url(#c4)" opacity="0.95"/>
  <circle cx="790" cy="240" r="88" fill="#8B7EF5" opacity="0.52"/>
</svg>
''';

  // 2. Sky Blue (6-sided cookie + smooth Orb + tilted Pill)
  static const String _skyLightSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#EAF6FF"/>
      <stop offset="100%" stop-color="#D7EBFF"/>
    </linearGradient>
    <linearGradient id="c6" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#5596F5"/>
      <stop offset="100%" stop-color="#2F6FE0"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <circle cx="1310" cy="120" r="350" fill="#92C1FB" opacity="0.9"/>
  <rect x="-80" y="290" width="540" height="290" rx="145" transform="rotate(-22 190 435)" fill="#BED9FD" opacity="0.92"/>
  <path d="$_cookie6Path" fill="url(#c6)" opacity="0.94"/>
  <ellipse cx="560" cy="830" rx="220" ry="150" transform="rotate(15 560 830)" fill="#7EB2FA" opacity="0.58"/>
</svg>
''';

  static const String _skyDarkSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#0B1424"/>
      <stop offset="100%" stop-color="#122138"/>
    </linearGradient>
    <linearGradient id="c6" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#346FC4"/>
      <stop offset="100%" stop-color="#1D4585"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <circle cx="1310" cy="120" r="350" fill="#214678" opacity="0.9"/>
  <rect x="-80" y="290" width="540" height="290" rx="145" transform="rotate(-22 190 435)" fill="#183054" opacity="0.95"/>
  <path d="$_cookie6Path" fill="url(#c6)" opacity="0.94"/>
  <ellipse cx="560" cy="830" rx="220" ry="150" transform="rotate(15 560 830)" fill="#2E5DA3" opacity="0.52"/>
</svg>
''';

  // 3. Lagoon Teal (Rounded Fan + Soft Orbs + Warm Gold Pill)
  static const String _tealLightSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#D7F1F0"/>
      <stop offset="100%" stop-color="#BCE3E1"/>
    </linearGradient>
    <linearGradient id="fan" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#1FA3A0"/>
      <stop offset="100%" stop-color="#0D7C7A"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <circle cx="380" cy="150" r="560" fill="url(#fan)" opacity="0.92"/>
  <ellipse cx="1320" cy="820" rx="480" ry="380" transform="rotate(-14 1320 820)" fill="#2CB5AE" opacity="0.82"/>
  <rect x="80" y="670" width="500" height="260" rx="130" transform="rotate(16 330 800)" fill="#F2C95E" opacity="0.92"/>
  <circle cx="1220" cy="240" r="130" fill="#7CD4CE" opacity="0.72"/>
</svg>
''';

  static const String _tealDarkSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#112224"/>
      <stop offset="100%" stop-color="#1B3234"/>
    </linearGradient>
    <linearGradient id="fan" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#0A807D"/>
      <stop offset="100%" stop-color="#055857"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <circle cx="380" cy="150" r="560" fill="url(#fan)" opacity="0.94"/>
  <ellipse cx="1320" cy="820" rx="480" ry="380" transform="rotate(-14 1320 820)" fill="#0D6E6A" opacity="0.88"/>
  <rect x="80" y="670" width="500" height="260" rx="130" transform="rotate(16 330 800)" fill="#CFA540" opacity="0.9"/>
  <circle cx="1220" cy="240" r="130" fill="#2A6D6B" opacity="0.58"/>
</svg>
''';

  // 4. Sage Moss (7-sided cookie + Soft Pills + Oval)
  static const String _sageLightSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#E6F4E0"/>
      <stop offset="100%" stop-color="#CFE7C7"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <path d="$_cookie7Path" fill="#6BB065" opacity="0.88"/>
  <rect x="820" y="140" width="540" height="250" rx="125" transform="rotate(18 1090 265)" fill="#9AD092" opacity="0.9"/>
  <ellipse cx="1240" cy="760" rx="340" ry="260" transform="rotate(-14 1240 760)" fill="#3F7E3D" opacity="0.84"/>
  <circle cx="880" cy="600" r="110" fill="#B6DFA9" opacity="0.85"/>
</svg>
''';

  static const String _sageDarkSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#101B11"/>
      <stop offset="100%" stop-color="#18281A"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <path d="$_cookie7Path" fill="#2F5E32" opacity="0.92"/>
  <rect x="820" y="140" width="540" height="250" rx="125" transform="rotate(18 1090 265)" fill="#244727" opacity="0.9"/>
  <ellipse cx="1240" cy="760" rx="340" ry="260" transform="rotate(-14 1240 760)" fill="#3B733D" opacity="0.86"/>
  <circle cx="880" cy="600" r="110" fill="#6BA86C" opacity="0.45"/>
</svg>
''';

  // 5. Terracotta (Soft Gem + Clamshell Pill + Warm Orb)
  static const String _terracottaLightSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#FDEEE6"/>
      <stop offset="100%" stop-color="#F8DAC9"/>
    </linearGradient>
    <linearGradient id="gem" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#DF8054"/>
      <stop offset="100%" stop-color="#B5522C"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <circle cx="280" cy="230" r="300" fill="#F3B895" opacity="0.88"/>
  <rect x="120" y="610" width="660" height="310" rx="155" transform="rotate(-12 450 765)" fill="#E9986D" opacity="0.88"/>
  <path d="$_gem6Path" fill="url(#gem)" opacity="0.9"/>
  <circle cx="1360" cy="840" r="170" fill="#F2B892" opacity="0.82"/>
</svg>
''';

  static const String _terracottaDarkSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#1E130E"/>
      <stop offset="100%" stop-color="#2B1A13"/>
    </linearGradient>
    <linearGradient id="gem" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#964624"/>
      <stop offset="100%" stop-color="#612A13"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <circle cx="280" cy="230" r="300" fill="#4E2717" opacity="0.92"/>
  <rect x="120" y="610" width="660" height="310" rx="155" transform="rotate(-12 450 765)" fill="#78371C" opacity="0.88"/>
  <path d="$_gem6Path" fill="url(#gem)" opacity="0.94"/>
  <circle cx="1360" cy="840" r="170" fill="#B5603A" opacity="0.52"/>
</svg>
''';

  // 6. Orchid Rose (4-leaf clover + Soft Orbs + Pill)
  static const String _blossomLightSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#FDE9F3"/>
      <stop offset="100%" stop-color="#F9D3E6"/>
    </linearGradient>
    <linearGradient id="clv" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#B9548F"/>
      <stop offset="100%" stop-color="#803466"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <circle cx="1380" cy="230" r="290" fill="#F5A3CD" opacity="0.86"/>
  <ellipse cx="220" cy="820" rx="330" ry="250" transform="rotate(18 220 820)" fill="#E677AE" opacity="0.72"/>
  <path d="$_clover4Path" fill="url(#clv)" opacity="0.9"/>
  <circle cx="1220" cy="790" r="125" fill="#F7B8D9" opacity="0.9"/>
</svg>
''';

  static const String _blossomDarkSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#1D1018"/>
      <stop offset="100%" stop-color="#291522"/>
    </linearGradient>
    <linearGradient id="clv" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#823162"/>
      <stop offset="100%" stop-color="#4D1A3B"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <circle cx="1380" cy="230" r="290" fill="#5D2245" opacity="0.9"/>
  <ellipse cx="220" cy="820" rx="330" ry="250" transform="rotate(18 220 820)" fill="#7A2C58" opacity="0.72"/>
  <path d="$_clover4Path" fill="url(#clv)" opacity="0.95"/>
  <circle cx="1220" cy="790" r="125" fill="#BF5890" opacity="0.52"/>
</svg>
''';

  // 7. Sunlit Amber (9-sided cookie + Soft Pills + Oval)
  static const String _amberLightSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#FFF7DF"/>
      <stop offset="100%" stop-color="#FCE7B0"/>
    </linearGradient>
    <linearGradient id="c9" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#F7CC4E"/>
      <stop offset="100%" stop-color="#E0A11C"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <path d="$_cookie9Path" fill="url(#c9)" opacity="0.92"/>
  <rect x="130" y="170" width="460" height="230" rx="115" transform="rotate(-14 360 285)" fill="#F5D77E" opacity="0.9"/>
  <ellipse cx="520" cy="820" rx="440" ry="290" transform="rotate(10 520 820)" fill="#E7B749" opacity="0.76"/>
  <circle cx="1280" cy="830" r="180" fill="#F2C85B" opacity="0.68"/>
</svg>
''';

  static const String _amberDarkSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#1B160B"/>
      <stop offset="100%" stop-color="#271F0F"/>
    </linearGradient>
    <linearGradient id="c9" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#946B16"/>
      <stop offset="100%" stop-color="#5E420B"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <path d="$_cookie9Path" fill="url(#c9)" opacity="0.94"/>
  <rect x="130" y="170" width="460" height="230" rx="115" transform="rotate(-14 360 285)" fill="#4D370C" opacity="0.9"/>
  <ellipse cx="520" cy="820" rx="440" ry="290" transform="rotate(10 520 820)" fill="#6E4F11" opacity="0.82"/>
  <circle cx="1280" cy="830" r="180" fill="#B5841F" opacity="0.42"/>
</svg>
''';

  // 8. Graphite (4-sided cookie + Clamshell Pill + Soft Oval)
  static const String _graphiteLightSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#EDF0F5"/>
      <stop offset="100%" stop-color="#D7DFE9"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <ellipse cx="340" cy="790" rx="460" ry="330" transform="rotate(-12 340 790)" fill="#BAC5D4" opacity="0.85"/>
  <rect x="160" y="140" width="480" height="240" rx="120" transform="rotate(16 400 260)" fill="#A5B3C4" opacity="0.82"/>
  <path d="$_cookie4Path" fill="#8292A6" opacity="0.82"/>
  <circle cx="760" cy="310" r="105" fill="#6D7D91" opacity="0.58"/>
</svg>
''';

  static const String _graphiteDarkSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">
  <defs>
    <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#111418"/>
      <stop offset="100%" stop-color="#1A1F26"/>
    </linearGradient>
  </defs>
  <rect width="1600" height="1000" fill="url(#bg)"/>
  <ellipse cx="340" cy="790" rx="460" ry="330" transform="rotate(-12 340 790)" fill="#242C36" opacity="0.92"/>
  <rect x="160" y="140" width="480" height="240" rx="120" transform="rotate(16 400 260)" fill="#2F3845" opacity="0.88"/>
  <path d="$_cookie4Path" fill="#3C4859" opacity="0.9"/>
  <circle cx="760" cy="310" r="105" fill="#526278" opacity="0.58"/>
</svg>
''';
}
