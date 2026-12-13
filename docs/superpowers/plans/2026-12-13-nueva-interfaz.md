# Nueva interfaz e ícono — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Cambiar la app Partidas a la nueva interfaz (Captura, Lectura, Revisar, Tabla, Exportar), con tablas separadas por juego, datos dudosos con opciones, exportar a Excel/PDF/WhatsApp/Copiar y un ícono nuevo, sin perder datos.

**Architecture:** Se conservan modelo, almacén, OCR y verificación; se amplían (separar juegos al cargar, cajas y confianza por fila, dudas con opciones, exportadores puros) y se sustituye la capa `lib/ui/` por pantallas nuevas con un tema propio. Una tabla en pantalla = una `Partida` con un solo `Juego`.

**Tech Stack:** Flutter 3.50.3 (`material_ui`), `camera` ^0.12.2, `lucide_icons_flutter` ^4.0.5 (peso 300), `pdf` ^3.13.1, `archive` ^4.7.1, `url_launcher`, fuente Geist (OFL) en `assets/fonts/`, ML Kit (`google_mlkit_text_recognition`).

**Spec:** `docs/superpowers/specs/2026-12-13-nueva-interfaz-design.md`

## Global Constraints

- Colores exactos: fondo `#FFFFFF`, superficie `#F2F2EF`, línea `#E3E3DF`, texto `#000000`, secundario `#6B6B67`, menta `#19D3A2`, ámbar `#FFB547` (solo dudosos), rojo `#FF4D43` (solo borrar).
- Fuente Geist (400/500/600) con `FontFeature.tabularFigures()` en números; iconos `LucideIcons300`.
- Todo el texto de la interfaz en español.
- Formato JSON de `partidas.json` y de la copia de seguridad sin cambios (compatible en ambos sentidos).
- `applicationId` `com.wgrobert.partidas`, misma firma; las reglas R8 de ML Kit (`android/app/proguard-rules.pro`) se mantienen.
- `pubspec.yaml` no debe tener clave `assets:` propia (el flujo `diag.yml` la añade con `sed`); las fuentes van en `fonts:` y se leen con `rootBundle.load('assets/fonts/…')`.
- Botones táctiles de − / + ≥ 48 px.
- `flutter analyze` sin avisos y `flutter test` en verde al final de cada tarea.

## Review Focus

- Datos guardados con 2 juegos y conteos → tras actualizar salen 2 tablas con sus conteos; cargar o importar otra vez no duplica (Task 2).
- Cantidades grandes (116, 999) en un móvil de 360 px → los cuadritos pasan a varias líneas sin desbordar (Task 6).
- Sin permiso de cámara o sin cámara → aviso y se puede usar la galería (Task 9).
- Deshacer un borrado de fila después de tocar + en otra fila → vuelve solo la fila borrada y se conserva el otro cambio (Task 2 y Task 6).
- Tabla sin nombre de producto, sin filas o con cantidad 0 → pantallas y exportaciones no fallan (Task 5 y Task 6).

---

### Task 1: Base de estilo (fuente, iconos, tema)

**Files:**
- Create: `assets/fonts/Geist-Regular.ttf`, `Geist-Medium.ttf`, `Geist-SemiBold.ttf`, `assets/fonts/OFL.txt` (descargados de `raw.githubusercontent.com/vercel/geist-font/main/fonts/Geist/ttf/`)
- Create: `lib/ui/tema.dart`
- Modify: `pubspec.yaml` (deps `lucide_icons_flutter`, `camera`, `pdf`, `archive`, `url_launcher`; dev `xml`; sección `fonts:` familia `Geist`), `lib/ui/common.dart` (usar colores nuevos; `confirmar` con botón rojo si `peligro`)
- Test: `test/tema_test.dart`

**Interfaces:**
- Produces: `abstract final class Tinta { static const fondo, superficie, linea, texto, secundario, menta, ambar, rojo; }` (Color con los valores de Global Constraints); `ThemeData temaPartidas()`; `const tabular` (se mantiene en common.dart); `Future<void> cargarFuentesParaTests()` en `test/fuentes.dart` (carga Geist y Lucide300 con `FontLoader` para capturas).

