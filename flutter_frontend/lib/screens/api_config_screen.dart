import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/pet_bloc.dart';
import '../services/api_config.dart';

class ApiConfigScreen extends StatefulWidget {
  const ApiConfigScreen({super.key});

  @override
  State<ApiConfigScreen> createState() => _ApiConfigScreenState();
}

class _ApiConfigScreenState extends State<ApiConfigScreen> {
  final _formKey = GlobalKey<FormState>();
  final _apiKeyController = TextEditingController();
  final _baseUrlController = TextEditingController();
  final _modelController = TextEditingController();
  
  ApiProvider _selectedProvider = ApiProvider.deepSeek;
  bool _isTesting = false;
  bool _obscureApiKey = true;

  @override
  void initState() {
    super.initState();
    // 加载当前配置
    final state = context.read<PetBloc>().state;
    if (state is PetRunning && state.apiConfig != null) {
      final config = state.apiConfig!;
      _selectedProvider = config.provider;
      _apiKeyController.text = config.apiKey;
      _baseUrlController.text = config.baseUrl;
      _modelController.text = config.model;
    } else {
      // 默认使用 DeepSeek
      _baseUrlController.text = ApiProvider.deepSeek.defaultBaseUrl;
      _modelController.text = ApiProvider.deepSeek.defaultModel;
    }
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _baseUrlController.dispose();
    _modelController.dispose();
    super.dispose();
  }

  void _onProviderChanged(ApiProvider? provider) {
    if (provider == null) return;
    
    setState(() {
      _selectedProvider = provider;
      if (provider != ApiProvider.custom) {
        _baseUrlController.text = provider.defaultBaseUrl;
        _modelController.text = provider.defaultModel;
      }
    });
  }

  void _saveConfig() {
    if (!_formKey.currentState!.validate()) return;

    final config = ApiConfig(
      provider: _selectedProvider,
      apiKey: _apiKeyController.text.trim(),
      baseUrl: _baseUrlController.text.trim(),
      model: _modelController.text.trim(),
    );

    context.read<PetBloc>().add(ApiConfigUpdated(config));
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('配置已保存')),
    );
  }

  void _testConnection() async {
    setState(() => _isTesting = true);
    
    context.read<PetBloc>().add(ApiConnectionTested());
    
    // 等待测试结果
    await Future.delayed(const Duration(seconds: 2));
    
    if (mounted) {
      setState(() => _isTesting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('API 配置'),
      ),
      body: BlocBuilder<PetBloc, PetState>(
        builder: (context, state) {
          final isConnected = state is PetRunning && state.isApiConnected;
          final errorMessage = state is PetRunning ? state.errorMessage : null;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 状态指示器
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(
                            isConnected ? Icons.check_circle : Icons.error,
                            color: isConnected ? Colors.green : Colors.orange,
                            size: 32,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isConnected ? 'API 已连接' : '未连接',
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                if (errorMessage != null)
                                  Text(
                                    errorMessage,
                                    style: TextStyle(
                                      color: Colors.red.shade700,
                                      fontSize: 12,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 提供商选择
                  Text(
                    '选择 API 提供商',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<ApiProvider>(
                    segments: ApiProvider.values.map((provider) {
                      return ButtonSegment(
                        value: provider,
                        label: Text(provider.displayName),
                      );
                    }).toList(),
                    selected: {_selectedProvider},
                    onSelectionChanged: (selected) {
                      _onProviderChanged(selected.first);
                    },
                  ),

                  const SizedBox(height: 24),

                  // API Key
                  TextFormField(
                    controller: _apiKeyController,
                    decoration: InputDecoration(
                      labelText: 'API Key',
                      hintText: 'sk-...',
                      prefixIcon: const Icon(Icons.key),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureApiKey ? Icons.visibility : Icons.visibility_off,
                        ),
                        onPressed: () {
                          setState(() => _obscureApiKey = !_obscureApiKey);
                        },
                      ),
                      border: const OutlineInputBorder(),
                    ),
                    obscureText: _obscureApiKey,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return '请输入 API Key';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // Base URL（自定义时显示）
                  if (_selectedProvider == ApiProvider.custom)
                    TextFormField(
                      controller: _baseUrlController,
                      decoration: const InputDecoration(
                        labelText: 'Base URL',
                        hintText: 'https://api.example.com/v1',
                        prefixIcon: Icon(Icons.link),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return '请输入 Base URL';
                        }
                        return null;
                      },
                    ),

                  if (_selectedProvider == ApiProvider.custom)
                    const SizedBox(height: 16),

                  // 模型（自定义时显示）
                  if (_selectedProvider == ApiProvider.custom)
                    TextFormField(
                      controller: _modelController,
                      decoration: const InputDecoration(
                        labelText: '模型',
                        hintText: 'gpt-3.5-turbo',
                        prefixIcon: Icon(Icons.model_training),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return '请输入模型名称';
                        }
                        return null;
                      },
                    ),

                  if (_selectedProvider == ApiProvider.custom)
                    const SizedBox(height: 16),

                  // 预设配置提示
                  if (_selectedProvider != ApiProvider.custom)
                    Card(
                      color: Colors.blue.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '预设配置',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            Text('URL: ${_baseUrlController.text}'),
                            Text('模型: ${_modelController.text}'),
                          ],
                        ),
                      ),
                    ),

                  const SizedBox(height: 32),

                  // 操作按钮
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _isTesting ? null : _testConnection,
                          icon: _isTesting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.network_check),
                          label: Text(_isTesting ? '测试中...' : '测试连接'),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _saveConfig,
                          icon: const Icon(Icons.save),
                          label: const Text('保存配置'),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // 说明文字
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '如何获取 API Key',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          SizedBox(height: 8),
                          Text('• DeepSeek: https://platform.deepseek.com'),
                          Text('• OpenAI: https://platform.openai.com'),
                          Text('• Azure: Azure Portal → OpenAI Service'),
                          SizedBox(height: 8),
                          Text(
                            '注意：API Key 仅存储在本地，不会上传到任何服务器',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}