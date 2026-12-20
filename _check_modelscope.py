"""检查/保存魔搭令牌
用法:
  python _check_modelscope.py            -> 输出 ok / need_token
  python _check_modelscope.py ms-xxxx    -> 保存令牌并校验, 输出 ok / invalid
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import modelscope_backend as ms

if len(sys.argv) > 1 and sys.argv[1].strip():
    ms.save_token(sys.argv[1])
    ok, msg = ms.check_token()
    print('ok' if ok else 'invalid')
    sys.exit(0)

ok, msg = ms.check_token()
print('ok' if ok else 'need_token')
