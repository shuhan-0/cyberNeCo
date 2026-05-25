import 'dart:math';

class PetEntity {
  final String name;
  final String type;
  double mood;
  double energy;
  double hunger;
  double x;
  double y;
  String currentAction;
  
  PetEntity({
    required this.name,
    required this.type,
    this.mood = 0.5,
    this.energy = 1.0,
    this.hunger = 0.0,
    this.x = 100,
    this.y = 100,
    this.currentAction = 'idle',
  });
  
  PetEntity update() {
    // 模拟宠物状态随时间变化
    final newEnergy = max(0, energy - 0.01);
    final newHunger = min(1, hunger + 0.005);
    
    return PetEntity(
      name: name,
      type: type,
      mood: mood,
      energy: newEnergy,
      hunger: newHunger,
      x: x,
      y: y,
      currentAction: currentAction,
    );
  }
  
  void feed() {
    hunger = max(0, hunger - 0.3);
    mood = min(1, mood + 0.1);
  }
  
  void play() {
    if (energy > 0.2) {
      energy = max(0, energy - 0.15);
      mood = min(1, mood + 0.15);
    }
  }
  
  void rest() {
    energy = min(1, energy + 0.3);
  }
  
  void pet() {
    mood = min(1, mood + 0.08);
  }
}