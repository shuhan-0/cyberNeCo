import 'package:flutter/material.dart';
import '../models/pet_state.dart';

class ControlPanel extends StatefulWidget {
  final PetEntity pet;
  final bool isListening;
  final bool isGenerating;
  final bool isApiConnected;
  final Function(String) onAction;
  final Function(double) onMoodChanged;
  final VoidCallback onVoicePressed;
  final Function(String) onTextSubmitted;
  
  const ControlPanel({
    super.key,
    required this.pet,
    this.isListening = false,
    this.isGenerating = false,
    this.isApiConnected = false,
    required this.onAction,
    required this.onMoodChanged,
    required this.onVoicePressed,
    required this.onTextSubmitted,
  });

  @override
  State<ControlPanel> createState() => _ControlPanelState();
}

class _ControlPanelState extends State<ControlPanel> {
  final _textController = TextEditingController();
  bool _showTextInput = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _submitText() {
    final text = _textController.text.trim();
    if (text.isNotEmpty) {
      widget.onTextSubmitted(text);
      _textController.clear();
      setState(() => _showTextInput = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 宠物状态条
          Row(
            children: [
              Expanded(
                child: _buildStatusBar(
                  icon: Icons.favorite,
                  label: '心情',
                  value: widget.pet.mood,
                  color: Colors.red,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildStatusBar(
                  icon: Icons.battery_full,
                  label: '精力',
                  value: widget.pet.energy,
                  color: Colors.green,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildStatusBar(
                  icon: Icons.restaurant,
                  label: '饥饿',
                  value: widget.pet.hunger,
                  color: Colors.orange,
                ),
              ),
            ],
          ),
          
          const Divider(height: 24),
          
          // 用户心情选择
          Row(
            children: [
              const Text('你的心情:', style: TextStyle(fontSize: 14)),
              const SizedBox(width: 8),
              Expanded(
                child: SegmentedButton<double>(
                  segments: const [
                    ButtonSegment(value: 0.2, label: Text('😢')),
                    ButtonSegment(value: 0.5, label: Text('😐')),
                    ButtonSegment(value: 0.8, label: Text('😊')),
                  ],
                  selected: {0.5},
                  onSelectionChanged: (values) {
                    if (values.isNotEmpty) {
                      widget.onMoodChanged(values.first);
                    }
                  },
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 16),

          // 文本输入框（可选显示）
          if (_showTextInput)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _textController,
                    decoration: const InputDecoration(
                      hintText: '和 Mimi 说点什么...',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    onSubmitted: (_) => _submitText(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: widget.isGenerating ? null : _submitText,
                  icon: widget.isGenerating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
                ),
                IconButton(
                  onPressed: () => setState(() => _showTextInput = false),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          
          if (_showTextInput) const SizedBox(height: 16),
          
          // 动作按钮和语音按钮
          Row(
            children: [
              // 基础动作
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildActionButton('喂食', Icons.restaurant, 'eat'),
                    _buildActionButton('玩耍', Icons.sports_esports, 'play'),
                    _buildActionButton('休息', Icons.bedtime, 'sleep'),
                    _buildActionButton('抚摸', Icons.pets, 'pet'),
                  ],
                ),
              ),
              
              const SizedBox(width: 8),
              
              // AI 交互按钮
              if (widget.isApiConnected) ...[
                // 文本输入切换
                IconButton(
                  onPressed: () => setState(() => _showTextInput = !_showTextInput),
                  icon: Icon(_showTextInput ? Icons.keyboard_hide : Icons.keyboard),
                  tooltip: '文字输入',
                ),
                
                // 语音按钮
                FloatingActionButton.small(
                  onPressed: widget.isGenerating ? null : widget.onVoicePressed,
                  backgroundColor: widget.isListening ? Colors.red : Colors.orange,
                  child: Icon(
                    widget.isListening ? Icons.mic : Icons.mic_none,
                    color: Colors.white,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
  
  Widget _buildStatusBar({
    required IconData icon,
    required String label,
    required double value,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(fontSize: 12)),
          ],
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: value,
          backgroundColor: color.withOpacity(0.2),
          valueColor: AlwaysStoppedAnimation<Color>(color),
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
      ],
    );
  }
  
  Widget _buildActionButton(String label, IconData icon, String action) {
    return FilledButton.icon(
      onPressed: () => widget.onAction(action),
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }
}