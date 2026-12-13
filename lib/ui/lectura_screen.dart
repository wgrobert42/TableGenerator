import 'dart:async';
import 'dart:io';
import 'dart:math' show Rectangle;

import 'package:flutter/foundation.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/calc.dart';
import '../models/partida.dart';
import '../ocr/scanner.dart';
import 'common.dart';
import 'revisar_screen.dart';
import 'tema.dart';

/// Lo que devuelve [LecturaScreen] cuando no pasa a Revisar.
enum FinLectura { repetir }

/// Tiempo que la banda pasa en cada fila.
const pasoFila = Duration(milliseconds: 250);

/// La foto arriba con una banda menta que recorre las filas leídas y la
/// tabla apareciendo debajo fila a fila; al terminar pasa a Revisar.
class LecturaScreen extends StatefulWidget {
  const LecturaScreen({
    super.key,
    required this.store,
    required this.leer,
    this.foto,
    this.mensaje,
    this.alGuardar,
  });

  final PartidaStore store;

  /// Lee la foto (se llama una vez, al abrir la pantalla).
  final Future<ResultadoEscaneo> Function() leer;

  /// Foto original, para enseñarla mientras se lee.
  final String? foto;

  /// Qué está haciendo la lectura ahora mismo.
  final ValueListenable<String>? mensaje;

  /// Se pasa a [RevisarScreen].
  final void Function(List<String> ids)? alGuardar;

  @override
  State<LecturaScreen> createState() => _LecturaScreenState();
}

class _LecturaScreenState extends State<LecturaScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _barrido = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat(reverse: true);
  ResultadoEscaneo? _r;
  String? _error;
  int _mostradas = 0;
  Timer? _timer;
  Size? _tamFoto;
  ImageStream? _stream;
  ImageStreamListener? _oyente;

  List<Fila> get _filas => [for (final j in _r!.hoja.juegos) ...j.filas];

  String? get _foto => _r?.fotoPath ?? widget.foto;

  @override
  void initState() {
    super.initState();
    _medirFoto(widget.foto);
    widget.leer().then(_leido, onError: (Object e) {
      if (!mounted) return;
      _barrido.stop();
      setState(() => _error = e is FormatException
          ? 'No se pudo leer la foto: el archivo no es una imagen válida.'
          : 'No se pudo leer la foto. Inténtalo de nuevo.');
    });
  }

  void _leido(ResultadoEscaneo r) {
    if (!mounted) return;
    _barrido.stop();
    setState(() => _r = r);
    if (r.fotoPath != widget.foto) _medirFoto(r.fotoPath);
    if (_filas.isEmpty) return;
    _timer = Timer.periodic(pasoFila, (t) {
      if (!mounted) return t.cancel();
      setState(() => _mostradas++);
      if (_mostradas >= _filas.length) {
        t.cancel();
        _timer = Timer(const Duration(milliseconds: 500), _aRevisar);
      }
    });
  }

  /// Tamaño real de la foto para colocar la banda sobre cada fila.
  void _medirFoto(String? path) {
    if (_oyente != null) _stream?.removeListener(_oyente!);
    _stream = null;
    if (path == null) return;
    final stream = FileImage(File(path)).resolve(ImageConfiguration.empty);
    final oyente = ImageStreamListener((info, _) {
      if (!mounted) return;
      setState(() => _tamFoto = Size(
          info.image.width.toDouble(), info.image.height.toDouble()));
    }, onError: (_, _) {});
    stream.addListener(oyente);
    _stream = stream;
    _oyente = oyente;
  }

  void _aRevisar({bool aMano = false}) {
    if (!mounted) return;
    final h = _r?.hoja;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => RevisarScreen(
          store: widget.store,
          juegos: aMano || h == null ? [Juego(nombre: '')] : h.juegos,
          cliente: h?.cliente ?? '',
          partida: h?.partida ?? '',
          fecha: h?.fecha ?? '',
          fotoPath: _foto,
          ocr: aMano || h == null ? const {} : h.ocr,
          notas: aMano ? const [] : _r?.notas ?? const [],
          alGuardar: widget.alGuardar,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _barrido.dispose();
    if (_oyente != null) _stream?.removeListener(_oyente!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sinTabla = _r != null && _filas.isEmpty;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lectura'),
        leading: IconButton(
          tooltip: 'Cerrar',
          icon: const Icon(LucideIcons300.x),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: _FotoConBanda(
              path: _foto,
              tamFoto: _tamFoto,
              barrido: _r == null && _error == null ? _barrido : null,
              fila: _r == null || _mostradas == 0 || _filas.isEmpty
                  ? null
                  : _r!.hoja.ocr[_filas[_mostradas - 1].id]?.caja,
            ),
          ),
          Expanded(
            child: _error != null
                ? _Fallo(
                    titulo: _error!,
                    texto: 'Comprueba que la hoja se ve entera y con luz.',
                    alRepetir: _repetir,
                    alCrear: () => _aRevisar(aMano: true))
                : sinTabla
                    ? _Fallo(
                        titulo: 'No se encontró ninguna tabla',
                        texto: 'Haz la foto de frente, con la hoja entera '
                            'y con buena luz, o escribe la tabla a mano.',
                        alRepetir: _repetir,
                        alCrear: () => _aRevisar(aMano: true))
                    : _r == null
                        ? _Leyendo(mensaje: widget.mensaje)
                        : _Filas(juegos: _r!.hoja.juegos, mostradas: _mostradas),
          ),
        ],
      ),
    );
  }

  void _repetir() => Navigator.pop(context, FinLectura.repetir);
}

class _FotoConBanda extends StatelessWidget {
  const _FotoConBanda(
      {required this.path, this.tamFoto, this.barrido, this.fila});

