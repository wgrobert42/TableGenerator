import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:partidas/ui/tema.dart';
import 'package:partidas/ui/widgets/cuadritos.dart';

Finder cuadros(Color? relleno) => find.byWidgetPredicate((w) =>
    w is DecoratedBox &&
    w.decoration is BoxDecoration &&
    (w.decoration as BoxDecoration).color == relleno &&
    (w.decoration as BoxDecoration).borderRadius != null);

Future<void> pintar(WidgetTester tester, int total, int hechas) =>
    tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(
              width: 360, child: Cuadritos(total: total, hechas: hechas)),
        ),
      ),
    ));

void main() {
  testWidgets('pinta tantos cuadros como piezas y menta los listos',
      (tester) async {
    await pintar(tester, 8, 6);
    expect(cuadros(Tinta.menta), findsNWidgets(6));
    expect(cuadros(Tinta.fondo), findsNWidgets(2));
    expect(find.bySemanticsLabel('6 de 8 listas'), findsOneWidget);
  });

  testWidgets('116 y 999 piezas caben en 360 px sin desbordar', (tester) async {
    for (final n in [116, 999]) {
      await pintar(tester, n, n ~/ 2);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(Cuadritos)).width,
          lessThanOrEqualTo(360));
    }
  });

  testWidgets('más listas que piezas no pinta de más', (tester) async {
    await pintar(tester, 3, 5);
    expect(cuadros(Tinta.menta), findsNWidgets(3));
  });
}
