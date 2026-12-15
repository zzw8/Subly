class PrepaidWallet {
  final String id;
  final String name;
  final double balance;
  final String currency;
  final String coverId;
  final DateTime updatedAt;

  const PrepaidWallet({
    required this.id,
    required this.name,
    required this.balance,
    this.currency = 'CNY',
    this.coverId = 'mist_blue',
    required this.updatedAt,
  });

  PrepaidWallet copyWith({
    String? id,
    String? name,
    double? balance,
    String? currency,
    String? coverId,
    DateTime? updatedAt,
  }) {
    return PrepaidWallet(
      id: id ?? this.id,
      name: name ?? this.name,
      balance: balance ?? this.balance,
      currency: currency ?? this.currency,
      coverId: coverId ?? this.coverId,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'balance': balance,
      'currency': currency,
      'cover_id': coverId,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory PrepaidWallet.fromMap(Map<String, dynamic> map) {
    final rawBal = map['balance'];
    final balance = rawBal is num
        ? rawBal.toDouble()
        : (double.tryParse(rawBal?.toString().trim() ?? '') ?? 0.0);
    final rawUpdated =
        (map['updated_at'] ?? map['updatedAt'])?.toString().trim() ?? '';
    final updatedAt = DateTime.tryParse(rawUpdated) ?? DateTime.now();
    final name = map['name']?.toString() ?? '';
    final rawId = map['id']?.toString().trim() ?? '';
    final cover = (map['cover_id'] ?? map['coverId'])?.toString().trim() ?? '';
    final currency = map['currency']?.toString().trim() ?? '';
    return PrepaidWallet(
      id: rawId.isNotEmpty
          ? rawId
          : 'wallet_${name.hashCode}_${updatedAt.millisecondsSinceEpoch}',
      name: name,
      balance: balance,
      currency: currency.isNotEmpty ? currency : 'CNY',
      coverId: cover.isNotEmpty ? cover : 'mist_blue',
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toJson() => toMap();
  factory PrepaidWallet.fromJson(Map<String, dynamic> json) => PrepaidWallet.fromMap(json);
}
