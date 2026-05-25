import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../models/pet_state.dart';
import '../learning/decision_engine.dart';
import '../services/storage_service.dart';
import '../services/ai_service.dart';
import '../services/api_config.dart';
import '../services/user_profile_service.dart';

// Events
abstract class PetEvent {}

class PetInitialized extends PetEvent {}

class PetActionTriggered extends PetEvent {
  final String action;
  PetActionTriggered(this.action);
}

class PetTicked extends PetEvent {}

class UserMoodChanged extends PetEvent {
  final double mood;
  UserMoodChanged(this.mood);
}

class PetTapped extends PetEvent {
  final Offset position;
  PetTapped(this.position);
}

class LearningStatsRequested extends PetEvent {}

// AI 相关事件
class VoiceInputRequested extends PetEvent {}

class VoiceInputStopped extends PetEvent {}

class TextInputSubmitted extends PetEvent {
  final String text;
  TextInputSubmitted(this.text);
}

class ApiConfigUpdated extends PetEvent {
  final ApiConfig config;
  ApiConfigUpdated(this.config);
}

class ApiConnectionTested extends PetEvent {}

// 新增：主动行为事件
class AIInitiativeTriggered extends PetEvent {
  final String trigger;
  AIInitiativeTriggered(this.trigger);
}

// States
abstract class PetState {}

class PetInitial extends PetState {}

class PetRunning extends PetState {
  final PetEntity pet;
  final String currentAction;
  final double userMood;
  final bool isLearning;
  final Map<String, dynamic>? stats;
  
  // AI 相关状态
  final bool isListening;
  final bool isGenerating;
  final String? lastUserInput;
  final String? aiResponse;
  final String? errorMessage;
  final ApiConfig? apiConfig;
  final bool isApiConnected;
  
  // 新增：主动行为状态
  final bool isInitiative;
  final String? initiativeTrigger;
  
  PetRunning({
    required this.pet,
    this.currentAction = 'idle',
    this.userMood = 0.5,
    this.isLearning = false,
    this.stats,
    this.isListening = false,
    this.isGenerating = false,
    this.lastUserInput,
    this.aiResponse,
    this.errorMessage,
    this.apiConfig,
    this.isApiConnected = false,
    this.isInitiative = false,
    this.initiativeTrigger,
  });
  
  PetRunning copyWith({
    PetEntity? pet,
    String? currentAction,
    double? userMood,
    bool? isLearning,
    Map<String, dynamic>? stats,
    bool? isListening,
    bool? isGenerating,
    String? lastUserInput,
    String? aiResponse,
    String? errorMessage,
    ApiConfig? apiConfig,
    bool? isApiConnected,
    bool? isInitiative,
    String? initiativeTrigger,
  }) {
    return PetRunning(
      pet: pet ?? this.pet,
      currentAction: currentAction ?? this.currentAction,
      userMood: userMood ?? this.userMood,
      isLearning: isLearning ?? this.isLearning,
      stats: stats ?? this.stats,
      isListening: isListening ?? this.isListening,
      isGenerating: isGenerating ?? this.isGenerating,
      lastUserInput: lastUserInput ?? this.lastUserInput,
      aiResponse: aiResponse ?? this.aiResponse,
      errorMessage: errorMessage,
      apiConfig: apiConfig ?? this.apiConfig,
      isApiConnected: isApiConnected ?? this.isApiConnected,
      isInitiative: isInitiative ?? this.isInitiative,
      initiativeTrigger: initiativeTrigger ?? this.initiativeTrigger,
    );
  }
}

// BLoC
class PetBloc extends Bloc<PetEvent, PetState> {
  final DecisionEngine _engine = DecisionEngine();
  final StorageService _storage = StorageService();
  final ApiConfigManager _apiConfigManager = ApiConfigManager();
  late final UserProfileService _profileService;
  AIService? _aiService;
  
