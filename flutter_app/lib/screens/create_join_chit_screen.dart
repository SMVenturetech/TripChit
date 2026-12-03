import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/auth_provider.dart';
import '../state/chit_provider.dart';
import '../theme/app_palette.dart';
import 'chit_detail_screen.dart';

class CreateJoinChitScreen extends ConsumerStatefulWidget {
  final String? presetDealId;
  final String? presetDealTitle;
  final String? presetDestination;
  final int? presetPerPersonPrice;

  const CreateJoinChitScreen({
    super.key,
    this.presetDealId,
    this.presetDealTitle,
    this.presetDestination,
    this.presetPerPersonPrice,
  });

  @override
  ConsumerState<CreateJoinChitScreen> createState() =>
      _CreateJoinChitScreenState();
}

class _CreateJoinChitScreenState extends ConsumerState<CreateJoinChitScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  final _nameCtrl = TextEditingController();
  final _destCtrl = TextEditingController();
  final _upiIdCtrl = TextEditingController();
  final _memberEmailCtrl = TextEditingController();
  final List<String> _memberEmails = [];
  final _inviteCtrl = TextEditingController();

  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    if (widget.presetDestination != null) {
      _destCtrl.text = widget.presetDestination!;
      _nameCtrl.text = '${widget.presetDestination!} Trip';
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _nameCtrl.dispose();
    _destCtrl.dispose();
    _upiIdCtrl.dispose();
    _memberEmailCtrl.dispose();
    _inviteCtrl.dispose();
    super.dispose();
  }

  void _addMemberEmail() {
    final email = _memberEmailCtrl.text.trim().toLowerCase();
    if (!email.contains('@')) return;
    if (!_memberEmails.contains(email)) {
      setState(() {
        _memberEmails.add(email);
        _memberEmailCtrl.clear();
      });
    }
  }

  Future<void> _createChit() async {
    if (_memberEmailCtrl.text.trim().contains('@')) {
      _addMemberEmail();
    }
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Please enter a Trip Name');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final presetMonthly = widget.presetPerPersonPrice != null
          ? (widget.presetPerPersonPrice! / 13 / 100).ceil() * 100
          : 3000;
      final res = await ref.read(authProvider).client.post('/api/chits', {
        'name': _nameCtrl.text.trim(),
        'destination': _destCtrl.text.trim(),
        'monthlyAmount': presetMonthly,
        'totalMonths': 13,
        'plannedMembers': (_memberEmails.length + 1).clamp(2, 24),
        'planLocked': false,
        'upiId': _upiIdCtrl.text.trim(),
        'memberEmails': _memberEmails,
        if (widget.presetDealId != null) 'dealId': widget.presetDealId,
        if (widget.presetDealTitle != null) 'dealTitle': widget.presetDealTitle,
      });
      ref.invalidate(chitsDashboardProvider);
      final chitId = (res['id'] ?? '').toString();
      if (mounted) {
        if (chitId.isNotEmpty) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => ChitDetailScreen(chitId: chitId)),
          );
        } else {
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _joinChit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(authProvider)
          .client
          .post('/api/chits/join', {'inviteCode': _inviteCtrl.text.trim()});
      ref.invalidate(chitsDashboardProvider);
      final chitId = (res['chitId'] ?? '').toString();
      if (mounted) {
        if (chitId.isNotEmpty) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => ChitDetailScreen(chitId: chitId)),
          );
        } else {
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Create or Join Trip Chit'),
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(text: 'Create Trip Chit'),
            Tab(text: 'Join by Code'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (widget.presetDealTitle != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.emeraldSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Linked Deal: ${widget.presetDealTitle}',
                      style: TextStyle(
                        color: p.emerald,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Trip Name',
                  hintText: 'e.g. Manali Trip',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _destCtrl,
                decoration: const InputDecoration(
                  labelText: 'Destination',
                  hintText: 'e.g. Manali & Kasol',
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Add Squad Members by Email',
                style: TextStyle(
                    color: p.ink, fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _memberEmailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      onSubmitted: (_) => _addMemberEmail(),
                      decoration: const InputDecoration(
                        labelText: 'Friend Email',
                        hintText: 'friend@example.com',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _addMemberEmail,
                    child: const Text('Add'),
                  ),
                ],
              ),
              if (_memberEmails.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _memberEmails
                      .map((email) => Chip(
                            label: Text(email,
                                style: const TextStyle(fontSize: 12)),
                            onDeleted: () =>
                                setState(() => _memberEmails.remove(email)),
                          ))
                      .toList(),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _upiIdCtrl,
                decoration: const InputDecoration(
                  labelText: 'Pool UPI ID (optional, can set before locking)',
                  hintText: 'e.g. squadpool@okaxis',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Next step: Use the Target Calculator inside the group to set members, months & monthly installment, run the Plan Poll, and lock it.',
                style: TextStyle(color: p.muted, fontSize: 12.5),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: p.danger)),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _submitting ? null : _createChit,
                child: Text(_submitting
                    ? 'Creating...'
                    : 'Create Trip & Open Calculator'),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _inviteCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Invite Code (e.g. GOA2027)',
                    prefixIcon: Icon(Icons.qr_code_rounded),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: p.danger)),
                ],
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _submitting ? null : _joinChit,
                  child: Text(_submitting ? 'Joining...' : 'Join Trip Chit'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
