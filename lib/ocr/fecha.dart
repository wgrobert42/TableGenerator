/// Meses en español para mostrar.
const mesesEs = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun', //
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];

const _mesesRu = [
  'янв', 'фев', 'мар', 'апр', 'май', 'июн', //
  'июл', 'авг', 'сен', 'окт', 'ноя', 'дек',
];

const _mesesOtros = [
  ['jan', 'ene'], ['feb'], ['mar'], ['apr', 'abr'], ['may'], ['jun'], //
  ['jul'], ['aug', 'ago'], ['sep'], ['oct'], ['nov'], ['dec', 'dic'],
];

/// Cómo puede leer el OCR latino cada letra cirílica.
const _parecidos = {
  'а': 'aod',
  'б': '6bo',
  'в': 'b8e',
  'г': 'rtf',
  'д': 'gadq49',
  'е': 'ec',
  'ж': 'xk',
  'з': '3z',
  'и': 'uniw',
  'й': 'uniw',
  'к': 'kxr',
  'л': 'nja',
  'м': 'mw',
  'н': 'hnwk',
  'о': 'o0aq',
  'п': 'nrh',
  'р': 'pr',
  'с': 'ce',
  'т': 'tmr',
  'у': 'yuv',
  'ф': 'opf',
  'х': 'x',
  'ю': 'ou',
  'я': 'ra9sng',
};

final _reFecha = RegExp(r'^\s*(\d{1,2})\s*[.,]\s*([^\s.,\-]{3,})\.?\s*$');
final _reLetra = RegExp(r'[A-Za-zÀ-ÿА-Яа-яЁё]');

/// Lee fechas como «11.дек» (también mal leídas: «11.geK», «20.HOA»)
/// y devuelve «11 dic». null si no parece una fecha.
String? parseFecha(String texto) {
  final m = _reFecha.firstMatch(texto);
  if (m == null) return null;
  final dia = int.parse(m[1]!);
  if (dia < 1 || dia > 31) return null;
  // El mes puede traer algún dígito mal leído (4 por д), pero no solo dígitos.
  if (_reLetra.allMatches(m[2]!).length < 2) return null;
  final mes = _mes(m[2]!.toLowerCase());
  return mes == null ? null : '$dia ${mesesEs[mes]}';
}

int? _mes(String letras) {
  for (var i = 0; i < 12; i++) {
    if (_mesesOtros[i].any(letras.startsWith)) return i;
  }
  if (letras.length < 3) return null;
  int? mejor;
  var mejorScore = 0;
  for (var i = 0; i < 12; i++) {
    final ru = _mesesRu[i];
    var score = 0;
    for (var k = 0; k < 3; k++) {
      final c = ru[k];
      final l = letras[k];
      if (l == c || (_parecidos[c]?.contains(l) ?? false)) score++;
    }
    if (score > mejorScore) {
      mejorScore = score;
      mejor = i;
    }
  }
  return mejorScore == 3 ? mejor : null;
}