- [ ] **Step 1:** Test `temaPartidas usa los colores y la fuente del diseño`: `scaffoldBackgroundColor == Color(0xFFFFFFFF)`, `colorScheme.primary == Color(0xFF000000)`, `colorScheme.secondary == Tinta.menta`, `colorScheme.error == Tinta.rojo`, `textTheme.bodyMedium!.fontFamily == 'Geist'`, `Tinta.ambar == Color(0xFFFFB547)`.
- [ ] **Step 2:** Run `flutter test test/tema_test.dart` → FAIL (no existe `tema.dart`).
- [ ] **Step 3:** Descargar fuentes, editar `pubspec.yaml`, `flutter pub get`, implementar `tema.dart` (Material 3, sin sombras: `elevation 0`, `cardTheme` superficie con borde `linea` y radio 16; `FilledButton` negro/blanco radio 14; `SnackBar` negro; `InputDecoration` relleno superficie sin borde, radio 12).
- [ ] **Step 4:** Run `flutter test` → PASS (los tests viejos también).
- [ ] **Step 5:** Commit `feat(ui): tema nuevo, fuente Geist e iconos Lucide`.

### Task 2: Tablas separadas en el almacén y edición de filas

**Files:**
- Create: `lib/data/separar.dart`, `lib/logic/edicion.dart`
- Modify: `lib/data/store.dart` (`load` e `importJson` separan; si `load` separó algo, guarda)
- Test: `test/separar_test.dart`, `test/edicion_test.dart`, `test/store_test.dart`

**Interfaces:**
- Produces: `List<Partida> separarJuegos(List<Partida> ps)`; `class FilaQuitada { final Fila fila; final int indice; final int? conteo; }`; `FilaQuitada? quitarFila(Partida p, String filaId)` (muta `p`: quita fila de `p.juegos.first` y su conteo); `void reponerFila(Partida p, FilaQuitada q)` (inserta en `min(q.indice, len)` y restaura conteo si no es null).

- [ ] **Step 1:** Tests en `separar_test.dart`:
  - `una partida con 2 juegos se convierte en 2 tablas`: ids `p.id` y `'${p.id}~${j2.id}'`; cliente/partida/fecha/creada copiados; cada una con 1 juego.
  - `los conteos se reparten por fila`: conteo de fila del juego 2 solo en la segunda.
  - `separar dos veces da lo mismo` (idempotente).
  - `partidas con 0 o 1 juego no cambian` (mismo objeto/id).
- [ ] **Step 2:** Tests en `store_test.dart`:
  - `al cargar un archivo con 2 juegos guarda 2 tablas` (leer el JSON del disco tras `flush`: 2 partidas).
  - `importar dos veces la misma copia con 2 juegos no duplica` (`partidas.length == 2`).
- [ ] **Step 3:** Tests en `edicion_test.dart`:
  - `quitar y reponer una fila la deja en su sitio con su conteo`.
  - `reponer conserva cambios hechos después en otras filas` (quitar f2, cambiar conteo de f1, reponer: f1 conserva el nuevo conteo).
  - `quitar una fila que no existe devuelve null`.
- [ ] **Step 4:** Run `flutter test test/separar_test.dart test/edicion_test.dart test/store_test.dart` → FAIL.
- [ ] **Step 5:** Implementar.
- [ ] **Step 6:** Run `flutter test` → PASS.
- [ ] **Step 7:** Commit `feat(datos): cada tabla de la hoja se guarda por separado`.

### Task 3: OCR con caja y confianza por fila

**Files:**
- Modify: `lib/ocr/ocr_types.dart` (`OcrWord.confidence`), `lib/ocr/mlkit.dart` (pasar `e.confidence`), `lib/ocr/table_parser.dart`, `lib/ocr/scanner.dart` (sin cambios de firma; `hoja.ocr` viaja en el resultado)
- Test: `test/table_parser_test.dart`, `test/scanner_test.dart`, `test/ocr_helpers.dart` (helper `w(..., conf:)`)

**Interfaces:**
- Produces: `enum Campo { ancho, alto, cantidad, m2 }` en `lib/logic/campo.dart`; `class FilaOcr { final Rectangle<double> caja; final Map<Campo, double> confianza; }` en `lib/ocr/ocr_types.dart`; `ParsedSheet.ocr` (`Map<String, FilaOcr>` por `Fila.id`, vacío por defecto). `OcrWord(text, corners, {double? confidence})`.
- Approach: cada `_Tok` guarda las `OcrWord` de origen (al unir decimales se juntan); la caja es el rectángulo que envuelve las esquinas de las palabras de origen de los tokens asignados a la fila (coordenadas de la imagen leída, sin enderezar); la confianza de una celda es la mínima de sus palabras (se omite si ninguna la trae).

