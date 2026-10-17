import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/models/history_entry.dart';
import 'package:app/models/wheel_candidate.dart';

abstract class HistoryService {
  Future<List<HistoryEntry>> getHistory();
  Future<void> addHistory(HistoryEntry entry);
  Future<void> clearHistory();

  Future<List<WheelCandidate>> getBookmarks();
  Future<bool> toggleBookmark(WheelCandidate candidate);
  Future<bool> isBookmarked(String candidateId);

  Future<Set<String>> getDietaryPreferences();
  Future<void> saveDietaryPreferences(Set<String> preferences);
}

class InMemoryHistoryService implements HistoryService {
  final List<HistoryEntry> _history = [];
  final List<WheelCandidate> _bookmarks = [];
  final Set<String> _dietary = {};

  @override
  Future<List<HistoryEntry>> getHistory() async => List.unmodifiable(_history);

  @override
  Future<void> addHistory(HistoryEntry entry) async {
    _history.insert(0, entry);
    if (_history.length > 50) _history.removeLast();
  }

  @override
  Future<void> clearHistory() async => _history.clear();

  @override
  Future<List<WheelCandidate>> getBookmarks() async => List.unmodifiable(_bookmarks);

  @override
  Future<bool> isBookmarked(String candidateId) async => _bookmarks.any((b) => b.id == candidateId);

  @override
  Future<bool> toggleBookmark(WheelCandidate candidate) async {
    final idx = _bookmarks.indexWhere((b) => b.id == candidate.id);
    if (idx >= 0) {
      _bookmarks.removeAt(idx);
      return false;
    } else {
      _bookmarks.insert(0, candidate);
      return true;
    }
  }

  @override
  Future<Set<String>> getDietaryPreferences() async => Set.unmodifiable(_dietary);

  @override
  Future<void> saveDietaryPreferences(Set<String> preferences) async {
    _dietary.clear();
    _dietary.addAll(preferences);
  }
}

class LocalHistoryService implements HistoryService {
  static const String _historyKey = 'spinbite_history';
  static const String _bookmarksKey = 'spinbite_bookmarks';
  static const String _dietaryKey = 'spinbite_dietary_preferences';

  final InMemoryHistoryService _fallback = InMemoryHistoryService();
  final SharedPreferences? _prefs;

  LocalHistoryService([this._prefs]);

  Future<SharedPreferences?> _getPrefs() async {
    if (_prefs != null) return _prefs;
    try {
      if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
        return null;
      }
    } catch (_) {}
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<HistoryEntry>> getHistory() async {
    final prefs = await _getPrefs();
    if (prefs == null) return _fallback.getHistory();
    try {
      final raw = prefs.getStringList(_historyKey) ?? [];
      final List<HistoryEntry> result = [];
      for (final item in raw) {
        try {
          result.add(HistoryEntry.fromJson(json.decode(item) as Map<String, dynamic>));
        } catch (_) {}
      }
      return result;
    } catch (_) {
      return _fallback.getHistory();
    }
  }

  @override
  Future<void> addHistory(HistoryEntry entry) async {
    await _fallback.addHistory(entry);
    final prefs = await _getPrefs();
    if (prefs == null) return;
    try {
      final current = await getHistory();
      final updated = [entry, ...current.where((h) => h.id != entry.id).take(49)];
      final serialized = updated.map((e) => json.encode(e.toJson())).toList();
      await prefs.setStringList(_historyKey, serialized);
    } catch (_) {}
  }

  @override
  Future<void> clearHistory() async {
    await _fallback.clearHistory();
    final prefs = await _getPrefs();
    if (prefs == null) return;
    try {
      await prefs.remove(_historyKey);
    } catch (_) {}
  }

  @override
  Future<List<WheelCandidate>> getBookmarks() async {
    final prefs = await _getPrefs();
    if (prefs == null) return _fallback.getBookmarks();
    try {
      final raw = prefs.getStringList(_bookmarksKey) ?? [];
      final List<WheelCandidate> result = [];
      for (final item in raw) {
        try {
          result.add(WheelCandidate.fromJson(json.decode(item) as Map<String, dynamic>));
        } catch (_) {}
      }
      return result;
    } catch (_) {
      return _fallback.getBookmarks();
    }
  }

  @override
  Future<bool> isBookmarked(String candidateId) async {
    final bookmarks = await getBookmarks();
    return bookmarks.any((b) => b.id == candidateId);
  }

  @override
  Future<bool> toggleBookmark(WheelCandidate candidate) async {
    final prefs = await _getPrefs();
    if (prefs == null) return _fallback.toggleBookmark(candidate);
    try {
      final bookmarks = await getBookmarks();
      final exists = bookmarks.any((b) => b.id == candidate.id);

      List<WheelCandidate> updated;
      bool nowBookmarked;
      if (exists) {
        updated = bookmarks.where((b) => b.id != candidate.id).toList();
        nowBookmarked = false;
      } else {
        updated = [candidate, ...bookmarks];
        nowBookmarked = true;
      }

      final serialized = updated.map((b) => json.encode(b.toJson())).toList();
      await prefs.setStringList(_bookmarksKey, serialized);
      return nowBookmarked;
    } catch (_) {
      return _fallback.toggleBookmark(candidate);
    }
  }

  @override
  Future<Set<String>> getDietaryPreferences() async {
    final prefs = await _getPrefs();
    if (prefs == null) return _fallback.getDietaryPreferences();
    try {
      final list = prefs.getStringList(_dietaryKey) ?? [];
      return list.toSet();
    } catch (_) {
      return _fallback.getDietaryPreferences();
    }
  }

  @override
  Future<void> saveDietaryPreferences(Set<String> preferences) async {
    await _fallback.saveDietaryPreferences(preferences);
    final prefs = await _getPrefs();
    if (prefs == null) return;
    try {
      await prefs.setStringList(_dietaryKey, preferences.toList());
    } catch (_) {}
  }
}

