/// The app's single piece of state: the register, the settings, and the view
/// replayed from them.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../domain/chain.dart';
import '../domain/dates.dart';
import '../domain/events.dart';
import '../domain/replay.dart';
import '../domain/settings.dart';
import 'key_value_store.dart';

const String _registerKey = 'aircon_register_v1';
const String _settingsKey = 'aircon_settings_v1';

/// Holds the register and hands out the replayed view.
///
/// Appending is the only way the register changes, and an append that the
/// device refuses to save is **rolled back and reported** rather than left on
/// screen looking recorded.
class RegisterStore extends ChangeNotifier {
  RegisterStore(this._storage) {
    final raw = _storage.read(_registerKey);
    if (raw != null) {
      final result = EventChain.fromJsonString(raw);
      if (result.ok) {
        _chain = result.chain!;
      } else {
        // Trap 11: a register that cannot be read must not come back as an
        // empty one. The app opens read-only and says why.
        _loadError = result.error;
      }
    }
    final rawSettings = _storage.read(_settingsKey);
    if (rawSettings != null) {
      try {
        final decoded = jsonDecode(rawSettings);
        if (decoded is Map<String, Object?>) {
          _settings = Settings.fromJson(decoded);
        }
      } on FormatException {
        _settings = const Settings();
      }
    }
  }

  final KeyValueStore _storage;

  EventChain _chain = EventChain.empty();
  Settings _settings = const Settings();
  String? _loadError;
  String? _writeError;
  LedgerView? _view;
  DateTime? _viewDay;

  EventChain get chain => _chain;
  Settings get settings => _settings;

  /// Why the stored register could not be read, if it could not.
  ///
  /// While this is set the app refuses to append: adding entries on top of a
  /// register it cannot read would destroy whatever is in the file.
  String? get loadError => _loadError;

  /// Why the last append could not be saved, if it could not.
  String? get writeError => _writeError;

  /// `false` when the device gave the app no storage. Nothing is being kept.
  bool get isPersistent => _storage.isPersistent;

  bool get isReadOnly => _loadError != null;

  /// The replayed register, judged against today.
  ///
  /// Cached, and thrown away when the register changes, when settings change,
  /// or when the day rolls over - a due date must not be judged against
  /// yesterday.
  LedgerView get view {
    final today = todayLocal();
    if (_view == null || _viewDay != today) {
      _view = LedgerView.replay(
        _chain,
        asOf: today,
        dueSoonDays: _settings.dueSoonDays,
      );
      _viewDay = today;
    }
    return _view!;
  }

  /// Appends one entry.
  ///
  /// Returns `true` only when the entry is in the register **and** on the
  /// device. On a refused write the register is left exactly as it was and
  /// [writeError] says so.
  Future<bool> append(EventKind kind, Map<String, String> fields) async {
    if (isReadOnly) {
      _writeError =
          'The register on this device cannot be read, so nothing will be '
          'added to it. Fix or move the file first.';
      notifyListeners();
      return false;
    }
    final next = _chain.append(
      kind: kind,
      fields: fields,
      recordedAt: DateTime.now().toUtc(),
    );
    final saved = await _storage.write(_registerKey, next.toJsonString());
    if (!saved) {
      _writeError =
          'This device refused to save the entry, so it was not recorded. '
          'Check the free space on the device and try again.';
      notifyListeners();
      return false;
    }
    _chain = next;
    _writeError = null;
    _invalidate();
    notifyListeners();
    return true;
  }

  Future<bool> saveSettings(Settings settings) async {
    final saved = await _storage.write(
      _settingsKey,
      jsonEncode(settings.toJson()),
    );
    if (!saved) {
      _writeError = 'This device refused to save the settings.';
      notifyListeners();
      return false;
    }
    _settings = settings;
    _writeError = null;
    _invalidate();
    notifyListeners();
    return true;
  }

  /// Re-walks the hash chain. See [EventChain.verify].
  ChainVerdict verify() => _chain.verify();

  /// The next id for a household, unit, block or referral.
  ///
  /// Counted over every entry ever written, superseded ones included, so an
  /// id is never handed out twice.
  String nextId(EventKind kind) {
    final count = _chain.events.where((e) => e.kind == kind).length + 1;
    switch (kind) {
      case EventKind.householdAdded:
        return 'H$count';
      case EventKind.unitAdded:
        return 'U$count';
      case EventKind.blockPurchased:
        return 'B$count';
      case EventKind.referralCaptured:
        return 'R$count';
      case EventKind.unitRetired:
      case EventKind.intervalChanged:
      case EventKind.paymentMarkedPaid:
      case EventKind.serviceDelivered:
      case EventKind.blockCancelled:
      case EventKind.refundMarkedPaid:
      case EventKind.correction:
        throw ArgumentError.value(kind, 'kind', 'does not create an id');
    }
  }

  void clearWriteError() {
    if (_writeError == null) return;
    _writeError = null;
    notifyListeners();
  }

  void _invalidate() {
    _view = null;
    _viewDay = null;
  }
}
