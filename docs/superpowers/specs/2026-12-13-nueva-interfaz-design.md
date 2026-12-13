# Partidas — nueva interfaz e ícono (diseño)

## Intención

El usuario (taller de cristales, solo usa el móvil Android) quiere la misma app con una
cara nueva: moderna y minimalista, más rápida y clara de usar en el taller. Se mantiene
todo lo que hace hoy (leer la foto sin claves ni internet, comprobar con los m², contar
piezas, guardar, copia de seguridad) y se instala encima sin perder partidas.

Lo pidió desde otra conversación (mensajes del 13-12-2026) y aprobó la propuesta con un
cambio: **si una foto trae 2 tablas, se guardan como 2 tablas separadas, sin mezclarlas.**

## Objetivos

- Estilo: fondo `#FFFFFF`, superficies `#F2F2EF`, líneas `#E3E3DF`, texto `#000000`,
  secundario `#6B6B67`. Acento único menta `#19D3A2`. Ámbar `#FFB547` solo para datos
  dudosos. Rojo `#FF4D43` solo para borrar. Fuente Geist. Iconos de trazo fino
  redondeado. Mucho espacio.
- Elemento propio: en cada fila, cuadritos (uno por unidad) que se rellenan en menta al
  marcar piezas listas. Si no caben en una línea, siguen en la siguiente.
- Pantallas: Captura, Lectura, Revisar, Tabla, Exportar (detalle abajo).
- Ícono: lámina de cristal estilizada con un cuadrito menta con check; legible en
  pequeño.
- Nueva versión del APK por el mismo camino (GitHub Actions → Release), misma firma y
  versionCode mayor.

## No objetivos

- Detectar los bordes de la hoja automáticamente en la cámara (el escáner de documentos
  de ML Kit necesita servicios de Google, que el móvil del usuario no tiene). Las
  esquinas menta son una guía fija.
- Leer la hoja de verdad "fila a fila": ML Kit lee la foto entera de golpe. La banda
  menta de Lectura es una animación sobre el resultado real.
- Juntar varias fotos en una tabla (se podría añadir más adelante).
- Interfaz en otros idiomas que no sea español.

## Anti-objetivos

- Perder partidas o conteos al actualizar (incluidas las que hoy tienen 2 tablas).
- Que un número dudoso pase sin marcar a la tabla.
- Usar el rojo o el ámbar para otra cosa que borrar / datos dudosos.
- Necesitar internet o claves.

## Restricciones

- Flutter 3.50.3, Material desde `package:material_ui`, Android con R8 (las reglas de ML
  Kit de la 1.0.9 se mantienen), móvil sin servicios de Google (Huawei).
- El formato JSON guardado no cambia (`partidas.json` y la copia de seguridad siguen
  siendo compatibles en los dos sentidos).
- Todo se construye y publica desde GitHub Actions; el usuario no tiene ordenador.

## Enfoques considerados

1. **Rehacer solo la capa de pantallas sobre los datos y la lógica actuales** (elegido).
   El modelo, el almacén, el OCR y la verificación ya funcionan y tienen pruebas; se
   amplían donde hace falta (cajas de fila, confianza, candidatos, separar tablas) y se
   sustituyen las pantallas. Menos riesgo para los datos del usuario.
2. Reescribir la app entera con un modelo nuevo "Tabla". Más limpio en teoría, pero
   obliga a migrar el formato guardado y a rehacer lógica probada; más riesgo de perder
   datos y más tiempo.
3. Mantener las pantallas y solo cambiar colores/tema. No da lo que pidió (cámara propia,
   lectura animada, cuadritos, revisión con opciones, exportar).

## Diseño

### Datos: una tabla = una partida con un solo juego

- En pantalla, una **tabla** es una `Partida` guardada con exactamente un `Juego`
  (producto: "10 Oq", "6 Seriy", "6 Greey"…). Cabecera: producto, partida, fecha,
  cliente, total m² impreso.
