import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chit.dart';
import '../services/upi_whatsapp_service.dart';
import '../state/auth_provider.dart';
import '../state/chit_provider.dart';
import '../theme/app_palette.dart';
import '../utils/ledger_math.dart';
import '../widgets/status_badge.dart';

class ChitSettingsTab extends ConsumerStatefulWidget {
  final ChitDetailData detail;
  const ChitSettingsTab({super.key, required this.detail});

  @override
  ConsumerState<ChitSettingsTab> createState() => _ChitSettingsTabState();
}

class _ChitSettingsTabState extends ConsumerState<ChitSettingsTab> {
  late TextEditingController _graceCtrl;
  late TextEditingController _lateFeeCtrl;
  late TextEditingController _deductionCtrl;
  late TextEditingController _approvalsCtrl;
  final _inviteEmailCtrl = TextEditingController();
  late String _lateFeeType;
  late String _dropoutPolicy;
  bool _saving = false;
  bool _addingMember = false;

  @override
  void initState() {
    super.initState();
    final c = widget.detail.chit;
    _graceCtrl = TextEditingController(text: c.graceDays.toString());
    _lateFeeCtrl =
        TextEditingController(text: c.lateFeeAmount.toStringAsFixed(0));
    _deductionCtrl = TextEditingController(
        text: c.dropoutDeductionPercent.toStringAsFixed(0));
    _approvalsCtrl =
        TextEditingController(text: c.requiredApprovals.toString());
    _lateFeeType = c.lateFeeType;
    _dropoutPolicy = c.dropoutRefundPolicy;
  }

  @override
  void dispose() {
    _graceCtrl.dispose();
    _lateFeeCtrl.dispose();
    _deductionCtrl.dispose();
    _approvalsCtrl.dispose();
    _inviteEmailCtrl.dispose();
    super.dispose();
  }

