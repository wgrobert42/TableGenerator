import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/calc.dart';
import '../logic/etiquetas.dart';
import '../models/partida.dart';
import 'compartir.dart';
import 'exportar_screen.dart';
import 'hojas.dart';
import 'tabla_screen.dart';
import 'tema.dart';

/// Origen de una foto para escanear.
enum OrigenFoto { camara, galeria }

/// Lanza el escaneo de una hoja (se inyecta desde main para poder probar
/// la interfaz sin cámara ni OCR). [alGuardar] recibe el id de la primera
/// tabla guardada.
typedef Escanear = Future<void> Function(BuildContext context, OrigenFoto o,
    {void Function(String id)? alGuardar});

/// Pantalla principal: la tabla abierta o la lista para exportar, con la
/// barra de abajo (Tabla · cámara · Exportar).
class InicioScreen extends StatefulWidget {
  const InicioScreen({
    super.key,
    required this.store,
    this.escanear,
    this.compartir = const Compartir(),
    this.abrirId,
  });

  final PartidaStore store;

  /// Lectura de fotos; sin ella el botón de cámara crea una tabla a mano.
  final Escanear? escanear;
  final Compartir compartir;
  final String? abrirId;

  @override
  State<InicioScreen> createState() => InicioScreenState();
}

class InicioScreenState extends State<InicioScreen> {
  int _pestana = 0;
  String? _id;

  PartidaStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    _id = widget.abrirId;
    final aviso = store.loadWarning;
    if (aviso != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final m = ScaffoldMessenger.of(context);
        m.showMaterialBanner(MaterialBanner(
          backgroundColor: Tinta.superficie,
          leading: const Icon(LucideIcons300.info),
          content: Text(aviso),
          actions: [
            TextButton(
                onPressed: m.hideCurrentMaterialBanner,
                child: const Text('Cerrar')),
          ],
        ));
      });
    }
  }

  /// Abre una tabla en la pestaña Tabla (p. ej. al guardar una lectura).
  void abrir(String id) => setState(() {
        _id = id;
        _pestana = 0;
      });

  /// La tabla elegida o, si ya no existe, la más reciente.
  Partida? get _actual {
    final ps = store.partidas;
    if (ps.isEmpty) return null;
    return (_id == null ? null : store.byId(_id!)) ?? ps.first;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final actual = _actual;
        return Scaffold(
          body: IndexedStack(
            index: _pestana,
            children: [
              actual == null
                  ? _Vacio(
                      onCamara: () => _camara(context),
                      onAMano: () => _crearAMano(context))
                  : TablaScreen(
                      key: ValueKey(actual.id),
                      store: store,
                      partidaId: actual.id,
                      alCambiarTabla: () => _elegirTabla(context),
                      alExportar: () =>
                          mostrarExportar(context, actual, widget.compartir),
                    ),
              ExportarScreen(
                  store: store, compartir: widget.compartir, alAbrir: abrir),
            ],
          ),
          bottomNavigationBar: _Barra(
            pestana: _pestana,
            onPestana: (i) => setState(() => _pestana = i),
            onCamara: () => _camara(context),
          ),
        );
      },
    );
  }

  Future<void> _camara(BuildContext context) async {
    final e = widget.escanear;
    if (e == null) return _crearAMano(context);
    await e(context, OrigenFoto.camara, alGuardar: abrir);
  }

  Future<void> _crearAMano(BuildContext context) async {
    final p = Partida(
        cliente: '', partida: '', fecha: '', juegos: [Juego(nombre: '')]);
    if (!await editarCabecera(context, p)) return;
    store.upsert(p);
    abrir(p.id);
  }

  Future<void> _elegirTabla(BuildContext context) async {
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(8, 0, 8, 12),
              child: Text('Tablas',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            ),
            for (final p in store.partidas)
              ListTile(
                key: Key('elegir-${p.id}'),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                selected: p.id == _actual?.id,
                selectedTileColor: Tinta.superficie,
                selectedColor: Tinta.texto,
                title: Text(nombreProducto(p),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(subtituloTabla(p),
                    style: const TextStyle(color: Tinta.secundario)),
                trailing: Text(
                    '${statsPartida(p).hechas} / ${statsPartida(p).total}',
                    style: const TextStyle(fontFeatures: [
                      FontFeature.tabularFigures()
                    ])),
                onTap: () => Navigator.pop(ctx, p.id),
              ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => Navigator.pop(ctx, '+'),
              icon: const Icon(LucideIcons300.plus, size: 20),
              label: const Text('Crear a mano'),
            ),
          ],
        ),
      ),
    );
    if (id == null || !context.mounted) return;
    if (id == '+') return _crearAMano(context);
    abrir(id);
  }
}

class _Vacio extends StatelessWidget {
  const _Vacio({required this.onCamara, required this.onAMano});
  final VoidCallback onCamara;
  final VoidCallback onAMano;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                    color: Tinta.superficie,
                    borderRadius: BorderRadius.circular(20)),
                child: const Icon(LucideIcons300.table2, size: 30),
              ),
              const SizedBox(height: 24),
              const Text('Haz una foto de la hoja',
                  style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.5)),
              const SizedBox(height: 8),
              const Text(
                  'La app lee las medidas y las cantidades y te prepara una '
                  'tabla para ir marcando las piezas listas.',
                  style: TextStyle(fontSize: 16, color: Tinta.secundario)),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: onCamara,
                icon: const Icon(LucideIcons300.camera),
                label: const Text('Hacer foto'),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const Key('crear-a-mano'),
                onPressed: onAMano,
                child: const Text('Crear a mano'),
              ),
            ],
          ),
        ),
      );
}

class _Barra extends StatelessWidget {
  const _Barra(
      {required this.pestana,
      required this.onPestana,
      required this.onCamara});
  final int pestana;
  final ValueChanged<int> onPestana;
  final VoidCallback onCamara;

  @override
  Widget build(BuildContext context) {
    Widget item(int i, IconData icono, String texto) {
      final activo = pestana == i;
      final color = activo ? Tinta.texto : Tinta.secundario;
      return Expanded(
        child: InkWell(
          key: Key(i == 0 ? 'nav-tabla' : 'nav-exportar'),
          onTap: () => onPestana(i),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icono, color: color, size: 24),
              const SizedBox(height: 4),
              Text(texto,
                  style: TextStyle(
                      fontSize: 12,
                      color: color,
                      fontWeight:
                          activo ? FontWeight.w600 : FontWeight.w400)),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: Tinta.fondo,
        border: Border(top: BorderSide(color: Tinta.linea)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 76,
          child: Row(
            children: [
              item(0, LucideIcons300.table2, 'Tabla'),
              SizedBox.square(
                dimension: 64,
                child: Material(
                  color: Tinta.menta,
                  shape: const CircleBorder(),
                  child: InkWell(
                    key: const Key('nav-camara'),
                    customBorder: const CircleBorder(),
                    onTap: onCamara,
                    child: const Icon(LucideIcons300.camera,
                        size: 28, color: Tinta.texto),
                  ),
                ),
              ),
              item(1, LucideIcons300.share2, 'Exportar'),
            ],
          ),
        ),
      ),
    );
  }
}
