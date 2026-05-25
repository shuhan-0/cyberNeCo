"""
PreferenceLearner -- 用户偏好贝叶斯学习器

灵感来自 hermes-agent/memory_manager.py 的记忆更新机制：
- 持续学习用户的偏好
- 使用贝叶斯更新处理不确定性
- 适应用户偏好的变化

不同于通用记忆系统，我们专注于：
- 什么动作让用户开心
- 用户在什么时间段喜欢什么互动
- 用户情绪与动作的关联
"""

import json
from dataclasses import dataclass, field
from datetime import datetime, timedelta
from pathlib import Path
from typing import Dict, List, Optional, Any
from collections import defaultdict


@dataclass
class ActionPreference:
    """动作偏好"""
    action_id: str
    success_count: int = 0
    failure_count: int = 0
    total_mood_delta: float = 0.0
    last_triggered: Optional[str] = None
    
    @property
    def success_rate(self) -> float:
        total = self.success_count + self.failure_count
        if total == 0:
            return 0.5
        return self.success_count / total
        
    @property
    def avg_mood_delta(self) -> float:
        if self.success_count == 0:
            return 0.0
        return self.total_mood_delta / self.success_count
        
    @property
    def value(self) -> float:
        """综合价值分数"""
        return (self.success_rate * 0.6) + (self.avg_mood_delta * 0.4)


@dataclass
class TimePreference:
    """时间段偏好"""
    hour: int
    action_id: str
    occurrences: int = 0
    avg_mood_delta: float = 0.0
    

@dataclass
class UserPreferenceProfile:
    """用户偏好画像"""
    action_preferences: Dict[str, ActionPreference] = field(default_factory=dict)
    time_preferences: Dict[int, Dict[str, TimePreference]] = field(default_factory=lambda: defaultdict(dict))
    mood_patterns: Dict[str, float] = field(default_factory=dict)
    last_updated: str = field(default_factory=lambda: datetime.now().isoformat())
    
    def to_dict(self) -> Dict:
        return {
            "action_preferences": {k: asdict(v) for k, v in self.action_preferences.items()},
            "time_preferences": {str(k): {a: asdict(t) for a, t in v.items()} 
                                  for k, v in self.time_preferences.items()},
            "mood_patterns": self.mood_patterns,
            "last_updated": self.last_updated
        }


