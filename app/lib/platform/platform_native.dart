import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'bunnybridges.v1';
SharedPreferences? _prefs;

Future<String?> loadSave() async {
  _prefs ??= await SharedPreferences.getInstance();
  return _prefs!.getString(_key);
}

void writeSave(String json) {
  _prefs?.setString(_key, json);
}

const bool isWeb = false;

/// kind: tap, place, wrong, win
void buzz(String kind) {
  switch (kind) {
    case 'tap':
      HapticFeedback.selectionClick();
    case 'place':
      HapticFeedback.lightImpact();
    case 'wrong':
      HapticFeedback.heavyImpact();
      Future.delayed(const Duration(milliseconds: 120), HapticFeedback.heavyImpact);
    case 'win':
      HapticFeedback.mediumImpact();
      Future.delayed(const Duration(milliseconds: 140), HapticFeedback.mediumImpact);
      Future.delayed(const Duration(milliseconds: 300), HapticFeedback.heavyImpact);
  }
}
