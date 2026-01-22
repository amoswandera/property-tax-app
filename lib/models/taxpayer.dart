class Taxpayer {
  final String id;
  final String ownerName;
  final String propertyNumber;
  final String address;
  final String mobileNumber;
  final String districtId;
  final double outstandingTaxAmount;
  final double totalPaid;
  final DateTime createdAt;
  final DateTime lastUpdated;
  final String createdBy;

  Taxpayer({
    required this.id,
    required this.ownerName,
    required this.propertyNumber,
    required this.address,
    required this.mobileNumber,
    required this.districtId,
    required this.outstandingTaxAmount,
    this.totalPaid = 0.0,
    required this.createdAt,
    required this.lastUpdated,
    required this.createdBy,
  });

  double get remainingBalance => outstandingTaxAmount - totalPaid;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ownerName': ownerName,
      'propertyNumber': propertyNumber,
      'address': address,
      'mobileNumber': mobileNumber,
      'districtId': districtId,
      'outstandingTaxAmount': outstandingTaxAmount,
      'totalPaid': totalPaid,
      'createdAt': createdAt.toIso8601String(),
      'lastUpdated': lastUpdated.toIso8601String(),
      'createdBy': createdBy,
    };
  }

  factory Taxpayer.fromMap(Map<String, dynamic> map) {
    return Taxpayer(
      id: map['id'],
      ownerName: map['ownerName'],
      propertyNumber: map['propertyNumber'],
      address: map['address'],
      mobileNumber: map['mobileNumber'],
      districtId: map['districtId'],
      outstandingTaxAmount: map['outstandingTaxAmount'].toDouble(),
      totalPaid: map['totalPaid']?.toDouble() ?? 0.0,
      createdAt: DateTime.parse(map['createdAt']),
      lastUpdated: DateTime.parse(map['lastUpdated']),
      createdBy: map['createdBy'],
    );
  }
}
