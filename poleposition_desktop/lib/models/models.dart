class PagedResult<T> {
  final List<T> items;
  final int totalCount;
  final int page;
  final int pageSize;

  PagedResult(this.items, this.totalCount, this.page, this.pageSize);

  factory PagedResult.fromJson(
      Map<String, dynamic> j, T Function(Map<String, dynamic>) f) {
    return PagedResult(
      (j['items'] as List).map((e) => f(e as Map<String, dynamic>)).toList(),
      j['totalCount'] as int,
      j['page'] as int,
      j['pageSize'] as int,
    );
  }

  int get totalPages => totalCount == 0 ? 1 : (totalCount / pageSize).ceil();
  bool get hasMore => page * pageSize < totalCount;
}

class LookupDto {
  final int id;
  final String name;
  LookupDto(this.id, this.name);
  factory LookupDto.fromJson(Map<String, dynamic> j) =>
      LookupDto(j['id'] as int, j['name'] as String);
}

class TrackDto {
  final int id;
  final String name;
  final String location;
  final String? description;
  final double lengthMeters;

  TrackDto(this.id, this.name, this.location, this.description, this.lengthMeters);

  factory TrackDto.fromJson(Map<String, dynamic> j) => TrackDto(
        j['id'] as int,
        j['name'] as String,
        j['location'] as String,
        j['description'] as String?,
        (j['lengthMeters'] as num).toDouble(),
      );
}
class SessionTypeDto {
  final int id;
  final String name;
  final String? description;

  SessionTypeDto(this.id, this.name, this.description);

  factory SessionTypeDto.fromJson(Map<String, dynamic> j) => SessionTypeDto(
        j['id'] as int,
        j['name'] as String,
        j['description'] as String?,
      );
}

class EquipmentTypeDto {
  final int id;
  final String name;
  final double additionalPrice;

  EquipmentTypeDto(this.id, this.name, this.additionalPrice);

  factory EquipmentTypeDto.fromJson(Map<String, dynamic> j) => EquipmentTypeDto(
        j['id'] as int,
        j['name'] as String,
        (j['additionalPrice'] as num).toDouble(),
      );
}
class KartDto {
  final int id;
  final String code;
  final String model;
  final int trackId;
  final String trackName;
  final String status;

  KartDto(this.id, this.code, this.model, this.trackId, this.trackName, this.status);

  factory KartDto.fromJson(Map<String, dynamic> j) => KartDto(
        j['id'] as int,
        j['code'] as String,
        j['model'] as String,
        j['trackId'] as int,
        (j['trackName'] ?? '') as String,
        j['status'].toString(),
      );
}

class MaintenanceDto {
  final int id;
  final int kartId;
  final String kartCode;
  final DateTime scheduledDate;
  final DateTime? completedDate;
  final bool isCompleted;
  final String description;

  MaintenanceDto(this.id, this.kartId, this.kartCode, this.scheduledDate,
      this.completedDate, this.isCompleted, this.description);

  factory MaintenanceDto.fromJson(Map<String, dynamic> j) => MaintenanceDto(
        j['id'] as int,
        j['kartId'] as int,
        (j['kartCode'] ?? '') as String,
        DateTime.parse(j['scheduledDate'] as String),
        j['completedDate'] == null
            ? null
            : DateTime.parse(j['completedDate'] as String),
        j['isCompleted'] as bool,
        (j['description'] ?? '') as String,
      );
}

class IncidentDto {
  final int id;
  final int kartId;
  final String kartCode;
  final String description;
  final DateTime reportedAt;

  IncidentDto(this.id, this.kartId, this.kartCode, this.description, this.reportedAt);

  factory IncidentDto.fromJson(Map<String, dynamic> j) => IncidentDto(
        j['id'] as int,
        j['kartId'] as int,
        (j['kartCode'] ?? '') as String,
        (j['description'] ?? '') as String,
        DateTime.parse(j['reportedAt'] as String),
      );
}
class ReservationEquipmentDto {
  final String name;
  final double additionalPrice;

