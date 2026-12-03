import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/contribution.dart';
import '../state/auth_provider.dart';
import '../state/chit_provider.dart';
import '../theme/app_palette.dart';
import '../utils/ledger_math.dart';
import '../widgets/status_badge.dart';

class WithdrawalsTab extends ConsumerStatefulWidget {
  final ChitDetailData detail;
  const WithdrawalsTab({super.key, required this.detail});

  @override
  ConsumerState<WithdrawalsTab> createState() => _WithdrawalsTabState();
}

class _WithdrawalsTabState extends ConsumerState<WithdrawalsTab> {
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController(text: '12000');
  final _vendorCtrl = TextEditingController();
  String _category = 'Stay';
  bool _usePartyFund = false;
  bool _submittingWdr = false;
  String? _busyVerifyId;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _vendorCtrl.dispose();
    super.dispose();
  }

  Uint8List? _decodeScreenshot(String dataUri) {
    if (!dataUri.contains('base64,')) return null;
    try {
      return base64Decode(dataUri.split('base64,').last);
    } catch (_) {
      return null;
    }
  }

  Future<void> _verifyContribution(
      Contribution c, String decision, [String? reason]) async {
    setState(() => _busyVerifyId = c.id);
    try {
      await ref.read(authProvider).client.post(
        '/api/chits/${widget.detail.chit.id}/contributions/${c.id}/verify',
        {'decision': decision, if (reason != null) 'reason': reason},
      );
      ref.invalidate(chitDetailProvider(widget.detail.chit.id));
      ref.invalidate(chitsDashboardProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busyVerifyId = null);
    }
  }

  Future<void> _submitWithdrawal() async {
    if (_titleCtrl.text.trim().isEmpty) return;
    setState(() => _submittingWdr = true);
    try {
      await ref.read(authProvider).client.post(
        '/api/chits/${widget.detail.chit.id}/withdrawals',
        {
          'title': _titleCtrl.text.trim(),
          'amount': double.tryParse(_amountCtrl.text.trim()) ?? 0,
          'category': _category,
          'vendorUpi': _vendorCtrl.text.trim(),
          'usePartyFund': _usePartyFund,
        },
      );
      _titleCtrl.clear();
      _vendorCtrl.clear();
      ref.invalidate(chitDetailProvider(widget.detail.chit.id));
      ref.invalidate(chitsDashboardProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _submittingWdr = false);
    }
  }

  Future<void> _voteWithdrawal(String wid, String decision) async {
    try {
      await ref.read(authProvider).client.post(
        '/api/chits/${widget.detail.chit.id}/withdrawals/$wid/vote',
        {'decision': decision},
      );
      ref.invalidate(chitDetailProvider(widget.detail.chit.id));
      ref.invalidate(chitsDashboardProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final detail = widget.detail;
    final pending = detail.pendingVerification;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        // 1. INLINE ADMIN VERIFY ON TOP
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.fact_check_outlined, color: p.emerald, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Admin Payment Verification',
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    StatusBadge(
                      label: '${pending.length} pending',
                      tone: pending.isEmpty ? BadgeTone.emerald : BadgeTone.warning,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Verify UTR & screenshots right here — approved installments credit the Pot & Party Fund automatically.',
                  style: TextStyle(color: p.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                if (pending.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: p.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'All caught up! No pending UTR proofs.',
                      style: TextStyle(color: p.muted, fontSize: 13),
                    ),
                  )
                else
                  ...pending.map((item) {
                    final imgBytes = _decodeScreenshot(item.screenshotData);
                    final busy = _busyVerifyId == item.id;
                    final mLabel = LedgerMath.formatChitMonth(
                        detail.chit.startYearMonth, item.monthIndex);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${item.memberName} • $mLabel',
                                  style: TextStyle(
                                    color: p.ink,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ),
                              StatusBadge(
                                label: LedgerMath.formatInr(item.totalAmount),
                                tone: BadgeTone.emerald,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'UTR: ${item.utrNumber}${item.note.isNotEmpty ? " • ${item.note}" : ""}',
                            style: TextStyle(color: p.ink, fontSize: 12.5),
                          ),
                          if (item.lateFeeAmount > 0)
                            Text(
                              'Includes ${LedgerMath.formatInr(item.lateFeeAmount)} late fee → Party Fund',
                              style: TextStyle(color: p.warning, fontSize: 12),
                            ),
                          if (imgBytes != null) ...[
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.memory(
                                imgBytes,
                                height: 140,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ],
                          if (detail.isAdmin) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: busy
                                        ? null
                                        : () => _verifyContribution(item,
                                            'REJECT', 'UTR could not be matched'),
                                    child: Text('Reject',
                                        style: TextStyle(color: p.danger)),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: busy
                                        ? null
                                        : () => _verifyContribution(
                                            item, 'APPROVE'),
                                    child: Text(
                                        busy ? 'Saving...' : 'Approve Paid'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 2. REQUEST WITHDRAWAL / SPEND (IMAGE 2 LEFT)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Request Withdrawal / Spend',
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Requires ${detail.chit.requiredApprovals}-of-${detail.adminCount} Admin approvals before funds move to Spent.',
                  style: TextStyle(color: p.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Purpose',
                    hintText: 'e.g. Palolem Villa Deposit',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount (₹)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _usePartyFund ? 'PARTY' : 'POT',
                  decoration: const InputDecoration(labelText: 'Source Bucket'),
                  items: [
                    const DropdownMenuItem(value: 'POT', child: Text('Main Pot')),
                    DropdownMenuItem(
                      value: 'PARTY',
                      child: Text(
                          'Party Fund (${LedgerMath.formatInr(detail.ledger.partyFund)})'),
                    ),
                  ],
                  onChanged: (v) =>
                      setState(() => _usePartyFund = v == 'PARTY'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    DropdownMenuItem(value: 'Stay', child: Text('Stay / Villa')),
                    DropdownMenuItem(
                        value: 'Travel', child: Text('Flights / Train / Cab')),
                    DropdownMenuItem(
                        value: 'Party', child: Text('Party / Dining')),
                    DropdownMenuItem(
                        value: 'Activity', child: Text('Activities')),
                  ],
                  onChanged: (v) => setState(() => _category = v ?? 'Stay'),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _submittingWdr ? null : _submitWithdrawal,
                  child: Text(_submittingWdr
                      ? 'Submitting...'
                      : 'Submit Withdrawal Request'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 3. APPROVAL QUEUE (IMAGE 2 RIGHT)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Approval Queue',
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                if (detail.withdrawals.isEmpty)
                  Text('No withdrawal requests yet.',
                      style: TextStyle(color: p.muted, fontSize: 13))
                else
                  ...detail.withdrawals.map((w) {
                    final tone = w.status == 'APPROVED'
                        ? BadgeTone.emerald
                        : (w.status == 'REJECTED'
                            ? BadgeTone.danger
                            : BadgeTone.warning);
                    final approvers =
                        w.votes.map((v) => v.adminName).join(', ');

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  w.title,
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              StatusBadge(label: w.status, tone: tone),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${LedgerMath.formatInr(w.amount)} • ${w.usePartyFund ? "Party Fund" : "Main Pot"}',
                            style: TextStyle(
                              color: p.emerald,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Approvals: ${w.approveCount}/${w.requiredApprovals}${approvers.isNotEmpty ? " ($approvers)" : ""}',
                            style: TextStyle(color: p.muted, fontSize: 12),
                          ),
                          if (detail.isAdmin && w.status == 'PENDING') ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                FilledButton(
                                  onPressed: () =>
                                      _voteWithdrawal(w.id, 'APPROVE'),
                                  child: Text(
                                      'Approve (${w.approveCount}/${w.requiredApprovals})'),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: () =>
                                      _voteWithdrawal(w.id, 'REJECT'),
                                  child: Text('Reject',
                                      style: TextStyle(color: p.danger)),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
