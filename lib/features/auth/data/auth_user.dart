/// The signed-in account, as returned by the API (`UserResource`).
class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.phone,
    required this.status,
    required this.roles,
    this.email,
    this.avatarUrl,
  });

  final int id;
  final String name;
  final String phone;
  final String? email;

  /// Profile photo (a public address), or null when there is none.
  final String? avatarUrl;
  final String status;
  final List<String> roles;

  bool hasRole(String role) => roles.contains(role);

  /// First word of the name, for greetings.
  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  factory AuthUser.fromJson(Map<String, Object?> json) {
    final roles = json['roles'];

    return AuthUser(
      id: (json['id'] as num).toInt(),
      name: json['name'].toString(),
      phone: json['phone']?.toString() ?? '',
      email: json['email']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
      status: json['status']?.toString() ?? 'active',
      roles: roles is List ? [for (final r in roles) r.toString()] : const [],
    );
  }
}
