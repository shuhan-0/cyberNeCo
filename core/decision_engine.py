"""
DecisionEngine -- 宠物决策引擎

整合所有学习组件的统一决策入口：
1. 行为轨迹记录
2. 用户偏好学习
3. 动作价值优化

设计理念：
- 规则系统提供基础行为
- 学习型组件提供个性化适应
- 两者结合实现自学习和自优化
"""

from datetime import datetime
from pathlib import Path
from typing import Dict, List, Optional, Tuple, Any

from behavior_trajectory import BehaviorTrajectory, InteractionEvent
from preference_learner import PreferenceLearner
from action_optimizer import ActionOptimizer


class DecisionEngine:
    """
    宠物决策引擎
    
    工作流程：
    1. 接收上下文（宠物状态、用户状态、时间等）
    2. 生成候选动作列表
    3. 使用偏好学习器过滤和排序
    4. 使用 Q-Learning 选择最终动作
    5. 记录执行结果供后续学习
    """
    
    # 所有可用动作
    ALL_ACTIONS = [
        "idle", "happy", "sad", "play", "sleep",
        "eat", "comfort", "excited", "walk", "sit"
    ]
    
    def __init__(self, data_dir: Path):
        self.data_dir = data_dir
        
        # 初始化学习组件
        self.trajectory = BehaviorTrajectory(data_dir)
        self.preference_learner = PreferenceLearner(data_dir)
        self.optimizer = ActionOptimizer(data_dir)
        
        # 规则系统（基础行为）
        self._init_rule_system()
        
    def _init_rule_system(self):
        """初始化规则系统"""
        self.rules = [
            # 时间规则
            ("evening_relax", lambda ctx: ctx.get("hour", 12) >= 18, "idle"),
            ("morning_energy", lambda ctx: 6 <= ctx.get("hour", 12) < 10, "happy"),
            
            # 能量规则
            ("low_energy", lambda ctx: ctx.get("pet_energy", 1.0) < 0.2, "sleep"),
            ("hungry", lambda ctx: ctx.get("pet_hunger", 0) > 0.7, "eat"),
            
            # 情绪规则
            ("user_sad", lambda ctx: ctx.get("user_mood", 0.5) < 0.3, "comfort"),
            ("user_happy", lambda ctx: ctx.get("user_mood", 0.5) > 0.7, "excited"),
        ]
        
    def _get_time_of_day(self, hour: int) -> str:
        """获取时间段"""
        if 6 <= hour < 12:
            return "morning"
        elif 12 <= hour < 18:
            return "afternoon"
        elif 18 <= hour < 22:
            return "evening"
        else:
            return "night"
            
    def decide(
        self,
        context: Dict[str, Any],
        force_action: Optional[str] = None
    ) -> Tuple[str, Dict[str, Any], bool]:
        """
        决策主入口
        
        Args:
            context: 包含 pet_mood, pet_energy, pet_hunger, user_mood, hour 等
            force_action: 强制执行的动作（用于用户直接触发）
            
        Returns:
            (action_id, action_params, is_exploration)
        """
        hour = context.get("hour", datetime.now().hour)
        time_of_day = self._get_time_of_day(hour)
        user_mood = context.get("user_mood", 0.5)
        
        # 1. 检查规则系统（最高优先级）
        if not force_action:
            for rule_name, condition, action in self.rules:
                if condition(context):
                    return action, {"triggered_rule": rule_name}, False
                    
        # 2. 构建候选动作列表
        if force_action:
            candidates = [force_action]
        else:
            # 学习组件提供的优先动作
            learned_actions = self.preference_learner.get_top_actions(5)
            time_best = self.preference_learner.get_best_action_for_time(hour)
            
            candidates = list(set(learned_actions + [time_best, "idle"]))
            candidates = [a for a in candidates if a]
            
        # 3. Q-Learning 选择
        action, is_exploration = self.optimizer.select_action(
            user_mood=user_mood,
            time_of_day=time_of_day,
            available_actions=candidates if candidates else self.ALL_ACTIONS
        )
        
        return action, {"is_exploration": is_exploration}, is_exploration
        
    def report_result(
        self,
        context: Dict[str, Any],
        action: str,
        action_params: Dict[str, Any],
        success: bool,
        frames: List[str],
        duration_ms: int,
        mood_delta: float
    ):
        """
        报告动作执行结果
        
        用于学习系统的更新：
        1. 记录轨迹
        2. 更新用户偏好
        3. 更新 Q 值
        """
        
        hour = context.get("hour", datetime.now().hour)
        user_mood = context.get("user_mood", 0.5)
        
        # 1. 记录轨迹
        self.trajectory.record(
            trigger=action_params.get("triggered_rule", "decision"),
            context=context,
            action_decided=action,
            action_params=action_params,
            execution_success=success,
            frames_played=frames,
            duration_ms=duration_ms,
            user_feedback=None,  # 可以从 UI 获取
            mood_delta=mood_delta
        )
        
        # 2. 更新用户偏好
        self.preference_learner.update(
            action_id=action,
            success=success,
            mood_delta=mood_delta,
            context=context
        )
        
        # 3. 更新 Q 值
        next_mood = max(0.0, min(1.0, user_mood + mood_delta))
        self.optimizer.update(
            user_mood=user_mood,
            time_of_day=self._get_time_of_day(hour),
            action=action,
            reward=mood_delta,
            next_mood=next_mood
        )
        
    def shutdown(self):
        """关闭时保存所有数据"""
        self.trajectory.shutdown()
        self.optimizer._save_q_table()
        
    def get_stats(self) -> Dict[str, Any]:
        """获取学习统计信息"""
        return {
            "total_interactions": self.trajectory.total_interactions,
            "success_rate": self.trajectory.get_success_rate(),
            "top_actions": self.preference_learner.get_top_actions(3),
            "exploration_rate": self.optimizer.exploration_rate,
            "episode_count": self.optimizer.episode_count
        }