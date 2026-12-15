import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/commands.dart';
import '../domain/dates.dart';
import '../domain/export.dart';
import '../domain/money.dart';
import '../domain/replay.dart';
import 'action_sheets.dart';
import 'app_scope.dart';
import 'forms.dart';
import 'home_screen.dart';
import 'payment_request_screen.dart';

/// The customer list.
class HouseholdsTab extends StatelessWidget {
  const HouseholdsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final view = store.view;
    return Stack(
      children: <Widget>[
        ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
          children: <Widget>[
            if (view.households.isEmpty)
              const SectionCard(
                title: 'No households yet',
                children: <Widget>[
                  EmptyNote(
                    'Add the first household, then add its aircon units. '
                    'Cleaning cycles are per unit, so a home with three units '
                    'gets three due dates.',
                  ),
                ],
              ),
            for (final household in view.households)
              Card(
                child: ListTile(
                  title: Text(household.name),
                  subtitle: Text(
                    <String>[
                      if (household.phone.isNotEmpty) household.phone,
                      if (household.address.isNotEmpty) household.address,
                      _unitSummary(view, household.id),
                    ].join('\n'),
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          HouseholdScreen(householdId: household.id),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            onPressed: () => showFormSheet<bool>(
              context: context,
              title: 'Add a household',
              builder: (_) => const AddHouseholdForm(),
            ),
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Household'),
          ),
        ),
      ],
    );
  }

  static String _unitSummary(LedgerView view, String householdId) {
    final units = view.unitsOf(householdId);
    if (units.isEmpty) return 'No units recorded';
    final overdue = units.where((u) => u.status == DueStatus.overdue).length;
    final owed = units.fold(0, (sum, u) => sum + u.servicesOutstanding);
    return '${units.length} unit${units.length == 1 ? '' : 's'}'
        '${overdue > 0 ? ' - $overdue overdue' : ''}'
        '${owed > 0 ? ' - $owed cleanings owed' : ''}';
  }
}

/// One household: its units, its prepaid blocks, and what it is owed.
class HouseholdScreen extends StatelessWidget {
  const HouseholdScreen({required this.householdId, super.key});

