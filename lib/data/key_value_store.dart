/// The one place this app touches device storage.
///
/// Two documents are kept, both on this device and nowhere else: the register
/// (the event chain) and the settings. There is no server, no account and no
/// sync, and this file is the only reason the app needs a platform at all.
library;

import 'package:shared_preferences/shared_preferences.dart';

/// A tiny string store, so the register can be tested without a device.
abstract class KeyValueStore {
  /// The stored value, or `null` if nothing is stored under [key].
  String? read(String key);

  /// Stores [value], returning `false` if the device refused.
  ///
  /// A refused write is never treated as a success: see
  /// `RegisterStore.append`.
  Future<bool> write(String key, String value);

  /// Whether this store can keep anything at all.
  bool get isPersistent;
}

/// The real store: `shared_preferences`, which is one small file per app.
class PreferencesStore implements KeyValueStore {
  PreferencesStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  bool get isPersistent => true;

  @override
  String? read(String key) => _prefs.getString(key);

  @override
  Future<bool> write(String key, String value) => _prefs.setString(key, value);
}

/// A store that keeps nothing beyond this run.
///
/// Used by the tests, and used by the app when the device will not give it
/// storage - the app still opens and still adds up, and the home screen says
/// in plain words that nothing is being saved.
class MemoryStore implements KeyValueStore {
  MemoryStore([Map<String, String>? seed])
    : _values = <String, String>{...?seed};

  final Map<String, String> _values;

  @override
  bool get isPersistent => false;

  @override
  String? read(String key) => _values[key];

  @override
  Future<bool> write(String key, String value) async {
    _values[key] = value;
    return true;
  }
}
