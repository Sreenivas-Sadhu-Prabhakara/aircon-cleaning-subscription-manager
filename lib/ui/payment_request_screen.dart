import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/commands.dart';
import '../domain/dates.dart';
import '../domain/money.dart';
import '../domain/payment_request.dart';
import 'action_sheets.dart';
import 'app_scope.dart';
import 'forms.dart';

/// Prepares a payment request for one prepaid block.
///
/// The app writes the message. The operator sends it, from their own phone,
/// through their own WhatsApp or SMS. Nothing here moves money and nothing
/// here can tell whether the money arrived.
class PaymentRequestScreen extends StatefulWidget {
  const PaymentRequestScreen({required this.blockId, super.key});

  final String blockId;

  @override
  State<PaymentRequestScreen> createState() => _PaymentRequestScreenState();
}

class _PaymentRequestScreenState extends State<PaymentRequestScreen> {
  PaymentMethod _method = PaymentMethod.gcash;
  String? _launchProblem;

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final view = store.view;
    final settings = store.settings;
    final state = view.block(widget.blockId);
    if (state == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Payment request')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: NoticeBanner(
            severe: true,
            title: 'Not in the register',
            text: 'This block is no longer in the replayed register.',
          ),
        ),
      );
    }
    final block = state.block;
    final household = view.household(block.householdId);
    final unit = view.unit(block.unitId);
    final outstanding = (block.priceCentavos - state.collectedCentavos).clamp(
      0,
      block.priceCentavos,
    );
    final walletNumber = settings.walletNumberFor(_method);
    final request = PaymentRequest(
      firmName: settings.firmName.isEmpty
          ? 'your aircon cleaning service'
          : settings.firmName,
      householdName: household?.name ?? block.householdId,
      householdPhone: household?.phone ?? '',
      unitLabel: unit?.label ?? block.unitId,
      services: state.servicesPaidFor,
      amountCentavos: outstanding == 0 ? block.priceCentavos : outstanding,
      method: _method,
      walletName: settings.walletName,
      walletNumber: walletNumber,
      reference: paymentReference(block.id),
      dueOn: addDays(todayLocal(), settings.paymentTermsDays),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Payment request')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
        children: <Widget>[
          const NoticeBanner(
            severe: true,
            title: 'This app cannot collect money',
            text:
                'It prepares the request and you send it yourself. The '
                'household pays in their own GCash or Maya app. This app never '
                'sees that payment, so a payment only becomes a record when '
                'someone marks it paid and types the reference.',
          ),
          SectionCard(
            title: 'What is being asked for',
            children: <Widget>[
              FactRow(
                'Block',
                '${block.id} - ${unit?.label ?? block.unitId}',
                note:
                    '${state.servicesPaidFor} cleanings for '
                    '${formatPesos(block.priceCentavos)}',
              ),
              MoneyRow('Marked paid so far', state.collectedCentavos),
              MoneyRow(
                'Still to collect',
                outstanding,
                emphasise: true,
                note: outstanding == 0
                    ? 'Nothing outstanding. The request below is for the full '
                          'block price, in case you are asking again.'
                    : null,
              ),
              FactRow(
                'Reference',
                paymentReference(block.id),
                note:
                    'This tool\'s own reference, so a transfer can be '
                    'matched back to this block by hand.',
              ),
            ],
          ),
          SectionCard(
            title: 'Send it',
            children: <Widget>[
              ChoiceRow<PaymentMethod>(
                label: 'Wallet to ask for',
                value: _method,
                items: <DropdownMenuItem<PaymentMethod>>[
                  for (final method in PaymentMethod.values)
                    DropdownMenuItem<PaymentMethod>(
                      value: method,
                      child: Text(method.label),
                    ),
                ],
                onChanged: (method) => setState(() {
                  _method = method;
                  _launchProblem = null;
                }),
                help:
                    'GCash and Maya are run by e-money issuers supervised by '
                    'the Bangko Sentral ng Pilipinas. This app states no '
                    'wallet limit or fee: check those with the provider.',
              ),
              if (_method.isEWallet && walletNumber.isEmpty)
                NoticeBanner(
                  severe: true,
                  title: 'No ${_method.label} number is set',
                  text:
                      'Put your own ${_method.label} number in Settings. '
                      'This app will not guess one, and a request without a '
                      'number cannot be paid.',
                ),
              if (request.linkProblem != null)
                NoticeBanner(severe: true, text: request.linkProblem!),
              if (_launchProblem != null)
                NoticeBanner(severe: true, text: _launchProblem!),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  FilledButton.icon(
                    onPressed: request.whatsAppLink == null
                        ? null
                        : () => _open(request.whatsAppLink!, 'WhatsApp'),
                    icon: const Icon(Icons.chat_outlined),
                    label: const Text('Open in WhatsApp'),
                  ),
                  OutlinedButton.icon(
                    onPressed: request.smsLink == null
                        ? null
                        : () => _open(request.smsLink!, 'the SMS app'),
                    icon: const Icon(Icons.sms_outlined),
                    label: const Text('Open in SMS'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _copy(request.messageText, 'Message'),
                    icon: const Icon(Icons.copy_outlined),
                    label: const Text('Copy message'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Nothing here is marked as sent, because this app cannot know '
                'that you sent it.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          SectionCard(
            title: 'The message',
            children: <Widget>[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SelectableText(
                  request.messageText,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
          SectionCard(
            title: 'When the money arrives',
            subtitle:
                'Recorded as a person stating it arrived - with their '
                'name, the day, and the reference they were given.',
            children: <Widget>[
              FilledButton.icon(
                onPressed: () => showFormSheet<bool>(
                  context: context,
                  title: 'Mark a payment received',
                  builder: (_) => MarkPaidForm(state: state),
                ),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Mark paid'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _open(String url, String what) async {
    final uri = Uri.parse(url);
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on PlatformException {
      opened = false;
    } on MissingPluginException {
      opened = false;
    }
    if (!mounted) return;
    if (opened) {
      setState(() => _launchProblem = null);
      return;
    }
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    setState(
      () => _launchProblem =
          'This device would not open $what. The link has been copied to the '
          'clipboard instead - paste it into $what yourself.',
    );
  }

  Future<void> _copy(String text, String what) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$what copied to the clipboard')));
  }
}
