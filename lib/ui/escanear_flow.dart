import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../ocr/scanner.dart';
import 'common.dart';
import 'inicio.dart';
import 'lectura_screen.dart';

/// Elige una foto y devuelve su ruta (null si se cancela). Con
/// [OrigenFoto.camara] abre la cámara propia de la app.
typedef ElegirFoto = Future<String?> Function(
    BuildContext context, OrigenFoto origen);

/// Lee la foto elegida (en la app: [escanearFoto] con ML Kit).
typedef ProcesarFoto = Future<ResultadoEscaneo> Function(
    String path, void Function(String mensaje) progreso);

/// Foto → Lectura (banda y filas) → Revisar → la tabla guardada.
Escanear crearEscaneo({
  required PartidaStore store,
  required ElegirFoto elegir,
  required ProcesarFoto procesar,
}) {
  return (context, origen, {alGuardar}) async {
    while (true) {
      String? path;
      try {
        path = await elegir(context, origen);
      } on PlatformException catch (e) {
        if (context.mounted) {
          aviso(
              context,
              e.code.contains('denied')
                  ? 'La app no tiene permiso para usar la cámara o las fotos.'
                  : 'No se pudo abrir la foto: ${e.message ?? e.code}');
        }
        return;
      }
      if (path == null || !context.mounted) return;

      final foto = path;
      final mensaje = ValueNotifier('Preparando la foto…');
      final navigator = Navigator.of(context);
      final fin = await navigator.push<Object?>(
        MaterialPageRoute(
          builder: (_) => LecturaScreen(
            store: store,
            foto: foto,
            mensaje: mensaje,
            leer: () => procesar(foto, (t) => mensaje.value = t),
            alGuardar: (ids) {
              navigator.popUntil((r) => r.isFirst);
              if (ids.isNotEmpty) alGuardar?.call(ids.first);
            },
          ),
        ),
      );
      mensaje.dispose();
      if (fin != FinLectura.repetir || !context.mounted) return;
    }
  };
}
