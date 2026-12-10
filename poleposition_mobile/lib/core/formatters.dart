import 'package:intl/intl.dart';

String formatDateTime(DateTime d) => DateFormat('dd.MM.yyyy HH:mm').format(d);
String formatDate(DateTime d) => DateFormat('dd.MM.yyyy').format(d);
String formatTime(DateTime d) => DateFormat('HH:mm').format(d);
String formatMoney(double v) => '${v.toStringAsFixed(2)} KM';

String formatLap(int ms) =>
    '${ms ~/ 60000}:${(ms % 60000 ~/ 1000).toString().padLeft(2, '0')}.${(ms % 1000).toString().padLeft(3, '0')}';

String statusLabel(String status) {
  switch (status) {
    case 'Pending':
      return 'Na čekanju';
    case 'Confirmed':
      return 'Potvrđeno';
    case 'Cancelled':
      return 'Otkazano';
    case 'Completed':
      return 'Završeno';
    default:
      return status;
  }
}