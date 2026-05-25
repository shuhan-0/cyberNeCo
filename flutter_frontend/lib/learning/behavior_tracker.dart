import 'dart:convert';
import 'dart:math';
import '../services/storage_service.dart';

/// 交互事件
class InteractionEvent {
  final String eventId;
  final DateTime timestamp;
  final String trigger;
  final Map<String, dynamic> context;
  final String actionDecided;
  final Map<String, dynamic> actionParams;
  final bool executionSuccess;
  final List<String> framesPlayed;
  final int durationMs;
  final String? userFeedback;
  final double moodDelta;

  InteractionEvent({
    required this.eventId,
    required this.timestamp,
    required this.trigger,
    required this.context,
    required this.actionDecided,
    required this.actionParams,
    required this.executionSuccess,
    required this.framesPlayed,
    required this.durationMs,
    this.userFeedback,
    required this.moodDelta,
  });

  Map<String, dynamic> toJson() => {
    'event_id': eventId,
    'timestamp': timestamp.toIso8601String(),
    'trigger': trigger,
    'context': context,
    'action_decided': actionDecided,
    'action_params': actionParams,
    'execution_success': executionSuccess,
    'frames_played': framesPlayed,
    'duration_ms': durationMs,
    'user_feedback': userFeedback,
    'mood_delta': moodDelta,
  };

  factory InteractionEvent.fromJson(Map<String, dynamic> json) =>
    InteractionEvent(
      eventId: json['event_id'],
      timestamp: DateTime.parse(json['timestamp']),
      trigger: json['trigger'],
      context: json['context'],
      actionDecided: json['action_decided'],
      actionParams: json['action_params'],
      executionSuccess: json['execution_success'],
      framesPlayed: List<String>.from(json['frames_played']),
      durationMs: json['duration_ms'],
      userFeedback: json['user_feedback'],
      moodDelta: json['mood_delta'],
    );
}

/// 行为轨迹追踪器（Dart 版）
class BehaviorTracker {
  final StorageService _storage = StorageService();
  final List<InteractionEvent> _buffer = [];
  
  int totalInteractions = 0;
  int successfulActions = 0;

  /// 记录交互
  void record({
    required String trigger,
    required Map<String, dynamic> context,
    required String actionDecided,
    required Map<String, dynamic> actionParams,
    required bool executionSuccess,
    required List<String> framesPlayed,
    required int durationMs,
    String? userFeedback,
    double moodDelta = 0.0,
  }) {
    final event = InteractionEvent(
      eventId: _generateId(),
      timestamp: DateTime.now(),
      trigger: trigger,
      context: context,
      actionDecided: actionDecided,
      actionParams: actionParams,
      executionSuccess: executionSuccess,
      framesPlayed: framesPlayed,
      durationMs: durationMs,
      userFeedback: userFeedback,
      moodDelta: moodDelta,
    );

    _buffer.add(event);
    totalInteractions++;
    
    if (executionSuccess) {
      successfulActions++;
    }

    // 缓冲满时写入存储
    if (_buffer.length >= 10) {
      _flushBuffer();
    }
  }

  /// 获取最近交互
  Future<List<InteractionEvent>> getRecentInteractions(int count) async {
    final allEvents = await _storage.loadInteractions();
    
    // 合并缓冲区和存储
    final combined = [...allEvents, ..._buffer];
    
    // 按时间排序，取最近 N 个
    combined.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return combined.take(count).toList();
  }

  /// 计算成功率
  double getSuccessRate() {
    if (totalInteractions == 0) return 0.0;
    return successfulActions / totalInteractions;
  }

  /// 写入缓冲区
  Future<void> _flushBuffer() async {
    if (_buffer.isEmpty) return;
    
    await _storage.saveInteractions([..._buffer]);
    _buffer.clear();
  }

  String _generateId() {
    return DateTime.now().millisecondsSinceEpoch.toRadixString(36).substring(0, 8);
  }

  /// 关闭时保存
  Future<void> shutdown() async {
    await _flushBuffer();
  }
}