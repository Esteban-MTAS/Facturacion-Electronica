import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_theme.dart';
import '../../../core/errors/api_exception.dart';
import '../../../shared/media/device_services.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/soft_ui.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/application/auth_route_guard.dart';
import '../../auth/presentation/widgets/logout_confirmation.dart';
import '../../company/presentation/company_routes.dart';
import '../../forum/presentation/forum_routes.dart';
import '../../invoices/presentation/invoice_routes.dart';
import '../../news/presentation/news_routes.dart';
import '../../rates/presentation/rates_routes.dart';
import '../../videos/presentation/video_routes.dart';
import '../application/profile_providers.dart';

/// Perfil (PER-001): foto (cámara o galería), datos de la cuenta, accesos al
/// contenido y a las herramientas (incluidas Mi empresa y tasas, EXT-001),
/// cambio de contraseña y cierre de sesión.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _uploading = false;

  Future<void> _changePhoto({required bool hasPhoto}) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tomar foto'),
              onTap: () => Navigator.of(sheetContext).pop('camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.of(sheetContext).pop('gallery'),
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Quitar foto'),
                onTap: () => Navigator.of(sheetContext).pop('delete'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;

    final repository = ref.read(profileRepositoryProvider);
    try {
      if (action == 'delete') {
        setState(() => _uploading = true);
        await repository.deletePhoto();
        if (mounted) showAppMessage(context, 'Foto quitada.');
      } else {
        final PickedImage? image;
        try {
          image = await ref
              .read(imagePickerServiceProvider)
              .pick(
                action == 'camera' ? PhotoSource.camera : PhotoSource.gallery,
                maxSide: 1024,
              );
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
        await repository.uploadPhoto(
          bytes: image.bytes,
          filename: image.filename,
        );
        if (mounted) showAppMessage(context, 'Foto de perfil actualizada.');
      }
      ref.invalidate(profileProvider);
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _logout() async {
    if (!await confirmLogout(context)) return;
    // AuthRouteGuard redirige al login cuando la sesión deja de estar activa.
    await ref.read(authControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final sessionUser = ref.watch(authControllerProvider.select((s) => s.user));
    final profile = ref.watch(profileProvider);
    final user = profile.value ?? sessionUser;
    final fotoUrl = profile.value?.fotoUrl ?? sessionUser?.fotoUrl;
    final name = user?.nombreCompleto ?? '';

    // Pantalla corta: se construye completa (sin carga perezosa).
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Stack(
              children: [
                // Aro con el degradado de la marca alrededor de la foto.
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.primaryGradient,
                    boxShadow: p.glow,
                  ),
                  child: CircleAvatar(
                    radius: 52,
                    backgroundColor: AppSection.profile.color,
                    foregroundImage: fotoUrl == null
                        ? null
                        : NetworkImage(fotoUrl),
                    onForegroundImageError: fotoUrl == null ? null : (_, _) {},
                    child: Text(
                      name.isEmpty ? '?' : name[0].toUpperCase(),
                      style: const TextStyle(
                        fontSize: 36,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (_uploading)
                  const Positioned.fill(
                    child: CircularProgressIndicator(strokeWidth: 3),
                  ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: IconButton.filled(
                    key: const Key('profile-photo'),
                    tooltip: 'Cambiar foto de perfil',
                    style: IconButton.styleFrom(
                      backgroundColor: AppSection.verify.color,
                      foregroundColor: Colors.white,
                      side: BorderSide(color: p.background, width: 3),
                    ),
                    onPressed: _uploading
                        ? null
                        : () => _changePhoto(hasPhoto: fotoUrl != null),
                    icon: const Icon(Icons.photo_camera_rounded),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (name.isNotEmpty)
            Text(
              name,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
          if (user?.correo != null)
            Text(
              user!.correo,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          if (user != null && user.matricula.isNotEmpty)
            Text(
              'Matrícula ${user.matricula}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
            ),
          const SizedBox(height: 28),
          _MenuGroup(
            title: 'Contenido',
            items: [
              _MenuItem(
                Icons.newspaper_rounded,
                'Noticias',
                AppSection.news,
                () => context.push(NewsRoutes.list),
              ),
              _MenuItem(
                Icons.play_arrow_rounded,
                'Videos',
                AppSection.videos,
                () => context.push(VideoRoutes.catalog),
              ),
              _MenuItem(
                Icons.forum_rounded,
                'Foro de la comunidad',
                AppSection.forum,
                () => context.push(ForumRoutes.list),
              ),
            ],
          ),
          _MenuGroup(
            title: 'Herramientas',
            items: [
              _MenuItem(
                Icons.map_rounded,
                'Mapa de facturas',
                AppSection.map,
                () => context.push(InvoiceRoutes.map),
              ),
              _MenuItem(
                Icons.verified_rounded,
                'Verificar una factura',
                AppSection.verify,
                () => context.push(InvoiceRoutes.verify),
              ),
              _MenuItem(
                Icons.storefront_rounded,
                'Mi empresa',
                AppSection.company,
                () => context.push(CompanyRoutes.company),
              ),
              _MenuItem(
                Icons.currency_exchange_rounded,
                'Tasas de cambio',
                AppSection.rates,
                () => context.push(RatesRoutes.rates),
              ),
            ],
          ),
          _MenuGroup(
            title: 'Cuenta',
            items: [
              _MenuItem(
                Icons.lock_reset_rounded,
                'Cambiar contraseña',
                AppSection.account,
                () => context.push(AuthRoutes.accountPassword),
              ),
              _MenuItem(
                Icons.logout_rounded,
                'Cerrar sesión',
                AppSection.videos,
                _logout,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MenuItem {
  final IconData icon;
  final String label;
  final AppSection section;
  final VoidCallback onTap;

  const _MenuItem(this.icon, this.label, this.section, this.onTap);
}

class _MenuGroup extends StatelessWidget {
  final String title;
  final List<_MenuItem> items;

  const _MenuGroup({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                color: AppPalette.of(context).muted,
              ),
            ),
          ),
          SoftCard(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (i, item) in items.indexed) ...[
                  if (i > 0) const Divider(height: 1, indent: 72),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    leading: IconTile(
                      icon: item.icon,
                      color: item.section.color,
                      size: 40,
                      iconSize: 20,
                    ),
                    title: Text(item.label),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: item.onTap,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
