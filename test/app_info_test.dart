import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:biyahe_meter/core/app_info.dart';

void main() {
  test('the version shown in Settings is the one being shipped', () {
    final line = File(
      'pubspec.yaml',
    ).readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(line, startsWith('version: ${AppInfo.version}+'));
  });
}
