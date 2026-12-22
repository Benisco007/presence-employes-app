import '../../../core/widgets/app_widgets.dart';

/// Demandes de congé, absence et justification (Honoré, issue #14).
/// Contrat : docs/api.md, section « Demandes ».

enum RequestType {
  leave('leave', 'Congé', 'Jours de congé à venir'),
  absence('absence', 'Absence', 'Absence prévue'),
  justification('justification', 'Justification', 'Justifier un jour passé');

  const RequestType(this.apiValue, this.label, this.hint);
  final String apiValue;
  final String label;
  final String hint;

  static RequestType fromApi(String? value) => values.firstWhere(
    (t) => t.apiValue == value,
    orElse: () => RequestType.leave,
  );
}

enum RequestStatus {
  pending('pending', 'En attente', 'En attente', BadgeTone.orange),
  approved('approved', 'Approuvée', 'Approuvées', BadgeTone.green),
  rejected('rejected', 'Refusée', 'Refusées', BadgeTone.red);

  const RequestStatus(this.apiValue, this.label, this.filterLabel, this.tone);
  final String apiValue;

  /// Libellé du badge sur une demande.
  final String label;

  /// Libellé du filtre (pluriel).
  final String filterLabel;
  final BadgeTone tone;

  static RequestStatus fromApi(String? value) => values.firstWhere(
    (s) => s.apiValue == value,
    orElse: () => RequestStatus.pending,
  );
}

class LeaveRequest {
  const LeaveRequest({
    required this.id,
    required this.userId,
    required this.type,
    required this.status,
    this.startDate,
    this.endDate,
    this.reason = '',
    this.attachmentUrl,
    this.reviewComment,
    this.reviewedBy,
    this.reviewedAt,
    this.createdAt,
    this.requesterName,
    this.requesterMatricule,
    this.requesterDepartment,
  });

  final int id;
  final int userId;
  final RequestType type;
  final RequestStatus status;
  final DateTime? startDate;
  final DateTime? endDate;
  final String reason;
  final String? attachmentUrl;
  final String? reviewComment;
  final int? reviewedBy;
  final DateTime? reviewedAt;
  final DateTime? createdAt;

  /// Demandeur, quand la réponse de l'équipe inclut un objet `user`
  /// imbriqué (le contrat ne le garantit pas : repli sur « Employé #id »).
  final String? requesterName;
  final String? requesterMatricule;
  final String? requesterDepartment;

  bool get isPending => status == RequestStatus.pending;
  bool get hasAttachment =>
      attachmentUrl != null && attachmentUrl!.trim().isNotEmpty;

  String get requesterLabel {
    final name = requesterName?.trim() ?? '';
    return name.isNotEmpty ? name : 'Employé #$userId';
  }

  String get requesterInitials {
    final parts = requesterLabel
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty && !p.startsWith('#'));
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  /// Période lisible : « 24 déc. 2026 » ou « du 24 déc. 2026 au 26 déc. 2026 ».
  String get periodLabel {
    final start = startDate;
    final end = endDate;
    if (start == null && end == null) return 'Dates non précisées';
    if (start != null && end != null) {
      if (_sameDay(start, end)) return formatDateFr(start);
      return 'Du ${formatDateFr(start)} au ${formatDateFr(end)}';
    }
    return formatDateFr((start ?? end)!);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  factory LeaveRequest.fromJson(Map<String, dynamic> json) {
    final user = json['user'];
    final userMap = user is Map<String, dynamic> ? user : null;
    final department = userMap?['department'];
    return LeaveRequest(
      id: (json['id'] as num?)?.toInt() ?? 0,
      userId:
          (json['user_id'] as num?)?.toInt() ??
          (userMap?['id'] as num?)?.toInt() ??
          0,
      type: RequestType.fromApi(json['type'] as String?),
      status: RequestStatus.fromApi(json['status'] as String?),
      startDate: DateTime.tryParse(json['start_date'] as String? ?? ''),
      endDate: DateTime.tryParse(json['end_date'] as String? ?? ''),
      reason: json['reason'] as String? ?? '',
      attachmentUrl: json['attachment_url'] as String?,
      reviewComment: json['review_comment'] as String?,
      reviewedBy: (json['reviewed_by'] as num?)?.toInt(),
      reviewedAt: DateTime.tryParse(json['reviewed_at'] as String? ?? ''),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      requesterName: userMap?['name'] as String?,
      requesterMatricule: userMap?['matricule'] as String?,
      requesterDepartment: department is Map<String, dynamic>
          ? department['name'] as String?
          : null,
    );
  }
}
