abstract final class ApiConfig {
  static const String baseUrl = 'https://factura.ia3x.com/apix';

  static const Duration connectTimeout = Duration(seconds: 15);

  static const Duration receiveTimeout = Duration(seconds: 60);

  static const Duration sendTimeout = Duration(seconds: 60);

  static const Duration pollingInterval = Duration(seconds: 3);

  static const String authorizationHeader = 'Authorization';

  static const String retryAfterHeader = 'Retry-After';

  static const String rateLimitHeader = 'X-RateLimit-Limit';

  static const String rateLimitRemainingHeader = 'X-RateLimit-Remaining';

  static const String rateLimitResetHeader = 'X-RateLimit-Reset';
}
