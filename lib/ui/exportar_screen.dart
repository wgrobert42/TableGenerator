import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/store.dart';
import '../export/pdf.dart';
import '../export/texto.dart';
import '../export/xlsx.dart';
import '../logic/calc.dart';
import '../logic/etiquetas.dart';
import '../models/partida.dart';
import 'common.dart';
import 'compartir.dart';
import 'tema.dart';

/// Tablas guardadas, exportar cada una y copia de seguridad.
class ExportarScreen extends StatelessWidget {
  const ExportarScreen({
    super.key,
    required this.store,
    required this.compartir,
    required this.alAbrir,
  });

  final PartidaStore store;
  final Compartir compartir;
  final void Function(String id) alAbrir;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final ps = store.partidas;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
              children: [
                const Text('Exportar',
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.5)),
                const SizedBox(height: 4),
                const Text('Tablas guardadas',
                    style: TextStyle(fontSize: 15, color: Tinta.secundario)),
                const SizedBox(height: 20),
                if (ps.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text('Aún no hay tablas.',
                        style: TextStyle(color: Tinta.secundario)),
                  ),
                for (final p in ps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _Tarjeta(
                      p: p,
                      onAbrir: () => alAbrir(p.id),
                      onExportar: () =>
                          mostrarExportar(context, p, compartir),
                      onBorrar: () => _borrar(context, p),
                    ),
                  ),
                const SizedBox(height: 28),
                const Text('Copia de seguridad',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                const Text(
                    'Todas las tablas en un archivo, para guardarlas o pasarlas '
                    'a otro móvil.',
                    style: TextStyle(fontSize: 14, color: Tinta.secundario)),
                const SizedBox(height: 14),
                _BotonCopia(
                    icono: LucideIcons300.download,
                    texto: 'Guardar copia',
                    onTap: () => _guardarCopia(context)),
                _BotonCopia(
                    icono: LucideIcons300.share2,
                    texto: 'Compartir copia',
                    onTap: () => _compartirCopia(context)),
                _BotonCopia(
                    icono: LucideIcons300.upload,
                    texto: 'Importar copia',
                    onTap: () => _importar(context)),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<bool> _borrar(BuildContext context, Partida p) async {
    final ok = await confirmar(context,
        titulo: 'Borrar tabla',
        mensaje: '«${nombreProducto(p)}» se borrará del teléfono.',
        si: 'Sí, borrar',
        peligro: true);
    if (ok) store.delete(p.id);
    return ok;
  }

  String get _nombreCopia {
    final d = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'partidas-${d.year}-${two(d.month)}-${two(d.day)}.json';
  }

  Uint8List get _copia => Uint8List.fromList(utf8.encode(store.exportJson()));

  Future<void> _guardarCopia(BuildContext context) async {
    try {
      final ok =
          await compartir.guardar(_nombreCopia, _copia, 'application/json');
      if (ok && context.mounted) aviso(context, 'Copia guardada.');
    } catch (e) {
      if (context.mounted) aviso(context, 'No se pudo guardar la copia: $e');
    }
  }

  Future<void> _compartirCopia(BuildContext context) async {
    try {
      await compartir.archivo(_nombreCopia, _copia, 'application/json');
    } catch (e) {
      if (context.mounted) aviso(context, 'No se pudo compartir: $e');
    }
  }

  Future<void> _importar(BuildContext context) async {
    try {
      final texto = await compartir.leerCopia();
      if (texto == null || !context.mounted) return;
      final ok = await confirmar(context,
          titulo: 'Importar copia',
          mensaje: 'Se añadirán las tablas de la copia. Las que ya tengas '
              'con el mismo origen se cambiarán por la versión de la copia.',
          si: 'Importar');
      if (!ok) return;
      final n = await store.importJson(texto);
      if (context.mounted) aviso(context, 'Importadas $n tablas.');
    } on FormatException {
      if (context.mounted) {
        aviso(context, 'Ese archivo no es una copia válida de Partidas.');
      }
    } catch (e) {
      if (context.mounted) aviso(context, 'No se pudo importar: $e');
    }
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(
      {required this.p,
      required this.onAbrir,
      required this.onExportar,
      required this.onBorrar});

  final Partida p;
  final VoidCallback onAbrir;
  final VoidCallback onExportar;
  final Future<bool> Function() onBorrar;

  @override
  Widget build(BuildContext context) {
    final s = statsPartida(p);
    final sub = subtituloTabla(p);
    return Dismissible(
      key: Key('tarjeta-${p.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => onBorrar(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
            color: Tinta.rojo, borderRadius: BorderRadius.circular(16)),
        child: const Icon(LucideIcons300.trash2, color: Tinta.fondo),
      ),
      child: Material(
        color: Tinta.fondo,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Tinta.linea)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onAbrir,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(nombreProducto(p),
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w600)),
                      if (sub.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(sub,
                              style: const TextStyle(
                                  fontSize: 13, color: Tinta.secundario)),
                        ),
                      const SizedBox(height: 10),
                      Row(children: [
                        Text('${s.hechas} / ${s.total}',
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                fontFeatures: tabular)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: s.total == 0 ? 0 : s.hechas / s.total,
                              minHeight: 4,
                              color: Tinta.menta,
                              backgroundColor: Tinta.superficie,
                            ),
                          ),
                        ),
                      ]),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  key: Key('exportar-${p.id}'),
                  tooltip: 'Exportar',
                  onPressed: onExportar,
                  icon: const Icon(LucideIcons300.share2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BotonCopia extends StatelessWidget {
  const _BotonCopia(
      {required this.icono, required this.texto, required this.onTap});
  final IconData icono;
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: OutlinedButton.icon(
          onPressed: onTap,
          icon: Icon(icono, size: 20),
          label: Text(texto),
          style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
        ),
      );
}

