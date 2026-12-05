class Mosque {
  final String id;
  final String name;
  final double lat;
  final double lng;
  final String? address;
  final double? distance; // Jarak dalam meter dari user
  final String type;
  final String? imageUrl;
  final String? openingHours;

  const Mosque({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    required this.type,
    this.address,
    this.distance,
    this.imageUrl,
    this.openingHours,
  });

  factory Mosque.fromJson(Map<String, dynamic> json) {
    final tags = json['tags'] as Map<String, dynamic>? ?? {};
    return Mosque(
      id: json['id'].toString(),
      name: (tags['name'] as String?) ?? 'Masjid (Tanpa Nama)',
      lat: json['lat'] as double,
      lng: json['lon'] as double,
      address: _formatAddress(tags),
      type: _determineType(tags),
      imageUrl: tags['image'] as String?,
      openingHours: tags['opening_hours'] as String?,
    );
  }

  static String _determineType(Map<String, dynamic> tags) {
    final name = tags['name']?.toString().toLowerCase() ?? '';
    if (name.contains('musholla') || name.contains('langgar')) {
      return 'Musholla';
    }
    return 'Masjid';
  }

  static String? _formatAddress(Map<String, dynamic> tags) {
    if (tags['addr:full'] != null) return tags['addr:full'].toString();

    final street = tags['addr:street']?.toString();
    final houseNumber = tags['addr:housenumber']?.toString();
    final city = tags['addr:city']?.toString();
    final district = tags['addr:district']?.toString();
    final subdistrict = tags['addr:subdistrict']?.toString();
    final village =
        tags['addr:village']?.toString() ??
        tags['addr:hamlet']?.toString() ??
        tags['addr:place']?.toString();

    final List<String> parts = [];

    if (street != null) {
      parts.add(street + (houseNumber != null ? ' No. $houseNumber' : ''));
    } else if (village != null) {
      parts.add(village);
    }

    if (subdistrict != null) parts.add(subdistrict);
    if (district != null) parts.add(district);
    if (city != null) parts.add(city);

    if (parts.isNotEmpty) {
      return parts.join(', ');
    }

    return null;
  }

  Mosque copyWith({double? distance}) {
    return Mosque(
      id: id,
      name: name,
      lat: lat,
      lng: lng,
      address: address,
      distance: distance ?? this.distance,
      type: type,
      imageUrl: imageUrl,
      openingHours: openingHours,
    );
  }
}
