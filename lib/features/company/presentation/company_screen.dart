import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_theme.dart';
import '../../../core/errors/api_exception.dart';
import '../../../shared/media/device_services.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_view.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/soft_ui.dart';
import '../application/company_providers.dart';
import '../domain/company.dart';

/// Validaciones de «Mi empresa» (las reglas de `MiEmpresaCambios`).
abstract final class CompanyValidators {
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _phone = RegExp(r'^[0-9+()\-\s]+$');

  static String? name(String? value) {
    final text = value?.trim() ?? '';
    if (text.length < CompanyLimits.nameMin) {
      return 'Escribe la razón social (mínimo ${CompanyLimits.nameMin} letras).';
    }
    if (text.length > CompanyLimits.nameMax) {
      return 'Máximo ${CompanyLimits.nameMax} caracteres.';
    }
    return null;
  }

  static String? tradeName(String? value) =>
      (value?.trim().length ?? 0) > CompanyLimits.tradeNameMax
      ? 'Máximo ${CompanyLimits.tradeNameMax} caracteres.'
      : null;

  static String? address(String? value) =>
      (value?.trim().length ?? 0) > CompanyLimits.addressMax
      ? 'Máximo ${CompanyLimits.addressMax} caracteres.'
      : null;

  static String? phone(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    if (text.length > CompanyLimits.phoneMax || !_phone.hasMatch(text)) {
      return 'Escribe un teléfono, por ejemplo 809-555-4321.';
    }
    return null;
  }

  static String? email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty || _email.hasMatch(text)) return null;
    return 'Escribe un correo válido.';
  }

  static String? website(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    final ok =
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.contains('.');
    return ok ? null : 'Escribe la dirección completa, con https://';
  }
}

/// «Mi empresa» (EXT-001): datos y logo del encabezado de los PDF.
class CompanyScreen extends ConsumerWidget {
  const CompanyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(companyControllerProvider);
    final company = state.company;

    Widget body;
    if (company == null && state.loading) {
      body = const LoadingView(mensaje: 'Cargando tu empresa...');
    } else if (company == null) {
      body = ErrorView(
        mensaje: state.failure?.message ?? 'No se pudieron cargar los datos.',
        onReintentar: ref.read(companyControllerProvider.notifier).refresh,
      );
    } else {
      body = _CompanyForm(company: company);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Mi empresa')),
      body: SafeArea(child: body),
    );
  }
}

class _CompanyForm extends ConsumerStatefulWidget {
  /// Datos con los que se rellena el formulario la primera vez.
  final Company company;

  const _CompanyForm({required this.company});

  @override
  ConsumerState<_CompanyForm> createState() => _CompanyFormState();
}

class _CompanyFormState extends ConsumerState<_CompanyForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.company.nombre);
  late final _tradeName = TextEditingController(
    text: widget.company.nombreComercial,
  );
  late final _address = TextEditingController(text: widget.company.direccion);
  late final _phone = TextEditingController(text: widget.company.telefono);
  late final _email = TextEditingController(text: widget.company.correo);
  late final _website = TextEditingController(text: widget.company.sitioWeb);

  @override
  void dispose() {
    for (final c in [_name, _tradeName, _address, _phone, _email, _website]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    try {
      await ref
          .read(companyControllerProvider.notifier)
          .save(
            CompanyInput(
              nombre: _name.text,
              nombreComercial: _tradeName.text,
              direccion: _address.text,
              telefono: _phone.text,
              correo: _email.text,
              sitioWeb: _website.text,
            ),
          );
      if (!mounted) return;
      showAppMessage(context, 'Datos de la empresa guardados.');
      context.pop();
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  Future<void> _changeLogo() async {
    final source = await askPhotoSource(context);
    if (source == null || !mounted) return;
    final PickedImage? image;
    try {
      image = await ref
          .read(imagePickerServiceProvider)
          .pick(source, maxSide: 800);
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
    try {
      await ref.read(companyControllerProvider.notifier).uploadLogo(image);
      if (mounted) showAppMessage(context, 'Logo actualizado.');
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  Future<void> _deleteLogo() async {
    final ok = await confirmAction(
      context,
      title: 'Quitar el logo',
      message: 'Los PDF volverán a mostrar el logo por defecto.',
      confirmLabel: 'Quitar',
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(companyControllerProvider.notifier).deleteLogo();
      if (mounted) showAppMessage(context, 'Logo quitado.');
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(companyControllerProvider);
    final company = state.company ?? widget.company;
    final theme = Theme.of(context);
    final p = AppPalette.of(context);

    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _LogoCard(
              company: company,
              busy: state.logoBusy,
              onChange: _changeLogo,
              onDelete: company.logoUrl == null ? null : _deleteLogo,
            ),
            if (!company.configurada) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('company-not-configured'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.warningBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'Tus facturas muestran tu nombre y correo hasta que guardes '
                  'los datos de la empresa.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: p.warning),
                ),
              ),
            ],
            const SizedBox(height: 20),
            AppTextField(
              controller: _name,
              label: 'Razón social',
              validator: CompanyValidators.name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _tradeName,
              label: 'Nombre comercial (opcional)',
              validator: CompanyValidators.tradeName,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _address,
              label: 'Dirección (opcional)',
              validator: CompanyValidators.address,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _phone,
              label: 'Teléfono (opcional)',
              validator: CompanyValidators.phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _email,
              label: 'Correo (opcional)',
              validator: CompanyValidators.email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _website,
              label: 'Sitio web (opcional)',
              validator: CompanyValidators.website,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
            ),
            if (company.rncImpreso != null) ...[
              const SizedBox(height: 14),
              Text(
                'RNC impreso: ${company.rncImpreso}. Lo fija la API: es el de '
                'la empresa de pruebas de la DGII.',
                style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
              ),
            ],
            const SizedBox(height: 20),
            PrimaryButton(
              key: const Key('company-save'),
              texto: 'Guardar',
              cargando: state.saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _LogoCard extends StatelessWidget {
  final Company company;
  final bool busy;
  final VoidCallback onChange;
  final VoidCallback? onDelete;

  const _LogoCard({
    required this.company,
    required this.busy,
    required this.onChange,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final url = company.logoVisible;
    final placeholder = IconTile(
      icon: Icons.storefront_rounded,
      color: AppSection.company.color,
      size: 84,
      iconSize: 38,
    );

    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              width: 84,
              height: 84,
              child: busy
                  ? const Center(child: CircularProgressIndicator())
                  : url == null
                  ? placeholder
                  : Image.network(
                      url,
                      key: const Key('company-logo'),
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => placeholder,
                    ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Logo', style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  company.logoUrl == null
                      ? 'Tus facturas usan el logo por defecto.'
                      : 'Sale en el encabezado de tus facturas.',
                  style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      key: const Key('company-logo-change'),
                      onPressed: busy ? null : onChange,
                      child: const Text('Cambiar logo'),
                    ),
                    if (onDelete != null)
                      TextButton(
                        key: const Key('company-logo-delete'),
                        onPressed: busy ? null : onDelete,
                        child: const Text('Quitar'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
