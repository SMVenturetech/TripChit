import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/upi_whatsapp_service.dart';
import '../state/auth_provider.dart';
import '../state/chit_provider.dart';
import '../state/deals_provider.dart';
import '../theme/app_palette.dart';
import '../utils/ledger_math.dart';
import '../widgets/matrix_grid.dart';
import '../widgets/milestone_progress.dart';
import '../widgets/pot_ledger_card.dart';
import 'chit_settings_screen.dart';
import 'deals_screen.dart';
import 'pay_installment_sheet.dart';
import 'target_calculator_tab.dart';
import 'withdrawals_tab.dart';

class ChitDetailScreen extends ConsumerStatefulWidget {
  final String chitId;
  const ChitDetailScreen({super.key, required this.chitId});

  @override
  ConsumerState<ChitDetailScreen> createState() => _ChitDetailScreenState();
}

class _ChitDetailScreenState extends ConsumerState<ChitDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  bool _initialTabSet = false;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  List<int> _computeMyCatchUpMonths(ChitDetailData detail, String myUserId) {
    final paidOrPending = detail.contributions
        .where((c) => c.userId == myUserId && (c.isPaid || c.isPending))
        .map((c) => c.monthIndex)
        .toSet();
    final missed = <int>[];
    for (int m = 1; m < detail.currentMonth; m++) {
      if (!paidOrPending.contains(m)) {
        missed.add(m);
      }
    }
    return missed;
  }

  void _openPaySheet(
      ChitDetailData detail, int monthIndex, String myUserId) async {
    final catchUp = _computeMyCatchUpMonths(detail, myUserId)
        .where((m) => m != monthIndex)
        .toList();
    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PayInstallmentSheet(
        chit: detail.chit,
        monthIndex: monthIndex,
        lateFee: monthIndex == detail.currentMonth ? detail.currentLateFee : 0,
        catchUpMonths: catchUp,
      ),
    );
    if (submitted == true) {
      ref.invalidate(chitDetailProvider(widget.chitId));
      ref.invalidate(chitsDashboardProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final detailAsync = ref.watch(chitDetailProvider(widget.chitId));
    final myUserId = ref.watch(authProvider).user?.id ?? '';

    return detailAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('TripChit')),
        body: Center(child: Text(err.toString())),
      ),
      data: (detail) {
        if (!_initialTabSet) {
          _initialTabSet = true;
          if (!detail.chit.planLocked) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _tabCtrl.index = 2; // Target Calculator + Plan Poll
            });
          }
        }

        final pendingVerifyCount = detail.pendingVerification.length;
        final pendingWdrCount =
            detail.withdrawals.where((w) => w.status == 'PENDING').length;
        final approvalBadgeCount = pendingVerifyCount + pendingWdrCount;
        final currentMonthLabel = LedgerMath.formatChitMonth(
            detail.chit.startYearMonth, detail.currentMonth);

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(detail.chit.name),
                Text(
                  detail.chit.planLocked
                      ? '${detail.chit.destination.isEmpty ? "Group Trip" : detail.chit.destination} • $currentMonthLabel'
                      : '${detail.chit.destination.isEmpty ? "Group Trip" : detail.chit.destination} • Planning Stage',
                  style: TextStyle(
                      color: p.muted, fontSize: 12, fontWeight: FontWeight.w500),
                ),
              ],
            ),
            actions: [
              TextButton.icon(
                icon: const Icon(Icons.hotel_outlined, size: 17),
                label: const Text('Deals'),
                onPressed: () {
                  syncDealsFromGroup(
                    ref,
                    chitId: detail.chit.id,
                    chitName: detail.chit.name,
                    destination: detail.chit.destination,
                    membersCount: detail.activeMembers,
                  );
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          const DealsScreen(embeddedStandalone: true),
                    ),
                  );
                },
              ),
            ],
            bottom: TabBar(
              controller: _tabCtrl,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                const Tab(text: 'Pot & Matrix'),
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Verify & Approvals'),
                      if (approvalBadgeCount > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: p.warningSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$approvalBadgeCount',
                            style: TextStyle(
                              color: p.warning,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Tab(text: 'Target Calculator'),
                const Tab(text: 'Rules & Squad'),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabCtrl,
            children: [
              RefreshIndicator(
                onRefresh: () async =>
                    ref.invalidate(chitDetailProvider(widget.chitId)),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  children: [
                    if (!detail.chit.planLocked) ...[
                      Card(
                        color: p.warningSoft,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Icon(Icons.lock_open_rounded, color: p.warning),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Plan not locked yet. Finalize duration, installment & Plan Poll in Target Calculator.',
                                  style: TextStyle(color: p.ink, fontSize: 12.5),
                                ),
                              ),
                              TextButton(
                                onPressed: () => _tabCtrl.animateTo(2),
                                child: const Text('Open'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    PotLedgerCard(
                      ledger: detail.ledger,
                      activeMembers: detail.activeMembers,
                      totalMonths: detail.chit.totalMonths,
                    ),
                    const SizedBox(height: 12),
                    MilestoneProgressCard(ledger: detail.ledger),
                    const SizedBox(height: 12),
                    MatrixGrid(
                      chit: detail.chit,
                      members: detail.members,
                      contributions: detail.contributions,
                      currentMonth: detail.currentMonth,
                      myUserId: myUserId,
                      onCellTap: (member, monthIndex, contrib) {
                        if (!detail.chit.planLocked) {
                          _tabCtrl.animateTo(2);
                          return;
                        }
                        if (member.userId == myUserId &&
                            (contrib == null || contrib.isRejected)) {
                          _openPaySheet(detail, monthIndex, myUserId);
                        } else if (contrib != null && contrib.isPending) {
                          _tabCtrl.animateTo(1);
                        } else if (contrib == null || contrib.isRejected) {
                          UpiWhatsappService.launchWhatsAppReminder(
                            phone: member.phone,
                            memberName: member.name,
                            chitName: detail.chit.name,
                            monthIndex: monthIndex,
                            baseAmount: detail.chit.monthlyAmount,
                            lateFee: monthIndex == detail.currentMonth
                                ? detail.currentLateFee.round()
                                : 0,
                            upiId: detail.chit.upiId,
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Recent Ledger Activity',
                              style: TextStyle(
                                  color: p.ink,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15),
                            ),
                            const SizedBox(height: 10),
                            if (detail.ledgerEntries.isEmpty)
                              Text('No verified entries yet.',
                                  style: TextStyle(color: p.muted, fontSize: 13)),
                            ...detail.ledgerEntries.take(10).map((e) {
                              final isIn = e.direction == 'IN';
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Icon(
                                      isIn
                                          ? Icons.arrow_downward_rounded
                                          : Icons.arrow_upward_rounded,
                                      size: 16,
                                      color: isIn ? p.emerald : p.danger,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            e.note.isNotEmpty
                                                ? e.note
                                                : e.entryType,
                                            style: TextStyle(
                                                color: p.ink,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600),
                                          ),
                                          Text(
                                            '${e.bucket} • ${e.actorName}',
                                            style: TextStyle(
                                                color: p.muted, fontSize: 11.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '${isIn ? "+" : "-"}${LedgerMath.formatInr(e.amount)}',
                                      style: TextStyle(
                                        color: isIn ? p.emerald : p.danger,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              WithdrawalsTab(detail: detail),
              TargetCalculatorTab(
                detail: detail,
                onPlanLocked: () => _tabCtrl.animateTo(0),
              ),
              ChitSettingsTab(detail: detail),
            ],
          ),
          floatingActionButton: detail.chit.planLocked
              ? FloatingActionButton.extended(
                  backgroundColor: p.emerald,
                  foregroundColor: p.emeraldOn,
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: Text('Pay $currentMonthLabel'),
                  onPressed: () =>
                      _openPaySheet(detail, detail.currentMonth, myUserId),
                )
              : null,
        );
      },
    );
  }
}
