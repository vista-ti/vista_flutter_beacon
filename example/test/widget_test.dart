import 'package:flutter_test/flutter_test.dart';

import 'package:dchs_flutter_beacon_example/main.dart';

void main() {
  testWidgets('shows the beacon home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const MainApp());

    expect(find.text('Flutter Beacon'), findsOneWidget);
  });
}