  final String? path;
  final Size? tamFoto;

  /// Mientras se lee: la banda va de arriba abajo.
  final Animation<double>? barrido;

  /// Fila que se está enseñando (coordenadas de la foto).
  final Rectangle<double>? fila;

  @override
  Widget build(BuildContext context) {
    final alto = MediaQuery.sizeOf(context).height * 0.38;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: alto,
        color: Tinta.superficie,
        child: LayoutBuilder(builder: (context, c) {
          final caja = c.biggest;
          // Dónde queda la foto dentro de la caja (BoxFit.contain).
          var foto = Offset.zero & caja;
          final t = tamFoto;
          if (t != null && t.width > 0 && t.height > 0) {
            final s = [caja.width / t.width, caja.height / t.height]
                .reduce((a, b) => a < b ? a : b);
            final w = t.width * s, h = t.height * s;
            foto = Rect.fromLTWH(
                (caja.width - w) / 2, (caja.height - h) / 2, w, h);
          }
          Widget banda(double top, double h) => Positioned(
                left: foto.left,
                width: foto.width,
                top: top,
                height: h,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Tinta.menta.withValues(alpha: 0.28),
                      border: const Border.symmetric(
                          horizontal:
                              BorderSide(color: Tinta.menta, width: 2)),
                    ),
                  ),
                ),
              );
          return Stack(children: [
            if (path != null)
              Positioned.fill(
                child: Image.file(File(path!),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox.shrink()),
              )
            else
              const Center(
                  child: Icon(LucideIcons300.scanLine,
                      size: 48, color: Tinta.secundario)),
            if (barrido != null)
              AnimatedBuilder(
                animation: barrido!,
                builder: (_, _) => Stack(children: [
                  banda(foto.top + barrido!.value * (foto.height - 36), 36),
                ]),
              ),
            if (barrido == null && fila != null && t != null)
              () {
                final s = foto.width / t.width;
                final top = foto.top + fila!.top * s;
                final h = (fila!.height * s).clamp(10.0, foto.height);
                return AnimatedPositioned(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  left: foto.left,
                  width: foto.width,
                  top: top - 4,
                  height: h + 8,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Tinta.menta.withValues(alpha: 0.28),
                        border: const Border.symmetric(
                            horizontal:
                                BorderSide(color: Tinta.menta, width: 2)),
                      ),
                    ),
                  ),
                );
              }(),
          ]);
        }),
      ),
    );
  }
}

class _Leyendo extends StatelessWidget {
  const _Leyendo({this.mensaje});
  final ValueListenable<String>? mensaje;

  @override
  Widget build(BuildContext context) {
    Widget texto(String t) => Text(t,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, color: Tinta.secundario));
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(children: [
        const Text('Leyendo la hoja…',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        if (mensaje != null)
          ValueListenableBuilder<String>(
              valueListenable: mensaje!, builder: (_, t, _) => texto(t)),
      ]),
    );
  }
}

/// Las filas leídas hasta ahora; la lista sigue a la última.
class _Filas extends StatefulWidget {
  const _Filas({required this.juegos, required this.mostradas});
  final List<Juego> juegos;
  final int mostradas;

  @override
  State<_Filas> createState() => _FilasState();
}

class _FilasState extends State<_Filas> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(_Filas old) {
    super.didUpdateWidget(old);
    if (widget.mostradas == old.mostradas) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(_scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final juegos = widget.juegos, mostradas = widget.mostradas;
    final hijos = <Widget>[];
    var n = 0;
    for (final j in juegos) {
      for (var i = 0; i < j.filas.length; i++) {
        if (n >= mostradas) break;
        final f = j.filas[i];
        if (i == 0) {
          hijos.add(Padding(
            padding: EdgeInsets.only(top: hijos.isEmpty ? 0 : 16, bottom: 6),
            child: Text(j.nombre.isEmpty ? 'Tabla' : j.nombre,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w600)),
          ));
        }
        hijos.add(_FilaLeida(key: Key('leida-${f.id}'), fila: f));
        n++;
      }
    }
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos),
    );
  }
}

class _FilaLeida extends StatelessWidget {
  const _FilaLeida({super.key, required this.fila});
  final Fila fila;

  @override
  Widget build(BuildContext context) {
    final m2 = fila.m2Impreso;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 200),
      builder: (_, v, child) => Opacity(
          opacity: v,
          child: Transform.translate(
              offset: Offset(0, 8 * (1 - v)), child: child)),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Tinta.linea))),
        child: Row(children: [
          Expanded(
            child: Text('${fila.ancho} × ${fila.alto}',
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                    fontFeatures: tabular)),
          ),
          Text('${fila.cantidad} uds',
              style: const TextStyle(fontSize: 16, fontFeatures: tabular)),
          SizedBox(
            width: 84,
            child: Text(m2 == null ? '' : '${fmt2(m2)} m²',
                textAlign: TextAlign.end,
                style: const TextStyle(
                    fontSize: 15,
                    color: Tinta.secundario,
                    fontFeatures: tabular)),
          ),
        ]),
      ),
    );
  }
}

class _Fallo extends StatelessWidget {
  const _Fallo(
      {required this.titulo,
      required this.texto,
      required this.alRepetir,
      required this.alCrear});

  final String titulo;
  final String texto;
  final VoidCallback alRepetir;
  final VoidCallback alCrear;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(titulo,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(texto,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: Tinta.secundario)),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: alRepetir,
            icon: const Icon(LucideIcons300.camera, size: 20),
            label: const Text('Repetir foto'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: alCrear,
            icon: const Icon(LucideIcons300.pencil, size: 20),
            label: const Text('Crear a mano'),
          ),
        ],
      ),
    );
  }
}
