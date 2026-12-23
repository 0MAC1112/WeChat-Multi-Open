# -*- coding: utf-8 -*-
"""微信多开器 — Windows 微信(Weixin 4.x)多实例启动工具

原理：微信启动早期做单实例检查（互斥体）。并发拉起 N 个 Weixin.exe，
      全部赶在互斥体创建之前通过检查，即可同时多开。
前提：多开前微信必须完全退出（界面可勾选自动退出）。

用法：
  微信多开器.exe               图形界面
  wxmulti.exe -n 3             命令行：启动 3 个（不退出已开微信）
  wxmulti.exe -n 3 --kill      命令行：先退出当前微信，再启动 3 个
  wxmulti.exe --status         查看当前微信进程/窗口
  wxmulti.exe --find           打印微信安装路径
"""

from __future__ import annotations

import argparse
import ctypes
import ctypes.wintypes as wt
import os
import subprocess
import sys
import threading
import time

try:
    import psutil
except ImportError:
    psutil = None

WEIXIN = "Weixin.exe"
PLUGIN = "WeChatAppEx.exe"          # 微信小程序插件宿主（xwechat 目录下）
OLD_WECHAT = "WeChat.exe"

COMMON_PATHS = [
    r"C:\Program Files\Tencent\Weixin\Weixin.exe",
    r"C:\Program Files (x86)\Tencent\Weixin\Weixin.exe",
    r"D:\Program Files\Tencent\Weixin\Weixin.exe",
    r"D:\Program Files (x86)\Tencent\Weixin\Weixin.exe",
    r"C:\Program Files (x86)\Tencent\WeChat\WeChat.exe",
    r"C:\Program Files\Tencent\WeChat\WeChat.exe",
]


# ---------------------------------------------------------------- 基础探测

def _require_psutil() -> None:
    if psutil is None:
        raise RuntimeError("缺少 psutil 依赖（用打包好的 exe 运行，或先 pip install psutil）")


def find_weixin() -> str | None:
    """注册表 → 运行中进程 → 常见安装路径，返回 Weixin.exe/WeChat.exe 完整路径。"""
    _require_psutil()
    found: list[str] = []

    try:
        import winreg
        sub_names = {"weixin", "wechat"}
        for root in (winreg.HKEY_LOCAL_MACHINE, winreg.HKEY_CURRENT_USER):
            for base in (r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall",
                         r"SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall"):
                for view in (0, winreg.KEY_WOW64_32KEY, winreg.KEY_WOW64_64KEY):
                    try:
                        k = winreg.OpenKey(root, base, 0, winreg.KEY_READ | view)
                    except OSError:
                        continue
                    with k:
                        for i in range(winreg.QueryInfoKey(k)[0]):
                            try:
                                sub = winreg.EnumKey(k, i)
                            except OSError:
                                break
                            if sub.lower() not in sub_names:
                                continue
                            try:
                                sk = winreg.OpenKey(k, sub, 0, winreg.KEY_READ | view)
                            except OSError:
                                continue
                            with sk:
                                try:
                                    loc = str(winreg.QueryValueEx(sk, "InstallLocation")[0]).strip().strip('"')
                                except OSError:
                                    loc = ""
                            for exe in ("Weixin.exe", "WeChat.exe"):
                                p = os.path.join(loc, exe)
                                if os.path.isfile(p):
                                    found.append(p)
    except Exception:
        pass

    for p in psutil.process_iter(["name", "exe"]):
        try:
            if p.info["name"] in (WEIXIN, OLD_WECHAT) and p.info["exe"] and os.path.isfile(p.info["exe"]):
                found.append(p.info["exe"])
        except (psutil.NoSuchProcess, psutil.AccessDenied, psutil.ZombieProcess):
            pass

    found += [p for p in COMMON_PATHS if os.path.isfile(p)]

    seen: set[str] = set()
    for p in found:
        key = os.path.normcase(p)
        if key not in seen:
            seen.add(key)
            return p
    return None


def _visible_windows(pids: set[int]) -> list[tuple[int, str, str]]:
    """枚举这些 pid 拥有的可见顶层窗口 → [(pid, class, title), ...]"""
    user32 = ctypes.windll.user32
    out: list[tuple[int, str, str]] = []

    @ctypes.WINFUNCTYPE(wt.BOOL, wt.HWND, wt.LPARAM)
    def cb(hwnd, _lparam):
        try:
            pid = wt.DWORD()
            user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
            if pid.value in pids and user32.IsWindowVisible(hwnd):
                n = user32.GetWindowTextLengthW(hwnd)
                buf = ctypes.create_unicode_buffer(n + 1)
                user32.GetWindowTextW(hwnd, buf, n + 1)
                cls = ctypes.create_unicode_buffer(256)
                user32.GetClassNameW(hwnd, cls, 256)
                out.append((pid.value, cls.value, buf.value))
        except Exception:
            pass
        return True

    user32.EnumWindows(cb, 0)
    return out


