import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/chit.dart';
import '../services/upi_whatsapp_service.dart';
import '../state/auth_provider.dart';
import '../theme/app_palette.dart';
import '../utils/ledger_math.dart';

class PayInstallmentSheet extends ConsumerStatefulWidget {
  final TripChit chit;
  final int monthIndex;
  final double lateFee;
  final List<int> catchUpMonths;

  const PayInstallmentSheet({
    super.key,
    required this.chit,
    required this.monthIndex,
    required this.lateFee,
    this.catchUpMonths = const [],
  });

  @override
  ConsumerState<PayInstallmentSheet> createState() =>
      _PayInstallmentSheetState();
}

class _PayInstallmentSheetState extends ConsumerState<PayInstallmentSheet> {
  final _utrCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  late Set<int> _selectedMonths;
  String _screenshotDataUri = '';
  String? _screenshotName;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedMonths = {widget.monthIndex, ...widget.catchUpMonths};
  }

  @override
  void dispose() {
    _utrCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickScreenshot() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 960,
      imageQuality: 60,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (bytes.length > 520 * 1024) {
      setState(() => _error = 'Image exceeds 500KB after compression.');
      return;
    }
    setState(() {
      _error = null;
      _screenshotName = picked.name;
      _screenshotDataUri = 'data:image/jpeg;base64,${base64Encode(bytes)}';
    });
  }

  Future<void> _submitProof() async {
    if (_selectedMonths.isEmpty) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final sortedMonths = _selectedMonths.toList()..sort();
    final hasUpfrontCatchup = widget.catchUpMonths
        .any((m) => _selectedMonths.contains(m));

    try {
      await ref
          .read(authProvider)
          .client
          .post('/api/chits/${widget.chit.id}/contributions', {
        'monthIndices': sortedMonths,
        'isUpfront': hasUpfrontCatchup,
        'utrNumber': _utrCtrl.text.trim(),
        'screenshotData': _screenshotDataUri,
        'note': _noteCtrl.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hasLateCatchup = widget.catchUpMonths.isNotEmpty;
    final sortedSelected = _selectedMonths.toList()..sort();
    final baseSum = sortedSelected.length * widget.chit.monthlyAmount;
    final appliedLateFee =
        sortedSelected.contains(widget.monthIndex) && !widget.catchUpMonths.contains(widget.monthIndex)
            ? widget.lateFee
            : 0.0;
    final total = baseSum + appliedLateFee;
    final monthLabel = LedgerMath.formatChitMonth(
        widget.chit.startYearMonth, widget.monthIndex);
    final note = sortedSelected.length > 1
        ? '${widget.chit.name} Upfront (${sortedSelected.length}M)'
        : '${widget.chit.name} $monthLabel';
    final upiUri = UpiWhatsappService.buildUpiUri(
      upiId: widget.chit.upiId,
      payeeName: widget.chit.upiName,
      amount: total,
      note: note,
    );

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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              sortedSelected.length > 1
                  ? 'Pay ${sortedSelected.length} Months Upfront'
                  : 'Pay $monthLabel Installment',
              style: TextStyle(
                color: p.ink,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              appliedLateFee > 0
                  ? '${LedgerMath.formatInr(baseSum)} + ${LedgerMath.formatInr(appliedLateFee)} late fee (to Party Fund) = ${LedgerMath.formatInr(total)}'
                  : 'Total payable: ${LedgerMath.formatInr(total)}',
              style: TextStyle(
                color: appliedLateFee > 0 ? p.warning : p.emerald,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
            if (hasLateCatchup) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.infoSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Late-Joiner Upfront Catch-Up Months',
                      style: TextStyle(
                        color: p.info,
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: {...widget.catchUpMonths, widget.monthIndex}
                          .map((m) {
                        final selected = _selectedMonths.contains(m);
                        final lbl = LedgerMath.formatChitMonth(
                            widget.chit.startYearMonth, m);
                        return FilterChip(
                          label: Text(lbl),
                          selected: selected,
                          onSelected: (v) {
                            setState(() {
                              if (v) {
                                _selectedMonths.add(m);
                              } else if (_selectedMonths.length > 1) {
                                _selectedMonths.remove(m);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              icon: const Icon(Icons.account_balance_rounded),
              label: Text('Pay ${LedgerMath.formatInr(total)} via UPI App'),
              onPressed: () async {
                final ok = await UpiWhatsappService.launchUpiPay(
                  upiId: widget.chit.upiId,
                  payeeName: widget.chit.upiName,
                  amount: total,
                  note: note,
                );
                if (!ok && mounted) {
                  setState(() => _error =
                      'No UPI app found; scan the QR or copy UPI ID below.');
                }
              },
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: QrImageView(
                      data: upiUri.toString(),
                      size: 86,
                      backgroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('QR / Manual Copy Fallback',
                            style: TextStyle(
                                color: p.ink,
                                fontWeight: FontWeight.w700,
                                fontSize: 13)),
                        const SizedBox(height: 4),
                        Text(widget.chit.upiId,
                            style: TextStyle(color: p.muted, fontSize: 12.5)),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.copy_rounded, size: 15),
                          label: const Text('Copy UPI ID'),
                          onPressed: () {
                            Clipboard.setData(
                                ClipboardData(text: widget.chit.upiId));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('UPI ID copied to clipboard')),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Submit Proof for Admin Verification',
              style: TextStyle(
                  color: p.ink, fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _utrCtrl,
              decoration: const InputDecoration(
                labelText: 'UTR / UPI Transaction Reference *',
                hintText: 'e.g. 432918273645',
                prefixIcon: Icon(Icons.receipt_long_outlined),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.upload_file_rounded),
              label: Text(_screenshotName == null
                  ? 'Attach Payment Screenshot'
                  : 'Attached: $_screenshotName'),
              onPressed: _pickScreenshot,
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: p.danger, fontSize: 12.5)),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _submitting ? null : _submitProof,
              child: Text(
                  _submitting ? 'Submitting...' : 'Submit UTR for Verification'),
            ),
          ],
        ),
      ),
    );
  }
}
