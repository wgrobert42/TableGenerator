import 'dart:async';
import 'dart:io';
import 'dart:math' show Rectangle;
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:partidas/data/store.dart';
import 'package:camera/camera.dart';
import 'package:partidas/logic/campo.dart';
import 'package:partidas/models/partida.dart';
import 'package:partidas/ocr/ocr_types.dart';
import 'package:partidas/ocr/scanner.dart';
import 'package:partidas/ocr/table_parser.dart';
import 'package:partidas/ui/captura_screen.dart';
import 'package:partidas/ui/compartir.dart';
import 'package:partidas/ui/exportar_screen.dart';
import 'package:partidas/ui/inicio.dart';
import 'package:partidas/ui/lectura_screen.dart';
import 'package:partidas/ui/revisar_screen.dart';
import 'package:partidas/ui/tabla_screen.dart';
import 'package:partidas/ui/tema.dart';

import 'fixtures_data.dart';
import 'fuentes.dart';

/// Capturas de las pantallas para mirarlas (no comprueban nada).
/// Ejecutar con: CAPTURAS=1 flutter test test/capturas_test.dart
final activo = Platform.environment['CAPTURAS'] != null;
final carpeta = Directory('build/capturas');

Future<void> capturar(
  WidgetTester tester,
  Widget pantalla,
  String nombre, {
  Future<void> Function()? antes,
  bool asentar = true,
}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.runAsync(cargarFuentesParaTests);
  await tester.pumpWidget(
    RepaintBoundary(
      key: const Key('captura'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: temaPartidas(),
        home: pantalla,
      ),
    ),
  );
  if (asentar) await tester.pumpAndSettle();
  if (antes != null) await antes();
  await tester.runAsync(() async {
    final ro = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('captura')),
    );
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
    s.upsert(
      Partida(
        id: 'p',
        cliente: 'Azizhon',
        partida: '3 Partiya',
        fecha: '11 dic',
        juegos: [j],
        conteos: {j.filas[0].id: 84, j.filas[1].id: 38, j.filas[2].id: 1},
      ),
    );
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
        fecha: '11 dic',
      ),
      'revisar',
    );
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
        fecha: '11 dic',
      ),
      'revisar-opciones',
      antes: () async {
        await tester.tap(find.byKey(Key('celda-${j.filas[0].id}-cantidad')));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('captura', skip: !activo, (tester) async {
    await capturar(
      tester,
      CapturaScreen(
        abrir: () => Completer<CameraController>().future,
        galeria: () async => null,
      ),
      'captura',
    );
  });

  testWidgets('captura-sin-permiso', skip: !activo, (tester) async {
    await capturar(
      tester,
      CapturaScreen(
        abrir: () async => throw CameraException('CameraAccessDenied', 'no'),
        galeria: () async => null,
      ),
      'captura-sin-permiso',
    );
  });

  testWidgets('lectura', skip: !activo, (tester) async {
    final s = await store(tester);
    const foto = 'docs/diag/hoja-prueba.jpg';
    final j = greey();
    final ocr = {
      for (var i = 0; i < j.filas.length; i++)
        j.filas[i].id: FilaOcr(
          Rectangle(160.0, 505.0 + 110 * i, 1060.0, 80.0),
          {Campo.ancho: 0.9},
        ),
    };
    await capturar(
      tester,
      LecturaScreen(
        store: s,
        foto: foto,
        leer: () async => ResultadoEscaneo(
          ParsedSheet(
            cliente: '',
            partida: '3 Partiya',
            fecha: '11 dic',
            juegos: [j],
            ocr: ocr,
          ),
          foto,
          const [],
        ),
      ),
      'lectura',
      asentar: false,
      antes: () async {
        // La foto se lee y decodifica de verdad: tiempo real y pump alternos.
        for (var i = 0; i < 30; i++) {
          await tester.runAsync(
            () => Future.delayed(const Duration(milliseconds: 30)),
          );
          await tester.pump();
        }
        for (var i = 0; i < 3; i++) {
          await tester.pump(pasoFila);
        }
        await tester.pump(const Duration(milliseconds: 300));
      },
    );
  });

  Future<PartidaStore> tresTablas(WidgetTester tester) async {
    final s = await store(tester);
    final ahora = DateTime(2026, 12, 13, 9);
    final g = greey(), o = oqP3(), r = seriyP3();
    s
      ..upsert(
        Partida(
          id: 'a',
          cliente: 'Azizhon',
          partida: '3 Partiya',
          fecha: '11 dic',
          juegos: [g],
          conteos: {g.filas[0].id: 84, g.filas[1].id: 38},
          creada: ahora,
        ),
      )
      ..upsert(
        Partida(
          id: 'b',
          cliente: 'Azizhon',
          partida: '3 Partiya',
          fecha: '11 dic',
          juegos: [o],
          conteos: {for (final f in o.filas) f.id: f.cantidad},
          creada: ahora.subtract(const Duration(hours: 1)),
        ),
      )
      ..upsert(
        Partida(
          id: 'c',
          cliente: 'Azizhon',
          partida: '3 Partiya',
          fecha: '11 dic',
          juegos: [r],
          creada: ahora.subtract(const Duration(hours: 2)),
        ),
      );
    return s;
  }

  testWidgets('exportar', skip: !activo, (tester) async {
    final s = await tresTablas(tester);
    await capturar(
      tester,
      ExportarScreen(store: s, compartir: const Compartir(), alAbrir: (_) {}),
      'exportar',
    );
  });

  testWidgets('exportar-opciones', skip: !activo, (tester) async {
    final s = await tresTablas(tester);
    await capturar(
      tester,
      ExportarScreen(store: s, compartir: const Compartir(), alAbrir: (_) {}),
      'exportar-opciones',
      antes: () async {
        await tester.tap(find.byKey(const Key('exportar-a')));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('vacio', skip: !activo, (tester) async {
    final s = await store(tester);
    await capturar(tester, InicioScreen(store: s), 'vacio');
  });

  testWidgets('inicio', skip: !activo, (tester) async {
    final s = await tresTablas(tester);
    await capturar(tester, InicioScreen(store: s), 'inicio');
  });
}