def status() -> tuple[list[int], list[tuple[int, str, str]]]:
    """→ (Weixin.exe 进程 pid 列表, 可见窗口列表)"""
    _require_psutil()
    pids: list[int] = []
    for p in psutil.process_iter(["name"]):
        try:
            if p.info["name"] == WEIXIN:
                pids.append(p.pid)
        except (psutil.NoSuchProcess, psutil.AccessDenied, psutil.ZombieProcess):
            pass
    return pids, _visible_windows(set(pids))


# ---------------------------------------------------------------- 动作

def kill_weixin(log) -> None:
    """强制退出微信主进程 + 清理残留的 xwechat 插件进程。聊天记录在磁盘上，不受影响。"""
    _require_psutil()
    victims = []
    for p in psutil.process_iter(["name"]):
        try:
            if p.info["name"] == WEIXIN:
                victims.append(p)
        except (psutil.NoSuchProcess, psutil.AccessDenied, psutil.ZombieProcess):
            pass
    for p in victims:
        try:
            p.kill()
        except (psutil.NoSuchProcess, psutil.AccessDenied):
            pass
    if victims:
        log(f"已结束 {len(victims)} 个微信进程，等待退出...")
    t0 = time.time()
    while time.time() - t0 < 10:
        if not status()[0]:
            break
        time.sleep(0.3)
    time.sleep(1.5)                     # 给插件宿主一点自动退出时间
    left = []
    for p in psutil.process_iter(["name", "exe"]):
        try:
            if p.info["name"] == PLUGIN and p.info["exe"] and "xwechat" in p.info["exe"].lower():
                left.append(p)
        except (psutil.NoSuchProcess, psutil.AccessDenied, psutil.ZombieProcess):
            pass
    for p in left:
        try:
            p.kill()
        except (psutil.NoSuchProcess, psutil.AccessDenied):
            pass
    if left:
        log(f"清理残留插件进程 {len(left)} 个")
    log("微信已完全退出")


def launch(path: str, n: int, log) -> list[int]:
    """紧凑循环并发启动 n 个实例（关键：全部赶在单实例检查完成前）。"""
    d = os.path.dirname(path)
    pids: list[int] = []
    for i in range(n):
        try:
            pr = subprocess.Popen([path], cwd=d)
            pids.append(pr.pid)
        except OSError as e:
            log(f"第 {i + 1} 个启动失败: {e}")
    log(f"已并发启动 {len(pids)}/{n} 个: {path}")
    return pids


def settle(expected: int, timeout: float = 10.0):
    """轮询直到可见窗口数达到期望或超时 → (pids, wins)"""
    t0 = time.time()
    pids, wins = status()
    while time.time() - t0 < timeout:
        pids, wins = status()
        if len(wins) >= expected:
            break
        time.sleep(0.5)
    return pids, wins


def run(path: str, n: int, do_kill: bool, log) -> tuple[list[int], list[tuple[int, str, str]]]:
    """完整流程：(可选退出微信) → 并发启动 n 个 → 实测窗口数。"""
    if not (path and os.path.isfile(path)):
        raise FileNotFoundError("找不到微信可执行文件，请在界面里手动指定 Weixin.exe 路径")
    running, _ = status()
    if running:
        if do_kill:
            kill_weixin(log)
        else:
            raise RuntimeError(
                f"微信正在运行（{len(running)} 个进程），新实例会直接退出。"
                "请先完全退出微信，或勾选/加上 --kill"
            )
    log(f"并发启动 {n} 个微信...")
    launch(path, n, log)
    pids, wins = settle(n)
    return pids, wins


def report(n: int, pids: list[int], wins: list[tuple[int, str, str]], log) -> bool:
    log(f"实测：可见窗口 {len(wins)} 个 / Weixin 进程 {len(pids)} 个（期望窗口 {n} 个）")
    for pid, cls, title in wins:
        log(f"  窗口 pid={pid} class={cls} title={title!r}")
    if len(wins) >= n:
        log("多开成功")
        return True
    if not wins and len(pids) >= n:
        log("窗口未检测到，但各实例进程均存活（无桌面会话/窗口未就绪时按进程数判定）——多开成功")
        return True
    log("失败：窗口/进程数不足。多半是微信没有完全退出就启动了，勾选自动退出后重试")
    return False


# ---------------------------------------------------------------- 命令行

