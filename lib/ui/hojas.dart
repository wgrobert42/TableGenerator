import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/partida.dart';
import 'tema.dart';

/// Pide un número entre 0 y [max]. null si se cancela.
Future<int?> pedirNumero(BuildContext context,
    {required int max, required int actual, String titulo = '¿Cuántas listas?'}) {
  final c = TextEditingController(text: '$actual')
    ..selection = TextSelection(baseOffset: 0, extentOffset: '$actual'.length);
  int? valor() {
    final n = int.tryParse(c.text.trim());
    return n?.clamp(0, max);
  }

  return showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: TextField(
        key: const Key('numero'),
        controller: c,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
        decoration: InputDecoration(suffixText: 'de $max'),
        onSubmitted: (_) => Navigator.pop(ctx, valor()),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
            key: const Key('numero-ok'),
            onPressed: () => Navigator.pop(ctx, valor()),
            child: const Text('Guardar')),
      ],
    ),
  );
}

Future<T?> _hoja<T>(BuildContext context, Widget Function(BuildContext) b) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            24, 0, 24, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(child: b(ctx)),
      ),
    );

Widget _titulo(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(t,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
    );

Widget _numero(String key, String etiqueta, TextEditingController c,
        {bool autofocus = false}) =>
    TextField(
      key: Key(key),
      controller: c,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: etiqueta),
      style: const TextStyle(fontSize: 18),
    );

/// Añadir (sin [fila]) o cambiar una fila. Devuelve la fila nueva (con el
/// mismo id si se editaba) o null si se cancela o falta algún número.
Future<Fila?> editarFila(BuildContext context, {Fila? fila}) {
  final a = TextEditingController(text: fila == null ? '' : '${fila.ancho}');
  final h = TextEditingController(text: fila == null ? '' : '${fila.alto}');
  final q = TextEditingController(text: fila == null ? '' : '${fila.cantidad}');
  return _hoja<Fila>(context, (ctx) {
    void listo() {
      final va = int.tryParse(a.text), vh = int.tryParse(h.text);
      final vq = int.tryParse(q.text);
      if (va == null || vh == null || vq == null || va <= 0 || vh <= 0) {
        return;
      }
      Navigator.pop(
          ctx,
          Fila(
              id: fila?.id,
              ancho: va,
              alto: vh,
              cantidad: vq,
              m2Impreso: fila?.m2Impreso));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo(fila == null ? 'Añadir fila' : 'Cambiar fila'),
        Row(children: [
          Expanded(child: _numero('fila-ancho', 'Ancho (mm)', a, autofocus: true)),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: Text('×',
                style: TextStyle(fontSize: 20, color: Tinta.secundario)),
          ),
          Expanded(child: _numero('fila-alto', 'Alto (mm)', h)),
        ]),
        const SizedBox(height: 12),
        _numero('fila-cantidad', 'Cantidad', q),
        const SizedBox(height: 20),
        FilledButton(
            key: const Key('fila-ok'),
            onPressed: listo,
            child: Text(fila == null ? 'Añadir' : 'Guardar')),
      ],
    );
  });
}

/// Cambia producto, partida, fecha, cliente y total de la tabla.
/// Devuelve true si se guardó.
Future<bool> editarCabecera(BuildContext context, Partida p) async {
  final j = p.juegos.isEmpty ? null : p.juegos.first;
  final producto = TextEditingController(text: j?.nombre ?? '');
  final partida = TextEditingController(text: p.partida);
  final fecha = TextEditingController(text: p.fecha);
  final cliente = TextEditingController(text: p.cliente);
  final total = TextEditingController(
      text: j?.totalImpreso?.toStringAsFixed(2).replaceAll('.', ',') ?? '');
  Widget campo(String key, String etiqueta, TextEditingController c,
          {TextInputType? teclado}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          key: Key(key),
          controller: c,
          keyboardType: teclado,
          decoration: InputDecoration(labelText: etiqueta),
        ),
      );
  final ok = await _hoja<bool>(
    context,
    (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo('Datos de la tabla'),
        campo('cab-producto', 'Producto (p. ej. 10 Oq)', producto),
        campo('cab-partida', 'Partida', partida),
        campo('cab-fecha', 'Fecha', fecha),
        campo('cab-cliente', 'Cliente', cliente),
        campo('cab-total', 'Total m² de la hoja', total,
            teclado: const TextInputType.numberWithOptions(decimal: true)),
        const SizedBox(height: 8),
        FilledButton(
            key: const Key('cab-ok'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Guardar')),
      ],
    ),
  );
  if (ok != true) return false;
  final juego = j ?? Juego(nombre: '');
  if (j == null) p.juegos.add(juego);
  juego
    ..nombre = producto.text.trim()
    ..totalImpreso =
        double.tryParse(total.text.trim().replaceAll(',', '.'));
  p
    ..partida = partida.text.trim()
    ..fecha = fecha.text.trim()
    ..cliente = cliente.text.trim();
  return true;
}
