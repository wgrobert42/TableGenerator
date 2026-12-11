import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../models/partida.dart';
import '../ocr/scanner.dart';
import 'common.dart';
import 'editor_screen.dart';
import 'home_screen.dart';

/// Elige una foto y devuelve su ruta (null si se cancela).
typedef ElegirFoto = Future<String?> Function(OrigenFoto origen);

/// Lee la foto elegida (en la app: [escanearFoto] con ML Kit).
typedef ProcesarFoto = Future<ResultadoEscaneo> Function(
    String path, void Function(String mensaje) progreso);

/// Foto → lectura (con indicador de carga) → pantalla de revisión.
Escanear crearEscaneo({
  required PartidaStore store,
  required ElegirFoto elegir,
  required ProcesarFoto procesar,
}) {
  return (context, origen) async {
    String? path;
    try {
      path = await elegir(origen);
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

    final mensaje = ValueNotifier('Preparando la foto…');
    final navigator = Navigator.of(context, rootNavigator: true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 20),
              Expanded(
                child: ValueListenableBuilder<String>(
                  valueListenable: mensaje,
                  builder: (_, t, _) =>
                      Text(t, style: const TextStyle(fontSize: 17)),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    ResultadoEscaneo? r;
    Object? error;
    try {
      r = await procesar(path, (t) => mensaje.value = t);
    } catch (e) {
      error = e;
    }
    navigator.pop();
    if (!context.mounted) return;
    if (r == null) {
      aviso(
          context,
          error is FormatException
              ? 'No se pudo leer la foto: el archivo no es una imagen válida.'
              : 'No se pudo leer la foto. Inténtalo de nuevo. ($error)');
      return;
    }
    final p = r.hoja.toPartida();
    if (p.juegos.isEmpty) {
      p.juegos.add(
          Juego(nombre: '', filas: [Fila(ancho: 0, alto: 0, cantidad: 0)]));
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditorScreen(
          store: store,
          inicial: p,
          modo: EditorModo.revision,
          fotoPath: r!.fotoPath,
          notas: r.notas,
        ),
      ),
    );
  };
}
