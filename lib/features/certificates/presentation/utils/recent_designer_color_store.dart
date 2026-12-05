import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

String? normalizeDesignerHex(String value) {
  final trimmed = value.trim();
  final hex = trimmed.startsWith('#') ? trimmed.substring(1) : trimmed;
  if (RegExp(r'^[0-9a-fA-F]{3}$').hasMatch(hex)) {
    final expanded = hex.split('').map((digit) => '$digit$digit').join();
    return '#${expanded.toUpperCase()}';
  }
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) return null;
  return '#${hex.toUpperCase()}';
}

class RecentDesignerColorStore {
  RecentDesignerColorStore({SharedPreferences? preferences})
    : _providedPreferences = preferences;

  static const preferenceKey = 'certificate_studio.recent_colors.v1';
  static const maximumColors = 10;
  static const transparentColor = '__transparent__';
  static Future<void> _mutationQueue = Future<void>.value();

  final SharedPreferences? _providedPreferences;
  SharedPreferences? _cachedPreferences;

  Future<SharedPreferences> get _preferences async {
    final provided = _providedPreferences;
    if (provided != null) return provided;
    return _cachedPreferences ??= await SharedPreferences.getInstance();
  }

  Future<T> _serializeMutation<T>(Future<T> Function() mutation) {
    final result = _mutationQueue.then((_) => mutation());
    _mutationQueue = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  Future<List<String>> read() => _serializeMutation(_read);

  Future<List<String>> _read() async {
    final preferences = await _preferences;
    final values = preferences.getStringList(preferenceKey);
    if (values == null) return const [];
    final normalized = <String>[];
    for (final value in values) {
      final color = value == transparentColor
          ? transparentColor
          : normalizeDesignerHex(value);
      if (color != null && !normalized.contains(color)) normalized.add(color);
      if (normalized.length == maximumColors) break;
    }
    final hasChanged =
        values.length != normalized.length ||
        List.generate(
          normalized.length,
          (index) => values[index] != normalized[index],
        ).any((changed) => changed);
    if (hasChanged) await preferences.setStringList(preferenceKey, normalized);
    return normalized;
  }

  Future<List<String>> add(String value, {bool clearPrevious = false}) =>
      _serializeMutation(() async {
        final color = value == transparentColor
            ? transparentColor
            : normalizeDesignerHex(value);
        if (color == null) return _read();
        final previous = clearPrevious ? const <String>[] : await _read();
        final colors = [
          color,
          ...previous.where((item) => item != color),
        ].take(maximumColors).toList();
        await (await _preferences).setStringList(preferenceKey, colors);
        return colors;
      });

  Future<void> clear() => _serializeMutation(() async {
    await (await _preferences).remove(preferenceKey);
  });
}
