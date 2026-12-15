/// The store between the register and the device.
///
/// The case that matters most here is the one that is easy to get wrong: a
/// device that refuses to save. An entry that is on screen but not on the
/// device is worse than no entry at all, because the technician walks away
/// believing the work is recorded.
library;

import 'package:aircon_subs/data/key_value_store.dart';
import 'package:aircon_subs/data/register_store.dart';
import 'package:aircon_subs/domain/commands.dart';
import 'package:aircon_subs/domain/events.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

/// A store that says no, the way a full device does.
class _RefusingStore implements KeyValueStore {
  @override
  bool get isPersistent => true;

  @override
  String? read(String key) => null;

  @override
  Future<bool> write(String key, String value) async => false;
}

void main() {
  Map<String, String> household() => Commands.householdAdded(
    householdId: 'H1',
    name: 'Dela Cruz',
    phone: '09171234567',
    address: 'Marikina',
  );

  test('an entry the device refuses is not in the register', () async {
    final store = RegisterStore(_RefusingStore());
    final ok = await store.append(EventKind.householdAdded, household());

    expect(ok, isFalse);
    expect(store.chain.events, isEmpty);
    expect(store.view.households, isEmpty);
    expect(store.writeError, isNotNull);
    expect(store.writeError, contains('not recorded'));
  });

  test(
    'an entry the device accepts is in the register and on the device',
    () async {
      final storage = MemoryStore();
      final store = RegisterStore(storage);

      expect(await store.append(EventKind.householdAdded, household()), isTrue);
      expect(store.chain.events.length, 1);
      expect(store.view.households.single.name, 'Dela Cruz');
      expect(store.writeError, isNull);

      // And it comes back.
      final reopened = RegisterStore(storage);
      expect(reopened.view.households.single.name, 'Dela Cruz');
      expect(reopened.verify().isIntact, isTrue);
    },
  );

  test('a register that cannot be read is read-only, not empty', () async {
    final store = RegisterStore(
      MemoryStore(<String, String>{
        'aircon_register_v1': '{"events": [{"seq": "one"}]}',
      }),
    );

    expect(store.loadError, isNotNull);
    expect(store.isReadOnly, isTrue);

    final ok = await store.append(EventKind.householdAdded, household());
    expect(ok, isFalse, reason: 'appending would write over the file');
    expect(store.writeError, contains('cannot be read'));
    expect(store.chain.events, isEmpty);
  });

  test('a store with no storage says nothing is being kept', () {
    expect(RegisterStore(MemoryStore()).isPersistent, isFalse);
    expect(RegisterStore(_RefusingStore()).isPersistent, isTrue);
  });

  test('ids are never handed out twice, even after a correction', () async {
    final storage = MemoryStore();
    final store = RegisterStore(storage);
    expect(store.nextId(EventKind.householdAdded), 'H1');

    await store.append(EventKind.householdAdded, household());
    expect(store.nextId(EventKind.householdAdded), 'H2');

    await store.append(
      EventKind.correction,
      Commands.correction(
        supersedesSeq: 1,
        reason: 'Wrong name',
        markedBy: 'N',
      ),
    );
    expect(
      store.nextId(EventKind.householdAdded),
      'H2',
      reason: 'a superseded entry still used up its id',
    );
  });

  test('settings survive a reopen and fall back when unreadable', () async {
    final storage = MemoryStore();
    final store = RegisterStore(storage);
    expect(store.settings.defaultIntervalDays, 90);

    await store.saveSettings(
      store.settings.copyWith(defaultIntervalDays: 45, firmName: 'Cool Breeze'),
    );
    final reopened = RegisterStore(storage);
    expect(reopened.settings.defaultIntervalDays, 45);
    expect(reopened.settings.firmName, 'Cool Breeze');

    final broken = RegisterStore(
      MemoryStore(<String, String>{'aircon_settings_v1': 'not json'}),
    );
    expect(broken.settings.defaultIntervalDays, 90);
  });

  test('the view is replayed again after an append', () async {
    final storage = MemoryStore(<String, String>{
      'aircon_register_v1':
          (Book()
                ..household()
                ..unit()
                ..block())
              .chain
              .toJsonString(),
    });
    final store = RegisterStore(storage);
    expect(store.view.obligations.servicesPaidFor, 4);

    await store.append(
      EventKind.blockPurchased,
      Commands.blockPurchased(
        blockId: 'B2',
        householdId: 'H1',
        unitId: 'U1',
        services: 2,
        priceCentavos: 120000,
        purchasedOn: d('2026-02-01'),
        note: '',
      ),
    );
    expect(store.view.obligations.servicesPaidFor, 6);
  });
}
