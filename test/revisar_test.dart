import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:partidas/data/store.dart';
import 'package:partidas/logic/campo.dart';
import 'package:partidas/models/partida.dart';
import 'package:partidas/ocr/ocr_types.dart';
import 'package:partidas/ui/revisar_screen.dart';
import 'package:partidas/ui/tema.dart';

import 'fixtures_data.dart';

Future<PartidaStore> nuevoStore(WidgetTester tester) async {
  final dir = Directory.systemTemp.createTempSync('revisar_test');
  final store = PartidaStore(File('${dir.path}/p.json'));
  await tester.runAsync(store.load);
  return store;
}

/// Abre Revisar en un móvil de 360 px de ancho.
Future<(PartidaStore, List<List<String>>)> abrir(
  WidgetTester tester,
  List<Juego> juegos, {
  Map<String, FilaOcr> ocr = const {},
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final store = await nuevoStore(tester);
  final guardados = <List<String>>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: temaPartidas(),
      home: RevisarScreen(
        store: store,
        juegos: juegos,
        cliente: 'Ana',
        partida: '3 Partiya',
        fecha: '11 dic',
        ocr: ocr,
        alGuardar: guardados.add,
      ),
    ),
  );
  return (store, guardados);
}

/// Greey con la primera fila mal leída: 176 en vez de 116.
Juego greeyMal() => greey()..filas.first.cantidad = 176;

Key celda(String filaId, Campo c) => Key('celda-$filaId-${c.name}');

