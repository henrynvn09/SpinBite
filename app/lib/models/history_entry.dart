import 'package:app/models/spin_mode.dart';
import 'package:app/models/wheel_candidate.dart';

class HistoryEntry {
  final String id;
  final String candidateId;
  final String title;
  final String subtitle;
  final SpinMode mode;
  final double rating;
  final String mapUrl;
  final double? latitude;
  final double? longitude;
  final DateTime spunAt;

  HistoryEntry({
    required this.id,
    required this.candidateId,
    required this.title,
    required this.subtitle,
    required this.mode,
    required this.rating,
    this.mapUrl = '',
    this.latitude,
    this.longitude,
    required this.spunAt,
  });

  factory HistoryEntry.fromCandidate(WheelCandidate candidate) {
    return HistoryEntry(
      id: '${candidate.id}_${DateTime.now().millisecondsSinceEpoch}',
      candidateId: candidate.id,
      title: candidate.title,
      subtitle: candidate.subtitle,
      mode: candidate.spinMode,
      rating: candidate.rating,
      mapUrl: candidate.mapUrl,
      latitude: candidate.latitude,
      longitude: candidate.longitude,
      spunAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'candidate_id': candidateId,
      'title': title,
      'subtitle': subtitle,
      'mode': mode.value,
      'rating': rating,
      'map_url': mapUrl,
      'latitude': latitude,
      'longitude': longitude,
      'spun_at': spunAt.toIso8601String(),
    };
  }

  factory HistoryEntry.fromJson(Map<String, dynamic> json) {
    return HistoryEntry(
      id: json['id'] ?? '',
      candidateId: json['candidate_id'] ?? '',
      title: json['title'] ?? '',
      subtitle: json['subtitle'] ?? '',
      mode: SpinMode.fromString(json['mode']),
      rating: (json['rating'] as num?)?.toDouble() ?? 4.5,
      mapUrl: json['map_url'] ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      spunAt: json['spun_at'] != null ? DateTime.parse(json['spun_at']) : DateTime.now(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is HistoryEntry &&
        other.id == id &&
        other.candidateId == candidateId &&
        other.title == title &&
        other.subtitle == subtitle &&
        other.mode == mode &&
        other.rating == rating &&
        other.mapUrl == mapUrl &&
        other.latitude == latitude &&
        other.longitude == longitude &&
        other.spunAt == spunAt;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      candidateId,
      title,
      subtitle,
      mode,
      rating,
      mapUrl,
      latitude,
      longitude,
      spunAt,
    );
  }
}
