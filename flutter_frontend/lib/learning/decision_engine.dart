import 'dart:math';
import 'behavior_tracker.dart';
import 'preference_learner.dart';
import 'action_optimizer.dart';

/// 决策引擎（Dart 版，纯本地）
class DecisionEngine {
  static const List<String> allActions = [
    'idle', 'happy', 'sad', 'play', 'sleep',
    'eat', 'comfort', 'excited', 'walk', 'sit'
  ];

  final BehaviorTracker tracker = BehaviorTracker();
  final PreferenceLearner preferenceLearner = PreferenceLearner();
  final ActionOptimizer optimizer = ActionOptimizer();

  // 规则系统
  final List<(String, bool Function(Map<String, dynamic>), String)> rules = [];

  DecisionEngine() {
    _initRules();
  }

  void _initRules() {
    rules.addAll([
      // 时间规则
      ('evening_relax', (ctx) => (ctx['hour'] as int? ?? 12) >= 18, 'idle'),
      ('morning_energy', (ctx) {
        final hour = ctx['hour'] as int? ?? 12;
        return 6 <= hour && hour < 10;
      }, 'happy'),

      // 能量规则
      ('low_energy', (ctx) => (ctx['pet_energy'] as double? ?? 1.0) < 0.2, 'sleep'),
      ('hungry', (ctx) => (ctx['pet_hunger'] as double? ?? 0.0) > 0.7, 'eat'),

      // 情绪规则
      ('user_sad', (ctx) => (ctx['user_mood'] as double? ?? 0.5) < 0.3, 'comfort'),
      ('user_happy', (ctx) => (ctx['user_mood'] as double? ?? 0.5) > 0.7, 'excited'),
    ]);
  }

  String _getTimeOfDay(int hour) {
    if (6 <= hour && hour < 12) return 'morning';
    if (12 <= hour && hour < 18) return 'afternoon';
    if (18 <= hour && hour < 22) return 'evening';
    return 'night';
  }

  /// 决策主入口
  (String, Map<String, dynamic>, bool) decide(
    Map<String, dynamic> context, {
    String? forceAction,
  }) {
    final hour = context['hour'] as int? ?? DateTime.now().hour;
    final timeOfDay = _getTimeOfDay(hour);
    final userMood = (context['user_mood'] as double?)?.toDouble() ?? 0.5;

    // 1. 检查规则系统
    if (forceAction == null) {
      for (final (ruleName, condition, action) in rules) {
        if (condition(context)) {
          return (action, {'triggered_rule': ruleName}, false);
        }
      }
    }

    // 2. 构建候选动作列表
    final List<String> candidates;
    if (forceAction != null) {
      candidates = [forceAction];
    } else {
      final learnedActions = preferenceLearner.getTopActions(5);
      final timeBest = preferenceLearner.getBestActionForTime(hour);
      
      candidates = {...learnedActions, if (timeBest != null) timeBest, 'idle'}
        .whereType<String>()
        .toList();
    }

    // 3. Q-Learning 选择
    final (action, isExploration) = optimizer.selectAction(
      userMood: userMood,
      timeOfDay: timeOfDay,
      availableActions: candidates.isNotEmpty ? candidates : allActions,
    );

    return (action, {'is_exploration': isExploration}, isExploration);
  }

  /// 报告结果并学习
  Future<void> reportResult({
    required Map<String, dynamic> context,
    required String action,
    required Map<String, dynamic> actionParams,
    required bool success,
    required List<String> frames,
    required int durationMs,
    required double moodDelta,
  }) async {
    final hour = context['hour'] as int? ?? DateTime.now().hour;
    final userMood = (context['user_mood'] as double?)?.toDouble() ?? 0.5;

    // 1. 记录轨迹
    tracker.record(
      trigger: actionParams['triggered_rule'] as String? ?? 'decision',
      context: context,
      actionDecided: action,
      actionParams: actionParams,
      executionSuccess: success,
      framesPlayed: frames,
      durationMs: durationMs,
      moodDelta: moodDelta,
    );

    // 2. 更新偏好
    await preferenceLearner.update(
      actionId: action,
      success: success,
      moodDelta: moodDelta,
      context: context,
    );

    // 3. 更新 Q 值
    final nextMood = max(0.0, min(1.0, userMood + moodDelta));
    await optimizer.update(
      userMood: userMood,
      timeOfDay: _getTimeOfDay(hour),
      action: action,
      reward: moodDelta,
      nextMood: nextMood,
    );
  }

  /// 关闭时保存
  Future<void> shutdown() async {
    await tracker.shutdown();
    // preferenceLearner 和 optimizer 会自动保存
  }

  /// 获取统计信息
  Map<String, dynamic> getStats() {
    return {
      'total_interactions': tracker.totalInteractions,
      'success_rate': tracker.getSuccessRate(),
      'top_actions': preferenceLearner.getTopActions(3),
      'exploration_rate': optimizer.explorationRate,
      'episode_count': optimizer.episodeCount,
    };
  }
}