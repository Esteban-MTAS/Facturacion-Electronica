abstract final class AuthValidators {
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? correo(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'El correo es obligatorio.';
    }

    if (!_emailRegex.hasMatch(email)) {
      return 'Introduce un correo válido.';
    }

    return null;
  }

  static String? nombre(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'El nombre es obligatorio.';
    }

    return null;
  }

  static String? apellido(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'El apellido es obligatorio.';
    }

    return null;
  }

  static String? claveRegistro(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'La contraseña es obligatoria.';
    }

    if (value.length < 6) {
      return 'La contraseña debe tener al menos 6 caracteres.';
    }

    return null;
  }

  static String? claveLogin(String? value) {
    if (value == null || value.isEmpty) {
      return 'La contraseña es obligatoria.';
    }

    return null;
  }

  static String? confirmarClave(String? value, String original) {
    if (value == null || value.isEmpty) {
      return 'Confirma tu contraseña.';
    }

    if (value != original) {
      return 'Las contraseñas no coinciden.';
    }

    return null;
  }
}