  Timer? _tickTimer;
  Timer? _initiativeTimer;
  StreamSubscription<String>? _generationSubscription;
  DateTime? _lastInteractionTime;
  final Random _random = Random();
  
  PetBloc() : super(PetInitial()) {
    _profileService = UserProfileService(_engine);
    
    on<PetInitialized>(_onInitialized);
    on<PetActionTriggered>(_onActionTriggered);
    on<PetTicked>(_onTicked);
    on<UserMoodChanged>(_onUserMoodChanged);
    on<PetTapped>(_onPetTapped);
    on<LearningStatsRequested>(_onStatsRequested);
    
    // AI 事件
    on<VoiceInputRequested>(_onVoiceInputRequested);
    on<VoiceInputStopped>(_onVoiceInputStopped);
    on<TextInputSubmitted>(_onTextInputSubmitted);
    on<ApiConfigUpdated>(_onApiConfigUpdated);
    on<ApiConnectionTested>(_onApiConnectionTested);
    
    // 主动行为事件
    on<AIInitiativeTriggered>(_onAIInitiativeTriggered);
  }
  
  void _onInitialized(PetInitialized event, Emitter<PetState> emit) async {
    final pet = PetEntity(
      name: 'Mimi',
      type: 'cat',
      x: 100,
      y: 100,
    );
    
    // 加载 API 配置
    await _apiConfigManager.initialize();
    final apiConfig = _apiConfigManager.currentConfig;
    
    if (apiConfig != null && apiConfig.isValid) {
      _aiService = AIService(apiConfig);
    }
    
    emit(PetRunning(
      pet: pet,
      apiConfig: apiConfig,
      isApiConnected: _aiService?.isConfigured ?? false,
    ));
    
    // 启动定时器
    _tickTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => add(PetTicked()),
    );
    
