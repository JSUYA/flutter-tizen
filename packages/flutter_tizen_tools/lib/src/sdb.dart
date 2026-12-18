// Copyright 2026 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_tools_core/flutter_tools_core.dart';
import 'package:flutter_tools_extension/flutter_tools_extension.dart';

Future<String> _sdb(List<String> arguments) async {
  final String? sdk = Platform.environment['TIZEN_SDK'];
  final executable = Platform.isWindows ? 'sdb.exe' : 'sdb';
  final command = sdk == null || sdk.isEmpty ? executable : '$sdk/tools/$executable';
  final ProcessResult result = await Process.run(command, arguments);
  if (result.exitCode != 0) {
    throw ProcessException(command, arguments, result.stderr.toString(), result.exitCode);
  }
  return result.stdout.toString().trim();
}

/// Checks the Smart Development Bridge used to discover Tizen devices.
final class TizenDiagnostics extends DiagnosticsExtension {
  @override
  String get title => 'Tizen device tools';

  @override
  Future<List<ValidationResult>> runDiagnostics() async {
    try {
      final String version = await _sdb(['version']);
      return [ValidationResult(ValidationType.success, const [], statusInfo: version)];
    } on ProcessException catch (error) {
      return [
        ValidationResult(ValidationType.missing, [
          ValidationMessage.error('Cannot run sdb version. $error'),
          const ValidationMessage.hint('Set TIZEN_SDK or add the SDK tools directory to PATH.'),
        ]),
      ];
    }
  }
}

/// Discovers connected Tizen devices and emulators over SDB.
final class TizenDeviceService extends DeviceService {
  /// Uses the SDK's SDB executable unless a test supplies a command runner.
  TizenDeviceService({this._runSdb = _sdb});

  final Future<String> Function(List<String>) _runSdb;
  static final _connected = RegExp(r'^(.+?)\s+device\s+(.+)$');

  @override
  Future<List<TargetDevice>> getDevices() async {
    final String output;
    try {
      output = await _runSdb(['devices']);
    } on ProcessException {
      // Let flutter doctor report missing SDB without breaking other devices.
      return const [];
    }
    final devices = <TargetDevice>[];
    for (final String line in LineSplitter.split(output)) {
      final RegExpMatch? match = _connected.firstMatch(line.trim());
      if (match == null) {
        continue;
      }
      final String id = match[1]!;
      try {
        final String capabilities = await _runSdb(['-s', id, 'capability']);
        if (_parseDevice(id, match[2]!, capabilities) case final TargetDevice device) {
          devices.add(device);
        }
      } on ProcessException {
        // SDB can also list Android devices that reject the capability command.
        continue;
      }
    }
    return devices;
  }

  @override
  Future<bool> isSupportedForProject({
    required String deviceId,
    required ExtensionFlutterProject project,
  }) async {
    return Directory.fromUri(project.directory.resolve('tizen/')).existsSync();
  }

  @override
  Future<void> launchApp({
    required String appId,
    required ExtensionDebuggingOptions debuggingOptions,
    required String deviceId,
    required Uri executableUri,
    bool prebuiltApplication = false,
  }) async {
    throw const ToolExtensionException('This Tizen prototype only supports building a TPK.');
  }

  @override
  Future<Uri?> getVmServiceUri({required String deviceId}) async => null;

  @override
  Future<void> stopApp({required String deviceId, String? appId}) async {
    throw const ToolExtensionException('This Tizen prototype cannot stop applications.');
  }
}

TargetDevice? _parseDevice(String id, String model, String capabilities) {
  final fields = <String, String>{};
  for (final String line in LineSplitter.split(capabilities)) {
    final int separator = line.indexOf(':');
    if (separator > 0) {
      fields[line.substring(0, separator).trim()] = line.substring(separator + 1).trim();
    }
  }
  final String? cpu = fields['cpu_arch'];
  if (cpu == null || cpu.isEmpty) {
    return null;
  }
  final String arch = switch (cpu) {
    'x86' => 'x86',
    'x86_64' => 'x64',
    _ when fields['secure_protocol'] != 'enabled' && fields['architecture'] == '32' => 'arm',
    _ when fields['secure_protocol'] != 'enabled' && fields['architecture'] == '64' => 'arm64',
    'armv7' || 'arm' => 'arm',
    'aarch64' || 'arm64' => 'arm64',
    _ => cpu,
  };
  final String? version = fields['platform_version'];
  return TargetDevice(
    buildTarget: 'tpk',
    category: Category.other,
    id: id,
    name: 'Tizen $model',
    sdkNameAndVersion: version == null ? 'Tizen' : 'Tizen $version',
    targetPlatform: 'tizen-$arch',
  );
}
