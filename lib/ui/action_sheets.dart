/// Every form that appends to the register.
///
/// Each one builds its payload through `Commands`, which validates it, and
/// each one reports what the register did: an entry that the device refused to
/// save says so on the form, and the sheet stays open.
library;

import 'package:flutter/material.dart';

import '../data/register_store.dart';
import '../domain/commands.dart';
import '../domain/dates.dart';
import '../domain/events.dart';
import '../domain/money.dart';
import '../domain/replay.dart';
import 'app_scope.dart';
import 'forms.dart';

/// Appends [fields] and closes the sheet, or leaves it open with the reason.
///
/// Returns the problem to show, or `null` on success.
Future<String?> _submit(
  BuildContext context,
  RegisterStore store,
  EventKind kind,
  Map<String, String> Function() build,
) async {
  final Map<String, String> fields;
  try {
    fields = build();
  } on ArgumentError catch (e) {
    return e.message?.toString() ?? 'That entry is not complete.';
  }
  final ok = await store.append(kind, fields);
  if (!ok) return store.writeError ?? 'The entry was not recorded.';
  if (context.mounted) Navigator.of(context).pop(true);
  return null;
}

/// Shared plumbing for the sheets: a problem line and a busy flag.
mixin _FormState<T extends StatefulWidget> on State<T> {
  String? problem;
  bool busy = false;

  Future<void> run(Future<String?> Function() action) async {
    setState(() {
      busy = true;
      problem = null;
    });
    final result = await action();
    if (!mounted) return;
    setState(() {
      busy = false;
      problem = result;
    });
  }
}

// ---------------------------------------------------------------- households

class AddHouseholdForm extends StatefulWidget {
  const AddHouseholdForm({super.key});

  @override
  State<AddHouseholdForm> createState() => _AddHouseholdFormState();
}

