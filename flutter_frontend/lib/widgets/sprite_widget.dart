import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

class SpriteWidget extends StatelessWidget {
  final String action;
  final String petType;
  
  const SpriteWidget({
    super.key,
    required this.action,
    required this.petType,
  });

  @override
  Widget build(BuildContext context) {
    // 根据动作返回不同的动画效果
    Widget sprite = _buildSprite();
    
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 100,
      height: 100,
      child: sprite,
    );
  }
  
  Widget _buildSprite() {
    // 简化版：使用 Emoji 代替图片
    // 实际项目中应该加载帧动画图片
    String emoji = _getEmojiForAction();
    
    return Text(
      emoji,
      style: const TextStyle(fontSize: 64),
    )
    .animate()
    .scale(
      begin: const Offset(0.9, 0.9),
      end: const Offset(1.0, 1.0),
      duration: const Duration(milliseconds: 300),
    )
    .then()
    .shake(
      duration: const Duration(milliseconds: 500),
      rotation: 0.1,
    );
  }
  
  String _getEmojiForAction() {
    switch (action) {
      case 'happy':
      case 'excited':
        return '😸';
      case 'sad':
        return '😿';
      case 'sleep':
        return '😴';
      case 'eat':
        return '😺';
      case 'play':
        return '🙀';
      case 'comfort':
        return '😽';
      case 'idle':
      default:
        return '🐱';
    }
  }
}