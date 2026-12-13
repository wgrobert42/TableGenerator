#!/usr/bin/env python3
"""Genera el ícono de Partidas: una lámina de cristal con un cuadrito menta.

Una sola geometría (unidades de 108, como el ícono adaptativo de Android) para:
- res/drawable/ic_launcher_foreground.xml y ic_launcher_monochrome.xml
- res/mipmap-anydpi-v26/ic_launcher.xml y values/ic_launcher_background.xml
- res/mipmap-*/ic_launcher.png (Android 7) y una vista previa en build/

Uso: python3 tool/icono.py   (necesita Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw

RAIZ = Path(__file__).resolve().parent.parent
RES = RAIZ / "android/app/src/main/res"

NEGRO = "#000000"
BLANCO = "#FFFFFF"
MENTA = "#19D3A2"

# Lámina: rectángulo redondeado (línea central), trazo 6.
LAMINA = dict(x0=35, y0=32, x1=63, y1=70, r=4, trazo=6)
# Dos reflejos diagonales finos.
REFLEJOS = [((41, 46), (48, 39)), ((41, 55), (55, 41))]
TRAZO_REFLEJO = 3
# Cuadrito menta abajo a la derecha, con un margen blanco que lo separa.
CUADRO = dict(x0=55, y0=57, x1=76, y1=78, r=5)
MARGEN = 2.5
CHECK = [(60, 67.8), (64.2, 72), (71.2, 63.5)]
TRAZO_CHECK = 3


def rect_path(x0, y0, x1, y1, r):
    return (f"M{x0 + r},{y0} H{x1 - r} A{r},{r} 0 0 1 {x1},{y0 + r} "
            f"V{y1 - r} A{r},{r} 0 0 1 {x1 - r},{y1} H{x0 + r} "
            f"A{r},{r} 0 0 1 {x0},{y1 - r} V{y0 + r} A{r},{r} 0 0 1 {x0 + r},{y0} Z")


def linea_path(puntos):
    (x, y), *resto = puntos
    return f"M{x},{y} " + " ".join(f"L{a},{b}" for a, b in resto)


def trazo(path, color, ancho):
    return (f'    <path android:pathData="{path}" android:strokeColor="{color}" '
            f'android:strokeWidth="{ancho}" android:strokeLineCap="round" '
            f'android:strokeLineJoin="round" android:fillColor="#00000000" />')


def relleno(path, color):
    return f'    <path android:pathData="{path}" android:fillColor="{color}" />'


def vector(caminos):
    return ('<?xml version="1.0" encoding="utf-8"?>\n'
            '<!-- Generado por tool/icono.py: no editar a mano. -->\n'
            '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
            '    android:width="108dp" android:height="108dp"\n'
            '    android:viewportWidth="108" android:viewportHeight="108">\n'
            + "\n".join(caminos) + "\n</vector>\n")


def lamina_path():
    L = LAMINA
    return rect_path(L["x0"], L["y0"], L["x1"], L["y1"], L["r"])


def cuadro_path(m=0.0):
    c = CUADRO
    return rect_path(c["x0"] - m, c["y0"] - m, c["x1"] + m, c["y1"] + m,
                     c["r"] + m)


def escribir_xml():
    frente = [trazo(lamina_path(), NEGRO, LAMINA["trazo"])]
    frente += [trazo(linea_path(r), NEGRO, TRAZO_REFLEJO) for r in REFLEJOS]
    frente += [relleno(cuadro_path(MARGEN), BLANCO),
               relleno(cuadro_path(), MENTA),
               trazo(linea_path(CHECK), BLANCO, TRAZO_CHECK)]
    (RES / "drawable/ic_launcher_foreground.xml").write_text(vector(frente))

    # Monocromo (iconos temáticos de Android 13): todo en un color, sin relleno.
    mono = [trazo(lamina_path(), NEGRO, LAMINA["trazo"])]
    mono += [trazo(linea_path(r), NEGRO, TRAZO_REFLEJO) for r in REFLEJOS]
    mono += [trazo(cuadro_path(), NEGRO, TRAZO_CHECK),
             trazo(linea_path(CHECK), NEGRO, TRAZO_CHECK)]
    (RES / "drawable/ic_launcher_monochrome.xml").write_text(vector(mono))

    d = RES / "mipmap-anydpi-v26"
    d.mkdir(exist_ok=True)
    (d / "ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background" />\n'
        '    <foreground android:drawable="@drawable/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />\n'
        '</adaptive-icon>\n')
    (RES / "values/ic_launcher_background.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<resources>\n'
        f'    <color name="ic_launcher_background">{BLANCO}</color>\n'
        '</resources>\n')


# ----------------------------------------------------------------- PNG

def dibujar(escala):
    """El ícono completo (fondo blanco) en 108 * escala píxeles."""
    s = escala
    im = Image.new("RGBA", (108 * s, 108 * s), BLANCO)
    d = ImageDraw.Draw(im)

    def rr(x0, y0, x1, y1, r, **kw):
        d.rounded_rectangle([x0 * s, y0 * s, x1 * s, y1 * s], r * s, **kw)

    def linea(puntos, ancho, color):
        pts = [(x * s, y * s) for x, y in puntos]
        d.line(pts, fill=color, width=round(ancho * s), joint="curve")
        for x, y in pts:  # puntas redondas
            h = ancho * s / 2
            d.ellipse([x - h, y - h, x + h, y + h], fill=color)

    L, t = LAMINA, LAMINA["trazo"]
    rr(L["x0"] - t / 2, L["y0"] - t / 2, L["x1"] + t / 2, L["y1"] + t / 2,
       L["r"] + t / 2, outline=NEGRO, width=round(t * s))
    for r in REFLEJOS:
        linea(r, TRAZO_REFLEJO, NEGRO)
    c = CUADRO
    rr(c["x0"] - MARGEN, c["y0"] - MARGEN, c["x1"] + MARGEN, c["y1"] + MARGEN,
       c["r"] + MARGEN, fill=BLANCO)
    rr(c["x0"], c["y0"], c["x1"], c["y1"], c["r"], fill=MENTA)
    linea(CHECK, TRAZO_CHECK, BLANCO)
    return im


def con_mascara(im, forma):
    """Recorta la zona visible (72 de 108) con la forma del lanzador."""
    n = im.width
    a, b = n * 18 // 108, n * 90 // 108
    im = im.crop((a, a, b, b))
    m = Image.new("L", im.size, 0)
    dm = ImageDraw.Draw(m)
    if forma == "circulo":
        dm.ellipse([0, 0, im.width - 1, im.height - 1], fill=255)
    else:  # cuadrado redondeado
        dm.rounded_rectangle([0, 0, im.width - 1, im.height - 1],
                             im.width * 0.22, fill=255)
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.paste(im, (0, 0), m)
    return out


TAMANOS = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}


def escribir_png():
    grande = dibujar(20)
    icono = con_mascara(grande, "cuadrado")
    for carpeta, px in TAMANOS.items():
        icono.resize((px, px), Image.LANCZOS).save(
            RES / f"mipmap-{carpeta}/ic_launcher.png")

    # Vista previa: círculo y cuadrado, grande y pequeño, sobre gris.
    prev = Image.new("RGBA", (560, 300), "#D9D9D6")
    x = 20
    for forma in ("circulo", "cuadrado"):
        for px in (192, 48):
            im = con_mascara(grande, forma).resize((px, px), Image.LANCZOS)
            prev.paste(im, (x, 150 - px // 2), im)
            x += px + 24
    salida = RAIZ / "build/capturas"
    salida.mkdir(parents=True, exist_ok=True)
    prev.save(salida / "icono.png")


if __name__ == "__main__":
    escribir_xml()
    escribir_png()
    print("Ícono generado.")
