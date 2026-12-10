import 'package:shared_preferences/shared_preferences.dart';


import '../core/api_client.dart';
import '../models/models.dart';


class Api {
  static final ApiClient _c = ApiClient.instance;


  static Future<void> login(String email, String password) async {
    final r = await _c.post('/api/Auth/login',
        body: {'email': email, 'password': password}) as Map<String, dynamic>;
    final roles = (r['roles'] as List).map((e) => e.toString()).toList();
    if (!roles.contains('Driver')) {
      throw ApiException('Mobilna aplikacija je namijenjena vozačima.');
    }
    await _c.setToken(r['token'] as String);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', '${r['firstName']} ${r['lastName']}');
    await prefs.setString('user_email', r['email'] as String);
  }


  static Future<void> register(
      String firstName, String lastName, String email, String password) async {
    await _c.post('/api/Auth/register', body: {
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'password': password,
    });
  }


  static Future<void> logout() async {
    try {
      await _c.post('/api/Auth/logout');
    } catch (_) {}
    await _c.setToken(null);
  }


  static Future<void> forgotPassword(String email) async {
    await _c.post('/api/Auth/forgot-password', body: {'email': email});
  }


  static Future<void> resetPassword(
      String email, String code, String newPassword) async {
    await _c.post('/api/Auth/reset-password',
        body: {'email': email, 'code': code, 'newPassword': newPassword});
  }


  static Future<ProfileDto> myProfile() async {
    final r = await _c.get('/api/Auth/profile');
    return ProfileDto.fromJson(r as Map<String, dynamic>);
  }


  static Future<void> updateProfile(String firstName, String lastName) async {
    final r = await _c.put('/api/Auth/profile',
        body: {'firstName': firstName, 'lastName': lastName}) as Map<String, dynamic>;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', '${r['firstName']} ${r['lastName']}');
  }


  static Future<void> changePassword(String current, String next) async {
    await _c.post('/api/Auth/change-password',
        body: {'currentPassword': current, 'newPassword': next});
  }


  static Future<PagedResult<SessionDto>> sessions({
    int page = 1,
    int? trackId,
    int? sessionTypeId,
    DateTime? from,
  }) async {
    final query = <String, dynamic>{
      'Page': page,
      'PageSize': 10,
      'AvailableOnly': true,
      if (trackId != null) 'TrackId': trackId,
      if (sessionTypeId != null) 'SessionTypeId': sessionTypeId,
      if (from != null) 'From': from.toIso8601String(),
    };
    final r = await _c.get('/api/Sessions', query: query);
    return PagedResult.fromJson(r, SessionDto.fromJson);
  }


  static Future<List<LookupDto>> tracks() async {
    final r = await _c.get('/api/Tracks', query: {'PageSize': 50});
    return PagedResult.fromJson(r, LookupDto.fromJson).items;
  }


  static Future<List<LookupDto>> sessionTypes() async {
    final r = await _c.get('/api/SessionTypes', query: {'PageSize': 50});
    return PagedResult.fromJson(r, LookupDto.fromJson).items;
  }


  static Future<List<EquipmentTypeDto>> equipmentTypes() async {
    final r = await _c.get('/api/EquipmentTypes', query: {'PageSize': 50});
    return PagedResult.fromJson(r, EquipmentTypeDto.fromJson).items;
  }


  static Future<void> createReservation(int sessionId, List<int> equipmentIds) async {
    await _c.post('/api/Reservations',
        body: {'sessionId': sessionId, 'equipmentTypeIds': equipmentIds});
  }


  static Future<PagedResult<ReservationDto>> reservations({int page = 1}) async {
    final r = await _c.get('/api/Reservations', query: {'Page': page, 'PageSize': 10});
    return PagedResult.fromJson(r, ReservationDto.fromJson);
  }


  static Future<void> cancelReservation(int id) async {
    await _c.post('/api/Reservations/$id/cancel');
  }


  static Future<PaymentIntentDto> createPaymentIntent(int reservationId) async {
    final r = await _c.post('/api/Payments/create-intent/$reservationId');
    return PaymentIntentDto.fromJson(r as Map<String, dynamic>);
  }


  static Future<MyStatsDto> myStats() async {
    final r = await _c.get('/api/LapResults/my/stats');
    return MyStatsDto.fromJson(r as Map<String, dynamic>);
  }


  static Future<PagedResult<LapResultDto>> myLapResults({int page = 1}) async {
    final r = await _c.get('/api/LapResults', query: {'Page': page, 'PageSize': 10});
    return PagedResult.fromJson(r, LapResultDto.fromJson);
  }


  static Future<List<RecommendationDto>> recommendations(int trackId) async {
    final r = await _c.get('/api/Recommendations', query: {'trackId': trackId});
    return (r as List)
        .map((e) => RecommendationDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }


  static Future<PagedResult<NotificationDto>> notifications({int page = 1}) async {
    final r = await _c.get('/api/Notifications', query: {'Page': page, 'PageSize': 15});
    return PagedResult.fromJson(r, NotificationDto.fromJson);
  }


  static Future<void> markNotificationRead(int id) async {
    await _c.post('/api/Notifications/$id/read');
  }


  static Future<void> markAllNotificationsRead() async {
    await _c.post('/api/Notifications/read-all');
  }


  static Future<LeaderboardDto> leaderboard({
    required int trackId,
    required String period,
    required int year,
    required int month,
    int page = 1,
  }) async {
    final r = await _c.get('/api/Leaderboard', query: {
      'TrackId': trackId,
      'Period': period,
      'Year': year,
      'Month': month,
      'Page': page,
      'PageSize': 20,
    });
    return LeaderboardDto.fromJson(r as Map<String, dynamic>);
  }
}