# Partidas de cristales — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** APK Android (Flutter) que convierte la foto de una hoja de cristales en una tabla de control con contadores, guardada como partida, sin claves de API.

**Architecture:** Flutter en la raíz del repo. Lógica pura en Dart (modelo, cálculos, verificación, reconstrucción de tablas desde palabras OCR con posición) separada de la UI y de ML Kit, para testearla sin dispositivo. Persistencia en un archivo JSON privado. GitHub Actions compila y publica Releases.

**Tech Stack:** Flutter 3.50.3 / Dart 3.14, google_mlkit_text_recognition, image_picker, image, path_provider, file_picker, share_plus.

**Spec:** `docs/superpowers/specs/2026-12-11-partidas-flutter-design.md`

## Global Constraints

- Interfaz en español; decimales con coma y 2 decimales (`3,33`).
- Botones − / + de al menos 44 px (usamos 52).
- `m2 = ancho * alto / 1_000_000 * cantidad`; tolerancia fila ±0,02; total ±0,02.
- Totales de control con `min(hechas, total)`.
- applicationId `com.wgrobert.partidas`; keystore fijo `android/app/partidas-release.jks`.
- `versionCode` = `github.run_number`; nombre `1.0.<run_number>`.
- Sin red salvo nada: la app no necesita internet en ningún caso.

## Review Focus

- Foto girada 90°: el escáner prueba rotaciones y elige la de mejor puntuación — test del parser con coordenadas giradas (el parser también endereza ±90° por geometría).
- Dos juegos lado a lado con distinto número de filas — test con juego derecho de 2 filas y juego izquierdo de 7.
- Números sueltos fuera de tabla (el `7` bajo la etiqueta) y filas con solo `x` — test que no aparecen.
- Decimal partido por el OCR (`131,` + `56`) o con punto (`131.56`) — test de fusión.
- Datos guardados corruptos o importación de un JSON inválido — el almacén no se borra; test que el import inválido lanza error y conserva datos.

---

### Task 1: Proyecto, modelo y cálculos

**Files:** Create `pubspec.yaml`, `lib/models/partida.dart`, `lib/logic/calc.dart`, `test/calc_test.dart`, `test/model_test.dart`

**Interfaces (produce):**
- `class Fila {String id; int ancho; int alto; int cantidad; double? m2Impreso}` + `toJson/fromJson`, `double get m2`.
- `class Juego {String id; String nombre; List<Fila> filas; double? totalImpreso}` + json.
- `class Partida {String id; String cliente; String partida; String fecha; List<Juego> juegos; Map<String,int> conteos; DateTime creada}` + json, `copy()`.
- `calc.dart`: `double m2Of(int ancho, int alto, int cantidad)`, `String fmt2(double v)` (coma), `JuegoStats statsJuego(Juego j, Map<String,int> conteos)` con `{int hechas, int total, double m2Hechos, double m2Total}`, `PartidaStats statsPartida(Partida p)` con `porcentaje`.
- Tests: 6 Greey suma 161,36 y 166 uds; `fmt2(3.333) == '3,33'`; `min(hechas,total)`; round-trip JSON.

### Task 2: Verificación y sugerencias

**Files:** Create `lib/logic/verify.dart`, `test/verify_test.dart`

**Interfaces (produce):**
- `enum FilaEstado {ok, mal, sinDato}`; `FilaEstado estadoFila(Fila f)`; `bool totalCuadra(Juego j)` (null si sin total).
- `Fila? sugerencia(Fila f)`: primero cantidad = round(m2Impreso / (a*h/1e6)) si cuadra; si no, una sustitución de un dígito (en ancho, alto o cantidad) que cuadre, solo si es única.
- `VerifResumen verificar(List<Juego> js)` con `{int ok, int mal, int sinDato, List<String> totalesMal}`.
- Tests: cantidad 16 con m² 131,56 → sugerencia 116; ancho 1036 → 1031 (único); fila sin m² → sinDato.

### Task 3: Almacén

**Files:** Create `lib/data/store.dart`, `test/store_test.dart`

