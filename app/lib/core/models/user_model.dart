enum AppRole {
  customer('CUSTOMER'),
  homeTailor('HOME_TAILOR'),
  orgOwner('ORG_OWNER'),
  orgTailor('ORG_TAILOR'),
  serviceProvider('SERVICE_PROVIDER'),
  admin('ADMIN');

  const AppRole(this.apiValue);
  final String apiValue;

  static AppRole fromApi(String value) {
    return AppRole.values.firstWhere(
      (r) => r.apiValue == value,
      orElse: () => AppRole.customer,
    );
  }
}

enum RoleStatus {
  active('ACTIVE'),
  pending('PENDING'),
  rejected('REJECTED'),
  revoked('REVOKED');

  const RoleStatus(this.apiValue);
  final String apiValue;

  static RoleStatus fromApi(String value) {
    return RoleStatus.values.firstWhere(
      (s) => s.apiValue == value,
      orElse: () => RoleStatus.pending,
    );
  }
}

class UserRoleEntry {
  const UserRoleEntry({required this.role, required this.status});

  final AppRole role;
  final RoleStatus status;

  factory UserRoleEntry.fromJson(Map<String, dynamic> json) {
    return UserRoleEntry(
      role: AppRole.fromApi(json['role'] as String),
      status: RoleStatus.fromApi(json['status'] as String),
    );
  }
}

class UserModel {
  const UserModel({
    required this.id,
    required this.phoneLast4,
    required this.displayName,
    required this.preferredLanguage,
    required this.unitPreference,
    required this.roles,
    required this.activeRoles,
  });

  final String id;
  final String phoneLast4;
  final String displayName;
  final String preferredLanguage;
  final String unitPreference;
  final List<UserRoleEntry> roles;
  final List<AppRole> activeRoles;

  bool get isAdmin => activeRoles.contains(AppRole.admin);
  bool get isTailorOrOwner =>
      activeRoles.contains(AppRole.homeTailor) ||
      activeRoles.contains(AppRole.orgTailor) ||
      activeRoles.contains(AppRole.orgOwner);
  bool get needsRoleSelection => roles.isEmpty;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final roleList = (json['roles'] as List<dynamic>? ?? [])
        .map((e) => UserRoleEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    final activeList = (json['activeRoles'] as List<dynamic>? ?? [])
        .map((e) => AppRole.fromApi(e as String))
        .toList();

    return UserModel(
      id: json['id'] as String,
      phoneLast4: (json['phoneLast4'] as String?) ?? '0000',
      displayName: (json['displayName'] as String?) ?? '',
      preferredLanguage: (json['preferredLanguage'] as String?) ?? 'en',
      unitPreference: (json['unitPreference'] as String?) ?? 'in',
      roles: roleList,
      activeRoles: activeList,
    );
  }
}
