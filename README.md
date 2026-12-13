# Partidas de cristales

App Android para contar los cristales que van saliendo de cada hoja de producción.

- Haces una foto a la hoja (medidas `ancho x alto` y cantidades) y la app crea
  una tabla con una línea de cuadritos por medida.
- Pulsas **+** cada vez que un cristal queda listo y su cuadrito se pone menta.
- La foto se lee **dentro del teléfono**: no usa claves de API ni internet.
- Comprueba lo leído con los m² impresos en la hoja y te marca en ámbar lo
  dudoso, con 2 o 3 valores posibles para elegir con un toque.
- Si la hoja trae dos tablas (p. ej. «10 Oq» y «6 Seriy»), se guardan como
  dos tablas separadas.
- Exporta cada tabla a Excel, PDF, WhatsApp o la copia como texto, y guarda
  una copia de seguridad de todo.

## Pantallas

1. **Cámara** (botón menta del centro): encuadra la hoja entre las esquinas
   menta y dispara. El rayo enciende la luz; abajo a la izquierda, la galería.
2. **Lectura**: una banda menta recorre la foto fila a fila mientras aparece
   la tabla.
3. **Revisar**: toca lo marcado en ámbar y elige el valor bueno (o escribe
   otro). Puedes cambiar el producto, la partida, la fecha y el total, y
   añadir o quitar filas. Luego **Guardar**.
4. **Tabla**: arriba, cuántas piezas están listas del total. En cada fila,
   **−** y **+**; desliza una fila hacia un lado para borrarla (sale
   «Deshacer»); mantén pulsada una fila para cambiar sus medidas. Toca el
   nombre de la tabla para cambiar a otra.
5. **Exportar**: las tablas guardadas; toca el icono de compartir de una
   tabla para elegir Excel, PDF, WhatsApp o Copiar. Debajo, la copia de
   seguridad (guardar, compartir o importar).

## Descargar e instalar (solo con el móvil)

1. Abre en el navegador del móvil:
   **https://github.com/wgrobert42/TableGenerator/releases/latest**
2. En «Assets», toca `partidas-1.0.N.apk` para descargarlo.
3. Abre el archivo descargado (desde la notificación o desde «Descargas»).
4. La primera vez Android avisa de que no permite instalar apps de este
   origen: toca **Ajustes**, activa **Permitir de esta fuente** para tu
   navegador (Chrome) y vuelve atrás.
5. Toca **Instalar**.

Para actualizar, repite los pasos con la versión nueva: se instala encima y
**conserva tus partidas**. No desinstales la app antes, porque eso sí borra
los datos (guarda antes una copia de seguridad si alguna vez lo haces).

## Consejos para la foto

- Buena luz, sin sombras ni reflejos sobre los números.
- Que salga la tabla entera, con la columna de m² y el total.
- Mejor recta, pero si sale de lado la app prueba a girarla.
- Revisa siempre la pantalla «Revisar»: lo que no cuadra con los m² sale en
  ámbar; al tocarlo, la app propone los valores que sí cuadran.
- El nombre escrito a mano y el mes en ruso suelen no leerse: escríbelos tú.

## Para desarrolladores

- Flutter 3.50.3. `flutter test` ejecuta las pruebas.
- Cada push a `main` (o a la rama de trabajo) compila el APK en GitHub
  Actions y publica una Release `v1.0.<n>`; `n` es el `versionCode`.
- La clave de firma (`android/app/partidas-release.jks`) está en el repo a
  propósito: todas las versiones deben firmarse con la misma clave para
  instalarse encima sin perder datos. No la cambies.
- El ícono se genera con `python3 tool/icono.py` (Pillow).
- `CAPTURAS=1 flutter test test/capturas_test.dart` deja capturas de las
  pantallas en `build/capturas/`.
