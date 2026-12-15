import 'package:flutter/material.dart';

import '../data/register_store.dart';
import '../domain/commands.dart';
import '../domain/settings.dart';
import 'app_scope.dart';
import 'forms.dart';

/// Every parameter the tool runs on, and what the app does with your data.
///
/// None of these is a statutory figure. This tool implements no government
/// rate, threshold or deadline, so there is nothing here to check against a
/// circular - only your firm's own policy.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _firmName;
  late final TextEditingController _walletName;
  late final TextEditingController _gcash;
  late final TextEditingController _maya;
  late final TextEditingController _interval;
  late final TextEditingController _dueSoon;
  late final TextEditingController _terms;
  late final TextEditingController _markedBy;
  late RefundPolicy _policy;
  bool _initialised = false;
  String? _problem;
  bool _saved = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    final settings = RegisterScope.of(context).settings;
    _firmName = TextEditingController(text: settings.firmName);
    _walletName = TextEditingController(text: settings.walletName);
    _gcash = TextEditingController(text: settings.gcashNumber);
    _maya = TextEditingController(text: settings.mayaNumber);
    _interval = TextEditingController(text: '${settings.defaultIntervalDays}');
    _dueSoon = TextEditingController(text: '${settings.dueSoonDays}');
    _terms = TextEditingController(text: '${settings.paymentTermsDays}');
    _markedBy = TextEditingController(text: settings.markedBy);
    _policy = settings.defaultRefundPolicy;
  }

  @override
  void dispose() {
    if (_initialised) {
      _firmName.dispose();
      _walletName.dispose();
      _gcash.dispose();
      _maya.dispose();
      _interval.dispose();
      _dueSoon.dispose();
      _terms.dispose();
      _markedBy.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
        children: <Widget>[
          SectionCard(
            title: 'Your firm',
            children: <Widget>[
              TextFieldRow(
                controller: _firmName,
                label: 'Firm name',
                help: 'Appears at the top of a payment request.',
              ),
              TextFieldRow(
                controller: _markedBy,
                label: 'Who is using this device',
                help:
                    'Pre-fills "marked paid by" and "technician". Always '
                    'editable, and always recorded.',
              ),
            ],
          ),
          SectionCard(
            title: 'Where households should send money',
            subtitle:
                'GCash and Maya are e-wallets run by e-money issuers '
                'supervised by the Bangko Sentral ng Pilipinas. This app has '
                'no connection to either of them: it only writes the number '
                'you type here into the request. It states no wallet limit, '
                'fee or requirement - check those with the provider.',
            children: <Widget>[
              TextFieldRow(
                controller: _walletName,
                label: 'Account name the household will see',
              ),
              TextFieldRow(
                controller: _gcash,
                label: 'Your GCash number',
                keyboardType: TextInputType.phone,
              ),
              TextFieldRow(
                controller: _maya,
                label: 'Your Maya number',
                keyboardType: TextInputType.phone,
              ),
            ],
          ),
          SectionCard(
            title: 'Your scheduling policy',
            subtitle:
                'Commercial defaults, not rules. No regulation sets how '
                'often an aircon unit is cleaned.',
            children: <Widget>[
              CountFieldRow(
                controller: _interval,
                label: 'Default cleaning cycle for a new unit',
                suffix: 'days',
                help:
                    'Three to four cleanings a year is what this trade '
                    'commonly sells. Set per unit; changing it here changes '
                    'nothing that already exists.',
              ),
              CountFieldRow(
                controller: _dueSoon,
                label: 'Treat a unit as due soon within',
                suffix: 'days',
              ),
              CountFieldRow(
                controller: _terms,
                label: 'Payment request asks to be paid within',
                suffix: 'days',
              ),
              ChoiceRow<RefundPolicy>(
                label: 'Cancellation policy offered first',
                value: _policy,
                items: <DropdownMenuItem<RefundPolicy>>[
                  for (final option in RefundPolicy.values)
                    DropdownMenuItem<RefundPolicy>(
                      value: option,
                      child: Text(option.label),
                    ),
                ],
                onChanged: (next) => setState(() => _policy = next),
                help:
                    '${_policy.explanation} This tool has no view on what '
                    'the law requires: the policy is the one you and the '
                    'household agreed, and the register keeps which one you '
                    'applied to each cancellation.',
              ),
            ],
          ),
          SectionCard(
            title: 'Where your data is',
            children: <Widget>[
              FactRow(
                'Stored',
                store.isPersistent ? 'On this device only' : 'Nowhere',
                warn: !store.isPersistent,
                note: store.isPersistent
                    ? 'One small file in this app\'s own storage. No account, '
                          'no server, no sync, and the app makes no network '
                          'call at all. Anyone who can unlock this device, or '
                          'who holds a full backup of it, can read the '
                          'register - including customer names, addresses, '
                          'mobile numbers and the numbers your customers '
                          'supplied for other people.'
                    : 'This device gave the app no storage, so nothing is '
                          'kept.',
              ),
              const FactRow(
                'Backup',
                'Yours to take',
                note:
                    'There is no automatic backup. If this device is lost '
                    'or wiped, the register goes with it. Copy the exports out '
                    'now and then.',
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: SubmitRow(
              label: _saved ? 'Saved' : 'Save settings',
              problem: _problem,
              onPressed: () => _save(store),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _save(RegisterStore store) async {
    final interval = int.tryParse(_interval.text);
    final dueSoon = int.tryParse(_dueSoon.text);
    final terms = int.tryParse(_terms.text);
    if (interval == null ||
        interval < 1 ||
        interval > maxIntervalDays ||
        dueSoon == null ||
        dueSoon < 0 ||
        terms == null ||
        terms < 0) {
      setState(
        () => _problem =
            'A cleaning cycle is 1 to $maxIntervalDays days, and the two '
            'windows are whole numbers of days.',
      );
      return;
    }
    final ok = await store.saveSettings(
      Settings(
        firmName: _firmName.text.trim(),
        walletName: _walletName.text.trim(),
        gcashNumber: _gcash.text.trim(),
        mayaNumber: _maya.text.trim(),
        defaultIntervalDays: interval,
        dueSoonDays: dueSoon,
        paymentTermsDays: terms,
        defaultRefundPolicy: _policy,
        markedBy: _markedBy.text.trim(),
      ),
    );
    if (!mounted) return;
    setState(() {
      _saved = ok;
      _problem = ok ? null : store.writeError;
    });
  }
}
