#!/bin/bash
# -*- coding: utf-8 -*-
# 微信多开器 macOS 版（图形界面 / 命令行 / 脚本通用）
# 作者：博音琴行 · 0mac.cn
# 项目：https://github.com/0MAC1112/WeChat-Multi-Open
#
# 原理：微信 4.x for Mac（4.0.5 起）不再能用 open -n / 直接再跑主程序的方式多开，
#      它的单实例限制是按 App 的 Bundle ID 生效的。
#      本工具会复制出多份微信副本（WeChat2.app、WeChat3.app ...），把每个副本的
#      Bundle ID 改成独立的值（com.tencent.xinWeChat2 ...）并重新签名。
#      每个副本就是互相独立的微信实例，逐个启动即可同时登录多个账号。
#
# 用法：
#   wxmulti-mac.sh                 直接多开 2 个（已达目标则跳过）
#   wxmulti-mac.sh -n 3            总共启动 3 个（1 个主微信 + 2 个副本）
#   wxmulti-mac.sh -n 3 --kill     先退出全部微信实例，再重新启动 3 个
#   wxmulti-mac.sh --status        查看当前微信路径 / 副本 / 运行状态
#   wxmulti-mac.sh --find          只打印微信 App 路径
#   wxmulti-mac.sh --clean         退出并删除所有微信副本
#   wxmulti-mac.sh --gui           图形界面模式（弹窗）
#   wxmulti-mac.sh -v              打印版本

export PATH="/usr/bin:/bin:/usr/sbin:/sbin:$PATH"

APP_NAME="微信多开器"
VERSION="1.0.0"
CLONE_DIR="${WXMULTI_CLONE_DIR:-$HOME/Applications}"   # 副本存放目录（用户级，无需管理员密码）
CLONE_PREFIX="WeChat"                                    # WeChat2.app ~ WeChat10.app
MAX_COUNT=10
DEFAULT_COUNT=2

APP=""      # 主微信 App 路径
EXEC=""     # 主程序可执行文件名（WeChat / Weixin）

log() {
  printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$*"
}

usage() {
  cat <<EOF
$APP_NAME macOS v$VERSION  —  微信 4.x for Mac 多开工具

用法：
  $0 [-n 份数] [--kill]     多开到指定份数（默认 $DEFAULT_COUNT，范围 1-$MAX_COUNT）
  $0 --status               查看当前微信实例/副本状态
  $0 --find                 打印微信 App 路径
  $0 --clean                退出并删除所有微信副本
  $0 --gui                  图形界面模式
  $0 -v                     查看版本

参数：
  -n, --count N   总共运行 N 个微信实例（含主微信），默认 2
  --kill          启动前先退出全部微信实例（主微信 + 副本）
  --clean         退出所有实例，并删除 $CLONE_DIR 下的所有微信副本
  --gui           弹窗界面（应用图标/图形界面版使用）
EOF
}

# ---------------------------------------------------------------- 查找微信

find_wechat() {
  local p candidate
  if [ -n "${WXMULTI_APP:-}" ] && [ -d "${WXMULTI_APP}" ]; then
    printf '%s\n' "${WXMULTI_APP%/}"
    return 0
  fi

  for p in "/Applications/WeChat.app" "/Applications/微信.app" "/Applications/Weixin.app" \
           "$HOME/Applications/WeChat.app" "$HOME/Applications/微信.app" "$HOME/Applications/Weixin.app"; do
    if [ -d "$p/Contents/MacOS" ]; then
      printf '%s\n' "$p"
      return 0
    fi
  done

  # Spotlight 按微信 Bundle ID 查找（只认主微信，不会命中本工具创建的副本）
  candidate="$(mdfind "kMDItemCFBundleIdentifier == 'com.tencent.xinWeChat'" 2>/dev/null | while IFS= read -r p; do
    if [ -d "$p/Contents/MacOS" ]; then printf '%s\n' "$p"; break; fi
  done)"
  if [ -n "$candidate" ]; then
    printf '%s\n' "$candidate"
    return 0
  fi

  # 最后用 LaunchServices 按 Bundle ID 查询
  candidate="$(osascript -e 'POSIX path of (path to application id "com.tencent.xinWeChat")' 2>/dev/null | tr -d '\r')"
  if [ -n "$candidate" ] && [ -d "$candidate/Contents/MacOS" ]; then
    printf '%s\n' "${candidate%/}"
    return 0
  fi
  return 1
}