def cli(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(prog="wxmulti", description="微信多开器（命令行）")
    ap.add_argument("-n", "--count", type=int, default=2, help="多开份数（默认 2）")
    ap.add_argument("--kill", action="store_true", help="启动前先退出当前运行的微信")
    ap.add_argument("--find", action="store_true", help="只打印微信路径")
    ap.add_argument("--status", action="store_true", help="只打印当前微信进程/窗口状态")
    args = ap.parse_args(argv)

    if psutil is None:
        print("[ERR] 缺少 psutil")
        return 3

    if args.find:
        p = find_weixin()
        print(p or "NOT_FOUND")
        return 0 if p else 1

    if args.status:
        pids, wins = status()
        print(f"processes={len(pids)} visible_windows={len(wins)}")
        for pid, cls, title in wins:
            print(f"  pid={pid} class={cls} title={title!r}")
        return 0

    def log(msg: str) -> None:
        print(f"[{time.strftime('%H:%M:%S')}] {msg}", flush=True)

    try:
        path = find_weixin()
        pids, wins = run(path, max(1, args.count), args.kill, log)
    except (FileNotFoundError, RuntimeError) as e:
        print(f"[ERR] {e}")
        return 2
    return 0 if report(args.count, pids, wins, log) else 2


# ---------------------------------------------------------------- 图形界面

def gui() -> int:
    import tkinter as tk
    from tkinter import filedialog, ttk

    _require_psutil()

    root = tk.Tk()
    root.title("微信多开器")
    root.resizable(False, False)

    q: list[str] = []

    def log(msg: str) -> None:
        q.append(f"[{time.strftime('%H:%M:%S')}] {msg}")

    def pump() -> None:
        if q:
            box.insert("end", "\n".join(q) + "\n")
            box.see("end")
            q.clear()
        root.after(150, pump)

    frm = ttk.Frame(root, padding=12)
    frm.grid(sticky="nsew")

    ttk.Label(frm, text="微信路径:").grid(row=0, column=0, sticky="w")
    exe_var = tk.StringVar(value=find_weixin() or "")
    ttk.Entry(frm, textvariable=exe_var, width=56).grid(row=0, column=1, sticky="we", padx=(6, 0))

    def browse() -> None:
        p = filedialog.askopenfilename(title="选择 Weixin.exe",
                                        filetypes=[("可执行文件", "*.exe"), ("全部", "*.*")])
        if p:
            exe_var.set(p)

    ttk.Button(frm, text="浏览...", command=browse).grid(row=0, column=2, padx=(6, 0))

    ttk.Label(frm, text="多开份数:").grid(row=1, column=0, sticky="w", pady=(10, 0))
    n_var = tk.IntVar(value=2)
    spin = ttk.Spinbox(frm, from_=1, to=10, textvariable=n_var, width=6)
    spin.grid(row=1, column=1, sticky="w", padx=(6, 0), pady=(10, 0))

    kill_var = tk.BooleanVar(value=True)
    ttk.Checkbutton(
        frm,
        text="启动前先退出当前运行的微信（多开必须，聊天记录不受影响）",
        variable=kill_var,
    ).grid(row=2, column=0, columnspan=3, sticky="w", pady=(8, 0))

    btn = ttk.Button(frm, text="开始多开")
    btn.grid(row=3, column=0, columnspan=3, sticky="we", pady=(12, 0))

    box = tk.Text(frm, width=72, height=16, state="normal", wrap="word",
                  font=("Microsoft YaHei UI", 9))
    box.grid(row=4, column=0, columnspan=3, sticky="nsew", pady=(10, 0))
    box.insert("end", "就绪。填路径 → 选份数 → 点「开始多开」。\n")
    box.configure(state="disabled")

    busy = threading.Event()

    def work() -> None:
        if busy.is_set():
            return
        busy.set()
        btn.configure(state="disabled")
        try:
            box.configure(state="normal")
            n = max(1, min(10, int(n_var.get())))
            path = exe_var.get().strip().strip('"')
            pids, wins = run(path, n, kill_var.get(), log)
            report(n, pids, wins, log)
        except (FileNotFoundError, RuntimeError, ValueError) as e:
            log(f"失败: {e}")
        except Exception as e:                       # noqa: BLE001
            log(f"异常: {type(e).__name__}: {e}")
        finally:
            busy.clear()
            btn.configure(state="normal")

    def start() -> None:
        threading.Thread(target=work, daemon=True).start()

    btn.configure(command=start)
    pump()
    root.mainloop()
    return 0


def main() -> int:
    argv = sys.argv[1:]
    if argv:
        return cli(argv)
    return gui()


if __name__ == "__main__":
    sys.exit(main())
