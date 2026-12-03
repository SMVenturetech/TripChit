import 'package:intl/intl.dart';

class LedgerMath {
  static final _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final _monthLabel = DateFormat('MMM-yy');

  static String formatInr(num amount) => _inr.format(amount.round());

  /// Formats monthIndex (1-based) from startYearMonth ('YYYY-MM') as e.g. 'Sep-26'.
  static String formatChitMonth(String startYearMonth, int monthIndex) {
    final parts = startYearMonth.split('-');
    final now = DateTime.now();
    final startYear =
        parts.isNotEmpty ? (int.tryParse(parts[0]) ?? now.year) : now.year;
    final startMonth =
        parts.length > 1 ? (int.tryParse(parts[1]) ?? now.month) : now.month;
    final date = DateTime(startYear, startMonth + (monthIndex - 1), 1);
    return _monthLabel.format(date);
  }

  static double computeLateFee({
    required int monthlyAmount,
    required String lateFeeType,
    required double lateFeeAmount,
    required bool isPastGrace,
  }) {
    if (!isPastGrace || lateFeeAmount <= 0) return 0;
    if (lateFeeType == 'PERCENT') {
      return ((monthlyAmount * lateFeeAmount) / 100).roundToDouble();
    }
    return lateFeeAmount.roundToDouble();
  }

  static ({double refundAmount, double forfeitedToPartyFund}) computeDropoutRefund({
    required double principalPaid,
    required String policy,
    required double deductionPercent,
    required int fixedPenalty,
  }) {
    if (principalPaid <= 0) {
      return (refundAmount: 0, forfeitedToPartyFund: 0);
    }
    switch (policy) {
      case 'FULL_REFUND':
        return (refundAmount: principalPaid, forfeitedToPartyFund: 0);
      case 'FORFEIT_TO_POT':
        return (refundAmount: 0, forfeitedToPartyFund: principalPaid);
      case 'FIXED_PENALTY':
        final forfeit = principalPaid < fixedPenalty
            ? principalPaid
            : fixedPenalty.toDouble();
        return (
          refundAmount: (principalPaid - forfeit).clamp(0, principalPaid),
          forfeitedToPartyFund: forfeit,
        );
      case 'PERCENT_DEDUCTION':
      default:
        final forfeit = ((principalPaid * deductionPercent) / 100).roundToDouble();
        return (
          refundAmount: (principalPaid - forfeit).clamp(0, principalPaid),
          forfeitedToPartyFund: forfeit,
        );
    }
  }

  static ({
    double totalTargetPot,
    double perMemberTotal,
    double requiredMonthlyPerMember,
    double projectedPartyBuffer,
  }) computeDynamicTarget({
    required int members,
    required int months,
    required int monthlyAmount,
    double customTripGoal = 0,
    double currentPartyFund = 0,
  }) {
    final safeMembers = members < 1 ? 1 : members;
    final safeMonths = months < 1 ? 1 : months;
    final chitPot = (safeMembers * safeMonths * monthlyAmount).toDouble();
    final targetPot = customTripGoal > 0 ? customTripGoal : chitPot;
    final perMember = targetPot / safeMembers;
    final requiredMonthly = perMember / safeMonths;
    return (
      totalTargetPot: targetPot,
      perMemberTotal: perMember,
      requiredMonthlyPerMember: requiredMonthly,
      projectedPartyBuffer: currentPartyFund,
    );
  }
}