plist_get() { # $1=app路径 $2=键名
  /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist" 2>/dev/null | tr -d '\r'
}

detect_exec() { # 输出该 App 的主程序可执行文件名
  local app="$1" e=""
  e="$(plist_get "$app" CFBundleExecutable)"
  if [ -n "$e" ] && [ -x "$app/Contents/MacOS/$e" ]; then
    printf '%s' "$e"
    return 0
  fi
  if [ -x "$app/Contents/MacOS/WeChat" ]; then
    printf 'WeChat'
  elif [ -x "$app/Contents/MacOS/Weixin" ]; then
    printf 'Weixin'
  fi
}

# ---------------------------------------------------------------- 进程统计

# 输出某个 App 正在运行的实例 PID（每行一个）
app_pids() {
  local app="$1" e exe
  [ -d "$app" ] || return 0
  e="$(detect_exec "$app")"
  [ -n "$e" ] || return 0
  exe="$app/Contents/MacOS/$e"
  ps -axww -o pid=,command= 2>/dev/null | awk -v e="$exe" '
    {
      pid = $1
      sub(/^[ \t]*[0-9]+[ \t]+/, "", $0)
      # 只认 argv[0] 就是该 App 主程序可执行文件的进程，避免误匹配命令行里
      # 只是“提到”了这个路径的其他进程（例如脚本自身、awk、编辑器等）
      if (index($0, e) == 1) {
        rest = substr($0, length(e) + 1, 1)
        if (rest == "" || rest == " ") print pid
      }
    }'
}

count_app() {
  local n
  n="$(app_pids "$1" | wc -l | tr -d ' ')"
  printf '%s' "${n:-0}"
}

clone_path() { # $1 = 实例序号（2..10）
  printf '%s/%s%s.app' "$CLONE_DIR" "$CLONE_PREFIX" "$1"
}

total_running() {
  local n k p
  n="$(count_app "$APP")"
  k=2
  while [ "$k" -le "$MAX_COUNT" ]; do
    p="$(clone_path "$k")"
    if [ -d "$p" ]; then
      n=$((n + $(count_app "$p")))
    fi
    k=$((k + 1))
  done
  printf '%s' "$n"
}

# 依次输出：主微信 + 已存在的副本
collect_apps() {
  local k p
  printf '%s\n' "$APP"
  k=2
  while [ "$k" -le "$MAX_COUNT" ]; do
    p="$(clone_path "$k")"
    if [ -d "$p" ]; then printf '%s\n' "$p"; fi
    k=$((k + 1))
  done
}

print_status() {
  local mainc k p c
  mainc="$(count_app "$APP")"
  printf '  主微信 %s：%s\n' "$APP" "$([ "$mainc" -gt 0 ] && echo "运行中（$mainc）" || echo "未运行")"
  k=2
  while [ "$k" -le "$MAX_COUNT" ]; do
    p="$(clone_path "$k")"
    if [ -d "$p" ]; then
      c="$(count_app "$p")"
      printf '  副本 %s%s.app：%s\n' "$CLONE_PREFIX" "$k" "$([ "$c" -gt 0 ] && echo "运行中（$c）" || echo "未运行")"
    fi
    k=$((k + 1))
  done
  printf '  合计运行：%s 个\n' "$(total_running)"
}

# ---------------------------------------------------------------- 副本管理

