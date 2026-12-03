import 'package:flutter/material.dart';
import '../theme/app_palette.dart';

enum BadgeTone { emerald, warning, danger, info, neutral }

class StatusBadge extends StatelessWidget {
  final String label;
  final BadgeTone tone;
  final IconData? icon;

  const StatusBadge({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    late Color fg;
    late Color bg;
    switch (tone) {
      case BadgeTone.emerald:
        fg = p.emerald;
        bg = p.emeraldSoft;
        break;
      case BadgeTone.warning:
        fg = p.warning;
        bg = p.warningSoft;
        break;
      case BadgeTone.danger:
        fg = p.danger;
        bg = p.dangerSoft;
        break;
      case BadgeTone.info:
        fg = p.info;
        bg = p.infoSoft;
        break;
      case BadgeTone.neutral:
        fg = p.muted;
        bg = p.surfaceElevated;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
