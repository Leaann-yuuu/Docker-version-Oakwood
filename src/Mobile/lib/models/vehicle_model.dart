class VehicleModel {
  final int vehicleId;
  final String plateNumber;
  final String carModel;
  final String carColor;
  final bool isPrimary;
  final String status;
  final String? orCrImage;

  const VehicleModel({
    required this.vehicleId,
    required this.plateNumber,
    required this.carModel,
    required this.carColor,
    required this.isPrimary,
    required this.status,
    this.orCrImage,
  });

  factory VehicleModel.fromJson(Map<String, dynamic> json) {
    final rawPrimary = json['is_primary'];
    final primary = rawPrimary == true || rawPrimary == 1 || rawPrimary == '1';
    return VehicleModel(
      vehicleId: (json['vehicle_id'] as num?)?.toInt() ?? 0,
      plateNumber: (json['plate_number'] as String? ?? '').trim(),
      carModel: (json['car_model'] as String? ?? '').trim(),
      carColor: (json['car_color'] as String? ?? '').trim(),
      isPrimary: primary,
      status: ((json['status'] as String?) ?? 'approved').toLowerCase(),
      orCrImage: json['or_cr_image'] as String?,
    );
  }
}
