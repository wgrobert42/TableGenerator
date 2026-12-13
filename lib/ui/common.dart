import 'package:material_ui/material_ui.dart';

import 'tema.dart';

// Colores de las pantallas antiguas (se quitan con ellas, ver tema.dart).
const verde = Color(0xFF2E7D32);
const verdeClaro = Color(0xFFE6F4E7);
const rojo = Color(0xFFC62828);
const rojoClaro = Color(0xFFFDECEC);
const ambarClaro = Color(0xFFFFF4D6);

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

/// Recuadro de aviso de color (verde, rojo o ámbar).
class Aviso extends StatelessWidget {
  const Aviso(
      {super.key, required this.color, required this.icon, required this.lineas});
  final Color color;
  final IconData icon;
  final List<String> lineas;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(12)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final l in lineas)
                    Text(l, style: const TextStyle(fontSize: 15)),
                ],
              ),
            ),
          ],
        ),
      );
}
