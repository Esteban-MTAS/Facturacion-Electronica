import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../domain/dashboard_stats.dart';

/// Gráfico de barras sencillo, sin dependencias: altura proporcional al
/// total de cada periodo. Tocar una barra muestra su valor.
class StatsBarChart extends StatefulWidget {
  final List<StatsPoint> points;
  final String Function(StatsPoint) labelOf;
  final String Function(StatsPoint) valueOf;

  /// Cada cuántas barras se escribe la etiqueta (1 = todas).
  final int labelEvery;

  const StatsBarChart({
    super.key,
    required this.points,
    required this.labelOf,
    required this.valueOf,
    this.labelEvery = 1,
  });

  @override
  State<StatsBarChart> createState() => _StatsBarChartState();
}

class _StatsBarChartState extends State<StatsBarChart> {
  int? _selected;

  @override
  void didUpdateWidget(covariant StatsBarChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.points != widget.points) _selected = null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final points = widget.points;
    final max = points.fold<int>(0, (m, p) => p.total > m ? p.total : m);
    final selected = _selected == null ? null : points[_selected!];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 22,
          child: Text(
            selected == null
                ? 'Toca una barra para ver su total'
                : '${widget.labelOf(selected)}: ${widget.valueOf(selected)} · ${selected.cantidad} ${selected.cantidad == 1 ? 'factura' : 'facturas'}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: selected == null ? scheme.outline : scheme.primary,
              fontWeight: selected == null ? null : FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 140,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, p) in points.indexed)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () =>
                        setState(() => _selected = _selected == i ? null : i),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        widthFactor: 0.7,
                        heightFactor: max == 0
                            ? 0.02
                            : (p.total / max).clamp(0.02, 1.0),
                        child: DecoratedBox(
                          // Barras con el degradado de la marca; la
                          // elegida se resalta con el color de facturas.
                          decoration: BoxDecoration(
                            color: p.total == 0
                                ? scheme.primary.withValues(alpha: 0.12)
                                : _selected == i
                                ? AppSection.clients.color
                                : null,
                            gradient: p.total == 0 || _selected == i
                                ? null
                                : AppColors.primaryGradient,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final (i, p) in points.indexed)
              Expanded(
                child: Text(
                  i % widget.labelEvery == 0 ? widget.labelOf(p) : '',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.visible,
                  softWrap: false,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.outline,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
