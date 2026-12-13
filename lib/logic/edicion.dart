import '../models/partida.dart';

/// Lo necesario para deshacer el borrado de una fila.
class FilaQuitada {
  FilaQuitada(this.fila, this.indice, this.conteo);
  final Fila fila;
  final int indice;
  final int? conteo;
}

/// Quita la fila (y su conteo) de la tabla. null si no está.
FilaQuitada? quitarFila(Partida p, String filaId) {
  if (p.juegos.isEmpty) return null;
  final filas = p.juegos.first.filas;
  final i = filas.indexWhere((f) => f.id == filaId);
  if (i < 0) return null;
  final f = filas.removeAt(i);
  return FilaQuitada(f, i, p.conteos.remove(filaId));
}

/// Devuelve la fila a su sitio con su conteo, sin tocar las demás.
void reponerFila(Partida p, FilaQuitada q) {
  if (p.juegos.isEmpty) p.juegos.add(Juego(nombre: ''));
  final filas = p.juegos.first.filas;
  if (filas.any((f) => f.id == q.fila.id)) return;
  filas.insert(q.indice.clamp(0, filas.length), q.fila);
  if (q.conteo != null) p.conteos[q.fila.id] = q.conteo!;
}
