import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart' as launcher;

/// Imagen elegida con la cámara o la galería, ya comprimida.
class PickedImage {
  final List<int> bytes;
  final String filename;

  const PickedImage({required this.bytes, required this.filename});
}

enum PhotoSource { camera, gallery }

/// Cámara y galería. Las pruebas la sustituyen por un doble.
abstract interface class ImagePickerService {
  /// `null` si el usuario cancela.
  Future<PickedImage?> pick(PhotoSource source, {double maxSide = 1600});
}

class DeviceImagePickerService implements ImagePickerService {
  final _picker = ImagePicker();

  @override
  Future<PickedImage?> pick(PhotoSource source, {double maxSide = 1600}) async {
    // Se reduce y comprime antes de subir (la API admite hasta 6 MB).
    final file = await _picker.pickImage(
      source: source == PhotoSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: maxSide,
      maxHeight: maxSide,
      imageQuality: 82,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final name = file.name.isEmpty ? 'foto.jpg' : file.name;
    return PickedImage(bytes: bytes, filename: name);
  }
}

final imagePickerServiceProvider = Provider<ImagePickerService>((ref) {
  return DeviceImagePickerService();
});

/// Abre enlaces en otra aplicación (navegador, WhatsApp, correo).
abstract interface class UrlOpener {
  Future<bool> open(String url);
}

/// Esquemas que la app abre fuera: web segura, correo y WhatsApp. Los enlaces
/// llegan de la API (noticias, compartir, DGII); cualquier otro esquema
/// (`intent:`, `file:`, `content:`, `http:`…) se rechaza (QA-001).
const allowedExternalSchemes = {'https', 'mailto', 'whatsapp'};

/// `true` si [url] se puede abrir en otra aplicación.
bool isAllowedExternalUrl(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null) return false;
  if (!allowedExternalSchemes.contains(uri.scheme.toLowerCase())) return false;
  return uri.scheme.toLowerCase() != 'https' || uri.host.isNotEmpty;
}

class DeviceUrlOpener implements UrlOpener {
  @override
  Future<bool> open(String url) async {
    if (!isAllowedExternalUrl(url)) return false;
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return false;
    try {
      return await launcher.launchUrl(
        uri,
        mode: launcher.LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}

final urlOpenerProvider = Provider<UrlOpener>((ref) => DeviceUrlOpener());

/// Pregunta si la foto sale de la cámara o de la galería.
Future<PhotoSource?> askPhotoSource(BuildContext context) {
  return showModalBottomSheet<PhotoSource>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Tomar foto'),
            onTap: () => Navigator.of(sheetContext).pop(PhotoSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.of(sheetContext).pop(PhotoSource.gallery),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