**Interfaces (produce):** `class PartidaStore extends ChangeNotifier` con `PartidaStore(File file)`, `Future<void> load()`, `List<Partida> get partidas` (orden `creada` desc), `upsert(Partida)`, `delete(String id)`, `setConteo(String partidaId, String filaId, int n)`, `resetConteos(String id)`, `String exportJson()`, `Future<int> importJson(String s)` (fusiona por id, lanza `FormatException` si inválido sin tocar datos). Escritura atómica (tmp + rename) y copia `.bak`.

### Task 4: Interfaz (inicio, control, editor)

**Files:** Create `lib/main.dart`, `lib/ui/home_screen.dart`, `lib/ui/control_screen.dart`, `lib/ui/editor_screen.dart`, `lib/ui/common.dart`, `test/widget_test.dart`

- Inicio: lista con avance; menú por partida (abrir, renombrar, editar, borrar con confirmación); botón principal "Nueva partida" → hoja con "Sacar foto", "Elegir de la galería", "Crear a mano"; menú: Exportar copia (guardar), Compartir copia, Importar copia.
- Control: como la spec. Editor: cliente, partida, fecha; juegos y filas editables (añadir/quitar); en modo revisión, foto ampliable arriba, banner de verificación, filas en rojo con botón "Usar sugerencia".
- Widget test: crear partida a mano → aparece en inicio → +/− cambia contador → completo.

### Task 5: Android, firma y CI → primer APK

**Files:** `android/app/build.gradle(.kts)`, `android/key.properties`, `android/app/partidas-release.jks`, `.github/workflows/build.yml`, `README.md`
- Firma release con el keystore fijo. Workflow: on push (rama de trabajo y main) + manual; Java 17, Flutter 3.50.3, `flutter test`, `flutter build apk --release --build-number=$run_number --build-name=1.0.$run_number`, Release `v1.0.<n>` con `partidas-1.0.<n>.apk`, marcada latest.
- Verificación: run verde, Release con APK descargable.

### Task 6: Reconstrucción de tabla desde OCR

**Files:** Create `lib/ocr/ocr_types.dart`, `lib/ocr/table_parser.dart`, `lib/ocr/fecha.dart`, `test/table_parser_test.dart`, `test/fixtures/greey_words.json`
- `class OcrWord {String text; List<Offset> corners /*4*/}`.
- `ParsedSheet parseSheet(List<OcrWord> words)` → `{String partida, String fecha, String cliente, List<Juego> juegos, double score}`.
- Algoritmo: tokens numéricos con posición → ángulo medio de las palabras → enderezar → filas por altura (tolerancia 0,6 × altura mediana) → columnas por X (separación > 1,5 × altura) → grupos de juego: cada columna decimal se lleva las 3 columnas enteras a su izquierda; sin decimales, tríos de izquierda a derecha descartando columnas con pocos datos → fila válida = ancho y alto (≥100) y cantidad → total = decimal debajo de la última fila en la columna m² → título `^\d+\s+\p{L}+` encima → `N Partiya` → fecha `\d{1,2}[.,]\s*\p{L}{3}`.
- Tests: fixture real (Tesseract sobre la foto de ejemplo) → 6 filas exactas, total 161,36, partida "1 Partiya 20-list" si legible; mismo fixture girado 90°; dos juegos sintéticos (Partida 3) con decimal partido, número suelto y fila vacía; derecho con menos filas.

### Task 7: Escáner (ML Kit + rotaciones) y flujo de revisión → segundo APK

**Files:** Create `lib/ocr/scanner.dart`; modify `lib/ui/home_screen.dart`, `lib/ui/editor_screen.dart`
- `Future<ParsedSheet> scanImage(String path, {void Function(String) onProgress})`: decodificar + `bakeOrientation` + reducir a 2000 px (isolate), OCR, si no todo verificado probar 90/270/180 y quedarse con mayor `score`; buscar `Partiya` en las otras pasadas si falta.
- Errores claros: foto ilegible / no se encontraron filas → abrir editor vacío con la foto.
- Verificación: `flutter analyze` sin errores, tests verdes, run de CI verde, Release v1.0.<n> nueva.