  Future<void> _addMemberByEmail() async {
    final email = _inviteEmailCtrl.text.trim().toLowerCase();
    if (!email.contains('@')) return;
    setState(() => _addingMember = true);
    try {
      await ref.read(authProvider).client.post(
        '/api/chits/${widget.detail.chit.id}/members',
        {'email': email},
      );
      _inviteEmailCtrl.clear();
      ref.invalidate(chitDetailProvider(widget.detail.chit.id));
      ref.invalidate(chitsDashboardProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added $email to squad')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _addingMember = false);
    }
  }

  Future<void> _saveRules() async {
    setState(() => _saving = true);
    try {
      await ref.read(authProvider).client.patch(
        '/api/chits/${widget.detail.chit.id}/rules',
        {
          'graceDays': int.tryParse(_graceCtrl.text.trim()) ?? 5,
          'lateFeeType': _lateFeeType,
          'lateFeeAmount': double.tryParse(_lateFeeCtrl.text.trim()) ?? 0,
          'dropoutRefundPolicy': _dropoutPolicy,
          'dropoutDeductionPercent':
              double.tryParse(_deductionCtrl.text.trim()) ?? 15,
          'requiredApprovals': int.tryParse(_approvalsCtrl.text.trim()) ?? 1,
        },
      );
      ref.invalidate(chitDetailProvider(widget.detail.chit.id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Chit rules updated')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _processDropout(ChitMember member) async {
    final paidPrincipal = widget.detail.contributions
        .where((c) => c.userId == member.userId && c.isPaid)
        .fold<double>(0, (s, c) => s + c.baseAmount);
    final preview = LedgerMath.computeDropoutRefund(
      principalPaid: paidPrincipal,
      policy: widget.detail.chit.dropoutRefundPolicy,
      deductionPercent: widget.detail.chit.dropoutDeductionPercent,
      fixedPenalty: widget.detail.chit.dropoutFixedPenalty,
    );

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Drop Out: ${member.name}?'),
        content: Text(
          'Paid Principal: ${LedgerMath.formatInr(paidPrincipal)}\n'
          'Policy: ${widget.detail.chit.dropoutRefundPolicy}\n'
          'Refund to Member: ${LedgerMath.formatInr(preview.refundAmount)}\n'
          'Credited to Party Fund: ${LedgerMath.formatInr(preview.forfeitedToPartyFund)}',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm Drop-Out')),
        ],
      ),
    );
    if (confirm != true) return;

    await ref.read(authProvider).client.post(
        '/api/chits/${widget.detail.chit.id}/members/${member.userId}/dropout');
    ref.invalidate(chitDetailProvider(widget.detail.chit.id));
    ref.invalidate(chitsDashboardProvider);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final chit = widget.detail.chit;
    final myUserId = ref.watch(authProvider).user?.id ?? '';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Invite Code',
                          style: TextStyle(color: p.muted, fontSize: 12)),
                      const SizedBox(height: 2),
                      Text(
                        chit.inviteCode,
                        style: TextStyle(
                          color: p.emerald,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Copy'),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: chit.inviteCode));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Invite code copied')),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (widget.detail.isAdmin) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add Member by Email',
                    style: TextStyle(
                        color: p.ink, fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _inviteEmailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Member Email',
                            hintText: 'friend@example.com',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _addingMember ? null : _addMemberByEmail,
                        child: Text(_addingMember ? '...' : 'Add'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Chit Rules (Grace, Late Fee, Drop-Out, N-of-M)',
                    style: TextStyle(
                        color: p.ink, fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _graceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                              labelText: 'Grace Period (days)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _approvalsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                              labelText: 'Approvals (N-of-M)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _lateFeeType,
                          decoration:
                              const InputDecoration(labelText: 'Late Fee Type'),
                          items: const [
                            DropdownMenuItem(
                                value: 'FIXED', child: Text('Fixed ₹')),
                            DropdownMenuItem(
                                value: 'PERCENT', child: Text('Percent %')),
                          ],
                          onChanged: (v) =>
                              setState(() => _lateFeeType = v ?? 'FIXED'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _lateFeeCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                              labelText: 'Late Fee → Party Fund'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _dropoutPolicy,
                    decoration: const InputDecoration(
                        labelText: 'Drop-Out Refund Policy'),
                    items: const [
                      DropdownMenuItem(
                          value: 'PERCENT_DEDUCTION',
                          child: Text('Deduct % to Party Fund')),
                      DropdownMenuItem(
                          value: 'FIXED_PENALTY',
                          child: Text('Fixed Penalty to Party Fund')),
                      DropdownMenuItem(
                          value: 'FORFEIT_TO_POT',
                          child: Text('Forfeit 100% to Party Fund')),
                      DropdownMenuItem(
                          value: 'FULL_REFUND', child: Text('Full Refund')),
                    ],
                    onChanged: (v) => setState(
                        () => _dropoutPolicy = v ?? 'PERCENT_DEDUCTION'),
                  ),
                  if (_dropoutPolicy == 'PERCENT_DEDUCTION') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _deductionCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Drop-Out Deduction %'),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _saving ? null : _saveRules,
                    child: Text(_saving ? 'Saving...' : 'Save Rules'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: Icon(Icons.notifications_active_outlined, color: p.info),
              title: const Text('Trigger Weekly Unpaid Reminder'),
              subtitle: const Text(
                  'Sends email + push reminder to unpaid members for current month'),
              trailing: FilledButton(
                onPressed: () async {
                  final res = await ref
                      .read(authProvider)
                      .client
                      .post('/api/chits/${chit.id}/remind');
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                            'Reminded ${res['remindedCount']} unpaid members (Emails: ${res['emailsSent']}, FCM: ${res['fcmSent']})'),
                      ),
                    );
                  }
                },
                child: const Text('Send'),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Text(
          'Squad Members (${widget.detail.members.length})',
          style: TextStyle(
              color: p.ink, fontSize: 15.5, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        ...widget.detail.members.map((m) {
          final isCurrentMonthPaid = widget.detail.contributions.any((c) =>
              c.userId == m.userId &&
              c.monthIndex == widget.detail.currentMonth &&
              c.isPaid);

          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          m.name,
                          style: TextStyle(
                            color: p.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      StatusBadge(
                        label: m.isActive ? m.role : 'DROPPED',
                        tone: !m.isActive
                            ? BadgeTone.danger
                            : (m.isAdmin ? BadgeTone.emerald : BadgeTone.info),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(m.email, style: TextStyle(color: p.muted, fontSize: 12)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (m.isActive && !isCurrentMonthPaid)
                        OutlinedButton.icon(
                          icon: const Icon(Icons.chat_bubble_outline_rounded,
                              size: 15),
                          label: const Text('1-Tap WhatsApp Remind'),
                          onPressed: () {
                            UpiWhatsappService.launchWhatsAppReminder(
                              phone: m.phone,
                              memberName: m.name,
                              chitName: chit.name,
                              monthIndex: widget.detail.currentMonth,
                              baseAmount: chit.monthlyAmount,
                              lateFee: widget.detail.currentLateFee.round(),
                              upiId: chit.upiId,
                            );
                          },
                        ),
                      if (widget.detail.isAdmin &&
                          m.isActive &&
                          m.userId != myUserId)
                        OutlinedButton(
                          onPressed: () async {
                            await ref.read(authProvider).client.post(
                              '/api/chits/${chit.id}/members/${m.userId}/role',
                              {'role': m.isAdmin ? 'MEMBER' : 'ADMIN'},
                            );
                            ref.invalidate(chitDetailProvider(chit.id));
                          },
                          child: Text(
                              m.isAdmin ? 'Demote Member' : 'Make Admin'),
                        ),
                      if (m.isActive &&
                          (widget.detail.isAdmin || m.userId == myUserId))
                        OutlinedButton(
                          onPressed: () => _processDropout(m),
                          child: Text('Drop Out',
                              style: TextStyle(color: p.danger)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
