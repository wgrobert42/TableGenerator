import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:partidas/data/store.dart';
import 'package:partidas/models/partida.dart';
import 'package:partidas/ui/tabla_screen.dart';
import 'package:partidas/ui/tema.dart';

import 'fixtures_data.dart';

Future<PartidaStore> nuevoStore(WidgetTester tester) async {
  final dir = Directory.systemTemp.createTempSync('tabla_test');
  final store = PartidaStore(File('${dir.path}/p.json'));
  await tester.runAsync(store.load);
  return store;
}

Future<(PartidaStore, Partida)> abrir(WidgetTester tester,
    {Partida? tabla}) async {
  tester.view.physicalSize = const Size(1200, 2700);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final store = await nuevoStore(tester);
  final p = tabla ??
      Partida(
          id: 'p',
          cliente: 'Ana',
          partida: '3 Partiya',
          fecha: '11 dic',
          juegos: [greey()]);
  store.upsert(p);
  await tester.pumpWidget(MaterialApp(
      theme: temaPartidas(),
      home: TablaScreen(store: store, partidaId: p.id)));
  return (store, p);
}

Key mas(Fila f) => Key('mas-${f.id}');
Key menos(Fila f) => Key('menos-${f.id}');

void main() {
  testWidgets('muestra listas / total en grande y + cuenta', (tester) async {
    final (store, p) = await abrir(tester);
    expect(find.text('0 / 166'), findsOneWidget);
    expect(find.text('6 Greey'), findsWidgets);
    expect(find.text('Partida 3 · 11 dic · Ana'), findsOneWidget);
    final f = p.juegos.first.filas.first;
    await tester.tap(find.byKey(mas(f)));
    await tester.pump();
    expect(find.text('1 / 166'), findsOneWidget);
    expect(find.text('1/116'), findsOneWidget);
    expect(store.byId('p')!.conteos[f.id], 1);
  });

  testWidgets('− no baja de 0 y + no pasa de la cantidad', (tester) async {
    final (store, p) = await abrir(tester);
    final f = p.juegos.first.filas[4]; // 1100 × 641, 1 pieza
    await tester.tap(find.byKey(menos(f)));
    await tester.pump();
    expect(store.byId('p')!.conteos[f.id] ?? 0, 0);
    await tester.tap(find.byKey(mas(f)));
    await tester.tap(find.byKey(mas(f)));
    await tester.pump();
    expect(store.byId('p')!.conteos[f.id], 1);
    expect(find.text('1/1'), findsOneWidget);
  });

  testWidgets('tocar el número permite escribirlo', (tester) async {
    final (store, p) = await abrir(tester);
    final f = p.juegos.first.filas.first;
    await tester.tap(find.byKey(Key('conteo-${f.id}')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('numero')), '50');
    await tester.tap(find.byKey(const Key('numero-ok')));
    await tester.pumpAndSettle();
    expect(find.text('50/116'), findsOneWidget);
    expect(store.byId('p')!.conteos[f.id], 50);
  });

  testWidgets('deslizar borra la fila y Deshacer la devuelve con su conteo',
      (tester) async {
    final (store, p) = await abrir(tester);
    final f = p.juegos.first.filas[1];
    store.setConteo('p', f.id, 3);
    await tester.pump();
    await tester.drag(find.byKey(Key('fila-${f.id}')), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(store.byId('p')!.juegos.first.filas, hasLength(5));
    expect(find.text('530 × 1172'), findsNothing);
    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    final t = store.byId('p')!;
    expect(t.juegos.first.filas[1].id, f.id);
    expect(t.conteos[f.id], 3);
    expect(find.text('530 × 1172'), findsOneWidget);
  });

  testWidgets('deshacer conserva un + hecho en otra fila mientras tanto',
      (tester) async {
    final (store, p) = await abrir(tester);
    final f0 = p.juegos.first.filas[0], f1 = p.juegos.first.filas[1];
    store.setConteo('p', f1.id, 3);
    await tester.pump();
    await tester.drag(find.byKey(Key('fila-${f1.id}')), const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(mas(f0)));
    await tester.pump();
    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    final t = store.byId('p')!;
    expect(t.conteos[f0.id], 1);
    expect(t.conteos[f1.id], 3);
  });

  testWidgets('Añadir fila añade 500 × 400 × 3', (tester) async {
    final (store, _) = await abrir(tester);
    await tester.scrollUntilVisible(find.byKey(const Key('anadir-fila')), 200);
    await tester.ensureVisible(find.byKey(const Key('anadir-fila')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('anadir-fila')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('fila-ancho')), '500');
    await tester.enterText(find.byKey(const Key('fila-alto')), '400');
    await tester.enterText(find.byKey(const Key('fila-cantidad')), '3');
    await tester.tap(find.byKey(const Key('fila-ok')));
    await tester.pumpAndSettle();
    final f = store.byId('p')!.juegos.first.filas.last;
    expect([f.ancho, f.alto, f.cantidad], [500, 400, 3]);
    await tester.drag(find.byType(ListView), const Offset(0, 3000));
    await tester.pumpAndSettle();
    expect(find.text('0 / 169'), findsOneWidget);
  });

  testWidgets('poner a cero pide confirmación', (tester) async {
    final (store, p) = await abrir(tester);
    store.setConteo('p', p.juegos.first.filas.first.id, 7);
    await tester.pump();
    await tester.tap(find.byKey(const Key('menu-tabla')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Poner a cero'));
    await tester.pumpAndSettle();
    expect(store.byId('p')!.conteos, isNotEmpty);
    await tester.tap(find.text('Sí, poner a cero'));
    await tester.pumpAndSettle();
    expect(store.byId('p')!.conteos, isEmpty);
    expect(find.text('0 / 166'), findsOneWidget);
  });

  testWidgets('mantener pulsada una fila permite cambiar su medida',
      (tester) async {
    final (store, p) = await abrir(tester);
    final f = p.juegos.first.filas.first;
    await tester.longPress(find.text('1031 × 1100'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('fila-ancho')), '1030');
    await tester.tap(find.byKey(const Key('fila-ok')));
    await tester.pumpAndSettle();
    expect(find.text('1030 × 1100'), findsOneWidget);
    expect(store.byId('p')!.juegos.first.filas.first.id, f.id);
  });

  testWidgets('editar la cabecera cambia el producto', (tester) async {
    final (store, _) = await abrir(tester);
    await tester.tap(find.byKey(const Key('menu-tabla')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar datos'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('cab-producto')), '10 Oq');
    await tester.tap(find.byKey(const Key('cab-ok')));
    await tester.pumpAndSettle();
    expect(store.byId('p')!.juegos.first.nombre, '10 Oq');
    expect(find.text('10 Oq'), findsWidgets);
  });

  testWidgets('tabla sin nombre y sin filas no falla', (tester) async {
    await abrir(tester,
        tabla: Partida(
            id: 'p',
            cliente: '',
            partida: '',
            fecha: '',
            juegos: [Juego(nombre: '')]));
    expect(tester.takeException(), isNull);
    expect(find.text('Sin nombre'), findsOneWidget);
    expect(find.byKey(const Key('anadir-fila')), findsOneWidget);
    expect(find.text('0 / 0'), findsOneWidget);
  });
}
