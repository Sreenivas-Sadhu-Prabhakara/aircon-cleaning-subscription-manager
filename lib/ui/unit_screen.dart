import 'package:flutter/material.dart';

import '../domain/dates.dart';
import '../domain/replay.dart';
import 'action_sheets.dart';
import 'app_scope.dart';
import 'forms.dart';

/// One aircon unit: its cycle, its cleanings, and what is owed on it.
class UnitScreen extends StatelessWidget {
  const UnitScreen({required this.unitId, super.key});

  final String unitId;

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final view = store.view;
    if (view.unit(unitId) == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Unit')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: NoticeBanner(
            severe: true,
            title: 'Not in the register',
            text:
                'This unit is no longer in the replayed register. The entry '
                'that added it was probably superseded by a correction.',
          ),
        ),
      );
    }
    final state = view.unitState(unitId);
    final unit = state.unit;
    final due = state.nextDueOn;
    return Scaffold(
      appBar: AppBar(
        title: Text(unit.label),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(28),
          child: Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                state.household?.name ?? unit.householdId,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
        children: <Widget>[
          SectionCard(
            title: 'Where this unit stands',
            trailing: StatusChip(state.status, daysOverdue: state.daysOverdue),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  state.status.explanation,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              FactRow(
                'Last cleaned',
                state.lastServiceOn == null
                    ? 'Never'
                    : formatDateHuman(state.lastServiceOn!),
                note: state.lastServiceOn == null
                    ? 'No service history. There is nothing to count a due '
                          'date from - this is not the same as nothing being '
                          'due.'
                    : null,
              ),
              FactRow(
                'Next due',
                due == null ? 'No due date' : formatDateHuman(due),
                emphasise: true,
                warn: state.status == DueStatus.overdue,
                note: due == null
                    ? null
                    : 'Last cleaning plus ${state.intervalDaysInForce} days.',
              ),
              FactRow(
                'Cycle',
                'every ${state.intervalDaysInForce} days',
                note: state.pendingIntervalDays == null
                    ? null
                    : 'Changing to ${state.pendingIntervalDays} days from the '
                          'next cleaning. The due date above is unchanged on '
                          'purpose.',
              ),
              FactRow(
                'Cleanings paid for',
                '${state.servicesPaidFor}',
                note: '${state.servicesDelivered} delivered',
              ),
              FactRow(
                'Cleanings still owed',
                '${state.servicesOutstanding}',
                emphasise: true,
                warn: state.servicesOutstanding > 0,
              ),
              if (state.deliveriesNotCovered > 0)
                FactRow(
                  'Cleanings with no prepaid block',
                  '${state.deliveriesNotCovered}',
                  warn: true,
                  note:
                      'Delivered outside a block. Check they were charged '
                      'for separately.',
                ),
              if (unit.machine.isNotEmpty) FactRow('Machine', unit.machine),
              FactRow('Under your care since', formatDateHuman(unit.addedOn)),
              if (unit.isRetired)
                FactRow(
                  'Out of service since',
                  formatDateHuman(unit.retiredOn!),
                  note: unit.retiredReason,
                ),
            ],
          ),
          if (!unit.isRetired)
            SectionCard(
              title: 'Record',
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton.icon(
                      onPressed: () => showFormSheet<bool>(
                        context: context,
                        title: 'Record a cleaning',
                        builder: (_) => RecordCleaningForm(state: state),
                      ),
                      icon: const Icon(Icons.cleaning_services_outlined),
                      label: const Text('Cleaning done'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => showFormSheet<bool>(
                        context: context,
                        title: 'Change the cleaning cycle',
                        builder: (_) => ChangeCycleForm(state: state),
                      ),
                      icon: const Icon(Icons.schedule),
                      label: const Text('Change cycle'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => showFormSheet<bool>(
                        context: context,
                        title: 'Take this unit out of service',
                        builder: (_) => RetireUnitForm(state: state),
                      ),
                      icon: const Icon(Icons.power_settings_new),
                      label: const Text('Retire unit'),
                    ),
                  ],
                ),
              ],
            ),
          SectionCard(
            title: 'Service history',
            subtitle:
                'Most recent first. Each entry is in the register and '
                'cannot be edited.',
            children: <Widget>[
              if (state.deliveries.isEmpty)
                const EmptyNote(
                  'No cleanings have been recorded for this unit. That is why '
                  'it has no due date.',
                ),
              for (final delivery in state.deliveries)
                FactRow(
                  formatDateHuman(delivery.deliveredOn),
                  delivery.isCovered ? 'Block ${delivery.blockId}' : 'No block',
                  note: <String>[
                    'By ${delivery.technician}',
                    if (delivery.note.isNotEmpty) delivery.note,
                    'Entry ${delivery.seq}, recorded '
                        '${formatDateHuman(delivery.recordedAt.toLocal())}',
                  ].join(' - '),
                  warn: !delivery.isCovered,
                ),
            ],
          ),
          if (state.intervalChanges.isNotEmpty)
            SectionCard(
              title: 'Cycle changes',
              subtitle:
                  'A change applies from the next cleaning, so it never '
                  'moves a due date that was already worked out.',
              children: <Widget>[
                for (final change in state.intervalChanges)
                  FactRow(
                    'From ${formatDateHuman(change.effectiveOn)}',
                    'every ${change.intervalDays} days',
                    note: change.reason.isEmpty
                        ? 'Entry ${change.seq}'
                        : '${change.reason} - entry ${change.seq}',
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
