import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presence_employes/app/app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Aucun jeton stocké : l'application doit démarrer sur la connexion.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
  });

  testWidgets('application démarre sur la connexion sans session', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: PresenceApp()));
    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsWidgets);
    expect(find.text('Mot de passe oublié ?'), findsOneWidget);
  });
}
