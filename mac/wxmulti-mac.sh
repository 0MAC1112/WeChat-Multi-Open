#!/bin/bash
# 微信多开器 macOS 命令行/脚本版
# 作者：博音琴行 · 0mac.cn
# 用法：
#   wxmulti-mac.sh -n 3 --kill   先退出当前微信，再同时启动 3 个
#   wxmulti-mac.sh -n 2          直接启动 2 个（要求微信当前未运行）
#   wxmulti-mac.sh --status      查看当前微信进程数
#   wxmulti-mac.sh --find        打印微信 App 路径
set -u

COUNT=2
KILL=0
MODE="run"

while [ $# -gt 0 ]; do
  case "$1" in
    -n|--count)
      COUNT="${2:-2}"
      shift 2 2>/dev/null || shift
      ;;
    --kill)
      KILL=1
      shift
      ;;
    --status)
      MODE="status"
      shift
      ;;
    --find)
      MODE="find"
      shift
      ;;
    -h|--help)
      echo "用法: wxmulti-mac.sh [-n 份数] [--kill] [--status] [--find]"
      exit 0
      ;;
    *)
      shift
      ;;
  esac
done

find_wechat() {
  for p in "/Applications/WeChat.app" "$HOME/Applications/WeChat.app" "/Applications/Weixin.app" "$HOME/Applications/Weixin.app"; do
    if [ -d "$p" ]; then
      printf '%s' "$p"
      return 0
    fi
  done
  local found
  found="$(mdfind "kMDItemCFBundleIdentifier == 'com.tencent.xinWeChat'" 2>/dev/null | head -n 1)"
  if [ -n "$found" ] && [ -d "$found" ]; then
    printf '%s' "$found"
    return 0
  fi
  return 1
}

count_procs() {
  local c
  c="$(pgrep -x WeChat 2>/dev/null | wc -l | tr -d ' ')"
  if [ "${c:-0}" = "0" ]; then
    c="$(pgrep -x Weixin 2>/dev/null | wc -l | tr -d ' ')"
  fi
  echo "${c:-0}"
}

APP="$(find_wechat || true)"

if [ "$MODE" = "find" ]; then
  if [ -n "$APP" ]; then echo "$APP"; else echo "NOT_FOUND"; exit 1; fi
  exit 0
fi

if [ "$MODE" = "status" ]; then
  echo "WeChat 进程数: $(count_procs)"
  if [ -n "$APP" ]; then echo "微信路径: $APP"; else echo "微信路径: 未找到"; fi
  exit 0
fi

if [ -z "$APP" ]; then
  echo "没有找到微信（WeChat.app），请先安装微信 for Mac。" >&2
  exit 2
fi

case "$COUNT" in
  ''|*[!0-9]*) COUNT=2 ;;
esac
if [ "$COUNT" -lt 1 ]; then COUNT=1; fi
if [ "$COUNT" -gt 10 ]; then COUNT=10; fi

RUNNING="$(count_procs)"
if [ "$RUNNING" -gt 0 ]; then
  if [ "$KILL" = "1" ]; then
    osascript -e 'tell application "WeChat" to quit' >/dev/null 2>&1 || true
    sleep 2
    if [ "$(count_procs)" -gt 0 ]; then
      pkill -x WeChat >/dev/null 2>&1 || true
      pkill -x Weixin >/dev/null 2>&1 || true
      sleep 1
    fi
    echo "已退出当前微信"
  else
    echo "微信正在运行（$RUNNING 个进程），请先完全退出微信，或加上 --kill。" >&2
    exit 3
  fi
fi

echo "正在同时启动 $COUNT 个微信：$APP"
i=1
while [ "$i" -le "$COUNT" ]; do
  open -n "$APP" >/dev/null 2>&1 || true
  i=$((i + 1))
done

sleep 3
RUNNING="$(count_procs)"
echo "已发出 $COUNT 个启动请求，当前 WeChat 进程数：$RUNNING"
if [ "$RUNNING" -ge "$COUNT" ]; then
  echo "多开成功"
  exit 0
else
  echo "进程数不足：请确认微信已完全退出，或稍等几秒后查看 Dock 中的微信窗口。"
  exit 4
fi
