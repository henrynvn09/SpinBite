import 'package:app/models/spin_mode.dart';

class WheelCandidate {
  final String id;
  final String title;
  final String subtitle;
  final String mode; // cuisine, dish, restaurant
  final double rating;
  final int reviewCount;
  final double? price;
  final String mapUrl;
  final double? latitude;
  final double? longitude;

  SpinMode get spinMode => SpinMode.fromString(mode);

  WheelCandidate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.mode,
    required this.rating,
    this.reviewCount = 0,
    this.price,
    this.mapUrl = '',
    this.latitude,
    this.longitude,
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
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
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
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  WheelCandidate copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? mode,
    double? rating,
    int? reviewCount,
    double? price,
    String? mapUrl,
    double? latitude,
    double? longitude,
  }) {
    return WheelCandidate(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      mode: mode ?? this.mode,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      price: price ?? this.price,
      mapUrl: mapUrl ?? this.mapUrl,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WheelCandidate &&
        other.id == id &&
        other.title == title &&
        other.subtitle == subtitle &&
        other.mode == mode &&
        other.rating == rating &&
        other.reviewCount == reviewCount &&
        other.price == price &&
        other.mapUrl == mapUrl &&
        other.latitude == latitude &&
        other.longitude == longitude;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      title,
      subtitle,
      mode,
      rating,
      reviewCount,
      price,
      mapUrl,
      latitude,
      longitude,
    );
  }
}
