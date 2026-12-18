// Copyright 2026 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_tools_core/flutter_tools_core.dart';
import 'package:flutter_tools_extension/flutter_tools_extension.dart';

/// Contributes the TPK target to the host's build command.
final class TizenBuildService extends BuildService {
  @override
  List<BuildTarget> get buildTargets => [_TpkTarget(log)];
}

final class _TpkTarget extends BuildTarget {
  const _TpkTarget(this.log)
    : super(
        description: 'Build a Tizen TPK file (ARM, TV).',
        outputDir: '${BuiltInPlaceholders.projectDir}/build/tizen/tpk',
        targetPlatform: 'tizen-arm',
      );

  final void Function(String) log;

  @override
  String get name => 'tpk';

  @override
  Future<ExtensionBuildResult> build(ExtensionBuildContext context) async {
    if (!Directory.fromUri(context.projectRoot.resolve('tizen/')).existsSync()) {
      throw const ToolExtensionException('This project is not configured for Tizen.');
    }
    // shortcut: the Tizen engine requires its matching compiler until the SDK versions align.
    final Uri? lib = await Isolate.resolvePackageUri(Uri.parse('package:flutter_tizen_tools/'));
    final Uri? root = lib?.resolve('../../../');
    if (root == null || !File.fromUri(root.resolve('tool/build_tpk.dart')).existsSync()) {
      throw const ToolExtensionException('Use flutter_tizen_tools from a flutter-tizen checkout.');
    }
    final Uri sdk = root.resolve('flutter/');
    final dart = File.fromUri(
      sdk.resolve('bin/cache/dart-sdk/bin/dart${Platform.isWindows ? '.exe' : ''}'),
    );
    final packages = File.fromUri(root.resolve('.dart_tool/package_config.json'));
    if (!dart.existsSync() || !packages.existsSync()) {
      throw const ToolExtensionException(
        'Prepare the flutter-tizen checkout and its Tizen artifacts first.',
      );
    }
    final Process worker = await Process.start(
      dart.path,
      ['--packages=${packages.path}', root.resolve('tool/build_tpk.dart').toFilePath()],
      workingDirectory: context.projectRoot.toFilePath(),
      environment: {'FLUTTER_ROOT': sdk.toFilePath()},
    );
    worker.stdin.add(utf8.encode(jsonEncode(context.toMap())));
    await worker.stdin.close();
    final (int code, _, String errors) = await (
      worker.exitCode,
      worker.stdout.transform(utf8.decoder).transform(const LineSplitter()).forEach(log),
      worker.stderr.transform(utf8.decoder).join(),
    ).wait;
    if (code != 0) {
      throw ToolExtensionException('Tizen build failed ($code). ${errors.trim()}');
    }
    if (errors.isNotEmpty) {
      log(errors.trim());
    }
    final File tpk = Directory.fromUri(context.outputDir)
        .listSync()
        .whereType<File>()
        .singleWhere((file) => file.path.endsWith('.tpk'));
    return ExtensionBuildResult(executableUri: tpk.uri);
  }
}
