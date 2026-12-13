# ML Kit: el plugin referencia los modelos chino, devanagari, japonés y
# coreano, que no se incluyen (solo usamos el latino).
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# ML Kit arranca sus piezas por reflexión (nombres en el AndroidManifest,
# instanciadas con su constructor sin argumentos). R8 en modo completo les
# quitaba ese constructor y el lector fallaba con NullPointerException al
# leer una foto (versión 1.0.4).
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
