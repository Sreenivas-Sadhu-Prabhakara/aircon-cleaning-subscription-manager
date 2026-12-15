/// Preparing a payment request. **This tool cannot collect money.**
///
/// It has no connection to GCash, to Maya, to a bank or to anything else. What
/// it does is write out the request - who owes what, for which unit, under
/// which reference - and hand it to the operator to send from their own phone,
/// through their own WhatsApp or SMS. The household then pays in their own
/// wallet app.
///
/// Because of that, nothing in this app can ever know that a payment arrived.
/// A payment becomes a record only when a named person marks it paid and types
/// the reference they were given, and the app says *marked paid by Nards on
/// 15 Dec 2026, ref 0012345678* - never *payment confirmed*.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'commands.dart';
import 'dates.dart';
import 'money.dart';

/// A Philippine mobile number in the shape `wa.me` wants: `639XXXXXXXXX`.
///
/// Accepts `09XX XXX XXXX`, `+639XXXXXXXXX`, `639XXXXXXXXX`, `9XXXXXXXXX`,
/// with spaces, dashes and brackets. Returns `null` for anything else -
/// including a landline - so the UI can say the number was not recognised
/// instead of building a link that silently goes nowhere.
String? normalisePhMobile(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.startsWith('+')) digits = digits.substring(1);
  if (digits.startsWith('0')) {
    digits = '63${digits.substring(1)}';
  } else if (digits.length == 10 && digits.startsWith('9')) {
    digits = '63$digits';
  }
  return RegExp(r'^639\d{9}$').hasMatch(digits) ? digits : null;
}

/// What a request is for and who it goes to.
class PaymentRequest {
  const PaymentRequest({
    required this.firmName,
    required this.householdName,
    required this.householdPhone,
    required this.unitLabel,
    required this.services,
    required this.amountCentavos,
    required this.method,
    required this.walletName,
    required this.walletNumber,
    required this.reference,
    required this.dueOn,
  });

  final String firmName;
  final String householdName;
  final String householdPhone;
  final String unitLabel;

  /// How many cleanings the money buys.
  final int services;

  final int amountCentavos;
  final PaymentMethod method;

  /// The account name the household should see in their wallet app, as the
  /// firm typed it in settings. The app cannot check it.
  final String walletName;

  /// The firm's own GCash or Maya number, as the firm typed it in settings.
  final String walletNumber;

  /// The reference the household should put on the transfer, so that what
  /// comes back can be matched to this block.
  final String reference;

  /// The day the firm is asking to be paid by. The firm's own terms.
  final DateTime dueOn;

  /// The message, ready to be copied or opened in a chat app.
  ///
  /// ASCII only, because it ends up inside a `wa.me` URL and inside a Flutter
  /// text widget; see test/ascii_strings_test.dart.
  String get messageText {
    final lines = <String>[
      'Hi $householdName, this is $firmName.',
      '',
      'Aircon cleaning - $unitLabel',
      '$services cleaning${services == 1 ? '' : 's'} prepaid',
      'Amount: ${formatPesos(amountCentavos)}',
      'Please pay by: ${formatDateHuman(dueOn)}',
      '',
      if (method.isEWallet) ...<String>[
        'Send via ${method.label} to:',
        if (walletName.isNotEmpty) '  $walletName',
        if (walletNumber.isNotEmpty)
          '  $walletNumber'
        else
          '  [no ${method.label} number is set in this app - put yours in '
              'Settings before sending this]',
      ] else ...<String>[
        'Payment method: ${method.label}',
        if (walletNumber.isNotEmpty) '  $walletNumber',
      ],
      'Reference to put on the payment: $reference',
      '',
      'Please send us the ${method.isEWallet ? '${method.label} reference '
                    'number' : 'receipt details'} after paying, so we can record '
          'it against your cleanings.',
    ];
    return lines.join('\n');
  }

  /// A `wa.me` link the operator taps on their own device, or `null` when the
  /// household's number is not a Philippine mobile.
  ///
  /// This app opens nothing and sends nothing: the operator's own WhatsApp
  /// does, with the message already written, and they press send.
  String? get whatsAppLink {
    final number = normalisePhMobile(householdPhone);
    if (number == null) return null;
    return 'https://wa.me/$number?text=${Uri.encodeComponent(messageText)}';
  }

  /// An `sms:` link, for a household that does not use WhatsApp.
  String? get smsLink {
    final number = normalisePhMobile(householdPhone);
    if (number == null) return null;
    return 'sms:+$number?body=${Uri.encodeComponent(messageText)}';
  }

  /// Why no link could be built, for the UI to show instead of a dead button.
  String? get linkProblem => normalisePhMobile(householdPhone) == null
      ? 'This household has no Philippine mobile number on file '
            '(${householdPhone.isEmpty ? 'none recorded' : householdPhone}), '
            'so no WhatsApp or SMS link can be built. Copy the message instead.'
      : null;
}

/// The reference a household should quote when they pay.
///
/// `ACS-<block id>`, upper case, letters and digits only. It is this tool's
/// own reference, not a bank's and not a wallet's: it exists so that a
/// transfer can be matched back to one prepaid block by hand.
String paymentReference(String blockId) {
  final cleaned = blockId.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  return 'ACS-$cleaned';
}
