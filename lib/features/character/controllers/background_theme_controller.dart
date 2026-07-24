import 'dart:async';

import 'package:flutter/material.dart';

/// Controls the pixel-art background palette based on the current time of day.
/// Notifies listeners every minute so the background smoothly shifts with the clock.
class BackgroundThemeController extends ChangeNotifier {
  BackgroundThemeController() {
    _update();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _update());
  }

  late Timer _timer;

  DayPhase _phase = DayPhase.day;
  DayPhase get phase => _phase;

  // Sky gradient colours for each phase.
  Color get skyTop {
    switch (_phase) {
      case DayPhase.dawn:
        return const Color(0xFFFF9966);
      case DayPhase.day:
        return const Color(0xFF87CEEB);
      case DayPhase.dusk:
        return const Color(0xFFFF6B6B);
      case DayPhase.night:
        return const Color(0xFF1A1A3E);
    }
  }

  Color get skyBottom {
    switch (_phase) {
      case DayPhase.dawn:
        return const Color(0xFFFFCDA0);
      case DayPhase.day:
        return const Color(0xFFB0E2FF);
      case DayPhase.dusk:
        return const Color(0xFFFF9966);
      case DayPhase.night:
        return const Color(0xFF0D0D2B);
    }
  }

  bool get isNight => _phase == DayPhase.night;

  void _update() {
    final hour = DateTime.now().hour;
    final phase = _phaseFor(hour);
    if (phase != _phase) {
      _phase = phase;
      notifyListeners();
    }
  }

  static DayPhase _phaseFor(int hour) {
    if (hour >= 5 && hour < 8) return DayPhase.dawn;
    if (hour >= 8 && hour < 18) return DayPhase.day;
    if (hour >= 18 && hour < 21) return DayPhase.dusk;
    return DayPhase.night;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }
}

enum DayPhase { dawn, day, dusk, night }
