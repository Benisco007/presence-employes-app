import 'package:flutter/material.dart';

import '../../attendance/data/attendance_repository.dart';
import '../../attendance/domain/attendance.dart';
import '../../attendance/presentation/status_badge.dart';

/// Historique personnel (issue #13) : filtres période/statut, pagination.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, this.repository, this.now});

  final AttendanceRepository? repository;
  final DateTime Function()? now;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

enum _Period {
  week('Cette semaine', 7),
  month('Ce mois', 30),
  all('Tout', null);

  const _Period(this.label, this.days);
  final String label;
  final int? days;
}

class _HistoryPageState extends State<HistoryPage> {
  late final AttendanceRepository _repository =
      widget.repository ?? ApiAttendanceRepository();

  _Period _period = _Period.month;
  AttendanceStatus? _status;
  List<AttendanceRecord> _records = const [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  DateTime get _now => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    setState(() {
      if (reset) {
        _loading = true;
        _page = 1;
      } else {
        _loadingMore = true;
      }
      _error = null;
    });
    try {
      final days = _period.days;
      final result = await _repository.history(
        from: days == null ? null : _now.subtract(Duration(days: days - 1)),
        to: _now,
        status: _status,
        page: _page,
      );
      if (!mounted) return;
      setState(() {
        _records = reset ? result.records : [..._records, ...result.records];
        _hasMore = result.hasMore;
        _loading = false;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error =
            'Impossible de charger l\'historique. '
            'Vérifiez votre connexion, puis réessayez.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historique')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Mes arrivées',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final p in _Period.values)
                      ChoiceChip(
                        label: Text(p.label),
                        selected: _period == p,
                        onSelected: (_) {
                          setState(() => _period = p);
                          _load(reset: true);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Tous les statuts'),
                      selected: _status == null,
                      onSelected: (_) {
                        setState(() => _status = null);
                        _load(reset: true);
                      },
                    ),
                    for (final s in const [
                      AttendanceStatus.present,
                      AttendanceStatus.late,
                      AttendanceStatus.absent,
                      AttendanceStatus.leave,
                      AttendanceStatus.toVerify,
                    ])
                      ChoiceChip(
                        label: Text(s.label),
                        selected: _status == s,
                        onSelected: (_) {
                          setState(() => _status = s);
                          _load(reset: true);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF14532D)),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => _load(reset: true),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }
    if (_records.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Aucune arrivée ne correspond à ces filtres sur la période choisie.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      itemCount: _records.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        if (i == _records.length) {
          return OutlinedButton(
            onPressed: _loadingMore
                ? null
                : () {
                    _page++;
                    _load(reset: false);
                  },
            child: Text(_loadingMore ? 'Chargement…' : 'Charger plus'),
          );
        }
        final r = _records[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatShortDate(r.capturedAt),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Arrivée à ${formatHour(r.capturedAt)}',
                      style: const TextStyle(color: Color(0xFF5A5A52)),
                    ),
                  ],
                ),
                StatusBadge(status: r.status),
              ],
            ),
          ),
        );
      },
    );
  }
}
