class MilestoneItem {
  final int percent;
  final String title;
  final bool unlocked;
  final double targetAmount;

  const MilestoneItem({
    required this.percent,
    required this.title,
    required this.unlocked,
    required this.targetAmount,
  });

  factory MilestoneItem.fromJson(Map<String, dynamic> json) {
    return MilestoneItem(
      percent: (json['percent'] as num?)?.toInt() ?? 0,
      title: (json['title'] ?? '').toString(),
      unlocked: json['unlocked'] == true,
      targetAmount: (json['targetAmount'] as num?)?.toDouble() ?? 0,
    );
  }
}

class PotLedgerSummary {
  final double totalCollected;
  final double partyFund;
  final double spent;
  final double refunded;
  final double available;
  final double targetPot;
  final double progressPercent;
  final List<MilestoneItem> milestones;

  const PotLedgerSummary({
    required this.totalCollected,
    required this.partyFund,
    required this.spent,
    required this.refunded,
    required this.available,
    required this.targetPot,
    required this.progressPercent,
    required this.milestones,
  });

  factory PotLedgerSummary.fromJson(Map<String, dynamic> json) {
    final rawMilestones = (json['milestones'] as List<dynamic>? ?? []);
    return PotLedgerSummary(
      totalCollected: (json['totalCollected'] as num?)?.toDouble() ?? 0,
      partyFund: (json['partyFund'] as num?)?.toDouble() ?? 0,
      spent: (json['spent'] as num?)?.toDouble() ?? 0,
      refunded: (json['refunded'] as num?)?.toDouble() ?? 0,
      available: (json['available'] as num?)?.toDouble() ?? 0,
      targetPot: (json['targetPot'] as num?)?.toDouble() ?? 0,
      progressPercent: (json['progressPercent'] as num?)?.toDouble() ?? 0,
      milestones: rawMilestones
          .map((e) => MilestoneItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  static const empty = PotLedgerSummary(
    totalCollected: 0,
    partyFund: 0,
    spent: 0,
    refunded: 0,
    available: 0,
    targetPot: 0,
    progressPercent: 0,
    milestones: [],
  );
}

class PlanPollVote {
  final String userId;
  final String voterName;
  final String vote; // APPROVE | CHANGE_REQUESTED
  final String note;

  const PlanPollVote({
    required this.userId,
    required this.voterName,
    required this.vote,
    this.note = '',
  });

  factory PlanPollVote.fromJson(Map<String, dynamic> json) {
    return PlanPollVote(
      userId: (json['user_id'] ?? '').toString(),
      voterName: (json['voter_name'] ?? '').toString(),
      vote: (json['vote'] ?? 'APPROVE').toString(),
      note: (json['note'] ?? '').toString(),
    );
  }
}

class PlanPoll {
  final String id;
  final String creatorName;
  final int plannedMembers;
  final int totalMonths;
  final int monthlyAmount;
  final String startYearMonth;
  final String question;
  final String status; // OPEN | LOCKED
  final List<PlanPollVote> votes;

  const PlanPoll({
    required this.id,
    required this.creatorName,
    required this.plannedMembers,
    required this.totalMonths,
    required this.monthlyAmount,
    required this.startYearMonth,
    required this.question,
    required this.status,
    required this.votes,
  });

  bool get isLocked => status == 'LOCKED';
  int get approveCount => votes.where((v) => v.vote == 'APPROVE').length;

  factory PlanPoll.fromJson(Map<String, dynamic> json) {
    return PlanPoll(
      id: (json['id'] ?? '').toString(),
      creatorName: (json['creator_name'] ?? '').toString(),
      plannedMembers: (json['planned_members'] as num?)?.toInt() ?? 6,
      totalMonths: (json['total_months'] as num?)?.toInt() ?? 13,
      monthlyAmount: (json['monthly_amount'] as num?)?.toInt() ?? 3000,
      startYearMonth: (json['start_year_month'] ?? '2026-09').toString(),
      question: (json['question'] ?? '').toString(),
      status: (json['status'] ?? 'OPEN').toString(),
      votes: (json['votes'] as List<dynamic>? ?? [])
          .map((e) => PlanPollVote.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ChitMember {
  final String userId;
  final String name;
  final String email;
  final String phone;
  final String role; // ADMIN | MEMBER
  final String status; // ACTIVE | DROPPED
  final int joinedMonthIndex;
  final double refundAmount;
  final double forfeitedAmount;

  const ChitMember({
    required this.userId,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.status,
    this.joinedMonthIndex = 1,
    this.refundAmount = 0,
    this.forfeitedAmount = 0,
  });

  bool get isAdmin => role == 'ADMIN';
  bool get isActive => status == 'ACTIVE';

  factory ChitMember.fromJson(Map<String, dynamic> json) {
    return ChitMember(
      userId: (json['user_id'] ?? json['userId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      role: (json['role'] ?? 'MEMBER').toString(),
      status: (json['status'] ?? 'ACTIVE').toString(),
      joinedMonthIndex: (json['joined_month_index'] as num?)?.toInt() ?? 1,
      refundAmount: (json['refund_amount'] as num?)?.toDouble() ?? 0,
      forfeitedAmount: (json['forfeited_amount'] as num?)?.toDouble() ?? 0,
    );
  }
}

class LedgerEntry {
  final String id;
  final String entryType;
  final double amount;
  final String direction;
  final String bucket;
  final String note;
  final String actorName;
  final String createdAt;

  const LedgerEntry({
    required this.id,
    required this.entryType,
    required this.amount,
    required this.direction,
    required this.bucket,
    required this.note,
    required this.actorName,
    required this.createdAt,
  });

  factory LedgerEntry.fromJson(Map<String, dynamic> json) {
    return LedgerEntry(
      id: (json['id'] ?? '').toString(),
      entryType: (json['entry_type'] ?? '').toString(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      direction: (json['direction'] ?? 'IN').toString(),
      bucket: (json['bucket'] ?? 'POT').toString(),
      note: (json['note'] ?? '').toString(),
      actorName: (json['actor_name'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class TripChit {
  final String id;
  final String name;
  final String destination;
  final String inviteCode;
  final int monthlyAmount;
  final int totalMonths;
  final int plannedMembers;
  final bool planLocked;
  final String startYearMonth;
  final int dueDay;
  final int graceDays;
  final String lateFeeType;
  final double lateFeeAmount;
  final String dropoutRefundPolicy;
  final double dropoutDeductionPercent;
  final int dropoutFixedPenalty;
  final int requiredApprovals;
  final String upiId;
  final String upiName;
  final String dealId;
  final String dealTitle;
  final String status;
  final String myRole;
  final int activeMembers;
  final int currentMonth;
  final int myPastDuesCount;
  final String myCurrentMonthStatus;
  final PotLedgerSummary ledger;

  const TripChit({
    required this.id,
    required this.name,
    required this.destination,
    required this.inviteCode,
    required this.monthlyAmount,
    required this.totalMonths,
    this.plannedMembers = 6,
    this.planLocked = true,
    required this.startYearMonth,
    required this.dueDay,
    required this.graceDays,
    required this.lateFeeType,
    required this.lateFeeAmount,
    required this.dropoutRefundPolicy,
    required this.dropoutDeductionPercent,
    required this.dropoutFixedPenalty,
    required this.requiredApprovals,
    required this.upiId,
    required this.upiName,
    this.dealId = '',
    this.dealTitle = '',
    this.status = 'ACTIVE',
    this.myRole = 'MEMBER',
    this.activeMembers = 1,
    this.currentMonth = 1,
    this.myPastDuesCount = 0,
    this.myCurrentMonthStatus = 'DUE',
    this.ledger = PotLedgerSummary.empty,
  });

  bool get isAdmin => myRole == 'ADMIN';

  factory TripChit.fromJson(Map<String, dynamic> json) {
    return TripChit(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      destination: (json['destination'] ?? '').toString(),
      inviteCode: (json['invite_code'] ?? json['inviteCode'] ?? '').toString(),
      monthlyAmount: (json['monthly_amount'] as num?)?.toInt() ?? 0,
      totalMonths: (json['total_months'] as num?)?.toInt() ?? 13,
      plannedMembers: (json['planned_members'] as num?)?.toInt() ?? 6,
      planLocked: json['plan_locked'] == 1 || json['plan_locked'] == true,
      startYearMonth: (json['start_year_month'] ?? '').toString(),
      dueDay: (json['due_day'] as num?)?.toInt() ?? 5,
      graceDays: (json['grace_days'] as num?)?.toInt() ?? 5,
      lateFeeType: (json['late_fee_type'] ?? 'FIXED').toString(),
      lateFeeAmount: (json['late_fee_amount'] as num?)?.toDouble() ?? 0,
      dropoutRefundPolicy:
          (json['dropout_refund_policy'] ?? 'PERCENT_DEDUCTION').toString(),
      dropoutDeductionPercent:
          (json['dropout_deduction_percent'] as num?)?.toDouble() ?? 15,
      dropoutFixedPenalty:
          (json['dropout_fixed_penalty'] as num?)?.toInt() ?? 500,
      requiredApprovals: (json['required_approvals'] as num?)?.toInt() ?? 2,
      upiId: (json['upi_id'] ?? '').toString(),
      upiName: (json['upi_name'] ?? '').toString(),
      dealId: (json['deal_id'] ?? '').toString(),
      dealTitle: (json['deal_title'] ?? '').toString(),
      status: (json['status'] ?? 'ACTIVE').toString(),
      myRole: (json['my_role'] ?? json['myRole'] ?? 'MEMBER').toString(),
      activeMembers: (json['activeMembers'] as num?)?.toInt() ?? 1,
      currentMonth: (json['currentMonth'] as num?)?.toInt() ?? 1,
      myPastDuesCount: (json['myPastDuesCount'] as num?)?.toInt() ?? 0,
      myCurrentMonthStatus: (json['myCurrentMonthStatus'] ?? 'DUE').toString(),
      ledger: json['ledger'] is Map<String, dynamic>
          ? PotLedgerSummary.fromJson(json['ledger'] as Map<String, dynamic>)
          : PotLedgerSummary.empty,
    );
  }
}
