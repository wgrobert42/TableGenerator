import 'dart:io';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/calc.dart';
import '../logic/campo.dart';
import '../logic/dudas.dart';
import '../models/partida.dart';
import '../ocr/ocr_types.dart';
import 'common.dart';
import 'hojas.dart';
import 'tema.dart';

/// Revisar lo leído antes de guardarlo: celdas dudosas en ámbar con
/// opciones, cabecera editable por tabla y una tabla guardada por juego.
class RevisarScreen extends StatefulWidget {
  const RevisarScreen({
    super.key,
    required this.store,
    required this.juegos,
    this.cliente = '',
    this.partida = '',
    this.fecha = '',
    this.fotoPath,
    this.ocr = const {},
    this.notas = const [],
    this.alGuardar,
  });

  final PartidaStore store;

  /// Tablas leídas de la hoja (para crear a mano: un juego vacío).
  final List<Juego> juegos;
  final String cliente;
  final String partida;
  final String fecha;
  final String? fotoPath;

  /// Caja y confianza del OCR por id de fila.
  final Map<String, FilaOcr> ocr;

  /// Avisos del escaneo.
  final List<String> notas;

  /// Recibe los ids de las tablas guardadas (la primera es la de la hoja
  /// que va primero). Sin él, la pantalla se cierra al guardar.
  final void Function(List<String> ids)? alGuardar;

  @override
  State<RevisarScreen> createState() => _RevisarScreenState();
}

const _nombres = {
  Campo.ancho: 'Ancho (mm)',
  Campo.alto: 'Alto (mm)',
  Campo.cantidad: 'Cantidad',
  Campo.m2: 'm² de la hoja',
};

const _numeros = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w500,
  fontFeatures: tabular,
);

/// Campos de la cabecera de una tabla.
class _Cabecera {
  _Cabecera(Juego j, RevisarScreen w)
    : producto = TextEditingController(text: j.nombre),
      partida = TextEditingController(text: w.partida),
      fecha = TextEditingController(text: w.fecha),
      cliente = TextEditingController(text: w.cliente),
      total = TextEditingController(
        text: j.totalImpreso == null ? '' : fmt2(j.totalImpreso!),
      );

  final TextEditingController producto, partida, fecha, cliente, total;

  void dispose() {
    for (final c in [producto, partida, fecha, cliente, total]) {
      c.dispose();
    }
  }
}

double? _leerDecimal(String t) =>
    double.tryParse(t.trim().replaceAll(',', '.'));

class _RevisarScreenState extends State<RevisarScreen> {
  late final List<Juego> _juegos = widget.juegos.isEmpty
      ? [Juego(nombre: '')]
      : [for (final j in widget.juegos) j.copy()];
  late final Map<String, FilaOcr> _ocr = {...widget.ocr};
  late final List<_Cabecera> _cab = [
    for (final j in _juegos) _Cabecera(j, widget),
  ];
  bool _verFoto = true;
  bool _guardado = false;

  @override
  void dispose() {
    for (final c in _cab) {
      c.dispose();
    }
    super.dispose();
  }

  List<int> get _aGuardar => [
    for (var i = 0; i < _juegos.length; i++)
      if (_juegos[i].filas.isNotEmpty) i,
  ];

