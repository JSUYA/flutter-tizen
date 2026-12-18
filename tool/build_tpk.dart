// Copyright 2026 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:convert';
import 'dart:io' show Platform, exitCode, stderr, stdin;

import 'package:file/file.dart';
import 'package:flutter_tizen/tizen_artifacts.dart';
import 'package:flutter_tizen/tizen_build_info.dart';
import 'package:flutter_tizen/tizen_builder.dart';
import 'package:flutter_tizen/tizen_plugins.dart';
import 'package:flutter_tizen/tizen_project.dart';
import 'package:flutter_tizen/tizen_sdk.dart';
import 'package:flutter_tools/src/artifacts.dart';
import 'package:flutter_tools/src/base/common.dart';
import 'package:flutter_tools/src/base/template.dart';
import 'package:flutter_tools/src/build_info.dart';
import 'package:flutter_tools/src/build_system/targets/hook_runner_native.dart';
import 'package:flutter_tools/src/cache.dart';
import 'package:flutter_tools/src/context_runner.dart';
import 'package:flutter_tools/src/dart/package_map.dart';
import 'package:flutter_tools/src/globals.dart' as globals;
import 'package:flutter_tools/src/hook_runner.dart';
import 'package:flutter_tools/src/isolated/mustache_template.dart';
import 'package:flutter_tools/src/project.dart';
import 'package:unified_analytics/unified_analytics.dart';

// The extension sends its ExtensionBuildContext over stdin to keep the app's
// dependency graph separate from the builder's pinned flutter_tools libraries.
Future<void> main() async {
  Cache.flutterRoot = Platform.environment['FLUTTER_ROOT'];
  final input = jsonDecode(await stdin.transform(utf8.decoder).join()) as Map<String, dynamic>;
  try {
    await runInContext(
      () => _build(input),
      overrides: {
        Analytics: () => const NoOpAnalytics(),
        Artifacts: () => TizenArtifacts(
              fileSystem: globals.fs,
              cache: globals.cache,
              platform: globals.platform,
              operatingSystemUtils: globals.os,
            ),
        FlutterHookRunner: () => FlutterHookRunnerNative(),
        TemplateRenderer: () => const MustacheTemplateRenderer(),
        TizenSdk: TizenSdk.locateSdk,
      },
    );
  } on ToolExit catch (error) {
    stderr.writeln(error.message);
    exitCode = error.exitCode ?? 1;
  }
}

Future<void> _build(Map<String, dynamic> input) async {
  final FlutterProject project = FlutterProject.current();
  final tizen = TizenProject.fromFlutter(project);
  final mode = BuildMode.fromCliName(input['buildMode'] as String);
  await ensureReadyForTizenTooling(project, buildMode: mode);
  final File entrypoint = tizen.managedDirectory.childFile('generated_main.dart');
  await generateEntrypointWithPluginRegistrant(
    project,
    globals.fs.file(input['mainPath'] as String),
    entrypoint,
    buildMode: mode,
  );
  final defines = input['dartDefines'] as Map<String, dynamic>?;
  final buildInfo = BuildInfo(
    mode,
    input['flavor'] as String?,
    buildName: input['buildName'] as String?,
    buildNumber: input['buildNumber'] as String?,
    trackWidgetCreation: input['trackWidgetCreation'] as bool,
    treeShakeIcons: input['treeShakeIcons'] as bool,
    dartObfuscation: input['dartObfuscation'] as bool,
    splitDebugInfoPath: input['splitDebugInfo'] == null
        ? null
        : Uri.parse(input['splitDebugInfo'] as String).toFilePath(),
    extraFrontEndOptions: (input['extraFrontEndOptions'] as List?)?.cast<String>(),
    extraGenSnapshotOptions: (input['extraGenSnapshotOptions'] as List?)?.cast<String>(),
    packageConfigPath: _tizenPackageConfig(project, input['flutterRoot'] as String),
    dartDefines: [
      if (defines != null)
        for (final entry in defines.entries) '${entry.key}=${entry.value}',
      'flutter.dart_plugin_registrant=${entrypoint.uri}',
    ],
  );
  await TizenBuilder().buildTpk(
    project: project,
    targetFile: entrypoint.path,
    tizenBuildInfo: TizenBuildInfo(buildInfo, targetArch: 'arm', deviceProfile: 'tv'),
  );
}

// Keep relative path dependencies valid and leave the host's package graph intact.
String _tizenPackageConfig(FlutterProject project, String host) {
  final File file = findPackageConfigFileOrDefault(project.directory);
  final config = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final sdk = globals.fs.directory(Cache.flutterRoot).uri.toString();
  for (final Map<String, dynamic> package
      in (config['packages'] as List).cast<Map<String, dynamic>>()) {
    final uri = package['rootUri'] as String;
    if (uri.startsWith(host)) {
      package['rootUri'] = sdk + uri.substring(host.length);
    }
  }
  config['flutterRoot'] = sdk;
  config['flutterVersion'] = globals.flutterVersion.frameworkVersion;
  final File result = file.parent.childFile('package_config.tizen.json');
  result.writeAsStringSync(jsonEncode(config));
  return result.path;
}
