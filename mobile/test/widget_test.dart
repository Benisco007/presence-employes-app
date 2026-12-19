import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presence_employes/app/app.dart';

void main() {
  testWidgets('application demarre sur accueil provisoire', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: PresenceApp()));
    await tester.pumpAndSettle();
    expect(find.text('Présence des employés'), findsWidgets);
  });
}
