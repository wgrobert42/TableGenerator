import 'package:material_ui/material_ui.dart';

import 'tema.dart';

const tabular = [FontFeature.tabularFigures()];

/// Diálogo sí/cancelar. Devuelve true solo si se pulsa [si].
Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  required String mensaje,
  required String si,
  bool peligro = false,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: Text(mensaje, style: const TextStyle(fontSize: 16)),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
          style: peligro
              ? FilledButton.styleFrom(
                  backgroundColor: Tinta.rojo, foregroundColor: Tinta.fondo)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(si),
        ),
      ],
    ),
  );
  return r ?? false;
}

void aviso(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}
