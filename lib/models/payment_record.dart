enum PaymentType {
  initial('首笔付款'),
  autoRenewal('自动续费'),
  manual('手动记账'),
  lifetime('永久买断');

  final String label;
  const PaymentType(this.label);

  static PaymentType fromName(String? value) {
    return PaymentType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => PaymentType.manual,
    );
  }
}

class PaymentRecord {
  final String id;
  final String subscriptionId;
  final String subscriptionName;
  final double amount;
  final String currency;
  final DateTime paidAt;
  final PaymentType type;
  final String? walletId;
  final String note;

  const PaymentRecord({
    required this.id,
    required this.subscriptionId,
    required this.subscriptionName,
    required this.amount,
    this.currency = 'CNY',
    required this.paidAt,
    this.type = PaymentType.manual,
    this.walletId,
    this.note = '',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'subscription_id': subscriptionId,
      'subscription_name': subscriptionName,
      'amount': amount,
      'currency': currency,
      'paid_at': paidAt.toIso8601String(),
      'type': type.name,
      'wallet_id': walletId,
      'note': note,
    };
  }

  factory PaymentRecord.fromMap(Map<String, dynamic> map) {
    final rawAmt = map['amount'];
    final amount = rawAmt is num
        ? rawAmt.toDouble()
        : (double.tryParse(rawAmt?.toString().trim() ?? '') ?? 0.0);
    final rawPaidAt =
        (map['paid_at'] ?? map['paidAt'])?.toString().trim() ?? '';
    final paidAt = DateTime.tryParse(rawPaidAt) ?? DateTime.now();
    final subId = (map['subscription_id'] ?? map['subscriptionId'])?.toString() ?? '';
    final subName =
        (map['subscription_name'] ?? map['subscriptionName'])?.toString() ?? '';
    final rawId = map['id']?.toString().trim() ?? '';
    return PaymentRecord(
      id: rawId.isNotEmpty
          ? rawId
          : 'pay_${subId}_${paidAt.millisecondsSinceEpoch}',
      subscriptionId: subId,
      subscriptionName: subName,
      amount: amount,
      currency: (map['currency']?.toString().trim().isNotEmpty == true)
          ? map['currency'].toString().trim()
          : 'CNY',
      paidAt: paidAt,
      type: PaymentType.fromName(map['type']?.toString()),
      walletId: (map['wallet_id'] ?? map['walletId'])?.toString(),
      note: map['note']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => toMap();
  factory PaymentRecord.fromJson(Map<String, dynamic> json) => PaymentRecord.fromMap(json);
}
