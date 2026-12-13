import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/calc.dart';
import '../logic/edicion.dart';
import '../logic/etiquetas.dart';
import '../models/partida.dart';
import 'common.dart';
import 'hojas.dart';
import 'tema.dart';
import 'widgets/cuadritos.dart';
import 'widgets/total_grande.dart';

/// Control de una tabla: total grande, filas con cuadritos y − / +.
class TablaScreen extends StatelessWidget {
  const TablaScreen({
    super.key,
    required this.store,
    required this.partidaId,
    this.alCambiarTabla,
    this.alExportar,
  });

  final PartidaStore store;
  final String partidaId;

  /// Al tocar el título (para elegir otra tabla).
  final VoidCallback? alCambiarTabla;

  /// Opción "Exportar" del menú.
  final VoidCallback? alExportar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final p = store.byId(partidaId);
            if (p == null) {
              return const Center(
                  child: Text('Esta tabla ya no existe.',
                      style: TextStyle(color: Tinta.secundario)));
            }
            return _Contenido(
                store: store,
                p: p,
                alCambiarTabla: alCambiarTabla,
                alExportar: alExportar);
          },
        ),
      ),
    );
  }
}

class _Contenido extends StatelessWidget {
  const _Contenido(
      {required this.store,
      required this.p,
      this.alCambiarTabla,
      this.alExportar});

  final PartidaStore store;
  final Partida p;
  final VoidCallback? alCambiarTabla;
  final VoidCallback? alExportar;

  List<Fila> get filas => p.juegos.isEmpty ? const [] : p.juegos.first.filas;

  @override
  Widget build(BuildContext context) {
    final stats = p.juegos.isEmpty
        ? const JuegoStats(0, 0, 0, 0)
        : statsJuego(p.juegos.first, p.conteos);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 140),
      children: [
        _cabecera(context),
        const SizedBox(height: 24),
        TotalGrande(stats: stats),
        const SizedBox(height: 24),
        const Divider(height: 1),
        for (final f in filas) _FilaTabla(store: store, p: p, fila: f),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('anadir-fila'),
            onPressed: () => _anadirFila(context),
            icon: const Icon(LucideIcons300.plus, size: 20),
            label: const Text('Añadir fila'),
          ),
        ),
      ],
    );
  }

  Widget _cabecera(BuildContext context) {
    final sub = subtituloTabla(p);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: InkWell(
            key: const Key('cambiar-tabla'),
            borderRadius: BorderRadius.circular(12),
            onTap: alCambiarTabla,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(
                      child: Text(nombreProducto(p),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.5)),
                    ),
                    if (alCambiarTabla != null) ...[
                      const SizedBox(width: 6),
                      const Icon(LucideIcons300.chevronDown, size: 22),
                    ],
                  ]),
                  if (sub.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(sub,
                          style: const TextStyle(
                              fontSize: 14, color: Tinta.secundario)),
                    ),
                ],
              ),
            ),
          ),
        ),
        PopupMenuButton<String>(
          key: const Key('menu-tabla'),
          icon: const Icon(LucideIcons300.ellipsisVertical),
          onSelected: (v) => _menu(context, v),
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'editar', child: Text('Editar datos')),
            const PopupMenuItem(value: 'cero', child: Text('Poner a cero')),
            if (alExportar != null)
              const PopupMenuItem(value: 'exportar', child: Text('Exportar')),
            const PopupMenuItem(
                value: 'borrar',
                child: Text('Borrar tabla',
                    style: TextStyle(color: Tinta.rojo))),
          ],
        ),
      ],
    );
  }

  Future<void> _menu(BuildContext context, String v) async {
    switch (v) {
      case 'editar':
        if (await editarCabecera(context, p)) store.upsert(p);
      case 'cero':
        final ok = await confirmar(context,
            titulo: 'Poner a cero',
            mensaje: 'Se borran todas las piezas marcadas de esta tabla.',
            si: 'Sí, poner a cero',
            peligro: true);
        if (ok) store.resetConteos(p.id);
      case 'exportar':
        alExportar?.call();
      case 'borrar':
        final ok = await confirmar(context,
            titulo: 'Borrar tabla',
            mensaje: '«${nombreProducto(p)}» se borrará del teléfono.',
            si: 'Sí, borrar',
            peligro: true);
        if (ok) store.delete(p.id);
    }
  }

  Future<void> _anadirFila(BuildContext context) async {
    final f = await editarFila(context);
    if (f == null) return;
    if (p.juegos.isEmpty) p.juegos.add(Juego(nombre: ''));
    p.juegos.first.filas.add(f);
    store.upsert(p);
  }
}

