import 'package:flutter/material.dart';

import '../data/register_store.dart';
import '../domain/dates.dart';
import '../domain/money.dart';
import '../domain/replay.dart';
import 'app_scope.dart';
import 'households_screen.dart';
import 'referrals_screen.dart';
import 'register_screen.dart';
import 'settings_screen.dart';
import 'unit_screen.dart';

/// The shell: four places to be, and the warnings that follow you around.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  static const List<String> _titles = <String>[
    'Due now',
    'Households',
    'Referrals',
    'Register',
  ];

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_tab]),
        actions: <Widget>[
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _Warnings(store: store),
            Expanded(
              child: IndexedStack(
                index: _tab,
                children: const <Widget>[
                  DueTab(),
                  HouseholdsTab(),
                  ReferralsTab(),
                  RegisterTab(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.event_available_outlined),
            selectedIcon: Icon(Icons.event_available),
            label: 'Due',
          ),
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Households',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Referrals',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Register',
          ),
        ],
      ),
    );
  }
}

/// Anything wrong with the register itself, at the top of every screen.
class _Warnings extends StatelessWidget {
  const _Warnings({required this.store});

  final RegisterStore store;

  @override
  Widget build(BuildContext context) {
    final notices = <Widget>[];
    if (store.loadError != null) {
      notices.add(
        NoticeBanner(
          severe: true,
          title: 'The register on this device could not be read',
          text:
              '${store.loadError}\n\nNothing will be added to it until this '
              'is fixed, so that whatever is in the file is not written over. '
              'This is not an empty register.',
        ),
      );
    }
    if (!store.isPersistent) {
      notices.add(
        const NoticeBanner(
          severe: true,
          title: 'Nothing is being saved',
          text:
              'This device gave the app no storage, so the register lives '
              'only until the app closes. Anything recorded now will be lost.',
        ),
      );
    }
    if (store.writeError != null) {
      notices.add(
        NoticeBanner(
          severe: true,
          title: 'The last entry was not recorded',
          text: store.writeError!,
          onDismiss: store.clearWriteError,
        ),
      );
    }
    final issues = store.view.issues;
    if (issues.isNotEmpty) {
      notices.add(
        NoticeBanner(
          severe: true,
          title: 'The register does not add up',
          text: issues.join('\n'),
        ),
      );
    }
    if (notices.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(children: notices),
    );
  }
}

