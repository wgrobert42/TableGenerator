import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:partidas/data/store.dart';
import 'package:partidas/main.dart';
import 'package:partidas/models/partida.dart';
import 'package:partidas/ocr/scanner.dart';
import 'package:partidas/ocr/table_parser.dart';
import 'package:partidas/ui/escanear_flow.dart';

import 'fixtures_data.dart';
import 'ocr_helpers.dart';

Future<PartidaStore> nuevoStore(WidgetTester tester) async {
  final dir = Directory.systemTemp.createTempSync('widget_test');
  final store = PartidaStore(File('${dir.path}/p.json'));
  await tester.runAsync(store.load);
  return store;
}

void main() {
  testWidgets('inicio vacío muestra ayuda y botón Nueva partida',
      (tester) async {
    final store = await nuevoStore(tester);
    await tester.pumpWidget(PartidasApp(store: store));
    expect(find.textContaining('Aún no hay partidas'), findsOneWidget);
    expect(find.text('Nueva partida'), findsOneWidget);
  });

  testWidgets('crear partida a mano y aparece en el inicio', (tester) async {
    final store = await nuevoStore(tester);
    await tester.pumpWidget(PartidasApp(store: store));
    await tester.tap(find.text('Nueva partida'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear a mano'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('cliente')), 'Azizhon');
    await tester.enterText(find.byKey(const Key('j0-nombre')), '10 Oq');
    await tester.enterText(find.byKey(const Key('j0-f0-ancho')), '1125');
    await tester.enterText(find.byKey(const Key('j0-f0-alto')), '1480');
    await tester.enterText(find.byKey(const Key('j0-f0-cantidad')), '2');
    await tester.tap(find.byKey(const Key('guardar')));
    await tester.pumpAndSettle();

    expect(store.partidas.length, 1);
    final p = store.partidas.single;
    expect(p.cliente, 'Azizhon');
    expect(p.juegos.single.filas.single.cantidad, 2);
    // Tras crear se abre la pantalla de control.
    expect(find.text('1125 × 1480'), findsOneWidget);
  });

  testWidgets('control: + y − cuentan, al completar muestra ✓ Completo',
      (tester) async {
    final store = await nuevoStore(tester);
    final j = juegoDe('10 Oq', [
      [1125, 1480, 2],
      [725, 3130, 4],
    ]);
    store.upsert(Partida(
        id: 'p', cliente: 'C', partida: '3 Partiya', fecha: '20 nov',
        juegos: [j]));
    await tester.pumpWidget(PartidasApp(store: store));
    await tester.tap(find.text('C · 3 Partiya'));
    await tester.pumpAndSettle();

    expect(find.text('0/2'), findsOneWidget);
    expect(find.text('0 / 6 uds'), findsOneWidget);
    final mas = find.byKey(Key('mas-${j.filas[0].id}'));
    await tester.tap(mas);
    await tester.pump();
    expect(find.text('1/2'), findsOneWidget);
    await tester.tap(mas);
    await tester.pump();
    expect(find.text('2/2'), findsOneWidget);
    expect(find.text('✓ Completo'), findsOneWidget);
    // No sube de lo necesario.
    await tester.tap(mas);
    await tester.pump();
    expect(find.text('2/2'), findsOneWidget);
    expect(find.text('2 / 6 uds'), findsOneWidget);
    expect(store.byId('p')!.conteos[j.filas[0].id], 2);

    await tester.tap(find.byKey(Key('menos-${j.filas[0].id}')));
    await tester.pump();
    expect(find.text('1/2'), findsOneWidget);
    expect(store.byId('p')!.conteos[j.filas[0].id], 1);
  });

  testWidgets('poner todo a cero pide confirmación', (tester) async {
    final store = await nuevoStore(tester);
    final j = greey();
    store.upsert(Partida(
        id: 'p', cliente: 'C', partida: '1 Partiya', fecha: '',
        juegos: [j], conteos: {j.filas[0].id: 10}));
    await tester.pumpWidget(PartidasApp(store: store));
    await tester.tap(find.text('C · 1 Partiya'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Poner todo a cero'), 300);
    await tester.tap(find.text('Poner todo a cero'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(store.byId('p')!.conteos[j.filas[0].id], 10);
    await tester.tap(find.text('Poner todo a cero'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sí, poner a cero'));
    await tester.pumpAndSettle();
    expect(store.byId('p')!.conteos, isEmpty);
  });

  testWidgets('borrar desde el inicio pide confirmación', (tester) async {
    final store = await nuevoStore(tester);
    store.upsert(Partida(
        id: 'p', cliente: 'C', partida: '1 Partiya', fecha: '',
        juegos: [greey()]));
    await tester.pumpWidget(PartidasApp(store: store));
    await tester.tap(find.byKey(const Key('menu-p')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('¿Borrar'), findsOneWidget);
    await tester.tap(find.text('Sí, borrar'));
    await tester.pumpAndSettle();
    expect(store.partidas, isEmpty);
  });

  testWidgets('revisión: fila que no cuadra se marca y la sugerencia se aplica',
      (tester) async {
    final store = await nuevoStore(tester);
    final j = greey();
    j.filas[0].cantidad = 16; // mal leída
    final p = Partida(cliente: '', partida: '1 Partiya', fecha: '', juegos: [j]);
    await tester.pumpWidget(MaterialApp(
        home: EditorScreen(store: store, inicial: p, modo: EditorModo.revision)));
    await tester.pumpAndSettle();
    expect(find.textContaining('no cuadra'), findsWidgets);
    await tester.tap(find.textContaining('Usar 1031 × 1100 × 116'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Todo cuadra'), findsOneWidget);
  });

  testWidgets('escanear desde la galería abre la revisión y crea la partida',
      (tester) async {
    final store = await nuevoStore(tester);
    final escanear = crearEscaneo(
      store: store,
      elegir: (origen) async => '/tmp/no-importa.jpg',
      procesar: (path, progreso) async =>
          ResultadoEscaneo(parseSheet(greeyWords()), null, const []),
    );
    await tester.pumpWidget(PartidasApp(store: store, escanear: escanear));
    await tester.tap(find.text('Nueva partida'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elegir de la galería'));
    await tester.pumpAndSettle();
    expect(find.text('Revisar lectura'), findsOneWidget);
    expect(find.textContaining('Todo cuadra'), findsOneWidget);
    await tester.tap(find.byKey(const Key('guardar')));
    await tester.pumpAndSettle();
    final p = store.partidas.single;
    expect(p.partida, '1 Partiya 20-list');
    expect(p.juegos.single.filas, hasLength(6));
    expect(find.text('1031 × 1100'), findsOneWidget);
  });

  testWidgets('si la lectura falla se avisa y no se crea nada', (tester) async {
    final store = await nuevoStore(tester);
    final escanear = crearEscaneo(
      store: store,
      elegir: (origen) async => '/tmp/no-importa.jpg',
      procesar: (path, progreso) async =>
          throw const FormatException('no es una imagen'),
    );
    await tester.pumpWidget(PartidasApp(store: store, escanear: escanear));
    await tester.tap(find.text('Nueva partida'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sacar foto'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudo leer'), findsOneWidget);
    expect(store.partidas, isEmpty);
  });

  testWidgets('al quitar el primer juego, el segundo conserva su nombre',
      (tester) async {
    final store = await nuevoStore(tester);
    final p = Partida(cliente: '', partida: '', fecha: '', juegos: [
      juegoDe('10 Oq', [
        [1125, 1480, 2]
      ]),
      juegoDe('6 Seriy', [
        [1125, 1700, 2]
      ]),
    ]);
    await tester.pumpWidget(MaterialApp(
        home: EditorScreen(store: store, inicial: p, modo: EditorModo.editar)));
    await tester.tap(find.byTooltip('Quitar juego').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitar'));
    await tester.pumpAndSettle();
    expect(find.text('10 Oq'), findsNothing);
    expect(find.text('6 Seriy'), findsOneWidget);
    expect(p.juegos.single.nombre, '6 Seriy');
  });
}
