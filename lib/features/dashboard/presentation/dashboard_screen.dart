import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_theme.dart';
import '../../../core/errors/api_exception.dart';
import '../../../shared/formatting/app_date.dart';
import '../../auth/application/auth_controller.dart';
import '../../forum/presentation/forum_routes.dart';
import '../../invoices/domain/decimal_amount.dart';
import '../../invoices/presentation/invoice_routes.dart';
import '../../news/presentation/news_routes.dart';
import '../../videos/presentation/video_routes.dart';
import '../application/dashboard_providers.dart';
import '../domain/dashboard_stats.dart';
import 'bar_chart.dart';

/// Inicio (DASH-001): resumen de lo facturado, gráfico por mes o por día,
/// facturas por tipo, mejores clientes y accesos al contenido.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(dashboardStatsProvider);
    final nombre = ref.watch(
      authControllerProvider.select((s) => s.user?.nombre),
    );
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(dashboardStatsProvider.future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              nombre == null || nombre.isEmpty ? 'Hola' : 'Hola, $nombre',
              style: theme.textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: 16),
          stats.when(
            loading: () => const _SummarySkeleton(),
            error: (error, _) => _StatsError(
              message: error is ApiException
                  ? error.message
                  : 'No se pudieron cargar las estadísticas.',
              onRetry: () => ref.invalidate(dashboardStatsProvider),
            ),
            data: (s) => _SummaryCard(stats: s),
          ),
          const SizedBox(height: 16),
          const _QuickAccess(),
          if (stats.value case final s?) ...[
            const SizedBox(height: 16),
            _SalesChartCard(stats: s),
            if (s.porTipo.isNotEmpty) ...[
              const SizedBox(height: 12),
              _ByTypeCard(stats: s),
            ],
            if (s.topClientes.isNotEmpty) ...[
              const SizedBox(height: 12),
              _RankCard(
                title: 'Mejores clientes',
                icon: Icons.emoji_events_outlined,
                ranks: s.topClientes,
                countLabel: (n) => n == 1 ? '1 factura' : '$n facturas',
              ),
            ],
            if (s.topProductos.isNotEmpty) ...[
              const SizedBox(height: 12),
              _RankCard(
                title: 'Lo más vendido',
                icon: Icons.trending_up_rounded,
                ranks: s.topProductos,
                countLabel: (n) => n == 1 ? 'en 1 factura' : 'en $n facturas',
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final DashboardStats stats;

  const _SummaryCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const onNavy = Colors.white;
    final muted = Colors.white.withValues(alpha: 0.7);

    Widget metric(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: muted, fontSize: 12)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: onNavy,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );

    return Container(
      key: const Key('dashboard-summary'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total facturado', style: TextStyle(color: muted)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              DecimalAmount.money(stats.total),
              style: theme.textTheme.headlineMedium?.copyWith(
                color: onNavy,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Sin contar facturas rechazadas por la DGII',
            style: TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              metric('Facturas', '${stats.facturas}'),
              metric('ITBIS', DecimalAmount.money(stats.itbis)),
              metric('Promedio', DecimalAmount.money(stats.promedio)),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummarySkeleton extends StatelessWidget {
  const _SummarySkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 168,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(24),
      ),
      child: const CircularProgressIndicator(color: Colors.white),
    );
  }
}

class _StatsError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _StatsError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
            TextButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}

class _QuickAccess extends StatelessWidget {
  const _QuickAccess();

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.add_card_rounded, 'Facturar', InvoiceRoutes.newInvoice),
      (Icons.map_outlined, 'Mapa', InvoiceRoutes.map),
      (Icons.newspaper_rounded, 'Noticias', NewsRoutes.list),
      (Icons.forum_outlined, 'Foro', ForumRoutes.list),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final (icon, label, route) in items)
              Expanded(
                child: _QuickButton(
                  icon: icon,
                  label: label,
                  onTap: () => context.push(route),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.play_circle_outline_rounded),
            title: const Text('Ver videos de facturación'),
            subtitle: const Text('Aprende sobre la factura electrónica'),
            trailing: const Icon(Icons.chevron_right_rounded),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            onTap: () => context.push(VideoRoutes.catalog),
          ),
        ),
      ],
    );
  }
}

class _QuickButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: scheme.primary),
            ),
            const SizedBox(height: 6),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}

class _SalesChartCard extends StatefulWidget {
  final DashboardStats stats;

  const _SalesChartCard({required this.stats});

  @override
  State<_SalesChartCard> createState() => _SalesChartCardState();
}

class _SalesChartCardState extends State<_SalesChartCard> {
  bool _byMonth = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final points = _byMonth ? widget.stats.porMes : widget.stats.porDia;

    return Card(
      key: const Key('dashboard-chart'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Ventas', style: theme.textTheme.titleMedium),
                ),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                  segments: const [
                    ButtonSegment(value: true, label: Text('12 meses')),
                    ButtonSegment(value: false, label: Text('30 días')),
                  ],
                  selected: {_byMonth},
                  onSelectionChanged: (s) => setState(() => _byMonth = s.first),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (points.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Aún no hay ventas en este periodo.',
                  textAlign: TextAlign.center,
                ),
              )
            else
              StatsBarChart(
                points: points,
                labelEvery: _byMonth ? 1 : 5,
                labelOf: (p) => AppDate.periodLabel(p.label),
                valueOf: (p) => DecimalAmount.money(p.total),
              ),
          ],
        ),
      ),
    );
  }
}

class _ByTypeCard extends StatelessWidget {
  final DashboardStats stats;

  const _ByTypeCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = stats.porTipo.fold<int>(0, (s, p) => s + p.total);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Por tipo de comprobante', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            for (final p in stats.porTipo) ...[
              Row(
                children: [
                  Expanded(child: Text(p.label)),
                  Text(
                    '${p.cantidad}  ·  ${DecimalAmount.money(p.total)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  minHeight: 8,
                  value: total == 0 ? 0 : p.total / total,
                  backgroundColor: theme.colorScheme.primary.withValues(
                    alpha: 0.08,
                  ),
                  color: AppColors.green,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

class _RankCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<StatsRank> ranks;
  final String Function(int) countLabel;

  const _RankCard({
    required this.title,
    required this.icon,
    required this.ranks,
    required this.countLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Icon(icon, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(title, style: theme.textTheme.titleMedium),
                ],
              ),
            ),
            for (final (i, r) in ranks.indexed)
              ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 14,
                  child: Text('${i + 1}', style: const TextStyle(fontSize: 12)),
                ),
                title: Text(
                  r.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(countLabel(r.cantidad)),
                trailing: Text(
                  DecimalAmount.money(r.total),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
