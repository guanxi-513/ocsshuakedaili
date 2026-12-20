"""
一键打包 exe
============
用法: python build_exe.py
输出: dist/OCSAnswerHelper/ 目录（压缩后即可分发）
需要先安装: pip install pyinstaller
"""
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))

cmd = [
    sys.executable, "-m", "PyInstaller",
    "--noconfirm", "--clean",
    "--onedir", "--console",
    "--name", "OCSAnswerHelper",
    # 打包 playwright 及其 node 驱动（浏览器用系统 Edge，无需 playwright 浏览器二进制）
    "--collect-all", "playwright",
    "--hidden-import", "deepseek_backend",
    "--hidden-import", "doubao_backend",
    os.path.join(HERE, "launcher.py"),
]

print(" ".join(cmd))
subprocess.run(cmd, check=True, cwd=HERE)
print()
print("打包完成 -> dist/OCSAnswerHelper/OCSAnswerHelper.exe")
print("把整个 dist/OCSAnswerHelper 目录压缩成 zip 即可分发")
