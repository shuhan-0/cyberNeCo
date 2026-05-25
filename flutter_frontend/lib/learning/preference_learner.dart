import 'dart:math';
import '../services/storage_service.dart';

/// 动作偏好
class ActionPreference {
  String actionId;
  double successCount;
  double failureCount;
  double totalMoodDelta;
  DateTime? lastTriggered;

  ActionPreference({
    required this.actionId,
    this.successCount = 0,
    this.failureCount = 0,
    this.totalMoodDelta = 0,
    this.lastTriggered,
  });

  double get successRate {
    final total = successCount + failureCount;
    if (total == 0) return 0.5;
    return successCount / total;
  }

  double get avgMoodDelta {
    if (successCount == 0) return 0.0;
    return totalMoodDelta / successCount;
  }

  double get value => (successRate * 0.6) + (avgMoodDelta * 0.4);

  Map<String, dynamic> toJson() => {
    'action_id': actionId,
    'success_count': successCount,
    'failure_count': failureCount,
    'total_mood_delta': totalMoodDelta,
    'last_triggered': lastTriggered?.toIso8601String(),
  };

  factory ActionPreference.fromJson(Map<String, dynamic> json) =>
    ActionPreference(
      actionId: json['action_id'],
      successCount: json['success_count']?.toDouble() ?? 0,
      failureCount: json['failure_count']?.toDouble() ?? 0,
      totalMoodDelta: json['total_mood_delta']?.toDouble() ?? 0,
      lastTriggered: json['last_triggered'] != null
        ? DateTime.parse(json['last_triggered'])
        : null,
    );
}

/// 时间段偏好
class TimePreference {
  int hour;
  String actionId;
  int occurrences;
  double avgMoodDelta;

  TimePreference({
    required this.hour,
    required this.actionId,
    this.occurrences = 0,
    this.avgMoodDelta = 0.0,
  });

  Map<String, dynamic> toJson() => {
    'hour': hour,
    'action_id': actionId,
    'occurrences': occurrences,
    'avg_mood_delta': avgMoodDelta,
  };

  factory TimePreference.fromJson(Map<String, dynamic> json) =>
    TimePreference(
      hour: json['hour'],
      actionId: json['action_id'],
      occurrences: json['occurrences'],
      avgMoodDelta: json['avg_mood_delta']?.toDouble() ?? 0,
    );
}

/// 用户偏好学习器（Dart 版，贝叶斯更新）
class PreferenceLearner {
  static const double _priorSuccessRate = 0.5;
  static const double _priorVariance = 0.1;

  final StorageService _storage = StorageService();
  
  Map<String, ActionPreference> actionPreferences = {};
  Map<int, Map<String, TimePreference>> timePreferences = {};
  Map<String, double> moodPatterns = {};

  PreferenceLearner() {
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final profile = await _storage.loadPreferences();
    
    actionPreferences = {
      for (var entry in profile['action_preferences']?.entries ?? [])
        entry.key: ActionPreference.fromJson(entry.value)
    };

    timePreferences = {
      for (var entry in profile['time_preferences']?.entries ?? [])
        int.parse(entry.key): {
          for (var t in (entry.value as Map).entries)
            t.key: TimePreference.fromJson(t.value)
        }
    };

    moodPatterns = Map<String, double>.from(profile['mood_patterns'] ?? {});
  }

  Future<void> _saveProfile() async {
    await _storage.savePreferences({
      'action_preferences': {
        for (var entry in actionPreferences.entries)
          entry.key: entry.value.toJson()
      },
      'time_preferences': {
        for (var entry in timePreferences.entries)
          entry.key.toString(): {
            for (var t in entry.value.entries)
              t.key: t.value.toJson()
          }
      },
      'mood_patterns': moodPatterns,
      'last_updated': DateTime.now().toIso8601String(),
    });
  }

  /// 贝叶斯更新
  Future<void> update({
    required String actionId,
    required bool success,
    required double moodDelta,
    required Map<String, dynamic> context,
  }) async {
    // 获取或创建动作偏好
    if (!actionPreferences.containsKey(actionId)) {
      final pref = ActionPreference(actionId: actionId);
      // 贝叶斯先验
      final alpha = _priorSuccessRate / _priorVariance;
      final beta = (1 - _priorSuccessRate) / _priorVariance;
      pref.successCount = alpha - 1;
      pref.failureCount = beta - 1;
      actionPreferences[actionId] = pref;
    }

    final pref = actionPreferences[actionId]!;

    // 贝叶斯更新
    if (success) {
      pref.successCount += 1;
      pref.totalMoodDelta += moodDelta;
    } else {
      pref.failureCount += 1;
    }
    pref.lastTriggered = DateTime.now();

    // 更新时间偏好
    final hour = DateTime.now().hour;
    timePreferences.putIfAbsent(hour, () => {});
    
    if (!timePreferences[hour]!.containsKey(actionId)) {
      timePreferences[hour]![actionId] = TimePreference(
        hour: hour,
        actionId: actionId,
      );
    }

    final timePref = timePreferences[hour]![actionId]!;
    timePref.occurrences++;
    timePref.avgMoodDelta = (
      (timePref.avgMoodDelta * (timePref.occurrences - 1) + moodDelta)
      / timePref.occurrences
    );

    // 更新情绪模式
    final userMood = (context['user_mood'] as num?)?.toDouble() ?? 0.5;
    final moodKey = _categorizeMood(userMood);
    moodPatterns[moodKey] = (moodPatterns[moodKey] ?? 0.0) * 0.9 + moodDelta * 0.1;

    await _saveProfile();
  }

  String _categorizeMood(double mood) {
    if (mood < 0.3) return 'low';
    if (mood < 0.7) return 'medium';
    return 'high';
  }

  String? getBestActionForTime(int hour) {
    final prefs = timePreferences[hour];
    if (prefs == null || prefs.isEmpty) return null;

    final best = prefs.entries.reduce(
      (a, b) => a.value.avgMoodDelta > b.value.avgMoodDelta ? a : b
    );
    return best.key;
  }

  List<String> getTopActions(int count) {
    if (actionPreferences.isEmpty) return [];

    final sorted = actionPreferences.entries.toList()
      ..sort((a, b) => b.value.value.compareTo(a.value.value));

    return sorted.take(count).map((e) => e.key).toList();
  }

  double predictSuccessProbability(String actionId) {
    if (!actionPreferences.containsKey(actionId)) {
      return _priorSuccessRate;
    }

    final pref = actionPreferences[actionId]!;
    final alpha = pref.successCount + 1;
    final beta = pref.failureCount + 1;

    return alpha / (alpha + beta);
  }
}