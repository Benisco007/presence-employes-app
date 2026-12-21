import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/domain/auth_validators.dart';
import '../../auth/presentation/auth_widgets.dart';

/// Mon profil (Mindy, issue #10), fidèle à la maquette de référence :
/// avatar à initiales, nom, rôle, carte d'informations (matricule,
/// service, rôle, e-mail), téléphone modifiable, changement de mot de
/// passe repliable, déconnexion avec confirmation.
///
/// Les données viennent de [sessionController] ; les modifications
/// passent par [AuthRepository] (PUT /auth/profile,
/// POST /auth/change-password, POST /auth/logout).
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.repository, this.onLoggedOut});

  final AuthRepository? repository;
  final VoidCallback? onLoggedOut;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final AuthRepository _repository =
      widget.repository ?? ApiAuthRepository();

  final _phoneFormKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordFormKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _editingPhone = false;
  bool _savingPhone = false;
  bool _passwordOpen = false;
  bool _savingPassword = false;
  bool _loggingOut = false;
  String? _phoneServerError;
  String? _currentPasswordServerError;
  String? _newPasswordServerError;

  @override
  void dispose() {
    _phoneController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _savePhone() async {
    setState(() => _phoneServerError = null);
    if (!(_phoneFormKey.currentState?.validate() ?? false)) return;

    setState(() => _savingPhone = true);
    try {
      final updated = await _repository.updatePhone(_phoneController.text);
      sessionController.updateUser(updated);
      if (!mounted) return;
      setState(() => _editingPhone = false);
      showAppSnackBar(context, 'Numéro de téléphone mis à jour');
    } catch (e) {
      if (!mounted) return;
      final error = toApiException(e);
      final phoneError = error.errorFor('phone');
      if (phoneError != null) {
        setState(() => _phoneServerError = phoneError);
        _phoneFormKey.currentState?.validate();
      }
      if (error.message != phoneError) {
        showAppSnackBar(context, error.message, error: true);
      }
    } finally {
      if (mounted) setState(() => _savingPhone = false);
    }
  }

  Future<void> _savePassword() async {
    setState(() {
      _currentPasswordServerError = null;
      _newPasswordServerError = null;
    });
    if (!(_passwordFormKey.currentState?.validate() ?? false)) return;

    setState(() => _savingPassword = true);
    try {
      await _repository.changePassword(
        currentPassword: _currentPasswordController.text,
        newPassword: _newPasswordController.text,
      );
      if (!mounted) return;
      setState(() => _passwordOpen = false);
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      showAppSnackBar(context, 'Mot de passe modifié');
    } catch (e) {
      if (!mounted) return;
      final error = toApiException(e);
      final currentError = error.errorFor('current_password');
      final newError = error.errorFor('new_password');
      setState(() {
        _currentPasswordServerError = currentError;
        _newPasswordServerError = newError;
      });
      _passwordFormKey.currentState?.validate();
      if (error.message != currentError && error.message != newError) {
        showAppSnackBar(context, error.message, error: true);
      }
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  Future<void> _logout() async {
    final confirmed = await confirmAction(
      context,
      title: 'Se déconnecter ?',
      message:
          'Vous devrez saisir à nouveau votre e-mail et votre mot de passe.',
      confirmLabel: 'Se déconnecter',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _loggingOut = true);
    try {
      // Le repository nettoie la session locale même si le serveur
      // est injoignable.
      await _repository.logout();
      if (!mounted) return;
      widget.onLoggedOut?.call();
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, toApiException(e).message, error: true);
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: authBackground,
      appBar: AppBar(title: const Text('Mon profil')),
      body: ListenableBuilder(
        listenable: sessionController,
        builder: (context, _) {
          final user = sessionController.user;
          if (user == null) {
            return const EmptyState(
              icon: Icons.person_outline,
              title: 'Aucune session active',
              message: 'Connectez-vous pour voir votre profil.',
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    UserAvatar(initials: user.initials, radius: 42),
                    const SizedBox(height: 12),
                    Text(
                      user.name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.role.label,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Color(0xFF5B625E),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _InfoRow(
                        label: 'Matricule',
                        value: user.matricule ?? '—',
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      _InfoRow(
                        label: 'Service',
                        value: user.department?.name ?? '—',
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      _InfoRow(label: 'Rôle', value: user.role.label),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      _InfoRow(label: 'E-mail', value: user.email),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AppCard(child: _buildPhoneSection(user.phone)),
                const SizedBox(height: 16),
                AppCard(child: _buildPasswordSection()),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _loggingOut ? null : _logout,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFA3261D),
                    side: const BorderSide(color: Color(0xFFA3261D)),
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: _loggingOut
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Color(0xFFA3261D),
                          ),
                        )
                      : const Icon(Icons.logout),
                  label: const Text('Se déconnecter'),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Version 1.0',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF5B625E)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPhoneSection(String? phone) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Téléphone',
                style: TextStyle(fontSize: 14.5, color: Color(0xFF5B625E)),
              ),
            ),
            if (!_editingPhone)
              TextButton.icon(
                onPressed: () => setState(() {
                  _editingPhone = true;
                  _phoneServerError = null;
                  _phoneController.text = phone ?? '';
                }),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Modifier'),
              ),
          ],
        ),
        if (!_editingPhone)
          Text(
            (phone == null || phone.isEmpty) ? '—' : phone,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          )
        else
          Form(
            key: _phoneFormKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  onFieldSubmitted: (_) => _savePhone(),
                  decoration: const InputDecoration(
                    labelText: 'Nouveau numéro',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: (value) =>
                      validatePhone(value) ?? _phoneServerError,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _savingPhone
                            ? null
                            : () => setState(() {
                                _editingPhone = false;
                                _phoneServerError = null;
                              }),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Annuler'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: LoadingFilledButton(
                        label: 'Enregistrer',
                        loading: _savingPhone,
                        onPressed: _savePhone,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPasswordSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _passwordOpen = !_passwordOpen),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                const Icon(Icons.lock_outline, color: Color(0xFF14532D)),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Changer mon mot de passe',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
                Icon(
                  _passwordOpen
                      ? Icons.keyboard_arrow_down
                      : Icons.keyboard_arrow_right,
                  color: const Color(0xFF5B625E),
                ),
              ],
            ),
          ),
        ),
        if (_passwordOpen)
          Form(
            key: _passwordFormKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                PasswordField(
                  controller: _currentPasswordController,
                  label: 'Mot de passe actuel',
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.password],
                  validator: (value) =>
                      validateCurrentPassword(value) ??
                      _currentPasswordServerError,
                ),
                const SizedBox(height: 12),
                PasswordField(
                  controller: _newPasswordController,
                  label: 'Nouveau mot de passe',
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  validator: (value) =>
                      validateNewPassword(value) ?? _newPasswordServerError,
                ),
                const SizedBox(height: 6),
                const Text(
                  '8 caractères minimum, avec au moins un chiffre.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF5B625E)),
                ),
                const SizedBox(height: 12),
                PasswordField(
                  controller: _confirmPasswordController,
                  label: 'Confirmer le nouveau mot de passe',
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  onFieldSubmitted: (_) => _savePassword(),
                  validator: (value) => validatePasswordConfirmation(
                    value,
                    _newPasswordController.text,
                  ),
                ),
                const SizedBox(height: 16),
                LoadingFilledButton(
                  label: 'Mettre à jour le mot de passe',
                  loading: _savingPassword,
                  onPressed: _savePassword,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(fontSize: 14.5, color: Color(0xFF5B625E)),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
