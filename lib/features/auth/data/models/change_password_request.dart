/// Cuerpo de `POST /auth/cambiar-clave`.
///
/// `nueva` es obligatoria (mínimo 6 caracteres). `actual` es opcional: el
/// contrato no la exige si la sesión se abrió con una clave temporal, por lo
/// que solo se envía cuando se proporciona.
class ChangePasswordRequest {
  final String nueva;
  final String? actual;

  const ChangePasswordRequest({required this.nueva, this.actual});

  Map<String, dynamic> toJson() {
    final current = actual;

    return {
      'nueva': nueva,
      if (current != null && current.isNotEmpty) 'actual': current,
    };
  }
}
