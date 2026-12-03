import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/auth_provider.dart';
import '../state/chit_provider.dart';
import '../theme/app_palette.dart';
import '../utils/ledger_math.dart';
import '../widgets/status_badge.dart';

class TargetCalculatorTab extends ConsumerStatefulWidget {
  final ChitDetailData detail;
  final VoidCallback? onPlanLocked;

  const TargetCalculatorTab({
    super.key,
    required this.detail,
    this.onPlanLocked,
  });

  @override
  ConsumerState<TargetCalculatorTab> createState() =>
      _TargetCalculatorTabState();
}

class _TargetCalculatorTabState extends ConsumerState<TargetCalculatorTab> {
  late int _members;
  late int _months;
  late int _monthlyAmount;
  late TextEditingController _startYmCtrl;
  final _emailCtrl = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final c = widget.detail.chit;
    _members = (c.plannedMembers > widget.detail.activeMembers
            ? c.plannedMembers
            : widget.detail.activeMembers)
        .clamp(2, 24);
    _months = c.totalMonths.clamp(3, 36);
    _monthlyAmount = c.monthlyAmount.clamp(500, 30000);
    _startYmCtrl = TextEditingController(
      text: c.startYearMonth.isNotEmpty ? c.startYearMonth : '2026-09',
    );
  }

  @override
  void dispose() {
    _startYmCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _addMemberByEmail() async {
    final email = _emailCtrl.text.trim().toLowerCase();
    if (!email.contains('@')) return;
    setState(() => _busy = true);
    try {
      await ref.read(authProvider).client.post(
        '/api/chits/${widget.detail.chit.id}/members',
        {'email': email},
      );
      _emailCtrl.clear();
      ref.invalidate(chitDetailProvider(widget.detail.chit.id));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createPlanPoll() async {
    setState(() => _busy = true);
    try {
      await ref.read(authProvider).client.post(
        '/api/chits/${widget.detail.chit.id}/plan-poll',
        {
          'plannedMembers': _members,
          'totalMonths': _months,
          'monthlyAmount': _monthlyAmount,
          'startYearMonth': _startYmCtrl.text.trim(),
        },
      );
      ref.invalidate(chitDetailProvider(widget.detail.chit.id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Plan Poll created & creator auto-approved!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _votePlanPoll(String vote) async {
    setState(() => _busy = true);
    try {
      await ref.read(authProvider).client.post(
        '/api/chits/${widget.detail.chit.id}/plan-poll/vote',
        {'vote': vote},
      );
      ref.invalidate(chitDetailProvider(widget.detail.chit.id));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _lockPlan() async {
    setState(() => _busy = true);
    try {
      await ref.read(authProvider).client.post(
        '/api/chits/${widget.detail.chit.id}/lock-plan',
        {
          'plannedMembers': _members,
          'totalMonths': _months,
          'monthlyAmount': _monthlyAmount,
          'startYearMonth': _startYmCtrl.text.trim(),
        },
      );
      ref.invalidate(chitDetailProvider(widget.detail.chit.id));
      ref.invalidate(chitsDashboardProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Plan locked! Pot & Matrix is now active.')),
        );
        widget.onPlanLocked?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final chit = widget.detail.chit;
    final poll = widget.detail.planPoll;
    final locked = chit.planLocked;

    final calc = LedgerMath.computeDynamicTarget(
      members: locked ? widget.detail.activeMembers : _members,
      months: locked ? chit.totalMonths : _months,
      monthlyAmount: locked ? chit.monthlyAmount : _monthlyAmount,
      currentPartyFund: widget.detail.ledger.partyFund,
    );
    final startLabel = LedgerMath.formatChitMonth(
        locked ? chit.startYearMonth : _startYmCtrl.text.trim(), 1);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      locked ? Icons.lock_rounded : Icons.calculate_rounded,
                      color: p.emerald,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Dynamic Target Calculator',
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    StatusBadge(
                      label: locked ? 'Plan Locked' : 'Planning',
                      tone: locked ? BadgeTone.emerald : BadgeTone.warning,
                      icon: locked ? Icons.lock_rounded : Icons.edit_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  locked
                      ? 'This plan is locked by Admin and synced to the Pot & Matrix. Late joiners can pay missed months upfront.'
                      : 'Plan members, duration & monthly installment dynamically, add squad emails, then run the Plan Poll to lock it.',
                  style: TextStyle(color: p.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 14),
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
                          Text('Total Target Pot',
                              style: TextStyle(color: p.ink, fontSize: 13.5)),
                          Text(
                            LedgerMath.formatInr(calc.totalTargetPot),
                            style: TextStyle(
                              color: p.emerald,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Per Member (${locked ? chit.totalMonths : _months}M • Starts $startLabel)',
                            style: TextStyle(color: p.muted, fontSize: 12.5),
                          ),
                          Text(
                            LedgerMath.formatInr(calc.perMemberTotal),
                            style: TextStyle(
                                color: p.ink,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!locked) ...[
                  const SizedBox(height: 16),
                  _CalcSlider(
                    label: 'Squad Size',
                    valueLabel: '$_members members',
                    value: _members.toDouble(),
                    min: 2,
                    max: 24,
                    divisions: 22,
                    onChanged: widget.detail.isAdmin
                        ? (v) => setState(() => _members = v.round())
                        : null,
                  ),
                  _CalcSlider(
                    label: 'Chit Duration',
                    valueLabel: '$_months months',
                    value: _months.toDouble(),
                    min: 3,
                    max: 24,
                    divisions: 21,
                    onChanged: widget.detail.isAdmin
                        ? (v) => setState(() => _months = v.round())
                        : null,
                  ),
                  _CalcSlider(
                    label: 'Monthly Installment',
                    valueLabel: LedgerMath.formatInr(_monthlyAmount),
                    value: _monthlyAmount.toDouble(),
                    min: 500,
                    max: 20000,
                    divisions: 39,
                    onChanged: widget.detail.isAdmin
                        ? (v) => setState(
                            () => _monthlyAmount = (v / 500).round() * 500)
                        : null,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _startYmCtrl,
                    enabled: widget.detail.isAdmin,
                    decoration: const InputDecoration(
                      labelText: 'Start Month (YYYY-MM, e.g. 2026-09)',
                    ),
                  ),
                  if (widget.detail.isAdmin) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Add Member Email',
                              hintText: 'friend@example.com',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _busy ? null : _addMemberByEmail,
                          child: const Text('Add'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      icon: const Icon(Icons.how_to_vote_rounded),
                      label: Text(poll == null
                          ? 'Create Plan Poll'
                          : 'Update & Re-Post Plan Poll'),
                      onPressed: _busy ? null : _createPlanPoll,
                    ),
                  ],
                ] else ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      StatusBadge(
                          label: '${widget.detail.activeMembers} Members',
                          tone: BadgeTone.info),
                      StatusBadge(
                          label: '${chit.totalMonths} Months',
                          tone: BadgeTone.info),
                      StatusBadge(
                          label:
                              '${LedgerMath.formatInr(chit.monthlyAmount)}/mo',
                          tone: BadgeTone.emerald),
                      StatusBadge(
                          label: 'Starts $startLabel',
                          tone: BadgeTone.neutral),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        if (poll != null) ...[
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.poll_outlined, color: p.emerald, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Initial Plan Lock Poll',
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      StatusBadge(
                        label: poll.isLocked
                            ? 'LOCKED'
                            : '${poll.approveCount}/${widget.detail.activeMembers} Agreed',
                        tone: poll.isLocked
                            ? BadgeTone.emerald
                            : BadgeTone.warning,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    poll.question,
                    style: TextStyle(
                        color: p.ink,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  if (poll.votes.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: poll.votes
                          .map((v) => StatusBadge(
                                label:
                                    '${v.voterName}: ${v.vote == "APPROVE" ? "✓ Agreed" : "✎ Change"}',
                                tone: v.vote == 'APPROVE'
                                    ? BadgeTone.emerald
                                    : BadgeTone.warning,
                              ))
                          .toList(),
                    ),
                  if (!locked) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () => _votePlanPoll('CHANGE_REQUESTED'),
                            child: const Text('Suggest Change'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed:
                                _busy ? null : () => _votePlanPoll('APPROVE'),
                            child: const Text('✓ Agree to Plan'),
                          ),
                        ),
                      ],
                    ),
                    if (widget.detail.isAdmin) ...[
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: p.ink,
                          foregroundColor: p.background,
                        ),
                        icon: const Icon(Icons.lock_rounded, size: 18),
                        label: const Text('Admin: Lock Plan & Activate Matrix'),
                        onPressed: _busy ? null : _lockPlan,
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _CalcSlider extends StatelessWidget {
  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double>? onChanged;

  const _CalcSlider({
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