class _AddHouseholdFormState extends State<AddHouseholdForm> with _FormState {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TextFieldRow(controller: _name, label: 'Household or customer name'),
        TextFieldRow(
          controller: _phone,
          label: 'Mobile number',
          hint: '0917 123 4567',
          keyboardType: TextInputType.phone,
          help:
              'Used to build a payment request you send yourself. '
              'It stays on this device.',
        ),
        TextFieldRow(
          controller: _address,
          label: 'Address',
          maxLines: 2,
          help: 'Street, barangay, city - whatever the technician needs.',
        ),
        SubmitRow(
          label: 'Add household',
          problem: problem,
          onPressed: busy
              ? null
              : () => run(
                  () => _submit(
                    context,
                    store,
                    EventKind.householdAdded,
                    () => Commands.householdAdded(
                      householdId: store.nextId(EventKind.householdAdded),
                      name: _name.text,
                      phone: _phone.text,
                      address: _address.text,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------------- units

class AddUnitForm extends StatefulWidget {
  const AddUnitForm({required this.householdId, super.key});

  final String householdId;

  @override
  State<AddUnitForm> createState() => _AddUnitFormState();
}

class _AddUnitFormState extends State<AddUnitForm> with _FormState {
  final _label = TextEditingController();
  final _machine = TextEditingController();
  late final TextEditingController _interval;
  DateTime _addedOn = todayLocal();
  bool _initialised = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    _interval = TextEditingController(
      text: '${RegisterScope.of(context).settings.defaultIntervalDays}',
    );
  }

  @override
  void dispose() {
    _label.dispose();
    _machine.dispose();
    if (_initialised) _interval.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TextFieldRow(
          controller: _label,
          label: 'Where the unit is',
          hint: 'Sala, Master bedroom, Kids room',
          help:
              'Each unit is scheduled on its own. A home with three units '
              'has three due dates.',
        ),
        TextFieldRow(
          controller: _machine,
          label: 'What it is',
          hint: 'Split type 1.5HP, window 0.75HP',
        ),
        CountFieldRow(
          controller: _interval,
          label: 'Cleaning cycle',
          suffix: 'days',
          help:
              'Your own policy for this unit, not a rule. A unit over a '
              'kitchen needs cleaning sooner than a guest room.',
        ),
        DateFieldRow(
          label: 'Under your care since',
          value: _addedOn,
          onChanged: (date) => setState(() => _addedOn = date),
          help:
              'The day you took this unit on. This is not a cleaning: a '
              'unit with no cleanings recorded has no due date yet.',
        ),
        SubmitRow(
          label: 'Add unit',
          problem: problem,
          onPressed: busy
              ? null
              : () => run(
                  () => _submit(
                    context,
                    store,
                    EventKind.unitAdded,
                    () => Commands.unitAdded(
                      unitId: store.nextId(EventKind.unitAdded),
                      householdId: widget.householdId,
                      label: _label.text,
                      machine: _machine.text,
                      intervalDays: int.tryParse(_interval.text) ?? -1,
                      addedOn: _addedOn,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class ChangeCycleForm extends StatefulWidget {
  const ChangeCycleForm({required this.state, super.key});

  final UnitState state;

  @override
  State<ChangeCycleForm> createState() => _ChangeCycleFormState();
}

class _ChangeCycleFormState extends State<ChangeCycleForm> with _FormState {
  late final TextEditingController _interval = TextEditingController(
    text: '${widget.state.intervalDaysFromNextService}',
  );
  final _reason = TextEditingController();
  DateTime _effectiveOn = todayLocal();

  @override
  void dispose() {
    _interval.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final due = widget.state.nextDueOn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        NoticeBanner(
          text: due == null
              ? 'This unit has no cleaning recorded, so it has no due date to '
                    'move. The new cycle will be counted from its first '
                    'cleaning.'
              : 'Changing the cycle does not move the due date already worked '
                    'out (${formatDateHuman(due)}). It is counted from the '
                    'next cleaning onwards, and the cleanings this household '
                    'has paid for do not change.',
        ),
        const SizedBox(height: 12),
        CountFieldRow(
          controller: _interval,
          label: 'New cleaning cycle',
          suffix: 'days',
        ),
        DateFieldRow(
          label: 'Applies from',
          value: _effectiveOn,
          onChanged: (date) => setState(() => _effectiveOn = date),
        ),
        TextFieldRow(controller: _reason, label: 'Why (optional)'),
        SubmitRow(
          label: 'Record cycle change',
          problem: problem,
          onPressed: busy
              ? null
              : () => run(
                  () => _submit(
                    context,
                    store,
                    EventKind.intervalChanged,
                    () => Commands.intervalChanged(
                      unitId: widget.state.unit.id,
                      intervalDays: int.tryParse(_interval.text) ?? -1,
                      effectiveOn: _effectiveOn,
                      reason: _reason.text,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class RetireUnitForm extends StatefulWidget {
  const RetireUnitForm({required this.state, super.key});

  final UnitState state;

  @override
  State<RetireUnitForm> createState() => _RetireUnitFormState();
}

class _RetireUnitFormState extends State<RetireUnitForm> with _FormState {
  final _reason = TextEditingController();
  DateTime _retiredOn = todayLocal();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final owed = widget.state.servicesOutstanding;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (owed > 0)
          NoticeBanner(
            severe: true,
            title: 'This unit still owes work',
            text:
                '$owed cleaning${owed == 1 ? '' : 's'} on this unit '
                'have been paid for and not delivered. Retiring the unit does '
                'not settle that - cancel the prepaid block as well, and the '
                'register will show what the policy you pick says is owed '
                'back.',
          ),
        const SizedBox(height: 12),
        DateFieldRow(
          label: 'Out of service since',
          value: _retiredOn,
          onChanged: (date) => setState(() => _retiredOn = date),
        ),
        TextFieldRow(
          controller: _reason,
          label: 'Why',
          hint: 'Replaced, household moved, unit scrapped',
        ),
        SubmitRow(
          label: 'Retire unit',
          problem: problem,
          onPressed: busy
              ? null
              : () => run(
                  () => _submit(
                    context,
                    store,
                    EventKind.unitRetired,
                    () => Commands.unitRetired(
                      unitId: widget.state.unit.id,
                      retiredOn: _retiredOn,
                      reason: _reason.text,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------- blocks

/// Sells one prepaid block per selected unit, splitting one total price across
/// them with [splitEvenly] so the parts add back up to what was charged.
class SellBlockForm extends StatefulWidget {
  const SellBlockForm({required this.householdId, super.key});

  final String householdId;

  @override
  State<SellBlockForm> createState() => _SellBlockFormState();
}

class _SellBlockFormState extends State<SellBlockForm> with _FormState {
  final Set<String> _unitIds = <String>{};
  final _services = TextEditingController(text: '4');
  final _price = TextEditingController();
  final _note = TextEditingController();
  DateTime _purchasedOn = todayLocal();

  @override
  void initState() {
    super.initState();
    // The split shown per unit, and whether the form can be submitted at all,
    // both depend on what has been typed - so it rebuilds while it is typed
    // into. Without this the button stays dead after a valid price is entered.
    _services.addListener(_onTyped);
    _price.addListener(_onTyped);
  }

  void _onTyped() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _services.dispose();
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final units = store.view
        .unitsOf(widget.householdId)
        .where((u) => !u.unit.isRetired)
        .toList();
    final services = int.tryParse(_services.text) ?? 0;
    final price = parsePesos(_price.text);
    final shares = (price != null && _unitIds.isNotEmpty)
        ? splitEvenly(price, _unitIds.length)
        : const <int>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (units.isEmpty)
          const EmptyNote(
            'This household has no units in service. Add a unit first - a '
            'block is bought for a unit, not for a household.',
          ),
        for (final unit in units)
          CheckboxListTile(
            value: _unitIds.contains(unit.unit.id),
            onChanged: (checked) => setState(() {
              if (checked ?? false) {
                _unitIds.add(unit.unit.id);
              } else {
                _unitIds.remove(unit.unit.id);
              }
            }),
            title: Text(unit.unit.label),
            subtitle: Text(
              '${unit.unit.machine} - every ${unit.intervalDaysInForce} days',
            ),
            contentPadding: EdgeInsets.zero,
          ),
        const SizedBox(height: 12),
        CountFieldRow(
          controller: _services,
          label: 'Cleanings per unit',
          suffix: 'cleanings',
          help:
              'Each selected unit gets its own block of this many '
              'cleanings.',
        ),
        MoneyFieldRow(
          controller: _price,
          label: 'Total charged for everything selected',
          help:
              'Split across the selected units. Centavos left over go to '
              'the first units, so the parts add up to exactly this total.',
        ),
        if (shares.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              'Per unit: ${shares.map(formatPesos).join(' | ')}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        DateFieldRow(
          label: 'Bought on',
          value: _purchasedOn,
          onChanged: (date) => setState(() => _purchasedOn = date),
        ),
        TextFieldRow(controller: _note, label: 'Note (optional)'),
        NoticeBanner(
          text:
              'Selling a block records an obligation, not revenue. Until a '
              'cleaning is delivered the money is held against work you still '
              'owe. Marking it paid is a separate step.',
        ),
        const SizedBox(height: 12),
        SubmitRow(
          label: _unitIds.length > 1
              ? 'Sell ${_unitIds.length} blocks'
              : 'Sell block',
          problem: problem,
          onPressed: busy || _unitIds.isEmpty || price == null || services < 1
              ? null
              : () => run(() => _sell(store, services, shares)),
        ),
      ],
    );
  }

  Future<String?> _sell(
    RegisterStore store,
    int services,
    List<int> shares,
  ) async {
    final ids = _unitIds.toList();
    for (var i = 0; i < ids.length; i++) {
      final Map<String, String> fields;
      try {
        fields = Commands.blockPurchased(
          blockId: store.nextId(EventKind.blockPurchased),
          householdId: widget.householdId,
          unitId: ids[i],
          services: services,
          priceCentavos: shares[i],
          purchasedOn: _purchasedOn,
          note: _note.text,
        );
      } on ArgumentError catch (e) {
        return e.message?.toString() ?? 'That block is not complete.';
      }
      final ok = await store.append(EventKind.blockPurchased, fields);
      if (!ok) {
        return '${store.writeError ?? 'The block was not recorded.'} '
            '${i == 0 ? 'Nothing was recorded.' : '$i of ${ids.length} '
                      'blocks were recorded before this failed.'}';
      }
    }
    if (mounted) Navigator.of(context).pop(true);
    return null;
  }
}

class MarkPaidForm extends StatefulWidget {
  const MarkPaidForm({required this.state, super.key});

  final BlockState state;

  @override
  State<MarkPaidForm> createState() => _MarkPaidFormState();
}

class _MarkPaidFormState extends State<MarkPaidForm> with _FormState {
  late final TextEditingController _amount = TextEditingController(
    text: centavosToInput(
      (widget.state.block.priceCentavos - widget.state.collectedCentavos).clamp(
        0,
        widget.state.block.priceCentavos,
      ),
    ),
  );
  final _reference = TextEditingController();
  late final TextEditingController _markedBy;
  PaymentMethod _method = PaymentMethod.gcash;
  DateTime _paidOn = todayLocal();
  bool _initialised = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    _markedBy = TextEditingController(
      text: RegisterScope.of(context).settings.markedBy,
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    if (_initialised) _markedBy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        NoticeBanner(
          severe: true,
          title: 'This app cannot confirm a payment',
          text:
              'It has no connection to GCash, Maya or any bank. What you '
              'record here is your own statement that the money arrived. The '
              'register will show it as "marked paid by" you, with the '
              'reference you type, and never as confirmed.',
        ),
        const SizedBox(height: 12),
        MoneyFieldRow(controller: _amount, label: 'Amount received'),
        ChoiceRow<PaymentMethod>(
          label: 'How it was paid',
          value: _method,
          items: <DropdownMenuItem<PaymentMethod>>[
            for (final method in PaymentMethod.values)
              DropdownMenuItem<PaymentMethod>(
                value: method,
                child: Text(method.label),
              ),
          ],
          onChanged: (method) => setState(() => _method = method),
        ),
        TextFieldRow(
          controller: _reference,
          label: 'Reference',
          hint: 'GCash or Maya reference number, receipt number',
          help: 'Required. Without it a disputed payment cannot be traced.',
        ),
        TextFieldRow(
          controller: _markedBy,
          label: 'Marked paid by',
          help: 'Required. The register keeps who said the money arrived.',
        ),
        DateFieldRow(
          label: 'Money handed over on',
          value: _paidOn,
          onChanged: (date) => setState(() => _paidOn = date),
          help:
              'The day the household paid. The register separately keeps '
              'the moment you recorded it.',
        ),
        SubmitRow(
          label: 'Mark paid',
          problem: problem,
          onPressed: busy
              ? null
              : () => run(
                  () => _submit(
                    context,
                    store,
                    EventKind.paymentMarkedPaid,
                    () => Commands.paymentMarkedPaid(
                      blockId: widget.state.block.id,
                      amountCentavos: parsePesos(_amount.text) ?? -1,
                      method: _method,
                      reference: _reference.text,
                      markedBy: _markedBy.text,
                      paidOn: _paidOn,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class RecordCleaningForm extends StatefulWidget {
  const RecordCleaningForm({required this.state, super.key});

  final UnitState state;

  @override
  State<RecordCleaningForm> createState() => _RecordCleaningFormState();
}

class _RecordCleaningFormState extends State<RecordCleaningForm>
    with _FormState {
  final _note = TextEditingController();
  late final TextEditingController _technician;
  DateTime _deliveredOn = todayLocal();
  String _blockId = '';
  bool _initialised = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    _technician = TextEditingController(
      text: RegisterScope.of(context).settings.markedBy,
    );
    // First bought, first used. The chosen block is written into the entry, so
    // replaying the register always draws from the same one.
    final open = widget.state.openBlocks;
    if (open.isNotEmpty) _blockId = open.first.block.id;
  }

  @override
  void dispose() {
    _note.dispose();
    if (_initialised) _technician.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final open = widget.state.openBlocks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DateFieldRow(
          label: 'Cleaned on',
          value: _deliveredOn,
          onChanged: (date) => setState(() => _deliveredOn = date),
          help:
              'The next due date is counted from this day, not from the day '
              'it was scheduled. Cleaning early moves the whole cycle '
              'forward.',
        ),
        ChoiceRow<String>(
          label: 'Draw from',
          value: _blockId,
          items: <DropdownMenuItem<String>>[
            for (final block in open)
              DropdownMenuItem<String>(
                value: block.block.id,
                child: Text(
                  '${block.block.id}: ${block.servicesOutstanding} of '
                  '${block.servicesPaidFor} left',
                ),
              ),
            const DropdownMenuItem<String>(
              value: '',
              child: Text('No prepaid block - charge separately'),
            ),
          ],
          onChanged: (id) => setState(() => _blockId = id),
          help: open.isEmpty
              ? 'This unit has no prepaid cleanings left, so this one is not '
                    'covered by a block. It will show up as delivered with no '
                    'payment recorded until you record one.'
              : 'Oldest open block first. Whichever you pick is written into '
                    'the entry.',
        ),
        TextFieldRow(
          controller: _technician,
          label: 'Technician',
          help: 'Required. Who did the work.',
        ),
        TextFieldRow(
          controller: _note,
          label: 'Note (optional)',
          maxLines: 2,
          hint: 'Blower washed, drain flushed, gas checked',
        ),
        SubmitRow(
          label: 'Record cleaning',
          problem: problem,
          onPressed: busy
              ? null
              : () => run(
                  () => _submit(
                    context,
                    store,
                    EventKind.serviceDelivered,
                    () => Commands.serviceDelivered(
                      unitId: widget.state.unit.id,
                      blockId: _blockId,
                      deliveredOn: _deliveredOn,
                      technician: _technician.text,
                      note: _note.text,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class CancelBlockForm extends StatefulWidget {
  const CancelBlockForm({required this.state, super.key});

  final BlockState state;

  @override
  State<CancelBlockForm> createState() => _CancelBlockFormState();
}

class _CancelBlockFormState extends State<CancelBlockForm> with _FormState {
  final _reason = TextEditingController();
  late final TextEditingController _agreed = TextEditingController(
    text: centavosToInput(widget.state.unearnedCentavos),
  );
  DateTime _effectiveOn = todayLocal();
  RefundPolicy? _policy;

  @override
  void dispose() {
    _reason.dispose();
    _agreed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final policy = _policy ?? store.settings.defaultRefundPolicy;
    final state = widget.state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        FactRow(
          'Cleanings paid for',
          '${state.servicesPaidFor}',
          note:
              '${state.servicesDelivered} delivered, '
              '${state.servicesOutstanding} not delivered',
        ),
        MoneyRow(
          'Money held for cleanings not delivered',
          state.unearnedCentavos,
          emphasise: true,
          note:
              'Marked paid ${formatPesos(state.collectedCentavos)}, '
              'delivered work worth ${formatPesos(state.earnedCentavos)}.',
        ),
        const SizedBox(height: 4),
        ChoiceRow<RefundPolicy>(
          label: 'What happens to that money',
          value: policy,
          items: <DropdownMenuItem<RefundPolicy>>[
            for (final option in RefundPolicy.values)
              DropdownMenuItem<RefundPolicy>(
                value: option,
                child: Text(option.label),
              ),
          ],
          onChanged: (next) => setState(() => _policy = next),
          help: policy.explanation,
        ),
        if (policy == RefundPolicy.agreedAmount)
          MoneyFieldRow(
            controller: _agreed,
            label: 'Amount agreed with the household',
          ),
        DateFieldRow(
          label: 'Cancelled from',
          value: _effectiveOn,
          onChanged: (date) => setState(() => _effectiveOn = date),
        ),
        TextFieldRow(controller: _reason, label: 'Why'),
        const NoticeBanner(
          text:
              'This tool has no view on what the law requires here. The '
              'policy is the one you and the household agreed; the register '
              'keeps which one you applied, and a refund is only settled when '
              'you record handing the money back.',
        ),
        const SizedBox(height: 12),
        SubmitRow(
          label: 'Cancel block',
          problem: problem,
          onPressed: busy
              ? null
              : () => run(
                  () => _submit(
                    context,
                    store,
                    EventKind.blockCancelled,
                    () => Commands.blockCancelled(
                      blockId: state.block.id,
                      effectiveOn: _effectiveOn,
                      policy: policy,
                      agreedRefundCentavos: policy == RefundPolicy.agreedAmount
                          ? (parsePesos(_agreed.text) ?? 0)
                          : 0,
                      reason: _reason.text,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class RefundForm extends StatefulWidget {
  const RefundForm({required this.state, super.key});

  final BlockState state;

  @override
  State<RefundForm> createState() => _RefundFormState();
}

class _RefundFormState extends State<RefundForm> with _FormState {
  late final TextEditingController _amount = TextEditingController(
    text: centavosToInput(widget.state.refundDueCentavos),
  );
  final _reference = TextEditingController();
  late final TextEditingController _markedBy;
  PaymentMethod _method = PaymentMethod.gcash;
  DateTime _paidOn = todayLocal();
  bool _initialised = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    _markedBy = TextEditingController(
      text: RegisterScope.of(context).settings.markedBy,
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    if (_initialised) _markedBy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        MoneyRow(
          'Refund still to hand back',
          widget.state.refundDueCentavos,
          emphasise: true,
        ),
        MoneyFieldRow(controller: _amount, label: 'Amount handed back'),
        ChoiceRow<PaymentMethod>(
          label: 'How it was sent',
          value: _method,
          items: <DropdownMenuItem<PaymentMethod>>[
            for (final method in PaymentMethod.values)
              DropdownMenuItem<PaymentMethod>(
                value: method,
                child: Text(method.label),
              ),
          ],
          onChanged: (method) => setState(() => _method = method),
        ),
        TextFieldRow(controller: _reference, label: 'Reference'),
        TextFieldRow(controller: _markedBy, label: 'Marked refunded by'),
        DateFieldRow(
          label: 'Handed back on',
          value: _paidOn,
          onChanged: (date) => setState(() => _paidOn = date),
        ),
        SubmitRow(
          label: 'Mark refund paid',
          problem: problem,
          onPressed: busy
              ? null
              : () => run(
                  () => _submit(
                    context,
                    store,
                    EventKind.refundMarkedPaid,
                    () => Commands.refundMarkedPaid(
                      blockId: widget.state.block.id,
                      amountCentavos: parsePesos(_amount.text) ?? -1,
                      method: _method,
                      reference: _reference.text,
                      markedBy: _markedBy.text,
                      paidOn: _paidOn,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------- referrals

class CaptureReferralForm extends StatefulWidget {
  const CaptureReferralForm({required this.referrer, super.key});

  final Household referrer;

  @override
  State<CaptureReferralForm> createState() => _CaptureReferralFormState();
}

class _CaptureReferralFormState extends State<CaptureReferralForm>
    with _FormState {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _note = TextEditingController();
  bool _permission = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        NoticeBanner(
          title: 'Somebody else\'s number',
          text:
              'The person ${widget.referrer.name} is about to name has not '
              'agreed to anything with you. Under the Data Privacy Act of '
              '2012 (RA 10173) it is your firm, not this app and not the '
              'referrer, that answers for contacting them. Ask before you '
              'write the number down.',
        ),
        const SizedBox(height: 12),
        TextFieldRow(controller: _name, label: 'Name of the person referred'),
        TextFieldRow(
          controller: _phone,
          label: 'Their mobile number',
          keyboardType: TextInputType.phone,
        ),
        TextFieldRow(
          controller: _note,
          label: 'Note (optional)',
          hint: 'Neighbour, two units, asked about December',
        ),
        CheckboxListTile(
          value: _permission,
          onChanged: (checked) =>
              setState(() => _permission = checked ?? false),
          contentPadding: EdgeInsets.zero,
          title: Text(
            '${widget.referrer.name} confirms this person knows they were '
            'referred and is willing to be contacted',
          ),
          subtitle: const Text(
            'Without this the number is not recorded at all.',
          ),
        ),
        const SizedBox(height: 8),
        SubmitRow(
          label: 'Save referred contact',
          problem: problem,
          onPressed: busy || !_permission
              ? null
              : () => run(
                  () => _submit(
                    context,
                    store,
                    EventKind.referralCaptured,
                    () => Commands.referralCaptured(
                      referralId: store.nextId(EventKind.referralCaptured),
                      referrerHouseholdId: widget.referrer.id,
                      name: _name.text,
                      phone: _phone.text,
                      permissionConfirmed: _permission,
                      note: _note.text,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- correction

class CorrectionForm extends StatefulWidget {
  const CorrectionForm({required this.seq, required this.summary, super.key});

  final int seq;
  final String summary;

  @override
  State<CorrectionForm> createState() => _CorrectionFormState();
}

class _CorrectionFormState extends State<CorrectionForm> with _FormState {
  final _reason = TextEditingController();
  late final TextEditingController _markedBy;
  bool _initialised = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    _markedBy = TextEditingController(
      text: RegisterScope.of(context).settings.markedBy,
    );
  }

  @override
  void dispose() {
    _reason.dispose();
    if (_initialised) _markedBy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        NoticeBanner(
          text:
              'Entry ${widget.seq} stays in the register and stays visible. '
              'This adds a new entry that supersedes it, so the totals stop '
              'counting it and anyone reading the register can see what was '
              'changed and why.',
        ),
        const SizedBox(height: 12),
        FactRow('Entry ${widget.seq}', widget.summary),
        TextFieldRow(
          controller: _reason,
          label: 'What was wrong',
          maxLines: 2,
          help: 'Required.',
        ),
        TextFieldRow(controller: _markedBy, label: 'Corrected by'),
        SubmitRow(
          label: 'Supersede entry ${widget.seq}',
          problem: problem,
          onPressed: busy
              ? null
              : () => run(
                  () => _submit(
                    context,
                    store,
                    EventKind.correction,
                    () => Commands.correction(
                      supersedesSeq: widget.seq,
                      reason: _reason.text,
                      markedBy: _markedBy.text,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
