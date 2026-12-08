import 'package:flutter/material.dart';

import '../../app/app_theme.dart';

/// Piezas del estilo «en relieve» (ver `docs/VISUAL_STYLE.md`). Toman sus
/// colores de [AppPalette], así que sirven igual en modo claro y oscuro.

/// Tarjeta en relieve. Reemplaza a `Card` con los mismos parámetros.
class SoftCard extends StatelessWidget {
  final Widget? child;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final Clip clipBehavior;
  final Color? color;
  final double radius;
  final VoidCallback? onTap;

  const SoftCard({
    super.key,
    this.child,
    this.margin,
    this.padding,
    this.clipBehavior = Clip.none,
    this.color,
    this.radius = 22,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final shape = BorderRadius.circular(radius);
    Widget content = Padding(padding: padding ?? EdgeInsets.zero, child: child);
    if (onTap != null) {
      content = InkWell(borderRadius: shape, onTap: onTap, child: content);
    }
    return Padding(
      padding: margin ?? const EdgeInsets.symmetric(vertical: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          color: color,
          gradient: color == null ? p.surfaceGradient : null,
          border: p.isDark
              ? Border.all(color: Colors.white.withValues(alpha: 0.05))
              : null,
          boxShadow: p.raised(),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: shape,
          clipBehavior: clipBehavior == Clip.none
              ? Clip.antiAlias
              : clipBehavior,
          child: content,
        ),
      ),
    );
  }
}

/// Cuadro de color con un icono blanco: identifica una sección o un tipo.
/// Con [text] muestra ese texto (por ejemplo, unas iniciales) en lugar del
/// icono.
class IconTile extends StatelessWidget {
  final IconData? icon;
  final Color color;
  final double size;
  final double iconSize;
  final Widget? label;
  final String? text;

  const IconTile({
    super.key,
    required this.icon,
    required this.color,
    this.size = 46,
    this.iconSize = 22,
    this.label,
  }) : text = null;

  const IconTile.text({
    super.key,
    required String this.text,
    required this.color,
    this.size = 46,
  }) : icon = null,
       iconSize = 0,
       label = null;

  @override
  Widget build(BuildContext context) {
    final hsl = HSLColor.fromColor(color);
    final light = hsl
        .withLightness((hsl.lightness + 0.12).clamp(0.0, 1.0))
        .toColor();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, color],
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            offset: const Offset(0, 6),
            blurRadius: 12,
            spreadRadius: -3,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: text != null
          ? Text(
              text!,
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.34,
                fontWeight: FontWeight.w800,
              ),
            )
          : label == null
          ? Icon(icon, color: Colors.white, size: iconSize)
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: iconSize * 0.85),
                DefaultTextStyle(
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                  child: label!,
                ),
              ],
            ),
    );
  }
}

/// Botón cuadrado en relieve con un icono de color.
class SoftIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final double size;

  const SoftIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.size = 46,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final shape = BorderRadius.circular(14);
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: shape,
            color: p.surface,
            boxShadow: p.raised(depth: 0.7),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: shape,
              onTap: onPressed,
              child: Icon(icon, color: color ?? p.text, size: 22),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón flotante con el degradado principal.
class GradientFab extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  const GradientFab({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final shape = BorderRadius.circular(16);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        gradient: AppColors.primaryGradient,
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        boxShadow: p.glow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: shape,
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: Colors.white, size: 22),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Encabezado de una pestaña: título grande, subtítulo y acciones.
class ScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.headlineSmall),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodyMedium?.copyWith(color: p.muted),
                  ),
                ],
              ],
            ),
          ),
          for (final (i, a) in actions.indexed) ...[
            if (i > 0) const SizedBox(width: 12),
            a,
          ],
        ],
      ),
    );
  }
}
