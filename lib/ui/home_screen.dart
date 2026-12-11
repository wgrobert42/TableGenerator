import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../data/store.dart';
import '../logic/calc.dart';
import '../models/partida.dart';
import 'common.dart';
import 'control_screen.dart';
import 'editor_screen.dart';

/// Origen de una foto para escanear.
enum OrigenFoto { camara, galeria }

/// Lanza el escaneo de una hoja (se inyecta desde main para poder probar
/// la interfaz sin cámara ni OCR).
typedef Escanear = Future<void> Function(BuildContext context, OrigenFoto o);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store, this.escanear});

  final PartidaStore store;
  final Escanear? escanear;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _avisoCerrado = false;

  PartidaStore get store => widget.store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final partidas = store.partidas;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Partidas'),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Copia de seguridad',
                icon: const Icon(Icons.save_alt),
                onSelected: (v) => switch (v) {
                  'exportar' => _exportar(),
                  'compartir' => _compartir(),
                  _ => _importar(),
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                      value: 'exportar',
                      child: Text('Guardar copia de seguridad')),
                  PopupMenuItem(
                      value: 'compartir', child: Text('Compartir copia')),
                  PopupMenuItem(
                      value: 'importar', child: Text('Importar copia')),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
            children: [
              if (store.loadWarning != null && !_avisoCerrado)
                GestureDetector(
                  onTap: () => setState(() => _avisoCerrado = true),
                  child: Aviso(
                      color: ambarClaro,
                      icon: Icons.warning_amber,
                      lineas: [store.loadWarning!, '(Toca para cerrar)']),
                ),
              if (partidas.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 48, 16, 0),
                  child: Text(
                    'Aún no hay partidas.\n\nPulsa «Nueva partida» para '
                    'leer una hoja con la cámara o crearla a mano.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18),
                  ),
                ),
              for (final p in partidas)
                _PartidaCard(
                  p: p,
                  onAbrir: () => _abrir(p),
                  onMenu: (v) => _menuPartida(p, v),
                ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _nueva,
            icon: const Icon(Icons.add),
            label: const Text('Nueva partida', style: TextStyle(fontSize: 17)),
          ),
        );
      },
    );
  }

  void _abrir(Partida p) => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => ControlScreen(store: store, partidaId: p.id)));

  Future<void> _nueva() async {
    final escanear = widget.escanear;
    final opcion = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (escanear != null) ...[
              ListTile(
                leading: const Icon(Icons.photo_camera, size: 30),
                title: const Text('Sacar foto', style: TextStyle(fontSize: 18)),
                onTap: () => Navigator.pop(ctx, 'camara'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, size: 30),
                title: const Text('Elegir de la galería',
                    style: TextStyle(fontSize: 18)),
                onTap: () => Navigator.pop(ctx, 'galeria'),
              ),
            ],
            ListTile(
              leading: const Icon(Icons.edit_note, size: 30),
              title: const Text('Crear a mano', style: TextStyle(fontSize: 18)),
              onTap: () => Navigator.pop(ctx, 'mano'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || opcion == null) return;
    switch (opcion) {
      case 'camara':
        await escanear!(context, OrigenFoto.camara);
      case 'galeria':
        await escanear!(context, OrigenFoto.galeria);
      default:
        final p = Partida.nueva()
          ..juegos.add(Juego(
              nombre: '', filas: [Fila(ancho: 0, alto: 0, cantidad: 0)]));
        await Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => EditorScreen(
                    store: store, inicial: p, modo: EditorModo.nueva)));
    }
  }

  Future<void> _menuPartida(Partida p, String v) async {
    switch (v) {
      case 'abrir':
        _abrir(p);
      case 'renombrar':
        await _renombrar(p);
      case 'editar':
        await Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => EditorScreen(
                    store: store, inicial: p.copy(), modo: EditorModo.editar)));
      case 'borrar':
        final ok = await confirmar(context,
            titulo: 'Borrar partida',
            mensaje: '¿Borrar «${p.titulo}»? Se perderán sus contadores. '
                'No se puede deshacer.',
            si: 'Sí, borrar',
            peligro: true);
        if (ok) store.delete(p.id);
    }
  }

  Future<void> _renombrar(Partida p) async {
    final cliente = TextEditingController(text: p.cliente);
    final partida = TextEditingController(text: p.partida);
    final fecha = TextEditingController(text: p.fecha);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Renombrar'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: cliente,
                decoration: const InputDecoration(labelText: 'Cliente / nombre')),
            const SizedBox(height: 12),
            TextField(
                controller: partida,
                decoration: const InputDecoration(labelText: 'Partida')),
            const SizedBox(height: 12),
            TextField(
                controller: fecha,
                decoration: const InputDecoration(labelText: 'Fecha')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Guardar')),
        ],
      ),
    );
    if (ok == true) {
      store.upsert(p.copy()
        ..cliente = cliente.text.trim()
        ..partida = partida.text.trim()
        ..fecha = fecha.text.trim());
    }
  }

  String get _nombreCopia {
    final d = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'partidas-${d.year}-${two(d.month)}-${two(d.day)}.json';
  }

  Future<void> _exportar() async {
    try {
      final uri = await FilePicker.saveFile(
        fileName: _nombreCopia,
        bytes: Uint8List.fromList(utf8.encode(store.exportJson())),
        mimeType: 'application/json',
      );
      if (mounted && uri != null) aviso(context, 'Copia guardada.');
    } catch (e) {
      if (mounted) aviso(context, 'No se pudo guardar la copia: $e');
    }
  }

  Future<void> _compartir() async {
    try {
      final bytes = Uint8List.fromList(utf8.encode(store.exportJson()));
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/json')],
        fileNameOverrides: [_nombreCopia],
        subject: 'Copia de seguridad de Partidas',
      ));
    } catch (e) {
      if (mounted) aviso(context, 'No se pudo compartir: $e');
    }
  }

  Future<void> _importar() async {
    try {
      final f = await FilePicker.pickFile(type: FileType.any);
      if (f == null || !mounted) return;
      final texto = utf8.decode(await f.readAsBytes());
      if (!mounted) return;
      final ok = await confirmar(context,
          titulo: 'Importar copia',
          mensaje: 'Se añadirán las partidas de la copia. Las que ya tengas '
              'con el mismo origen se reemplazarán por la versión de la copia.',
          si: 'Importar');
      if (!ok) return;
      final n = await store.importJson(texto);
      if (mounted) aviso(context, 'Importadas $n partidas.');
    } on FormatException {
      if (mounted) {
        aviso(context, 'Ese archivo no es una copia válida de Partidas.');
      }
    } catch (e) {
      if (mounted) aviso(context, 'No se pudo importar: $e');
    }
  }
}

