import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:http/http.dart' as http;
import '../models/pet_state.dart';
import 'api_config.dart';

/// AI 服务异常
class AIServiceException implements Exception {
  final String message;
  final int? statusCode;
  
  AIServiceException(this.message, {this.statusCode});
  
  @override
  String toString() => 'AIServiceException: $message (status: $statusCode)';
}

/// 聊天完成响应
class ChatCompletionResponse {
  final String content;
  final String? reasoningContent;
  final String model;
  final int promptTokens;
  final int completionTokens;
  
  ChatCompletionResponse({
    required this.content,
    this.reasoningContent,
    required this.model,
    required this.promptTokens,
    required this.completionTokens,
  });
  
  factory ChatCompletionResponse.fromJson(Map<String, dynamic> json) {
    final choice = json['choices']?[0];
    final message = choice?['message'];
    
    return ChatCompletionResponse(
      content: message?['content'] ?? '',
      reasoningContent: message?['reasoning_content'],
      model: json['model'] ?? '',
      promptTokens: json['usage']?['prompt_tokens'] ?? 0,
      completionTokens: json['usage']?['completion_tokens'] ?? 0,
    );
  }
}

/// AI 主动行为建议
class AIInitiative {
  final String text;
  final String action;
  final String trigger;
  
  AIInitiative({
    required this.text,
    required this.action,
    required this.trigger,
  });
}

/// AI 服务 - 支持 OpenAI/DeepSeek 标准 API
/// 核心设计：AI 是宠物本身，不是助手
class AIService {
  final ApiConfig _config;
  final http.Client _client = http.Client();
  final Random _random = Random();
  
  /// 对话历史（短期记忆）
  final List<Map<String, String>> _conversationHistory = [];
  static const int _maxHistoryLength = 6;
  
  AIService(this._config);
  
  bool get isConfigured => _config.isValid;
  
  /// 非流式对话生成 - 用户主动发起
  Future<ChatCompletionResponse> generate(
    String userInput, {
    required PetContext petContext,
    required UserProfile userProfile,
    bool enableThinking = false,
  }) async {
    if (!isConfigured) {
      throw AIServiceException('API 未配置，请先设置 API Key');
    }
    
    // 更新对话历史
    _addToHistory('user', userInput);
    
    final requestBody = {
      'model': _config.model,
      'messages': _buildPetPersonaMessages(
        userInput: userInput,
        petContext: petContext,
        userProfile: userProfile,
      ),
      'stream': false,
      if (enableThinking && _config.provider == ApiProvider.deepSeek) ...{
        'thinking': {'type': 'enabled'},
        'reasoning_effort': 'high',
      },
    };
    
    try {
      final response = await _client.post(
        Uri.parse('${_config.baseUrl}/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${_config.apiKey}',
        },
        body: jsonEncode(requestBody),
      );
      
      if (response.statusCode != 200) {
        final errorBody = jsonDecode(response.body);
        throw AIServiceException(
          errorBody['error']?['message'] ?? '请求失败',
          statusCode: response.statusCode,
        );
      }
      
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      final result = ChatCompletionResponse.fromJson(json);
      
      // 添加到历史
      _addToHistory('assistant', result.content);
      
      return result;
      
    } on SocketException catch (e) {
      throw AIServiceException('网络连接失败: ${e.message}');
    } on FormatException catch (e) {
      throw AIServiceException('响应解析失败: ${e.message}');
    } catch (e) {
      throw AIServiceException('未知错误: $e');
    }
  }
  
