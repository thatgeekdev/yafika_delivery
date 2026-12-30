import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Makes the test screen tall, so the bottom bar and long lists never hide
/// what a test taps. Restores the default size when the test ends.
void useTallScreen(WidgetTester tester, {double height = 1600}) {
  tester.view.physicalSize = Size(800, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}
