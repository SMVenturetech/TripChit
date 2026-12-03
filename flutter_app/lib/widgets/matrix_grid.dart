import 'package:flutter/material.dart';
import '../models/chit.dart';
import '../models/contribution.dart';
import '../theme/app_palette.dart';
import '../utils/ledger_math.dart';

class MatrixGrid extends StatelessWidget {
  final TripChit chit;
  final List<ChitMember> members;
  final List<Contribution> contributions;
  final int currentMonth;
  final String myUserId;
  final void Function(ChitMember member, int monthIndex, Contribution? contrib)
      onCellTap;

  const MatrixGrid({
    super.key,
    required this.chit,
    required this.members,
    required this.contributions,
    required this.currentMonth,
    required this.myUserId,
    required this.onCellTap,
  });

  Contribution? _findCell(String userId, int monthIndex) {
    Contribution? fallback;
    for (final c in contributions) {
      if (c.userId == userId && c.monthIndex == monthIndex) {
        if (c.isPaid || c.isPending) return c;
        fallback = c;
      }
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final months = List.generate(chit.totalMonths, (i) => i + 1);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.grid_on_rounded, size: 18, color: p.emerald),
                const SizedBox(width: 8),
                Text(
                  'Month × Member Matrix',
                  style: TextStyle(
                    color: p.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const Spacer(),
                Text(
                  'Tap cell to pay / verify / remind',
                  style: TextStyle(color: p.muted, fontSize: 11.5),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 122,
                        child: Text(
                          'Member',
                          style: TextStyle(
                            color: p.muted,
                            fontWeight: FontWeight.w700,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                      ...months.map((m) {
                        final isCurrent = m == currentMonth;
                        final label =
                            LedgerMath.formatChitMonth(chit.startYearMonth, m);
                        return Container(
                          width: 54,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: isCurrent
                              ? BoxDecoration(
                                  color: p.emeraldSoft,
                                  borderRadius: BorderRadius.circular(8),
                                )
                              : null,
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isCurrent ? p.emerald : p.muted,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...members.map((member) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 122,
                            child: Text(
                              member.userId == myUserId
                                  ? '${member.name} (You)'
                                  : member.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: member.isActive ? p.ink : p.muted,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                decoration: member.isActive
                                    ? null
                                    : TextDecoration.lineThrough,
                              ),
                            ),
                          ),
                          ...months.map((m) {
                            final contrib = _findCell(member.userId, m);
                            Color bg = p.surfaceElevated;
                            Color fg = p.muted;
                            String symbol = m <= currentMonth ? '•' : '-';

                            if (!member.isActive) {
                              bg = p.surfaceElevated;
                              fg = p.muted;
                              symbol = '×';
                            } else if (contrib != null && contrib.isPaid) {
                              bg = p.emeraldSoft;
                              fg = p.emerald;
                              symbol = contrib.isUpfront
                                  ? '✓↑'
                                  : (contrib.lateFeeAmount > 0 ? '₹+' : '✓');
                            } else if (contrib != null && contrib.isPending) {
                              bg = p.warningSoft;
                              fg = p.warning;
                              symbol = '⏳';
                            } else if (m < currentMonth) {
                              bg = p.dangerSoft;
                              fg = p.danger;
                              symbol = '!';
                            } else if (m == currentMonth) {
                              bg = p.infoSoft;
                              fg = p.info;
                              symbol = 'Due';
                            }

                            return GestureDetector(
                              onTap: () => onCellTap(member, m, contrib),
                              child: Container(
                                width: 54,
                                height: 30,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 2),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: bg,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: m == currentMonth
                                        ? p.emerald.withValues(alpha: 0.45)
                                        : p.border,
                                  ),
                                ),
                                child: Text(
                                  symbol,
                                  style: TextStyle(
                                    color: fg,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                _LegendDot(color: p.emerald, label: 'Paid (✓↑ upfront, ₹+ late)'),
                _LegendDot(color: p.warning, label: '⏳ Verify'),
                _LegendDot(color: p.info, label: 'Due now'),
                _LegendDot(color: p.danger, label: '! Overdue'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(color: p.muted, fontSize: 11)),
      ],
    );
  }
}
