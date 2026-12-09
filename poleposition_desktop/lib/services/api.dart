import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';
import '../core/roles.dart';
import '../models/models.dart';

class Api {
  static final ApiClient _c = ApiClient.instance;

  static Future<void> login(String email, String password) async {
    final r = await _c.post('/api/Auth/login',
        body: {'email': email, 'password': password}) as Map<String, dynamic>;
    final roles = (r['roles'] as List).map((e) => e.toString()).toList();
    if (!roles.contains(Roles.admin)) {
      throw ApiException('Desktop aplikacija je namijenjena administratorima.');
    }
    await _c.setToken(r['token'] as String);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', '${r['firstName']} ${r['lastName']}');
    await prefs.setString('user_email', r['email'] as String);
  }

  static Future<void> logout() async {
    try {
      await _c.post('/api/Auth/logout');
    } catch (_) {}
    await _c.setToken(null);
  }

  static Future<PagedResult<TrackDto>> tracks({int page = 1, String? name}) async {
    final r = await _c.get('/api/Tracks', query: {
      'Page': page,
      'PageSize': 10,
      if (name != null && name.isNotEmpty) 'Name': name,
    });
    return PagedResult.fromJson(r, TrackDto.fromJson);
  }

  static Future<void> saveTrack(int? id, Map<String, dynamic> body) async {
    if (id == null) {
      await _c.post('/api/Tracks', body: body);
    } else {
      await _c.put('/api/Tracks/$id', body: body);
    }
  }

  static Future<void> deleteTrack(int id) async {
    await _c.delete('/api/Tracks/$id');
  }

    static Future<PagedResult<SessionTypeDto>> sessionTypes(
      {int page = 1, String? name}) async {
    final r = await _c.get('/api/SessionTypes', query: {
      'Page': page,
      'PageSize': 10,
      if (name != null && name.isNotEmpty) 'Name': name,
    });
    return PagedResult.fromJson(r, SessionTypeDto.fromJson);
  }

  static Future<void> saveSessionType(int? id, Map<String, dynamic> body) async {
    if (id == null) {
      await _c.post('/api/SessionTypes', body: body);
    } else {
      await _c.put('/api/SessionTypes/$id', body: body);
    }
  }

  static Future<void> deleteSessionType(int id) async {
    await _c.delete('/api/SessionTypes/$id');
  }

  static Future<PagedResult<EquipmentTypeDto>> equipmentTypes(
      {int page = 1, String? name}) async {
    final r = await _c.get('/api/EquipmentTypes', query: {
      'Page': page,
      'PageSize': 10,
      if (name != null && name.isNotEmpty) 'Name': name,
    });
    return PagedResult.fromJson(r, EquipmentTypeDto.fromJson);
  }

  static Future<void> saveEquipmentType(int? id, Map<String, dynamic> body) async {
    if (id == null) {
      await _c.post('/api/EquipmentTypes', body: body);
    } else {
      await _c.put('/api/EquipmentTypes/$id', body: body);
    }
  }

  static Future<void> deleteEquipmentType(int id) async {
    await _c.delete('/api/EquipmentTypes/$id');
  }

    static String _endOfDay(DateTime d) =>
      DateTime(d.year, d.month, d.day, 23, 59, 59).toIso8601String();

  static Future<List<TrackDto>> trackLookup() async {
    final r = await _c.get('/api/Tracks', query: {'PageSize': 100});
    return PagedResult.fromJson(r, TrackDto.fromJson).items;
  }

  static Future<List<KartDto>> kartLookup() async {
    final r = await _c.get('/api/Karts', query: {'PageSize': 100});
    return PagedResult.fromJson(r, KartDto.fromJson).items;
  }

  static Future<PagedResult<KartDto>> karts({
    int page = 1,
    String? search,
    int? trackId,
    String? status,
  }) async {
    final r = await _c.get('/api/Karts', query: {
      'Page': page,
      'PageSize': 10,
      if (search != null && search.isNotEmpty) 'Search': search,
      if (trackId != null) 'TrackId': trackId,
      if (status != null) 'Status': status,
    });
    return PagedResult.fromJson(r, KartDto.fromJson);
  }

  static Future<void> saveKart(int? id, Map<String, dynamic> body) async {
    if (id == null) {
      await _c.post('/api/Karts', body: body);
    } else {
      await _c.put('/api/Karts/$id', body: body);
    }
  }

  static Future<void> deleteKart(int id) async {
    await _c.delete('/api/Karts/$id');
  }

  static Future<PagedResult<MaintenanceDto>> maintenance({
    int page = 1,
    int? kartId,
    bool? isCompleted,
    DateTime? from,
    DateTime? to,
  }) async {
    final r = await _c.get('/api/Maintenance', query: {
      'Page': page,
      'PageSize': 10,
      if (kartId != null) 'KartId': kartId,
      if (isCompleted != null) 'IsCompleted': isCompleted,
      if (from != null) 'From': from.toIso8601String(),
      if (to != null) 'To': _endOfDay(to),
    });
    return PagedResult.fromJson(r, MaintenanceDto.fromJson);
  }

