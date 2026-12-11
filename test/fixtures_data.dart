import 'package:partidas/models/partida.dart';

/// Datos verificados con los m² de las hojas (encargo del usuario).
Juego juegoDe(String nombre, List<List<num>> filas, {double? total}) => Juego(
      id: 'j-$nombre',
      nombre: nombre,
      totalImpreso: total,
      filas: [
        for (var i = 0; i < filas.length; i++)
          Fila(
            id: 'f-$nombre-$i',
            ancho: filas[i][0].toInt(),
            alto: filas[i][1].toInt(),
            cantidad: filas[i][2].toInt(),
            m2Impreso: filas[i].length > 3 ? filas[i][3].toDouble() : null,
          ),
      ],
    );

Juego greey() => juegoDe('6 Greey', [
      [1031, 1100, 116, 131.56],
      [530, 1172, 38, 23.60],
      [981, 641, 3, 1.89],
      [681, 641, 6, 2.62],
      [1100, 641, 1, 0.71],
      [454, 1095, 2, 0.99],
    ], total: 161.36);

Juego oqP3() => juegoDe('10 Oq', [
      [1125, 1480, 2],
      [1135, 1480, 2],
      [1175, 1480, 8],
      [1215, 1480, 2],
      [1210, 1480, 2],
      [725, 3130, 4],
      [770, 3130, 4],
    ], total: 46.50);

Juego seriyP3() => juegoDe('6 Seriy', [
      [1125, 1700, 2],
      [1135, 1700, 2],
      [1175, 1700, 8],
      [1215, 1700, 2],
      [1210, 1700, 2],
      [725, 3300, 4],
      [770, 3300, 4],
    ], total: 51.64);
