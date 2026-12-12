#!/usr/bin/env bash
# Instala el APK de diagnóstico en el emulador, lo abre y espera a que la
# lectura de la hoja de prueba termine. Falla si no sale AUTOTEST_OK.
set -u
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb logcat -c
adb shell monkey -p com.wgrobert.partidas -c android.intent.category.LAUNCHER 1
for _ in $(seq 1 150); do
  adb logcat -d | grep -q AUTOTEST_FIN && break
  sleep 2
done
adb logcat -d > logcat.txt
echo "===== Resultado"
grep -E "AUTOTEST_(HOJA|JUEGO|FILA|OK|ERROR|PALABRAS|FIN)" logcat.txt
echo "===== Errores y avisos de ML Kit"
grep -iE "component|mlkit|AndroidRuntime|FATAL|Exception|  at " logcat.txt | grep -v AUTOTEST_W | head -150
grep -q "AUTOTEST_OK" logcat.txt
