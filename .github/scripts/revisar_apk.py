"""Comprueba que R8 no ha roto el arranque de ML Kit en el APK.

ML Kit crea sus piezas (ComponentRegistrar) por reflexión a partir de los
nombres que pone en el AndroidManifest. Si R8 les quita el constructor sin
argumentos, el lector de texto no arranca y la app falla al leer una foto
(NullPointerException en InputImage, versión 1.0.4).

Uso: python revisar_apk.py app.apk
"""
import sys

from androguard.core.apk import APK
from androguard.core.dex import DEX
from loguru import logger

logger.remove()  # androguard escribe mucho registro de depuración

PREFIJO = 'com.google.firebase.components:'
NS = '{http://schemas.android.com/apk/res/android}name'


def main(ruta):
    apk = APK(ruta)
    nombres = [
        m.get(NS)[len(PREFIJO):]
        for m in apk.get_android_manifest_xml().iter('meta-data')
        if (m.get(NS) or '').startswith(PREFIJO)
    ]
    if not nombres:
        print('ERROR: el manifiesto no declara componentes de ML Kit')
        return 1
    clases = {}
    for datos in apk.get_all_dex():
        for c in DEX(datos).get_classes():
            clases[c.get_name()] = c
    fallos = 0
    for n in nombres:
        c = clases.get('L' + n.replace('.', '/') + ';')
        if c is None:
            print(f'FALTA la clase {n}')
            fallos += 1
        elif not any(m.get_name() == '<init>' and m.get_descriptor() == '()V'
                     for m in c.get_methods()):
            print(f'SIN CONSTRUCTOR {n}')
            fallos += 1
        else:
            print(f'ok {n}')
    return 1 if fallos else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1]))
