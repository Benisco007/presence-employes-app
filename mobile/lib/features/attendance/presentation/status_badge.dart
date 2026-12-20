import 'package:flutter/material.dart';

import '../domain/attendance.dart';

/// Badge de statut sobre, fidèle à la maquette (vert/orange/rouge/gris).
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final AttendanceStatus status;

  (Color, Color) get _colors => switch (status) {
    AttendanceStatus.present => (
      const Color(0xFFE4F0E7),
      const Color(0xFF14532D),
    ),
    AttendanceStatus.late => (const Color(0xFFFDEFd9), const Color(0xFF8F4B00)),
    AttendanceStatus.absent => (
      const Color(0xFFF9E3E0),
      const Color(0xFFA3261D),
    ),
    AttendanceStatus.leave => (
      const Color(0xFFE8EDF5),
      const Color(0xFF2F4A7A),
    ),
    AttendanceStatus.toVerify => (
      const Color(0xFFEEede7),
      const Color(0xFF5A5A52),
    ),
    AttendanceStatus.pending => (
      const Color(0xFFFDEFd9),
      const Color(0xFF8F4B00),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = _colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

String formatHour(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

const _months = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];
const _weekdays = [
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];

String formatFrenchDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';

String formatShortDate(DateTime d) =>
    '${d.day} ${_months[d.month - 1]} ${d.year}';