- Al leer una hoja con 2 tablas, al guardar se crean 2 partidas, cada una con su juego.
- **Separación de lo ya guardado** (al cargar y al importar una copia): una partida con
  n > 1 juegos se divide en n. La primera conserva su id; las demás usan el id
  determinista `"<id de la partida>~<id del juego>"` (así importar dos veces la misma
  copia no duplica). Los conteos se reparten por id de fila. Cliente, partida, fecha y
  fecha de creación se copian. El JSON se reescribe una vez tras separar.
- El formato del JSON no cambia (una partida sigue teniendo lista `juegos`).

### OCR: datos extra para Lectura y Revisar

- `OcrWord` lleva `confidence` (de ML Kit, `TextElement.confidence`; puede faltar).
- El parser devuelve, además de los juegos, por cada fila leída: la caja en la foto
  (rectángulo que envuelve las palabras de la fila, en coordenadas de la foto
  preparada) y la confianza de cada celda (ancho, alto, cantidad, m²; la mínima de sus
  palabras). Se guarda aparte (`Map<idFila, FilaOcr>`), no en el JSON.

### Datos dudosos y opciones

Por fila y por celda (`ancho`, `alto`, `cantidad`, `m2`), y por el total del juego:

- Si la fila tiene m² impresos y no cuadran: se buscan cambios de **una cifra** (primero
  las confusiones típicas del OCR: 1↔7, 3↔8, 5↔6, 0↔8, 6↔8, 1↔4…) en ancho, alto y
  cantidad que hagan cuadrar los m², y la cantidad deducida de los m². Cada celda con
  algún valor que cuadra queda **dudosa**, con esos valores como opciones (máx. 3). Si
  nada cuadra, ancho, alto, cantidad y m² quedan dudosos, con opciones por confusión de
  cifras y, para m², el valor calculado.
- Si la fila no trae m² (no se puede comprobar) y ML Kit dio confianza baja (< 0,7) en
  una celda: dudosa,
  con opciones por confusión de cifras, ordenadas poniendo primero las que coinciden con
  otro valor de la misma columna de la tabla (las medidas se repiten mucho).
- Si la suma de m² no cuadra con el total impreso: el total es dudoso; opción, la suma.
- Las opciones nunca incluyen el valor leído; siempre se puede escribir otro.

### Navegación

Barra inferior fija con tres elementos: **Tabla** · botón menta redondo de **cámara**
(centro) · **Exportar**.

- Al abrir la app se ve la **Tabla** abierta por última vez en esta sesión, o la más
  reciente. Sin tablas: estado vacío ("Haz una foto de la hoja") con botón de cámara y
  "Crear a mano".
- Tocar el título de la tabla abre la lista de tablas para cambiar.
- **Exportar** muestra las tablas guardadas.

### 1. Captura

- Cámara a pantalla completa (paquete `camera`, cámara trasera, resolución alta).
- Cuatro esquinas menta (trazo grueso redondeado) que encuadran una hoja vertical,
  texto pequeño "Encuadra la hoja".
- Arriba: cerrar (X) y flash (apagado / encendido como linterna).
- Abajo: botón grande de disparo (círculo blanco con aro), a la izquierda galería.
- Sin permiso o sin cámara: mensaje y se ofrece la galería.

### 2. Lectura

- Arriba la foto preparada (girada si hizo falta). Mientras ML Kit lee, una banda menta
  translúcida recorre la foto arriba y abajo.
- Con el resultado, la banda salta de fila en fila (≈ 250 ms cada una) sobre la caja
  real de cada fila, y debajo la tabla va apareciendo fila a fila. Si hay 2 tablas,
  salen las dos con su título.
- Al terminar pasa sola a Revisar. Si no se encontró ninguna tabla: aviso y botones
  "Repetir foto" / "Crear a mano".

### 3. Revisar

- Foto arriba (se puede ampliar), plegable.
- Resumen: "Todo cuadra con los m² de la hoja" (menta) o "N datos dudosos" (ámbar), o
  aviso de que la hoja no trae m² y no se puede comprobar.
