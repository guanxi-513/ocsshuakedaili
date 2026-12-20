"""
魔搭社区（ModelScope）API-Inference 后端
=========================================
免费模型 API（OpenAI 兼容），需要魔搭账号访问令牌：
  1. 注册/登录 https://modelscope.cn
  2. 访问 https://modelscope.cn/my/myaccesstoken 创建访问令牌
  3. 把令牌（ms- 开头）保存到程序目录 modelscope_token.txt，或启动时按提示输入

模型可在程序目录 modelscope_model.txt 中指定（如 Qwen/Qwen3.5-27B、
ZhipuAI/GLM-5.2），默认使用轻量档 Qwen/Qwen3.8-Flash-Next（快、省额度）。
模型越强消耗越快，普通答题用轻量档即可。

注意：魔搭免费接口的可用模型列表会不定期调整，若报
"has no provider supported" 说明默认模型已下架，
可访问 https://modelscope.cn/docs/model-service/API-Inference/intro
查询当前可用模型后写入 modelscope_model.txt。
"""
import os
import re
import sys

_BASE_DIR = os.path.dirname(sys.executable) if getattr(sys, "frozen", False) else os.path.dirname(os.path.abspath(__file__))
TOKEN_FILE = os.path.join(_BASE_DIR, "modelscope_token.txt")
MODEL_FILE = os.path.join(_BASE_DIR, "modelscope_model.txt")

API_URL = "https://api-inference.modelscope.cn/v1/chat/completions"
MODELS_URL = "https://api-inference.modelscope.cn/v1/models"
DEFAULT_MODEL = "Qwen/Qwen3.8-Flash-Next"

CURRENT_TOKEN = None
CURRENT_MODEL = None


def load_token() -> str:
    """加载令牌：环境变量 MODELSCOPE_TOKEN > modelscope_token.txt > 缓存"""
    global CURRENT_TOKEN
    if CURRENT_TOKEN:
        return CURRENT_TOKEN
    token = os.environ.get("MODELSCOPE_TOKEN", "")
    if not token and os.path.exists(TOKEN_FILE):
        try:
            with open(TOKEN_FILE, "r", encoding="utf-8") as f:
                token = f.read().strip()
        except Exception:
            token = ""
    CURRENT_TOKEN = token
    return token


def save_token(token: str):
    """保存令牌到文件并更新缓存"""
    global CURRENT_TOKEN
    CURRENT_TOKEN = token.strip()
    try:
        with open(TOKEN_FILE, "w", encoding="utf-8") as f:
            f.write(CURRENT_TOKEN)
    except Exception as e:
        print(f"[modelscope] 令牌保存失败: {e}", file=sys.stderr, flush=True)


def get_model() -> str:
    """获取当前使用的模型（可由 modelscope_model.txt 覆盖）"""
    global CURRENT_MODEL
    if CURRENT_MODEL:
        return CURRENT_MODEL
    model = ""
    if os.path.exists(MODEL_FILE):
        try:
            with open(MODEL_FILE, "r", encoding="utf-8") as f:
                model = f.read().strip()
        except Exception:
            model = ""
    CURRENT_MODEL = model or DEFAULT_MODEL
    return CURRENT_MODEL


def check_token(timeout: int = 15):
    """验证令牌是否有效，返回 (ok, message)"""
    import requests
    token = load_token()
    if not token:
        return False, "未配置令牌"
    try:
        resp = requests.get(
            MODELS_URL,
            headers={"Authorization": f"Bearer {token}"},
            timeout=timeout,
        )
        if resp.status_code == 200:
            return True, "ok"
        return False, f"HTTP {resp.status_code}: {resp.text[:200]}"
    except Exception as e:
        return False, str(e)


def ask(prompt: str) -> str:
    """调用魔搭 API 获取答案（超时/网络错误自动重试，最多 3 次）"""
    import time
    import requests
    token = load_token()
    if not token:
        raise RuntimeError(
            "未配置魔搭令牌。请访问 https://modelscope.cn/my/myaccesstoken 创建令牌，"
            f"保存到 {TOKEN_FILE} 后重启服务"
        )
    last_err = None
    resp = None
    for attempt in range(3):
        if attempt > 0:
            time.sleep(2)
            print(f"[modelscope] 请求失败（{last_err}），重试 {attempt}", file=sys.stderr, flush=True)
        try:
            resp = requests.post(
                API_URL,
                headers={
                    "Authorization": f"Bearer {token}",
                    "Content-Type": "application/json",
                },
                json={
                    "model": get_model(),
                    "messages": [{"role": "user", "content": prompt}],
                    "stream": False,
                },
                timeout=45,
            )
        except requests.exceptions.Timeout:
            last_err = "服务端 45 秒未返回（多为高峰期排队）"
            continue
        except requests.exceptions.RequestException as e:
            last_err = str(e)[:120]
            continue
        break

    if resp is None:
        raise RuntimeError(
            f"魔搭 API 连续 3 次请求失败: {last_err}。"
            "多为魔搭高峰期限流，可稍后再试或换轻量模型（modelscope_model.txt）"
        )
    if resp.status_code != 200:
        # 把服务端的具体错误带出来（如模型下架 "has no provider supported"）
        try:
            detail = resp.json().get("error", {}).get("message", resp.text[:200])
        except Exception:
            detail = resp.text[:200]
        if "has no provider supported" in detail:
            detail += (
                f"（模型 {get_model()} 已不在魔搭免费接口可用列表，"
                "请换一个模型：在程序目录新建 modelscope_model.txt，"
                "内容写模型名，如 ZhipuAI/GLM-5.2）"
            )
        raise RuntimeError(f"魔搭 API 错误 HTTP {resp.status_code}: {detail}")
    data = resp.json()
    content = data["choices"][0]["message"]["content"] or ""
    # 思考型模型可能把 <think>...</think> 混在 content 里，去掉
    content = re.sub(r"<think>.*?</think>", "", content, flags=re.S).strip()
    return content.strip()
