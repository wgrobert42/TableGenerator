import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:material_ui/material_ui.dart';

import 'tema.dart';

/// Abre la cámara ya inicializada (se inyecta para poder probar sin cámara).
typedef AbrirCamara = Future<CameraController> Function();

/// La cámara trasera con buena resolución para leer la hoja, sin audio.
Future<CameraController> abrirCamaraTrasera() async {
  final camaras = await availableCameras();
  if (camaras.isEmpty) {
    throw CameraException('NoCamera', 'El teléfono no tiene cámara.');
  }
  final trasera = camaras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => camaras.first);
  final c = CameraController(trasera, ResolutionPreset.ultraHigh,
      enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
  try {
    await c.initialize();
  } catch (_) {
    await c.dispose();
    rethrow;
  }
  return c;
}

const _permisos = {
  'CameraAccessDenied',
  'CameraAccessDeniedWithoutPrompt',
  'CameraAccessRestricted',
  'cameraPermission',
};

/// Cámara a pantalla completa con esquinas menta para encuadrar la hoja.
/// Devuelve con [Navigator.pop] la ruta de la foto (o null).
class CapturaScreen extends StatefulWidget {
  const CapturaScreen({super.key, required this.abrir, required this.galeria});

  final AbrirCamara abrir;

  /// Elige una foto de la galería (null si se cancela).
  final Future<String?> Function() galeria;

  @override
  State<CapturaScreen> createState() => _CapturaScreenState();
}

class _CapturaScreenState extends State<CapturaScreen>
    with WidgetsBindingObserver {
  CameraController? _c;
  String? _error;
  bool _flash = false;
  bool _ocupado = false;

  /// Hay una apertura en marcha (p. ej. esperando el permiso de Android).
  bool _abriendo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _abrir();
  }

  Future<void> _abrir() async {
    if (_abriendo) return;
    _abriendo = true;
    try {
      final c = await widget.abrir();
      if (!mounted || _c != null) {
        await c.dispose();
        return;
      }
      setState(() {
        _c = c;
        _error = null;
        _flash = false;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() => _error = _permisos.contains(e.code)
          ? 'La app no tiene permiso para usar la cámara. Puedes elegir '
              'una foto de la galería o dar el permiso en los ajustes del '
              'teléfono.'
          : 'No se pudo abrir la cámara. Puedes elegir una foto de la '
              'galería.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error =
          'No se pudo abrir la cámara. Puedes elegir una foto de la galería.');
    } finally {
      _abriendo = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // La cámara se suelta al salir de la app y se vuelve a abrir al volver.
    final c = _c;
    if (state == AppLifecycleState.inactive && c != null) {
      _c = null;
      c.dispose();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed &&
        _c == null &&
        _error == null) {
      _abrir(); // no hace nada si ya se está abriendo
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c?.dispose();
    super.dispose();
  }

  Future<void> _disparar() async {
    final c = _c;
    if (c == null || _ocupado || c.value.isTakingPicture) return;
    setState(() => _ocupado = true);
    try {
      HapticFeedback.lightImpact();
      final foto = await c.takePicture();
      if (_flash) await c.setFlashMode(FlashMode.off);
      if (mounted) Navigator.pop(context, foto.path);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() => _ocupado = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('No se pudo hacer la foto: ${e.description ?? e.code}')));
    }
  }

  Future<void> _cambiarFlash() async {
    final c = _c;
    if (c == null) return;
    final nuevo = !_flash;
    try {
      await c.setFlashMode(nuevo ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _flash = nuevo);
    } on CameraException {
      // Sin linterna: se queda apagado.
    }
  }

  Future<void> _galeria() async {
    final ruta = await widget.galeria();
    if (ruta != null && mounted) Navigator.pop(context, ruta);
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Tinta.texto,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (c != null && c.value.isInitialized) _Vista(c),
            if (_error == null) const _Esquinas(),
            SafeArea(
              child: Column(
                children: [
                  _barraArriba(),
                  Expanded(
                    child: _error == null
                        ? const SizedBox.shrink()
                        : _sinCamara(_error!),
                  ),
                  if (_error == null) _barraAbajo(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _barraArriba() => Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
        child: Row(children: [
          IconButton(
            key: const Key('cerrar'),
            tooltip: 'Cerrar',
            color: Tinta.fondo,
            iconSize: 26,
            icon: const Icon(LucideIcons300.x),
            onPressed: () => Navigator.pop(context),
          ),
          const Spacer(),
          if (_error == null)
            IconButton(
              key: const Key('flash'),
              tooltip: _flash ? 'Apagar luz' : 'Encender luz',
              color: _flash ? Tinta.menta : Tinta.fondo,
              iconSize: 26,
              icon: Icon(_flash ? LucideIcons300.zap : LucideIcons300.zapOff),
              onPressed: _cambiarFlash,
            ),
        ]),
      );

  Widget _barraAbajo() => Padding(
        padding: const EdgeInsets.fromLTRB(32, 12, 32, 28),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _BotonRedondo(
              clave: const Key('galeria'),
              tooltip: 'Elegir de la galería',
              icono: LucideIcons300.image,
              onTap: _galeria,
            ),
            Semantics(
              button: true,
              label: 'Hacer foto',
              child: GestureDetector(
                key: const Key('disparar'),
                onTap: _disparar,
                child: Container(
                  width: 80,
                  height: 80,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Tinta.fondo, width: 4),
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _ocupado ? Tinta.secundario : Tinta.fondo,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 52),
          ],
        ),
      );

  Widget _sinCamara(String mensaje) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons300.cameraOff,
                  size: 48, color: Tinta.fondo),
              const SizedBox(height: 20),
              Text(mensaje,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Tinta.fondo, fontSize: 17, height: 1.35)),
              const SizedBox(height: 28),
              FilledButton.icon(
                key: const Key('galeria'),
                style: FilledButton.styleFrom(
                    backgroundColor: Tinta.fondo,
                    foregroundColor: Tinta.texto,
                    padding: const EdgeInsets.symmetric(horizontal: 24)),
                onPressed: _galeria,
                icon: const Icon(LucideIcons300.image, size: 20),
                label: const Text('Elegir de la galería'),
              ),
            ],
          ),
        ),
      );
}

