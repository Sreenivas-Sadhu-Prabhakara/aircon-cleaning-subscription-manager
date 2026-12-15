/// Every parameter this tool runs on, in one file.
///
/// **This tool implements no statutory rate, threshold, slab or deadline.**
/// There is no government-set cleaning interval, no prescribed refund
/// percentage and no official reference format in here, so none is quoted.
/// Every number below is the firm's own commercial policy and every one of
/// them is editable in Settings.
///
/// GCash and Maya are e-wallets operated by e-money issuers supervised by the
/// Bangko Sentral ng Pilipinas. This app states **no** wallet limit, fee or
/// requirement: those belong to the wallet and change without notice - check
/// them with the provider.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'commands.dart';

/// The firm's settings.
class Settings {
  const Settings({
    this.firmName = '',
    this.walletName = '',
    this.gcashNumber = '',
    this.mayaNumber = '',
    this.defaultIntervalDays = 90,
    this.dueSoonDays = 14,
    this.paymentTermsDays = 7,
    this.defaultRefundPolicy = RefundPolicy.refundUnearned,
    this.markedBy = '',
  });

  /// Shown at the top of a payment request. The firm's own name.
  final String firmName;

  /// The account name a household will see in their wallet app when they send
  /// money. Typed by the firm; this app cannot check it.
  final String walletName;

  /// The firm's own GCash number. Typed by the firm, never verified here.
  final String gcashNumber;

  /// The firm's own Maya number. Typed by the firm, never verified here.
  final String mayaNumber;

  /// The cleaning cycle a new unit starts on, in days.
  ///
  /// **A commercial default, not a rule.** Three to four cleanings a year is
  /// what this trade commonly sells, so 90 days is offered; a unit over a
  /// karinderya fryer may need 45 and a guest room may need 180. It is set per
  /// unit, and changing it here changes nothing that already exists.
  final int defaultIntervalDays;

  /// How many days ahead of a due date a unit starts showing as "due soon".
  final int dueSoonDays;

  /// How many days a payment request gives the household to pay. The firm's
  /// own terms.
  final int paymentTermsDays;

  /// The cancellation policy offered first in the cancel form. The operator
  /// still picks one per cancellation, and the register keeps which.
  final RefundPolicy defaultRefundPolicy;

  /// The name that pre-fills "marked paid by" - whoever is using this device.
  /// It is only a default; the field is always editable and always recorded.
  final String markedBy;

  /// The wallet number for [method], or an empty string when none is set.
  String walletNumberFor(PaymentMethod method) {
    switch (method) {
      case PaymentMethod.gcash:
        return gcashNumber;
      case PaymentMethod.maya:
        return mayaNumber;
      case PaymentMethod.cash:
      case PaymentMethod.bankTransfer:
      case PaymentMethod.other:
        return '';
    }
  }

  Settings copyWith({
    String? firmName,
    String? walletName,
    String? gcashNumber,
    String? mayaNumber,
    int? defaultIntervalDays,
    int? dueSoonDays,
    int? paymentTermsDays,
    RefundPolicy? defaultRefundPolicy,
    String? markedBy,
  }) => Settings(
    firmName: firmName ?? this.firmName,
    walletName: walletName ?? this.walletName,
    gcashNumber: gcashNumber ?? this.gcashNumber,
    mayaNumber: mayaNumber ?? this.mayaNumber,
    defaultIntervalDays: defaultIntervalDays ?? this.defaultIntervalDays,
    dueSoonDays: dueSoonDays ?? this.dueSoonDays,
    paymentTermsDays: paymentTermsDays ?? this.paymentTermsDays,
    defaultRefundPolicy: defaultRefundPolicy ?? this.defaultRefundPolicy,
    markedBy: markedBy ?? this.markedBy,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'firm_name': firmName,
    'wallet_name': walletName,
    'gcash_number': gcashNumber,
    'maya_number': mayaNumber,
    'default_interval_days': defaultIntervalDays,
    'due_soon_days': dueSoonDays,
    'payment_terms_days': paymentTermsDays,
    'default_refund_policy': defaultRefundPolicy.wire,
    'marked_by': markedBy,
  };

  /// Reads stored settings. A missing or unreadable value falls back to the
  /// default above - settings are preferences, not records, so a bad one is
  /// replaced rather than refused.
  static Settings fromJson(Map<String, Object?> json) {
    int whole(String key, int fallback) {
      final value = json[key];
      if (value is int && value > 0) return value;
      if (value is String) {
        final parsed = int.tryParse(value);
        if (parsed != null && parsed > 0) return parsed;
      }
      return fallback;
    }

    String text(String key) {
      final value = json[key];
      return value is String ? value : '';
    }

    const defaults = Settings();
    return Settings(
      firmName: text('firm_name'),
      walletName: text('wallet_name'),
      gcashNumber: text('gcash_number'),
      mayaNumber: text('maya_number'),
      defaultIntervalDays: whole(
        'default_interval_days',
        defaults.defaultIntervalDays,
      ),
      dueSoonDays: whole('due_soon_days', defaults.dueSoonDays),
      paymentTermsDays: whole('payment_terms_days', defaults.paymentTermsDays),
      defaultRefundPolicy: json['default_refund_policy'] is String
          ? RefundPolicy.fromWire(json['default_refund_policy'] as String)
          : defaults.defaultRefundPolicy,
      markedBy: text('marked_by'),
    );
  }
}