- [ ] **Step 1:** Tests:
  - `cada fila leída trae su caja en la foto`: hoja Greey sintética (`greeyWords`), para la fila 1031×1100 la caja contiene el centro de las palabras "1031", "1100", "116", "131,56" y no el de la fila siguiente.
  - `la confianza de la celda es la de su palabra`: palabra cantidad con `conf: 0.4` → `ocr[f.id]!.confianza[Campo.cantidad] == 0.4`; sin `conf` → la clave no está.
  - `con la foto girada las cajas son de la foto elegida` (scanner_test: con reconocedor falso que solo lee bien a 90°, `r.hoja.ocr` no vacío y sus cajas dentro del tamaño de la foto girada).
- [ ] **Step 2:** Run `flutter test test/table_parser_test.dart test/scanner_test.dart` → FAIL.
- [ ] **Step 3:** Implementar.
- [ ] **Step 4:** Run `flutter test` → PASS.
- [ ] **Step 5:** Commit `feat(ocr): caja y confianza de cada fila leída`.

### Task 4: Datos dudosos con opciones

**Files:**
- Create: `lib/logic/dudas.dart`
- Test: `test/dudas_test.dart`

**Interfaces:**
- Consumes: `Campo`, `FilaOcr` (Task 3); `estadoFila`, `totalCuadra`, `tolM2` (`verify.dart`).
- Produces: `class Duda { final Campo campo; final List<num> opciones; final bool cuadra; }` (`cuadra` = las opciones hacen cuadrar los m²); `Map<Campo, Duda> dudasFila(Fila f, {FilaOcr? ocr, List<Fila> hermanas = const []})`; `List<num>? opcionesTotal(Juego j)` (null si cuadra o no hay total; si no, `[suma redondeada a 2 decimales]`); `int contarDudas(List<Juego> js, Map<String, FilaOcr> ocr)` (celdas dudosas + totales que no cuadran); `const umbralConfianza = 0.7`.
- Confusiones (orden de preferencia): `0→8,6,9 · 1→7,4 · 3→8 · 4→1 · 5→6,3 · 6→5,8,0 · 7→1 · 8→3,6,0 · 9→0,8`.

- [ ] **Step 1:** Tests (valores de las hojas reales en `test/fixtures_data.dart`):
  - `fila que cuadra no tiene dudas` (1031×1100×116, 131,56).
  - `cantidad mal leída: la cantidad es dudosa y la buena está la primera`: 1031×1100×176 con 131,56 → `Campo.cantidad` con `opciones.first == 116`, `cuadra == true`, ≤ 3 opciones; ancho y alto sin duda.
  - `medida mal leída: 1031 leído como 7031` → duda en ancho con opción 1031.
  - `nada cuadra: ancho, alto, cantidad y m² dudosos`, m² con opción `m2` calculado redondeado.
  - `sin m² y confianza baja: dudosa con opciones de confusión`, y la que coincide con otra fila de la columna (`hermanas`) va primera (641 leído 647 con hermana 641 → `opciones.first == 641`).
  - `sin m² y confianza alta: sin dudas`.
  - `las opciones nunca incluyen el valor leído` y nunca valores ≤ 0.
  - `total que no cuadra ofrece la suma` (`opcionesTotal`) y `contarDudas` suma celdas + total.
- [ ] **Step 2:** Run `flutter test test/dudas_test.dart` → FAIL.
- [ ] **Step 3:** Implementar: para m² que no cuadra, probar todos los cambios de una cifra en ancho, alto y cantidad (y la cantidad deducida de los m²), quedarse con los que cuadran, ordenar confusiones primero, cortar a 3.
- [ ] **Step 4:** Run `flutter test` → PASS.
- [ ] **Step 5:** Commit `feat(revisar): datos dudosos con 2-3 opciones`.

### Task 5: Exportar a texto, Excel y PDF

**Files:**
- Create: `lib/export/texto.dart`, `lib/export/xlsx.dart`, `lib/export/pdf.dart`
- Test: `test/export_test.dart`

