import 'package:flutter/material.dart';
import '../theme/app_palette.dart';
import '../utils/ledger_math.dart';

class TargetCalculatorSheet extends StatefulWidget {
  final int initialMembers;
  final int initialMonths;
  final int initialMonthlyAmount;
  final double currentPartyFund;
  final double? presetPerPersonGoal;
  final String? dealLabel;

  const TargetCalculatorSheet({
    super.key,
    required this.initialMembers,
    required this.initialMonths,
    required this.initialMonthlyAmount,
    this.currentPartyFund = 0,
    this.presetPerPersonGoal,
    this.dealLabel,
  });

  @override
  State<TargetCalculatorSheet> createState() => _TargetCalculatorSheetState();
}

class _TargetCalculatorSheetState extends State<TargetCalculatorSheet> {
  late int _members;
  late int _months;
  late int _monthlyAmount;
  late double _customGoal;

  @override
  void initState() {
    super.initState();
    _members = widget.initialMembers.clamp(2, 30);
    _months = widget.initialMonths.clamp(3, 36);
    _monthlyAmount = widget.initialMonthlyAmount.clamp(500, 50000);
    _customGoal = widget.presetPerPersonGoal != null
        ? (widget.presetPerPersonGoal! * _members)
        : 0;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final calc = LedgerMath.computeDynamicTarget(
      members: _members,
      months: _months,
      monthlyAmount: _monthlyAmount,
      customTripGoal: _customGoal,
      currentPartyFund: widget.currentPartyFund,
    );

    final actualProjected = (_members * _months * _monthlyAmount).toDouble();
    final surplusOrGap = actualProjected - calc.totalTargetPot;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.calculate_rounded, color: p.emerald),
                const SizedBox(width: 8),
                Text(
                  'Dynamic Target Calculator',
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            if (widget.dealLabel != null) ...[
              const SizedBox(height: 6),
              Text(
                'Deal target: ${widget.dealLabel}',
                style: TextStyle(
                  color: p.emerald,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: p.emeraldSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Projected Squad Pot',
                          style: TextStyle(color: p.ink, fontSize: 13)),
                      Text(
                        LedgerMath.formatInr(actualProjected),
                        style: TextStyle(
                          color: p.emerald,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Per Member ($_months months)',
                          style: TextStyle(color: p.muted, fontSize: 12.5)),
                      Text(
                        LedgerMath.formatInr(_months * _monthlyAmount),
                        style: TextStyle(
                          color: p.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                  if (_customGoal > 0) ...[
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Deal Budget Gap / Surplus',
                            style: TextStyle(color: p.muted, fontSize: 12.5)),
                        Text(
                          surplusOrGap >= 0
                              ? '+${LedgerMath.formatInr(surplusOrGap)} Surplus'
                              : '${LedgerMath.formatInr(surplusOrGap)} Shortfall',
                          style: TextStyle(
                            color: surplusOrGap >= 0 ? p.emerald : p.danger,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SliderTile(
              label: 'Squad Size',
              valueLabel: '$_members members',
              value: _members.toDouble(),
              min: 2,
              max: 24,
              divisions: 22,
              onChanged: (v) => setState(() => _members = v.round()),
            ),
            _SliderTile(
              label: 'Chit Duration (13M default or custom)',
              valueLabel: '$_months months',
              value: _months.toDouble(),
              min: 3,
              max: 24,
              divisions: 21,
              onChanged: (v) => setState(() => _months = v.round()),
            ),
            _SliderTile(
              label: 'Monthly Installment',
              valueLabel: LedgerMath.formatInr(_monthlyAmount),
              value: _monthlyAmount.toDouble(),
              min: 500,
              max: 20000,
              divisions: 39,
              onChanged: (v) =>
                  setState(() => _monthlyAmount = (v / 500).round() * 500),
            ),
            const SizedBox(height: 8),
            Text(
              'Recommended installment for target: ${LedgerMath.formatInr(calc.requiredMonthlyPerMember)}/mo',
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _SliderTile extends StatelessWidget {
  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  const _SliderTile({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: TextStyle(
                    color: p.ink, fontSize: 13, fontWeight: FontWeight.w600)),
            Text(valueLabel,
                style: TextStyle(
                    color: p.emerald,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          activeColor: p.emerald,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