  @override
  Widget build(BuildContext context) {
    final n = _aGuardar.length;
    return PopScope(
      canPop: _guardado || _juegos.every((j) => j.filas.isEmpty),
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final salir = await confirmar(
          context,
          titulo: 'Salir sin guardar',
          mensaje: 'Se perderá lo leído de esta foto.',
          si: 'Salir',
        );
        if (salir && context.mounted) {
          setState(() => _guardado = true);
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Revisar'),
          leading: Navigator.canPop(context)
              ? IconButton(
                  tooltip: 'Volver',
                  icon: const Icon(LucideIcons300.arrowLeft),
                  onPressed: () => Navigator.maybePop(context),
                )
              : null,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.fotoPath != null) _foto(widget.fotoPath!),
              _resumen(),
              for (final nota in widget.notas)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    nota,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Tinta.secundario,
                    ),
                  ),
                ),
              for (var i = 0; i < _juegos.length; i++) _tabla(i),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: FilledButton(
              key: const Key('guardar'),
              onPressed: _guardar,
              child: Text(n > 1 ? 'Guardar $n tablas' : 'Guardar'),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- foto

  Widget _foto(String path) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text(
                'Foto',
                style: TextStyle(fontSize: 15, color: Tinta.secundario),
              ),
              const Spacer(),
              if (_verFoto)
                IconButton(
                  tooltip: 'Pantalla completa',
                  icon: const Icon(LucideIcons300.maximize2, size: 20),
                  onPressed: () => _fotoCompleta(path),
                ),
              TextButton.icon(
                onPressed: () => setState(() => _verFoto = !_verFoto),
                icon: Icon(
                  _verFoto
                      ? LucideIcons300.chevronUp
                      : LucideIcons300.chevronDown,
                  size: 18,
                ),
                label: Text(_verFoto ? 'Ocultar' : 'Ver'),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _verFoto
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      height: 220,
                      color: Tinta.superficie,
                      child: InteractiveViewer(
                        maxScale: 8,
                        child: Image.file(File(path), fit: BoxFit.contain),
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  void _fotoCompleta(String path) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Tinta.texto,
          appBar: AppBar(
            backgroundColor: Tinta.texto,
            foregroundColor: Tinta.fondo,
            leading: Builder(
              builder: (c) => IconButton(
                tooltip: 'Cerrar',
                icon: const Icon(LucideIcons300.x),
                onPressed: () => Navigator.pop(c),
              ),
            ),
          ),
          body: InteractiveViewer(
            maxScale: 10,
            child: Center(child: Image.file(File(path))),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------- resumen

  Widget _resumen() {
    final filas = [for (final j in _juegos) ...j.filas];
    final dudas = contarDudas(_juegos, _ocr);
    final sinM2 = filas.where((f) => f.m2Impreso == null).length;
    final bloques = <Widget>[];
    if (filas.isEmpty) {
      bloques.add(
        const _Bloque(
          color: Tinta.superficie,
          icono: LucideIcons300.info,
          titulo: 'Añade las filas de la hoja',
          texto: 'Usa «Añadir fila» en cada tabla.',
        ),
      );
    } else if (dudas > 0) {
      bloques.add(
        _Bloque(
          color: Tinta.ambar,
          icono: LucideIcons300.triangleAlert,
          titulo: dudas == 1 ? '1 dato dudoso' : '$dudas datos dudosos',
          texto: 'Toca lo marcado en ámbar para elegir el valor correcto.',
        ),
      );
    } else if (sinM2 == 0) {
      bloques.add(
        const _Bloque(
          color: Tinta.superficie,
          icono: LucideIcons300.circleCheck,
          colorIcono: Tinta.menta,
          titulo: 'Todo cuadra con los m² de la hoja',
        ),
      );
    }
    if (filas.isNotEmpty && sinM2 > 0) {
      bloques.add(
        _Bloque(
          color: Tinta.superficie,
          icono: LucideIcons300.info,
          titulo: sinM2 == filas.length
              ? 'La hoja no trae m²: no se puede comprobar'
              : sinM2 == 1
              ? '1 fila sin m²: no se puede comprobar'
              : '$sinM2 filas sin m²: no se pueden comprobar',
          texto: 'Compara las medidas con la foto.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final b in bloques)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: b),
      ],
    );
  }

  // --------------------------------------------------------------- tabla

  Widget _tabla(int i) {
    final j = _juegos[i];
    final c = _cab[i];
    final opcTotal = opcionesTotal(j);
    Widget campo(
      String k,
      String etiqueta,
      TextEditingController ctl, {
      TextInputType? teclado,
      Color? fondo,
      TextStyle? estilo,
      ValueChanged<String>? alCambiar,
    }) => TextField(
      key: Key('t$i-$k'),
      controller: ctl,
      keyboardType: teclado,
      style: estilo,
      onChanged: alCambiar,
      decoration: InputDecoration(labelText: etiqueta, fillColor: fondo),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_juegos.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Tabla ${i + 1} de ${_juegos.length}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Tinta.secundario,
                ),
              ),
            ),
          campo(
            'producto',
            'Producto (p. ej. 10 Oq)',
            c.producto,
            estilo: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: campo('partida', 'Partida', c.partida)),
              const SizedBox(width: 10),
              Expanded(child: campo('fecha', 'Fecha', c.fecha)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: campo('cliente', 'Cliente', c.cliente)),
              const SizedBox(width: 10),
              Expanded(
                child: campo(
                  'total',
                  'Total m²',
                  c.total,
                  teclado: const TextInputType.numberWithOptions(decimal: true),
                  fondo: opcTotal != null ? Tinta.ambar : null,
                  estilo: _numeros,
                  alCambiar: (t) =>
                      setState(() => j.totalImpreso = _leerDecimal(t)),
                ),
              ),
            ],
          ),
          if (opcTotal != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'La suma de las filas da '
                      '${textoValor(opcTotal.first)} m²',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Tinta.secundario,
                      ),
                    ),
                  ),
                  TextButton(
                    key: Key('t$i-usar-suma'),
                    onPressed: () => setState(() {
                      j.totalImpreso = opcTotal.first.toDouble();
                      c.total.text = textoValor(opcTotal.first);
                    }),
                    child: const Text('Usar'),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 18),
          if (j.filas.isNotEmpty) const _Columnas(),
          for (final f in j.filas)
            _FilaRevisar(
              fila: f,
              dudas: dudasFila(f, ocr: _ocr[f.id], hermanas: j.filas),
              alTocar: (campo, duda) => _tocarCelda(f, campo, duda),
              alQuitar: () => setState(() => j.filas.remove(f)),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: Key('anadir-$i'),
              onPressed: () => _anadirFila(j),
              icon: const Icon(LucideIcons300.plus, size: 20),
              label: const Text('Añadir fila'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _anadirFila(Juego j) async {
    final f = await editarFila(context);
    if (f == null || !mounted) return;
    setState(() => j.filas.add(f));
  }

  // -------------------------------------------------------------- celdas

  Future<void> _tocarCelda(Fila f, Campo c, Duda? d) async {
    num? v;
    var escribir = d == null || d.opciones.isEmpty;
    if (!escribir) {
      final r = await _elegir(f, c, d);
      if (!mounted) return;
      switch (r) {
        case _Valor(:final valor):
          v = valor;
        case _Escribir():
          escribir = true;
        case _Dejar():
          setState(() => _confirmar(f, c));
          return;
        case null:
          return;
      }
    }
    if (escribir) {
      v = await _escribir(c, _actual(f, c));
      if (!mounted) return;
    }
    if (v == null) return;
    final nuevo = v;
    setState(() {
      switch (c) {
        case Campo.ancho:
          f.ancho = nuevo.toInt();
        case Campo.alto:
          f.alto = nuevo.toInt();
        case Campo.cantidad:
          f.cantidad = nuevo.toInt();
        case Campo.m2:
          f.m2Impreso = nuevo.toDouble();
      }
      _confirmar(f, c);
    });
  }

  /// La persona ha revisado la celda: deja de contar la confianza del OCR.
  void _confirmar(Fila f, Campo c) {
    final o = _ocr[f.id];
    if (o == null || !o.confianza.containsKey(c)) return;
    _ocr[f.id] = FilaOcr(o.caja, {...o.confianza}..remove(c));
  }

  num? _actual(Fila f, Campo c) => switch (c) {
    Campo.ancho => f.ancho,
    Campo.alto => f.alto,
    Campo.cantidad => f.cantidad,
    Campo.m2 => f.m2Impreso,
  };

  Future<_Eleccion?> _elegir(Fila f, Campo c, Duda d) {
    final actual = _actual(f, c);
    // Sin m² que lo compruebe, lo leído puede estar bien.
    final sePuedeDejar = !d.cuadra && f.m2Impreso == null;
    return showModalBottomSheet<_Eleccion>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _nombres[c]!,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              actual == null
                  ? 'No se leyó ningún valor'
                  : 'Leído: ${textoValor(actual)}',
              style: const TextStyle(fontSize: 15, color: Tinta.secundario),
            ),
            const SizedBox(height: 16),
            for (final o in d.opciones)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OutlinedButton(
                  key: Key('opcion-${textoValor(o)}'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(64),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                  ),
                  onPressed: () => Navigator.pop(ctx, _Valor(o)),
                  child: Row(
                    children: [
                      Text(
                        textoValor(o),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          fontFeatures: tabular,
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (d.cuadra || c == Campo.m2)
                        Expanded(
                          child: Text(
                            d.cuadra ? 'cuadra con los m²' : 'calculado',
                            textAlign: TextAlign.end,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                              color: Tinta.secundario,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  key: const Key('escribir-otro'),
                  onPressed: () => Navigator.pop(ctx, const _Escribir()),
                  icon: const Icon(LucideIcons300.pencil, size: 18),
                  label: const Text('Escribir otro'),
                ),
                if (sePuedeDejar && actual != null)
                  TextButton(
                    key: const Key('dejar'),
                    onPressed: () => Navigator.pop(ctx, const _Dejar()),
                    child: Text('Dejar ${textoValor(actual)}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<num?> _escribir(Campo c, num? actual) {
    final decimal = c == Campo.m2;
    final texto = actual == null ? '' : textoValor(actual);
    final ctl = TextEditingController(text: texto)
      ..selection = TextSelection(baseOffset: 0, extentOffset: texto.length);
    num? valor() {
      final t = ctl.text.trim();
      if (decimal) {
        final d = _leerDecimal(t);
        return d != null && d > 0 ? d : null;
      }
      final n = int.tryParse(t);
      if (n == null) return null;
      if (c == Campo.cantidad ? n < 0 : n <= 0) return null;
      return n;
    }

    return showDialog<num>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_nombres[c]!),
        content: TextField(
          key: const Key('valor'),
          controller: ctl,
          autofocus: true,
          keyboardType: decimal
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.number,
          inputFormatters: [
            decimal
                ? FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
                : FilteringTextInputFormatter.digitsOnly,
          ],
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w500,
            fontFeatures: tabular,
          ),
          onSubmitted: (_) {
            final v = valor();
            if (v != null) Navigator.pop(ctx, v);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('valor-ok'),
            onPressed: () {
              final v = valor();
              if (v != null) Navigator.pop(ctx, v);
            },
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- guardar

  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    final indices = _aGuardar;
    if (indices.isEmpty) {
      aviso(context, 'Añade al menos una fila.');
      return;
    }
    final dudas = contarDudas([for (final i in indices) _juegos[i]], _ocr);
    if (dudas > 0) {
      final seguir = await confirmar(
        context,
        titulo: 'Quedan datos dudosos',
        mensaje: dudas == 1
            ? 'Hay 1 dato en ámbar sin revisar. ¿Guardar igualmente?'
            : 'Hay $dudas datos en ámbar sin revisar. ¿Guardar igualmente?',
        si: 'Guardar igualmente',
      );
      if (!seguir || !mounted) return;
    }
    final ahora = DateTime.now();
    final ids = <String>[];
    for (var k = 0; k < indices.length; k++) {
      final i = indices[k];
      final c = _cab[i];
      final j = _juegos[i]
        ..nombre = c.producto.text.trim()
        ..totalImpreso = _leerDecimal(c.total.text);
      // La primera tabla de la hoja queda como la más reciente.
      final p = Partida(
        cliente: c.cliente.text.trim(),
        partida: c.partida.text.trim(),
        fecha: c.fecha.text.trim(),
        juegos: [j],
        creada: ahora.subtract(Duration(microseconds: k)),
      );
      widget.store.upsert(p);
      ids.add(p.id);
    }
    setState(() => _guardado = true);
    final alGuardar = widget.alGuardar;
    if (alGuardar != null) {
      alGuardar(ids);
    } else {
      Navigator.pop(context);
    }
  }
}

sealed class _Eleccion {
  const _Eleccion();
}

class _Valor extends _Eleccion {
  const _Valor(this.valor);
  final num valor;
}

class _Escribir extends _Eleccion {
  const _Escribir();
}

class _Dejar extends _Eleccion {
  const _Dejar();
}

/// Recuadro del resumen.
class _Bloque extends StatelessWidget {
  const _Bloque({
    required this.color,
    required this.icono,
    required this.titulo,
    this.texto,
    this.colorIcono = Tinta.texto,
  });

  final Color color;
  final IconData icono;
  final Color colorIcono;
  final String titulo;
  final String? texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 22, color: colorIcono),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (texto != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      texto!,
                      style: TextStyle(
                        fontSize: 14,
                        color: color == Tinta.ambar
                            ? Tinta.texto
                            : Tinta.secundario,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Títulos de las columnas de las filas.
class _Columnas extends StatelessWidget {
  const _Columnas();

  @override
  Widget build(BuildContext context) {
    const s = TextStyle(fontSize: 13, color: Tinta.secundario);
    return const Padding(
      padding: EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(flex: 5, child: Text('Ancho', style: s)),
          SizedBox(width: 16),
          Expanded(flex: 5, child: Text('Alto', style: s)),
          SizedBox(width: 12),
          Expanded(flex: 4, child: Text('Cant.', style: s)),
          SizedBox(width: 12),
          Expanded(flex: 6, child: Text('m²', style: s)),
          SizedBox(width: 40),
        ],
      ),
    );
  }
}

class _FilaRevisar extends StatelessWidget {
  const _FilaRevisar({
    required this.fila,
    required this.dudas,
    required this.alTocar,
    required this.alQuitar,
  });

  final Fila fila;
  final Map<Campo, Duda> dudas;
  final void Function(Campo, Duda?) alTocar;
  final VoidCallback alQuitar;

  @override
  Widget build(BuildContext context) {
    Widget celda(Campo c, String texto, {bool apagado = false}) => _Celda(
      clave: Key('celda-${fila.id}-${c.name}'),
      texto: texto,
      dudosa: dudas.containsKey(c),
      apagado: apagado,
      alTocar: () => alTocar(c, dudas[c]),
    );
    const sep = TextStyle(fontSize: 15, color: Tinta.secundario);
    final m2 = fila.m2Impreso;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(flex: 5, child: celda(Campo.ancho, '${fila.ancho}')),
          const SizedBox(
            width: 16,
            child: Center(child: Text('×', style: sep)),
          ),
          Expanded(flex: 5, child: celda(Campo.alto, '${fila.alto}')),
          const SizedBox(
            width: 12,
            child: Center(child: Text('·', style: sep)),
          ),
          Expanded(flex: 4, child: celda(Campo.cantidad, '${fila.cantidad}')),
          const SizedBox(
            width: 12,
            child: Center(child: Text('·', style: sep)),
          ),
          Expanded(
            flex: 6,
            child: celda(
              Campo.m2,
              m2 == null ? '—' : fmt2(m2),
              apagado: m2 == null,
            ),
          ),
          SizedBox(
            width: 40,
            child: IconButton(
              key: Key('quitar-${fila.id}'),
              tooltip: 'Quitar fila',
              padding: EdgeInsets.zero,
              icon: const Icon(
                LucideIcons300.x,
                size: 18,
                color: Tinta.secundario,
              ),
              onPressed: alQuitar,
            ),
          ),
        ],
      ),
    );
  }
}

class _Celda extends StatelessWidget {
  const _Celda({
    required this.clave,
    required this.texto,
    required this.dudosa,
    required this.alTocar,
    this.apagado = false,
  });

  /// Va en el [Material] para poder comprobar su color.
  final Key clave;
  final String texto;
  final bool dudosa;
  final bool apagado;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: clave,
      color: dudosa ? Tinta.ambar : Tinta.superficie,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: alTocar,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  texto,
                  style: _numeros.copyWith(
                    color: apagado ? Tinta.secundario : Tinta.texto,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
