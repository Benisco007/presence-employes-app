import '../../../core/models/app_user.dart';

/// Modèles de l'espace Directeur (Honoré, issue #16).
/// Contrat : docs/api.md. Réutilise AppUser, Department (core) et
/// CompanySettings (attendance) ; seuls l'audit et les compteurs du jour
/// sont propres à ce module.

/// Données saisies dans le formulaire employé (création par le Directeur
/// uniquement, pas d'inscription libre). Le matricule est généré serveur.
class EmployeeInput {
  const EmployeeInput({
    required this.name,
    required this.email,
    required this.role,
    required this.departmentId,
    this.phone,
    this.password,
  });

  final String name;
  final String email;
  final String? phone;
  final UserRole role;
  final int departmentId;

  /// Mot de passe initial, création uniquement (absent en édition).
  final String? password;

  Map<String, dynamic> toJson() => {
    'name': name,
    'email': email,
    if (phone != null && phone!.isNotEmpty) 'phone': phone,
    'role': role.apiValue,
    'department_id': departmentId,
    if (password != null && password!.isNotEmpty) 'password': password,
  };
}

/// Compteurs du jour (GET /dashboard/today).
class DashboardToday {
  const DashboardToday({
    required this.present,
    required this.late,
    required this.absent,
    required this.onLeave,
    required this.toVerify,
  });

  final int present;
  final int late;
  final int absent;
  final int onLeave;
  final int toVerify;

  /// Employés attendus aujourd'hui (hors congés).
  int get expected => present + late + absent;

  /// Taux de présence en pourcentage (0 si personne n'est attendu).
  int get presenceRate =>
      expected == 0 ? 0 : ((present + late) / expected * 100).round();

  factory DashboardToday.fromJson(Map<String, dynamic> json) {
    int read(String key) => (json[key] as num?)?.toInt() ?? 0;
    return DashboardToday(
      present: read('present'),
      late: read('late'),
      absent: read('absent'),
      onLeave: read('on_leave'),
      toVerify: read('to_verify'),
    );
  }
}

/// Catégories du journal d'audit (icônes et filtres de la maquette).
enum AuditCategory {
  correction('Correction'),
  validation('Validation'),
  settings('Paramètres'),
  account('Compte'),
  department('Service'),
  other('Action');

  const AuditCategory(this.label);
  final String label;
}

/// Entrée du journal d'audit (GET /audit-logs), parsée de façon tolérante :
/// le back-end n'est pas encore figé, on accepte plusieurs noms de champs
/// (action/type, description/message, user.name ou user_id).
class AuditLogEntry {
  const AuditLogEntry({
    required this.id,
    required this.authorName,
    required this.action,
    required this.description,
    this.authorId,
    this.createdAt,
  });

  final int id;
  final String authorName;
  final int? authorId;

  /// Type d'action brut renvoyé par le serveur (ex. "employee.deactivated").
  final String action;
  final String description;
  final DateTime? createdAt;

  AuditCategory get category {
    final text = '$action $description'.toLowerCase();
    if (text.contains('correct')) return AuditCategory.correction;
    if (text.contains('valid') ||
        text.contains('approuv') ||
        text.contains('refus') ||
        text.contains('demande') ||
        text.contains('request')) {
      return AuditCategory.validation;
    }
    if (text.contains('param') || text.contains('setting')) {
      return AuditCategory.settings;
    }
    if (text.contains('service') ||
        text.contains('department') ||
        text.contains('département')) {
      return AuditCategory.department;
    }
    if (text.contains('compte') ||
        text.contains('employ') ||
        text.contains('user') ||
        text.contains('activ')) {
      return AuditCategory.account;
    }
    return AuditCategory.other;
  }

  /// Libellé lisible de l'action brute ("employee.deactivated" →
  /// "Employee deactivated"), utilisé si la description est vide.
  String get actionLabel {
    final cleaned = action.replaceAll(RegExp(r'[._-]+'), ' ').trim();
    if (cleaned.isEmpty) return 'Action';
    return cleaned[0].toUpperCase() + cleaned.substring(1);
  }

  String get displayText => description.isNotEmpty ? description : actionLabel;

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) {
    final user = json['user'];
    final userMap = user is Map<String, dynamic> ? user : null;
    final authorId =
        (json['user_id'] as num?)?.toInt() ?? (userMap?['id'] as num?)?.toInt();
    final authorName =
        (userMap?['name'] as String?) ??
        (json['author'] as String?) ??
        (json['user_name'] as String?) ??
        (authorId != null ? 'Utilisateur #$authorId' : 'Système');
    return AuditLogEntry(
      id: (json['id'] as num?)?.toInt() ?? 0,
      authorName: authorName,
      authorId: authorId,
      action:
          (json['action'] as String?) ??
          (json['type'] as String?) ??
          (json['event'] as String?) ??
          '',
      description:
          (json['description'] as String?) ??
          (json['message'] as String?) ??
          (json['details'] as String?) ??
          '',
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
    );
  }
}
