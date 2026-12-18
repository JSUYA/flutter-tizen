// Copyright 2026 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io';

import 'package:flutter_tizen_tools/src/build.dart';
import 'package:flutter_tizen_tools/src/sdb.dart';
import 'package:flutter_tools_core/flutter_tools_core.dart';
import 'package:flutter_tools_extension/flutter_tools_extension.dart';
import 'package:test/test.dart';

void main() {
  test('missing SDB does not prevent Flutter from listing other devices', () async {
    final service = TizenDeviceService(runSdb: (args) async => throw ProcessException('sdb', args));
    expect(await service.getDevices(), isEmpty);
  });

  test('discovery keeps connected Tizen devices and preserves spaces in SDB IDs', () async {
    final service = TizenDeviceService(
      runSdb: (args) async => switch (args) {
        ['devices'] =>
          '''
List of devices attached
Tizen 0        device          Tizen Emulator
bad            unauthorized    Phone
old            offline         TV
usb            device          Android
missing        device          Other
10.0.0.2:26101 device          TV
''',
        ['-s', 'Tizen 0', 'capability'] => 'cpu_arch:x86_64\r\nplatform_version:11.0',
        ['-s', 'usb', 'capability'] => throw ProcessException('sdb', args),
        ['-s', 'missing', 'capability'] => 'unknown',
        ['-s', '10.0.0.2:26101', 'capability'] => 'cpu_arch:armv7\nsecure_protocol:enabled',
        _ => fail('Unexpected sdb arguments $args'),
      },
    );
    final List<TargetDevice> devices = await service.getDevices();
    expect(devices.map((device) => device.id), ['Tizen 0', '10.0.0.2:26101']);
    expect(devices.map((device) => device.targetPlatform), ['tizen-x64', 'tizen-arm']);
    expect(devices.first.sdkNameAndVersion, 'Tizen 11.0');
    expect(devices.first.buildTarget, TizenBuildService().buildTargets.single.name);
  });

  test('a project without a Tizen runner is rejected before invoking the builder', () async {
    final Directory project = Directory.systemTemp.createTempSync('flutter_tizen_tools.');
    addTearDown(() => project.deleteSync(recursive: true));
    final devices = TizenDeviceService();
    final app = ExtensionFlutterProject(
      appName: 'sample',
      directory: project.uri,
      buildDirectory: project.uri.resolve('build/'),
    );
    expect(await devices.isSupportedForProject(deviceId: 'tv', project: app), isFalse);
    final BuildTarget target = TizenBuildService().buildTargets.single;
    expect(target.name, 'tpk');
    final context = ExtensionBuildContext(
      buildMode: BuildMode.debug,
      flutterRoot: project.uri,
      mainPath: 'lib/main.dart',
      outputDir: app.buildDirectory,
      projectRoot: project.uri,
      resolvedArtifacts: const {},
      trackWidgetCreation: true,
      treeShakeIcons: false,
    );
    await expectLater(
      target.build(context),
      throwsA(isA<ToolExtensionException>().having((e) => e.message, 'message', contains('Tizen'))),
    );
    Directory.fromUri(project.uri.resolve('tizen/')).createSync();
    expect(await devices.isSupportedForProject(deviceId: 'tv', project: app), isTrue);
  });
}
