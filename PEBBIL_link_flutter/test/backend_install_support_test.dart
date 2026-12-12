import 'dart:io';

import 'package:PEBBIL_link_flutter/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PEBBILBackendInstallSupport.selectInstallerUrl', () {
    test('prefers the versioned PEBBIL setup exe over other assets', () {
      final selected = PEBBILBackendInstallSupport.selectInstallerUrl([
        {
          'name': 'PEBBIL-Backend-1.5.5.msi',
          'browser_download_url': 'https://example.com/backend-legacy.msi',
        },
        {
          'name': 'setup.exe',
          'browser_download_url': 'https://example.com/generic-setup.exe',
        },
        {
          'name': 'PEBBIL Backend.exe',
          'browser_download_url': 'https://example.com/backend-app.exe',
        },
        {
          'name': 'PEBBIL.Backend.Setup-1.6.8.exe',
          'browser_download_url': 'https://example.com/backend-setup.exe',
        },
      ]);

      expect(selected, 'https://example.com/backend-setup.exe');
    });

    test('prefers installer exes over plain backend executables', () {
      final selected = PEBBILBackendInstallSupport.selectInstallerUrl([
        {
          'name': 'PEBBIL Backend.exe',
          'browser_download_url': 'https://example.com/backend-app.exe',
        },
        {
          'name': 'PEBBIL.Backend.Setup-1.6.8.exe',
          'browser_download_url': 'https://example.com/backend-setup.exe',
        },
      ]);

      expect(selected, 'https://example.com/backend-setup.exe');
    });

    test('falls back to msi when that is the only installer asset', () {
      final selected = PEBBILBackendInstallSupport.selectInstallerUrl([
        {
          'name': 'PEBBIL-Backend-1.5.5.msi',
          'browser_download_url': 'https://example.com/backend-legacy.msi',
        },
      ]);

      expect(selected, 'https://example.com/backend-legacy.msi');
    });
  });

  group('PEBBIL Backend release endpoints', () {
    test('all point to the original backend repository', () {
      expect(
        PEBBILBackendInstallSupport.latestReleaseApi,
        'https://api.github.com/repos/cipherfps/PEBBIL-Backend/releases/latest',
      );
      expect(
        PEBBILBackendInstallSupport.recentReleasesApi,
        'https://api.github.com/repos/cipherfps/PEBBIL-Backend/releases?per_page=12',
      );
      expect(
        PEBBILBackendInstallSupport.latestReleasePage,
        'https://github.com/cipherfps/PEBBIL-Backend/releases/latest',
      );
      expect(
        PEBBILBackendInstallSupport.installerAppId,
        '{8C7FECAB-4CE9-43A5-9BB4-3BCE5AF7FB7F}_is1',
      );
    });
  });

  group('PEBBILBackendInstallSupport.executableCandidatesForRoot', () {
    test('includes the staged Inno payload for a repo root', () {
      final root = ['C:', 'repo', 'PEBBIL-Backend'].join(Platform.pathSeparator);
      final candidates = PEBBILBackendInstallSupport.executableCandidatesForRoot(
        root,
      ).toList();

      expect(
        candidates,
        contains(
          [
            root,
            'dist',
            'PEBBIL-Backend',
            'PEBBIL Backend.exe',
          ].join(Platform.pathSeparator),
        ),
      );
    });

    test('includes original and transitional Windows install roots', () {
      final roots = PEBBILBackendInstallSupport.installationRootCandidates({
        'LOCALAPPDATA': [
          'C:',
          'Users',
          'PEBBIL',
          'AppData',
          'Local',
        ].join(Platform.pathSeparator),
        'ProgramFiles': ['C:', 'Program Files'].join(Platform.pathSeparator),
        'ProgramFiles(x86)': [
          'C:',
          'Program Files (x86)',
        ].join(Platform.pathSeparator),
      }).toList();

      expect(
        roots,
        contains(
          ['C:', 'Program Files', 'PEBBIL Backend'].join(Platform.pathSeparator),
        ),
      );
      expect(
        roots,
        contains(
          [
            'C:',
            'Users',
            'PEBBIL',
            'AppData',
            'Local',
            'Programs',
            'PEBBIL Backend',
          ].join(Platform.pathSeparator),
        ),
      );
      expect(
        roots,
        isNot(
          contains(
            [
              'C:',
              'Program Files',
              'PEBBIL Backend V2',
            ].join(Platform.pathSeparator),
          ),
        ),
      );
    });

    test('includes legacy Flutter runner executable names', () {
      final root = [
        'C:',
        'Program Files',
        'PEBBIL Backend',
      ].join(Platform.pathSeparator);
      final candidates = PEBBILBackendInstallSupport.executableCandidatesForRoot(
        root,
      ).toList();

      expect(
        candidates,
        contains([root, 'PEBBIL_gui_flutter.exe'].join(Platform.pathSeparator)),
      );
    });

    test('identifies PEBBIL backend paths without matching other backends', () {
      expect(
        PEBBILBackendInstallSupport.looksLikePEBBILBackendPath(
          ['C:', 'Program Files', 'PEBBIL Backend'].join(Platform.pathSeparator),
        ),
        isTrue,
      );
      expect(
        PEBBILBackendInstallSupport.looksLikePEBBILBackendPath(
          [
            'C:',
            'Servers',
            'LawinServer',
            'Backend.exe',
          ].join(Platform.pathSeparator),
        ),
        isFalse,
      );
    });
  });

  group('PEBBILBackendInstallSupport.isCurrentBackendExecutable', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('PEBBIL-backend-test-');
    });

    tearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    File createPayloadExecutable(String name) {
      File(
        [tempDir.path, 'package.json'].join(Platform.pathSeparator),
      ).writeAsStringSync('{}');
      final entrypoint = File(
        [tempDir.path, 'src', 'index.ts'].join(Platform.pathSeparator),
      );
      entrypoint.parent.createSync(recursive: true);
      entrypoint.writeAsStringSync('');
      final bun = File(
        [tempDir.path, 'tools', 'bun', 'bun.exe'].join(Platform.pathSeparator),
      );
      bun.parent.createSync(recursive: true);
      bun.writeAsBytesSync(const <int>[0]);
      return File([tempDir.path, name].join(Platform.pathSeparator))
        ..writeAsBytesSync(const <int>[0]);
    }

    test('accepts the original executable only with its payload markers', () {
      final executable = createPayloadExecutable('PEBBIL Backend.exe');

      expect(
        PEBBILBackendInstallSupport.isCurrentBackendExecutable(executable.path),
        isTrue,
      );

      File(
        [tempDir.path, 'package.json'].join(Platform.pathSeparator),
      ).deleteSync();
      expect(
        PEBBILBackendInstallSupport.isCurrentBackendExecutable(executable.path),
        isFalse,
      );
    });

    test('accepts the legacy MSI executable name with the old payload', () {
      final executable = createPayloadExecutable('PEBBIL.exe');

      expect(
        PEBBILBackendInstallSupport.isCurrentBackendExecutable(executable.path),
        isTrue,
      );
    });

    test('rejects installers, uninstallers, and PEBBIL Link', () {
      for (final name in const <String>[
        'PEBBIL-backend-installer.exe',
        'PEBBIL.Backend.Setup-1.6.8.exe',
        'unins000.exe',
        'PEBBIL Link.exe',
      ]) {
        final executable = createPayloadExecutable(name);
        expect(
          PEBBILBackendInstallSupport.isCurrentBackendExecutable(
            executable.path,
          ),
          isFalse,
          reason: '$name must not be treated as the installed backend',
        );
      }
    });

    test('does not mistake a V2 payload for the original backend', () {
      File(
        [tempDir.path, 'backend-content.json'].join(Platform.pathSeparator),
      ).writeAsStringSync('{}');
      File(
        [tempDir.path, 'app.js'].join(Platform.pathSeparator),
      ).writeAsStringSync('');
      final node = File(
        [
          tempDir.path,
          'tools',
          'node',
          'node.exe',
        ].join(Platform.pathSeparator),
      );
      node.parent.createSync(recursive: true);
      node.writeAsBytesSync(const <int>[0]);
      final executable = File(
        [tempDir.path, 'PEBBIL Backend.exe'].join(Platform.pathSeparator),
      )..writeAsBytesSync(const <int>[0]);

      expect(
        PEBBILBackendInstallSupport.isCurrentBackendExecutable(executable.path),
        isFalse,
      );
      expect(
        PEBBILBackendInstallSupport.isIncompleteBackendInstallationRoot(
          tempDir.path,
        ),
        isFalse,
      );
    });

    test(
      'recognizes an incomplete payload after its executable is removed',
      () {
        final executable = createPayloadExecutable('PEBBIL Backend.exe');

        expect(
          PEBBILBackendInstallSupport.isIncompleteBackendInstallationRoot(
            tempDir.path,
          ),
          isFalse,
        );

        executable.deleteSync();
        expect(
          PEBBILBackendInstallSupport.isIncompleteBackendInstallationRoot(
            tempDir.path,
          ),
          isTrue,
        );
      },
    );
  });

  group('PEBBIL Backend registry values', () {
    test('matches backend products without matching PEBBIL Link', () {
      expect(
        PEBBILBackendInstallSupport.isBackendRegistryProduct('PEBBIL Backend'),
        isTrue,
      );
      expect(
        PEBBILBackendInstallSupport.isBackendRegistryProduct('PEBBIL'),
        isTrue,
      );
      expect(
        PEBBILBackendInstallSupport.isBackendRegistryProduct('PEBBIL Backend V2'),
        isFalse,
      );
      expect(
        PEBBILBackendInstallSupport.isBackendRegistryProduct(
          'PEBBIL Backend 2.0.2',
        ),
        isFalse,
      );
      expect(
        PEBBILBackendInstallSupport.isBackendRegistryProduct(
          'PEBBIL Backend 1.6.8',
        ),
        isTrue,
      );
      expect(
        PEBBILBackendInstallSupport.isBackendRegistryProduct('PEBBIL Link'),
        isFalse,
      );
    });

    test('normalizes quoted DisplayIcon paths', () {
      expect(
        PEBBILBackendInstallSupport.normalizeRegistryExecutablePath(
          r'"C:\Program Files\PEBBIL Backend\PEBBIL Backend.exe",0',
        ),
        r'C:\Program Files\PEBBIL Backend\PEBBIL Backend.exe',
      );
    });
  });
}
