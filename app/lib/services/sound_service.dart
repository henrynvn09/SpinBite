import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SoundService {
  static SoundService _instance = SoundService._internal();
  static SoundService get instance => _instance;

  @visibleForTesting
  static set instance(SoundService custom) => _instance = custom;

  final ValueNotifier<bool> soundEnabled = ValueNotifier<bool>(true);
  final ValueNotifier<bool> ticksEnabled = ValueNotifier<bool>(true);
  final ValueNotifier<bool> spinLaunchEnabled = ValueNotifier<bool>(true);
  final ValueNotifier<bool> winChimeEnabled = ValueNotifier<bool>(true);
  final ValueNotifier<bool> popEnabled = ValueNotifier<bool>(true);
  
  AudioPlayer? _tickPlayer1;
  AudioPlayer? _tickPlayer2;
  AudioPlayer? _effectPlayer;
  AudioPlayer? _chargePlayer;
  AudioPlayer? _rollPlayer;
  bool _useTickPlayer2 = false;
  int _lastTickMs = 0;
  bool _initialized = false;

  static const String _prefMasterKey = 'sound_effects_enabled';
  static const String _prefTicksKey = 'sound_ticks_enabled';
  static const String _prefLaunchKey = 'sound_spin_launch_enabled';
  static const String _prefWinKey = 'sound_win_chime_enabled';
  static const String _prefPopKey = 'sound_pop_enabled';

  SoundService._internal();

  Future<void> init() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      soundEnabled.value = prefs.getBool(_prefMasterKey) ?? true;
      ticksEnabled.value = prefs.getBool(_prefTicksKey) ?? true;
      spinLaunchEnabled.value = prefs.getBool(_prefLaunchKey) ?? true;
      winChimeEnabled.value = prefs.getBool(_prefWinKey) ?? true;
      popEnabled.value = prefs.getBool(_prefPopKey) ?? true;
      
      // Setup players only on supported platforms
      _tickPlayer1 = AudioPlayer();
      _tickPlayer2 = AudioPlayer();
      _effectPlayer = AudioPlayer();
      _chargePlayer = AudioPlayer();
      _rollPlayer = AudioPlayer();

      await _tickPlayer1?.setPlayerMode(PlayerMode.lowLatency);
      await _tickPlayer2?.setPlayerMode(PlayerMode.lowLatency);
      await _effectPlayer?.setPlayerMode(PlayerMode.lowLatency);
      await _chargePlayer?.setPlayerMode(PlayerMode.lowLatency);
      await _rollPlayer?.setPlayerMode(PlayerMode.lowLatency);
      await _rollPlayer?.setReleaseMode(ReleaseMode.loop);
      
      _initialized = true;
    } catch (_) {
      // In tests or headless environments, audio drivers may not be initialized
      _initialized = true;
    }
  }

  bool get isEnabled => soundEnabled.value;

  Future<void> toggleSound() async {
    await setSoundEnabled(!soundEnabled.value);
  }

  Future<void> setSoundEnabled(bool enabled) async {
    soundEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefMasterKey, enabled);
    } catch (_) {}
  }

  Future<void> setTicksEnabled(bool enabled) async {
    ticksEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefTicksKey, enabled);
    } catch (_) {}
  }

  Future<void> setSpinLaunchEnabled(bool enabled) async {
    spinLaunchEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefLaunchKey, enabled);
    } catch (_) {}
  }

  Future<void> setWinChimeEnabled(bool enabled) async {
    winChimeEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefWinKey, enabled);
    } catch (_) {}
  }

  Future<void> setPopEnabled(bool enabled) async {
    popEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefPopKey, enabled);
    } catch (_) {}
  }

  Future<void> playTick() async {
    if (!soundEnabled.value || !ticksEnabled.value) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    // Rate-limit by 40ms to avoid audio driver choking while preserving rapid clicks
    if (now - _lastTickMs < 40) return;
    _lastTickMs = now;
    try {
      final player = _useTickPlayer2 ? _tickPlayer2 : _tickPlayer1;
      _useTickPlayer2 = !_useTickPlayer2;
      await player?.stop();
      await player?.play(AssetSource('audio/tick.wav'), volume: 0.7);
    } catch (_) {}
  }

  Future<void> startRolling() async {
    if (!soundEnabled.value || !spinLaunchEnabled.value) return;
    try {
      await _rollPlayer?.stop();
      await _rollPlayer?.setReleaseMode(ReleaseMode.loop);
      await _rollPlayer?.play(AssetSource('audio/roll_loop.wav'), volume: 0.75);
    } catch (_) {}
  }

  Future<void> stopRolling() async {
    try {
      await _rollPlayer?.stop();
    } catch (_) {}
  }

  Future<void> playSettle() async {
    if (!soundEnabled.value || !ticksEnabled.value) return;
    try {
      await _tickPlayer1?.stop();
      await _tickPlayer1?.play(AssetSource('audio/settle.wav'), volume: 0.85);
    } catch (_) {}
  }

  Future<void> playWin() async {
    if (!soundEnabled.value || !winChimeEnabled.value) return;
    try {
      await _effectPlayer?.stop();
      await _effectPlayer?.play(AssetSource('audio/win.wav'), volume: 1.0);
    } catch (_) {}
  }

  Future<void> playWhoosh() async {
    if (!soundEnabled.value || !spinLaunchEnabled.value) return;
    try {
      await _effectPlayer?.stop();
      await _effectPlayer?.play(AssetSource('audio/whoosh.wav'), volume: 0.85);
    } catch (_) {}
  }

  Future<void> playPop() async {
    if (!soundEnabled.value || !popEnabled.value) return;
    try {
      await _effectPlayer?.stop();
      await _effectPlayer?.play(AssetSource('audio/pop.wav'), volume: 0.8);
    } catch (_) {}
  }

  Future<void> playRattle() async {
    if (!soundEnabled.value || !spinLaunchEnabled.value) return;
    try {
      await _effectPlayer?.stop();
      await _effectPlayer?.play(AssetSource('audio/rattle.wav'), volume: 0.75);
    } catch (_) {}
  }

  Future<void> startCharge() async {
    if (!soundEnabled.value || !spinLaunchEnabled.value) return;
    try {
      await _chargePlayer?.stop();
      await _chargePlayer?.play(AssetSource('audio/charge_hum.wav'), volume: 0.65);
    } catch (_) {}
  }

  Future<void> stopCharge() async {
    try {
      await _chargePlayer?.stop();
    } catch (_) {}
  }

  void dispose() {
    _tickPlayer1?.dispose();
    _tickPlayer2?.dispose();
    _effectPlayer?.dispose();
    _chargePlayer?.dispose();
    _rollPlayer?.dispose();
  }
}