void main() {
  testWidgets('celda dudosa en ámbar y al tocarla se elige una opción', (
    tester,
  ) async {
    await abrir(tester, [greeyMal()]);
    final k = celda('f-6 Greey-0', Campo.cantidad);
    expect(tester.widget<Material>(find.byKey(k)).color, Tinta.ambar);
    expect(
      tester
          .widget<Material>(find.byKey(celda('f-6 Greey-0', Campo.ancho)))
          .color,
      isNot(Tinta.ambar),
    );
    expect(find.text('1 dato dudoso'), findsOneWidget);

    await tester.tap(find.byKey(k));
    await tester.pumpAndSettle();
    expect(find.text('cuadra con los m²'), findsWidgets);
    await tester.tap(find.byKey(const Key('opcion-116')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: find.byKey(k), matching: find.text('116')),
      findsOneWidget,
    );
    expect(tester.widget<Material>(find.byKey(k)).color, isNot(Tinta.ambar));
    expect(find.text('Todo cuadra con los m² de la hoja'), findsOneWidget);
  });

  testWidgets('escribir otro valor en una celda dudosa', (tester) async {
    await abrir(tester, [greeyMal()]);
    await tester.tap(find.byKey(celda('f-6 Greey-0', Campo.cantidad)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('escribir-otro')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('valor')), '116');
    await tester.tap(find.byKey(const Key('valor-ok')));
    await tester.pumpAndSettle();
    expect(find.text('Todo cuadra con los m² de la hoja'), findsOneWidget);
  });

  testWidgets('confianza baja sin m²: dudosa hasta que se toca', (
    tester,
  ) async {
    final j = oqP3();
    final f = j.filas.first;
    await abrir(
      tester,
      [j],
      ocr: {
        f.id: FilaOcr(const Rectangle(0, 0, 10, 10), {Campo.ancho: 0.4}),
      },
    );
    final k = celda(f.id, Campo.ancho);
    expect(tester.widget<Material>(find.byKey(k)).color, Tinta.ambar);
    await tester.tap(find.byKey(k));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('escribir-otro')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('valor')), '1125');
    await tester.tap(find.byKey(const Key('valor-ok')));
    await tester.pumpAndSettle();
    expect(tester.widget<Material>(find.byKey(k)).color, isNot(Tinta.ambar));
  });

  testWidgets('hoja con 2 tablas guarda 2 tablas separadas', (tester) async {
    final (store, guardados) = await abrir(tester, [oqP3(), seriyP3()]);
    expect(find.byKey(const Key('t0-producto')), findsOneWidget);
    expect(find.byKey(const Key('t1-producto')), findsOneWidget);
    expect(find.text('Guardar 2 tablas'), findsOneWidget);

    await tester.tap(find.byKey(const Key('guardar')));
    await tester.pumpAndSettle();

    expect(store.partidas, hasLength(2));
    for (final p in store.partidas) {
      expect(p.juegos, hasLength(1));
      expect(p.partida, '3 Partiya');
      expect(p.fecha, '11 dic');
      expect(p.cliente, 'Ana');
    }
    expect(guardados, hasLength(1));
    final ids = guardados.single;
    expect(ids, hasLength(2));
    // La primera tabla de la hoja es la que se abre y la primera de la lista.
    expect(store.byId(ids.first)!.juegos.single.nombre, '10 Oq');
    expect(store.partidas.first.id, ids.first);
    expect(store.byId(ids.last)!.juegos.single.nombre, '6 Seriy');
  });

  testWidgets('la cabecera de cada tabla se edita por separado', (
    tester,
  ) async {
    final (store, guardados) = await abrir(tester, [oqP3(), seriyP3()]);
    await tester.enterText(find.byKey(const Key('t1-producto')), '6 Seriy B');
    await tester.enterText(find.byKey(const Key('t1-partida')), '4 Partiya');
    await tester.tap(find.byKey(const Key('guardar')));
    await tester.pumpAndSettle();
    final ids = guardados.single;
    expect(store.byId(ids.first)!.partida, '3 Partiya');
    expect(store.byId(ids.last)!.partida, '4 Partiya');
    expect(store.byId(ids.last)!.juegos.single.nombre, '6 Seriy B');
  });

  testWidgets('con dudas pide confirmación antes de guardar', (tester) async {
    final (store, guardados) = await abrir(tester, [greeyMal()]);
    await tester.tap(find.byKey(const Key('guardar')));
    await tester.pumpAndSettle();
    expect(find.text('Quedan datos dudosos'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(store.partidas, isEmpty);

    await tester.tap(find.byKey(const Key('guardar')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar igualmente'));
    await tester.pumpAndSettle();
    expect(store.partidas, hasLength(1));
    expect(guardados, hasLength(1));
  });

  testWidgets('sin m² avisa que no se puede comprobar', (tester) async {
    await abrir(tester, [oqP3()]);
    expect(find.textContaining('no se puede comprobar'), findsOneWidget);
    expect(find.text('Todo cuadra con los m² de la hoja'), findsNothing);
  });

  testWidgets('total que no cuadra: dudoso y se puede usar la suma', (
    tester,
  ) async {
    final j = greey()..totalImpreso = 191.36;
    await abrir(tester, [j]);
    expect(find.text('1 dato dudoso'), findsOneWidget);
    await tester.tap(find.byKey(const Key('t0-usar-suma')));
    await tester.pumpAndSettle();
    expect(find.text('Todo cuadra con los m² de la hoja'), findsOneWidget);
  });

  testWidgets('crear a mano: añadir fila y guardar', (tester) async {
    final (store, guardados) = await abrir(tester, [Juego(nombre: '')]);
    await tester.enterText(find.byKey(const Key('t0-producto')), '10 Oq');
    await tester.tap(find.byKey(const Key('anadir-0')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('fila-ancho')), '1125');
    await tester.enterText(find.byKey(const Key('fila-alto')), '1480');
    await tester.enterText(find.byKey(const Key('fila-cantidad')), '2');
    await tester.tap(find.byKey(const Key('fila-ok')));
    await tester.pumpAndSettle();
    expect(find.text('1125'), findsOneWidget);

    await tester.tap(find.byKey(const Key('guardar')));
    await tester.pumpAndSettle();
    final p = store.partidas.single;
    expect(p.juegos.single.nombre, '10 Oq');
    expect(p.juegos.single.filas.single.cantidad, 2);
    expect(guardados.single, [p.id]);
  });

  testWidgets('sin filas no guarda y avisa', (tester) async {
    final (store, guardados) = await abrir(tester, [Juego(nombre: '')]);
    await tester.tap(find.byKey(const Key('guardar')));
    await tester.pumpAndSettle();
    expect(store.partidas, isEmpty);
    expect(guardados, isEmpty);
    expect(find.text('Añade al menos una fila.'), findsOneWidget);
  });

  testWidgets('quitar una fila', (tester) async {
    // Sin total: quitar una fila haría que el total no cuadre.
    final (store, _) = await abrir(tester, [oqP3()..totalImpreso = null]);
    final f = oqP3().filas.first;
    await tester.tap(find.byKey(Key('quitar-${f.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(celda(f.id, Campo.ancho)), findsNothing);
    await tester.tap(find.byKey(const Key('guardar')));
    await tester.pumpAndSettle();
    expect(store.partidas.single.juegos.single.filas, hasLength(6));
  });
}
