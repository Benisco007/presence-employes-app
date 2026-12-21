import 'package:flutter/material.dart';

import '../../../core/models/app_user.dart';
import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/director_repository.dart';
import '../domain/director.dart';

/// Formulaire employé (Directeur) : création avec mot de passe initial, ou
/// édition sans mot de passe. Le matricule, généré par le serveur, est
/// affiché en lecture seule en édition. Renvoie `true` si un compte a été
/// créé ou modifié.
class EmployeeFormPage extends StatefulWidget {
  const EmployeeFormPage({super.key, this.repository, this.employee});

  final DirectorRepository? repository;

  /// Null en création, employé existant en édition.
  final AppUser? employee;

  @override
  State<EmployeeFormPage> createState() => _EmployeeFormPageState();
}

class _EmployeeFormPageState extends State<EmployeeFormPage> {
  late final DirectorRepository _repository =
      widget.repository ?? ApiDirectorRepository();
  final _formKey = GlobalKey<FormState>();

  late final _name = TextEditingController(text: widget.employee?.name ?? '');
  late final _email = TextEditingController(text: widget.employee?.email ?? '');
  late final _phone = TextEditingController(text: widget.employee?.phone ?? '');
  final _password = TextEditingController();

  late UserRole _role = widget.employee?.role ?? UserRole.employee;
  int? _departmentId;
  List<Department> _departments = const [];
  bool _loadingDepartments = true;
  String? _departmentsError;
  bool _saving = false;
  bool _obscurePassword = true;
  Map<String, String> _serverErrors = const {};

  bool get _isEditing => widget.employee != null;

  @override
  void initState() {
    super.initState();
    _departmentId = widget.employee?.department?.id;
    _loadDepartments();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _loadDepartments() async {
    setState(() {
      _loadingDepartments = true;
      _departmentsError = null;
    });
    try {
      final departments = await _repository.departments();
      if (!mounted) return;
      setState(() {
        _departments = departments;
        _loadingDepartments = false;
        // Pré-sélectionne le premier service en création, et garde celui
        // de l'employé en édition s'il existe toujours.
        if (_departmentId == null && departments.isNotEmpty) {
          _departmentId = departments.first.id;
        }
        if (_departmentId != null &&
            !departments.any((d) => d.id == _departmentId)) {
          _departmentId = departments.isEmpty ? null : departments.first.id;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingDepartments = false;
        _departmentsError = toApiException(e).message;
      });
    }
  }

  Future<void> _submit() async {
    setState(() => _serverErrors = const {});
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_departmentId == null) {
      setState(
        () => _serverErrors = {'department_id': 'Choisissez un service.'},
      );
      return;
    }
    setState(() => _saving = true);
    final input = EmployeeInput(
      name: _name.text.trim(),
      email: _email.text.trim(),
      phone: _phone.text.trim(),
      role: _role,
      departmentId: _departmentId!,
      password: _isEditing ? null : _password.text,
    );
    try {
      if (_isEditing) {
        await _repository.updateEmployee(widget.employee!.id, input);
      } else {
        await _repository.createEmployee(input);
      }
      if (!mounted) return;
      showAppSnackBar(context, _isEditing ? 'Employé modifié' : 'Compte créé');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      final error = toApiException(e);
      setState(() {
        _saving = false;
        _serverErrors = {
          for (final entry in (error.fieldErrors ?? const {}).entries)
            if (entry.value.isNotEmpty) entry.key: entry.value.first,
        };
      });
      // Revalide pour afficher les erreurs 422 sous chaque champ.
      _formKey.currentState?.validate();
      if (_serverErrors.isEmpty) {
        showAppSnackBar(context, error.message, error: true);
      }
    }
  }

  String? _validateName(String? value) {
    if (_serverErrors['name'] != null) return _serverErrors['name'];
    final parts = (value ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty);
    if (parts.length < 2) return 'Saisissez le prénom et le nom.';
    return null;
  }

  String? _validateEmail(String? value) {
    if (_serverErrors['email'] != null) return _serverErrors['email'];
    final email = (value ?? '').trim();
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)) {
      return 'Saisissez une adresse e-mail valide.';
    }
    return null;
  }

  String? _validatePhone(String? value) {
    if (_serverErrors['phone'] != null) return _serverErrors['phone'];
    final phone = (value ?? '').trim();
    if (phone.isEmpty) return null;
    final digits = phone.replaceAll(RegExp(r'[\s.\-()]'), '');
    if (!RegExp(r'^\+?\d{8,15}$').hasMatch(digits)) {
      return 'Saisissez un numéro de téléphone valide.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (_serverErrors['password'] != null) return _serverErrors['password'];
    if ((value ?? '').length < 8) {
      return 'Le mot de passe doit contenir au moins 8 caractères.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? "Modifier l'employé" : 'Nouvel employé'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!_isEditing)
              const AppCard(
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Color(0xFF14532D)),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Le compte est créé par le Directeur. Communiquez '
                        "le mot de passe initial à l'employé en main propre.",
                      ),
                    ),
                  ],
                ),
              ),
            if (_isEditing &&
                widget.employee!.matricule != null &&
                widget.employee!.matricule!.isNotEmpty) ...[
              TextFormField(
                initialValue: widget.employee!.matricule,
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: 'Matricule',
                  helperText: 'Généré par le serveur, non modifiable.',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (!_isEditing) const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nom complet',
                hintText: 'Prénom Nom',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: _validateName,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Adresse e-mail',
                hintText: 'prenom.nom@entreprise.example',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: _validateEmail,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Téléphone',
                hintText: '+229 01 00 00 00 00',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: _validatePhone,
            ),
            const SizedBox(height: 16),
            _dropdown<UserRole>(
              label: 'Rôle',
              value: _role,
              error: _serverErrors['role'],
              items: [
                for (final r in UserRole.values)
                  DropdownMenuItem(value: r, child: Text(r.label)),
              ],
              onChanged: (v) => setState(() => _role = v ?? _role),
            ),
            const SizedBox(height: 16),
            _departmentField(),
            if (!_isEditing) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _password,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Mot de passe initial',
                  helperText: 'Au moins 8 caractères.',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                validator: _validatePassword,
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Text(_isEditing ? 'Enregistrer' : 'Créer le compte'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: const Text('Annuler'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _departmentField() {
    if (_loadingDepartments) {
      return const InputDecorator(
        decoration: InputDecoration(labelText: 'Service'),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text('Chargement des services…'),
          ],
        ),
      );
    }
    if (_departmentsError != null) {
      return InputDecorator(
        decoration: InputDecoration(
          labelText: 'Service',
          errorText: _departmentsError,
        ),
        child: Row(
          children: [
            const Expanded(child: Text('Services indisponibles')),
            TextButton(
              onPressed: _loadDepartments,
              child: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }
    if (_departments.isEmpty) {
      return const InputDecorator(
        decoration: InputDecoration(
          labelText: 'Service',
          errorText: "Aucun service n'existe encore : créez-en un d'abord.",
        ),
        child: Text('Aucun service'),
      );
    }
    return _dropdown<int>(
      label: 'Service',
      value: _departmentId,
      error: _serverErrors['department_id'],
      items: [
        for (final d in _departments)
          DropdownMenuItem(value: d.id, child: Text(d.name)),
      ],
      onChanged: (v) => setState(() => _departmentId = v),
    );
  }

  Widget _dropdown<T>({
    required String label,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    String? error,
  }) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label, errorText: error),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
