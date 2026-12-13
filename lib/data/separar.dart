import '../models/partida.dart';

/// Cada tabla de la hoja va por separado: una partida con varios juegos se
/// convierte en una partida por juego. La primera conserva su id; las demás
/// usan `"<id>~<id del juego>"`, así separar o importar otra vez no duplica.
/// Los conteos se reparten según la fila a la que pertenecen.
List<Partida> separarJuegos(List<Partida> ps) => [
      for (final p in ps)
        if (p.juegos.length <= 1) p else ..._separar(p),
    ];

List<Partida> _separar(Partida p) => [
      for (var k = 0; k < p.juegos.length; k++)
        Partida(
          id: k == 0 ? p.id : '${p.id}~${p.juegos[k].id}',
          cliente: p.cliente,
          partida: p.partida,
          fecha: p.fecha,
          juegos: [p.juegos[k].copy()],
          conteos: {
            for (final f in p.juegos[k].filas)
              if (p.conteos.containsKey(f.id)) f.id: p.conteos[f.id]!,
          },
          // Un poco antes cada una, para que salgan en el orden de la hoja.
          creada: p.creada.subtract(Duration(microseconds: k)),
        ),
    ];
