import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presence_employes/core/models/app_user.dart';
import 'package:presence_employes/core/network/api_error.dart';
import 'package:presence_employes/core/session/session_controller.dart';
import 'package:presence_employes/core/storage/secure_storage.dart';
import 'package:presence_employes/core/theme/app_theme.dart';
import 'package:presence_employes/features/auth/data/auth_repository.dart';
import 'package:presence_employes/features/auth/domain/auth_session.dart';
import 'package:presence_employes/features/auth/domain/auth_validators.dart';
import 'package:presence_employes/features/auth/presentation/forgot_password_page.dart';
import 'package:presence_employes/features/auth/presentation/login_page.dart';

const _user = AppUser(
  id: 3,
  name: 'Karim Benali',
  email: 'k.benali@entreprise.example',
  phone: '+229 01 44 01 49 48',
  matricule: 'EMP-003',
  role: UserRole.employee,
  department: Department(id: 2, name: 'Informatique'),
);

class FakeAuthRepository implements AuthRepository {
  AuthSession? sessionResult;
  Object? loginError;
  Object? forgotError;
  Completer<AuthSession>? loginCompleter;
  String? lastEmail;
  String? lastPassword;
  String? forgotEmail;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    lastEmail = email;
    lastPassword = password;
    if (loginCompleter != null) return loginCompleter!.future;
    if (loginError != null) throw loginError!;
    return sessionResult ?? const AuthSession(token: 'jeton-test', user: _user);
  }

  @override
  Future<void> forgotPassword(String email) async {
    forgotEmail = email;
    if (forgotError != null) throw forgotError!;
  }

  @override
  Future<void> logout() async {}

  @override
  Future<AppUser> me() async => _user;

  @override
  Future<AppUser> updatePhone(String phone) async =>
      _user.copyWith(phone: phone);

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}
}

/// Adaptateur Dio factice : réponses JSON scriptées, aucun réseau.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonResponse(Object body, int status) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

class FakeSecureStorage extends SecureStorage {
  String? token;

  @override
  Future<void> saveToken(String value) async => token = value;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> clearToken() async => token = null;
}

Widget _app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

