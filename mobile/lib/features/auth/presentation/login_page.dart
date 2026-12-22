import 'package:flutter/material.dart';

import '../../../core/models/app_user.dart';
import '../../../core/network/api_error.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../data/auth_repository.dart';
import '../domain/auth_validators.dart';
import 'auth_widgets.dart';
import 'forgot_password_page.dart';

/// Connexion (Mindy, issue #10), fidèle à la maquette de référence :
/// logo, e-mail, mot de passe avec œil, grand bouton, lien mot de passe
/// oublié. Pas d'inscription libre : les comptes sont créés par le
/// Directeur.
///
/// En cas de succès, la session est enregistrée via [sessionController]
/// puis [onLoggedIn] est appelé avec l'utilisateur connecté.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.repository, this.onLoggedIn});

  final AuthRepository? repository;
  final ValueChanged<AppUser>? onLoggedIn;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final AuthRepository _repository =
      widget.repository ?? ApiAuthRepository();

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false;
  String? _serverError;
  String? _emailServerError;
  String? _passwordServerError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // Les erreurs serveur précédentes ne doivent pas bloquer une nouvelle
    // tentative avec des champs corrigés.
    setState(() {
      _serverError = null;
      _emailServerError = null;
      _passwordServerError = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _loading = true);
    try {
      final session = await _repository.login(
        email: _emailController.text,
        password: _passwordController.text,
      );
      await sessionController.setSession(session.token, session.user);
      if (!mounted) return;
      widget.onLoggedIn?.call(session.user);
    } catch (e) {
      if (!mounted) return;
      final error = toApiException(e);
      final emailError = error.errorFor('email');
      final passwordError = error.errorFor('password');
      setState(() {
        _emailServerError = emailError;
        _passwordServerError = passwordError;
        // Bandeau global sauf si le message est déjà affiché sous un champ
        // (cas typique du 422 identifiants). Le 403 compte inactif et les
        // erreurs réseau passent toujours par le bandeau, avec le message
        // du serveur.
        final alreadyShown =
            error.message == emailError || error.message == passwordError;
        _serverError = alreadyShown ? null : error.message;
      });
      _formKey.currentState?.validate();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: authBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 40, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppTheme.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.fingerprint,
                      size: 40,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Présence',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Application de présence des employés',
                    style: TextStyle(fontSize: 15, color: Color(0xFF5B625E)),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_serverError != null) ...[
                      AppErrorBanner(_serverError!),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      decoration: const InputDecoration(
                        labelText: 'Adresse e-mail',
                        hintText: 'prenom.nom@entreprise.fr',
                        prefixIcon: Icon(Icons.mail_outline),
                      ),
                      validator: (value) =>
                          validateEmail(value) ?? _emailServerError,
                    ),
                    const SizedBox(height: 16),
                    PasswordField(
                      controller: _passwordController,
                      label: 'Mot de passe',
                      hint: 'Votre mot de passe',
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => _submit(),
                      validator: (value) =>
                          validatePassword(value) ?? _passwordServerError,
                    ),
                    const SizedBox(height: 20),
                    LoadingFilledButton(
                      label: 'Se connecter',
                      loading: _loading,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: 4),
                    Center(
                      child: TextButton(
                        onPressed: _loading
                            ? null
                            : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ForgotPasswordPage(
                                    repository: widget.repository,
                                  ),
                                ),
                              ),
                        child: const Text('Mot de passe oublié ?'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Les comptes sont créés par le Directeur. '
                'Sans accès, rapprochez-vous de lui.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: Color(0xFF5B625E)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
