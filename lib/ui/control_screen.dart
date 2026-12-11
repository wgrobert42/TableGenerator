import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/calc.dart';
import '../models/partida.dart';
import 'common.dart';
import 'editor_screen.dart';

/// Pantalla de control: un contador por medida para ir marcando
/// los cristales que quedan listos.
class ControlScreen extends StatelessWidget {
  const ControlScreen({super.key, required this.store, required this.partidaId});

  final PartidaStore store;
  final String partidaId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final p = store.byId(partidaId);
        if (p == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Esta partida ya no existe.')),
          );
        }
        final total = statsPartida(p);
        return Scaffold(
          appBar: AppBar(
            title: Text(p.titulo, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                tooltip: 'Editar partida',
                icon: const Icon(Icons.edit),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EditorScreen(
                        store: store,
                        inicial: p.copy(),
                        modo: EditorModo.editar),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 32),
            children: [
              if (p.juegos.length > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 10),
                  child: Text(
                    'Total: ${total.hechas} / ${total.total} uds · '
                    '${fmt2(total.m2Hechos)} / ${fmt2(total.m2Total)} m² · '
                    '${total.porcentaje.floor()} %',
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        fontFeatures: tabular),
                  ),
                ),
              for (final j in p.juegos) _JuegoCard(store: store, p: p, j: j),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: rojo,
                  minimumSize: const Size.fromHeight(52),
                  side: const BorderSide(color: rojo),
                ),
                onPressed: () async {
                  final ok = await confirmar(context,
                      titulo: '¿Poner a cero?',
                      mensaje: 'Se pondrán a cero todos los contadores de '
                          '«${p.titulo}».',
                      si: 'Sí, poner a cero',
                      peligro: true);
                  if (ok) store.resetConteos(p.id);
                },
                icon: const Icon(Icons.restart_alt),
                label: const Text('Poner todo a cero',
                    style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _JuegoCard extends StatelessWidget {
  const _JuegoCard({required this.store, required this.p, required this.j});

  final PartidaStore store;
  final Partida p;
  final Juego j;

  @override
  Widget build(BuildContext context) {
    final s = statsJuego(j, p.conteos);
    final sub = [p.partida, p.fecha].where((e) => e.isNotEmpty).join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(j.nombre.isEmpty ? 'Juego' : j.nombre,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold)),
                      if (sub.isNotEmpty)
                        Text(sub,
                            style: TextStyle(
                                fontSize: 15, color: Colors.grey.shade700)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${s.hechas} / ${s.total} uds',
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            fontFeatures: tabular)),
                    Text('${fmt2(s.m2Hechos)} / ${fmt2(s.m2Total)} m²',
                        style: TextStyle(
                            fontSize: 15,
                            color: Colors.grey.shade700,
                            fontFeatures: tabular)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: s.total == 0 ? 0 : s.hechas / s.total,
              minHeight: 10,
              color: verde,
              backgroundColor: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(5),
            ),
            const SizedBox(height: 8),
            for (final f in j.filas) _FilaControl(store: store, p: p, f: f),
          ],
        ),
      ),
    );
  }
}

class _FilaControl extends StatelessWidget {
  const _FilaControl({required this.store, required this.p, required this.f});

  final PartidaStore store;
  final Partida p;
  final Fila f;

  @override
  Widget build(BuildContext context) {
    final hechas = hechasFila(f, p.conteos);
    final faltan = f.cantidad - hechas;
    final completo = f.cantidad > 0 && faltan <= 0;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: completo ? verdeClaro : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: completo ? verde.withAlpha(90) : Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('${f.ancho} × ${f.alto}',
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          fontFeatures: tabular)),
                ),
                Text(
                  completo
                      ? '✓ Completo'
                      : 'Faltan $faltan · '
                          '${fmt2(m2Of(f.ancho, f.alto, faltan))} m²',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: completo ? FontWeight.bold : FontWeight.normal,
                    color: completo ? verde : Colors.grey.shade800,
                  ),
                ),
              ],
            ),
          ),
          _Boton(
            key: Key('menos-${f.id}'),
            icon: Icons.remove,
            onPressed: hechas > 0
                ? () => store.setConteo(p.id, f.id, hechas - 1)
                : null,
          ),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _escribirNumero(context, hechas),
            child: SizedBox(
              width: 74,
              height: 52,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('$hechas/${f.cantidad}',
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          fontFeatures: tabular)),
                ),
              ),
            ),
          ),
          _Boton(
            key: Key('mas-${f.id}'),
            icon: Icons.add,
            relleno: true,
            onPressed: hechas < f.cantidad
                ? () {
                    HapticFeedback.lightImpact();
                    store.setConteo(p.id, f.id, hechas + 1);
                  }
                : null,
          ),
        ],
      ),
    );
  }

  /// Tocar el contador permite escribir el número directamente.
  Future<void> _escribirNumero(BuildContext context, int actual) async {
    final c = TextEditingController(text: '$actual');
    final n = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${f.ancho} × ${f.alto}'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
              labelText: 'Unidades hechas (de ${f.cantidad})'),
          onSubmitted: (t) => Navigator.pop(ctx, int.tryParse(t)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)),
              child: const Text('Aceptar')),
        ],
      ),
    );
    if (n != null) store.setConteo(p.id, f.id, min(n, f.cantidad));
  }
}

class _Boton extends StatelessWidget {
  const _Boton(
      {super.key, required this.icon, this.onPressed, this.relleno = false});

  final IconData icon;
  final VoidCallback? onPressed;
  final bool relleno;

  @override
  Widget build(BuildContext context) {
    const size = Size(52, 52);
    return SizedBox.fromSize(
      size: size,
      child: relleno
          ? IconButton.filled(
              onPressed: onPressed,
              icon: Icon(icon, size: 28),
              style: IconButton.styleFrom(
                  backgroundColor: verde, minimumSize: size),
            )
          : IconButton.outlined(
              onPressed: onPressed,
              icon: Icon(icon, size: 28),
              style: IconButton.styleFrom(minimumSize: size),
            ),
    );
  }
}
