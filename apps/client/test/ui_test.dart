import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mostvpn/main.dart';
import 'package:mostvpn/features/keys/domain/vless_uri.dart';
void main() {
  test('rejects malformed VLESS import', () {
    expect(VlessUri.isPlausible('vless://bad'), isFalse);
    expect(VlessUri.isPlausible('vless://123e4567-e89b-12d3-a456-426614174000@example.org:443'), isTrue);
  });
  for (final width in [320.0, 390.0, 768.0, 1440.0]) {
    testWidgets('disconnected UI at $width logical pixels', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const MostVpnApp());
      expect(find.text('MOSTVPN'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 850));
      expect(find.text('Не подключено'), findsWidgets);
      expect(find.text('Подключено'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
