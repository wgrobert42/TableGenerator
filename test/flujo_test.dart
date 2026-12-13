import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:partidas/data/store.dart';
import 'package:partidas/models/partida.dart';
import 'package:partidas/ocr/scanner.dart';
import 'package:partidas/ocr/table_parser.dart';
import 'package:partidas/ui/captura_screen.dart';
import 'package:partidas/ui/escanear_flow.dart';
import 'package:partidas/ui/inicio.dart';
import 'package:partidas/ui/lectura_screen.dart';
import 'package:partidas/ui/revisar_screen.dart';
import 'package:partidas/ui/tema.dart';

import 'fixtures_data.dart';

Future<PartidaStore> nuevoStore(WidgetTester tester) async {
  final dir = Directory.systemTemp.createTempSync('flujo_test');
  final store = PartidaStore(File('${dir.path}/p.json'));
  await tester.runAsync(store.load);
  return store;
}

void movil(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

ResultadoEscaneo resultado(List<Juego> juegos) => ResultadoEscaneo(
    ParsedSheet(
        cliente: 'Ana', partida: '3 Partiya', fecha: '11 dic', juegos: juegos),
    null,
    const []);

/// Abre una pantalla desde un botón para poder recoger lo que devuelve.
Future<List<Object?>> abrirDesdeBoton(
    WidgetTester tester, Widget Function() pantalla) async {
  final devuelto = <Object?>[];
  await tester.pumpWidget(MaterialApp(
    theme: temaPartidas(),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async => devuelto.add(await Navigator.push<Object?>(
                context, MaterialPageRoute(builder: (_) => pantalla()))),
            child: const Text('abrir'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return devuelto;
}

void main() {
  testWidgets('sin cámara o sin permiso se avisa y se ofrece la galería',
      (tester) async {
    movil(tester);
    final devuelto = await abrirDesdeBoton(
      tester,
      () => CapturaScreen(
        abrir: () async =>
            throw CameraException('CameraAccessDenied', 'sin permiso'),
        galeria: () async => '/tmp/de-la-galeria.jpg',
      ),
    );
    expect(find.textContaining('permiso para usar la cámara'), findsOneWidget);
    await tester.tap(find.byKey(const Key('galeria')));
    await tester.pumpAndSettle();
    expect(devuelto, ['/tmp/de-la-galeria.jpg']);
  });

  testWidgets('sin cámara en el teléfono también ofrece la galería',
      (tester) async {
    movil(tester);
    await abrirDesdeBoton(
      tester,
      () => CapturaScreen(
        abrir: () async => throw CameraException('NoCamera', 'no hay'),
        galeria: () async => null,
      ),
    );
    expect(find.textContaining('No se pudo abrir la cámara'), findsOneWidget);
    expect(find.byKey(const Key('galeria')), findsOneWidget);
  });

  testWidgets('el aviso de permiso no abre la cámara dos veces',
      (tester) async {
    movil(tester);
    var aperturas = 0;
    final pendiente = Completer<CameraController>();
    await abrirDesdeBoton(
      tester,
      () => CapturaScreen(
        abrir: () {
          aperturas++;
          return pendiente.future;
        },
        galeria: () async => null,
      ),
    );
    // Android enseña el diálogo de permiso: la app pasa a inactiva y vuelve.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(aperturas, 1);
    pendiente.completeError(CameraException('CameraAccessDenied', 'no'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('galeria')), findsOneWidget);
  });

  testWidgets('la lectura enseña las filas una a una y pasa a Revisar',
      (tester) async {
    movil(tester);
    final store = await nuevoStore(tester);
    final j = juegoDe('10 Oq', [
      [1125, 1480, 2],
      [1135, 1480, 2],
    ]);
    await tester.pumpWidget(MaterialApp(
        theme: temaPartidas(),
        home: LecturaScreen(store: store, leer: () async => resultado([j]))));
    await tester.pump();
    expect(find.byKey(const Key('leida-f-10 Oq-0')), findsNothing);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('leida-f-10 Oq-0')), findsOneWidget);
    expect(find.byKey(const Key('leida-f-10 Oq-1')), findsNothing);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('leida-f-10 Oq-1')), findsOneWidget);
    expect(find.byType(RevisarScreen), findsNothing);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.byType(RevisarScreen), findsOneWidget);
    expect(find.byType(LecturaScreen), findsNothing);
  });

  testWidgets('con dos tablas salen las dos con su título', (tester) async {
    movil(tester);
    final store = await nuevoStore(tester);
    await tester.pumpWidget(MaterialApp(
        theme: temaPartidas(),
        home: LecturaScreen(
            store: store, leer: () async => resultado([oqP3(), seriyP3()]))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250 * 7));
    expect(find.text('10 Oq'), findsOneWidget);
    expect(find.text('6 Seriy'), findsNothing);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('6 Seriy'), findsOneWidget);
  });

  testWidgets('si no hay tabla ofrece repetir o crear a mano', (tester) async {
    movil(tester);
    final store = await nuevoStore(tester);
    final devuelto = await abrirDesdeBoton(tester,
        () => LecturaScreen(store: store, leer: () async => resultado([])));
    expect(find.text('No se encontró ninguna tabla'), findsOneWidget);
    expect(find.text('Repetir foto'), findsOneWidget);
    await tester.tap(find.text('Crear a mano'));
    await tester.pumpAndSettle();
    expect(find.byType(RevisarScreen), findsOneWidget);
    expect(find.byKey(const Key('anadir-0')), findsOneWidget);
    expect(devuelto, [null]);
  });

  testWidgets('repetir foto vuelve a pedir la foto', (tester) async {
    movil(tester);
    final store = await nuevoStore(tester);
    var fotos = 0;
    final escanear = crearEscaneo(
      store: store,
      elegir: (context, origen) async => fotos++ < 2 ? '/tmp/x.jpg' : null,
      procesar: (path, progreso) async => resultado([]),
    );
    await tester.pumpWidget(MaterialApp(
        theme: temaPartidas(),
        home: InicioScreen(store: store, escanear: escanear)));
    await tester.tap(find.byKey(const Key('nav-camara')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Repetir foto'));
    await tester.pumpAndSettle();
    expect(fotos, 2);
    expect(find.text('No se encontró ninguna tabla'), findsOneWidget);
  });

  testWidgets('si la lectura falla se avisa y no se crea nada', (tester) async {
    movil(tester);
    final store = await nuevoStore(tester);
    final escanear = crearEscaneo(
      store: store,
      elegir: (context, origen) async => '/tmp/no-importa.jpg',
      procesar: (path, progreso) async =>
          throw const FileSystemException('roto'),
    );
    await tester.pumpWidget(MaterialApp(
        theme: temaPartidas(),
        home: InicioScreen(store: store, escanear: escanear)));
    await tester.tap(find.byKey(const Key('nav-camara')));
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudo leer'), findsOneWidget);
    expect(store.partidas, isEmpty);
  });

  testWidgets('flujo completo con galería: Revisar → Guardar → Tabla',
      (tester) async {
    movil(tester);
    final store = await nuevoStore(tester);
    final origenes = <OrigenFoto>[];
    final escanear = crearEscaneo(
      store: store,
      elegir: (context, origen) async {
        origenes.add(origen);
        return '/tmp/no-importa.jpg';
      },
      procesar: (path, progreso) async => resultado([greey()]),
    );
    await tester.pumpWidget(MaterialApp(
        theme: temaPartidas(),
        home: InicioScreen(store: store, escanear: escanear)));
    expect(find.text('Haz una foto de la hoja'), findsOneWidget);
    await tester.tap(find.byKey(const Key('nav-camara')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(origenes, [OrigenFoto.camara]);
    expect(find.text('Todo cuadra con los m² de la hoja'), findsOneWidget);

    await tester.tap(find.byKey(const Key('guardar')));
    await tester.pumpAndSettle();
    expect(find.byType(RevisarScreen), findsNothing);
    expect(store.partidas, hasLength(1));
    expect(find.text('0 / 166'), findsOneWidget);
    expect(find.text('6 Greey'), findsWidgets);
  });

  testWidgets('aviso de datos recuperados de la copia', (tester) async {
    movil(tester);
    final store = await nuevoStore(tester);
    store.loadWarning = 'Se recuperaron los datos de la copia.';
    await tester.pumpWidget(MaterialApp(
        theme: temaPartidas(), home: InicioScreen(store: store)));
    await tester.pumpAndSettle();
    expect(find.text('Se recuperaron los datos de la copia.'), findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Se recuperaron los datos de la copia.'), findsNothing);
  });
}
