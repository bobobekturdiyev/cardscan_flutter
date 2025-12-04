class CardResult {
  CardResult({required this.pan});

  final String pan;

  factory CardResult.fromJson(Map<String, dynamic> json) =>
      CardResult(pan: json['pan'] as String? ?? '');
}
