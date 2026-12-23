import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/requests_repository.dart';
import '../domain/leave_request.dart';
import 'new_request_page.dart';
import 'request_card.dart';

/// Mes demandes (Honoré, issue #14) : liste, filtre par statut,
/// nouvelle demande, motif de refus visible.
class MyRequestsPage extends StatefulWidget {
  const MyRequestsPage({super.key, this.repository, this.attachmentPicker});

  final RequestsRepository? repository;
  final AttachmentPicker? attachmentPicker;

  @override
  State<MyRequestsPage> createState() => _MyRequestsPageState();
}

class _MyRequestsPageState extends State<MyRequestsPage> {
  late final RequestsRepository _repository =
      widget.repository ?? ApiRequestsRepository();

  RequestStatus? _status;
  List<LeaveRequest> _requests = const [];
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
      final requests = await _repository.myRequests(status: _status);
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

  Future<void> _openNewRequest() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => NewRequestPage(
          repository: _repository,
          attachmentPicker: widget.attachmentPicker,
        ),
      ),
    );
    if (created == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mes demandes')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Congés, absences et justifications',
                  style: TextStyle(color: Color(0xFF5B625E)),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _openNewRequest,
                  icon: const Icon(Icons.add),
                  label: const Text('Nouvelle demande'),
                ),
                const SizedBox(height: 14),
                RequestStatusFilter(
                  value: _status,
                  onChanged: (status) {
                    setState(() => _status = status);
                    _load();
                  },
                ),
              ],
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const LoadingState(message: 'Chargement de vos demandes…');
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
                  icon: Icons.description_outlined,
                  title: _status == null ? 'Aucune demande' : 'Aucun résultat',
                  message: _status == null
                      ? "Vous n'avez fait aucune demande pour le moment."
                      : 'Aucune demande ne correspond à ce filtre.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: _requests.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) => RequestCard(request: _requests[index]),
            ),
    );
  }
}
