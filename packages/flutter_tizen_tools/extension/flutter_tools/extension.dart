// Copyright 2026 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_tizen_tools/src/build.dart';
import 'package:flutter_tizen_tools/src/sdb.dart';
import 'package:flutter_tools_extension/flutter_tools_extension.dart';

/// Entry point for the project-scoped Flutter tool extension.
Future<void> main(List<String> args, Object? message) {
  return ToolExtensionEntryPoint.run(message, <ToolExtensionService>[
    TizenDiagnostics(),
    TizenDeviceService(),
    TizenBuildService(),
  ], extensionName: 'flutter_tizen_tools');
}