# 确保第 k 个副本存在、Bundle ID 独立、已重签名，且与原版微信版本一致
ensure_clone() {
  local k="$1" dest src_ver dest_ver dest_bid plist
  dest="$(clone_path "$k")"
  src_ver="$(plist_get "$APP" CFBundleShortVersionString)|$(plist_get "$APP" CFBundleVersion)"
  dest_ver="$(plist_get "$dest" CFBundleShortVersionString)|$(plist_get "$dest" CFBundleVersion)"
  dest_bid="$(plist_get "$dest" CFBundleIdentifier)"

  if [ -d "$dest" ] && [ "$dest_ver" = "$src_ver" ] && [ "$dest_bid" = "com.tencent.xinWeChat$k" ] \
     && [ -n "$(detect_exec "$dest")" ]; then
    return 0
  fi

  log "准备微信副本 ${CLONE_PREFIX}${k}.app（首次创建或微信升级后会自动重建，请稍候）..."
  mkdir -p "$CLONE_DIR" || return 1
  rm -rf "$dest"
  # APFS 上 cp -R -c 是写时克隆，瞬间完成且几乎不占额外磁盘；其他文件系统退回普通复制
  if ! { cp -R -c "$APP" "$dest" 2>/dev/null || cp -R "$APP" "$dest"; }; then
    log "复制微信失败：$dest"
    rm -rf "$dest"
    return 1
  fi

  plist="$dest/Contents/Info.plist"
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier com.tencent.xinWeChat$k" "$plist" >/dev/null 2>&1 \
    || /usr/libexec/PlistBuddy -c "Add :CFBundleIdentifier string com.tencent.xinWeChat$k" "$plist" >/dev/null 2>&1

  xattr -cr "$dest" >/dev/null 2>&1 || true
  if ! codesign --force --deep --sign - "$dest" >/dev/null 2>&1; then
    log "副本重签名失败：$dest"
    rm -rf "$dest"
    return 1
  fi

  # 让 LaunchServices 立即认出这个新 App（找不到命令就跳过）
  local lsreg="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
  if [ -x "$lsreg" ]; then "$lsreg" -f "$dest" >/dev/null 2>&1 || true; fi

  log "副本就绪：$dest"
  return 0
}

kill_all() {
  local app pids n=0 t=0 pid
  while IFS= read -r app; do
    [ -n "$app" ] || continue
    pids="$(app_pids "$app")"
    [ -n "$pids" ] || continue
    n=$((n + $(printf '%s\n' "$pids" | wc -l | tr -d ' ')))
    for pid in $pids; do kill "$pid" 2>/dev/null || true; done
  done <<EOF
$(collect_apps)
EOF

  if [ "$n" -gt 0 ]; then log "正在退出 $n 个微信实例..."; fi
  while [ "$(total_running)" -gt 0 ] && [ "$t" -lt 12 ]; do
    sleep 0.5
    t=$((t + 1))
  done
  if [ "$(total_running)" -gt 0 ]; then
    while IFS= read -r app; do
      [ -n "$app" ] || continue
      pids="$(app_pids "$app")"
      [ -n "$pids" ] || continue
      for pid in $pids; do kill -9 "$pid" 2>/dev/null || true; done
    done <<EOF
$(collect_apps)
EOF
    sleep 1
  fi
  log "微信已全部退出"
}

# ---------------------------------------------------------------- 多开主流程

