import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:partidas/data/store.dart';
import 'package:partidas/models/partida.dart';
import 'package:partidas/ui/revisar_screen.dart';
import 'package:partidas/ui/tabla_screen.dart';
import 'package:partidas/ui/tema.dart';

import 'fixtures_data.dart';
import 'fuentes.dart';

/// Capturas de las pantallas para mirarlas (no comprueban nada).
/// Ejecutar con: CAPTURAS=1 flutter test test/capturas_test.dart
final activo = Platform.environment['CAPTURAS'] != null;
final carpeta = Directory('build/capturas');

Future<void> capturar(WidgetTester tester, Widget pantalla, String nombre,
    {Future<void> Function()? antes}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.runAsync(cargarFuentesParaTests);
  await tester.pumpWidget(RepaintBoundary(
    key: const Key('captura'),
    child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: temaPartidas(),
        home: pantalla),
  ));
  await tester.pumpAndSettle();
  if (antes != null) await antes();
  await tester.runAsync(() async {
    final ro = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('captura')));
    final im = await ro.toImage(pixelRatio: 1);
    final png = await im.toByteData(format: ImageByteFormat.png);
    carpeta.createSync(recursive: true);
    File('${carpeta.path}/$nombre.png')
        .writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<PartidaStore> store(WidgetTester tester) async {
  final dir = Directory.systemTemp.createTempSync('capturas');
  final s = PartidaStore(File('${dir.path}/p.json'));
  await tester.runAsync(s.load);
  return s;
}

void main() {
  testWidgets('tabla', skip: !activo, (tester) async {
    final s = await store(tester);
    final j = greey();
    s.upsert(Partida(
        id: 'p',
        cliente: 'Azizhon',
        partida: '3 Partiya',
        fecha: '11 dic',
        juegos: [j],
        conteos: {j.filas[0].id: 84, j.filas[1].id: 38, j.filas[2].id: 1}));
    await capturar(tester, TablaScreen(store: s, partidaId: 'p'), 'tabla');
  });

  testWidgets('revisar', skip: !activo, (tester) async {
    final s = await store(tester);
    final j = greey();
    j.filas[0].cantidad = 176;
    await capturar(
        tester,
        RevisarScreen(
            store: s,
            juegos: [j, oqP3()],
            cliente: 'Azizhon',
            partida: '3 Partiya',
            fecha: '11 dic'),
        'revisar');
  });

  testWidgets('revisar-opciones', skip: !activo, (tester) async {
    final s = await store(tester);
    final j = greey();
    j.filas[0].cantidad = 176;
    await capturar(
        tester,
        RevisarScreen(
            store: s,
            juegos: [j],
            cliente: 'Azizhon',
            partida: '3 Partiya',
            fecha: '11 dic'),
        'revisar-opciones', antes: () async {
      await tester.tap(find.byKey(Key('celda-${j.filas[0].id}-cantidad')));
      await tester.pumpAndSettle();
    });
  });
}
