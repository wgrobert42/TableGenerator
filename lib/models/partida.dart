import 'dart:math';

final _rnd = Random();
int _seq = 0;

/// Identificador único corto (tiempo + contador + aleatorio).
String newId() {
  _seq = (_seq + 1) & 0xFFFF;
  return '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '${_seq.toRadixString(36)}${_rnd.nextInt(1 << 20).toRadixString(36)}';
}

double? _toDouble(Object? v) => v == null ? null : (v as num).toDouble();

/// Una medida de cristal: ancho x alto (mm) y cuántas unidades hay que hacer.
class Fila {
  Fila({
    String? id,
    required this.ancho,
    required this.alto,
    required this.cantidad,
    this.m2Impreso,
  }) : id = id ?? newId();

  final String id;
  int ancho;
  int alto;
  int cantidad;

  /// m² que venían impresos en la hoja (para verificar la lectura).
  double? m2Impreso;

  double get m2 => ancho * alto * cantidad / 1e6;

  Fila copy() => Fila(
      id: id,
      ancho: ancho,
      alto: alto,
      cantidad: cantidad,
      m2Impreso: m2Impreso);

  Map<String, dynamic> toJson() => {
        'id': id,
        'ancho': ancho,
        'alto': alto,
        'cantidad': cantidad,
        if (m2Impreso != null) 'm2_impreso': m2Impreso,
      };

  factory Fila.fromJson(Map<String, dynamic> j) => Fila(
        id: j['id'] as String?,
        ancho: (j['ancho'] as num).toInt(),
        alto: (j['alto'] as num).toInt(),
        cantidad: (j['cantidad'] as num).toInt(),
        m2Impreso: _toDouble(j['m2_impreso']),
      );
}

/// Un juego (tabla) de la hoja, p. ej. "10 Oq".
class Juego {
  Juego({
    String? id,
    required this.nombre,
    List<Fila>? filas,
    this.totalImpreso,
  })  : id = id ?? newId(),
        filas = filas ?? [];

  final String id;
  String nombre;
  final List<Fila> filas;
  double? totalImpreso;

  Juego copy() => Juego(
      id: id,
      nombre: nombre,
      filas: [for (final f in filas) f.copy()],
      totalImpreso: totalImpreso);

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'filas': [for (final f in filas) f.toJson()],
        if (totalImpreso != null) 'total_m2_impreso': totalImpreso,
      };

  factory Juego.fromJson(Map<String, dynamic> j) => Juego(
        id: j['id'] as String?,
        nombre: (j['nombre'] as String?) ?? '',
        filas: [
          for (final f in (j['filas'] as List? ?? const []))
            Fila.fromJson(f as Map<String, dynamic>)
        ],
        totalImpreso: _toDouble(j['total_m2_impreso']),
      );
}

/// Una hoja escaneada o creada a mano, con sus contadores.
class Partida {
  Partida({
    String? id,
    required this.cliente,
    required this.partida,
    required this.fecha,
    List<Juego>? juegos,
    Map<String, int>? conteos,
    DateTime? creada,
  })  : id = id ?? newId(),
        juegos = juegos ?? [],
        conteos = conteos ?? {},
        creada = creada ?? DateTime.now();

  factory Partida.nueva() =>
      Partida(cliente: '', partida: '', fecha: '', juegos: []);

  final String id;
  String cliente;
  String partida;
  String fecha;
  final List<Juego> juegos;

  /// Unidades hechas por id de fila.
  final Map<String, int> conteos;
  final DateTime creada;

  /// Nombre para mostrar en listas.
  String get titulo {
    final partes = [cliente, partida].where((s) => s.trim().isNotEmpty);
    if (partes.isNotEmpty) return partes.join(' · ');
    if (juegos.isNotEmpty && juegos.first.nombre.trim().isNotEmpty) {
      return juegos.map((j) => j.nombre).join(' + ');
    }
    return 'Partida sin nombre';
  }

  Partida copy() => Partida(
        id: id,
        cliente: cliente,
        partida: partida,
        fecha: fecha,
        juegos: [for (final j in juegos) j.copy()],
        conteos: Map.of(conteos),
        creada: creada,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'cliente': cliente,
        'partida': partida,
        'fecha': fecha,
        'juegos': [for (final j in juegos) j.toJson()],
        'conteos': conteos,
        'creada': creada.toIso8601String(),
      };

  factory Partida.fromJson(Map<String, dynamic> j) => Partida(
        id: j['id'] as String?,
        cliente: (j['cliente'] as String?) ?? '',
        partida: (j['partida'] as String?) ?? '',
        fecha: (j['fecha'] as String?) ?? '',
        juegos: [
          for (final g in (j['juegos'] as List? ?? const []))
            Juego.fromJson(g as Map<String, dynamic>)
        ],
        conteos: {
          for (final e in ((j['conteos'] as Map?) ?? const {}).entries)
            e.key as String: (e.value as num).toInt()
        },
        creada: DateTime.tryParse((j['creada'] as String?) ?? '') ??
            DateTime.now(),
      );
}
