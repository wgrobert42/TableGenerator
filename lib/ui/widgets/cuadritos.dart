import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// Un cuadrito por pieza: menta las listas, vacío con borde las que faltan.
/// Si no caben en una línea siguen en la siguiente.
class Cuadritos extends StatelessWidget {
  const Cuadritos({super.key, required this.total, required this.hechas});

  final int total;
  final int hechas;

  static const lado = 9.0;
  static const hueco = 3.0;

  @override
  Widget build(BuildContext context) {
    final listas = min(max(hechas, 0), total);
    const radio = BorderRadius.all(Radius.circular(2));
    const lleno = BoxDecoration(color: Tinta.menta, borderRadius: radio);
    final vacio = BoxDecoration(
        color: Tinta.fondo,
        border: Border.all(color: Tinta.linea),
        borderRadius: radio);
    return Semantics(
      label: '$listas de $total listas',
      container: true,
      child: ExcludeSemantics(
        child: Wrap(
          spacing: hueco,
          runSpacing: hueco,
          children: [
            for (var i = 0; i < total; i++)
              SizedBox.square(
                dimension: lado,
                child: DecoratedBox(decoration: i < listas ? lleno : vacio),
              ),
          ],
        ),
      ),
    );
  }
}
