# Partidas de cristales — diseño (Flutter, sin claves de API)

## Intención

App Android personal para un taller de cristales. El dueño solo tiene un móvil Android.
Hace una foto de la hoja impresa de producción (medidas `ancho x alto` y cantidad por
medida) y la app genera una tabla de control donde marca con **+** cada cristal que
queda listo, para saber cuántos han salido y cuántos faltan. Cada hoja se guarda como
una "partida".

## Objetivos

- Leer la foto **en el teléfono, sin claves de API ni servicios externos**.
- Verificar la lectura con los m² impresos y obligar a revisar lo que no cuadra.
- Pantalla de control con contador por fila, progreso por juego y puesta a cero.
- Guardar partidas en el teléfono; funcionar sin internet; copia de seguridad JSON.
- Crear y editar partidas a mano.
- Entregar un APK instalable descargable desde GitHub Releases.

## No objetivos

- Publicar en Play Store, cuentas de usuario, sincronización en la nube.
- Leer texto manuscrito o el mes en cirílico de forma fiable (se rellena a mano).

## Anti-objetivos (fracaso aunque "funcione")

- Que un número mal leído pase en silencio a la tabla de control.
- Perder las partidas guardadas al instalar una versión nueva.
- Necesitar ordenador o una clave de API para usarla.

## Restricciones

- Flutter. Interfaz en español, coma decimal (`3,33`), botones ≥ 44 px, uso con una mano.
- No se puede compilar Android en el entorno de desarrollo (host de SDK bloqueado):
  compila GitHub Actions y publica una Release.
- Repositorio público.

## Enfoques considerados

1. **ML Kit Text Recognition en el dispositivo + reconstrucción propia de la tabla**
   (elegido). Gratis, sin red, sin clave. Devuelve palabras con su posición; el código
   agrupa filas/columnas y valida con m².
2. Tesseract dentro de la app: más pesado y peor con fotos de móvil.
3. API de visión en la nube (Claude, Google Cloud Vision): mejor comprensión, pero
   exige clave y conexión — descartado por petición expresa.

## Decisiones

- **OCR**: `google_mlkit_text_recognition` (modelo latino, empaquetado en el APK).
- **Preproceso**: la foto se reduce (~2000 px lado largo), se aplica la orientación
  EXIF. Se intenta 0°; si la lectura no cuadra, se prueban 90°/270°/180° y se queda
  la que más filas válidas/verificadas da.
- **Reconstrucción** (Dart puro, testeable): enderezar por el ángulo medio de las líneas,
  agrupar palabras en filas por altura, detectar columnas por posición X
  (ancho, alto, cantidad, m²), soportar 1 o 2 juegos lado a lado, ignorar filas sin
  cantidad y números sueltos, detectar total (decimal bajo la columna m²), título del
  juego (`10 Oq`), etiqueta `N Partiya` y fecha (`11.дек`, mapeo aproximado de letras).
- **Validación**: `m2 = ancho*alto/1e6*cantidad` vs m² impreso (±0,02); total del juego
  vs total impreso. Si una fila no cuadra se propone corrección: cantidad deducida del
  m² impreso, o sustitución de un dígito confundible. Nunca se aplica sin que el
  usuario lo vea: la pantalla de revisión se muestra siempre antes de crear la partida,
  con la foto ampliable y las filas dudosas en rojo. Sin m² impreso → aviso de "sin
  verificación".
- **Modelo**: Partida {id, cliente, partida, fecha, juegos[{id, nombre, filas[{id, ancho,
  alto, cantidad, m2Impreso?}], totalImpreso?}], conteos{filaId: n}, creada}.
  Los conteos van por id de fila para que editar no los descoloque.
- **Persistencia**: un archivo JSON en el almacenamiento privado de la app (escritura
  atómica). Exportar/compartir e importar copia JSON.
- **Control**: tarjeta por juego; cabecera con nombre, partida y fecha, a la derecha
  `hechas / total uds` y `m² hechos / m² totales` (usando `min(hechas,total)`), barra
  verde, fila con `ancho × alto` grande, `Faltan N · X,XX m²`, botones − y +, contador
  `hechas/total`; completa → fondo verde claro y `✓ Completo`. "Poner todo a cero" con
  confirmación.
- **Firma**: keystore fijo guardado en el repositorio (decisión del asistente, aceptada:
  repositorio público, riesgo bajo para app personal). `versionCode` = número de
  ejecución del workflow, siempre creciente.
- **Entrega**: workflow de GitHub Actions → `flutter build apk --release` → Release
  `v1.0.<n>` con el APK.

## Fases

1. Control + guardado + entrada manual + edición + copia de seguridad → primer APK.
2. Lectura por foto + revisión → segundo APK.

## Pruebas

- Tests unitarios del modelo, cálculos y formateo.
- Tests del reconstructor de tablas con datos de palabras+posiciones (incluida una
  lectura real de la foto de ejemplo `6 Greey`, versión girada y casos de dos juegos
  construidos con los datos verificados del encargo).
