// Copyright 2026 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:convert';

import 'package:file_testing/file_testing.dart';
import 'package:flutter_tizen/commands/packages.dart';
import 'package:flutter_tools/src/base/file_system.dart';
import 'package:flutter_tools/src/cache.dart';
import 'package:flutter_tools/src/globals.dart' as globals;

import '../src/common.dart';
import '../src/context.dart';
import '../src/fakes.dart';
import '../src/package_config.dart';
import '../src/test_flutter_command_runner.dart';

void main() {
  setUpAll(Cache.disableLocking);

  Directory createProjectDirectory(String name) {
    final Directory project = globals.fs.systemTempDirectory.createTempSync(name);
    addTearDown(() => tryToDelete(project));
    project.childFile('tizen/Runner.csproj').createSync(recursive: true);
    project.childFile('pubspec.yaml').writeAsStringSync(
        "name: $name\nenvironment:\n  sdk: '^3.0.0'\ndependencies:\n  flutter:\n    sdk: flutter\n");
    writePackageConfigFiles(directory: project, mainLibName: name);
    return project;
  }

  Future<void> pub(List<String> args) async {
    final command = TizenPackagesCommand(
      buildSystem: globals.buildSystem,
      toolContext: const DelegatingToolContext(),
    );
    await createTestCommandRunner(command).run(<String>['pub', ...args]);
  }

  const registrant = 'tizen/flutter/GeneratedPluginRegistrant.cs';

  testUsingContext('pub get skips a Dart workspace root and prepares its Flutter app', () async {
    final Directory root = createProjectDirectory('workspace');
    root.childFile('pubspec.yaml').writeAsStringSync(
        'name: workspace\nenvironment:\n  sdk: ^3.14.0\nworkspace:\n  - app\n  - example_plugin\n');
    final Directory app = root.childDirectory('app')..createSync();
    app.childFile('pubspec.yaml').writeAsStringSync('''
name: app
environment:
  sdk: ^3.14.0
resolution: workspace
dependencies:
  example_plugin:
    path: ../example_plugin
''');
    app.childFile('tizen/Runner.csproj').createSync(recursive: true);
    final Directory plugin = root.childDirectory('example_plugin')..createSync();
    plugin.childFile('pubspec.yaml').writeAsStringSync('''
name: example_plugin
version: 1.2.3
resolution: workspace
environment:
  sdk: ^3.14.0
dependencies:
  flutter:
    sdk: flutter
flutter:
  plugin:
    platforms:
      tizen:
        dartPluginClass: ExamplePlugin
''');
    await pub(<String>['get', '--offline', '-C', root.path]);
    expect(root.childFile(registrant), isNot(exists));
    expect(app.childFile(registrant), exists);
    final json = jsonDecode(app.childFile('tizen/.app.deps.json').readAsStringSync()) as Map;
    expect(json['plugins'], <Object>[
      <String, String>{'name': 'example_plugin', 'version': '1.2.3'}
    ]);
  });

  testUsingContext('pub get generates Tizen files only in the last --directory', () async {
    final Directory first = createProjectDirectory('first');
    final Directory second = createProjectDirectory('second');
    await pub(<String>['get', '--offline', '-C${first.path}', '--directory=${second.path}']);
    expect(first.childFile(registrant), isNot(exists));
    expect(second.childFile(registrant), exists);
  });
}
