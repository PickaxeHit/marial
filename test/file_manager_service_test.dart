import 'package:flutter_test/flutter_test.dart';
import 'package:marial/services/file_manager_service.dart';

void main() {
  group('FileManager1Service', () {
    test('uriToLocalPath decodes file:// URIs and preserves raw paths', () {
      expect(
        FileManager1Service.uriToLocalPath(
          'file:///home/user/Downloads/my%20file.pdf',
        ),
        '/home/user/Downloads/my file.pdf',
      );
      expect(
        FileManager1Service.uriToLocalPath('/tmp/test dir'),
        '/tmp/test dir',
      );
    });

    test('parseDesktopFile parses Exec and strips field codes', () {
      const desktop = '''
[Desktop Entry]
Type=Application
Name=Luciole
Exec=luciole %F
Terminal=false

[Desktop Action NewWindow]
Exec=luciole --new-window
''';
      final parsed = FileManager1Service.parseDesktopFile(
        'dev.noctalia.luciole.desktop',
        desktop,
      );
      expect(parsed, isNotNull);
      expect(parsed!.command, ['luciole']);
      expect(parsed.terminal, isFalse);
    });

    test('buildLaunchCommand uses parent dirs for Luciole ShowItems', () {
      const entry = FileManagerDesktopEntry(
        desktopId: 'dev.noctalia.luciole.desktop',
        command: ['luciole'],
      );
      final cmd = FileManager1Service.buildLaunchCommand(
        entry: entry,
        uris: const [
          'file:///home/user/Downloads/a.pdf',
          'file:///home/user/Downloads/b.pdf',
        ],
        selectItems: true,
        isDirectory: (_) => false,
      );
      expect(cmd, ['luciole', '/home/user/Downloads']);
    });

    test('buildLaunchCommand uses --select for Dolphin and Nautilus ShowItems', () {
      const dolphin = FileManagerDesktopEntry(
        desktopId: 'org.kde.dolphin.desktop',
        command: ['dolphin'],
      );
      expect(
        FileManager1Service.buildLaunchCommand(
          entry: dolphin,
          uris: const ['file:///home/user/Downloads/a.pdf'],
          selectItems: true,
          isDirectory: (_) => false,
        ),
        ['dolphin', '--select', '/home/user/Downloads/a.pdf'],
      );

      const nautilus = FileManagerDesktopEntry(
        desktopId: 'org.gnome.Nautilus.desktop',
        command: ['nautilus', '--new-window'],
      );
      expect(
        FileManager1Service.buildLaunchCommand(
          entry: nautilus,
          uris: const ['file:///home/user/Downloads/a.pdf'],
          selectItems: true,
          isDirectory: (_) => false,
        ),
        ['nautilus', '--new-window', '--select', '/home/user/Downloads/a.pdf'],
      );
    });

    test('buildLaunchCommand opens folders directly for ShowFolders', () {
      const entry = FileManagerDesktopEntry(
        desktopId: 'org.kde.dolphin.desktop',
        command: ['dolphin'],
      );
      expect(
        FileManager1Service.buildLaunchCommand(
          entry: entry,
          uris: const ['file:///home/user/Downloads'],
          selectItems: false,
          isDirectory: (p) => p == '/home/user/Downloads',
        ),
        ['dolphin', '/home/user/Downloads'],
      );
    });
  });
}
