"""
ActionOptimizer -- 动作价值优化器

灵感来自 hermes-agent/rl_cli.py 的强化学习机制：
- 使用 Q-Learning 优化动作选择
- 支持探索与利用的平衡
- 从交互轨迹中持续学习

简化版实现，适合端侧运行：
- 不需要复杂的神经网络
- 使用表格型 Q-Learning
- 适合离散动作空间
"""

import json
import random
from dataclasses import dataclass, asdict
from datetime import datetime
from pathlib import Path
from typing import Dict, List, Optional, Tuple


@dataclass
class QValue:
    """Q 值条目"""
    action: str
    q_value: float = 0.0
    visit_count: int = 0
    last_value: float = 0.0


class ActionOptimizer:
    """
    动作价值优化器
    
    使用表格型 Q-Learning：
    Q(s, a) ← Q(s, a) + α * (r + γ * max_a' Q(s', a') - Q(s, a))
    
    状态 s = (user_mood_category, time_of_day)
    动作 a = 宠物动作
    奖励 r = 心情变化
    """
    
    # 学习参数
    LEARNING_RATE = 0.1      # α
    DISCOUNT_FACTOR = 0.9    # γ
    EXPLORATION_RATE = 0.2    # ε
    EXPLORATION_DECAY = 0.99
    
    def __init__(self, data_dir: Path):
        self.data_dir = data_dir
        self.learned_dir = data_dir / "learned"
        self.learned_dir.mkdir(parents=True, exist_ok=True)
        
        self.q_table_file = self.learned_dir / "action_values.json"
        self.q_table: Dict[str, Dict[str, QValue]] = {}
        
        self.exploration_rate = self.EXPLORATION_RATE
        self.episode_count = 0
        
        self._load_q_table()
        
    def _load_q_table(self):
        """加载 Q 表"""
        if self.q_table_file.exists():
            try:
                with open(self.q_table_file, "r", encoding="utf-8") as f:
                    data = json.load(f)
                    
                self.q_table = {
                    state: {
                        action: QValue(**qdata)
                        for action, qdata in actions.items()
                    }
                    for state, actions in data.get("q_table", {}).items()
                }
                    
                self.exploration_rate = data.get("exploration_rate", self.EXPLORATION_RATE)
                self.episode_count = data.get("episode_count", 0)
            except:
                self._init_q_table()
        else:
            self._init_q_table()
            
    def _init_q_table(self):
        """初始化 Q 表"""
        moods = ["low", "medium", "high"]
        times = ["morning", "afternoon", "evening", "night"]
        
        actions = ["idle", "happy", "sad", "play", "sleep", "eat", "comfort", "excited"]
        
        for mood in moods:
            for time in times:
                state = f"{mood}_{time}"
                self.q_table[state] = {
                    action: QValue(action=action)
                    for action in actions
                }
                
    def _save_q_table(self):
        """保存 Q 表"""
        data = {
            "q_table": {
                state: {
                    action: asdict(qvalue)
                    for action, qvalue in actions.items()
                }
                for state, actions in self.q_table.items()
            },
            "exploration_rate": self.exploration_rate,
            "episode_count": self.episode_count
        }
        
        with open(self.q_table_file, "w", encoding="utf-8") as f:
            json.dump(data, f, indent=2, ensure_ascii=False)
            
    def _state_key(self, user_mood: float, time_of_day: str) -> str:
        """生成状态键"""
        if user_mood < 0.3:
            mood_cat = "low"
        elif user_mood < 0.7:
            mood_cat = "medium"
        else:
            mood_cat = "high"
            
        return f"{mood_cat}_{time_of_day}"
        
    def select_action(
        self,
        user_mood: float,
        time_of_day: str,
        available_actions: List[str]
    ) -> Tuple[str, bool]:
        """
        选择动作（ε-greedy 策略）
        
        Returns:
            (action, is_exploration)
        """
        state = self._state_key(user_mood, time_of_day)
        
        if state not in self.q_table:
            # 未知状态，随机选择
            action = random.choice(available_actions)
            return action, True
            
        # ε-greedy 探索
        if random.random() < self.exploration_rate:
            action = random.choice(available_actions)
            return action, True
            
        # 利用：选择 Q 值最大的动作
        q_values = self.q_table[state]
        valid_actions = [a for a in available_actions if a in q_values]
        
        if not valid_actions:
            return random.choice(available_actions), True
            
        best_action = max(valid_actions, key=lambda a: q_values[a].q_value)
        return best_action, False
        
    def update(
        self,
        user_mood: float,
        time_of_day: str,
        action: str,
        reward: float,
        next_mood: Optional[float] = None,
        next_time: Optional[str] = None
    ):
        """
        更新 Q 值
        
        Q(s, a) ← Q(s, a) + α * (r + γ * max_a' Q(s', a') - Q(s, a))
        """
        
        state = self._state_key(user_mood, time_of_day)
        next_state = self._state_key(next_mood or user_mood, next_time or time_of_day)
        
        if state not in self.q_table:
            return
            
        current_q = self.q_table[state][action]
        
        # 计算 TD 目标
        if next_state in self.q_table:
            max_next_q = max(
                q.q_value
                for q in self.q_table[next_state].values()
            )
        else:
            max_next_q = 0.0
            
        td_target = reward + self.DISCOUNT_FACTOR * max_next_q
        td_error = td_target - current_q.q_value
        
        # 更新 Q 值
        current_q.q_value += self.LEARNING_RATE * td_error
        current_q.visit_count += 1
        current_q.last_value = td_target
        
        self.episode_count += 1
        
        # ε 衰减
        self.exploration_rate = max(
            0.05,
            self.exploration_rate * self.EXPLORATION_DECAY
        )
        
        # 定期保存
        if self.episode_count % 50 == 0:
            self._save_q_table()
            
    def get_state_value(self, user_mood: float, time_of_day: str) -> float:
        """获取某状态的预估价值"""
        state = self._state_key(user_mood, time_of_day)
        
        if state not in self.q_table:
            return 0.0
            
        q_values = self.q_table[state].values()
        if not q_values:
            return 0.0
            
        return max(q.q_value for q in q_values)
        
    def get_best_actions_for_state(
        self,
        user_mood: float,
        time_of_day: str,
        count: int = 3
    ) -> List[str]:
        """获取某状态的最佳动作序列"""
        state = self._state_key(user_mood, time_of_day)
        
        if state not in self.q_table:
            return []
            
        sorted_actions = sorted(
            self.q_table[state].items(),
            key=lambda x: x[1].q_value,
            reverse=True
        )
        
        return [action for action, _ in sorted_actions[:count]]