Future<void> _fillLogin(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Adresse e-mail'),
    'k.benali@entreprise.example',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Mot de passe'),
    'motdepasse1',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    // Stockage sécurisé simulé : sessionController.setSession / clear
    // ne touchent aucun plugin réel.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
  });

  tearDown(() async {
    await sessionController.clear();
  });

  group('validateurs', () {
    test('e-mail vide ou invalide', () {
      expect(validateEmail(''), 'Saisissez votre adresse e-mail.');
      expect(validateEmail(null), 'Saisissez votre adresse e-mail.');
      expect(
        validateEmail('pas-un-email'),
        "Cette adresse e-mail n'est pas valide.",
      );
      expect(validateEmail('a@b.example'), isNull);
    });

    test('mot de passe de connexion et nouveau mot de passe', () {
      expect(validatePassword(''), 'Saisissez votre mot de passe.');
      expect(validatePassword('x'), isNull);
      expect(
        validateNewPassword('court1'),
        'Au moins 8 caractères dont un chiffre.',
      );
      expect(
        validateNewPassword('sans-chiffre'),
        'Au moins 8 caractères dont un chiffre.',
      );
      expect(validateNewPassword('avec-chiffre1'), isNull);
      expect(
        validatePasswordConfirmation('autre1', 'avec-chiffre1'),
        'Les deux mots de passe ne correspondent pas.',
      );
    });

    test('téléphone avec ou sans indicatif', () {
      expect(validatePhone('+229 01 44 01 49 48'), isNull);
      expect(validatePhone('0144014948'), isNull);
      expect(validatePhone('123'), isNotNull);
      expect(validatePhone(''), isNotNull);
    });
  });

  group('ApiAuthRepository (adaptateur factice)', () {
    Dio dioWith(FakeAdapter adapter) =>
        Dio(BaseOptions(baseUrl: 'https://api.example/api/v1'))
          ..httpClientAdapter = adapter;

    test('login parse jeton et utilisateur', () async {
      final adapter = FakeAdapter(
        (_) async => jsonResponse({
          'data': {
            'token': 'jeton-123',
            'user': {
              'id': 3,
              'name': 'Karim Benali',
              'email': 'k.benali@entreprise.example',
              'phone': '+2290144014948',
              'matricule': 'EMP-003',
              'role': 'employee',
              'department': {'id': 2, 'name': 'Informatique'},
              'is_active': true,
            },
          },
        }, 200),
      );
      final repository = ApiAuthRepository(dio: dioWith(adapter));

      final session = await repository.login(
        email: ' k.benali@entreprise.example ',
        password: 'motdepasse1',
      );

      expect(session.token, 'jeton-123');
      expect(session.user.name, 'Karim Benali');
      expect(session.user.role, UserRole.employee);
      expect(session.user.department?.name, 'Informatique');
      expect(adapter.requests.single.path, '/auth/login');
      expect(adapter.requests.single.data, {
        'email': 'k.benali@entreprise.example',
        'password': 'motdepasse1',
      });
    });

    test('login 403 remonte le message serveur', () async {
      final adapter = FakeAdapter(
        (_) async => jsonResponse({
          'message': 'Ce compte est désactivé. Contactez le Directeur.',
        }, 403),
      );
      final repository = ApiAuthRepository(dio: dioWith(adapter));

      await expectLater(
        repository.login(email: 'a@b.example', password: 'x'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 403)
              .having(
                (e) => e.message,
                'message',
                'Ce compte est désactivé. Contactez le Directeur.',
              ),
        ),
      );
    });

    test('forgot-password 404 invite à contacter le Directeur', () async {
      final adapter = FakeAdapter(
        (_) async => jsonResponse({'message': 'Not Found'}, 404),
      );
      final repository = ApiAuthRepository(dio: dioWith(adapter));

      await expectLater(
        repository.forgotPassword('a@b.example'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Contactez le Directeur pour réinitialiser votre mot de passe.',
          ),
        ),
      );
      expect(adapter.requests.single.path, '/auth/forgot-password');
    });

    test('logout nettoie la session même si le serveur échoue', () async {
      final storage = FakeSecureStorage()..token = 'jeton-123';
      final session = SessionController(storage: storage);
      await session.setSession('jeton-123', _user);
      final adapter = FakeAdapter(
        (_) async => jsonResponse({'message': 'Erreur serveur'}, 500),
      );
      final repository = ApiAuthRepository(
        dio: dioWith(adapter),
        session: session,
      );

      await repository.logout();

      expect(adapter.requests.single.path, '/auth/logout');
      expect(session.user, isNull);
      expect(storage.token, isNull);
    });

    test(
      'updatePhone sans utilisateur en réponse repart de la session',
      () async {
        final storage = FakeSecureStorage();
        final session = SessionController(storage: storage);
        await session.setSession('jeton-123', _user);
        final adapter = FakeAdapter(
          (_) async => jsonResponse({'data': null}, 200),
        );
        final repository = ApiAuthRepository(
          dio: dioWith(adapter),
          session: session,
        );

        final updated = await repository.updatePhone('+229 01 00 00 00 00');

        expect(updated.phone, '+229 01 00 00 00 00');
        expect(updated.name, _user.name);
        expect(adapter.requests.single.method, 'PUT');
        expect(adapter.requests.single.path, '/auth/profile');
      },
    );
  });

  group('LoginPage', () {
    testWidgets('connexion réussie : session + onLoggedIn', (tester) async {
      final repository = FakeAuthRepository();
      AppUser? loggedIn;
      await tester.pumpWidget(
        _app(
          LoginPage(
            repository: repository,
            onLoggedIn: (user) => loggedIn = user,
          ),
        ),
      );

      expect(find.text('Présence'), findsOneWidget);
      await _fillLogin(tester);
      await tester.tap(find.text('Se connecter'));
      await tester.pumpAndSettle();

      expect(repository.lastEmail, 'k.benali@entreprise.example');
      expect(repository.lastPassword, 'motdepasse1');
      expect(loggedIn?.id, _user.id);
      expect(sessionController.user?.id, _user.id);
      expect(sessionController.isLoggedIn, isTrue);
    });

    testWidgets('validation française des champs vides', (tester) async {
      final repository = FakeAuthRepository();
      await tester.pumpWidget(_app(LoginPage(repository: repository)));

      await tester.tap(find.text('Se connecter'));
      await tester.pumpAndSettle();

      expect(find.text('Saisissez votre adresse e-mail.'), findsOneWidget);
      expect(find.text('Saisissez votre mot de passe.'), findsOneWidget);
      expect(repository.lastEmail, isNull);
    });

    testWidgets('422 identifiants : erreur affichée sous le champ e-mail', (
      tester,
    ) async {
      final repository = FakeAuthRepository()
        ..loginError = const ApiException(
          'Ces identifiants ne correspondent pas à nos enregistrements.',
          statusCode: 422,
          fieldErrors: {
            'email': [
              'Ces identifiants ne correspondent pas à nos enregistrements.',
            ],
          },
        );
      await tester.pumpWidget(_app(LoginPage(repository: repository)));

      await _fillLogin(tester);
      await tester.tap(find.text('Se connecter'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Ces identifiants ne correspondent pas à nos enregistrements.',
        ),
        findsOneWidget,
      );
      expect(sessionController.isLoggedIn, isFalse);
    });

    testWidgets('403 compte inactif : message serveur en bandeau', (
      tester,
    ) async {
      final repository = FakeAuthRepository()
        ..loginError = const ApiException(
          'Ce compte est désactivé. Contactez le Directeur.',
          statusCode: 403,
        );
      await tester.pumpWidget(_app(LoginPage(repository: repository)));

      await _fillLogin(tester);
      await tester.tap(find.text('Se connecter'));
      await tester.pumpAndSettle();

      expect(
        find.text('Ce compte est désactivé. Contactez le Directeur.'),
        findsOneWidget,
      );
      expect(sessionController.isLoggedIn, isFalse);
    });

    testWidgets('état de chargement pendant la connexion', (tester) async {
      final completer = Completer<AuthSession>();
      final repository = FakeAuthRepository()..loginCompleter = completer;
      await tester.pumpWidget(_app(LoginPage(repository: repository)));

      await _fillLogin(tester);
      await tester.tap(find.text('Se connecter'));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Se connecter'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(button.onPressed, isNull);

      completer.complete(const AuthSession(token: 'jeton', user: _user));
      await tester.pumpAndSettle();
      expect(sessionController.isLoggedIn, isTrue);
    });

    testWidgets('œil afficher / masquer le mot de passe', (tester) async {
      await tester.pumpWidget(
        _app(LoginPage(repository: FakeAuthRepository())),
      );

      EditableText editable() => tester.widget<EditableText>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Mot de passe'),
          matching: find.byType(EditableText),
        ),
      );
      expect(editable().obscureText, isTrue);

      await tester.tap(find.byTooltip('Afficher le mot de passe'));
      await tester.pump();
      expect(editable().obscureText, isFalse);

      await tester.tap(find.byTooltip('Masquer le mot de passe'));
      await tester.pump();
      expect(editable().obscureText, isTrue);
    });
  });

  group('ForgotPasswordPage', () {
    testWidgets('navigation depuis la connexion puis envoi confirmé', (
      tester,
    ) async {
      final repository = FakeAuthRepository();
      await tester.pumpWidget(_app(LoginPage(repository: repository)));

      await tester.tap(find.text('Mot de passe oublié ?'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordPage), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Adresse e-mail'),
        'k.benali@entreprise.example',
      );
      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      expect(repository.forgotEmail, 'k.benali@entreprise.example');
      expect(find.text('E-mail envoyé'), findsOneWidget);
      expect(
        find.textContaining('k.benali@entreprise.example'),
        findsOneWidget,
      );

      await tester.tap(find.text('Retour à la connexion'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
    });

    testWidgets('e-mail invalide refusé avant envoi', (tester) async {
      final repository = FakeAuthRepository();
      await tester.pumpWidget(_app(ForgotPasswordPage(repository: repository)));

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Adresse e-mail'),
        'pas-un-email',
      );
      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      expect(
        find.text("Cette adresse e-mail n'est pas valide."),
        findsOneWidget,
      );
      expect(repository.forgotEmail, isNull);
    });

    testWidgets('404 serveur : message Directeur affiché', (tester) async {
      final repository = FakeAuthRepository()
        ..forgotError = const ApiException(
          'Contactez le Directeur pour réinitialiser votre mot de passe.',
          statusCode: 404,
        );
      await tester.pumpWidget(_app(ForgotPasswordPage(repository: repository)));

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Adresse e-mail'),
        'k.benali@entreprise.example',
      );
      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Contactez le Directeur pour réinitialiser votre mot de passe.',
        ),
        findsOneWidget,
      );
      expect(find.text('E-mail envoyé'), findsNothing);
    });
  });
}
