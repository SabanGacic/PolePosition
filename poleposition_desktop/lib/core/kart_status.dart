import 'package:flutter/material.dart';

class KartStatus {
  static const available = 'Available';
  static const inMaintenance = 'InMaintenance';
  static const outOfService = 'OutOfService';

  static const all = [available, inMaintenance, outOfService];

  static String label(String status) {
    switch (status) {
      case available:
        return 'Dostupan';
      case inMaintenance:
        return 'Na održavanju';
      case outOfService:
        return 'Van upotrebe';
      default:
        return status;
    }
  }

  static Color color(String status) {
    switch (status) {
      case available:
        return Colors.green;
      case inMaintenance:
        return Colors.orange;
      case outOfService:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}