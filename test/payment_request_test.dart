import 'package:aircon_subs/domain/commands.dart';
import 'package:aircon_subs/domain/dates.dart';
import 'package:aircon_subs/domain/payment_request.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  PaymentRequest request({
    String phone = '0917 123 4567',
    PaymentMethod method = PaymentMethod.gcash,
    String walletNumber = '0998 765 4321',
  }) => PaymentRequest(
    firmName: 'Cool Breeze Aircon Services',
    householdName: 'Dela Cruz',
    householdPhone: phone,
    unitLabel: 'Sala',
    services: 4,
    amountCentavos: 240000,
    method: method,
    walletName: 'J. Santos',
    walletNumber: walletNumber,
    reference: paymentReference('B1'),
    dueOn: parseDate('2026-01-12')!,
  );

  group('Philippine mobile numbers', () {
    test('are normalised to the form a wa.me link needs', () {
      for (final raw in <String>[
        '09171234567',
        '0917 123 4567',
        '0917-123-4567',
        '+639171234567',
        '639171234567',
        '9171234567',
        '(0917) 123 4567',
      ]) {
        expect(normalisePhMobile(raw), '639171234567', reason: raw);
      }
    });

    test('anything else comes back as null rather than a broken link', () {
      for (final raw in <String>[
        '',
        '1234',
        '02 8123 4567', // a Metro Manila landline
        '0817123456',
        '09171234567890',
        'not a number',
      ]) {
        expect(normalisePhMobile(raw), isNull, reason: raw);
      }
    });
  });

  group('the message', () {
    test('names the amount, the unit, the wallet and the reference', () {
      final text = request().messageText;
      expect(text, contains('Cool Breeze Aircon Services'));
      expect(text, contains('Dela Cruz'));
      expect(text, contains('Sala'));
      expect(text, contains('4 cleanings prepaid'));
      expect(text, contains('PHP 2,400.00'));
      expect(text, contains('GCash'));
      expect(text, contains('J. Santos'));
      expect(text, contains('0998 765 4321'));
      expect(text, contains('ACS-B1'));
      expect(text, contains('12 Jan 2026'));
    });

    test('never says a payment is confirmed', () {
      final text = request().messageText.toLowerCase();
      expect(text.contains('confirmed'), isFalse);
      expect(text.contains('paid in full'), isFalse);
    });

    test('is plain ASCII, so no font is ever fetched to draw it', () {
      for (final unit in request().messageText.runes) {
        expect(unit, lessThanOrEqualTo(0x7F));
      }
    });

    test('a missing wallet number leaves a warning, not a blank line', () {
      final text = request(walletNumber: '').messageText;
      expect(text, contains('no GCash number is set in this app'));
      expect(text.contains('\n\n\nReference'), isFalse);
    });

    test('a cash request does not pretend to be a wallet transfer', () {
      final text = request(method: PaymentMethod.cash).messageText;
      expect(text, contains('Payment method: Cash'));
      expect(text.contains('Send via'), isFalse);
    });
  });

  group('links', () {
    test('a WhatsApp link carries the encoded message', () {
      final link = request().whatsAppLink!;
      expect(link, startsWith('https://wa.me/639171234567?text='));
      expect(link, contains('Cool%20Breeze'));
      expect(link.contains(' '), isFalse);
      expect(link.contains('\n'), isFalse);
    });

    test('an SMS link keeps the plus and the body', () {
      final link = request().smsLink!;
      expect(link, startsWith('sms:+639171234567?body='));
    });

    test('no mobile number means no link and a reason to show instead', () {
      final r = request(phone: '02 8123 4567');
      expect(r.whatsAppLink, isNull);
      expect(r.smsLink, isNull);
      expect(r.linkProblem, isNotNull);
      expect(r.linkProblem, contains('02 8123 4567'));
      expect(r.linkProblem, contains('Copy the message'));
    });

    test('an empty number says so rather than showing an empty bracket', () {
      expect(request(phone: '').linkProblem, contains('none recorded'));
    });
  });

  test('the reference is built from the block and nothing else', () {
    expect(paymentReference('B12'), 'ACS-B12');
    expect(paymentReference('b-12 '), 'ACS-B12');
  });
}
