import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data/store.dart';
import 'diag/autotest.dart';
import 'ocr/mlkit.dart';
import 'ocr/scanner.dart';
import 'ui/common.dart';
import 'ui/escanear_flow.dart';
import 'ui/home_screen.dart';

export 'ui/control_screen.dart';
export 'ui/editor_screen.dart';
export 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationDocumentsDirectory();
  final store = PartidaStore(File('${dir.path}/partidas.json'));
  await store.load();
  final picker = ImagePicker();
  final escanear = crearEscaneo(
    store: store,
    elegir: (origen) async => (await picker.pickImage(
      source: origen == OrigenFoto.camara
          ? ImageSource.camera
          : ImageSource.gallery,
      requestFullMetadata: false,
    ))
        ?.path,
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

  /// Lectura de fotos; sin ella solo se ofrece crear a mano.
  final Escanear? escanear;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Partidas',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: verde),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          isDense: true,
        ),
      ),
      home: HomeScreen(store: store, escanear: escanear),
    );
  }
}
