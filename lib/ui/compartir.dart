import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Salidas hacia fuera de la app (menú de compartir de Android, WhatsApp,
/// portapapeles, archivos). En los tests se sustituye por una falsa.
class Compartir {
  const Compartir();

  /// Comparte un archivo con el menú de Android.
  Future<void> archivo(String nombre, Uint8List bytes, String mime) async {
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(bytes, mimeType: mime)],
      fileNameOverrides: [nombre],
      subject: nombre,
    ));
  }

  /// Guarda un archivo donde elija el usuario. true si se guardó.
  Future<bool> guardar(String nombre, Uint8List bytes, String mime) async {
    final uri = await FilePicker.saveFile(
        fileName: nombre, bytes: bytes, mimeType: mime);
    return uri != null;
  }

  /// Abre WhatsApp con el texto; si no está, el menú de compartir.
  Future<void> whatsapp(String texto) async {
    final uri = Uri.parse(
        'whatsapp://send?text=${Uri.encodeComponent(texto)}');
    var abierto = false;
    try {
      abierto = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      abierto = false;
    }
    if (!abierto) {
      await SharePlus.instance.share(ShareParams(text: texto));
    }
  }

  Future<void> copiar(String texto) =>
      Clipboard.setData(ClipboardData(text: texto));

  /// Texto de una copia de seguridad elegida por el usuario (null si cancela).
  Future<String?> leerCopia() async {
    final f = await FilePicker.pickFile(type: FileType.any);
    if (f == null) return null;
    return utf8.decode(await f.readAsBytes());
  }
}
