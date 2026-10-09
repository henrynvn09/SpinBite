class WheelCandidate {
  final String id;
  final String title;
  final String subtitle;
  final String mode; // cuisine, dish, restaurant
  final double rating;
  final int reviewCount;
  final double? price;
  final String mapUrl;

  WheelCandidate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.mode,
    required this.rating,
    this.reviewCount = 0,
    this.price,
    this.mapUrl = '',
  });

  factory WheelCandidate.fromJson(Map<String, dynamic> json) {
    return WheelCandidate(
      id: json['id']?.toString() ?? '',
      title: json['title'] ?? '',
      subtitle: json['subtitle'] ?? '',
      mode: json['mode'] ?? 'restaurant',
      rating: (json['rating'] as num?)?.toDouble() ?? 4.5,
      reviewCount: (json['review_count'] as num?)?.toInt() ?? 0,
      price: (json['price'] as num?)?.toDouble(),
      mapUrl: json['map_url'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'mode': mode,
      'rating': rating,
      'review_count': reviewCount,
      'price': price,
      'map_url': mapUrl,
    };
  }
}
