enum PaymentType { paid, promise, refuse }

enum PaymentStatus {
  completed,
  pending,
  failed,
  refunded,
}

class Payment {
  final String id;
  final String taxpayerId;
  final String collectorId;
  final PaymentType paymentType;
  final double amount;
  final DateTime paymentDate;
  final String? promiseDate;
  final String? refuseReason;
  final String? comments;
  final String transactionId;
  final String receiptNumber;
  final String receiptUrl;
  final PaymentStatus status;
  final DateTime createdAt;

  Payment({
    required this.id,
    required this.taxpayerId,
    required this.collectorId,
    required this.paymentType,
    required this.amount,
    required this.paymentDate,
    this.promiseDate,
    this.refuseReason,
    this.comments,
    required this.transactionId,
    this.receiptNumber = '',
    required this.receiptUrl,
    this.status = PaymentStatus.completed,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'taxpayerId': taxpayerId,
      'collectorId': collectorId,
      'paymentType': paymentType.name,
      'amount': amount,
      'paymentDate': paymentDate.toIso8601String(),
      'promiseDate': promiseDate,
      'refuseReason': refuseReason,
      'comments': comments,
      'transactionId': transactionId,
      'receiptNumber': receiptNumber,
      'receiptUrl': receiptUrl,
      'status': status.name,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Payment.fromMap(Map<String, dynamic> map) {
    return Payment(
      id: map['id'],
      taxpayerId: map['taxpayerId'],
      collectorId: map['collectorId'],
      paymentType: PaymentType.values.firstWhere(
        (e) => e.name == map['paymentType'],
        orElse: () => PaymentType.paid,
      ),
      amount: map['amount'].toDouble(),
      paymentDate: DateTime.parse(map['paymentDate']),
      promiseDate: map['promiseDate'],
      refuseReason: map['refuseReason'],
      comments: map['comments'],
      transactionId: map['transactionId'] as String,
      receiptNumber: map['receiptNumber'] as String? ?? '',
      receiptUrl: map['receiptUrl'] as String,
      status: PaymentStatus.values.firstWhere(
        (e) => e.toString() == 'PaymentStatus.${map['status'] ?? 'completed'}' 
            || e.toString() == map['status'],
        orElse: () => PaymentStatus.completed,
      ),
      createdAt: DateTime.parse(map['createdAt'] as String),
    );
  }
}
