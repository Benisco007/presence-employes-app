import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../domain/leave_request.dart';

/// Carte d'une demande, fidèle à la maquette : icône de type dans un
/// cercle vert pâle, badge de statut sobre, période, motif, justificatif,
/// et encadré de réponse du responsable quand il y en a une.
class RequestCard extends StatelessWidget {
  const RequestCard({
    super.key,
    required this.request,
    this.showRequester = false,
    this.onTap,
  });

  final LeaveRequest request;
  final bool showRequester;
  final VoidCallback? onTap;

  static IconData iconFor(RequestType type) => switch (type) {
    RequestType.leave => Icons.calendar_month_outlined,
    RequestType.absence => Icons.person_outline,
    RequestType.justification => Icons.attach_file,
  };

  @override
  Widget build(BuildContext context) {
    final r = request;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: const Color(0xFFDCEBE4),
              child: Icon(iconFor(r.type), color: AppTheme.primary, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          showRequester ? r.requesterLabel : r.type.label,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AppBadge(r.status.label, tone: r.status.tone),
                    ],
                  ),
                  if (showRequester)
                    Text(
                      r.type.label,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF5B625E),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(r.periodLabel, style: const TextStyle(fontSize: 14.5)),
                  if (r.reason.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      r.reason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF5B625E),
                      ),
                    ),
                  ],
                  if (r.hasAttachment) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.attach_file,
                          size: 15,
                          color: Color(0xFF5B625E),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Justificatif joint',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF5B625E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (r.status == RequestStatus.rejected &&
            (r.reviewComment?.trim().isNotEmpty ?? false))
          _ReviewBox(
            title: 'Motif du refus',
            text: r.reviewComment!,
            background: const Color(0xFFFBECEB),
            border: const Color(0xFFF0BDB8),
            foreground: const Color(0xFF8C1F18),
          ),
        if (r.status == RequestStatus.approved &&
            (r.reviewComment?.trim().isNotEmpty ?? false))
          _ReviewBox(
            title: 'Réponse du responsable',
            text: r.reviewComment!,
            background: const Color(0xFFE7F3EA),
            border: const Color(0xFFBFDCC8),
            foreground: const Color(0xFF124A27),
          ),
      ],
    );
    if (onTap == null) return AppCard(child: content);
    return AppCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(padding: const EdgeInsets.all(16), child: content),
      ),
    );
  }
}

class _ReviewBox extends StatelessWidget {
  const _ReviewBox({
    required this.title,
    required this.text,
    required this.background,
    required this.border,
    required this.foreground,
  });

  final String title;
  final String text;
  final Color background;
  final Color border;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontWeight: FontWeight.w600, color: foreground),
          ),
          const SizedBox(height: 2),
          Text(text, style: TextStyle(color: foreground)),
        ],
      ),
    );
  }
}

/// Filtre par statut : Toutes / En attente / Approuvées / Refusées.
class RequestStatusFilter extends StatelessWidget {
  const RequestStatusFilter({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final RequestStatus? value;
  final ValueChanged<RequestStatus?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('Toutes'),
            selected: value == null,
            onSelected: (_) => onChanged(null),
          ),
          for (final status in RequestStatus.values) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text(status.filterLabel),
              selected: value == status,
              onSelected: (_) => onChanged(status),
            ),
          ],
        ],
      ),
    );
  }
}