    // 启动主动行为定时器（每 30 秒检查一次）
    _initiativeTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _checkAndTriggerInitiative(),
    );
  }
  
  /// 检查并触发主动行为
  void _checkAndTriggerInitiative() {
    if (state is! PetRunning) return;
    if (_aiService == null || !_aiService!.isConfigured) return;
    
    final currentState = state as PetRunning;
    final idleDuration = _profileService.getIdleDuration();
    
    // 触发条件判断
    String? trigger;
    double probability = 0.0;
    
    // 条件 1: 长时间未互动
    if (idleDuration > Duration(minutes: 5)) {
      trigger = '长时间未互动';
      probability = 0.3;
    }
    
    // 条件 2: 宠物很饿
    else if (currentState.pet.hunger > 0.8) {
      trigger = '宠物很饿';
      probability = 0.6;
    }
    
    // 条件 3: 深夜提醒
    else if (DateTime.now().hour >= 23 || DateTime.now().hour < 1) {
      trigger = '深夜时段';
      probability = 0.2;
    }
    
    // 条件 4: 用户情绪低落
    else if (currentState.userMood < 0.3) {
      trigger = '用户情绪低落';
      probability = 0.5;
    }
    
    // 随机触发
    if (trigger != null && _random.nextDouble() < probability) {
      add(AIInitiativeTriggered(trigger));
    }
  }
  
  /// 处理主动行为
  void _onAIInitiativeTriggered(AIInitiativeTriggered event, Emitter<PetState> emit) async {
    if (state is! PetRunning) return;
    
    final currentState = state as PetRunning;
    
    emit(currentState.copyWith(
      isGenerating: true,
      isInitiative: true,
      initiativeTrigger: event.trigger,
      errorMessage: null,
    ));
    
    try {
      final petContext = _buildPetContext(currentState);
      final userProfile = _profileService.buildProfile();
      
      final initiative = await _aiService!.generateInitiative(
        petContext: petContext,
        userProfile: userProfile,
        trigger: event.trigger,
      );
      
      if (initiative != null) {
        emit(currentState.copyWith(
          aiResponse: initiative.text,
          currentAction: initiative.action,
          isGenerating: false,
          isInitiative: true,
        ));
        
        // 记录到学习系统
        _engine.trajectory.record(
          trigger: 'ai_initiative_${event.trigger}',
          context: {
            'pet_mood': currentState.pet.mood,
            'user_mood': currentState.userMood,
            'hour': DateTime.now().hour,
          },
          actionDecided: initiative.action,
          actionParams: {'trigger': event.trigger},
          executionSuccess: true,
          framesPlayed: ['${initiative.action}_1.png'],
          durationMs: 1000,
          moodDelta: 0.05,
        );
      } else {
        emit(currentState.copyWith(
          isGenerating: false,
          isInitiative: false,
        ));
      }
      
    } catch (e) {
      emit(currentState.copyWith(
        errorMessage: e.toString(),
        isGenerating: false,
        isInitiative: false,
      ));
    }
  }
  
  void _onActionTriggered(PetActionTriggered event, Emitter<PetState> emit) async {
    if (state is! PetRunning) return;
    
    final currentState = state as PetRunning;
    emit(currentState.copyWith(
      currentAction: event.action,
      isInitiative: false,
    ));
    
    // 记录互动时间
    _lastInteractionTime = DateTime.now();
    _profileService.recordInteraction();
    
    // 执行动作并学习
    final context = {
      'pet_mood': currentState.pet.mood,
      'pet_energy': currentState.pet.energy,
      'pet_hunger': currentState.pet.hunger,
      'user_mood': currentState.userMood,
      'hour': DateTime.now().hour,
    };
    
    await Future.delayed(const Duration(milliseconds: 500));
    
    await _engine.reportResult(
      context: context,
      action: event.action,
      actionParams: {},
      success: true,
      frames: ['${event.action}_1.png'],
      durationMs: 500,
      moodDelta: 0.1,
    );
  }
  
  void _onTicked(PetTicked event, Emitter<PetState> emit) async {
    if (state is! PetRunning) return;
    
    final currentState = state as PetRunning;
    final updatedPet = currentState.pet.update();
    
    // 偶尔触发自动决策（每 10 秒）
    if (DateTime.now().second % 10 == 0) {
      final context = {
        'pet_mood': updatedPet.mood,
        'pet_energy': updatedPet.energy,
        'pet_hunger': updatedPet.hunger,
        'user_mood': currentState.userMood,
        'hour': DateTime.now().hour,
      };
      
      final (action, params, isExploration) = _engine.decide(context);
      
      emit(currentState.copyWith(
        pet: updatedPet,
        currentAction: action,
        isLearning: isExploration,
        isInitiative: false,
      ));
      
      await _engine.reportResult(
        context: context,
        action: action,
        actionParams: params,
        success: true,
        frames: ['${action}_1.png'],
        durationMs: 1000,
        moodDelta: 0.05,
      );
      return;
    }
    
    emit(currentState.copyWith(
      pet: updatedPet,
      isInitiative: false,
    ));
  }
  
  void _onUserMoodChanged(UserMoodChanged event, Emitter<PetState> emit) {
    if (state is! PetRunning) return;
    
    final currentState = state as PetRunning;
    emit(currentState.copyWith(userMood: event.mood));
  }
  
  void _onPetTapped(PetTapped event, Emitter<PetState> emit) async {
    if (state is! PetRunning) return;
    
    final currentState = state as PetRunning;
    add(PetActionTriggered('pet'));
  }
  
  void _onStatsRequested(LearningStatsRequested event, Emitter<PetState> emit) {
    if (state is! PetRunning) return;
    
    final currentState = state as PetRunning;
    final stats = _engine.getStats();
    
    emit(currentState.copyWith(stats: stats));
  }
  
  // AI 事件处理
  void _onVoiceInputRequested(VoiceInputRequested event, Emitter<PetState> emit) {
    if (state is! PetRunning) return;
    
    final currentState = state as PetRunning;
    
    if (_aiService == null || !_aiService!.isConfigured) {
      emit(currentState.copyWith(
        errorMessage: '请先配置 API Key',
      ));
      return;
    }
    
    emit(currentState.copyWith(
      isListening: true,
      errorMessage: null,
    ));
  }
  
  void _onVoiceInputStopped(VoiceInputStopped event, Emitter<PetState> emit) {
    if (state is! PetRunning) return;
    
    final currentState = state as PetRunning;
    emit(currentState.copyWith(isListening: false));
  }
  
  void _onTextInputSubmitted(TextInputSubmitted event, Emitter<PetState> emit) async {
    if (state is! PetRunning) return;
    
    final currentState = state as PetRunning;
    
    if (_aiService == null || !_aiService!.isConfigured) {
      emit(currentState.copyWith(
        errorMessage: '请先配置 API Key',
      ));
      return;
    }
    
    // 记录互动
    _lastInteractionTime = DateTime.now();
    _profileService.recordInteraction();
    
    emit(currentState.copyWith(
      lastUserInput: event.text,
      isGenerating: true,
      aiResponse: '',
      errorMessage: null,
      isInitiative: false,
    ));
    
    try {
      final petContext = _buildPetContext(currentState);
      final userProfile = _profileService.buildProfile();
      
      // 使用流式生成
      final buffer = StringBuffer();
      _generationSubscription = _aiService!
        .generateStream(
          event.text,
          petContext: petContext,
          userProfile: userProfile,
        )
        .listen(
          (token) {
            buffer.write(token);
            emit(currentState.copyWith(
              aiResponse: buffer.toString(),
            ));
          },
          onDone: () {
            final (action, text) = _aiService!.parseResponse(buffer.toString());
            add(PetActionTriggered(action));
            emit(currentState.copyWith(
              aiResponse: text,
              isGenerating: false,
            ));
          },
          onError: (error) {
            emit(currentState.copyWith(
              errorMessage: error.toString(),
              isGenerating: false,
            ));
          },
        );
        
    } catch (e) {
      emit(currentState.copyWith(
        errorMessage: e.toString(),
        isGenerating: false,
      ));
    }
  }
  
  void _onApiConfigUpdated(ApiConfigUpdated event, Emitter<PetState> emit) async {
    await _apiConfigManager.saveConfig(event.config);
    _aiService = AIService(event.config);
    
    if (state is PetRunning) {
      final currentState = state as PetRunning;
      emit(currentState.copyWith(
        apiConfig: event.config,
        isApiConnected: _aiService!.isConfigured,
        errorMessage: null,
      ));
    }
  }
  
  void _onApiConnectionTested(ApiConnectionTested event, Emitter<PetState> emit) async {
    if (_aiService == null) return;
    
    final isConnected = await _aiService!.testConnection();
    
    if (state is PetRunning) {
      final currentState = state as PetRunning;
      emit(currentState.copyWith(
        isApiConnected: isConnected,
        errorMessage: isConnected ? null : 'API 连接测试失败',
      ));
    }
  }
  
  /// 构建宠物上下文
  PetContext _buildPetContext(PetRunning state) {
    return PetContext(
      petName: state.pet.name,
      petType: state.pet.type,
      mood: state.pet.mood,
      energy: state.pet.energy,
      hunger: state.pet.hunger,
      timeOfDay: _getTimeOfDay(),
    );
  }
  
  String _getTimeOfDay() {
    final hour = DateTime.now().hour;
    if (6 <= hour && hour < 12) return '早上';
    if (12 <= hour && hour < 18) return '下午';
    if (18 <= hour && hour < 22) return '晚上';
    return '深夜';
  }
  
  @override
  Future<void> close() async {
    _tickTimer?.cancel();
    _initiativeTimer?.cancel();
    _generationSubscription?.cancel();
    _aiService?.dispose();
    await _engine.shutdown();
    return super.close();
  }
}