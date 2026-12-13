import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/calc.dart';
import '../common.dart';
import '../tema.dart';

/// "84 / 166 listas", línea de progreso y lo que falta.
class TotalGrande extends StatelessWidget {
  const TotalGrande({super.key, required this.stats});

  final JuegoStats stats;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final completa = s.total > 0 && s.hechas >= s.total;
    const grande = TextStyle(
        fontSize: 52,
        height: 1.05,
        fontWeight: FontWeight.w600,
        letterSpacing: -1.5,
        fontFeatures: tabular);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(children: [
            TextSpan(text: '${s.hechas}', style: grande),
            TextSpan(
                text: ' / ${s.total}',
                style: grande.copyWith(color: Tinta.secundario)),
          ]),
        ),
        const Text('listas',
            style: TextStyle(fontSize: 15, color: Tinta.secundario)),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: s.total == 0 ? 0 : s.hechas / s.total,
            minHeight: 6,
            color: Tinta.menta,
            backgroundColor: Tinta.superficie,
          ),
        ),
        const SizedBox(height: 10),
        if (completa)
          const Row(children: [
            Icon(LucideIcons300.circleCheck, color: Tinta.menta, size: 18),
            SizedBox(width: 6),
            Text('Completa',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
          ])
        else
          Text(
              'Faltan ${s.total - s.hechas} · '
              '${fmt2(s.m2Total - s.m2Hechos)} m²',
              style: const TextStyle(
                  fontSize: 15,
                  color: Tinta.secundario,
                  fontFeatures: tabular)),
      ],
    );
  }
}
