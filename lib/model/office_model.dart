class OfficeModel {
  final double latitude;
  final double longitude;
  final double radius;

  OfficeModel({
    required this.latitude,
    required this.longitude,
    required this.radius,
  });

  factory OfficeModel.fromJson(Map<String, dynamic> json) {
    return OfficeModel(
      latitude: json['latitude'],
      longitude: json['longitude'],
      radius: json['radius'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'latitude': latitude,
      'longitude': longitude,
      'radius': radius,
    };
  }
}

