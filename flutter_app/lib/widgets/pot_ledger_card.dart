import 'package:flutter/material.dart';
import '../models/chit.dart';
import '../theme/app_palette.dart';
import '../utils/ledger_math.dart';

class PotLedgerCard extends StatelessWidget {
  final PotLedgerSummary ledger;
  final int activeMembers;
  final int totalMonths;

  const PotLedgerCard({
    super.key,
    required this.ledger,
    required this.activeMembers,
    required this.totalMonths,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: p.brightness == Brightness.dark
              ? [const Color(0xFF064E3B), const Color(0xFF0F172A)]
              : [const Color(0xFF059669), const Color(0xFF0F766E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_wallet_rounded,
                  color: Colors.white70, size: 18),
              const SizedBox(width: 8),
              const Text(
                'TRANSPARENT POT LEDGER',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$activeMembers Squad • ${totalMonths}M',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Available Balance',
            style: TextStyle(color: Colors.white70, fontSize: 12.5),
          ),
          const SizedBox(height: 2),
          Text(
            LedgerMath.formatInr(ledger.available),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _LedgerMetric(
                label: 'Total Collected',
                value: LedgerMath.formatInr(ledger.totalCollected),
              ),
              _LedgerMetric(
                label: 'Party Fund',
                value: LedgerMath.formatInr(ledger.partyFund),
              ),
              _LedgerMetric(
                label: 'Spent',
                value: LedgerMath.formatInr(ledger.spent),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LedgerMetric extends StatelessWidget {
  final String label;
  final String value;

  const _LedgerMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 10.5),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
