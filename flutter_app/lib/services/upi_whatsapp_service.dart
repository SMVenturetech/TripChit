import 'package:url_launcher/url_launcher.dart';

class UpiWhatsappService {
  /// Builds standard NPCI UPI deep link URI.
  static Uri buildUpiUri({
    required String upiId,
    required String payeeName,
    required num amount,
    required String note,
  }) {
    return Uri(
      scheme: 'upi',
      host: 'pay',
      queryParameters: {
        'pa': upiId.trim(),
        'pn': payeeName.trim(),
        'am': amount.toStringAsFixed(0),
        'cu': 'INR',
        'tn': note.trim(),
      },
    );
  }

  static Future<bool> launchUpiPay({
    required String upiId,
    required String payeeName,
    required num amount,
    required String note,
  }) async {
    final uri = buildUpiUri(
      upiId: upiId,
      payeeName: payeeName,
      amount: amount,
      note: note,
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Uri buildWhatsAppReminderUri({
    String phone = '',
    required String memberName,
    required String chitName,
    required int monthIndex,
    required int baseAmount,
    required int lateFee,
    required String upiId,
  }) {
    final total = baseAmount + lateFee;
    final lateLine = lateFee > 0 ? ' (incl. ₹$lateFee late fee → Party Fund)' : '';
    final message =
        'Hi $memberName! Quick reminder from TripChit for *$chitName* — '
        'Month $monthIndex installment of *₹$total*$lateLine is due.\n\n'
        'Pay via UPI: `$upiId`\n'
        'Then upload your UTR + screenshot in TripChit so admins can verify.';

    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final formattedPhone = digits.length == 10 ? '91$digits' : digits;
    final path = formattedPhone.isNotEmpty ? '/$formattedPhone' : '/';

    return Uri.https('wa.me', path, {'text': message});
  }

  static Future<bool> launchWhatsAppReminder({
    String phone = '',
    required String memberName,
    required String chitName,
    required int monthIndex,
    required int baseAmount,
    required int lateFee,
    required String upiId,
  }) async {
    final uri = buildWhatsAppReminderUri(
      phone: phone,
      memberName: memberName,
      chitName: chitName,
      monthIndex: monthIndex,
      baseAmount: baseAmount,
      lateFee: lateFee,
      upiId: upiId,
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<bool> openExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