  ReservationEquipmentDto(this.name, this.additionalPrice);

  factory ReservationEquipmentDto.fromJson(Map<String, dynamic> j) =>
      ReservationEquipmentDto(
        j['name'] as String,
        (j['additionalPrice'] as num).toDouble(),
      );
}

class ReservationDto {
  final int id;
  final String driverName;
  final String driverEmail;
  final DateTime sessionStart;
  final DateTime sessionEnd;
  final String trackName;
  final String sessionTypeName;
  final String kartCode;
  final double totalPrice;
  final String status;
  final List<ReservationEquipmentDto> equipment;
  final String? reviewedByName;
  final DateTime? reviewedAt;
  final String? rejectionReason;
  final String? paymentStatus;
  final bool isPaid;
  final DateTime createdAt;

  ReservationDto({
    required this.id,
    required this.driverName,
    required this.driverEmail,
    required this.sessionStart,
    required this.sessionEnd,
    required this.trackName,
    required this.sessionTypeName,
    required this.kartCode,
    required this.totalPrice,
    required this.status,
    required this.equipment,
    required this.reviewedByName,
    required this.reviewedAt,
    required this.rejectionReason,
    required this.paymentStatus,
    required this.isPaid,
    required this.createdAt,
  });

  factory ReservationDto.fromJson(Map<String, dynamic> j) => ReservationDto(
        id: j['id'] as int,
        driverName: (j['driverName'] ?? '') as String,
        driverEmail: (j['driverEmail'] ?? '') as String,
        sessionStart: DateTime.parse(j['sessionStart'] as String),
        sessionEnd: DateTime.parse(j['sessionEnd'] as String),
        trackName: (j['trackName'] ?? '') as String,
        sessionTypeName: (j['sessionTypeName'] ?? '') as String,
        kartCode: (j['kartCode'] ?? '') as String,
        totalPrice: (j['totalPrice'] as num).toDouble(),
        status: j['status'].toString(),
        equipment: ((j['equipment'] ?? []) as List)
            .map((e) => ReservationEquipmentDto.fromJson(e as Map<String, dynamic>))
            .toList(),
        reviewedByName: j['reviewedByName'] as String?,
        reviewedAt: j['reviewedAt'] == null
            ? null
            : DateTime.parse(j['reviewedAt'] as String),
        rejectionReason: j['rejectionReason'] as String?,
        paymentStatus: j['paymentStatus']?.toString(),
        isPaid: (j['isPaid'] ?? false) as bool,
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}
class SessionDto {
  final int id;
  final int trackId;
  final String trackName;
  final int sessionTypeId;
  final String sessionTypeName;
  final int kartId;
  final String kartCode;
  final String? instructorId;
  final String? instructorName;
  final DateTime startTime;
  final DateTime endTime;
  final double price;
  final String status;
  final bool isBooked;

  SessionDto({
    required this.id,
    required this.trackId,
    required this.trackName,
    required this.sessionTypeId,
    required this.sessionTypeName,
    required this.kartId,
    required this.kartCode,
    required this.instructorId,
    required this.instructorName,
    required this.startTime,
    required this.endTime,
    required this.price,
    required this.status,
    required this.isBooked,
  });

  factory SessionDto.fromJson(Map<String, dynamic> j) => SessionDto(
        id: j['id'] as int,
        trackId: j['trackId'] as int,
        trackName: (j['trackName'] ?? '') as String,
        sessionTypeId: j['sessionTypeId'] as int,
        sessionTypeName: (j['sessionTypeName'] ?? '') as String,
        kartId: j['kartId'] as int,
        kartCode: (j['kartCode'] ?? '') as String,
        instructorId: j['instructorId'] as String?,
        instructorName: j['instructorName'] as String?,
        startTime: DateTime.parse(j['startTime'] as String),
        endTime: DateTime.parse(j['endTime'] as String),
        price: (j['price'] as num).toDouble(),
        status: j['status'].toString(),
        isBooked: (j['isBooked'] ?? false) as bool,
      );
}