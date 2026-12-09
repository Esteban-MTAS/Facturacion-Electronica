import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_theme.dart';
import '../../../core/errors/api_exception.dart';
import '../../../shared/formatting/app_date.dart';
import '../../../shared/widgets/soft_ui.dart';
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
    final p = AppPalette.of(context);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(dashboardStatsProvider.future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nombre == null || nombre.isEmpty
                          ? 'Hola'
                          : 'Hola, $nombre',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Así va tu facturación',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: p.muted,
                      ),
                    ),
                  ],
                ),
              ),
              IconTile(
                icon: Icons.space_dashboard_rounded,
                color: AppSection.dashboard.color,
              ),
            ],
          ),
          const SizedBox(height: 20),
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
                icon: Icons.emoji_events_rounded,
                color: AppSection.clients.color,
                ranks: s.topClientes,
                countLabel: (n) => n == 1 ? '1 factura' : '$n facturas',
              ),
            ],
            if (s.topProductos.isNotEmpty) ...[
              const SizedBox(height: 12),
              _RankCard(
                title: 'Lo más vendido',
                icon: Icons.trending_up_rounded,
                color: AppSection.products.color,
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
    final p = AppPalette.of(context);
    const onNavy = Colors.white;
    final muted = Colors.white.withValues(alpha: 0.78);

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

    // Tarjeta principal con el degradado de la marca.
    return Container(
      key: const Key('dashboard-summary'),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
        boxShadow: p.glow,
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
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(26),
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
    return SoftCard(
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
      (
        Icons.add_card_rounded,
        'Facturar',
        InvoiceRoutes.newInvoice,
        AppSection.invoices,
      ),
      (Icons.map_rounded, 'Mapa', InvoiceRoutes.map, AppSection.map),
      (Icons.newspaper_rounded, 'Noticias', NewsRoutes.list, AppSection.news),
      (Icons.forum_rounded, 'Foro', ForumRoutes.list, AppSection.forum),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final (icon, label, route, section) in items)
              Expanded(
                child: _QuickButton(
                  icon: icon,
                  label: label,
                  color: section.color,
                  onTap: () => context.push(route),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SoftCard(
          margin: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            leading: IconTile(
              icon: Icons.play_arrow_rounded,
              color: AppSection.videos.color,
              size: 42,
            ),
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
  final Color color;
  final VoidCallback onTap;

  const _QuickButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            IconTile(icon: icon, color: color, size: 54, iconSize: 26),
            const SizedBox(height: 8),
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

    return SoftCard(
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

  static final _typeColors = [
    AppSection.invoices.color,
    AppSection.products.color,
    AppSection.clients.color,
    AppSection.forum.color,
    AppSection.profile.color,
  ];

  const _ByTypeCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = stats.porTipo.fold<int>(0, (s, p) => s + p.total);

    return SoftCard(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Por tipo de comprobante', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            for (final (i, p) in stats.porTipo.indexed) ...[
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
                  backgroundColor: AppPalette.of(context).field,
                  color: _typeColors[i % _typeColors.length],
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
  final Color color;
  final List<StatsRank> ranks;
  final String Function(int) countLabel;

  const _RankCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.ranks,
    required this.countLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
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
                  IconTile(icon: icon, color: color, size: 34, iconSize: 18),
                  const SizedBox(width: 10),
                  Text(title, style: theme.textTheme.titleMedium),
                ],
              ),
            ),
            for (final (i, r) in ranks.indexed)
              ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: color.withValues(alpha: 0.16),
                  foregroundColor: color,
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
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