/// Opciones para sacar una tabla: Excel, PDF, WhatsApp y Copiar.
Future<void> mostrarExportar(
    BuildContext context, Partida p, Compartir compartir) async {
  final opcion = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Exportar ${nombreProducto(p)}',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            GridView.count(
              shrinkWrap: true,
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.6,
              physics: const NeverScrollableScrollPhysics(),
              children: const [
                _Opcion('excel', LucideIcons300.fileSpreadsheet, 'Excel'),
                _Opcion('pdf', LucideIcons300.fileText, 'PDF'),
                _Opcion('whatsapp', LucideIcons300.messageCircle, 'WhatsApp'),
                _Opcion('copiar', LucideIcons300.copy, 'Copiar'),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (opcion == null || !context.mounted) return;
  try {
    switch (opcion) {
      case 'excel':
        await compartir.archivo(nombreArchivo(p, 'xlsx'), xlsxTabla(p),
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
      case 'pdf':
        final normal =
            pw.Font.ttf(await rootBundle.load('assets/fonts/Geist-Regular.ttf'));
        final negrita = pw.Font.ttf(
            await rootBundle.load('assets/fonts/Geist-SemiBold.ttf'));
        final bytes = await pdfTabla(p, normal: normal, negrita: negrita);
        await compartir.archivo(
            nombreArchivo(p, 'pdf'), bytes, 'application/pdf');
      case 'whatsapp':
        await compartir.whatsapp(textoTabla(p));
      case 'copiar':
        await compartir.copiar(textoTabla(p));
        if (context.mounted) aviso(context, 'Copiado.');
    }
  } catch (e) {
    if (context.mounted) aviso(context, 'No se pudo exportar: $e');
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion(this.id, this.icono, this.texto);
  final String id;
  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) => Material(
        color: Tinta.superficie,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: Key('opcion-$id'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.pop(context, id),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icono, size: 28),
              const SizedBox(height: 8),
              Text(texto,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      );
}
