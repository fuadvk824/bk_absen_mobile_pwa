class CheckInOutModel {
  final String tanggal;
  final String? checkIn;
  final String? checkOut;
  final String? totalWaktu;
  final bool isOff;
  final bool isLeave;
  final String? limitLate;
  final bool hasShift;
  final bool isScheduleReady;
  final bool isSubmitHoliday;

  CheckInOutModel({
    required this.tanggal,
    this.checkIn,
    this.checkOut,
    this.totalWaktu,
    required this.isOff,
    this.isLeave = false,
    this.limitLate,
    this.hasShift = false,
    this.isScheduleReady = false,
     this.isSubmitHoliday = false,
  });

  factory CheckInOutModel.fromJson(Map<String, dynamic> json) {
    return CheckInOutModel(
      tanggal: json['tanggal'] ?? '',
      checkIn: json['check_in'],
      checkOut: json['check_out'],
      totalWaktu: json['total_waktu'],
      isOff: json['is_off'] ?? false,
      isLeave: json['is_leave'] ?? false,
      limitLate: json['limit_late'],
      hasShift: json['has_shift'] ?? false,
      isScheduleReady: json['is_schedule_ready'] ?? false,
       isSubmitHoliday: json['is_submit_holiday'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'tanggal': tanggal,
      'check_in': checkIn,
      'check_out': checkOut,
      'total_waktu': totalWaktu,
      'is_off': isOff,
      'is_leave': isLeave,
      'limit_late': limitLate,
      'has_shift': hasShift,
      'is_schedule_ready': isScheduleReady,
       'is_submit_holiday': isSubmitHoliday,
    };
  }
}