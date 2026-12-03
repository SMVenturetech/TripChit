import 'package:flutter_test/flutter_test.dart';
import 'package:tripchit/services/upi_whatsapp_service.dart';
import 'package:tripchit/utils/ledger_math.dart';

void main() {
  group('LedgerMath', () {
    test('formats chit month index as calendar MMM-yy label', () {
      expect(LedgerMath.formatChitMonth('2026-09', 1), 'Sep-26');
      expect(LedgerMath.formatChitMonth('2026-09', 4), 'Dec-26');
      expect(LedgerMath.formatChitMonth('2026-09', 13), 'Sep-27');
    });

    test('computes fixed and percent late fees only past grace', () {
      expect(
        LedgerMath.computeLateFee(
          monthlyAmount: 3000,
          lateFeeType: 'FIXED',
          lateFeeAmount: 150,
          isPastGrace: false,
        ),
        0,
      );
      expect(
        LedgerMath.computeLateFee(
          monthlyAmount: 3000,
          lateFeeType: 'FIXED',
          lateFeeAmount: 150,
          isPastGrace: true,
        ),
        150,
      );
      expect(
        LedgerMath.computeLateFee(
          monthlyAmount: 4000,
          lateFeeType: 'PERCENT',
          lateFeeAmount: 5,
          isPastGrace: true,
        ),
        200,
      );
    });

    test('computes drop-out refund and Party Fund forfeit across policies', () {
      final pct = LedgerMath.computeDropoutRefund(
        principalPaid: 10000,
        policy: 'PERCENT_DEDUCTION',
        deductionPercent: 15,
        fixedPenalty: 500,
      );
      expect(pct.refundAmount, 8500);
      expect(pct.forfeitedToPartyFund, 1500);

      final full = LedgerMath.computeDropoutRefund(
        principalPaid: 10000,
        policy: 'FULL_REFUND',
        deductionPercent: 15,
        fixedPenalty: 500,
      );
      expect(full.refundAmount, 10000);
      expect(full.forfeitedToPartyFund, 0);

      final forfeit = LedgerMath.computeDropoutRefund(
        principalPaid: 10000,
        policy: 'FORFEIT_TO_POT',
        deductionPercent: 15,
        fixedPenalty: 500,
      );
      expect(forfeit.refundAmount, 0);
      expect(forfeit.forfeitedToPartyFund, 10000);
    });

    test('computes dynamic target pot for 13-month squad', () {
      final target = LedgerMath.computeDynamicTarget(
        members: 6,
        months: 13,
        monthlyAmount: 3000,
      );
      expect(target.totalTargetPot, 234000);
      expect(target.perMemberTotal, 39000);
      expect(target.requiredMonthlyPerMember, 3000);
    });
  });

  group('UpiWhatsappService', () {
    test('builds valid UPI and WhatsApp reminder URIs', () {
      final upi = UpiWhatsappService.buildUpiUri(
        upiId: 'squad@okaxis',
        payeeName: 'TripChit Pool',
        amount: 3150,
        note: 'Goa M4',
      );
      expect(upi.scheme, 'upi');
      expect(upi.host, 'pay');
      expect(upi.queryParameters['pa'], 'squad@okaxis');
      expect(upi.queryParameters['am'], '3150');

      final wa = UpiWhatsappService.buildWhatsAppReminderUri(
        phone: '9876543210',
        memberName: 'Kabir',
        chitName: 'Konkan 13M',
        monthIndex: 4,
        baseAmount: 3000,
        lateFee: 150,
        upiId: 'squad@okaxis',
      );
      expect(wa.host, 'wa.me');
      expect(wa.path, '/919876543210');
      expect(wa.queryParameters['text'], contains('₹3150'));
    });
  });
}