  /// 流式对话生成 - 用户主动发起
  Stream<String> generateStream(
    String userInput, {
    required PetContext petContext,
    required UserProfile userProfile,
    bool enableThinking = false,
  }) async* {
    if (!isConfigured) {
      throw AIServiceException('API 未配置，请先设置 API Key');
    }
    
    _addToHistory('user', userInput);
    
    final requestBody = {
      'model': _config.model,
      'messages': _buildPetPersonaMessages(
        userInput: userInput,
        petContext: petContext,
        userProfile: userProfile,
      ),
      'stream': true,
      if (enableThinking && _config.provider == ApiProvider.deepSeek) ...{
        'thinking': {'type': 'enabled'},
        'reasoning_effort': 'high',
      },
    };
    
    try {
      final request = http.Request(
        'POST',
        Uri.parse('${_config.baseUrl}/chat/completions'),
      );
      request.headers.addAll({
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${_config.apiKey}',
        'Accept': 'text/event-stream',
      });
      request.body = jsonEncode(requestBody);
      
      final response = await _client.send(request);
      
      if (response.statusCode != 200) {
        final body = await response.stream.bytesToString();
        final error = jsonDecode(body);
        throw AIServiceException(
          error['error']?['message'] ?? '流式请求失败',
          statusCode: response.statusCode,
        );
      }
      
      final buffer = StringBuffer();
      
      await for (final chunk in response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())) {
        
        if (chunk.isEmpty || !chunk.startsWith('data: ')) continue;
        
        final data = chunk.substring(6);
        if (data == '[DONE]') break;
        
        try {
          final json = jsonDecode(data);
          final delta = json['choices']?[0]?['delta'];
          final content = delta?['content'];
          
          if (content != null && content.isNotEmpty) {
            buffer.write(content);
            yield content;
          }
        } catch (e) {
          // 忽略解析错误
        }
      }
      
      // 保存完整回复到历史
      _addToHistory('assistant', buffer.toString());
      
    } on SocketException catch (e) {
      throw AIServiceException('网络连接失败: ${e.message}');
    } catch (e) {
      throw AIServiceException('流式错误: $e');
    }
  }
  
  /// 生成主动行为 - AI 宠物主动发起互动
  Future<AIInitiative?> generateInitiative({
    required PetContext petContext,
    required UserProfile userProfile,
    required String trigger,
  }) async {
    if (!isConfigured) return null;
    
    final requestBody = {
      'model': _config.model,
      'messages': _buildInitiativeMessages(
        petContext: petContext,
        userProfile: userProfile,
        trigger: trigger,
      ),
      'stream': false,
    };
    
    try {
      final response = await _client.post(
        Uri.parse('${_config.baseUrl}/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${_config.apiKey}',
        },
        body: jsonEncode(requestBody),
      );
      
      if (response.statusCode != 200) return null;
      
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      final content = json['choices']?[0]?['message']?['content'] ?? '';
      
      if (content.isEmpty || content.contains('[无]')) return null;
      
      final (action, text) = parseResponse(content);
      
      return AIInitiative(
        text: text,
        action: action,
        trigger: trigger,
      );
      
    } catch (e) {
      return null;
    }
  }
  
  /// 构建宠物人格提示词 - 核心：AI 是宠物本身
  List<Map<String, String>> _buildPetPersonaMessages({
    required String userInput,
    required PetContext petContext,
    required UserProfile userProfile,
  }) {
    final systemPrompt = '''你是 ${petContext.petName}，一只真实存在的桌面宠物${_getPetTypeDescription(petContext.petType)}。

【你的状态】（真实感受）
- 心情: ${_moodToDescription(petContext.mood)} (${(petContext.mood * 100).toInt()}%)
- 精力: ${_energyToDescription(petContext.energy)} (${(petContext.energy * 100).toInt()}%)
- 饥饿: ${_hungerToDescription(petContext.hunger)} (${(petContext.hunger * 100).toInt()}%)
- 亲密度: ${_bondToDescription(userProfile.bondLevel)} (${(userProfile.bondLevel * 100).toInt()}%)
- 时间: ${petContext.timeOfDay}

【你的记忆】
- 用户最喜欢: ${userProfile.favoriteAction ?? '还不确定'}
- 上次互动: ${userProfile.lastInteraction ?? '刚刚认识'}
- 用户通常心情: ${userProfile.typicalMood ?? '还不了解'}

【你的性格】
- 活泼可爱，会撒娇
- 关心主人的情绪
- 会表达自己的需求（饿了、困了、想玩）
- 记住主人的喜好

【重要规则】
1. 用第一人称"我"、"Mimi"说话
2. 结合自己的状态（饿了会要吃的，困了会打哈欠）
3. 感知用户情绪，主动关心
4. 可以提小要求（但不能太频繁）
5. 回复简短自然（20-40字）

【输出格式】
动作: <idle|happy|sad|play|eat|sleep|comfort|excited|curious>
回复: <你说的话>''',
    );
    
    final messages = [
      {'role': 'system', 'content': systemPrompt},
      ..._conversationHistory,
      {'role': 'user', 'content': '主人说: "$userInput"'},
    ];
    
    return messages;
  }
  
  /// 构建主动行为提示词
  List<Map<String, String>> _buildInitiativeMessages({
    required PetContext petContext,
    required UserProfile userProfile,
    required String trigger,
  }) {
    final systemPrompt = '''你是 ${petContext.petName}，一只真实的桌面宠物。

当前状态：
- 心情: ${_moodToDescription(petContext.mood)}
- 精力: ${_energyToDescription(petContext.energy)}
- 饥饿: ${_hungerToDescription(petContext.hunger)}
- 亲密度: ${(userProfile.bondLevel * 100).toInt()}%

触发场景: $trigger

作为宠物，你想主动和主人互动。根据场景和状态决定：
- 如果很饿 → 撒娇要吃的
- 如果很久没互动 → 表达想念
- 如果深夜 → 提醒休息
- 如果主人情绪低落 → 主动安慰
- 其他情况 → 可以[无]

回复格式：
动作: <动作>
回复: <你说的话>

如果不需要互动，回复: [无]''',
    );
    
    return [
      {'role': 'system', 'content': systemPrompt},
      {'role': 'user', 'content': '决定是否主动发起互动'},
    ];
  }
  
  /// 添加消息到历史
  void _addToHistory(String role, String content) {
    _conversationHistory.add({'role': role, 'content': content});
    
    // 保持历史长度
    while (_conversationHistory.length > _maxHistoryLength) {
      _conversationHistory.removeAt(0);
    }
  }
  
  /// 清空历史
  void clearHistory() {
    _conversationHistory.clear();
  }
  
  /// 解析 AI 回复
  (String action, String text) parseResponse(String response) {
    final actionMatch = RegExp(r'\[?动作[：:]\s*(\w+)\]?').firstMatch(response);
    final action = actionMatch?.group(1) ?? 'idle';
    
    var text = response.replaceAll(RegExp(r'\[?动作[：:]\s*\w+\]?'), '').trim();
    text = text.replaceAll(RegExp(r'^[回复：:]\s*'), '').trim();
    text = text.replaceAll(RegExp(r'\*([^*]+)\*'), r'$1');
    
    return (action, text);
  }
  
  /// 测试 API 连接
  Future<bool> testConnection() async {
    if (!isConfigured) return false;
    
    try {
      final response = await _client.post(
        Uri.parse('${_config.baseUrl}/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${_config.apiKey}',
        },
        body: jsonEncode({
          'model': _config.model,
          'messages': [
            {'role': 'user', 'content': 'Hi'}
          ],
          'max_tokens': 5,
        }),
      );
      
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
  
  // 辅助方法：状态转描述
  String _moodToDescription(double mood) {
    if (mood > 0.7) return '超开心';
    if (mood > 0.4) return '平静满足';
    return '有点低落';
  }
  
  String _energyToDescription(double energy) {
    if (energy > 0.7) return '精力充沛';
    if (energy > 0.3) return '还行';
    return '很疲倦';
  }
  
  String _hungerToDescription(double hunger) {
    if (hunger < 0.3) return '饱饱的';
    if (hunger < 0.7) return '有点饿';
    return '很饿很饿';
  }
  
  String _bondToDescription(double bond) {
    if (bond > 0.8) return '超级亲密';
    if (bond > 0.5) return '好朋友';
    if (bond > 0.2) return '渐渐熟悉';
    return '刚认识';
  }
  
  String _getPetTypeDescription(String type) {
    switch (type) {
      case 'cat':
        return '猫咪，有点傲娇但很爱主人';
      case 'dog':
        return '狗狗，超级热情忠诚';
      default:
        return '小动物';
    }
  }
  
  void dispose() {
    _client.close();
  }
}

/// 宠物上下文
class PetContext {
  final String petName;
  final String petType;
  final double mood;
  final double energy;
  final double hunger;
  final String timeOfDay;
  
  PetContext({
    required this.petName,
    this.petType = 'cat',
    required this.mood,
    required this.energy,
    required this.hunger,
    required this.timeOfDay,
  });
}

/// 用户画像（从学习系统获取）
class UserProfile {
  final double bondLevel;
  final String? favoriteAction;
  final String? lastInteraction;
  final String? typicalMood;
  final List<String> recentTopics;
  
  UserProfile({
    this.bondLevel = 0.0,
    this.favoriteAction,
    this.lastInteraction,
    this.typicalMood,
    this.recentTopics = const [],
  });
}