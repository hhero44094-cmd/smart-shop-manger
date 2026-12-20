class CashTransaction {
  final int? id;
  final String transactionType;
  final String sourceType;
  final int? referenceId;
  final String referenceNumber;
  final String title;
  final String partyName;
  final double amount;
  final double runningBalance;
  final String notes;
  final bool isVoid;
  final String transactionDate;
  final String createdAt;

  const CashTransaction({
    this.id,
    required this.transactionType,
    required this.sourceType,
    this.referenceId,
    this.referenceNumber = '',
    required this.title,
    this.partyName = '',
    required this.amount,
    this.runningBalance = 0,
    this.notes = '',
    this.isVoid = false,
    required this.transactionDate,
    required this.createdAt,
  });

  bool get isCashIn => transactionType == 'IN';

  factory CashTransaction.fromMap(Map<String, dynamic> map) {
    return CashTransaction(
      id: map['id'] as int?,
      transactionType: (map['transaction_type'] as String?) ?? '',
      sourceType: (map['source_type'] as String?) ?? '',
      referenceId: map['reference_id'] as int?,
      referenceNumber: (map['reference_number'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      partyName: (map['party_name'] as String?) ?? '',
      amount: ((map['amount'] as num?) ?? 0).toDouble(),
      runningBalance: ((map['running_balance'] as num?) ?? 0).toDouble(),
      notes: (map['notes'] as String?) ?? '',
      isVoid: ((map['is_void'] as int?) ?? 0) == 1,
      transactionDate: (map['transaction_date'] as String?) ?? '',
      createdAt: (map['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'transaction_type': transactionType,
      'source_type': sourceType,
      'reference_id': referenceId,
      'reference_number': referenceNumber,
      'title': title,
      'party_name': partyName,
      'amount': amount,
      'running_balance': runningBalance,
      'notes': notes,
      'is_void': isVoid ? 1 : 0,
      'transaction_date': transactionDate,
      'created_at': createdAt,
    };
  }

  CashTransaction copyWith({
    int? id,
    String? transactionType,
    String? sourceType,
    int? referenceId,
    String? referenceNumber,
    String? title,
    String? partyName,
    double? amount,
    double? runningBalance,
    String? notes,
    bool? isVoid,
    String? transactionDate,
    String? createdAt,
  }) {
    return CashTransaction(
      id: id ?? this.id,
      transactionType: transactionType ?? this.transactionType,
      sourceType: sourceType ?? this.sourceType,
      referenceId: referenceId ?? this.referenceId,
      referenceNumber: referenceNumber ?? this.referenceNumber,
      title: title ?? this.title,
      partyName: partyName ?? this.partyName,
      amount: amount ?? this.amount,
      runningBalance: runningBalance ?? this.runningBalance,
      notes: notes ?? this.notes,
      isVoid: isVoid ?? this.isVoid,
      transactionDate: transactionDate ?? this.transactionDate,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class CashClosing {
  final int? id;
  final String closingDate;
  final double openingCash;
  final double totalCashSales;
  final double cashFromCustomers;
  final double totalExpenses;
  final double cashToSuppliers;
  final double otherCashIn;
  final double otherCashOut;
  final double expectedClosingCash;
  final double actualCashCounted;
  final double difference;
  final String notes;
  final bool isLocked;
  final String createdAt;

  const CashClosing({
    this.id,
    required this.closingDate,
    this.openingCash = 0,
    this.totalCashSales = 0,
    this.cashFromCustomers = 0,
    this.totalExpenses = 0,
    this.cashToSuppliers = 0,
    this.otherCashIn = 0,
    this.otherCashOut = 0,
    this.expectedClosingCash = 0,
    this.actualCashCounted = 0,
    this.difference = 0,
    this.notes = '',
    this.isLocked = true,
    required this.createdAt,
  });

  factory CashClosing.fromMap(Map<String, dynamic> map) {
    return CashClosing(
      id: map['id'] as int?,
      closingDate: (map['closing_date'] as String?) ?? '',
      openingCash: ((map['opening_cash'] as num?) ?? 0).toDouble(),
      totalCashSales: ((map['total_cash_sales'] as num?) ?? 0).toDouble(),
      cashFromCustomers: ((map['cash_from_customers'] as num?) ?? 0).toDouble(),
      totalExpenses: ((map['total_expenses'] as num?) ?? 0).toDouble(),
      cashToSuppliers: ((map['cash_to_suppliers'] as num?) ?? 0).toDouble(),
      otherCashIn: ((map['other_cash_in'] as num?) ?? 0).toDouble(),
      otherCashOut: ((map['other_cash_out'] as num?) ?? 0).toDouble(),
      expectedClosingCash: ((map['expected_closing_cash'] as num?) ?? 0)
          .toDouble(),
      actualCashCounted: ((map['actual_cash_counted'] as num?) ?? 0).toDouble(),
      difference: ((map['difference'] as num?) ?? 0).toDouble(),
      notes: (map['notes'] as String?) ?? '',
      isLocked: ((map['is_locked'] as int?) ?? 1) == 1,
      createdAt: (map['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'closing_date': closingDate,
      'opening_cash': openingCash,
      'total_cash_sales': totalCashSales,
      'cash_from_customers': cashFromCustomers,
      'total_expenses': totalExpenses,
      'cash_to_suppliers': cashToSuppliers,
      'other_cash_in': otherCashIn,
      'other_cash_out': otherCashOut,
      'expected_closing_cash': expectedClosingCash,
      'actual_cash_counted': actualCashCounted,
      'difference': difference,
      'notes': notes,
      'is_locked': isLocked ? 1 : 0,
      'created_at': createdAt,
    };
  }

  CashClosing copyWith({
    int? id,
    String? closingDate,
    double? openingCash,
    double? totalCashSales,
    double? cashFromCustomers,
    double? totalExpenses,
    double? cashToSuppliers,
    double? otherCashIn,
    double? otherCashOut,
    double? expectedClosingCash,
    double? actualCashCounted,
    double? difference,
    String? notes,
    bool? isLocked,
    String? createdAt,
  }) {
    return CashClosing(
      id: id ?? this.id,
      closingDate: closingDate ?? this.closingDate,
      openingCash: openingCash ?? this.openingCash,
      totalCashSales: totalCashSales ?? this.totalCashSales,
      cashFromCustomers: cashFromCustomers ?? this.cashFromCustomers,
      totalExpenses: totalExpenses ?? this.totalExpenses,
      cashToSuppliers: cashToSuppliers ?? this.cashToSuppliers,
      otherCashIn: otherCashIn ?? this.otherCashIn,
      otherCashOut: otherCashOut ?? this.otherCashOut,
      expectedClosingCash: expectedClosingCash ?? this.expectedClosingCash,
      actualCashCounted: actualCashCounted ?? this.actualCashCounted,
      difference: difference ?? this.difference,
      notes: notes ?? this.notes,
      isLocked: isLocked ?? this.isLocked,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
