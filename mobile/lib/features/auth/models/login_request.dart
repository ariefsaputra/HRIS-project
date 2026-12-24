class LoginRequest {
  final String email;
  final String password;
  final String deviceName;

  const LoginRequest({
    required this.email,
    required this.password,
    required this.deviceName,
  });

  Map<String, dynamic> toJson() {
    return {'email': email, 'password': password, 'device_name': deviceName};
  }
}
