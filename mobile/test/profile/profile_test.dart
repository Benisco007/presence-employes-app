import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presence_employes/core/models/app_user.dart';
import 'package:presence_employes/core/network/api_error.dart';
import 'package:presence_employes/core/session/session_controller.dart';
import 'package:presence_employes/core/theme/app_theme.dart';
import 'package:presence_employes/features/auth/data/auth_repository.dart';
import 'package:presence_employes/features/auth/domain/auth_session.dart';
import 'package:presence_employes/features/profile/presentation/profile_page.dart';

const _user = AppUser(
  id: 2,
  name: 'Nathalie Girard',
  email: 'n.girard@entreprise.example',
  phone: '+229 01 44 01 49 48',
  matricule: 'EMP-002',
  role: UserRole.manager,
  department: Department(id: 1, name: 'Ressources Humaines'),
);

class FakeAuthRepository implements AuthRepository {
  String? updatedPhone;
  Object? updatePhoneError;
  String? currentPassword;
  String? newPassword;
  Object? changePasswordError;
  bool logoutCalled = false;

  @override
  Future<AppUser> updatePhone(String phone) async {
    updatedPhone = phone;
    if (updatePhoneError != null) throw updatePhoneError!;
    return _user.copyWith(phone: phone);
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    this.currentPassword = currentPassword;
    this.newPassword = newPassword;
    if (changePasswordError != null) throw changePasswordError!;
  }