do_run() { # $1=目标份数 $2=是否先退出全部(0/1)
  local n="$1" kill_first="$2" total k p t=0

  if [ -z "$APP" ] || [ ! -d "$APP" ]; then
    log "没有找到微信（WeChat.app），请先安装微信 for Mac。"
    return 1
  fi
  EXEC="$(detect_exec "$APP")"
  if [ -z "$EXEC" ]; then
    log "微信 App 结构异常：找不到主程序可执行文件。"
    return 1
  fi

  if [ "$kill_first" = "1" ]; then
    kill_all
  fi

  total="$(total_running)"
  if [ "$total" -ge "$n" ] && [ "$kill_first" != "1" ]; then
    log "当前已有 $total 个微信实例在运行，已达到目标 $n 个，无需再开"
    print_status
    log "多开成功"
    return 0
  fi

  # 1) 先准备好需要的副本：第 2..n 个实例分别对应 WeChat2..WeChatN
  k=2
  while [ "$k" -le "$n" ]; do
    if ! ensure_clone "$k"; then
      log "副本创建失败，无法继续多开"
      return 1
    fi
    k=$((k + 1))
  done

  # 2) 第 1 个实例：主微信（未运行时启动它）
  total="$(total_running)"
  if [ "$total" -lt "$n" ] && [ "$(count_app "$APP")" -eq 0 ]; then
    log "启动主微信：$APP"
    open "$APP" >/dev/null 2>&1 || true
  fi

  # 3) 第 2..n 个实例：逐个启动尚未运行的副本
  k=2
  while [ "$k" -le "$n" ]; do
    total="$(total_running)"
    [ "$total" -lt "$n" ] || break
    p="$(clone_path "$k")"
    if [ "$(count_app "$p")" -eq 0 ]; then
      log "启动副本 ${CLONE_PREFIX}${k}.app"
      open "$p" >/dev/null 2>&1 || true
    fi
    k=$((k + 1))
  done

  # 4) 等待实例就绪并实测
  total="$(total_running)"
  while [ "$total" -lt "$n" ] && [ "$t" -lt 30 ]; do
    sleep 0.5
    t=$((t + 1))
    total="$(total_running)"
  done
  log "实测：运行中的微信实例 $total 个（目标 $n 个）"
  print_status
  if [ "$total" -ge "$n" ]; then
    log "多开成功，请在弹出的微信窗口中逐个扫码登录"
    return 0
  fi
  log "多开失败：实例数不足。请确认微信版本（建议官网版微信 4.x），或稍等几秒查看 Dock。"
  return 1
}

do_clean() {
  kill_all
  local k p n=0
  k=2
  while [ "$k" -le "$MAX_COUNT" ]; do
    p="$(clone_path "$k")"
    if [ -d "$p" ]; then rm -rf "$p"; n=$((n + 1)); fi
    k=$((k + 1))
  done
  log "已清理 $n 个微信副本"
  return 0
}

# ---------------------------------------------------------------- 图形界面（osascript 弹窗）

as_text_expr() { # 读取 stdin 的日志文本 → 输出 AppleScript 字符串表达式（不含外层引号）
  sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | awk 'BEGIN{first=1} { if (!first) printf "\" & return & \""; printf "%s", $0; first=0 }'
}

gui_alert() { # $1=标题 $2=正文 $3=icon(critical/warning/note)
  local title="$1" msg="$2" icon="${3:-note}"
  osascript >/dev/null 2>&1 <<EOF
display alert "$(printf '%s' "$title" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')" message "$(printf '%s' "$msg" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')" as $icon
EOF
}

gui_mode() {
  APP="$(find_wechat || true)"
  if [ -z "$APP" ]; then
    gui_alert "未找到微信" "没有在“应用程序”里找到微信 for Mac（WeChat.app）。请先安装微信后再试。" critical
    return 1
  fi
  EXEC="$(detect_exec "$APP")"
  if [ -z "$EXEC" ]; then
    gui_alert "微信结构异常" "找到了 $APP，但里面没有可执行的主程序。" critical
    return 1
  fi

  local running resp reset=0 n_raw n btn tries=0 valid logfile rc summary msg_expr
  running="$(total_running)"

  if [ "$running" -gt 0 ]; then
    resp="$(osascript 2>/dev/null <<EOF
set r to display dialog "检测到当前已有 $running 个微信实例在运行。" & return & return & "· 直接多开：保留现有微信，继续补开到目标份数" & return & "· 退出并重开：先退出全部微信实例，再重新启动" buttons {"取消", "退出并重开", "直接多开"} default button "直接多开" with title "$APP_NAME" with icon caution
return button returned of r
EOF
)" || return 0
    case "$resp" in
      取消) return 0 ;;
      退出并重开) reset=1 ;;
    esac
  fi

  while :; do
    n_raw="$(osascript 2>/dev/null <<EOF
