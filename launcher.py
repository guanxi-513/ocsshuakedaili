"""
OCS AI 答题助手 - EXE 启动器
=============================
双击运行，引导选择后端、端口、登录，然后启动答题服务。

也支持命令行直接启动（跳过引导）:
  OCSAnswerHelper.exe --mode deepseek --port 8080
  模式: deepseek / ollama / doubao
"""
import os
import sys
import subprocess


def get_base_dir():
    """exe 所在目录（打包后）或脚本所在目录"""
    if getattr(sys, "frozen", False):
        return os.path.dirname(sys.executable)
    return os.path.dirname(os.path.abspath(__file__))


EDGE_PROFILE = os.path.join(get_base_dir(), "edge_profile")


def _find_msedge():
    for p in (
        r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
    ):
        if os.path.exists(p):
            return p
    return "msedge"


def ask_backend():
    print()
    print("=" * 46)
    print("  OCS AI 答题助手")
    print("=" * 46)
    print()
    print("  选择答题后端:")
    print("    1 - DeepSeek 网页版 (需登录, 免费)")
    print("    2 - Ollama 本地模型 (需本机安装 Ollama)")
    print("    3 - 豆包网页版 (需登录, 免费)")
    print("    4 - 魔搭社区 API (免费令牌, 无需浏览器)")
    print()
    while True:
        choice = input("  请输入编号 (1/2/3/4): ").strip()
        if choice == "1":
            return "deepseek"
        if choice == "2":
            return "ollama"
        if choice == "3":
            return "doubao"
        if choice == "4":
            return "modelscope"
        print("  [X] 无效输入，请输入 1、2、3 或 4")


def ask_port():
    port = input("  请输入服务端口 (回车默认 8080, 多开请用不同端口): ").strip()
    if not port:
        port = "8080"
    if not port.isdigit():
        print("  [X] 端口必须是数字, 使用默认 8080")
        port = "8080"
    return port


def has_login_cookie():
    """检查 edge_profile 中是否有有效的登录 Cookie"""
    cookies_path = os.path.join(EDGE_PROFILE, "Default", "Cookies")
    return os.path.exists(cookies_path) and os.path.getsize(cookies_path) > 100


def ensure_login(url, name):
    if has_login_cookie():
        print(f"  [OK] 检测到 {name} 登录状态")
        return
    print()
    print(f"  [!] 未检测到 {name} 登录状态")
    print(f"  即将打开 Edge 浏览器, 请在浏览器中登录 {name}")
    input("  准备好后按回车打开浏览器...")
    subprocess.Popen([_find_msedge(), "--user-data-dir=" + EDGE_PROFILE, "--no-first-run", url])
    print()
    print("  请在浏览器中完成登录, 然后【关闭浏览器窗口】")
    input("  登录完成后回到这里按回车继续...")
    print("  [OK] 登录状态已保存, 正在关闭 Edge 后台进程以释放配置文件...")
    subprocess.run(
        ["taskkill", "/f", "/im", "msedge.exe"],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )


def check_ollama():
    import urllib.request
    try:
        urllib.request.urlopen("http://localhost:11434", timeout=3)
        print("  [OK] Ollama 已运行")
    except Exception:
        print("  [!] Ollama 未运行, 请先从开始菜单启动 Ollama")
        print("      (没有模型的话运行: ollama pull qwen2.5:7b)")


def ensure_modelscope_token():
    """检查/引导配置魔搭访问令牌"""
    import modelscope_backend as ms
    ok, msg = ms.check_token()
    if ok:
        print(f"  [OK] 魔搭令牌有效 (模型: {ms.get_model()})")
        return
    print()
    print("  [!] 需要魔搭社区访问令牌 (免费申请, 每日有免费调用额度)")
    print("      1. 打开 https://modelscope.cn 注册/登录")
    print("      2. 访问 https://modelscope.cn/my/myaccesstoken 创建访问令牌")
    print("      3. 复制 ms- 开头的令牌粘贴到这里")
    print()
    while True:
        token = input("  粘贴令牌 (直接回车跳过): ").strip()
        if not token:
            print("  [!] 未输入令牌, 服务将无法答题 (稍后可把令牌存到 modelscope_token.txt)")
            return
        ms.save_token(token)
        ok, msg = ms.check_token()
        if ok:
            print(f"  [OK] 令牌有效, 已保存到 modelscope_token.txt (模型: {ms.get_model()})")
            return
        print(f"  [X] 令牌无效: {msg}")
        print("      请检查是否复制完整 (ms- 开头)")


def main():
    # 命令行模式: 跳过引导, 参数透传给 app.py
    if "--mode" in sys.argv:
        import app
        app.run_server()
        return

    mode = ask_backend()
    port = ask_port()

    if mode == "deepseek":
        ensure_login("https://chat.deepseek.com", "DeepSeek")
    elif mode == "doubao":
        ensure_login("https://www.doubao.com/chat", "豆包")
    elif mode == "ollama":
        check_ollama()
    elif mode == "modelscope":
        ensure_modelscope_token()

    # 设置参数并启动服务
    sys.argv = [sys.argv[0], "--mode", mode, "--port", port]
    print()
    print(f"  正在启动服务 (后端: {mode}, 端口: {port})...")
    print("  服务启动后可用 Ctrl+C 停止")
    print()
    import app
    app.run_server()


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\n已停止")
