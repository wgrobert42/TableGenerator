import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:partidas/data/store.dart';
import 'package:partidas/models/partida.dart';

import 'fixtures_data.dart';

Partida p(String id, DateTime creada) => Partida(
    id: id,
    cliente: 'C$id',
    partida: '1 Partiya',
    fecha: '',
    juegos: [greey()],
    creada: creada);

void main() {
  late Directory dir;
  late File file;
  final abiertos = <PartidaStore>[];

  Future<PartidaStore> abrir(File f) async {
    final s = PartidaStore(f);
    abiertos.add(s);
    await s.load();
    return s;
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('store_test');
    file = File('${dir.path}/partidas.json');
  });
  tearDown(() async {
    for (final s in abiertos) {
      await s.flush();
    }
    abiertos.clear();
    dir.deleteSync(recursive: true);
  });

  test('archivo inexistente → lista vacía', () async {
    final s = await abrir(file);
    expect(s.partidas, isEmpty);
  });

  test('guarda y recarga, ordenado por creada descendente', () async {
    final s = await abrir(file);
    s.upsert(p('a', DateTime(2026, 11, 20)));
    s.upsert(p('b', DateTime(2026, 12, 11)));
    await s.flush();
    final s2 = await abrir(file);
    expect(s2.partidas.map((e) => e.id), ['b', 'a']);
  });

  test('upsert reemplaza por id, delete elimina', () async {
    final s = await abrir(file);
    s.upsert(p('a', DateTime(2026)));
    s.upsert(p('a', DateTime(2026))..cliente = 'Nuevo');
    expect(s.partidas.single.cliente, 'Nuevo');
    s.delete('a');
    expect(s.partidas, isEmpty);
  });

  test('setConteo no baja de 0 y resetConteos pone todo a cero', () async {
    final s = await abrir(file);
    final x = p('a', DateTime(2026));
    s.upsert(x);
    final fid = x.juegos.first.filas.first.id;
    s.setConteo('a', fid, 5);
    expect(s.byId('a')!.conteos[fid], 5);
    s.setConteo('a', fid, -3);
    expect(s.byId('a')!.conteos[fid], 0);
    s.setConteo('a', fid, 7);
    s.resetConteos('a');
    expect(s.byId('a')!.conteos, isEmpty);
  });

  test('exportar e importar en otro almacén fusiona por id', () async {
    final s = await abrir(file);
    s.upsert(p('a', DateTime(2026, 1)));
    s.upsert(p('b', DateTime(2026, 2)));
    final json = s.exportJson();

    final otro = await abrir(File('${dir.path}/otro.json'));
    otro.upsert(p('c', DateTime(2026, 3)));
    final n = await otro.importJson(json);
    expect(n, 2);
    expect(otro.partidas.map((e) => e.id), ['c', 'b', 'a']);
  });

  test('importar JSON inválido lanza FormatException y no toca datos', () async {
    final s = await abrir(file);
    s.upsert(p('a', DateTime(2026)));
    await expectLater(s.importJson('esto no es json'), throwsFormatException);
    await expectLater(
        s.importJson(jsonEncode({'otra': 'cosa'})), throwsFormatException);
    expect(s.partidas.single.id, 'a');
  });

  test('archivo principal corrupto → recupera la copia .bak', () async {
    final s = await abrir(file);
    s.upsert(p('a', DateTime(2026)));
    await s.flush();
    s.upsert(p('b', DateTime(2027)));
    await s.flush();
    file.writeAsStringSync('{corrupto');
    final s2 = await abrir(file);
    expect(s2.partidas, isNotEmpty);
    expect(s2.loadWarning, isNotNull);
  });

  Map<String, dynamic> doble() {
    final a = oqP3(), b = seriyP3();
    return Partida(
      id: 'p1',
      cliente: 'Ana',
      partida: '3 Partiya',
      fecha: '11 dic',
      juegos: [a, b],
      conteos: {b.filas[0].id: 2},
      creada: DateTime(2026, 12, 11),
    ).toJson();
  }

  test('al cargar un archivo con 2 juegos guarda 2 tablas', () async {
    file.writeAsStringSync(jsonEncode({'partidas': [doble()]}));
    final s = await abrir(file);
    expect(s.partidas.map((p) => p.juegos.length), [1, 1]);
    expect(s.partidas[1].conteos, {seriyP3().filas[0].id: 2});
    await s.flush();
    final enDisco = jsonDecode(file.readAsStringSync())['partidas'] as List;
    expect(enDisco, hasLength(2));
  });

  test('importar dos veces la misma copia con 2 juegos no duplica', () async {
    final s = await abrir(file);
    final copia = jsonEncode({'app': 'partidas', 'version': 1, 'partidas': [doble()]});
    await s.importJson(copia);
    await s.importJson(copia);
    expect(s.partidas, hasLength(2));
    expect(s.partidas.map((p) => p.id), ['p1', 'p1~${seriyP3().id}']);
  });
}
