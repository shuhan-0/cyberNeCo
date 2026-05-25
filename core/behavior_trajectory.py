"""
BehaviorTrajectory -- 宠物行为轨迹记录器

灵感来自 hermes-agent/trajectory.py：
- 记录宠物与用户的所有交互
- 保存成功/失败的动作执行结果
- 用于后续模式挖掘和学习

不同于 Hermes 的通用轨迹，我们专注于：
- 用户情绪变化
- 动作执行效果
- 时间上下文
"""

import json
import uuid
from dataclasses import dataclass, asdict
from datetime import datetime
from pathlib import Path
from typing import List, Optional, Dict, Any
from collections import deque


@dataclass
class InteractionEvent:
    """单次交互事件"""
    event_id: str
    timestamp: str
    trigger: str                    # user_click, time_based, emotion_change
    
    # 上下文
    context: Dict[str, Any]         # pet_mood, user_mood, time_of_day, etc.
    
    # 动作决策
    action_decided: str             # 决定执行的动作
    action_params: Dict[str, Any]   # 动作参数
    
    # 执行结果
    execution_success: bool
    frames_played: List[str]        # 实际播放的帧
    duration_ms: int
    
    # 用户反馈
    user_feedback: Optional[str]    # positive, negative, neutral
    mood_delta: float               # 执行后心情变化


class BehaviorTrajectory:
    """
    行为轨迹管理器
    
    负责：
    1. 记录所有交互事件
    2. 定期写入磁盘（避免丢失）
    3. 提供轨迹查询接口
    """
    
    def __init__(self, data_dir: Path):
        self.data_dir = data_dir
        self.trajectories_dir = data_dir / "trajectories"
        self.trajectories_dir.mkdir(parents=True, exist_ok=True)
        
        self.interactions_file = self.trajectories_dir / "interactions.jsonl"
        self.failed_file = self.trajectories_dir / "failed_actions.jsonl"
        
        # 内存缓冲（避免频繁写磁盘）
        self._buffer = deque(maxlen=50)
        self._failed_buffer = deque(maxlen=20)
        
        # 统计信息
        self.total_interactions = 0
        self.successful_actions = 0
        
    def record(
        self,
        trigger: str,
        context: Dict[str, Any],
        action_decided: str,
        action_params: Dict[str, Any],
        execution_success: bool,
        frames_played: List[str],
        duration_ms: int,
        user_feedback: Optional[str] = None,
        mood_delta: float = 0.0
    ):
        """记录一次交互事件"""
        
        event = InteractionEvent(
            event_id=str(uuid.uuid4())[:8],
            timestamp=datetime.now().isoformat(),
            trigger=trigger,
            context=context,
            action_decided=action_decided,
            action_params=action_params,
            execution_success=execution_success,
            frames_played=frames_played,
            duration_ms=duration_ms,
            user_feedback=user_feedback,
            mood_delta=mood_delta
        )
        
        self._buffer.append(event)
        self.total_interactions += 1
        
        if execution_success:
            self.successful_actions += 1
            
        # 定期写入磁盘
        if len(self._buffer) >= 10:
            self._flush_buffer()
            
    def record_failed(
        self,
        context: Dict[str, Any],
        action_decided: str,
        error: str
    ):
        """记录一次失败的动作尝试"""
        
        failed_entry = {
            "event_id": str(uuid.uuid4())[:8],
            "timestamp": datetime.now().isoformat(),
            "context": context,
            "action_attempted": action_decided,
            "error": error
        }
        
        self._failed_buffer.append(failed_entry)
        
        if len(self._failed_buffer) >= 5:
            self._flush_failed()
            
    def _flush_buffer(self):
        """将缓冲写入磁盘"""
        with open(self.interactions_file, "a", encoding="utf-8") as f:
            for event in self._buffer:
                f.write(json.dumps(asdict(event), ensure_ascii=False) + "\n")
        self._buffer.clear()
        
    def _flush_failed(self):
        """写入失败记录"""
        with open(self.failed_file, "a", encoding="utf-8") as f:
            for entry in self._failed_buffer:
                f.write(json.dumps(entry, ensure_ascii=False) + "\n")
        self._failed_buffer.clear()
        
    def get_recent_interactions(self, count: int = 50) -> List[InteractionEvent]:
        """获取最近 N 次交互"""
        events = []
        
        if self.interactions_file.exists():
            with open(self.interactions_file, "r", encoding="utf-8") as f:
                lines = f.readlines()
                
            for line in lines[-count:]:
                try:
                    data = json.loads(line)
                    events.append(InteractionEvent(**data))
                except:
                    continue
                    
        # 加上内存缓冲
        for event in list(self._buffer)[-count:]:
            if event not in events:
                events.append(event)
                
        return events[-count:]
        
    def get_success_rate(self) -> float:
        """计算动作成功率"""
        if self.total_interactions == 0:
            return 0.0
        return self.successful_actions / self.total_interactions
        
    def shutdown(self):
        """关闭时确保数据写入"""
        self._flush_buffer()
        self._flush_failed()