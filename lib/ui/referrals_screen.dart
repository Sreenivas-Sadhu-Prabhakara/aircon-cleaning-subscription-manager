import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/dates.dart';
import 'action_sheets.dart';
import 'app_scope.dart';
import 'forms.dart';

/// Referred contacts: people a customer named, who are not customers.
///
/// They are kept in their own list and never mixed into the household list,
/// because the firm's relationship with them is different: they gave the firm
/// nothing, and they may not know their number was written down at all. There
/// is deliberately no way to message them from here, in bulk or otherwise.
class ReferralsTab extends StatelessWidget {
  const ReferralsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final view = store.view;
    final referrals = view.referrals.reversed.toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: <Widget>[
        const NoticeBanner(
          title: 'These are other people\'s numbers',
          text:
              'A referred person did not give you this number - your '
              'customer did. Under the Data Privacy Act of 2012 (RA 10173) it '
              'is your firm that answers for contacting them, so call or '
              'message them one at a time, say who referred them, and stop if '
              'they ask you to. This app will not send anything to them, and '
              'has no bulk message.',
        ),
        SectionCard(
          title: 'Referred contacts',
          subtitle:
              '${referrals.length} recorded. Each one was saved only '
              'after the referrer confirmed the person agreed to be '
              'contacted.',
          children: <Widget>[
            if (referrals.isEmpty)
              const EmptyNote(
                'None recorded. Referrals are captured from a household\'s own '
                'page, so the register always knows who supplied the number.',
              ),
            for (final referral in referrals)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(referral.name),
                subtitle: Text(
                  <String>[
                    referral.permissionConfirmed
                        ? referral.phone
                        : '${referral.phone} - PERMISSION NOT CONFIRMED, DO '
                              'NOT CONTACT',
                    'Supplied by '
                        '${view.household(referral.referrerHouseholdId)?.name ?? referral.referrerHouseholdId}',
                    if (referral.note.isNotEmpty) referral.note,
                    'Recorded '
                        '${formatDateHuman(referral.recordedAt.toLocal())} '
                        '(entry ${referral.seq})',
                  ].join('\n'),
                ),
                isThreeLine: true,
                trailing: IconButton(
                  tooltip: 'Copy number',
                  icon: const Icon(Icons.copy_outlined),
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: referral.phone),
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Number copied')),
                    );
                  },
                ),
              ),
          ],
        ),
        SectionCard(
          title: 'Record a referral',
          subtitle: 'Pick the customer who gave you the name.',
          children: <Widget>[
            if (view.households.isEmpty)
              const EmptyNote('Add a household first.'),
            for (final household in view.households)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(household.name),
                trailing: const Icon(Icons.add),
                onTap: () => showFormSheet<bool>(
                  context: context,
                  title: 'Referral from ${household.name}',
                  builder: (_) => CaptureReferralForm(referrer: household),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