/// La imagen de la cámara llenando la pantalla (recortada, sin deformar).
class _Vista extends StatelessWidget {
  const _Vista(this.c);
  final CameraController c;

  @override
  Widget build(BuildContext context) {
    final ar = c.value.previewSize == null ? 3 / 4 : 1 / c.value.aspectRatio;
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(width: 300, height: 300 / ar, child: CameraPreview(c)),
      ),
    );
  }
}

class _BotonRedondo extends StatelessWidget {
  const _BotonRedondo(
      {required this.clave,
      required this.tooltip,
      required this.icono,
      required this.onTap});

  final Key clave;
  final String tooltip;
  final IconData icono;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: Tinta.texto.withValues(alpha: 0.45),
          shape: const CircleBorder(
              side: BorderSide(color: Color(0x66FFFFFF))),
          child: InkWell(
            key: clave,
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 52,
              height: 52,
              child: Icon(icono, color: Tinta.fondo, size: 24),
            ),
          ),
        ),
      );
}

/// Cuatro esquinas menta que encuadran una hoja vertical.
class _Esquinas extends StatelessWidget {
  const _Esquinas();

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(painter: _PintorEsquinas(), child: const _Texto()),
      );
}

/// Rectángulo de la hoja en una pantalla de [size].
Rect marcoHoja(Size size) {
  const arriba = 96.0, abajo = 170.0;
  final alto = size.height - arriba - abajo;
  var w = size.width * 0.8;
  var h = w * 1.414; // A4 vertical
  if (h > alto) {
    h = alto;
    w = h / 1.414;
  }
  final top = arriba + (alto - h) / 2;
  return Rect.fromLTWH((size.width - w) / 2, top, w, h);
}

class _Texto extends StatelessWidget {
  const _Texto();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final r = marcoHoja(c.biggest);
          return Stack(children: [
            Positioned(
              left: 0,
              right: 0,
              top: r.top - 30,
              child: const Text('Encuadra la hoja',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Tinta.fondo,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      shadows: [Shadow(blurRadius: 6)])),
            ),
          ]);
        },
      );
}

class _PintorEsquinas extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = marcoHoja(size);
    final l = r.shortestSide * 0.16;
    final p = Paint()
      ..color = Tinta.menta
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const rad = 14.0;
    Path esquina(Offset o, double dx, double dy) => Path()
      ..moveTo(o.dx, o.dy + dy * l)
      ..lineTo(o.dx, o.dy + dy * rad)
      ..quadraticBezierTo(o.dx, o.dy, o.dx + dx * rad, o.dy)
      ..lineTo(o.dx + dx * l, o.dy);
    canvas
      ..drawPath(esquina(r.topLeft, 1, 1), p)
      ..drawPath(esquina(r.topRight, -1, 1), p)
      ..drawPath(esquina(r.bottomLeft, 1, -1), p)
      ..drawPath(esquina(r.bottomRight, -1, -1), p);
  }

  @override
  bool shouldRepaint(_PintorEsquinas old) => false;
}
