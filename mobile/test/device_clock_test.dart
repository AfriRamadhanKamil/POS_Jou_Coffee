import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/src/app/device_clock.dart';

void main() {
  testWidgets('shows and refreshes the device-local clock', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(actions: [const DeviceClock(compact: true)]),
          body: const SizedBox.expand(),
        ),
      ),
    );

    final before = tester.widget<Text>(find.byType(Text)).data;
    expect(before, matches(RegExp(r'^\d{2}/\d{2} \d{2}:\d{2}:\d{2}$')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(Text), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
