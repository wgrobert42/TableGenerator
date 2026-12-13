import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:partidas/ui/tema.dart';

void main() {
  test('temaPartidas usa los colores y la fuente del diseño', () {
    final t = temaPartidas();
    expect(t.scaffoldBackgroundColor, const Color(0xFFFFFFFF));
    expect(t.colorScheme.primary, const Color(0xFF000000));
    expect(t.colorScheme.secondary, Tinta.menta);
    expect(t.colorScheme.error, Tinta.rojo);
    expect(t.textTheme.bodyMedium!.fontFamily, 'Geist');
    expect(Tinta.menta, const Color(0xFF19D3A2));
    expect(Tinta.ambar, const Color(0xFFFFB547));
    expect(Tinta.rojo, const Color(0xFFFF4D43));
    expect(Tinta.superficie, const Color(0xFFF2F2EF));
    expect(Tinta.linea, const Color(0xFFE3E3DF));
    expect(Tinta.secundario, const Color(0xFF6B6B67));
  });
}
