import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/requests_repository.dart';
import '../domain/leave_request.dart';
import 'request_card.dart';

/// Demandes à valider (Honoré, issue #14) : Responsable / RH et Directeur.
/// Détail en feuille du bas, approbation avec confirmation, refus avec
/// commentaire obligatoire. On ne valide pas sa propre demande (403).
class TeamRequestsPage extends StatefulWidget {
  const TeamRequestsPage({super.key, this.repository, this.currentUserId});

  final RequestsRepository? repository;

  /// Id de l'utilisateur connecté ; par défaut celui de la session.
  /// Injectable pour les tests.
  final int? currentUserId;

  @override
  State<TeamRequestsPage> createState() => _TeamRequestsPageState();
}

class _TeamRequestsPageState extends State<TeamRequestsPage> {
  late final RequestsRepository _repository =
      widget.repository ?? ApiRequestsRepository();

  RequestStatus? _status = RequestStatus.pending;
  List<LeaveRequest> _requests = const [];
  bool _loading = true;
  bool _deciding = false;
  String? _error;

  int? get _currentUserId => widget.currentUserId ?? sessionController.user?.id;

  bool _isOwn(LeaveRequest request) =>
      _currentUserId != null && request.userId == _currentUserId;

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
      final requests = await _repository.teamRequests(status: _status);
      if (!mounted) return;
      setState(() {
        _requests = requests;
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

  Future<void> _decide(
    LeaveRequest request,
    Future<LeaveRequest> Function() action,
    String successMessage,
  ) async {
    setState(() => _deciding = true);
    try {
      await action();
      if (!mounted) return;
      showAppSnackBar(context, successMessage);
      await _load();
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, toApiException(e).message, error: true);
    } finally {
      if (mounted) setState(() => _deciding = false);
    }
  }

  Future<void> _approve(LeaveRequest request) async {
    final confirmed = await confirmAction(
      context,
      title: 'Approuver la demande',
      message:
          'Approuver la demande de ${request.requesterLabel} '
          '(${request.type.label.toLowerCase()}, ${request.periodLabel.toLowerCase()}) ?',
      confirmLabel: 'Approuver',
    );
    if (!confirmed || !mounted) return;
    await _decide(
      request,
      () => _repository.approve(request.id),
      'Demande approuvée.',
    );
  }

  Future<void> _reject(LeaveRequest request) async {
    final comment = await showDialog<String>(
      context: context,
      builder: (_) => _RejectDialog(request: request),
    );
    if (comment == null || comment.trim().isEmpty || !mounted) return;
    await _decide(
      request,
      () => _repository.reject(request.id, comment),
      'Demande refusée.',
    );
  }

  void _showDetail(LeaveRequest request) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _RequestDetailSheet(
        request: request,
        isOwn: _isOwn(request),
        onApprove: () {
          Navigator.of(sheetContext).pop();
          _approve(request);
        },
        onReject: () {
          Navigator.of(sheetContext).pop();
          _reject(request);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Demandes à valider')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: RequestStatusFilter(
              value: _status,
              onChanged: (status) {
                setState(() => _status = status);
                _load();
              },
            ),
          ),
          if (_deciding) const LinearProgressIndicator(color: AppTheme.primary),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const LoadingState(message: 'Chargement des demandes…');
    }
    if (_error != null) {
      return ErrorState(message: _error!, onRetry: _load);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: _requests.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 80),
                EmptyState(
                  icon: Icons.fact_check_outlined,
                  title: _status == RequestStatus.pending
                      ? 'Aucune demande en attente'
                      : 'Aucun résultat',
                  message: _status == RequestStatus.pending
                      ? "Toutes les demandes de l'équipe ont été traitées."
                      : 'Aucune demande ne correspond à ce filtre.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: _requests.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) {
                final request = _requests[index];
                return RequestCard(
                  request: request,
                  showRequester: true,
                  onTap: _deciding ? null : () => _showDetail(request),
                );
              },
            ),
    );
  }
}

class _RequestDetailSheet extends StatelessWidget {
  const _RequestDetailSheet({
    required this.request,
    required this.isOwn,
    required this.onApprove,
    required this.onReject,
  });

  final LeaveRequest request;
  final bool isOwn;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final subtitle = [
      if (r.requesterMatricule?.isNotEmpty ?? false) r.requesterMatricule!,
      if (r.requesterDepartment?.isNotEmpty ?? false) r.requesterDepartment!,
    ].join(' · ');
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                UserAvatar(initials: r.requesterInitials),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.requesterLabel,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          style: const TextStyle(color: Color(0xFF5B625E)),
                        ),
                    ],
                  ),
                ),
                AppBadge(r.status.label, tone: r.status.tone),
              ],
            ),
            const SizedBox(height: 18),
            _DetailRow(label: 'Type', value: r.type.label),
            _DetailRow(label: 'Période', value: r.periodLabel),
            _DetailRow(
              label: 'Motif',
              value: r.reason.trim().isEmpty ? 'Non précisé' : r.reason,
            ),
            _DetailRow(
              label: 'Justificatif',
              value: r.hasAttachment ? 'Joint à la demande' : 'Aucun',
            ),
            if (r.reviewComment?.trim().isNotEmpty ?? false)
              _DetailRow(
                label: r.status == RequestStatus.rejected
                    ? 'Motif du refus'
                    : 'Réponse du responsable',
                value: r.reviewComment!,
              ),
            const SizedBox(height: 18),
            if (r.isPending && isOwn)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F3EE),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 20,
                      color: Color(0xFF5B625E),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'C\'est votre propre demande : vous ne pouvez pas '
                        'la valider vous-même.',
                      ),
                    ),
                  ],
                ),
              )
            else if (r.isPending)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onReject,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFA3261D),
                        side: const BorderSide(color: Color(0xFFA3261D)),
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.close),
                      label: const Text('Refuser'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onApprove,
                      icon: const Icon(Icons.check),
                      label: const Text('Approuver'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF5B625E),
            ),
          ),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 15.5)),
        ],
      ),
    );
  }
}

/// Refus : le commentaire est obligatoire, le bouton reste désactivé
/// tant qu'il est vide.
class _RejectDialog extends StatefulWidget {
  const _RejectDialog({required this.request});

  final LeaveRequest request;

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canSubmit = _controller.text.trim().isNotEmpty;
    return AlertDialog(
      title: const Text('Refuser la demande'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Demande de ${widget.request.requesterLabel}. '
            'Le motif du refus sera visible par l\'employé.',
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Motif du refus (obligatoire)',
              hintText: 'Expliquez la raison du refus',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFA3261D),
            minimumSize: const Size(0, 48),
          ),
          onPressed: canSubmit
              ? () => Navigator.of(context).pop(_controller.text.trim())
              : null,
          child: const Text('Refuser'),
        ),
      ],
    );
  }
}
