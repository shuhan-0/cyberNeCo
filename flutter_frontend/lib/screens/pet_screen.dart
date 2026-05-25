import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/pet_bloc.dart';
import '../widgets/sprite_widget.dart';
import '../widgets/control_panel.dart';
import 'api_config_screen.dart';

class PetScreen extends StatelessWidget {
  const PetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MindPet'),
        actions: [
          // API 配置按钮
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ApiConfigScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<PetBloc, PetState>(
        builder: (context, state) {
          if (state is PetInitial) {
            context.read<PetBloc>().add(PetInitialized());
            return const Center(child: CircularProgressIndicator());
          }
          
          if (state is PetRunning) {
            return Stack(
              children: [
                // 背景
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.blue.shade100,
                        Colors.white,
                      ],
                    ),
                  ),
                ),
                
                // 宠物精灵
                Positioned(
                  left: state.pet.x,
                  top: state.pet.y,
                  child: GestureDetector(
                    onTap: () {
                      context.read<PetBloc>().add(
                        PetTapped(Offset(state.pet.x, state.pet.y)),
                      );
                    },
                    child: SpriteWidget(
                      action: state.currentAction,
                      petType: state.pet.type,
                    ),
                  ),
                ),
                
                // 对话展示区
                if (state.aiResponse != null || state.isGenerating)
                  Positioned(
                    top: 100,
                    left: 20,
                    right: 20,
                    child: Card(
                      color: Colors.white.withOpacity(0.95),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (state.lastUserInput != null)
                              Text(
                                '你: ${state.lastUserInput}',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 14,
                                ),
                              ),
                            if (state.lastUserInput != null)
                              const SizedBox(height: 8),
                            Row(
                              children: [
                                const Text(
                                  'Mimi: ',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.orange,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    state.aiResponse ?? '思考中...',
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                ),
                              ],
                            ),
                            if (state.isGenerating)
                              const Padding(
                                padding: EdgeInsets.only(top: 8),
                                child: LinearProgressIndicator(),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                
                // 控制面板
                Positioned(
                  bottom: 20,
                  left: 20,
                  right: 20,
                  child: ControlPanel(
                    pet: state.pet,
                    isListening: state.isListening,
                    isGenerating: state.isGenerating,
                    isApiConnected: state.isApiConnected,
                    onAction: (action) {
                      context.read<PetBloc>().add(PetActionTriggered(action));
                    },
                    onMoodChanged: (mood) {
                      context.read<PetBloc>().add(UserMoodChanged(mood));
                    },
                    onVoicePressed: () {
                      if (state.isListening) {
                        context.read<PetBloc>().add(VoiceInputStopped());
                      } else {
                        context.read<PetBloc>().add(VoiceInputRequested());
                      }
                    },
                    onTextSubmitted: (text) {
                      context.read<PetBloc>().add(TextInputSubmitted(text));
                    },
                  ),
                ),
                
                // 学习指示器
                if (state.isLearning)
                  Positioned(
                    top: 20,
                    right: 20,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.8),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.psychology, color: Colors.white, size: 16),
                          SizedBox(width: 4),
                          Text(
                            '学习中...',
                            style: TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),

                // API 未连接提示
                if (!state.isApiConnected)
                  Positioned(
                    top: 20,
                    left: 20,
                    child: GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ApiConfigScreen(),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.shade100,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.red.shade300),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.warning,
                              color: Colors.red.shade700,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '点击配置 API',
                              style: TextStyle(
                                color: Colors.red.shade700,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          }
          
          return const Center(child: Text('Unknown state'));
        },
      ),
    );
  }
}