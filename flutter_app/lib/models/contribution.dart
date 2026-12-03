class Contribution {
  final String id;
  final String chitId;
  final String userId;
  final String memberName;
  final int monthIndex;
  final double baseAmount;
  final double lateFeeAmount;
  final double totalAmount;
  final String utrNumber;
  final String screenshotData;
  final String note;
  final bool isUpfront;
  final String status; // PENDING_VERIFY | PAID | REJECTED
  final String rejectionReason;
  final String submittedAt;

  const Contribution({
    required this.id,
    required this.chitId,
    required this.userId,
    required this.memberName,
    required this.monthIndex,
    required this.baseAmount,
    required this.lateFeeAmount,
    required this.totalAmount,
    required this.utrNumber,
    required this.screenshotData,
    required this.note,
    this.isUpfront = false,
    required this.status,
    this.rejectionReason = '',
    this.submittedAt = '',
  });

  bool get isPaid => status == 'PAID';
  bool get isPending => status == 'PENDING_VERIFY';
  bool get isRejected => status == 'REJECTED';

  factory Contribution.fromJson(Map<String, dynamic> json) {
    return Contribution(
      id: (json['id'] ?? '').toString(),
      chitId: (json['chit_id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      memberName: (json['member_name'] ?? '').toString(),
      monthIndex: (json['month_index'] as num?)?.toInt() ?? 1,
      baseAmount: (json['base_amount'] as num?)?.toDouble() ?? 0,
      lateFeeAmount: (json['late_fee_amount'] as num?)?.toDouble() ?? 0,
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
      utrNumber: (json['utr_number'] ?? '').toString(),
      screenshotData: (json['screenshot_data'] ?? '').toString(),
      note: (json['note'] ?? '').toString(),
      isUpfront: json['is_upfront'] == 1 || json['is_upfront'] == true,
      status: (json['status'] ?? 'PENDING_VERIFY').toString(),
      rejectionReason: (json['rejection_reason'] ?? '').toString(),
      submittedAt: (json['submitted_at'] ?? '').toString(),
    );
  }
}
