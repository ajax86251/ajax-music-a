import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme/app_theme.dart';
import 'eq_presets.dart';

/// 设置项（claude.md §22 主题 + 播放/歌词开关）
class SettingsState {
  const SettingsState({
    this.themeMode = AppThemeMode.dark,
    this.bgPlay = true,
    this.rememberPosition = true,
    this.earphoneControl = true,
    this.fade = false,
    this.autoLyric = true,
    this.eqPreset = 0,
  });

  final AppThemeMode themeMode;
  final bool bgPlay;
  final bool rememberPosition;
  final bool earphoneControl;
  final bool fade;
  final bool autoLyric;
  final int eqPreset;

  SettingsState copyWith({
    AppThemeMode? themeMode,
    bool? bgPlay,
    bool? rememberPosition,
    bool? earphoneControl,
    bool? fade,
    bool? autoLyric,
    int? eqPreset,
  }) {
    return SettingsState(
      themeMode: themeMode ?? this.themeMode,
      bgPlay: bgPlay ?? this.bgPlay,
      rememberPosition: rememberPosition ?? this.rememberPosition,
      earphoneControl: earphoneControl ?? this.earphoneControl,
      fade: fade ?? this.fade,
      autoLyric: autoLyric ?? this.autoLyric,
      eqPreset: eqPreset ?? this.eqPreset,
    );
  }

  static const initial = SettingsState();
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(SettingsController.new);

class SettingsController extends Notifier<SettingsState> {
  static const _keyTheme = 'settings.theme';
  static const _keyBgPlay = 'settings.bgPlay';
  static const _keyRemember = 'settings.rememberPosition';
  static const _keyEarphone = 'settings.earphoneControl';
  static const _keyFade = 'settings.fade';
  static const _keyAutoLyric = 'settings.autoLyric';
  static const _keyEqPreset = 'settings.eqPreset';

  @override
  SettingsState build() {
    unawaited(_restore());
    return SettingsState.initial;
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final themeName = prefs.getString(_keyTheme);
    state = SettingsState(
      themeMode: AppThemeMode.values.firstWhere(
        (m) => m.name == themeName,
        orElse: () => SettingsState.initial.themeMode,
      ),
      bgPlay: prefs.getBool(_keyBgPlay) ?? SettingsState.initial.bgPlay,
      rememberPosition:
          prefs.getBool(_keyRemember) ?? SettingsState.initial.rememberPosition,
      earphoneControl:
          prefs.getBool(_keyEarphone) ?? SettingsState.initial.earphoneControl,
      fade: prefs.getBool(_keyFade) ?? SettingsState.initial.fade,
      autoLyric:
          prefs.getBool(_keyAutoLyric) ?? SettingsState.initial.autoLyric,
      eqPreset: prefs.getInt(_keyEqPreset) ?? SettingsState.initial.eqPreset,
    );
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyTheme, state.themeMode.name);
    await prefs.setBool(_keyBgPlay, state.bgPlay);
    await prefs.setBool(_keyRemember, state.rememberPosition);
    await prefs.setBool(_keyEarphone, state.earphoneControl);
    await prefs.setBool(_keyFade, state.fade);
    await prefs.setBool(_keyAutoLyric, state.autoLyric);
    await prefs.setInt(_keyEqPreset, state.eqPreset);
  }

  Future<void> setTheme(AppThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _save();
  }

  Future<void> setEqPreset(int index) async {
    final i = index.clamp(0, eqPresets.length - 1);
    if (i == state.eqPreset) return;
    state = state.copyWith(eqPreset: i);
    await _save();
  }

  Future<void> toggle(String key) async {
    state = switch (key) {
      'bgPlay' => state.copyWith(bgPlay: !state.bgPlay),
      'remember' => state.copyWith(rememberPosition: !state.rememberPosition),
      'earphone' => state.copyWith(earphoneControl: !state.earphoneControl),
      'fade' => state.copyWith(fade: !state.fade),
      'autoLyric' => state.copyWith(autoLyric: !state.autoLyric),
      _ => state,
    };
    await _save();
  }
}
