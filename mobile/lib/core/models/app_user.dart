/// Utilisateur connecté et rôles (contrat docs/api.md).
enum UserRole {
  employee('employee', 'Employé'),
  manager('manager', 'Responsable / RH'),
  director('director', 'Directeur');

  const UserRole(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static UserRole fromApi(String? value) => values.firstWhere(
    (r) => r.apiValue == value,
    orElse: () => UserRole.employee,
  );
}

class Department {
  const Department({required this.id, required this.name});

  final int id;
  final String name;

  factory Department.fromJson(Map<String, dynamic> json) => Department(
    id: (json['id'] as num?)?.toInt() ?? 0,
    name: json['name'] as String? ?? '',
  );
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.matricule,
    this.department,
    this.isActive = true,
  });

  final int id;
  final String name;
  final String email;
  final String? phone;
  final String? matricule;
  final UserRole role;
  final Department? department;
  final bool isActive;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  AppUser copyWith({String? phone}) => AppUser(
    id: id,
    name: name,
    email: email,
    phone: phone ?? this.phone,
    matricule: matricule,
    role: role,
    department: department,
    isActive: isActive,
  );

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final dept = json['department'];
    return AppUser(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String?,
      matricule: json['matricule'] as String?,
      role: UserRole.fromApi(json['role'] as String?),
      department: dept is Map<String, dynamic>
          ? Department.fromJson(dept)
          : null,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}
