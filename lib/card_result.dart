class CardResult {
  CardResult({
    required this.pan,
    required this.cardHolderName,
    required this.expireDate,
  });

  final String pan;
  final String cardHolderName;
  final String expireDate;

  factory CardResult.fromJson(Map<String, dynamic> json) => CardResult(
        pan: json['pan'] as String? ?? '',
        cardHolderName: json['cardHolderName'] as String? ?? '',
        expireDate: json['expireDate'] as String? ?? '',
      );
}