**Interfaces:**
- Consumes: `statsJuego`, `hechasFila`, `fmt2` (`calc.dart`).
- Produces: `String textoTabla(Partida p)`; `Uint8List xlsxTabla(Partida p)`; `Future<Uint8List> pdfTabla(Partida p, {required pw.Font normal, required pw.Font negrita})`; `String nombreArchivo(Partida p, String ext)` (p. ej. `10-Oq_P3_11-dic.xlsx`, solo `[A-Za-z0-9_-]`, `tabla.<ext>` si queda vacío).
- Texto: primera línea `producto · Partida N · fecha · cliente` (omitiendo vacíos), una línea por fila `ancho × alto — hechas/cantidad`, última `Listas X / Y · Faltan Z (m² m²)` con coma decimal.
- Excel: hoja "Tabla", fila de cabecera `Partida | Producto | Ancho | Alto | Cantidad | Listas | Faltan | m²`, números como números (`t="n"`), textos `inlineStr`; ZIP con `[Content_Types].xml`, `_rels/.rels`, `xl/workbook.xml`, `xl/_rels/workbook.xml.rels`, `xl/worksheets/sheet1.xml`.

- [ ] **Step 1:** Tests:
  - `texto de la tabla Greey` con conteos (fila 1: 100 de 116) → contiene `6 Greey`, `1031 × 1100 — 100/116`, `Listas 100 / 166`.
  - `xlsx es un zip válido con las filas`: descomprimir con `ZipDecoder`, parsear `sheet1.xml` con `XmlDocument.parse`, 1 + 6 filas `<row>`, celda de cantidad `116` con `t="n"`.
  - `pdf empieza por %PDF` (fuentes de prueba: `pw.Font.ttf` de `assets/fonts/Geist-*.ttf` leídas con `File`).
  - `tabla vacía y sin nombre no falla` en los tres, y `nombreArchivo` devuelve `tabla.xlsx`.
- [ ] **Step 2:** Run `flutter test test/export_test.dart` → FAIL.
- [ ] **Step 3:** Implementar (PDF A4: título, subtítulo gris, tabla con columnas del Excel, total al pie, Geist).
- [ ] **Step 4:** Run `flutter test` → PASS.
- [ ] **Step 5:** Commit `feat(exportar): texto, Excel y PDF de una tabla`.

### Task 6: Cuadritos y pantalla Tabla

**Files:**
- Create: `lib/ui/widgets/cuadritos.dart`, `lib/ui/widgets/total_grande.dart`, `lib/ui/tabla_screen.dart`, `lib/ui/hojas.dart` (hojas inferiores: número, fila, cabecera)
- Test: `test/tabla_screen_test.dart`, `test/cuadritos_test.dart`

**Interfaces:**
- Consumes: `PartidaStore` (`byId`, `upsert`, `setConteo`, `resetConteos`, `delete`), `quitarFila`/`reponerFila` (Task 2), `Tinta`, `statsJuego`.
- Produces: `Cuadritos({required int total, required int hechas})` (cuadros de 9 px, separación 3, radio 2; llenos en menta, vacíos con borde `linea`; `Wrap`; `Semantics(label: '$hechas de $total listas')`); `TablaScreen({required PartidaStore store, required String partidaId, VoidCallback? alCambiarTabla})`; `Future<int?> pedirNumero(BuildContext, {required int max, required int actual})`; `Future<Fila?> editarFila(BuildContext, {Fila? fila})`; `Future<bool> editarCabecera(BuildContext, Partida p)`.
- Keys: `menos-<filaId>`, `mas-<filaId>`, `conteo-<filaId>`, `fila-<filaId>`, `anadir-fila`, `menu-tabla`.

- [ ] **Step 1:** Tests de `Cuadritos`: `pinta tantos cuadros como piezas y menta los listos` (8 total, 6 hechas → 6 con color menta, 2 sin); `116 y 999 piezas caben en 360 px sin desbordar` (sin excepción de overflow en `tester.takeException()`).
- [ ] **Step 2:** Tests de `TablaScreen` (store en carpeta temporal, partida Greey):
  - `muestra listas / total en grande` (`0 / 166`), y `+` en la fila 1 → `1 / 166` y store con conteo 1.
  - `− no baja de 0 y + no pasa de la cantidad`.
  - `tocar el número permite escribirlo` (escribir 50 → `50/116`).
  - `deslizar borra la fila y Deshacer la devuelve con su conteo`; `deshacer conserva un + hecho en otra fila mientras tanto`.
  - `Añadir fila añade 500 × 400 × 3`.
  - `poner a cero pide confirmación`.
  - `mantener pulsada una fila permite cambiar su medida` (→ 1030 × 1100).
  - `editar la cabecera cambia el producto` (menú → Editar → `10 Oq`).
  - `tabla sin nombre, sin filas`: muestra `Sin nombre` y `Añadir fila`, sin excepciones.