class _FilaTabla extends StatelessWidget {
  const _FilaTabla({required this.store, required this.p, required this.fila});

  final PartidaStore store;
  final Partida p;
  final Fila fila;

  @override
  Widget build(BuildContext context) {
    final f = fila;
    final hechas = hechasFila(f, p.conteos);
    final completa = f.cantidad > 0 && hechas >= f.cantidad;
    final n = numeroPartida(p);
    final meta = [
      if (n.isNotEmpty) 'P$n',
      if (p.juegos.isNotEmpty && p.juegos.first.nombre.trim().isNotEmpty)
        p.juegos.first.nombre.trim(),
    ].join(' · ');

    return Dismissible(
      key: Key('fila-${f.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: Tinta.rojo,
        child: const Icon(LucideIcons300.trash2, color: Tinta.fondo),
      ),
      onDismissed: (_) => _borrar(context),
      child: InkWell(
        onLongPress: () => _editar(context),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Tinta.linea))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (meta.isNotEmpty)
                          Text(meta,
                              style: const TextStyle(
                                  fontSize: 12, color: Tinta.secundario)),
                        const SizedBox(height: 2),
                        Row(children: [
                          if (completa) ...[
                            const Icon(LucideIcons300.circleCheck,
                                color: Tinta.menta, size: 18),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text('${f.ancho} × ${f.alto}',
                                style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w500,
                                    fontFeatures: tabular,
                                    color: completa
                                        ? Tinta.secundario
                                        : Tinta.texto)),
                          ),
                        ]),
                      ],
                    ),
                  ),
                  _Boton(
                    key: Key('menos-${f.id}'),
                    icono: LucideIcons300.minus,
                    onTap: hechas > 0
                        ? () => store.setConteo(p.id, f.id, hechas - 1)
                        : null,
                  ),
                  InkWell(
                    key: Key('conteo-${f.id}'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _escribir(context, hechas),
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 64),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 12),
                      alignment: Alignment.center,
                      child: Text('$hechas/${f.cantidad}',
                          style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              fontFeatures: tabular)),
                    ),
                  ),
                  _Boton(
                    key: Key('mas-${f.id}'),
                    icono: LucideIcons300.plus,
                    relleno: true,
                    onTap: hechas < f.cantidad
                        ? () => store.setConteo(p.id, f.id, hechas + 1)
                        : null,
                  ),
                ],
              ),
              if (f.cantidad > 0) ...[
                const SizedBox(height: 12),
                Cuadritos(total: f.cantidad, hechas: hechas),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _escribir(BuildContext context, int actual) async {
    final n = await pedirNumero(context, max: fila.cantidad, actual: actual);
    if (n != null) store.setConteo(p.id, fila.id, n);
  }

  Future<void> _editar(BuildContext context) async {
    final nueva = await editarFila(context, fila: fila);
    if (nueva == null) return;
    final t = store.byId(p.id);
    if (t == null || t.juegos.isEmpty) return;
    final filas = t.juegos.first.filas;
    final i = filas.indexWhere((x) => x.id == fila.id);
    if (i < 0) return;
    filas[i] = nueva;
    store.upsert(t);
  }

  void _borrar(BuildContext context) {
    final t = store.byId(p.id);
    if (t == null) return;
    final q = quitarFila(t, fila.id);
    if (q == null) return;
    store.upsert(t);
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text('Fila borrada'),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () {
            final ahora = store.byId(t.id);
            if (ahora == null) return;
            reponerFila(ahora, q);
            store.upsert(ahora);
          },
        ),
      ));
  }
}

/// Botón redondo de 48 px con icono de trazo fino.
class _Boton extends StatelessWidget {
  const _Boton(
      {super.key, required this.icono, this.onTap, this.relleno = false});

  final IconData icono;
  final VoidCallback? onTap;
  final bool relleno;

  @override
  Widget build(BuildContext context) {
    final activo = onTap != null;
    return SizedBox.square(
      dimension: 48,
      child: Material(
        color: relleno && activo ? Tinta.texto : Tinta.superficie,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Icon(icono,
              size: 22,
              color: !activo
                  ? Tinta.linea
                  : relleno
                      ? Tinta.fondo
                      : Tinta.texto),
        ),
      ),
    );
  }
}