/// The first screen: what the firm owes, and which units to go to.
class DueTab extends StatelessWidget {
  const DueTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final view = store.view;
    final obligations = view.obligations;
    final units = view.unitsByUrgency;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: <Widget>[
        SectionCard(
          title: 'What this firm owes',
          subtitle:
              'Every figure is replayed from the register, as at '
              '${formatDateHuman(view.asOf)}.',
          children: <Widget>[
            FactRow(
              'Cleanings paid for',
              '${obligations.servicesPaidFor}',
              note: 'What households have handed money over for.',
            ),
            FactRow(
              'Cleanings delivered',
              '${obligations.servicesDelivered}',
              note: 'What technicians have actually done.',
            ),
            FactRow(
              'Cleanings still owed',
              '${obligations.servicesOutstanding}',
              emphasise: true,
              warn: obligations.servicesOutstanding > 0,
              note:
                  'Paid for, not delivered, not cancelled. This is work the '
                  'firm has to do.',
            ),
            if (obligations.servicesWrittenOff > 0)
              FactRow(
                'Cleanings cancelled before delivery',
                '${obligations.servicesWrittenOff}',
                note: 'Paid for, cancelled, never to be delivered.',
              ),
            if (obligations.deliveriesNotCovered > 0)
              FactRow(
                'Cleanings not covered by a block',
                '${obligations.deliveriesNotCovered}',
                warn: true,
                note: 'Delivered without a prepaid block behind them.',
              ),
          ],
        ),
        SectionCard(
          title: 'The money, split by what it is',
          subtitle:
              'Money collected is not revenue until the cleaning is '
              'done. These lines are deliberately not added together.',
          children: <Widget>[
            MoneyRow(
              'Delivered work (earned)',
              obligations.earnedCentavos,
              emphasise: true,
              note:
                  'The value of cleanings actually delivered. This is the '
                  'only figure here that is revenue.',
            ),
            MoneyRow(
              'Held for cleanings not yet delivered',
              obligations.unearnedCentavos,
              emphasise: true,
              warn: obligations.unearnedCentavos > 0,
              note:
                  'An obligation, not income. If every household asked for '
                  'their remaining cleanings tomorrow, this is the work in '
                  'front of you.',
            ),
            MoneyRow(
              'Marked paid in total',
              obligations.collectedCentavos,
              note: 'Stated by a person, never confirmed by a wallet.',
            ),
            if (obligations.unbilledCentavos > 0)
              MoneyRow(
                'Delivered with nothing marked paid',
                obligations.unbilledCentavos,
                warn: true,
                note: 'Work done that no payment has been recorded against.',
              ),
            if (obligations.refundDueCentavos > 0)
              MoneyRow(
                'Refunds still to hand back',
                obligations.refundDueCentavos,
                warn: true,
                note: 'Under the policy applied at each cancellation.',
              ),
            if (obligations.retainedOnCancellationCentavos > 0)
              MoneyRow(
                'Kept on cancellation, work not delivered',
                obligations.retainedOnCancellationCentavos,
                note:
                    'Money kept under the terms applied, for cleanings that '
                    'will never be delivered.',
              ),
          ],
        ),
        SectionCard(
          title: 'Units, most urgent first',
          subtitle:
              'Each unit is scheduled from its own last cleaning. A unit '
              'with no cleaning recorded has no due date - which is not the '
              'same as nothing being due.',
          children: <Widget>[
            if (units.isEmpty)
              const EmptyNote(
                'No units are in the register yet. Add a household, then add '
                'its units.',
              ),
            for (final state in units) UnitTile(state: state),
          ],
        ),
      ],
    );
  }
}

/// One unit in a list: where it is, when it is due, what is owed on it.
class UnitTile extends StatelessWidget {
  const UnitTile({required this.state, this.showHousehold = true, super.key});

  final UnitState state;
  final bool showHousehold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final due = state.nextDueOn;
    final lines = <String>[
      if (showHousehold)
        state.household?.name ?? 'Household ${state.unit.householdId}',
      if (state.unit.machine.isNotEmpty) state.unit.machine,
      state.status == DueStatus.noServiceHistory
          ? 'Never cleaned by this firm - no due date yet'
          : due == null
          ? state.unit.isRetired
                ? 'Out of service since '
                      '${formatDateHuman(state.unit.retiredOn!)}'
                : 'No due date'
          : 'Next due ${formatDateHuman(due)} '
                '(every ${state.intervalDaysInForce} days)',
      if (state.servicesOutstanding > 0)
        '${state.servicesOutstanding} prepaid cleaning'
            '${state.servicesOutstanding == 1 ? '' : 's'} still owed'
      else if (state.servicesPaidFor > 0)
        'No prepaid cleanings left on this unit',
      if (state.pendingIntervalDays != null)
        'Cycle changes to ${state.pendingIntervalDays} days from the next '
            'cleaning',
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              state.unit.label,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          StatusChip(state.status, daysOverdue: state.daysOverdue),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(lines.join('\n'), style: theme.textTheme.bodySmall),
      ),
      isThreeLine: true,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => UnitScreen(unitId: state.unit.id),
        ),
      ),
    );
  }
}

/// A money figure shown large, for the household screens.
class BigMoney extends StatelessWidget {
  const BigMoney({
    required this.label,
    required this.centavos,
    required this.note,
    super.key,
  });

  final String label;
  final int centavos;
  final String note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: theme.textTheme.bodySmall),
        Text(
          formatPesos(centavos),
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          note,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
