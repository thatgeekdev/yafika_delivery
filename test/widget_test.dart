import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/main.dart';

void main() {
  testWidgets('a app provisória mostra o nome Yafika', (tester) async {
    await tester.pumpWidget(const PlaceholderApp());

    expect(find.text('Yafika'), findsOneWidget);
  });
}
