// Copyright 2026 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:flutter_tools/src/base/file_system.dart';
import 'package:flutter_tools/src/base/os.dart';
import 'package:flutter_tools/src/build_system/build_system.dart';
import 'package:flutter_tools/src/commands/packages.dart';
import 'package:flutter_tools/src/dart/package_map.dart';
import 'package:flutter_tools/src/dart/pub.dart';
import 'package:flutter_tools/src/package_graph.dart';
import 'package:flutter_tools/src/project.dart';
import 'package:flutter_tools/src/runner/flutter_command.dart';
import 'package:package_config/package_config.dart';

import '../tizen_plugins.dart';

/// Source: [PackagesCommand] in `packages.dart`
class TizenPackagesCommand extends PackagesCommand {
  TizenPackagesCommand({
    required super.buildSystem,
    required super.toolContext,
    super.verboseHelp,
  }) : _buildSystem = buildSystem;

  final BuildSystem _buildSystem;

  static final _pubContexts = <String, PubContext>{
    'get': PubContext.pubGet,
    'upgrade': PubContext.pubUpgrade,
    'add': PubContext.pubAdd,
    'remove': PubContext.pubRemove,
  };

  @override
  void addSubcommand(Command<void> command) {
    if (command is PackagesGetCommand) {
      command = TizenPackagesGetCommand(
        command,
        _pubContexts[command.name]!,
        buildSystem: _buildSystem,
        toolContext: toolContext!,
      );
    }
    super.addSubcommand(command);
  }
}

class TizenPackagesGetCommand extends PackagesGetCommand {
  TizenPackagesGetCommand(
    this._command,
    PubContext context, {
    required super.buildSystem,
    required super.toolContext,
  }) : super(_command.name, '', context);

  final PackagesGetCommand _command;

  @override
  String get description => _command.description;

  /// Source: [PackagesGetCommand._permissiveArgParser] in `packages.dart`
  static final ArgParser _permissiveArgParser = ArgParser()
    ..addOption('directory', abbr: 'C')
    ..addFlag('offline')
    ..addFlag('dry-run', abbr: 'n')
    ..addFlag('help', abbr: 'h')
    ..addFlag('enforce-lockfile')
    ..addFlag('precompile')
    ..addFlag('major-versions')
    ..addFlag('example', defaultsTo: true)
    ..addOption('sdk')
    ..addOption('path')
    ..addOption('hosted-url')
    ..addOption('git-url')
    ..addOption('git-ref')
    ..addOption('git-path')
    ..addFlag('dev')
    ..addFlag('verbose', abbr: 'v');

  /// See: [PackagesGetCommand.runCommand] in `packages.dart`
  @override
  Future<FlutterCommandResult> runCommand() async {
    final FlutterCommandResult result = await super.runCommand();
    String? directoryOption;
    var example = true;
    try {
      final ArgResults results = _permissiveArgParser.parse(argResults!.rest);
      if (results['help'] as bool || results['dry-run'] as bool) {
        return result;
      }
      example = results['example'] as bool;
      directoryOption = results['directory'] as String?;
    } on ArgParserException {
      // Flutter falls back to the current directory as well.
    }
    final FileSystem fs = toolContext!.fs;
    final String? target = findProjectRoot(fs, directoryOption);
    if (target == null) {
      return result;
    }
    final FlutterProject root = toolContext!.projectFactory.fromDirectory(fs.directory(target));
    final PackageConfig config =
        await loadPackageConfigWithLogging(root.packageConfig, logger: toolContext!.logger);
    final PackageGraph graph = PackageGraph.load(root);
    for (final String name in graph.roots) {
      final FlutterProject project =
          toolContext!.projectFactory.fromDirectory(fs.directory(config[name]!.root));
      if (_dependsOnFlutter(graph, name)) {
        await ensureReadyForTizenTooling(project);
      }
      if (example &&
          project.hasExampleApp &&
          project.example.pubspecFile.existsSync() &&
          !graph.roots.contains(project.example.manifest.appName)) {
        final PackageGraph exampleGraph = PackageGraph.load(project.example);
        if (_dependsOnFlutter(exampleGraph, project.example.manifest.appName)) {
          await ensureReadyForTizenTooling(project.example);
        }
      }
    }
    return result;
  }

  // Follow regular dependencies, matching PackagesGetCommand in flutter_tools.
  static bool _dependsOnFlutter(PackageGraph graph, String name) {
    final pending = <String>[name];
    final visited = <String>{};
    while (pending.isNotEmpty) {
      final String current = pending.removeLast();
      if (current == 'flutter') {
        return true;
      }
      if (visited.add(current)) {
        pending.addAll(graph.dependencies[current] ?? const <String>[]);
      }
    }
    return false;
  }
}
