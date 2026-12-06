import 'package:dio/dio.dart';

enum ApiAuthMode { matricula, session, matriculaOrSession, none }

abstract final class ApiAuth {
  static const String modeKey = 'auth_mode';

  /// Clave interna con el token explícito de una solicitud aislada.
  ///
  /// El [AuthInterceptor] la consume y la elimina antes de enviar la
  /// solicitud, de modo que el token no permanece en `extra`.
  static const String explicitTokenKey = 'explicit_session_token';

  /// Indica que la solicitud utilizó un token explícito y no el token global.
  static const String explicitSessionKey = 'explicit_session';

  static Options options(ApiAuthMode mode, {ResponseType? responseType}) {
    return Options(extra: {modeKey: mode}, responseType: responseType);
  }

  /// Autorización limitada a una única solicitud con un token concreto.
  ///
  /// Se usa durante la restauración (token todavía no validado) y el cierre
  /// de sesión (token en revocación), para que el token nunca se publique en
  /// el estado global mientras no sea seguro utilizarlo.
  static Options explicitSession(String token, {ResponseType? responseType}) {
    return Options(
      extra: {modeKey: ApiAuthMode.session, explicitTokenKey: token},
      responseType: responseType,
    );
  }
}
