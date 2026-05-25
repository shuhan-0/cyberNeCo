import '../learning/decision_engine.dart';
import '../learning/preference_learner.dart';
import '../learning/behavior_tracker.dart';
import 'ai_service.dart';

/// 用户画像服务
/// 从学习系统提取数据，构建 UserProfile 供 AI 使用
class UserProfileService {
  final DecisionEngine _engine;
  DateTime? _lastInteractionTime;
  
  UserProfileService(this._engine);
  
  /// 构建用户画像
  UserProfile buildProfile() {
    final stats = _engine.getStats();
    final topActions = _engine.preferenceLearner.getTopActions(3);
    
    return UserProfile(
      bondLevel: _calculateBondLevel(stats),
      favoriteAction: topActions.isNotEmpty ? topActions.first : null,
      lastInteraction: _getLastInteractionText(),
      typicalMood: _analyzeTypicalMood(),
      recentTopics: [], // 可从对话历史提取
    );
  }
  
  /// 记录互动
  void recordInteraction() {
    _lastInteractionTime = DateTime.now();
  }
  
  /// 计算亲密度
  double _calculateBondLevel(Map<String, dynamic> stats) {
    final totalInteractions = stats['total_interactions'] as int? ?? 0;
    final successRate = stats['success_rate'] as double? ?? 0.0;
    
    // 基于互动次数和成功率计算
    double bond = (totalInteractions / 100).clamp(0.0, 0.5);
    bond += successRate * 0.5;
    
    return bond.clamp(0.0, 1.0);
  }
  
  /// 获取上次互动文本
  String? _getLastInteractionText() {
    if (_lastInteractionTime == null) return null;
    
    final diff = DateTime.now().difference(_lastInteractionTime!);
    
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
    if (diff.inHours < 24) return '${diff.inHours}小时前';
    return '${diff.inDays}天前';
  }
  
  /// 分析用户典型心情
  String? _analyzeTypicalMood() {
    final patterns = _engine.preferenceLearner.profile.moodPatterns;
    
    if (patterns.isEmpty) return null;
    
    // 找出最常见的心情
    final dominantMood = patterns.entries
      .reduce((a, b) => a.value > b.value ? a : b)
      .key;
    
    switch (dominantMood) {
      case 'high':
        return '通常很开心';
      case 'medium':
        return '比较平稳';
      case 'low':
        return '有时低落';
      default:
        return null;
    }
  }
  
  /// 获取空闲时间（用于主动行为判断）
  Duration getIdleDuration() {
    if (_lastInteractionTime == null) return Duration.zero;
    return DateTime.now().difference(_lastInteractionTime!);
  }
}