import 'package:dio/dio.dart';

enum ApiAuthMode { matricula, session, matriculaOrSession, none }

abstract final class ApiAuth {
  static const String modeKey = 'auth_mode';

  static Options options(ApiAuthMode mode, {ResponseType? responseType}) {
    return Options(extra: {modeKey: mode}, responseType: responseType);
  }
}