  @override
  Future<void> logout() async {
    logoutCalled = true;
    await sessionController.clear();
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async => const AuthSession(token: 'jeton', user: _user);

  @override
  Future<AppUser> me() async => _user;

  @override
  Future<void> forgotPassword(String email) async {}
}

Widget _app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

/// Laisse le snackbar se refermer pour ne pas laisser de minuteur en cours.
Future<void> _dismissSnackBar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    // Surface haute : toute la page profil est visible sans défilement.
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.physicalSize = const Size(1080, 2400);
    view.devicePixelRatio = 1.0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
  });

  setUp(() {
    sessionController.updateUser(_user);
  });

  tearDown(() async {
    await sessionController.clear();
  });

  testWidgets('affiche les informations de la session', (tester) async {
    await tester.pumpWidget(
      _app(ProfilePage(repository: FakeAuthRepository())),
    );

    expect(find.text('NG'), findsOneWidget); // avatar à initiales
    expect(find.text('Nathalie Girard'), findsOneWidget);
    expect(find.text('Responsable / RH'), findsWidgets);
    expect(find.text('EMP-002'), findsOneWidget);
    expect(find.text('Ressources Humaines'), findsOneWidget);
    expect(find.text('n.girard@entreprise.example'), findsOneWidget);
    expect(find.text('+229 01 44 01 49 48'), findsOneWidget);
    expect(find.text('Changer mon mot de passe'), findsOneWidget);
    expect(find.text('Se déconnecter'), findsOneWidget);
  });

  testWidgets('sans session, message explicite', (tester) async {
    await sessionController.clear();
    await tester.pumpWidget(
      _app(ProfilePage(repository: FakeAuthRepository())),
    );

    expect(find.text('Aucune session active'), findsOneWidget);
  });

  testWidgets('modification du téléphone met la session à jour', (
    tester,
  ) async {
    final repository = FakeAuthRepository();
    await tester.pumpWidget(_app(ProfilePage(repository: repository)));

    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nouveau numéro'),
      '+229 01 99 88 77 66',
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(repository.updatedPhone, '+229 01 99 88 77 66');
    expect(sessionController.user?.phone, '+229 01 99 88 77 66');
    expect(find.text('+229 01 99 88 77 66'), findsOneWidget);
    expect(find.text('Numéro de téléphone mis à jour'), findsOneWidget);
    await _dismissSnackBar(tester);
  });

  testWidgets('numéro invalide refusé avant envoi', (tester) async {
    final repository = FakeAuthRepository();
    await tester.pumpWidget(_app(ProfilePage(repository: repository)));

    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nouveau numéro'),
      '123',
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Saisissez un numéro valide'), findsOneWidget);
    expect(repository.updatedPhone, isNull);
  });

  testWidgets('erreur serveur sur le téléphone affichée sous le champ', (
    tester,
  ) async {
    final repository = FakeAuthRepository()
      ..updatePhoneError = const ApiException(
        'Ce numéro est déjà utilisé.',
        statusCode: 422,
        fieldErrors: {
          'phone': ['Ce numéro est déjà utilisé.'],
        },
      );
    await tester.pumpWidget(_app(ProfilePage(repository: repository)));

    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nouveau numéro'),
      '+229 01 99 88 77 66',
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(find.text('Ce numéro est déjà utilisé.'), findsOneWidget);
    expect(sessionController.user?.phone, _user.phone);
  });

  testWidgets('changement de mot de passe réussi', (tester) async {
    final repository = FakeAuthRepository();
    await tester.pumpWidget(_app(ProfilePage(repository: repository)));

    await tester.ensureVisible(find.text('Changer mon mot de passe'));
    await tester.tap(find.text('Changer mon mot de passe'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mot de passe actuel'),
      'ancien1',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nouveau mot de passe'),
      'nouveau2',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirmer le nouveau mot de passe'),
      'nouveau2',
    );
    await tester.ensureVisible(find.text('Mettre à jour le mot de passe'));
    await tester.tap(find.text('Mettre à jour le mot de passe'));
    await tester.pumpAndSettle();

    expect(repository.currentPassword, 'ancien1');
    expect(repository.newPassword, 'nouveau2');
    expect(find.text('Mot de passe modifié'), findsOneWidget);
    await _dismissSnackBar(tester);
  });

  testWidgets('confirmation différente et mot de passe faible refusés', (
    tester,
  ) async {
    final repository = FakeAuthRepository();
    await tester.pumpWidget(_app(ProfilePage(repository: repository)));

    await tester.ensureVisible(find.text('Changer mon mot de passe'));
    await tester.tap(find.text('Changer mon mot de passe'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mot de passe actuel'),
      'ancien1',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nouveau mot de passe'),
      'faible',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirmer le nouveau mot de passe'),
      'autre',
    );
    await tester.ensureVisible(find.text('Mettre à jour le mot de passe'));
    await tester.tap(find.text('Mettre à jour le mot de passe'));
    await tester.pumpAndSettle();

    expect(find.text('Au moins 8 caractères dont un chiffre.'), findsOneWidget);
    expect(
      find.text('Les deux mots de passe ne correspondent pas.'),
      findsOneWidget,
    );
    expect(repository.newPassword, isNull);
  });

  testWidgets('mot de passe actuel refusé par le serveur', (tester) async {
    final repository = FakeAuthRepository()
      ..changePasswordError = const ApiException(
        'Le mot de passe actuel est incorrect.',
        statusCode: 422,
        fieldErrors: {
          'current_password': ['Le mot de passe actuel est incorrect.'],
        },
      );
    await tester.pumpWidget(_app(ProfilePage(repository: repository)));

    await tester.ensureVisible(find.text('Changer mon mot de passe'));
    await tester.tap(find.text('Changer mon mot de passe'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mot de passe actuel'),
      'mauvais1',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nouveau mot de passe'),
      'nouveau2',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirmer le nouveau mot de passe'),
      'nouveau2',
    );
    await tester.ensureVisible(find.text('Mettre à jour le mot de passe'));
    await tester.tap(find.text('Mettre à jour le mot de passe'));
    await tester.pumpAndSettle();

    expect(find.text('Le mot de passe actuel est incorrect.'), findsOneWidget);
  });

  testWidgets('déconnexion après confirmation appelle onLoggedOut', (
    tester,
  ) async {
    final repository = FakeAuthRepository();
    var loggedOut = false;
    await tester.pumpWidget(
      _app(
        ProfilePage(
          repository: repository,
          onLoggedOut: () => loggedOut = true,
        ),
      ),
    );

    await tester.ensureVisible(find.text('Se déconnecter'));
    await tester.tap(find.text('Se déconnecter'));
    await tester.pumpAndSettle();

    expect(find.text('Se déconnecter ?'), findsOneWidget);
    // Bouton de confirmation dans la boîte de dialogue (le second).
    await tester.tap(find.text('Se déconnecter').last);
    await tester.pumpAndSettle();

    expect(repository.logoutCalled, isTrue);
    expect(loggedOut, isTrue);
    expect(sessionController.user, isNull);
  });

  testWidgets('annuler la déconnexion ne déconnecte pas', (tester) async {
    final repository = FakeAuthRepository();
    var loggedOut = false;
    await tester.pumpWidget(
      _app(
        ProfilePage(
          repository: repository,
          onLoggedOut: () => loggedOut = true,
        ),
      ),
    );

    await tester.ensureVisible(find.text('Se déconnecter'));
    await tester.tap(find.text('Se déconnecter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();

    expect(repository.logoutCalled, isFalse);
    expect(loggedOut, isFalse);
    expect(sessionController.user?.id, _user.id);
  });
}
