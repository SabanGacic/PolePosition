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

  bool get hasMore => page * pageSize < totalCount;
}

class LookupDto {
  final int id;
  final String name;
  LookupDto(this.id, this.name);
  factory LookupDto.fromJson(Map<String, dynamic> j) =>
      LookupDto(j['id'] as int, j['name'] as String);
}

class EquipmentTypeDto {
  final int id;
  final String name;
  final double additionalPrice;
  EquipmentTypeDto(this.id, this.name, this.additionalPrice);
  factory EquipmentTypeDto.fromJson(Map<String, dynamic> j) => EquipmentTypeDto(
      j['id'] as int, j['name'] as String, (j['additionalPrice'] as num).toDouble());
}

class SessionDto {
  final int id;
  final String trackName;
  final String sessionTypeName;
  final String kartCode;
  final String? instructorName;
  final DateTime startTime;
  final DateTime endTime;
  final double price;
  final bool isBooked;

  SessionDto({
    required this.id,
    required this.trackName,
    required this.sessionTypeName,
    required this.kartCode,
    required this.instructorName,
    required this.startTime,
    required this.endTime,
    required this.price,
    required this.isBooked,
  });

  factory SessionDto.fromJson(Map<String, dynamic> j) => SessionDto(
        id: j['id'] as int,
        trackName: (j['trackName'] ?? '') as String,
        sessionTypeName: (j['sessionTypeName'] ?? '') as String,
        kartCode: (j['kartCode'] ?? '') as String,
        instructorName: j['instructorName'] as String?,
        startTime: DateTime.parse(j['startTime'] as String),
        endTime: DateTime.parse(j['endTime'] as String),
        price: (j['price'] as num).toDouble(),
        isBooked: (j['isBooked'] ?? false) as bool,
      );
}

class ReservationDto {
  final int id;
  final String trackName;
  final String sessionTypeName;
  final String kartCode;
  final DateTime sessionStart;
  final DateTime sessionEnd;
  final double totalPrice;
  final String status;
  final String? rejectionReason;
  final String paymentStatus;
  final bool isPaid;
  final List<String> equipment;

  ReservationDto({
    required this.id,
    required this.trackName,
    required this.sessionTypeName,
    required this.kartCode,
    required this.sessionStart,
    required this.sessionEnd,
    required this.totalPrice,
    required this.status,
    required this.rejectionReason,
    required this.paymentStatus,
    required this.isPaid,
    required this.equipment,
  });

  factory ReservationDto.fromJson(Map<String, dynamic> j) => ReservationDto(
        id: j['id'] as int,
        trackName: (j['trackName'] ?? '') as String,
        sessionTypeName: (j['sessionTypeName'] ?? '') as String,
        kartCode: (j['kartCode'] ?? '') as String,
        sessionStart: DateTime.parse(j['sessionStart'] as String),
        sessionEnd: DateTime.parse(j['sessionEnd'] as String),
        totalPrice: (j['totalPrice'] as num).toDouble(),
        status: j['status'].toString(),
        rejectionReason: j['rejectionReason'] as String?,
        paymentStatus: (j['paymentStatus'] ?? '').toString(),
        isPaid: (j['isPaid'] ?? false) as bool,
        equipment: ((j['equipment'] ?? []) as List)
            .map((e) => (e as Map<String, dynamic>)['name'].toString())
            .toList(),
      );
}

class RecommendationDto {
  final int sessionTypeId;
  final String sessionTypeName;
  final String source;
  final String reason;

  RecommendationDto(this.sessionTypeId, this.sessionTypeName, this.source, this.reason);

  factory RecommendationDto.fromJson(Map<String, dynamic> j) => RecommendationDto(
        j['sessionTypeId'] as int,
        j['sessionTypeName'] as String,
        j['source'].toString(),
        j['reason'] as String,
      );
}

class NotificationDto {
  final int id;
  final String title;
  final String text;
  final bool isRead;
  final DateTime createdAt;

  NotificationDto(this.id, this.title, this.text, this.isRead, this.createdAt);

  factory NotificationDto.fromJson(Map<String, dynamic> j) => NotificationDto(
        j['id'] as int,
        j['title'] as String,
        j['text'] as String,
        j['isRead'] as bool,
        DateTime.parse(j['createdAt'] as String),
      );
}

class LeaderboardEntryDto {
  final int rank;
  final String driverName;
  final String bestLapText;
  final int resultsCount;
  final bool isCurrentUser;

