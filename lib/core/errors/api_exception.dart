class ApiException implements Exception {
  final String message;
  final String? code;
  final int? statusCode;
  final int? retryAfter;
  final bool sessionInvalid;

  const ApiException({
    required this.message,
    this.code,
    this.statusCode,
    this.retryAfter,
    this.sessionInvalid = false,
  });

  bool get isRateLimited => statusCode == 429;

  @override
  String toString() => message;
}
