import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/calc.dart';
import '../logic/verify.dart';
import '../models/partida.dart';
import 'common.dart';
import 'control_screen.dart';

enum EditorModo { nueva, editar, revision }

/// Crear a mano, editar una partida o revisar lo leído de una foto.
class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    required this.store,
    required this.inicial,
    required this.modo,
    this.fotoPath,
    this.notas = const [],
  });

  final PartidaStore store;

  /// Se edita tal cual: pasa una copia si no quieres tocar el original.
  final Partida inicial;
  final EditorModo modo;
  final String? fotoPath;

  /// Avisos de la lectura (p. ej. "la foto estaba girada").
  final List<String> notas;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final Partida p = widget.inicial;
  late final _cliente = TextEditingController(text: p.cliente);
  late final _partida = TextEditingController(text: p.partida);
  late final _fecha = TextEditingController(text: p.fecha);

  /// Cambia para reconstruir los campos tras aplicar una sugerencia.
  int _version = 0;

  bool get _revision => widget.modo == EditorModo.revision;

  bool get _hayM2 => p.juegos.any((j) =>
      j.totalImpreso != null || j.filas.any((f) => f.m2Impreso != null));

  @override
  Widget build(BuildContext context) {
    final titulo = switch (widget.modo) {
      EditorModo.nueva => 'Nueva partida',
      EditorModo.editar => 'Editar partida',
      EditorModo.revision => 'Revisar lectura',
    };
    return Scaffold(
      appBar: AppBar(title: Text(titulo)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          if (widget.fotoPath != null) _Foto(path: widget.fotoPath!),
          if (widget.notas.isNotEmpty)
            Aviso(
                color: Colors.blue.shade50,
                icon: Icons.info_outline,
                lineas: widget.notas),
          _bannerVerificacion(),
          TextField(
            key: const Key('cliente'),
            controller: _cliente,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Cliente / nombre'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('partida'),
                  controller: _partida,
                  decoration: const InputDecoration(labelText: 'Partida'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const Key('fecha'),
                  controller: _fecha,
                  decoration: const InputDecoration(labelText: 'Fecha'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < p.juegos.length; i++) _juegoEditor(i),
          OutlinedButton.icon(
            onPressed: () => setState(() => p.juegos.add(Juego(
                nombre: '', filas: [Fila(ancho: 0, alto: 0, cantidad: 0)]))),
            icon: const Icon(Icons.add),
            label: const Text('Añadir juego'),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          child: FilledButton.icon(
            key: const Key('guardar'),
            style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: verde),
            onPressed: _guardar,
            icon: const Icon(Icons.check),
            label: Text(
              widget.modo == EditorModo.editar
                  ? 'Guardar cambios'
                  : 'Crear partida',
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bannerVerificacion() {
    final juegos = _juegosConDatos();
    if (!_hayM2) {
      if (!_revision) return const SizedBox.shrink();
      return const Aviso(
        color: ambarClaro,
        icon: Icons.warning_amber,
        lineas: [
          'La hoja no tiene m² impresos: no se puede comprobar la lectura.',
          'Compara la tabla con la foto antes de crear la partida.',
        ],
      );
    }
    final r = verificar(juegos);
    if (r.todoVerificado) {
      return Aviso(
        color: verdeClaro,
        icon: Icons.verified,
        lineas: ['Todo cuadra con los m² de la hoja (${r.filas} filas).'],
      );
    }
    return Aviso(
      color: r.mal > 0 || r.totalesMal.isNotEmpty ? rojoClaro : ambarClaro,
      icon: Icons.error_outline,
      lineas: [
        if (r.mal > 0)
          r.mal == 1
              ? '1 fila no cuadra con su m²: revísala (en rojo).'
              : '${r.mal} filas no cuadran con su m²: revísalas (en rojo).',
        if (r.sinDato > 0)
          r.sinDato == 1
              ? '1 fila sin m² de la hoja para comprobar.'
              : '${r.sinDato} filas sin m² de la hoja para comprobar.',
        for (final n in r.totalesMal)
          'El total de «${n.isEmpty ? 'Juego' : n}» no cuadra con la hoja: '
              '¿falta o sobra alguna fila?',
        if (r.mal == 0 && r.sinDato == 0 && r.totalesMal.isEmpty)
          'Revisa la tabla.',
      ],
    );
  }

  Widget _juegoEditor(int i) {
    final j = p.juegos[i];
    final verTotal = _revision || j.totalImpreso != null;
    final verM2 = _revision || j.filas.any((f) => f.m2Impreso != null);
    final suma = j.filas.fold<double>(0, (a, f) => a + f.m2);
    final tc = totalCuadra(j);
    return Card(
      key: ValueKey(j.id),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 12, 4, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: Key('j$i-nombre'),
                    initialValue: j.nombre,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(
                        labelText: 'Juego (p. ej. 10 Oq)'),
                    onChanged: (v) => j.nombre = v.trim(),
                  ),
                ),
                IconButton(
                  tooltip: 'Quitar juego',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    final ok = j.filas.every((f) => f.cantidad == 0) ||
                        await confirmar(context,
                            titulo: 'Quitar juego',
                            mensaje:
                                '¿Quitar «${j.nombre.isEmpty ? 'este juego' : j.nombre}» y sus filas?',
                            si: 'Quitar',
                            peligro: true);
                    if (ok) setState(() => p.juegos.removeAt(i));
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var k = 0; k < j.filas.length; k++)
              _FilaEditor(
                key: ValueKey('${j.filas[k].id}-$_version'),
                prefijo: 'j$i-f$k',
                f: j.filas[k],
                verM2: verM2,
                onChanged: () => setState(() {}),
                onBorrar: () => setState(() => j.filas.removeAt(k)),
                onSugerencia: (s) => setState(() {
                  final f = j.filas[k];
                  f.ancho = s.ancho;
                  f.alto = s.alto;
                  f.cantidad = s.cantidad;
                  _version++;
                }),
              ),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => setState(() =>
                      j.filas.add(Fila(ancho: 0, alto: 0, cantidad: 0))),
                  icon: const Icon(Icons.add),
                  label: const Text('Añadir fila'),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text('Total ${fmt2(suma)} m²',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontFeatures: tabular)),
                ),
              ],
            ),
            if (verTotal)
              Padding(
                padding: const EdgeInsets.only(right: 8, top: 4),
                child: Row(
                  children: [
                    const Expanded(child: Text('Total impreso en la hoja:')),
                    SizedBox(
                      width: 110,
                      child: TextFormField(
                        key: Key('j$i-total'),
                        initialValue: j.totalImpreso == null
                            ? ''
                            : fmt2(j.totalImpreso!),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        onChanged: (v) =>
                            setState(() => j.totalImpreso = _parseDecimal(v)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _iconoEstado(tc),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _iconoEstado(bool? ok) => SizedBox(
        width: 28,
        child: ok == null
            ? const SizedBox.shrink()
            : Icon(ok ? Icons.check_circle : Icons.cancel,
                color: ok ? verde : rojo),
      );

  List<Juego> _juegosConDatos() => [
        for (final j in p.juegos)
          Juego(
              id: j.id,
              nombre: j.nombre,
              totalImpreso: j.totalImpreso,
              filas: j.filas.where((f) => !_vacia(f)).toList()),
      ];

  static bool _vacia(Fila f) => f.ancho == 0 && f.alto == 0 && f.cantidad == 0;

  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    p
      ..cliente = _cliente.text.trim()
      ..partida = _partida.text.trim()
      ..fecha = _fecha.text.trim();
    for (final j in p.juegos) {
      j.filas.removeWhere(_vacia);
    }
    p.juegos.removeWhere((j) => j.filas.isEmpty && j.nombre.isEmpty);
    setState(() {});

    final filas = [for (final j in p.juegos) ...j.filas];
    if (filas.isEmpty) {
      aviso(context, 'Añade al menos una fila con su medida y cantidad.');
      return;
    }
    if (filas.any((f) => f.ancho <= 0 || f.alto <= 0 || f.cantidad <= 0)) {
      aviso(context,
          'Completa ancho, alto y cantidad en todas las filas (o bórralas).');
      return;
    }
    final r = verificar(p.juegos);
    if (r.mal > 0 || r.totalesMal.isNotEmpty) {
      final seguir = await confirmar(context,
          titulo: 'Hay datos que no cuadran',
          mensaje: 'Algunas filas o totales no cuadran con los m² de la hoja. '
              '¿Guardar igualmente?',
          si: 'Guardar igualmente');
      if (!seguir || !mounted) return;
    }

    // Conteos: quitar los de filas borradas y no pasar de la cantidad.
    final porId = {for (final f in filas) f.id: f};
    p.conteos.removeWhere((id, _) => !porId.containsKey(id));
    for (final e in p.conteos.entries.toList()) {
      p.conteos[e.key] = min(e.value, porId[e.key]!.cantidad);
    }

    widget.store.upsert(p);
    if (!mounted) return;
    if (widget.modo == EditorModo.editar) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  ControlScreen(store: widget.store, partidaId: p.id)));
    }
  }
}

double? _parseDecimal(String v) {
  final t = v.trim().replaceAll(',', '.');
  return t.isEmpty ? null : double.tryParse(t);
}

int _parseInt(String v) => int.tryParse(v.trim()) ?? 0;

class _FilaEditor extends StatelessWidget {
  const _FilaEditor({
    super.key,
    required this.prefijo,
    required this.f,
    required this.verM2,
    required this.onChanged,
    required this.onBorrar,
    required this.onSugerencia,
  });

  final String prefijo;
  final Fila f;
  final bool verM2;
  final VoidCallback onChanged;
  final VoidCallback onBorrar;
  final ValueChanged<Fila> onSugerencia;

  Widget _num(String campo, int valor, ValueChanged<int> set, String label) =>
      TextFormField(
        key: Key('$prefijo-$campo'),
        initialValue: valor == 0 ? '' : '$valor',
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 17, fontFeatures: tabular),
        decoration: InputDecoration(labelText: label),
        onChanged: (v) {
          set(_parseInt(v));
          onChanged();
        },
      );

  @override
  Widget build(BuildContext context) {
    final vacia = f.ancho == 0 && f.alto == 0 && f.cantidad == 0;
    final estado = vacia ? FilaEstado.sinDato : estadoFila(f);
    final mal = estado == FilaEstado.mal;
    final sug = mal ? sugerencia(f) : null;
    return Container(
      margin: const EdgeInsets.only(bottom: 8, right: 6),
      padding: const EdgeInsets.fromLTRB(6, 8, 0, 6),
      decoration: BoxDecoration(
        color: mal ? rojoClaro : null,
        borderRadius: BorderRadius.circular(10),
        border: mal ? Border.all(color: rojo) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                  flex: 5, child: _num('ancho', f.ancho, (v) => f.ancho = v, 'Ancho')),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text('×', style: TextStyle(fontSize: 20)),
              ),
              Expanded(
                  flex: 5, child: _num('alto', f.alto, (v) => f.alto = v, 'Alto')),
              const SizedBox(width: 6),
              Expanded(
                  flex: 4,
                  child: _num(
                      'cantidad', f.cantidad, (v) => f.cantidad = v, 'Uds')),
              IconButton(
                tooltip: 'Quitar fila',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close),
                onPressed: onBorrar,
              ),
            ],
          ),
          if (verM2)
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: TextFormField(
                      key: Key('$prefijo-m2'),
                      initialValue:
                          f.m2Impreso == null ? '' : fmt2(f.m2Impreso!),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'm² hoja'),
                      onChanged: (v) {
                        f.m2Impreso = _parseDecimal(v);
                        onChanged();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      vacia
                          ? ''
                          : mal
                              ? 'Calculado ${fmt2(f.m2)}: no cuadra'
                              : 'Calculado ${fmt2(f.m2)}',
                      style: TextStyle(
                          color: mal ? rojo : Colors.grey.shade700,
                          fontWeight: mal ? FontWeight.bold : null),
                    ),
                  ),
                  if (estado == FilaEstado.ok)
                    const Icon(Icons.check_circle, color: verde),
                  if (mal) const Icon(Icons.cancel, color: rojo),
                ],
              ),
            ),
          if (sug != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => onSugerencia(sug),
                icon: const Icon(Icons.auto_fix_high),
                label: Text(
                    'Usar ${sug.ancho} × ${sug.alto} × ${sug.cantidad} '
                    '(cuadra con ${fmt2(f.m2Impreso!)})'),
              ),
            ),
        ],
      ),
    );
  }
}

class _Foto extends StatelessWidget {
  const _Foto({required this.path});
  final String path;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 230,
              color: Colors.black12,
              child: InteractiveViewer(
                maxScale: 8,
                child: Image.file(File(path), fit: BoxFit.contain),
              ),
            ),
          ),
          TextButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('Foto')),
                  backgroundColor: Colors.black,
                  body: InteractiveViewer(
                    maxScale: 10,
                    child: Center(child: Image.file(File(path))),
                  ),
                ),
              ),
            ),
            icon: const Icon(Icons.fullscreen),
            label: const Text('Ver foto a pantalla completa'),
          ),
        ],
      ),
    );
  }
}
