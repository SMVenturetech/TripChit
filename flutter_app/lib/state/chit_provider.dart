import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/chit.dart';
import '../models/contribution.dart';
import '../models/withdrawal.dart';
import 'auth_provider.dart';

class ChitsDashboardData {
  final int pastDuesCount;
  final int currentPendingCount;
  final List<TripChit> chits;

  const ChitsDashboardData({
    required this.pastDuesCount,
    required this.currentPendingCount,
    required this.chits,
  });
}

class ChitDetailData {
  final TripChit chit;
  final String myRole;
  final String myStatus;
  final int activeMembers;
  final int adminCount;
  final int currentMonth;
  final bool currentIsPastGrace;
  final double currentLateFee;
  final PotLedgerSummary ledger;
  final PlanPoll? planPoll;
  final List<ChitMember> members;
  final List<Contribution> contributions;
  final List<LedgerEntry> ledgerEntries;
  final List<WithdrawalRequest> withdrawals;

  const ChitDetailData({
    required this.chit,
    required this.myRole,
    required this.myStatus,
    required this.activeMembers,
    required this.adminCount,
    required this.currentMonth,
    required this.currentIsPastGrace,
    required this.currentLateFee,
    required this.ledger,
    this.planPoll,
    required this.members,
    required this.contributions,
    required this.ledgerEntries,
    required this.withdrawals,
  });

  bool get isAdmin => myRole == 'ADMIN';

  List<Contribution> get pendingVerification =>
      contributions.where((c) => c.isPending).toList();
}

final chitsDashboardProvider = FutureProvider<ChitsDashboardData>((ref) async {
  final auth = ref.watch(authProvider);
  if (!auth.isAuthenticated) {
    return const ChitsDashboardData(
      pastDuesCount: 0,
      currentPendingCount: 0,
      chits: [],
    );
  }
  final res = await auth.client.get('/api/chits');
  final raw = res['chits'] as List<dynamic>? ?? [];
  final dues = (res['duesSummary'] as Map<String, dynamic>?) ?? {};
  return ChitsDashboardData(
    pastDuesCount: (dues['pastDuesCount'] as num?)?.toInt() ?? 0,
    currentPendingCount: (dues['currentPendingCount'] as num?)?.toInt() ?? 0,
    chits: raw.map((e) => TripChit.fromJson(e as Map<String, dynamic>)).toList(),
  );
});

final chitsListProvider = FutureProvider<List<TripChit>>((ref) async {
  final dash = await ref.watch(chitsDashboardProvider.future);
  return dash.chits;
});

final chitDetailProvider =
    FutureProvider.family<ChitDetailData, String>((ref, chitId) async {
  final auth = ref.watch(authProvider);
  final client = auth.client;

  final results = await Future.wait([
    client.get('/api/chits/$chitId'),
    client.get('/api/chits/$chitId/withdrawals'),
  ]);

  final detail = results[0];
  final wdrData = results[1];

  final chitJson = detail['chit'] as Map<String, dynamic>;
  chitJson['ledger'] = detail['ledger'];
  chitJson['my_role'] = detail['myRole'];
  chitJson['activeMembers'] = detail['activeMembers'];
  chitJson['currentMonth'] = detail['currentMonth'];

  final lateInfo =
      (detail['currentLateFeeInfo'] as Map<String, dynamic>?) ?? {};

  return ChitDetailData(
    chit: TripChit.fromJson(chitJson),
    myRole: (detail['myRole'] ?? 'MEMBER').toString(),
    myStatus: (detail['myStatus'] ?? 'ACTIVE').toString(),
    activeMembers: (detail['activeMembers'] as num?)?.toInt() ?? 1,
    adminCount: (detail['adminCount'] as num?)?.toInt() ?? 1,
    currentMonth: (detail['currentMonth'] as num?)?.toInt() ?? 1,
    currentIsPastGrace: lateInfo['isPastGrace'] == true,
    currentLateFee: (lateInfo['lateFee'] as num?)?.toDouble() ?? 0,
    ledger: PotLedgerSummary.fromJson(detail['ledger'] as Map<String, dynamic>),
    planPoll: detail['planPoll'] is Map<String, dynamic>
        ? PlanPoll.fromJson(detail['planPoll'] as Map<String, dynamic>)
        : null,
    members: (detail['members'] as List<dynamic>? ?? [])
        .map((e) => ChitMember.fromJson(e as Map<String, dynamic>))
        .toList(),
    contributions: (detail['contributions'] as List<dynamic>? ?? [])
        .map((e) => Contribution.fromJson(e as Map<String, dynamic>))
        .toList(),
    ledgerEntries: (detail['ledgerEntries'] as List<dynamic>? ?? [])
        .map((e) => LedgerEntry.fromJson(e as Map<String, dynamic>))
        .toList(),
    withdrawals: (wdrData['withdrawals'] as List<dynamic>? ?? [])
        .map((e) => WithdrawalRequest.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
});