  LeaderboardEntryDto(this.rank, this.driverName, this.bestLapText,
      this.resultsCount, this.isCurrentUser);

  factory LeaderboardEntryDto.fromJson(Map<String, dynamic> j) =>
      LeaderboardEntryDto(
        j['rank'] as int,
        j['driverName'] as String,
        j['bestLapText'] as String,
        j['resultsCount'] as int,
        (j['isCurrentUser'] ?? false) as bool,
      );
}

class LeaderboardDto {
  final PagedResult<LeaderboardEntryDto> entries;
  final LeaderboardEntryDto? me;

  LeaderboardDto(this.entries, this.me);

  factory LeaderboardDto.fromJson(Map<String, dynamic> j) => LeaderboardDto(
        PagedResult.fromJson(
            j['entries'] as Map<String, dynamic>, LeaderboardEntryDto.fromJson),
        j['me'] == null
            ? null
            : LeaderboardEntryDto.fromJson(j['me'] as Map<String, dynamic>),
      );
}

class LapResultDto {
  final int id;
  final int sessionId;
  final DateTime sessionStart;
  final String trackName;
  final int lapTimeMs;
  final String lapTimeText;
  final int position;

  LapResultDto({
    required this.id,
    required this.sessionId,
    required this.sessionStart,
    required this.trackName,
    required this.lapTimeMs,
    required this.lapTimeText,
    required this.position,
  });

  factory LapResultDto.fromJson(Map<String, dynamic> j) => LapResultDto(
        id: j['id'] as int,
        sessionId: j['sessionId'] as int,
        sessionStart: DateTime.parse(j['sessionStart'] as String),
        trackName: (j['trackName'] ?? '') as String,
        lapTimeMs: j['lapTimeMs'] as int,
        lapTimeText: (j['lapTimeText'] ?? '') as String,
        position: j['position'] as int,
      );
}

class BestLapDto {
  final String trackName;
  final int bestLapMs;
  final String bestLapText;
  final DateTime date;

  BestLapDto(this.trackName, this.bestLapMs, this.bestLapText, this.date);

  factory BestLapDto.fromJson(Map<String, dynamic> j) => BestLapDto(
        (j['trackName'] ?? '') as String,
        j['bestLapMs'] as int,
        (j['bestLapText'] ?? '') as String,
        DateTime.parse(j['date'] as String),
      );
}

class ProgressPointDto {
  final DateTime date;
  final String trackName;
  final int lapTimeMs;
  final int position;

  ProgressPointDto(this.date, this.trackName, this.lapTimeMs, this.position);

  factory ProgressPointDto.fromJson(Map<String, dynamic> j) => ProgressPointDto(
        DateTime.parse(j['date'] as String),
        (j['trackName'] ?? '') as String,
        j['lapTimeMs'] as int,
        j['position'] as int,
      );
}

class MyStatsDto {
  final int totalResults;
  final int averageLapMs;
  final List<BestLapDto> bestLaps;
  final List<ProgressPointDto> progress;

  MyStatsDto(this.totalResults, this.averageLapMs, this.bestLaps, this.progress);

  factory MyStatsDto.fromJson(Map<String, dynamic> j) => MyStatsDto(
        j['totalResults'] as int,
        j['averageLapMs'] as int,
        ((j['bestLaps'] ?? []) as List)
            .map((e) => BestLapDto.fromJson(e as Map<String, dynamic>))
            .toList(),
        ((j['progress'] ?? []) as List)
            .map((e) => ProgressPointDto.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class ProfileDto {
  final String firstName;
  final String lastName;
  final String email;

  ProfileDto(this.firstName, this.lastName, this.email);

  factory ProfileDto.fromJson(Map<String, dynamic> j) => ProfileDto(
        j['firstName'] as String,
        j['lastName'] as String,
        j['email'] as String,
      );
}

class PaymentIntentDto {
  final double amount;
  final String currency;
  final String clientSecret;
  final String publishableKey;

  PaymentIntentDto(this.amount, this.currency, this.clientSecret, this.publishableKey);

  factory PaymentIntentDto.fromJson(Map<String, dynamic> j) => PaymentIntentDto(
        (j['amount'] as num).toDouble(),
        j['currency'] as String,
        j['clientSecret'] as String,
        j['publishableKey'] as String,
      );
}