import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../data/auth_repository.dart';
import '../domain/auth_validators.dart';
import 'auth_widgets.dart';

/// Mot de passe oublié (Mindy, issue #10), fidèle à la maquette :
/// e-mail, envoi du lien, confirmation affichée.
///
/// L'endpoint POST /auth/forgot-password n'est pas encore dans le
/// contrat : si le serveur répond 404, le repository renvoie un message
/// invitant à contacter le Directeur, affiché ici en bandeau d'erreur.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, this.repository});

  final AuthRepository? repository;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  late final AuthRepository _repository =
      widget.repository ?? ApiAuthRepository();

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  bool _loading = false;
  bool _sent = false;
  String? _serverError;
  String? _emailServerError;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _serverError = null;
      _emailServerError = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _loading = true);
    try {
      await _repository.forgotPassword(_emailController.text);
      if (!mounted) return;
      setState(() => _sent = true);
    } catch (e) {
      if (!mounted) return;
      final error = toApiException(e);
      final emailError = error.errorFor('email');
      setState(() {
        _emailServerError = emailError;
        _serverError = error.message == emailError ? null : error.message;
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
      appBar: AppBar(title: const Text('Mot de passe oublié')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: _sent ? _buildSent() : _buildForm(),
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            "Saisissez l'adresse e-mail de votre compte. Nous vous "
            'enverrons un lien pour choisir un nouveau mot de passe.',
            style: TextStyle(fontSize: 15.5, color: Color(0xFF5B625E)),
          ),
          const SizedBox(height: 16),
          if (_serverError != null) ...[
            AppErrorBanner(_serverError!),
            const SizedBox(height: 16),
          ],
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.username],
            onFieldSubmitted: (_) => _send(),
            decoration: const InputDecoration(
              labelText: 'Adresse e-mail',
              hintText: 'prenom.nom@entreprise.fr',
              prefixIcon: Icon(Icons.mail_outline),
            ),
            validator: (value) => validateEmail(value) ?? _emailServerError,
          ),
          const SizedBox(height: 20),
          LoadingFilledButton(
            label: 'Envoyer le lien',
            loading: _loading,
            onPressed: _send,
          ),
        ],
      ),
    );
  }

  Widget _buildSent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSuccessBanner(
          title: 'E-mail envoyé',
          message:
              'Si un compte existe pour ${_emailController.text.trim()}, '
              "un message contenant le lien de réinitialisation vient "
              "d'être envoyé.",
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Retour à la connexion'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => setState(() => _sent = false),
          child: const Text('Renvoyer un e-mail'),
        ),
      ],
    );
  }
}