class PreferenceLearner:
    """
    用户偏好学习器
    
    使用贝叶斯更新持续学习用户偏好：
    1. 动作效果学习 - 什么动作让用户开心
    2. 时间模式学习 - 什么时间段喜欢什么互动
    3. 情绪关联学习 - 用户情绪与动作的关联
    """
    
    # 贝叶斯先验
    PRIOR_SUCCESS_RATE = 0.5
    PRIOR_VARIANCE = 0.1
    
    def __init__(self, data_dir: Path):
        self.data_dir = data_dir
        self.learned_dir = data_dir / "learned"
        self.learned_dir.mkdir(parents=True, exist_ok=True)
        
        self.preferences_file = self.learned_dir / "user_preferences.json"
        self.profile = self._load_profile()
        
    def _load_profile(self) -> UserPreferenceProfile:
        """加载已有偏好数据"""
        if self.preferences_file.exists():
            try:
                with open(self.preferences_file, "r", encoding="utf-8") as f:
                    data = json.load(f)
                    
                action_prefs = {
                    k: ActionPreference(**v) 
                    for k, v in data.get("action_preferences", {}).items()
                }
                time_prefs = defaultdict(dict)
                for hour_str, prefs in data.get("time_preferences", {}).items():
                    hour = int(hour_str)
                    time_prefs[hour] = {
                        action_id: TimePreference(**v)
                        for action_id, v in prefs.items()
                    }
                    
                return UserPreferenceProfile(
                    action_preferences=action_prefs,
                    time_preferences=time_prefs,
                    mood_patterns=data.get("mood_patterns", {})
                )
            except:
                pass
                
        return UserPreferenceProfile()
        
    def _save_profile(self):
        """保存偏好数据"""
        self.profile.last_updated = datetime.now().isoformat()
        with open(self.preferences_file, "w", encoding="utf-8") as f:
            json.dump(self.profile.to_dict(), f, indent=2, ensure_ascii=False)
            
    def update(
        self,
        action_id: str,
        success: bool,
        mood_delta: float,
        context: Dict[str, Any]
    ):
        """
        贝叶斯更新动作偏好
        
        使用 Beta-Bernoulli 模型：
        P(θ|D) ∝ P(D|θ) * P(θ)
        
        posterior = Beta(α + successes, β + failures)
        """
        
        # 获取或创建动作偏好
        if action_id not in self.profile.action_preferences:
            pref = ActionPreference(action_id=action_id)
            # 贝叶斯先验
            alpha = self.PRIOR_SUCCESS_RATE / self.PRIOR_VARIANCE
            beta = (1 - self.PRIOR_SUCCESS_RATE) / self.PRIOR_VARIANCE
            pref.success_count = alpha - 1
            pref.failure_count = beta - 1
            self.profile.action_preferences[action_id] = pref
        else:
            pref = self.profile.action_preferences[action_id]
            
        # 贝叶斯更新
        if success:
            pref.success_count += 1
            pref.total_mood_delta += mood_delta
        else:
            pref.failure_count += 1
            
        pref.last_triggered = datetime.now().isoformat()
        
        # 更新时间偏好
        hour = datetime.now().hour
        if action_id not in self.profile.time_preferences[hour]:
            self.profile.time_preferences[hour][action_id] = TimePreference(
                hour=hour,
                action_id=action_id
            )
            
        time_pref = self.profile.time_preferences[hour][action_id]
        time_pref.occurrences += 1
        time_pref.avg_mood_delta = (
            (time_pref.avg_mood_delta * (time_pref.occurrences - 1) + mood_delta)
            / time_pref.occurrences
        )
        
        # 更新情绪模式
        user_mood = context.get("user_mood", 0.5)
        mood_key = self._categorize_mood(user_mood)
        if mood_key not in self.profile.mood_patterns:
            self.profile.mood_patterns[mood_key] = 0.0
            
        # 简单移动平均
        self.profile.mood_patterns[mood_key] = (
            self.profile.mood_patterns[mood_key] * 0.9 + mood_delta * 0.1
        )
        
        self._save_profile()
        
    def _categorize_mood(self, mood: float) -> str:
        """将心情值分类"""
        if mood < 0.3:
            return "low"
        elif mood < 0.7:
            return "medium"
        else:
            return "high"
            
    def get_best_action_for_time(self, hour: int) -> Optional[str]:
        """获取某时段最适合的动作"""
        if hour not in self.profile.time_preferences:
            return None
            
        time_prefs = self.profile.time_preferences[hour]
        if not time_prefs:
            return None
            
        # 选择平均心情提升最大的动作
        best_action = max(time_prefs.items(), key=lambda x: x[1].avg_mood_delta)
        return best_action[0]
        
    def get_top_actions(self, count: int = 3) -> List[str]:
        """获取最有价值的动作列表"""
        if not self.profile.action_preferences:
            return []
            
        sorted_actions = sorted(
            self.profile.action_preferences.items(),
            key=lambda x: x[1].value,
            reverse=True
        )
        
        return [action_id for action_id, _ in sorted_actions[:count]]
        
    def predict_success_probability(self, action_id: str) -> float:
        """预测动作成功的概率（贝叶斯后验均值）"""
        if action_id not in self.profile.action_preferences:
            return self.PRIOR_SUCCESS_RATE
            
        pref = self.profile.action_preferences[action_id]
        alpha = pref.success_count + 1
        beta = pref.failure_count + 1
        
        # Beta 分布后验均值
        return alpha / (alpha + beta)