  final String householdId;

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final view = store.view;
    final household = view.household(householdId);
    if (household == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Household')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: NoticeBanner(
            severe: true,
            title: 'Not in the register',
            text:
                'This household is no longer in the replayed register. An '
                'entry that added it was probably superseded by a correction.',
          ),
        ),
      );
    }
    final units = view.unitsOf(householdId);
    final blocks = view.blocks
        .where((b) => b.block.householdId == householdId)
        .toList();
    final owedServices = units.fold(0, (sum, u) => sum + u.servicesOutstanding);
    final unearned = blocks.fold(
      0,
      (sum, b) => sum + (b.block.isCancelled ? 0 : b.unearnedCentavos),
    );
    final refundDue = blocks.fold(0, (sum, b) => sum + b.refundDueCentavos);
    final referrals = view.referralsFrom(householdId);

    return Scaffold(
      appBar: AppBar(title: Text(household.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
        children: <Widget>[
          SectionCard(
            title: 'Owed to this household',
            children: <Widget>[
              FactRow(
                'Cleanings still owed',
                '$owedServices',
                emphasise: true,
                warn: owedServices > 0,
                note:
                    'Paid for and not yet delivered, across all their '
                    'units.',
              ),
              MoneyRow(
                'Money held for those cleanings',
                unearned,
                emphasise: true,
                note: 'Collected, not earned.',
              ),
              if (refundDue > 0)
                MoneyRow('Refund still to hand back', refundDue, warn: true),
              if (household.phone.isNotEmpty)
                FactRow('Mobile', household.phone),
              if (household.address.isNotEmpty)
                FactRow('Address', household.address),
            ],
          ),
          SectionCard(
            title: 'Units',
            subtitle: 'Every unit runs on its own cycle.',
            trailing: TextButton.icon(
              onPressed: () => showFormSheet<bool>(
                context: context,
                title: 'Add a unit',
                builder: (_) => AddUnitForm(householdId: householdId),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Unit'),
            ),
            children: <Widget>[
              if (units.isEmpty)
                const EmptyNote('No units recorded for this household yet.'),
              for (final state in units)
                UnitTile(state: state, showHousehold: false),
            ],
          ),
          SectionCard(
            title: 'Prepaid blocks',
            subtitle: 'A block is an obligation: cleanings bought in advance.',
            trailing: TextButton.icon(
              onPressed: () => showFormSheet<bool>(
                context: context,
                title: 'Sell a prepaid block',
                builder: (_) => SellBlockForm(householdId: householdId),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Block'),
            ),
            children: <Widget>[
              if (blocks.isEmpty)
                const EmptyNote(
                  'No prepaid blocks. Cleanings delivered to this household '
                  'will show as not covered by a block until one is sold.',
                ),
              for (final state in blocks) _BlockCard(state: state),
            ],
          ),
          SectionCard(
            title: 'Referrals from this household',
            subtitle: 'Kept apart from your customers on purpose.',
            trailing: TextButton.icon(
              onPressed: () => showFormSheet<bool>(
                context: context,
                title: 'Record a referral',
                builder: (_) => CaptureReferralForm(referrer: household),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Referral'),
            ),
            children: <Widget>[
              if (referrals.isEmpty)
                const EmptyNote('None recorded.')
              else
                for (final referral in referrals)
                  FactRow(
                    referral.name,
                    referral.phone,
                    note:
                        'Supplied by ${household.name}, who confirmed this '
                        'person agreed to be contacted.',
                  ),
            ],
          ),
          SectionCard(
            title: 'Statement',
            subtitle: 'What they paid for, what they received, what is owed.',
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: () async {
                  final text = householdStatement(view, householdId);
                  await Clipboard.setData(ClipboardData(text: text));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Statement copied to the clipboard'),
                    ),
                  );
                },
                icon: const Icon(Icons.copy_all_outlined),
                label: const Text('Copy statement'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One prepaid block, with every money line it has and the actions on it.
class _BlockCard extends StatelessWidget {
  const _BlockCard({required this.state});

  final BlockState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = RegisterScope.of(context);
    final block = state.block;
    final unit = store.view.unit(block.unitId);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${block.id} - ${unit?.label ?? block.unitId}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            'Bought ${formatDateHuman(block.purchasedOn)} - '
            '${state.servicesPaidFor} cleanings for '
            '${formatPesos(block.priceCentavos)}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          FactRow(
            'Delivered',
            '${state.servicesDelivered} of ${state.servicesPaidFor}',
            note: state.servicesOutstanding > 0
                ? '${state.servicesOutstanding} still owed'
                : block.isCancelled
                ? 'Cancelled - the rest will not be delivered'
                : 'All delivered',
          ),
          MoneyRow(
            'Marked paid',
            state.collectedCentavos,
            note: state.collectedCentavos == 0
                ? 'Nobody has marked any payment against this block.'
                : null,
            warn: state.deliveredWithNothingPaid,
          ),
          MoneyRow(
            'Earned (delivered work)',
            state.earnedCentavos,
            note:
                'Each cleaning except the last is worth '
                '${formatPesos(block.priceCentavos ~/ block.services)}; the '
                'last carries the remainder.',
          ),
          if (!block.isCancelled)
            MoneyRow(
              'Held for work not yet done',
              state.unearnedCentavos,
              emphasise: state.unearnedCentavos > 0,
            ),
          if (state.unbilledCentavos > 0)
            MoneyRow(
              'Delivered with nothing marked paid',
              state.unbilledCentavos,
              warn: true,
            ),
          if (block.isCancelled) ...<Widget>[
            FactRow(
              'Cancelled',
              formatDateHuman(block.cancelledOn!),
              note: (block.policy ?? RefundPolicy.agreedAmount).label,
            ),
            MoneyRow(
              'Refund still to hand back',
              state.refundDueCentavos,
              warn: state.refundDueCentavos > 0,
              note: state.refundedCentavos > 0
                  ? 'Already refunded: '
                        '${formatPesos(state.refundedCentavos)}'
                  : null,
            ),
            if (state.retainedOnCancellationCentavos > 0)
              MoneyRow(
                'Kept, work not delivered',
                state.retainedOnCancellationCentavos,
              ),
          ],
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PaymentRequestScreen(blockId: block.id),
                  ),
                ),
                icon: const Icon(Icons.send_outlined),
                label: const Text('Payment request'),
              ),
              OutlinedButton.icon(
                onPressed: () => showFormSheet<bool>(
                  context: context,
                  title: 'Mark a payment received',
                  builder: (_) => MarkPaidForm(state: state),
                ),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Mark paid'),
              ),
              if (!block.isCancelled)
                OutlinedButton.icon(
                  onPressed: () => showFormSheet<bool>(
                    context: context,
                    title: 'Cancel this block',
                    builder: (_) => CancelBlockForm(state: state),
                  ),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancel'),
                ),
              if (state.refundDueCentavos > 0)
                OutlinedButton.icon(
                  onPressed: () => showFormSheet<bool>(
                    context: context,
                    title: 'Record a refund',
                    builder: (_) => RefundForm(state: state),
                  ),
                  icon: const Icon(Icons.undo),
                  label: const Text('Refund'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
