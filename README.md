# MindPet - 端侧 AI 桌面宠物

<p align="center">
  <img src="assets/icon.png" width="120" alt="MindPet Logo">
</p>

<p align="center">
  <b>你的智能桌面宠物伴侣</b>
</p>

<p align="center">
  <a href="#功能特性">功能特性</a> •
  <a href="#快速开始">快速开始</a> •
  <a href="#配置说明">配置说明</a> •
  <a href="#技术架构">技术架构</a> •
  <a href="#开发计划">开发计划</a>
</p>

---

## ✨ 功能特性

- 🤖 **AI 对话** - 支持 DeepSeek / OpenAI / Azure 等多种 API，智能对话陪伴
- 🎙️ **语音交互** - 语音输入，自然对话（开发中）
- 🐱 **桌面宠物** - 可爱的宠物形象，丰富的动作表情
- 🧠 **自学习系统** - 基于 Hermes-Agent 思想，持续学习用户偏好
- 🔒 **隐私优先** - 所有数据本地存储，API Key 仅保存在设备端
- 📱 **跨平台** - Flutter 开发，支持 Android 和 Windows

---

## 🚀 快速开始

### 环境要求

- Flutter 3.16+ 
- Dart 3.0+
- Android SDK 21+ / Windows 10+

### 安装步骤

1. **克隆项目**
```bash
git clone https://github.com/yourusername/mindpet.git
cd mindpet/flutter_frontend
```

2. **安装依赖**
```bash
flutter pub get
```

3. **运行应用**
```bash
# Android
flutter run

# Windows
flutter run -d windows
```

---

## ⚙️ 配置说明

### API 配置

首次启动后，点击右上角的 **设置图标** 进入配置页面。

#### 支持的 API 提供商

| 提供商 | 官网 | 默认模型 |
|--------|------|---------|
| **DeepSeek** | [platform.deepseek.com](https://platform.deepseek.com) | `deepseek-chat` |
| **OpenAI** | [platform.openai.com](https://platform.openai.com) | `gpt-3.5-turbo` |
| **Azure OpenAI** | [Azure Portal](https://portal.azure.com) | `gpt-35-turbo` |
| **自定义** | - | 可配置 |

#### DeepSeek 配置示例

1. 访问 [DeepSeek 开放平台](https://platform.deepseek.com) 注册账号
2. 创建 API Key
3. 在 MindPet 中选择 **DeepSeek** 提供商
4. 粘贴 API Key，点击 **保存配置**
5. 点击 **测试连接** 验证配置

#### OpenAI 配置示例

1. 访问 [OpenAI Platform](https://platform.openai.com)
2. 创建 API Key
3. 在 MindPet 中选择 **OpenAI** 提供商
4. 粘贴 API Key，保存配置

### 自定义 API（兼容 OpenAI 格式）

如果你的 API 兼容 OpenAI 格式，选择 **自定义** 提供商：

- **Base URL**: `https://your-api-endpoint.com/v1`
- **模型**: `your-model-name`

---

## 🏗️ 技术架构

### 系统架构

```
┌─────────────────────────────────────────┐
│           Flutter 应用层                 │
│  ┌─────────┐ ┌─────────┐ ┌───────────┐ │
│  │ 宠物 UI │ │ AI 对话 │ │ 自学习    │ │
│  └────┬────┘ └────┬────┘ └─────┬─────┘ │
│       └───────────┴────────────┘       │
│                   │                    │
│  ┌────────────────┴─────────────────┐  │
│  │  服务层                           │  │
│  │  ┌──────────┐ ┌───────────────┐  │  │
│  │  │ AI 服务  │ │ 本地存储      │  │  │
│  │  │ (HTTP)   │ │ (SQLite)      │  │  │
│  │  └──────────┘ └───────────────┘  │  │
│  └──────────────────────────────────┘  │
└─────────────────────────────────────────┘
                   │
                   ▼
          ┌────────────────┐
          │  DeepSeek API  │
          │  OpenAI API    │
          └────────────────┘
```

### 核心模块

| 模块 | 技术 | 说明 |
|------|------|------|
| **状态管理** | flutter_bloc | 业务逻辑与 UI 分离 |
| **AI 服务** | http | REST API 调用，支持流式响应 |
| **本地存储** | sqflite | SQLite 数据库，存储交互历史 |
| **自学习** | Dart | 贝叶斯偏好学习 + Q-Learning |
| **配置管理** | shared_preferences | API Key 本地加密存储 |

### 自学习系统（借鉴 Hermes-Agent）

```
用户交互 → 行为轨迹记录 → 偏好学习（贝叶斯）→ Q-Learning 优化 → 影响下次决策
```

**学习维度**:
- 动作偏好 - 用户喜欢什么互动
- 时间模式 - 什么时间段喜欢什么
- 情绪关联 - 用户情绪与动作的关系

---

## 📁 项目结构

```
MindPet/
├── flutter_frontend/          # Flutter 应用
│   ├── lib/
│   │   ├── ai/               # AI 服务
│   │   │   └── gemma_engine.dart
│   │   ├── audio/            # 语音识别（预留）
│   │   ├── bloc/             # 状态管理
│   │   ├── learning/         # 自学习算法
│   │   │   ├── behavior_tracker.dart
│   │   │   ├── preference_learner.dart
│   │   │   ├── action_optimizer.dart
│   │   │   └── decision_engine.dart
│   │   ├── models/           # 数据模型
│   │   ├── screens/          # 页面
│   │   ├── services/         # 服务层
│   │   │   ├── ai_service.dart
│   │   │   ├── api_config.dart
│   │   │   └── storage_service.dart
│   │   └── widgets/          # 组件
│   ├── assets/               # 资源文件
│   └── pubspec.yaml
│
├── core/                     # Python 核心（可选）
│   ├── behavior_trajectory.py
│   ├── preference_learner.py
│   ├── action_optimizer.py
│   └── decision_engine.py
│
├── scripts/                  # 工具脚本
│   └── setup_local_model.py
│
├── plan.md                   # 设计方案
└── README.md                 # 本文档
```

---

## 🗺️ 开发计划

### 当前版本 (MVP)

- ✅ 基础宠物系统（状态、动作）
- ✅ 自学习系统（轨迹、偏好、Q-Learning）
- ✅ DeepSeek / OpenAI API 支持
- ✅ API 配置管理
- ✅ 文本对话交互

### 下一阶段

- 🚧 语音识别（speech_to_text）
- 🚧 语音合成（TTS）
- 🚧 自定义宠物形象
- 🚧 动画编辑器

### 未来规划

- 多宠物支持
- 社交分享
- 云端备份（可选）
- 本地端侧模型（Gemma 等）

---

## 🤝 贡献指南

欢迎提交 Issue 和 PR！

### 提交规范

- 使用 [Conventional Commits](https://www.conventionalcommits.org/)
- 代码遵循 [Effective Dart](https://dart.dev/guides/language/effective-dart)
- 提交前运行 `flutter analyze` 和 `flutter test`

---

## 📄 许可证

MIT License - 详见 [LICENSE](LICENSE) 文件

---

## 🙏 致谢

- [Hermes-Agent](https://github.com/hermes-agent) - 自学习系统架构灵感
- [Flutter](https://flutter.dev) - 跨平台 UI 框架
- [DeepSeek](https://deepseek.com) - AI 能力支持

---

<p align="center">
  Made with ❤️ by MindPet Team
</p>