class _PartidaCard extends StatelessWidget {
  const _PartidaCard(
      {required this.p, required this.onAbrir, required this.onMenu});

  final Partida p;
  final VoidCallback onAbrir;
  final ValueChanged<String> onMenu;

  @override
  Widget build(BuildContext context) {
    final s = statsPartida(p);
    final sub = [
      p.fecha,
      p.juegos.map((j) => j.nombre).where((n) => n.isNotEmpty).join(' + '),
    ].where((e) => e.isNotEmpty).join(' · ');
    final completa = s.total > 0 && s.hechas >= s.total;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: completa ? verdeClaro : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onAbrir,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(p.titulo,
                        style: const TextStyle(
                            fontSize: 19, fontWeight: FontWeight.bold)),
                  ),
                  PopupMenuButton<String>(
                    key: Key('menu-${p.id}'),
                    onSelected: onMenu,
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'abrir', child: Text('Abrir')),
                      PopupMenuItem(
                          value: 'renombrar', child: Text('Renombrar')),
                      PopupMenuItem(value: 'editar', child: Text('Editar')),
                      PopupMenuItem(value: 'borrar', child: Text('Borrar')),
                    ],
                  ),
                ],
              ),
              if (sub.isNotEmpty)
                Text(sub, style: TextStyle(color: Colors.grey.shade700)),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: LinearProgressIndicator(
                  value: s.total == 0 ? 0 : s.hechas / s.total,
                  minHeight: 8,
                  color: verde,
                  backgroundColor: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Row(
                  children: [
                    Text(completa ? '✓ Terminada' : '${s.porcentaje.floor()} %',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const Spacer(),
                    Text(
                      '${s.hechas}/${s.total} uds · '
                      '${fmt2(s.m2Hechos)}/${fmt2(s.m2Total)} m²',
                      style: const TextStyle(fontFeatures: tabular),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
