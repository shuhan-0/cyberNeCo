import 'dart:convert';
import 'package:http/http.dart' as http;

class PetService {
  static const String _baseUrl = 'http://localhost:8765';
  
  /// 请求 AI 决策动作
  Future<String?> decideAction({
    required double petMood,
    required double userMood,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/decide'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'context': {
            'pet_mood': petMood,
            'user_mood': userMood,
            'hour': DateTime.now().hour,
          }
        }),
      );
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['action'];
      }
    } catch (e) {
      print('Decision error: $e');
    }
    return null;
  }
  
  /// 执行动作
  Future<void> executeAction(String action) async {
    try {
      await http.post(
        Uri.parse('$_baseUrl/execute'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'action': action,
          'timestamp': DateTime.now().toIso8601String(),
        }),
      );
    } catch (e) {
      print('Execute error: $e');
    }
  }
  
  /// 报告动作结果（用于学习）
  Future<void> reportResult({
    required String action,
    required bool success,
    required double moodDelta,
  }) async {
    try {
      await http.post(
        Uri.parse('$_baseUrl/report'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'action': action,
          'success': success,
          'mood_delta': moodDelta,
        }),
      );
    } catch (e) {
      print('Report error: $e');
    }
  }
}