set r to display dialog "请输入要同时打开的微信份数（1-$MAX_COUNT，建议 2-5）：" default answer "$DEFAULT_COUNT" buttons {"取消", "开始多开"} default button "开始多开" with title "$APP_NAME" with icon note
return (button returned of r) & "|" & (text returned of r)
EOF
)" || return 0
    btn="${n_raw%%|*}"
    n="$(printf '%s' "${n_raw#*|}" | tr -d '[:space:]')"
    [ "$btn" = "取消" ] && return 0

    valid=1
    case "$n" in ''|*[!0-9]*) valid=0 ;; esac
    if [ "$valid" = 1 ] && { [ "$n" -lt 1 ] || [ "$n" -gt "$MAX_COUNT" ]; }; then valid=0; fi
    if [ "$valid" = 1 ]; then break; fi

    tries=$((tries + 1))
    if [ "$tries" -ge 3 ]; then
      gui_alert "份数无效" "请输入 1 到 $MAX_COUNT 之间的数字。" warning
      return 0
    fi
    gui_alert "份数无效" "请输入 1 到 $MAX_COUNT 之间的数字，例如 $DEFAULT_COUNT。" warning
  done

  logfile="$(mktemp -t wxmulti 2>/dev/null || echo "${TMPDIR:-/tmp}/wxmulti.$$.log")"
  do_run "$n" "$reset" >"$logfile" 2>&1
  rc=$?
  summary="$(cat "$logfile" 2>/dev/null)"
  rm -f "$logfile"

  msg_expr="$(printf '%s' "$summary" | as_text_expr)"
  local icon="note"
  [ "$rc" -eq 0 ] || icon="caution"
  osascript >/dev/null 2>&1 <<EOF
display dialog "$msg_expr" buttons {"好"} default button "好" with title "$APP_NAME" with icon $icon
EOF
  return $rc
}

# ---------------------------------------------------------------- 入口

MODE="run"
COUNT="$DEFAULT_COUNT"
KILL=0
GUI=0

while [ $# -gt 0 ]; do
  case "$1" in
    -n|--count)
      if [ $# -lt 2 ]; then echo "参数 $1 需要一个数字" >&2; exit 1; fi
      COUNT="$2"
      shift 2
      ;;
    --kill)  KILL=1; shift ;;
    --status) MODE="status"; shift ;;
    --find)  MODE="find"; shift ;;
    --clean) MODE="clean"; shift ;;
    --gui)   GUI=1; shift ;;
    -v|--version) echo "$APP_NAME macOS v$VERSION"; exit 0 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "未知参数：$1（用 --help 查看用法）" >&2; exit 1 ;;
  esac
done

if [ "$GUI" = "1" ]; then
  gui_mode
  exit $?
fi

APP="$(find_wechat || true)"

case "$MODE" in
  find)
    if [ -n "$APP" ]; then echo "$APP"; exit 0; else echo "NOT_FOUND"; exit 1; fi
    ;;
  status)
    if [ -n "$APP" ]; then echo "微信路径：$APP"; else echo "微信路径：未找到"; fi
    if [ -n "$APP" ]; then EXEC="$(detect_exec "$APP")"; print_status; fi
    exit 0
    ;;
  clean)
    if [ -z "$APP" ]; then echo "没有找到微信，将只清理副本目录：$CLONE_DIR"; fi
    do_clean
    exit $?
    ;;
esac

# 校验份数
case "$COUNT" in
  ''|*[!0-9]*) echo "份数必须是 1-$MAX_COUNT 的数字" >&2; exit 1 ;;
esac
if [ "$COUNT" -lt 1 ]; then COUNT=1; fi
if [ "$COUNT" -gt "$MAX_COUNT" ]; then COUNT="$MAX_COUNT"; fi

if [ -z "$APP" ]; then
  log "没有找到微信（WeChat.app），请先安装微信 for Mac。"
  exit 2
fi

do_run "$COUNT" "$KILL"
exit $?
