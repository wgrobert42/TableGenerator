import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:partidas/data/store.dart';
import 'package:partidas/models/partida.dart';
import 'package:partidas/ui/compartir.dart';
import 'package:partidas/ui/inicio.dart';
import 'package:partidas/ui/tema.dart';

import 'fixtures_data.dart';

class CompartirFalso implements Compartir {
  final llamadas = <String>[];
  String? copia;

  @override
  Future<void> archivo(String nombre, Uint8List bytes, String mime) async =>
      llamadas.add('archivo $nombre ${bytes.isNotEmpty}');
  @override
  Future<bool> guardar(String nombre, Uint8List bytes, String mime) async {
    llamadas.add('guardar $nombre');
    return true;
  }

  @override
  Future<void> whatsapp(String texto) async => llamadas.add('whatsapp $texto');
  @override
  Future<void> copiar(String texto) async => llamadas.add('copiar $texto');
  @override
  Future<String?> leerCopia() async => copia;
}

Future<PartidaStore> nuevoStore(WidgetTester tester) async {
  final dir = Directory.systemTemp.createTempSync('inicio_test');
  final store = PartidaStore(File('${dir.path}/p.json'));
  await tester.runAsync(store.load);
  return store;
}

Partida tabla(String id, Juego j, DateTime creada) => Partida(
    id: id,
    cliente: 'Ana',
    partida: '3 Partiya',
    fecha: '11 dic',
    juegos: [j],
    creada: creada);

Future<(PartidaStore, CompartirFalso)> abrir(WidgetTester tester,
    {List<Partida> tablas = const []}) async {
  tester.view.physicalSize = const Size(1200, 2700);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final store = await nuevoStore(tester);
  for (final t in tablas) {
    store.upsert(t);
  }
  final c = CompartirFalso();
  await tester.pumpWidget(MaterialApp(
      theme: temaPartidas(),
      home: InicioScreen(store: store, compartir: c)));
  await tester.pumpAndSettle();
  return (store, c);
}

List<Partida> dos() => [
      tabla('a', oqP3(), DateTime(2026, 12, 10)),
      tabla('b', seriyP3(), DateTime(2026, 12, 11)),
    ];

void main() {
  testWidgets('sin tablas muestra el estado vacío con cámara y crear a mano',
      (tester) async {
    await abrir(tester);
    expect(find.text('Haz una foto de la hoja'), findsOneWidget);
    expect(find.byKey(const Key('crear-a-mano')), findsOneWidget);
    expect(find.byKey(const Key('nav-camara')), findsOneWidget);
  });

  testWidgets('crear a mano pide los datos y abre la tabla nueva',
      (tester) async {
    final (store, _) = await abrir(tester);
    await tester.tap(find.byKey(const Key('crear-a-mano')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('cab-producto')), '10 Oq');
    await tester.tap(find.byKey(const Key('cab-ok')));
    await tester.pumpAndSettle();
    expect(store.partidas.single.juegos.single.nombre, '10 Oq');
    expect(find.text('10 Oq'), findsOneWidget);
    expect(find.byKey(const Key('anadir-fila')), findsOneWidget);
  });

  testWidgets('abre la tabla más reciente y se puede cambiar desde el título',
      (tester) async {
    await abrir(tester, tablas: dos());
    expect(find.text('6 Seriy'), findsWidgets);
    await tester.tap(find.byKey(const Key('cambiar-tabla')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('elegir-a')));
    await tester.pumpAndSettle();
    expect(find.text('10 Oq'), findsWidgets);
    expect(find.text('6 Seriy'), findsNothing);
  });

  testWidgets('Exportar lista las tablas y tocar una la abre en Tabla',
      (tester) async {
    await abrir(tester, tablas: dos());
    await tester.tap(find.byKey(const Key('nav-exportar')));
    await tester.pumpAndSettle();
    expect(find.text('Tablas guardadas'), findsOneWidget);
    expect(find.text('10 Oq'), findsOneWidget);
    expect(find.text('6 Seriy'), findsOneWidget);
    await tester.tap(find.text('10 Oq'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('menu-tabla')), findsOneWidget);
    expect(find.text('10 Oq'), findsWidgets);
  });

  testWidgets('Excel, PDF, WhatsApp y Copiar llaman a Compartir',
      (tester) async {
    final (_, c) = await abrir(tester, tablas: dos());
    await tester.tap(find.byKey(const Key('nav-exportar')));
    await tester.pumpAndSettle();
    for (final o in ['excel', 'pdf', 'whatsapp', 'copiar']) {
      await tester.tap(find.byKey(const Key('exportar-a')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('opcion-$o')));
      await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
      await tester.pumpAndSettle();
    }
    expect(c.llamadas, hasLength(4));
    expect(c.llamadas[0], 'archivo 10-Oq_P3_11-dic.xlsx true');
    expect(c.llamadas[1], 'archivo 10-Oq_P3_11-dic.pdf true');
    expect(c.llamadas[2], startsWith('whatsapp 10 Oq · Partida 3'));
    expect(c.llamadas[2], contains('Listas 0 / 24'));
    expect(c.llamadas[3], startsWith('copiar 10 Oq'));
  });

  testWidgets('borrar una tabla pide confirmación roja', (tester) async {
    final (store, _) = await abrir(tester, tablas: dos());
    await tester.tap(find.byKey(const Key('nav-exportar')));
    await tester.pumpAndSettle();
    await tester.drag(
        find.byKey(const Key('tarjeta-a')), const Offset(-600, 0));
    await tester.pumpAndSettle();
    final boton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Sí, borrar'));
    expect(boton.style!.backgroundColor!.resolve({}), Tinta.rojo);
    await tester.tap(find.text('Sí, borrar'));
    await tester.pumpAndSettle();
    expect(store.partidas.map((p) => p.id), ['b']);
  });

  testWidgets('copia de seguridad: importar añade las tablas', (tester) async {
    final (store, c) = await abrir(tester);
    c.copia = jsonEncode({
      'app': 'partidas',
      'version': 1,
      'partidas': [tabla('x', greey(), DateTime(2026, 12, 1)).toJson()],
    });
    await tester.tap(find.byKey(const Key('nav-exportar')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Importar copia'), 200);
    await tester.tap(find.text('Importar copia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importar'));
    // La escritura en disco es real: se alterna tiempo real con pump.
    for (var i = 0;
        i < 40 && find.text('Importadas 1 tablas.').evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 25)));
      await tester.pump();
    }
    expect(store.partidas.single.id, 'x');
    expect(find.text('Importadas 1 tablas.'), findsOneWidget);
  });

  testWidgets('copia de seguridad: guardar', (tester) async {
    final (_, c) = await abrir(tester, tablas: dos());
    await tester.tap(find.byKey(const Key('nav-exportar')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Guardar copia'), 200);
    await tester.tap(find.text('Guardar copia'));
    await tester.pumpAndSettle();
    expect(c.llamadas.single, startsWith('guardar partidas-'));
  });
}