- [ ] **Step 3:** Run `flutter test test/cuadritos_test.dart test/tabla_screen_test.dart` → FAIL.
- [ ] **Step 4:** Implementar según el diseño (sección 4).
- [ ] **Step 5:** Run `flutter test` → PASS.
- [ ] **Step 6:** Commit `feat(ui): pantalla Tabla con cuadritos`.

### Task 7: Inicio (barra inferior) y Exportar

**Files:**
- Create: `lib/ui/inicio.dart`, `lib/ui/exportar_screen.dart`, `lib/ui/compartir.dart`
- Modify: `android/app/src/main/AndroidManifest.xml` (`<queries>` para `whatsapp`)
- Test: `test/inicio_test.dart`

**Interfaces:**
- Consumes: Task 5 exportadores, Task 6 `TablaScreen`, `store.exportJson/importJson`.
- Consumes también: `Escanear` y `OrigenFoto` de `home_screen.dart` (Task 9 los mueve a `inicio.dart` al borrar las pantallas viejas).
- Produces: `InicioScreen({required PartidaStore store, Escanear? escanear, Compartir? compartir, String? abrirId})`; `class Compartir` con métodos `archivo(String nombre, Uint8List bytes)`, `whatsapp(String texto)`, `copiar(String texto)` (implementación real: temp + `SharePlus`, `url_launcher` `whatsapp://send?text=` con caída a `SharePlus`, `Clipboard`), sustituible en tests.
- Keys: `nav-tabla`, `nav-camara`, `nav-exportar`, `exportar-<id>`, `opcion-excel|pdf|whatsapp|copiar`, `cambiar-tabla`.

- [ ] **Step 1:** Tests:
  - `sin tablas muestra el estado vacío con cámara y crear a mano`.
  - `abre la tabla más reciente` y `cambiar de tabla desde el título`.
  - `Exportar lista las tablas y tocar una la abre en Tabla`.
  - `Excel, PDF, WhatsApp y Copiar llaman a Compartir` (fake que registra llamadas: nombre `.xlsx`/`.pdf`, texto con `Listas`).
  - `borrar una tabla pide confirmación roja`.
  - `copia de seguridad: importar` sigue funcionando (fake de lectura de archivo inyectado como en el test actual).
- [ ] **Step 2:** Run `flutter test test/inicio_test.dart` → FAIL.
- [ ] **Step 3:** Implementar.
- [ ] **Step 4:** Run `flutter test` → PASS.
- [ ] **Step 5:** Commit `feat(ui): barra inferior y pantalla Exportar`.

### Task 8: Revisar

**Files:**
- Create: `lib/ui/revisar_screen.dart`
- Test: `test/revisar_test.dart`

**Interfaces:**
- Consumes: `dudasFila`, `opcionesTotal`, `contarDudas` (Task 4), `ParsedSheet.ocr` (Task 3), `separarJuegos` no (crea una `Partida` por juego directamente).
- Produces: `RevisarScreen({required PartidaStore store, required List<Juego> juegos, String cliente = '', String partida = '', String fecha = '', String? fotoPath, Map<String, FilaOcr> ocr = const {}, List<String> notas = const [], void Function(List<String> ids)? alGuardar})`; para crear a mano se llama con un juego vacío.
- Keys: `celda-<filaId>-<campo>`, `opcion-<valor>`, `escribir-otro`, `guardar`, `t<i>-producto|partida|fecha|cliente|total`.

- [ ] **Step 1:** Tests:
  - `celda dudosa en ámbar y al tocarla se elige una opción` (fila 1031×1100×176 con 131,56: la celda cantidad tiene fondo `Tinta.ambar`; tocar → `opcion-116` → la celda muestra 116 y el resumen dice que todo cuadra).
  - `hoja con 2 tablas guarda 2 tablas separadas` (`Guardar 2 tablas` → store con 2 partidas de 1 juego cada una, misma partida/fecha).
  - `con dudas pide confirmación antes de guardar`.
  - `sin m² avisa que no se puede comprobar`.
  - `crear a mano: añadir fila y guardar`.
- [ ] **Step 2:** Run `flutter test test/revisar_test.dart` → FAIL.
- [ ] **Step 3:** Implementar según el diseño (sección 3).
- [ ] **Step 4:** Run `flutter test` → PASS.
- [ ] **Step 5:** Commit `feat(ui): pantalla Revisar con datos dudosos en ámbar`.