  static Future<void> createMaintenance(Map<String, dynamic> body) async {
    await _c.post('/api/Maintenance', body: body);
  }

  static Future<void> updateMaintenance(int id, Map<String, dynamic> body) async {
    await _c.put('/api/Maintenance/$id', body: body);
  }

  static Future<void> completeMaintenance(int id) async {
    await _c.post('/api/Maintenance/$id/complete');
  }

  static Future<void> deleteMaintenance(int id) async {
    await _c.delete('/api/Maintenance/$id');
  }

  static Future<PagedResult<IncidentDto>> incidents({
    int page = 1,
    int? kartId,
    DateTime? from,
    DateTime? to,
  }) async {
    final r = await _c.get('/api/Incidents', query: {
      'Page': page,
      'PageSize': 10,
      if (kartId != null) 'KartId': kartId,
      if (from != null) 'From': from.toIso8601String(),
      if (to != null) 'To': _endOfDay(to),
    });
    return PagedResult.fromJson(r, IncidentDto.fromJson);
  }

  static Future<void> createIncident(Map<String, dynamic> body) async {
    await _c.post('/api/Incidents', body: body);
  }

  static Future<void> updateIncident(int id, Map<String, dynamic> body) async {
    await _c.put('/api/Incidents/$id', body: body);
  }

  static Future<void> deleteIncident(int id) async {
    await _c.delete('/api/Incidents/$id');
  }
    static Future<List<SessionTypeDto>> sessionTypeLookup() async {
    final r = await _c.get('/api/SessionTypes', query: {'PageSize': 100});
    return PagedResult.fromJson(r, SessionTypeDto.fromJson).items;
  }

  static Future<PagedResult<ReservationDto>> reservations({
    int page = 1,
    String? status,
    int? sessionTypeId,
    String? search,
    DateTime? from,
    DateTime? to,
  }) async {
    final r = await _c.get('/api/Reservations', query: {
      'Page': page,
      'PageSize': 10,
      if (status != null) 'Status': status,
      if (sessionTypeId != null) 'SessionTypeId': sessionTypeId,
      if (search != null && search.isNotEmpty) 'Search': search,
      if (from != null) 'From': from.toIso8601String(),
      if (to != null) 'To': _endOfDay(to),
    });
    return PagedResult.fromJson(r, ReservationDto.fromJson);
  }

  static Future<void> approveReservation(int id) async {
    await _c.post('/api/Reservations/$id/approve');
  }

  static Future<void> rejectReservation(int id, String reason) async {
    await _c.post('/api/Reservations/$id/reject', body: {'reason': reason});
  }

  static Future<void> cancelReservation(int id) async {
    await _c.post('/api/Reservations/$id/cancel');
  }
    static Future<List<SessionDto>> sessionsInRange({
    required DateTime from,
    required DateTime to,
    int? trackId,
  }) async {
    final all = <SessionDto>[];
    var page = 1;
    while (true) {
      final r = await _c.get('/api/Sessions', query: {
        'Page': page,
        'PageSize': 100,
        'From': from.toIso8601String(),
        'To': _endOfDay(to),
        if (trackId != null) 'TrackId': trackId,
      });
      final result = PagedResult.fromJson(r, SessionDto.fromJson);
      all.addAll(result.items);
      if (!result.hasMore) break;
      page++;
    }
    return all;
  }

  static Future<void> saveSession(int? id, Map<String, dynamic> body) async {
    if (id == null) {
      await _c.post('/api/Sessions', body: body);
    } else {
      await _c.put('/api/Sessions/$id', body: body);
    }
  }

  static Future<void> confirmSession(int id) async {
    await _c.post('/api/Sessions/$id/confirm');
  }

  static Future<void> completeSession(int id) async {
    await _c.post('/api/Sessions/$id/complete');
  }

  static Future<void> cancelSession(int id) async {
    await _c.post('/api/Sessions/$id/cancel');
  }

  static Future<void> deleteSession(int id) async {
    await _c.delete('/api/Sessions/$id');
  }
    static Future<List<int>> revenueReport(DateTime from, DateTime to) =>
      _c.getBytes('/api/Reports/revenue', query: {
        'from': from.toIso8601String(),
        'to': _endOfDay(to),
      });

  static Future<List<int>> bestLapsReport(
          {int? trackId, DateTime? from, DateTime? to}) =>
      _c.getBytes('/api/Reports/best-laps', query: {
        if (trackId != null) 'trackId': trackId,
        if (from != null) 'from': from.toIso8601String(),
        if (to != null) 'to': _endOfDay(to),
      });
}
