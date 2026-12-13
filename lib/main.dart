import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data/store.dart';
import 'diag/autotest.dart';
import 'ocr/mlkit.dart';
import 'ocr/scanner.dart';
import 'ui/captura_screen.dart';
import 'ui/escanear_flow.dart';
import 'ui/inicio.dart';
import 'ui/tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LucideIcons.forceCompileTimeTreeShaking();
  final dir = await getApplicationDocumentsDirectory();
  final store = PartidaStore(File('${dir.path}/partidas.json'));
  await store.load();
  final picker = ImagePicker();
  Future<String?> galeria() async => (await picker.pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
      ))
          ?.path;
  final escanear = crearEscaneo(
    store: store,
    elegir: (context, origen) async {
      if (origen == OrigenFoto.galeria) return galeria();
      return Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              CapturaScreen(abrir: abrirCamaraTrasera, galeria: galeria),
        ),
      );
    },
    procesar: (path, progreso) async => escanearFoto(
      path,
      reconocer: reconocerConMlKit,
      carpetaTmp: (await getTemporaryDirectory()).path,
      progreso: progreso,
    ),
  );
  runApp(PartidasApp(store: store, escanear: escanear));
  if (autotest) ejecutarAutotest();
}

class PartidasApp extends StatelessWidget {
  const PartidasApp({super.key, required this.store, this.escanear});

  final PartidaStore store;

  /// Lectura de fotos; sin ella el botón de cámara crea una tabla a mano.
  final Escanear? escanear;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Partidas',
      debugShowCheckedModeBanner: false,
      theme: temaPartidas(),
      home: InicioScreen(store: store, escanear: escanear),
    );
  }
}