### Task 9: Captura, Lectura y el flujo completo

**Files:**
- Create: `lib/ui/captura_screen.dart`, `lib/ui/lectura_screen.dart`
- Modify: `lib/ui/escanear_flow.dart` (cámara propia → Lectura → Revisar), `lib/main.dart` (`InicioScreen`, `Geist`, `LucideIcons.forceCompileTimeTreeShaking()`)
- Move: `Escanear` y `OrigenFoto` a `lib/ui/inicio.dart`
- Delete: `lib/ui/home_screen.dart`, `lib/ui/control_screen.dart`, `lib/ui/editor_screen.dart`, sus tests en `test/widget_test.dart`
- Test: `test/flujo_test.dart`

**Interfaces:**
- Produces: `typedef AbrirCamara = Future<CameraController> Function()`; `CapturaScreen({required AbrirCamara abrir, required Future<String?> Function() galeria})` → `Navigator.pop(context, String? ruta)`; `LecturaScreen({required Future<ResultadoEscaneo> lectura})` → al terminar `pushReplacement` a `RevisarScreen` (o muestra "No se encontró ninguna tabla" con `Repetir foto` / `Crear a mano`); `crearEscaneo({required PartidaStore store, required Future<String?> Function(BuildContext, OrigenFoto) elegir, required ProcesarFoto procesar})` mantiene su forma.
- La banda de Lectura usa `FilaOcr.caja` (top/bottom) escalada al tamaño mostrado de la foto; 250 ms por fila.

- [ ] **Step 1:** Tests:
  - `sin cámara o sin permiso se avisa y se ofrece la galería` (`abrir` lanza `CameraException('CameraAccessDenied', …)` → texto de aviso y botón galería que devuelve la ruta).
  - `la lectura enseña las filas una a una y pasa a Revisar` (resultado falso con 2 filas: tras 250 ms 1 fila, tras 500 ms 2, luego `RevisarScreen`).
  - `si no hay tabla ofrece repetir o crear a mano`.
  - `si la lectura falla se avisa y no se crea nada` (como el test actual).
  - `flujo completo con galería: Revisar → Guardar → Tabla`.
- [ ] **Step 2:** Run `flutter test test/flujo_test.dart` → FAIL.
- [ ] **Step 3:** Implementar; borrar pantallas viejas y sus tests.
- [ ] **Step 4:** Run `flutter analyze && flutter test` → sin avisos, PASS.
- [ ] **Step 5:** Commit `feat(ui): cámara propia, lectura animada y flujo nuevo`.

### Task 10: Ícono, capturas, versión y publicación

**Files:**
- Create: `android/app/src/main/res/drawable/ic_launcher_foreground.xml`, `drawable/ic_launcher_monochrome.xml`, `mipmap-anydpi-v26/ic_launcher.xml`, `values/ic_launcher_background.xml`; PNG `mipmap-{m,h,xh,xxh,xxxh}dpi/ic_launcher.png` generados con `tool/icono.py` (Pillow); `test/capturas_test.dart` (solo con `CAPTURAS=1`), `test/fuentes.dart`
- Modify: `README.md` (pantallas nuevas, cómo exportar), `android/app/src/main/AndroidManifest.xml` (`android:icon`, `android:roundIcon` si aplica)
- Test: `test/capturas_test.dart` escribe PNG de Tabla, Revisar, Exportar, Lectura y vacío en `build/capturas/`

- [ ] **Step 1:** Ícono: lámina (rectángulo redondeado de trazo negro 6/108, dos reflejos diagonales finos) y cuadrito menta con check blanco abajo a la derecha, dentro de la zona segura 66/108.
- [ ] **Step 2:** Run `CAPTURAS=1 flutter test test/capturas_test.dart`; mirar las PNG (y la del ícono) y corregir lo que no se vea bien.
- [ ] **Step 3:** Run `flutter analyze && flutter test` → PASS.
- [ ] **Step 4:** Commit y push sin `[diag]` → el flujo APK publica la versión; descargar el APK, comprobar versión mayor que 9, misma firma y `revisar_apk.py` ok.
- [ ] **Step 5:** Ejecutar `diag.yml` (workflow_dispatch) para leer la hoja de prueba en el emulador con el APK nuevo → `AUTOTEST_OK filas=6`.
