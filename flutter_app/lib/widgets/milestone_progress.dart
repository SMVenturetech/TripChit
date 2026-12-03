import 'package:flutter/material.dart';
import '../models/chit.dart';
import '../theme/app_palette.dart';
import '../utils/ledger_math.dart';

class MilestoneProgressCard extends StatelessWidget {
  final PotLedgerSummary ledger;

  const MilestoneProgressCard({super.key, required this.ledger});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ratio = (ledger.progressPercent / 100).clamp(0.0, 1.0);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.flag_rounded, size: 18, color: p.emerald),
                const SizedBox(width: 8),
                Text(
                  'Milestone Unlocks',
                  style: TextStyle(
                    color: p.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const Spacer(),
                Text(
                  '${ledger.progressPercent.toStringAsFixed(1)}% of ${LedgerMath.formatInr(ledger.targetPot)}',
                  style: TextStyle(
                    color: p.emerald,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 9,
                backgroundColor: p.surfaceElevated,
                valueColor: AlwaysStoppedAnimation(p.emerald),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ledger.milestones.map((m) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: m.unlocked ? p.emeraldSoft : p.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: m.unlocked ? p.emerald.withValues(alpha: 0.4) : p.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        m.unlocked
                            ? Icons.check_circle_rounded
                            : Icons.lock_outline_rounded,
                        size: 14,
                        color: m.unlocked ? p.emerald : p.muted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${m.percent}% • ${m.title}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: m.unlocked ? p.emerald : p.muted,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
