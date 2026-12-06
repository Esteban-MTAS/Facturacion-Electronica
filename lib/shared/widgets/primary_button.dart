import 'package:flutter/material.dart';

class PrimaryButton extends StatelessWidget {
  final String texto;
  final bool cargando;
  final VoidCallback? onPressed;
  const PrimaryButton({
    super.key,
    required this.texto,
    this.cargando = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: cargando ? null : onPressed,
      child: cargando
          ? const SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(texto),
    );
  }
}
