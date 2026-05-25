#!/usr/bin/env python3
"""
MindPet 端侧模型配置脚本
基于 hermes-agent 的设计理念：本地优先、插件化

功能：
1. 自动检测系统环境
2. 下载 GGUF 模型
3. 编译 llama.cpp
4. 配置本地推理服务
5. 验证安装
"""

import os
import sys
import subprocess
import platform
import json
from pathlib import Path
from dataclasses import dataclass
from typing import Optional, List


@dataclass
class ModelConfig:
    id: str
    name: str
    size: str
    min_ram: str
    url: str
    filename: str


SUPPORTED_MODELS = {
    "gemma_2b_q4": ModelConfig(
        id="gemma_2b_q4",
        name="Gemma 2B Q4 (轻量)",
        size="~1.5GB",
        min_ram="4GB",
        url="https://huggingface.co/google/gemma-2b-it-q4_K_M.gguf",
        filename="gemma-2b-it-q4_K_M.gguf"
    ),
    "gemma_4b_q4": ModelConfig(
        id="gemma_4b_q4", 
        name="Gemma 4B Q4 (推荐)",
        size="~3.5GB",
        min_ram="8GB",
        url="https://huggingface.co/google/gemma-4b-it-q4_K_M.gguf",
        filename="gemma-4b-it-q4_K_M.gguf"
    ),
    "llama_3b_q4": ModelConfig(
        id="llama_3b_q4",
        name="Llama 3B Q4 (备用)",
        size="~2GB",
        min_ram="6GB", 
        url="https://huggingface.co/TheBloke/Llama-3-8B-Instruct-GGUF/llama-3-8b-instruct-q4_K_M.gguf",
        filename="llama-3-8b-instruct-q4_K_M.gguf"
    )
}


class MindPetModelSetup:
    """MindPet 端侧模型配置器"""
    
    def __init__(self, base_dir: Optional[Path] = None):
        self.base_dir = base_dir or Path.home() / ".mindpet"
        self.model_dir = self.base_dir / "models"
        self.log_dir = self.base_dir / "logs"
        
    def run(self):
        """主流程"""
        print("=" * 60)
        print("MindPet 端侧模型配置向导")
        print("=" * 60)
        
        # 1. 检查系统
        self.check_environment()
        
        # 2. 选择模型
        model_config = self.select_model()
        
        # 3. 下载模型
        self.download_model(model_config)
        
        # 4. 配置推理引擎
        self.setup_inference_engine()
        
        # 5. 验证
        self.verify_installation(model_config)
        
        # 6. 生成配置
        self.generate_config(model_config)
        
    def check_environment(self):
        """检查系统环境"""
        print("\n[1/6] 检查系统环境...")
        
        import psutil
        
        system = platform.system()
        arch = platform.machine()
        ram = psutil.virtual_memory()
        
        print(f"  操作系统: {system} {arch}")
        print(f"  Python 版本: {sys.version}")
        print(f"  可用内存: {ram.total / (1024**3):.1f} GB")
        print(f"  配置目录: {self.base_dir}")
        
        # 检查网络
        try:
            import urllib.request
            urllib.request.urlopen("https://huggingface.co", timeout=5)
            print("  网络状态: ✓ 可连接 HuggingFace")
        except:
            print("  网络状态: ✗ 无法连接 HuggingFace（需要代理）")
            
    def select_model(self) -> ModelConfig:
        """选择模型"""
        print("\n[2/6] 选择模型...")
        
        for i, (key, config) in enumerate(SUPPORTED_MODELS.items(), 1):
            print(f"  {i}. {config.name}")
            print(f"     大小: {config.size}, 需要内存: {config.min_ram}")
            
        while True:
            try:
                choice = int(input("\n请选择模型 (1-3): ").strip())
                if 1 <= choice <= len(SUPPORTED_MODELS):
                    return list(SUPPORTED_MODELS.values())[choice - 1]
            except ValueError:
                pass
            print("无效选择，请重试")
            
    def download_model(self, config: ModelConfig):
        """下载模型"""
        print(f"\n[3/6] 下载模型: {config.name}...")
        
        target_dir = self.model_dir / config.id
        target_dir.mkdir(parents=True, exist_ok=True)
        target_file = target_dir / config.filename
        
        if target_file.exists():
            print(f"  模型已存在: {target_file}")
            return
            
        print(f"  下载地址: {config.url}")
        print(f"  保存位置: {target_file}")
        
        # 使用 huggingface-cli 或 wget/curl
        try:
            subprocess.run([
                "huggingface-cli", "download",
                "--repo-type", "model",
                config.url,
                "--local-dir", str(target_dir),
                "--local-dir-use-symlinks", "False"
            ], check=True)
            print("  ✓ 下载完成")
        except FileNotFoundError:
            print("  提示: 请先安装 huggingface-cli: pip install huggingface-hub")
            print(f"  或手动下载模型到: {target_dir}")
            
    def setup_inference_engine(self):
        """配置推理引擎"""
        print("\n[4/6] 配置推理引擎...")
        
        system = platform.system()
        
        if system == "Windows":
            print("  安装 onnxruntime...")
            subprocess.run([sys.executable, "-m", "pip", "install", 
                          "onnxruntime", "-q"], check=True)
        else:
            print("  编译 llama.cpp...")
            self.build_llama_cpp()
            
        print("  ✓ 推理引擎配置完成")
        
    def build_llama_cpp(self):
        """编译 llama.cpp"""
        llama_cpp_dir = self.base_dir / "llama.cpp"
        
        if not llama_cpp_dir.exists():
            print("  克隆 llama.cpp...")
            subprocess.run([
                "git", "clone", "https://github.com/ggerganov/llama.cpp.git",
                str(llama_cpp_dir)
            ], check=True)
            
        build_dir = llama_cpp_dir / "build"
        build_dir.mkdir(exist_ok=True)
        
        print("  编译中 (需要几分钟)...")
        os.chdir(build_dir)
        subprocess.run(["cmake", ".."], check=True, capture_output=True)
        subprocess.run(["cmake", "--build", ".", "--config", "Release", "-j4"],
                      check=True, capture_output=True)
        
    def verify_installation(self, config: ModelConfig):
        """验证安装"""
        print("\n[5/6] 验证安装...")
        
        model_path = self.model_dir / config.id / config.filename
        
        if not model_path.exists():
            print(f"  ✗ 模型文件不存在: {model_path}")
            return
            
        print(f"  ✓ 模型文件存在: {model_path}")
        print(f"  ✓ 文件大小: {model_path.stat().st_size / (1024**3):.2f} GB")
        
    def generate_config(self, config: ModelConfig):
        """生成配置文件"""
        print("\n[6/6] 生成配置...")
        
        config_data = {
            "model": {
                "type": config.id,
                "path": str(self.model_dir / config.id / config.filename),
                "backend": "llama.cpp" if platform.system() != "Windows" else "onnx",
                "n_ctx": 2048,
                "n_threads": 4
            },
            "pet": {
                "default_name": "Mimi",
                "default_type": "cat"
            }
        }
        
        config_file = self.base_dir / "config.json"
        with open(config_file, "w") as f:
            json.dump(config_data, f, indent=2)
            
        print(f"  ✓ 配置文件: {config_file}")
        print("\n" + "=" * 60)
        print("✓ 配置完成！")
        print("=" * 60)
        print(f"\n下一步: 运行 flutter run 启动 MindPet")


if __name__ == "__main__":
    setup = MindPetModelSetup()
    setup.run()