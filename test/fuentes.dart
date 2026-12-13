import 'package:flutter/services.dart';

/// En los tests las fuentes salen como cajas; para las capturas se cargan
/// las de verdad (Geist e iconos Lucide).
Future<void> cargarFuentesParaTests() async {
  final geist = FontLoader('Geist');
  for (final p in ['Regular', 'Medium', 'SemiBold']) {
    geist.addFont(rootBundle.load('assets/fonts/Geist-$p.ttf'));
  }
  await geist.load();
  await (FontLoader('packages/lucide_icons_flutter/Lucide300')
        ..addFont(rootBundle.load(
            'packages/lucide_icons_flutter/assets/build_font/LucideVariable-w300.ttf')))
      .load();
}
