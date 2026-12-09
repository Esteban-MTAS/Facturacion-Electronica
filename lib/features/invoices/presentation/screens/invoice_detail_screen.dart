import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../shared/formatting/app_date.dart';
import '../../../../shared/media/device_services.dart';
import '../../../../shared/widgets/app_feedback.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../application/invoice_history_controller.dart';
import '../../application/invoice_status_controller.dart';
import '../../domain/decimal_amount.dart';
import '../../domain/entities/invoice_record.dart';
import '../../domain/entities/issued_invoice.dart';
import '../invoice_routes.dart';
import '../widgets/dgii_status_badge.dart';

/// Detalle de una factura (HIS-002): estado DGII, items, totales, PDF,
/// compartir y adjuntos (ADJ-001).
class InvoiceDetailScreen extends ConsumerWidget {
  final String invoiceId;

  const InvoiceDetailScreen({super.key, required this.invoiceId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = invoiceDetailControllerProvider(invoiceId);
    final async = ref.watch(provider);

    return Scaffold(
      appBar: AppBar(
        title: Text(async.value?.ncf ?? 'Factura'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.read(provider.notifier).reload(),
          ),
        ],
      ),
      body: SafeArea(
        child: async.when(
          loading: () => const LoadingView(mensaje: 'Cargando la factura...'),
          error: (error, _) => ErrorView(
            mensaje: error is ApiException
                ? error.message
                : 'No se pudo cargar la factura.',
            onReintentar: () => ref.read(provider.notifier).reload(),
          ),
          data: (record) => _DetailBody(record: record),
        ),
      ),
    );
  }
}

class _DetailBody extends ConsumerStatefulWidget {
  final InvoiceRecord record;

  const _DetailBody({required this.record});

  @override
  ConsumerState<_DetailBody> createState() => _DetailBodyState();
}

class _DetailBodyState extends ConsumerState<_DetailBody> {
  bool _sharing = false;
  bool _uploading = false;

  InvoiceRecord get record => widget.record;

