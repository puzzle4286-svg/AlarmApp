import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme/theme.dart';

/// Appearance settings, loaded once before the app starts so the first
/// frame already has the right theme.
class AppSettings extends ChangeNotifier {
  AppSettings(this._prefs)
    : _appearance = _byName(
        AppearanceMode.values,
        _prefs.getString('appearance'),
        AppearanceMode.dark,
      ),
      _accent = _byName(
        AccentPalette.values,
        _prefs.getString('accent'),
        AccentPalette.indigo,
      ),
      _style = _byName(
        AppStyle.values,
        _prefs.getString('style'),
        AppStyle.flat,
      );

  static Future<AppSettings> load() async =>
      AppSettings(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;
  AppearanceMode _appearance;
  AccentPalette _accent;
  AppStyle _style;

  AppearanceMode get appearance => _appearance;
  AccentPalette get accent => _accent;
  AppStyle get style => _style;

  set appearance(AppearanceMode v) {
    _appearance = v;
    _prefs.setString('appearance', v.name);
    notifyListeners();
  }

  set accent(AccentPalette v) {
    _accent = v;
    _prefs.setString('accent', v.name);
    notifyListeners();
  }

  set style(AppStyle v) {
    _style = v;
    _prefs.setString('style', v.name);
    notifyListeners();
  }

  static T _byName<T extends Enum>(List<T> values, String? name, T fallback) =>
      values.where((v) => v.name == name).firstOrNull ?? fallback;
}
