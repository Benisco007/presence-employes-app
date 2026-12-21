import 'package:flutter/material.dart';

import '../../../core/models/app_user.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/director_repository.dart';

/// Gestion des services (Directeur) : liste, ajout et modification du nom.
class DepartmentsPage extends StatefulWidget {
  const DepartmentsPage({super.key, this.repository});

  final DirectorRepository? repository;

  @override
  State<DepartmentsPage> createState() => _DepartmentsPageState();
}

class _DepartmentsPageState extends State<DepartmentsPage> {
  late final DirectorRepository _repository =
      widget.repository ?? ApiDirectorRepository();

  List<Department> _departments = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final departments = await _repository.departments();
      if (!mounted) return;
      setState(() {
        _departments = departments;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = toApiException(e).message;
      });
    }
  }

  Future<void> _openEditor([Department? department]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _DepartmentDialog(
        repository: _repository,
        department: department,
        existingNames: [
          for (final d in _departments)
            if (d.id != department?.id) d.name.toLowerCase(),
        ],
      ),
    );
    if (saved == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gestion des services')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: FilledButton.icon(
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.add),
              label: const Text('Ajouter un service'),
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const LoadingState(message: 'Chargement des services…');
    }
    if (_error != null) {
      return ErrorState(message: _error!, onRetry: _load);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: _departments.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                EmptyState(
                  icon: Icons.business_outlined,
                  title: 'Aucun service',
                  message:
                      'Ajoutez un premier service pour organiser vos équipes.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: _departments.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final department = _departments[i];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCEBE4),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.business_outlined,
                            color: AppTheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            department.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: AppTheme.primary,
                          ),
                          tooltip: 'Modifier ${department.name}',
                          onPressed: () => _openEditor(department),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// Dialogue d'ajout / modification d'un service.
class _DepartmentDialog extends StatefulWidget {
  const _DepartmentDialog({
    required this.repository,
    required this.existingNames,
    this.department,
  });

  final DirectorRepository repository;
  final Department? department;

  /// Noms déjà utilisés (en minuscules), hors service en cours d'édition.
  final List<String> existingNames;

  @override
  State<_DepartmentDialog> createState() => _DepartmentDialogState();
}

class _DepartmentDialogState extends State<_DepartmentDialog> {
  late final _name = TextEditingController(text: widget.department?.name ?? '');
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Saisissez le nom du service.');
      return;
    }
    if (widget.existingNames.contains(name.toLowerCase())) {
      setState(() => _error = 'Un service porte déjà ce nom.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.department == null) {
        await widget.repository.createDepartment(name);
      } else {
        await widget.repository.updateDepartment(widget.department!.id, name);
      }
      if (!mounted) return;
      showAppSnackBar(
        context,
        widget.department == null ? 'Service ajouté' : 'Service modifié',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      final error = toApiException(e);
      setState(() {
        _saving = false;
        _error = error.errorFor('name') ?? error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final creating = widget.department == null;
    return AlertDialog(
      title: Text(creating ? 'Nouveau service' : 'Modifier le service'),
      content: TextField(
        controller: _name,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: 'Nom du service',
          hintText: 'Ex. : Logistique',
          errorText: _error,
        ),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          child: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              : const Text('Enregistrer'),
        ),
      ],
    );
  }
}
