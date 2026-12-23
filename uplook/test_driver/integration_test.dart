import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      final file = File('/tmp/uplook-phase3-$name.png');
      await file.writeAsBytes(bytes, flush: true);
      return true;
    },
  );
}
