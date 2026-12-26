enum EventLifecycle { active, live, closed, cancelled }

class Event {
  final String id;
  final String communityId;
  final String title;
  final String? description;
  final String? imageUrl;
  final String? videoUrl;
  final String? category;
  final DateTime startDate;
  final DateTime? endDate;
  final String? location;
  final double? latitude;
  final double? longitude;
  final int? capacity;
  final double price;
  final int bookedCount;
  final String status;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String? communityName;

  /// Straight-line distance from the user, when supplied by the
  /// `events_with_distance` RPC. Null on plain catalogue reads.
  final double? distanceKm;

  Event({
    required this.id,
    required this.communityId,
    required this.title,
    this.description,
    this.imageUrl,
    this.videoUrl,
    this.category,
    required this.startDate,
    this.endDate,
    this.location,
    this.latitude,
    this.longitude,
    this.capacity,
    this.price = 0,
    this.bookedCount = 0,
    this.status = 'draft',
    this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.communityName,
    this.distanceKm,
  });

  factory Event.fromMap(Map<String, dynamic> map) {
    String? communityName;
    if (map['communities'] != null) {
      final communities = map['communities'];
      if (communities is Map<String, dynamic>) {
        communityName = communities['name'] as String?;
      }
    }
    // The distance RPC returns a flat `community_name` column instead of the
    // `communities` embed used by the plain catalogue queries.
    communityName ??= map['community_name'] as String?;
    return Event(
      id: map['id'] as String,
      communityId: map['community_id'] as String,
      title: map['title'] as String,
      description: map['description'] as String?,
      imageUrl: map['image_url'] as String?,
      videoUrl: map['video_url'] as String?,
      category: map['category'] as String?,
      startDate: DateTime.parse(map['start_date'] as String).toLocal(),
      endDate: map['end_date'] != null
          ? DateTime.parse(map['end_date'] as String).toLocal()
          : null,
      location: map['location'] as String?,
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      capacity: map['capacity'] as int?,
      price: (map['price'] as num?)?.toDouble() ?? 0,
      bookedCount: map['booked_count'] as int? ?? 0,
      status: map['status'] as String? ?? 'draft',
      createdBy: map['created_by'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String).toLocal(),
      updatedAt: DateTime.parse(map['updated_at'] as String).toLocal(),
      deletedAt: map['deleted_at'] != null
          ? DateTime.parse(map['deleted_at'] as String).toLocal()
          : null,
      communityName: communityName,
      distanceKm: (map['distance_km'] as num?)?.toDouble(),
    );
  }

  EventLifecycle lifecycle([DateTime? now]) {
    final n = now ?? DateTime.now();
    if (status == 'cancelled' || status == 'cancelling') {
      return EventLifecycle.cancelled;
    }
    if (status == 'completed') return EventLifecycle.closed;
    final end = endDate;
    if (end != null && n.isAfter(end)) return EventLifecycle.closed;
    if (!n.isBefore(startDate)) return EventLifecycle.live;
    return EventLifecycle.active;
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'community_id': communityId,
    'title': title,
    if (description != null) 'description': description,
    if (imageUrl != null) 'image_url': imageUrl,
    if (videoUrl != null) 'video_url': videoUrl,
    if (category != null) 'category': category,
    'start_date': startDate.toIso8601String(),
    if (endDate != null) 'end_date': endDate!.toIso8601String(),
    if (location != null) 'location': location,
    if (latitude != null) 'latitude': latitude,
    if (longitude != null) 'longitude': longitude,
    if (capacity != null) 'capacity': capacity,
    'price': price,
    'booked_count': bookedCount,
    'status': status,
    'created_by': createdBy,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
    if (deletedAt != null) 'deleted_at': deletedAt!.toIso8601String(),
    if (distanceKm != null) 'distance_km': distanceKm,
  };
}
