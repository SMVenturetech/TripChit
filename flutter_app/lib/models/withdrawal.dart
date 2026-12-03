class WithdrawalVote {
  final String adminUserId;
  final String adminName;
  final String decision; // APPROVE | REJECT
  final String comment;

  const WithdrawalVote({
    required this.adminUserId,
    required this.adminName,
    required this.decision,
    this.comment = '',
  });

  factory WithdrawalVote.fromJson(Map<String, dynamic> json) {
    return WithdrawalVote(
      adminUserId: (json['admin_user_id'] ?? '').toString(),
      adminName: (json['admin_name'] ?? '').toString(),
      decision: (json['decision'] ?? 'APPROVE').toString(),
      comment: (json['comment'] ?? '').toString(),
    );
  }
}

class WithdrawalRequest {
  final String id;
  final String chitId;
  final String requestedBy;
  final String requesterName;
  final String title;
  final String category;
  final String vendorUpi;
  final double amount;
  final bool usePartyFund;
  final String status; // PENDING | APPROVED | REJECTED
  final int requiredApprovals;
  final int approveCount;
  final int rejectCount;
  final List<WithdrawalVote> votes;
  final String createdAt;

  const WithdrawalRequest({
    required this.id,
    required this.chitId,
    required this.requestedBy,
    required this.requesterName,
    required this.title,
    required this.category,
    required this.vendorUpi,
    required this.amount,
    required this.usePartyFund,
    required this.status,
    required this.requiredApprovals,
    required this.approveCount,
    required this.rejectCount,
    required this.votes,
    required this.createdAt,
  });

  factory WithdrawalRequest.fromJson(Map<String, dynamic> json) {
    final rawVotes = (json['votes'] as List<dynamic>? ?? []);
    return WithdrawalRequest(
      id: (json['id'] ?? '').toString(),
      chitId: (json['chit_id'] ?? '').toString(),
      requestedBy: (json['requested_by'] ?? '').toString(),
      requesterName: (json['requester_name'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      category: (json['category'] ?? 'Stay').toString(),
      vendorUpi: (json['vendor_upi'] ?? '').toString(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      usePartyFund: json['use_party_fund'] == 1 || json['use_party_fund'] == true,
      status: (json['status'] ?? 'PENDING').toString(),
      requiredApprovals: (json['required_approvals'] as num?)?.toInt() ?? 2,
      approveCount: (json['approveCount'] as num?)?.toInt() ?? 0,
      rejectCount: (json['rejectCount'] as num?)?.toInt() ?? 0,
      votes: rawVotes
          .map((v) => WithdrawalVote.fromJson(v as Map<String, dynamic>))
          .toList(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}
