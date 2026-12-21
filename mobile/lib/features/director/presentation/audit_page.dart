import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/director_repository.dart';
import '../domain/director.dart';

/// Journal d'audit (Directeur) : actions importantes, de la plus récente
/// à la plus ancienne, avec recherche et filtre par type.
class AuditPage extends StatefulWidget {
  const AuditPage({super.key, this.repository});

  final DirectorRepository? repository;

  @override
  State<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends State<AuditPage> {
  late final DirectorRepository _repository =
      widget.repository ?? ApiDirectorRepository();

  List<AuditLogEntry> _entries = const [];
  bool _loading = true;
  String? _error;
  String _query = '';
  AuditCategory? _category;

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
      final entries = await _repository.auditLogs();
      entries.sort((a, b) {
        final da = a.createdAt;
        final db = b.createdAt;
        if (da == null && db == null) return b.id.compareTo(a.id);
        if (da == null) return 1;
        if (db == null) return -1;
        return db.compareTo(da);
      });
      if (!mounted) return;
      setState(() {
        _entries = entries;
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

  List<AuditLogEntry> get _filtered {
    final q = _query.trim().toLowerCase();
    return _entries.where((e) {
      if (_category != null && e.category != _category) return false;
      if (q.isEmpty) return true;
      return e.displayText.toLowerCase().contains(q) ||
          e.authorName.toLowerCase().contains(q) ||
          e.action.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Journal d'audit")),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SearchField(
                  hint: 'Rechercher une action ou un auteur',
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('Toutes'),
                        selected: _category == null,
                        onSelected: (_) => setState(() => _category = null),
                      ),
                      for (final category in AuditCategory.values)
                        if (category != AuditCategory.other) ...[
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(_filterLabel(category)),
                            selected: _category == category,
                            onSelected: (_) =>
                                setState(() => _category = category),
                          ),
                        ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  String _filterLabel(AuditCategory category) => switch (category) {
    AuditCategory.correction => 'Corrections',
    AuditCategory.validation => 'Validations',
    AuditCategory.settings => 'Paramètres',
    AuditCategory.account => 'Comptes',
    AuditCategory.department => 'Services',
    AuditCategory.other => 'Autres',
  };

  IconData _iconFor(AuditCategory category) => switch (category) {
    AuditCategory.correction => Icons.edit_outlined,
    AuditCategory.validation => Icons.check_circle_outline,
    AuditCategory.settings => Icons.settings_outlined,
    AuditCategory.account => Icons.person_outline,
    AuditCategory.department => Icons.business_outlined,
    AuditCategory.other => Icons.receipt_long_outlined,
  };

  Widget _body() {
    if (_loading) return const LoadingState(message: "Chargement du journal…");
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    final list = _filtered;
    return RefreshIndicator(
      onRefresh: _load,
      child: list.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'Aucune action',
                  message: "Aucune action de ce type n'a été enregistrée.",
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) => _entryCard(list[i]),
            ),
    );
  }

  Widget _entryCard(AuditLogEntry entry) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: Color(0xFFDCEBE4),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _iconFor(entry.category),
                size: 20,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppBadge(entry.category.label),
                  const SizedBox(height: 6),
                  Text(
                    entry.displayText,
                    style: const TextStyle(fontSize: 14.5, height: 1.3),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Par ${entry.authorName}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF5B625E),
                    ),
                  ),
                  if (entry.createdAt != null)
                    Text(
                      formatDateTimeFr(entry.createdAt!.toLocal()),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF5B625E),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
