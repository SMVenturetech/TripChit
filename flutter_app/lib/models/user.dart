class AppUser {
  final String id;
  final String email;
  final String name;
  final String phone;
  final String upiId;
  final String avatarColor;

  const AppUser({
    required this.id,
    required this.email,
    required this.name,
    this.phone = '',
    this.upiId = '',
    this.avatarColor = '#10B981',
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      upiId: (json['upi_id'] ?? json['upiId'] ?? '').toString(),
      avatarColor: (json['avatar_color'] ?? json['avatarColor'] ?? '#10B981').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'phone': phone,
        'upi_id': upiId,
        'avatar_color': avatarColor,
      };
}
