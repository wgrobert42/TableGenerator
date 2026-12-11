import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'data/store.dart';
import 'ui/common.dart';
import 'ui/home_screen.dart';

export 'ui/control_screen.dart';
export 'ui/editor_screen.dart';
export 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationDocumentsDirectory();
  final store = PartidaStore(File('${dir.path}/partidas.json'));
  await store.load();
  runApp(PartidasApp(store: store));
}

class PartidasApp extends StatelessWidget {
  const PartidasApp({super.key, required this.store});

  final PartidaStore store;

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
      home: HomeScreen(store: store),
    );
  }
}
