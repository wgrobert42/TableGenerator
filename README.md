# Partidas de cristales

App Android para contar los cristales que van saliendo de cada hoja de producción.

- Haces una foto a la hoja (medidas `ancho x alto` y cantidades) y la app crea
  una tabla con un contador por medida.
- Pulsas **+** cada vez que un cristal queda listo.
- La foto se lee **dentro del teléfono**: no usa claves de API ni internet.
- Comprueba lo leído con los m² impresos en la hoja y te marca en rojo lo que
  no cuadra antes de crear la partida.
- También puedes crear o editar partidas a mano y guardar una copia de
  seguridad (menú del icono de guardar en la pantalla de inicio).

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
- Revisa siempre la pantalla «Revisar lectura»: lo que no cuadra con los m²
  sale en rojo, a menudo con una sugerencia («Usar …») que corrige el número.
- El nombre escrito a mano y el mes en ruso suelen no leerse: escríbelos tú.

## Para desarrolladores

- Flutter 3.50.3. `flutter test` ejecuta las pruebas.
- Cada push a `main` (o a la rama de trabajo) compila el APK en GitHub
  Actions y publica una Release `v1.0.<n>`; `n` es el `versionCode`.
- La clave de firma (`android/app/partidas-release.jks`) está en el repo a
  propósito: todas las versiones deben firmarse con la misma clave para
  instalarse encima sin perder datos. No la cambies.