- Por cada tabla: cabecera editable (producto, partida, fecha, cliente, total) y filas
  compactas `ancho × alto · cantidad · m²`. Celdas dudosas con fondo ámbar. Al tocar una
  dudosa: hoja inferior con 2–3 valores en botones grandes ("cuadra con los m²" si es
  el caso) y "Escribir otro". Al tocar una normal: se edita. Añadir y quitar filas.
- Botón fijo "Guardar" ("Guardar 2 tablas" si hay dos). Si quedan dudosos pide
  confirmación. Guarda una tabla por juego y abre la primera.

### 4. Tabla

- Cabecera: producto en grande, debajo "Partida 3 · 11 dic · Cliente" en gris; menú
  (editar cabecera, poner a cero, exportar, borrar tabla).
- Total grande: "84 / 166" con "listas", línea fina de progreso menta y
  "Faltan 82 · 45,30 m²" (o "Completa" con check menta).
- Filas: arriba en gris pequeño "P3 · 10 Oq"; la medida "1125 × 1480" en grande; a la
  derecha "6/8" y botones − y + (≥ 48 px, trazo fino). Debajo los cuadritos.
  Fila completa: check menta y texto en gris.
- Tocar el número: escribir cuántas hay (0…cantidad).
- Deslizar a la izquierda: fondo rojo con papelera, borra la fila y sale "Fila borrada ·
  Deshacer".
- Al final "+ Añadir fila" (ancho, alto, cantidad).
- Poner a cero y borrar tabla piden confirmación (botón rojo).

### 5. Exportar

- Título "Exportar", lista de tablas guardadas (producto, partida, fecha, cliente,
  "listas / total" y línea de progreso). Tocar abre la tabla; deslizar o menú para
  borrar (con confirmación roja).
- Cada tabla tiene un botón de exportar que abre: **Excel** (.xlsx), **PDF**,
  **WhatsApp** y **Copiar**.
  - Excel y PDF se generan en el teléfono y se comparten con el menú de Android.
  - WhatsApp abre WhatsApp con el texto; si no está instalado, el menú de compartir.
  - Copiar pone el mismo texto en el portapapeles.
  - Columnas / texto: partida, producto, ancho × alto, cantidad, listas, faltan, m²;
    al final listas / total y m² que faltan.
- Abajo, "Copia de seguridad": guardar, compartir e importar (JSON, como ahora).

### Ícono

- Ícono adaptativo (Android 8+): fondo blanco; delante una lámina de cristal (rectángulo
  redondeado de trazo negro con dos reflejos diagonales finos) y en la esquina inferior
  derecha un cuadrito menta con un check blanco. Versión monocroma para iconos temáticos.
  PNG para Android 7.

### Estilo

- Geist (Regular, Medium, SemiBold, OFL) incluida en la app; números con cifras
  tabulares.
- Iconos `lucide_icons_flutter` (trazo fino redondeado).
- Esquinas redondeadas 14–20 px, sin sombras; separaciones con líneas `#E3E3DF`;
  márgenes 20–24 px.
- Botones principales negros con texto blanco; el menta para progreso, completado y
  cámara. Texto sobre menta en negro.

## Lo que decide quien lo construya

- Tamaños exactos, tiempos de animación y textos menores.
- Cómo se genera el .xlsx (escritor propio con `archive` en vez de un paquete pesado) y
  el PDF (`pdf`).
- Cómo comprobar visualmente las pantallas (capturas generadas en pruebas).

## Decisiones menores (mías, al revisar el diseño como constructor)

- "Crear a mano" está en el estado vacío y en la lista para cambiar de tabla.
- Mantener pulsada una fila de la Tabla abre su edición (ancho, alto, cantidad).
- Si se reduce la cantidad por debajo de las listas, las listas se recortan (como hoy).
- Deshacer devuelve la fila a su sitio con su conteo.
- Producto vacío se muestra como "Sin nombre".
