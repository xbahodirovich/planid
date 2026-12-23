import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planid/app.dart';

void main() {
  testWidgets('shell renders Today with the sidebar on wide windows',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: PlanidApp()));
    await tester.pump();

    expect(find.text('Planid'), findsOneWidget);
    expect(find.text('Today'), findsWidgets); // screen title + sidebar item
    expect(find.text('Nothing due today. Enjoy the calm.'), findsOneWidget);
    expect(find.text('New item'), findsWidgets);
  });

  testWidgets('shell uses the bottom bar on narrow windows', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: PlanidApp()));
    await tester.pump();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Calendar'), findsWidgets); // bottom bar destination
  });
}
