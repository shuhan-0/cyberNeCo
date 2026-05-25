import 'dart:math';
import '../services/storage_service.dart';

/// Q 值条目
class QValue {
  String action;
  double qValue;
  int visitCount;
  double lastValue;

  QValue({
    required this.action,
    this.qValue = 0.0,
    this.visitCount = 0,
    this.lastValue = 0.0,
  });

  Map<String, dynamic> toJson() => {
    'action': action,
    'q_value': qValue,
    'visit_count': visitCount,
    'last_value': lastValue,
  };

  factory QValue.fromJson(Map<String, dynamic> json) => QValue(
    action: json['action'],
    qValue: json['q_value']?.toDouble() ?? 0.0,
    visitCount: json['visit_count'] ?? 0,
    lastValue: json['last_value']?.toDouble() ?? 0.0,
  );
}

/// 动作价值优化器（Dart 版，Q-Learning）
class ActionOptimizer {
  static const double _learningRate = 0.1;      // α
  static const double _discountFactor = 0.9;    // γ
  static const double _explorationRate = 0.2;   // ε
  static const double _explorationDecay = 0.99;

  final StorageService _storage = StorageService();
  
  Map<String, Map<String, QValue>> qTable = {};
  double explorationRate = _explorationRate;
  int episodeCount = 0;

  final _random = Random();

  ActionOptimizer() {
    _initQTable();
    _loadQTable();
  }

  void _initQTable() {
    const moods = ['low', 'medium', 'high'];
    const times = ['morning', 'afternoon', 'evening', 'night'];
    const actions = ['idle', 'happy', 'sad', 'play', 'sleep', 'eat', 'comfort', 'excited'];

    for (final mood in moods) {
      for (final time in times) {
        final state = '${mood}_$time';
        qTable[state] = {
          for (final action in actions)
            action: QValue(action: action)
        };
      }
    }
  }

  Future<void> _loadQTable() async {
    final data = await _storage.loadQTable();
    
    if (data.isNotEmpty) {
      qTable = {
        for (var stateEntry in data['q_table']?.entries ?? [])
          stateEntry.key: {
            for (var actionEntry in (stateEntry.value as Map).entries)
              actionEntry.key: QValue.fromJson(actionEntry.value)
          }
      };
      
      explorationRate = data['exploration_rate']?.toDouble() ?? _explorationRate;
      episodeCount = data['episode_count'] ?? 0;
    }
  }

  Future<void> _saveQTable() async {
    await _storage.saveQTable({
      'q_table': {
        for (var stateEntry in qTable.entries)
          stateEntry.key: {
            for (var actionEntry in stateEntry.value.entries)
              actionEntry.key: actionEntry.value.toJson()
          }
      },
      'exploration_rate': explorationRate,
      'episode_count': episodeCount,
    });
  }

  String _stateKey(double userMood, String timeOfDay) {
    String moodCat;
    if (userMood < 0.3) {
      moodCat = 'low';
    } else if (userMood < 0.7) {
      moodCat = 'medium';
    } else {
      moodCat = 'high';
    }
    return '${moodCat}_$timeOfDay';
  }

  /// ε-greedy 选择动作
  (String, bool) selectAction({
    required double userMood,
    required String timeOfDay,
    required List<String> availableActions,
  }) {
    final state = _stateKey(userMood, timeOfDay);

    if (!qTable.containsKey(state)) {
      // 未知状态，随机选择
      return (availableActions[_random.nextInt(availableActions.length)], true);
    }

    // ε-greedy 探索
    if (_random.nextDouble() < explorationRate) {
      return (availableActions[_random.nextInt(availableActions.length)], true);
    }

    // 利用：选择 Q 值最大的动作
    final qValues = qTable[state]!;
    final validActions = availableActions.where((a) => qValues.containsKey(a)).toList();

    if (validActions.isEmpty) {
      return (availableActions[_random.nextInt(availableActions.length)], true);
    }

    final bestAction = validActions.reduce(
      (a, b) => qValues[a]!.qValue > qValues[b]!.qValue ? a : b
    );

    return (bestAction, false);
  }

  /// 更新 Q 值
  Future<void> update({
    required double userMood,
    required String timeOfDay,
    required String action,
    required double reward,
    double? nextMood,
    String? nextTime,
  }) async {
    final state = _stateKey(userMood, timeOfDay);
    final nextState = _stateKey(nextMood ?? userMood, nextTime ?? timeOfDay);

    if (!qTable.containsKey(state)) return;

    final currentQ = qTable[state]![action]!;

    // 计算 TD 目标
    double maxNextQ = 0.0;
    if (qTable.containsKey(nextState)) {
      maxNextQ = qTable[nextState]!.values
        .map((q) => q.qValue)
        .reduce((a, b) => a > b ? a : b);
    }

    final tdTarget = reward + _discountFactor * maxNextQ;
    final tdError = tdTarget - currentQ.qValue;

    // 更新 Q 值
    currentQ.qValue += _learningRate * tdError;
    currentQ.visitCount++;
    currentQ.lastValue = tdTarget;

    episodeCount++;

    // ε 衰减
    explorationRate = max(0.05, explorationRate * _explorationDecay);

    // 定期保存
    if (episodeCount % 50 == 0) {
      await _saveQTable();
    }
  }

  double getStateValue(double userMood, String timeOfDay) {
    final state = _stateKey(userMood, timeOfDay);
    
    if (!qTable.containsKey(state)) return 0.0;

    return qTable[state]!.values
      .map((q) => q.qValue)
      .reduce((a, b) => a > b ? a : b);
  }

  List<String> getBestActionsForState(double userMood, String timeOfDay, int count) {
    final state = _stateKey(userMood, timeOfDay);
    
    if (!qTable.containsKey(state)) return [];

    final sorted = qTable[state]!.entries.toList()
      ..sort((a, b) => b.value.qValue.compareTo(a.value.qValue));

    return sorted.take(count).map((e) => e.key).toList();
  }
}