  Future<InvoiceShareLink?> _shareLink() async {
    setState(() => _sharing = true);
    try {
      return await ref
          .read(invoiceHistoryRepositoryProvider)
          .share(record.id, hours: 72);
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
      return null;
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _share(_ShareTarget target) async {
    final link = await _shareLink();
    if (link == null || !mounted) return;

    switch (target) {
      case _ShareTarget.copy:
        await Clipboard.setData(ClipboardData(text: link.url));
        if (mounted) {
          showAppMessage(
            context,
            'Enlace copiado. El PDF se podrá abrir durante 3 días.',
          );
        }
      case _ShareTarget.whatsapp:
      case _ShareTarget.email:
        final url = target == _ShareTarget.whatsapp
            ? link.whatsappUrl ??
                  'https://wa.me/?text=${Uri.encodeComponent('Factura ${record.ncf}: ${link.url}')}'
            : link.mailtoUrl ??
                  'mailto:?subject=${Uri.encodeComponent('Factura ${record.ncf}')}&body=${Uri.encodeComponent(link.url)}';
        final opened = await ref.read(urlOpenerProvider).open(url);
        if (!opened && mounted) {
          await Clipboard.setData(ClipboardData(text: link.url));
          if (mounted) {
            showAppMessage(
              context,
              'No se pudo abrir la aplicación; el enlace se copió.',
            );
          }
        }
    }
  }

  Future<void> _attach() async {
    final source = await askPhotoSource(context);
    if (source == null || !mounted) return;
    final categoria = await _askCategory();
    if (categoria == null || !mounted) return;

    final PickedImage? image;
    try {
      image = await ref.read(imagePickerServiceProvider).pick(source);
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          'No se pudo abrir la cámara o la galería. Revisa los permisos.',
        );
      }
      return;
    }
    if (image == null || !mounted) return;

    setState(() => _uploading = true);
    try {
      await ref
          .read(invoiceDetailControllerProvider(record.id).notifier)
          .addAttachment(
            bytes: image.bytes,
            filename: image.filename,
            categoria: categoria,
          );
      if (mounted) showAppMessage(context, 'Foto adjuntada a la factura.');
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<String?> _askCategory() {
    const options = [
      ('recibo', 'Recibo', Icons.receipt_outlined),
      ('firma', 'Firma del cliente', Icons.draw_outlined),
      ('foto', 'Foto de la entrega', Icons.local_shipping_outlined),
      ('otro', 'Otro', Icons.attachment_rounded),
    ];
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('¿Qué vas a adjuntar?'),
            ),
            for (final (value, label, icon) in options)
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                onTap: () => Navigator.of(sheetContext).pop(value),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _removeAttachment(InvoiceAttachment attachment) async {
    final ok = await confirmAction(
      context,
      title: 'Quitar adjunto',
      message: '¿Quitar este adjunto de la factura?',
      confirmLabel: 'Quitar',
    );
    if (!ok || !mounted) return;
    try {
      await ref
          .read(invoiceDetailControllerProvider(record.id).notifier)
          .removeAttachment(attachment.id);
      if (mounted) showAppMessage(context, 'Adjunto quitado.');
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Una factura todavía «enviada» se sigue consultando como en FAC-003.
    DgiiStatus estado = record.estado;
    String? mensaje = record.mensajeDgii;
    bool polling = false;
    if (!record.estado.isFinal && record.estado != DgiiStatus.desconocido) {
      final status = ref.watch(
        invoiceStatusControllerProvider(record.toIssued()),
      );
      estado = status.invoice.estado;
      mensaje = status.invoice.mensajeDgii ?? mensaje;
      polling = status.polling;
    }
    // La DGII suele responder solo «Aceptado»: no se repite el estado. Un
    // mensaje con más palabras (por ejemplo, un motivo de rechazo) se muestra.
    if (_repeatsStatus(mensaje, estado)) mensaje = null;
    final (icon, color) = dgiiStatusStyle(estado, context);
    final fecha = AppDate.fromApi(
      record.fechaEmision ?? record.creado?.toIso8601String(),
    );

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        // Contenido corto: se construye completo (sin carga perezosa), como
        // Perfil y los formularios.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SoftCard(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(icon, color: color, size: 30),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              estado.label,
                              key: const Key('detail-status'),
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: color,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (mensaje != null) ...[
                        const SizedBox(height: 6),
                        Text(mensaje, style: theme.textTheme.bodySmall),
                      ],
                      if (polling) ...[
                        const SizedBox(height: 10),
                        const LinearProgressIndicator(),
                      ],
                      const Divider(height: 28),
                      Text('NCF', style: theme.textTheme.bodySmall),
                      SelectableText(
                        record.ncf,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          '${record.tipoEcf} · ${record.tipoNombre}',
                          if (fecha.isNotEmpty) fecha,
                          if (record.anulada) 'Anulada',
                        ].join('  ·  '),
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      Text('Cliente', style: theme.textTheme.bodySmall),
                      Text(
                        record.clienteLabel,
                        style: theme.textTheme.titleSmall,
                      ),
                      if (record.razonSocialReceptor != null &&
                          record.rncReceptor != null)
                        Text(
                          'RNC ${record.rncReceptor}',
                          style: theme.textTheme.bodySmall,
                        ),
                      if (record.direccionReceptor != null)
                        Text(
                          record.direccionReceptor!,
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SoftCard(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Detalle', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      if (record.items.isEmpty)
                        Text(
                          'La API no devolvió los productos de esta factura.',
                          style: theme.textTheme.bodySmall,
                        ),
                      for (final item in record.items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.descripcion,
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                    Text(
                                      '${DecimalAmount.quantity(item.cantidad)} × ${DecimalAmount.money(item.precioUnitario)}'
                                      '${item.tasaItbis == 0 ? ' · Exento' : ' · ITBIS ${item.tasaItbis} %'}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                DecimalAmount.money(item.subtotal),
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      const Divider(height: 24),
                      _AmountRow('Subtotal', record.subtotal),
                      _AmountRow('ITBIS', record.totalItbis),
                      _AmountRow('Total', record.total, emphasis: true),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('detail-pdf'),
                onPressed: () => context.push(InvoiceRoutes.pdf(record.id)),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Ver PDF'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('detail-whatsapp'),
                      onPressed: _sharing
                          ? null
                          : () => _share(_ShareTarget.whatsapp),
                      icon: const Icon(Icons.chat_outlined),
                      label: const Text('WhatsApp'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _sharing
                          ? null
                          : () => _share(_ShareTarget.email),
                      icon: const Icon(Icons.mail_outline_rounded),
                      label: const Text('Correo'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    key: const Key('detail-copy-link'),
                    tooltip: 'Copiar enlace',
                    onPressed: _sharing
                        ? null
                        : () => _share(_ShareTarget.copy),
                    icon: const Icon(Icons.link_rounded),
                  ),
                ],
              ),
              if (record.hasLocation) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () =>
                      context.push(InvoiceRoutes.map, extra: record.id),
                  icon: const Icon(Icons.place_outlined),
                  label: const Text('Ver dónde se emitió'),
                ),
              ],
              const SizedBox(height: 16),
              SoftCard(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Adjuntos (${record.adjuntos.length}/5)',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          if (_uploading)
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Fotos del recibo, la firma del cliente o la entrega.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      if (record.adjuntos.isNotEmpty)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final a in record.adjuntos)
                              _AttachmentThumb(
                                attachment: a,
                                onRemove: () => _removeAttachment(a),
                              ),
                          ],
                        ),
                      if (record.adjuntos.isNotEmpty)
                        const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const Key('detail-attach'),
                        onPressed: _uploading || record.adjuntos.length >= 5
                            ? null
                            : _attach,
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: Text(
                          record.adjuntos.length >= 5
                              ? 'Máximo 5 adjuntos'
                              : 'Adjuntar foto',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _ShareTarget { whatsapp, email, copy }

class _AttachmentThumb extends StatelessWidget {
  final InvoiceAttachment attachment;
  final VoidCallback onRemove;

  const _AttachmentThumb({required this.attachment, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 96,
      child: Column(
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: GestureDetector(
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (_) => Dialog(
                      clipBehavior: Clip.antiAlias,
                      child: InteractiveViewer(
                        child: Image.network(attachment.url),
                      ),
                    ),
                  ),
                  child: Image.network(
                    attachment.url,
                    width: 96,
                    height: 96,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 96,
                      height: 96,
                      color: scheme.surfaceContainerHighest,
                      child: const Icon(Icons.broken_image_outlined),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 2,
                top: 2,
                child: IconButton.filledTonal(
                  visualDensity: VisualDensity.compact,
                  iconSize: 16,
                  tooltip: 'Quitar adjunto',
                  onPressed: onRemove,
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            attachment.categoriaLabel,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  final String label;
  final int cents;
  final bool emphasis;

  const _AmountRow(this.label, this.cents, {this.emphasis = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = emphasis
        ? theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)
        : theme.textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(DecimalAmount.money(cents), style: style),
        ],
      ),
    );
  }
}

/// `true` si el mensaje de la DGII es una sola palabra que repite el estado
/// («Aceptado» frente a «Aceptada por la DGII»).
bool _repeatsStatus(String? mensaje, DgiiStatus estado) {
  final text = mensaje?.trim().toLowerCase() ?? '';
  if (text.isEmpty) return true;
  if (text.contains(' ') || text.length < 6) return false;
  return estado.label.toLowerCase().startsWith(text.substring(0, 6));
}
