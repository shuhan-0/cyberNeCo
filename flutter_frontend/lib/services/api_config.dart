import 'package:shared_preferences/shared_preferences.dart';

/// API 提供商枚举
enum ApiProvider {
  openAI('OpenAI', 'https://api.openai.com/v1', 'gpt-3.5-turbo'),
  deepSeek('DeepSeek', 'https://api.deepseek.com', 'deepseek-chat'),
  azure('Azure OpenAI', '', 'gpt-35-turbo'),
  custom('自定义', '', '');
  
  final String displayName;
  final String defaultBaseUrl;
  final String defaultModel;
  
  const ApiProvider(this.displayName, this.defaultBaseUrl, this.defaultModel);
}

/// API 配置
class ApiConfig {
  final ApiProvider provider;
  final String apiKey;
  final String baseUrl;
  final String model;
  
  ApiConfig({
    required this.provider,
    required this.apiKey,
    required this.baseUrl,
    required this.model,
  });
  
  /// 是否有效配置
  bool get isValid => apiKey.isNotEmpty && baseUrl.isNotEmpty && model.isNotEmpty;
  
  /// 默认配置
  factory ApiConfig.defaultConfig(ApiProvider provider) {
    return ApiConfig(
      provider: provider,
      apiKey: '',
      baseUrl: provider.defaultBaseUrl,
      model: provider.defaultModel,
    );
  }
  
  /// 从 JSON 解析
  factory ApiConfig.fromJson(Map<String, dynamic> json) {
    return ApiConfig(
      provider: ApiProvider.values.firstWhere(
        (e) => e.name == json['provider'],
        orElse: () => ApiProvider.openAI,
      ),
      apiKey: json['api_key'] ?? '',
      baseUrl: json['base_url'] ?? '',
      model: json['model'] ?? '',
    );
  }
  
  /// 转换为 JSON
  Map<String, dynamic> toJson() => {
    'provider': provider.name,
    'api_key': apiKey,
    'base_url': baseUrl,
    'model': model,
  };
  
  ApiConfig copyWith({
    ApiProvider? provider,
    String? apiKey,
    String? baseUrl,
    String? model,
  }) {
    return ApiConfig(
      provider: provider ?? this.provider,
      apiKey: apiKey ?? this.apiKey,
      baseUrl: baseUrl ?? this.baseUrl,
      model: model ?? this.model,
    );
  }
}

/// API 配置管理器
class ApiConfigManager {
  static const String _storageKey = 'api_config';
  
  SharedPreferences? _prefs;
  ApiConfig? _cachedConfig;
  
  /// 初始化
  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
    _cachedConfig = await loadConfig();
  }
  
  /// 加载配置
  Future<ApiConfig?> loadConfig() async {
    if (_cachedConfig != null) return _cachedConfig;
    
    _prefs ??= await SharedPreferences.getInstance();
    final jsonString = _prefs!.getString(_storageKey);
    
    if (jsonString == null) return null;
    
    try {
      final json = Map<String, dynamic>.from(
        Uri.splitQueryString(jsonString),
      );
      _cachedConfig = ApiConfig.fromJson(json);
      return _cachedConfig;
    } catch (e) {
      return null;
    }
  }
  
  /// 保存配置
  Future<void> saveConfig(ApiConfig config) async {
    _prefs ??= await SharedPreferences.getInstance();
    _cachedConfig = config;
    
    await _prefs!.setString(
      _storageKey,
      Uri.encodeQueryComponent(config.toJson().toString()),
    );
  }
  
  /// 清除配置
  Future<void> clearConfig() async {
    _prefs ??= await SharedPreferences.getInstance();
    _cachedConfig = null;
    await _prefs!.remove(_storageKey);
  }
  
  /// 获取当前配置（同步）
  ApiConfig? get currentConfig => _cachedConfig;
  
  /// 是否已配置
  bool get isConfigured => _cachedConfig?.isValid ?? false;
}