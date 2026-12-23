# 微信多开器（WeChat Multi-Open）

> **Windows / macOS 微信 4.x 多实例启动工具**  
> 作者：**博音琴行 · 0mac.cn**

一个简单、直接、开源的微信多开小工具：图形界面点一下，就能同时启动 2～10 个微信实例；也提供命令行版和批处理 / 脚本版，方便放在桌面、任务计划或自己的脚本里调用。**同时支持 Windows 和 macOS。**

- 支持微信 4.x（Windows `Weixin.exe` / macOS `WeChat.app`），兼容旧版 `WeChat.exe`
- 自动查找微信安装路径，也可以手动选择
- 图形界面 / 命令行 / 批处理 / 脚本多种使用方式
- Windows：启动前自动退出当前微信并清理残留插件宿主进程
- macOS：自动创建独立副本（独立 Bundle ID + 重签名），原版微信不用改、不用退
- 启动后自动检测实际实例数，直接告诉你是成功还是失败
- Windows 单文件 exe，无需安装 Python，下载即用；macOS 自带图形界面 App + 命令行脚本

![微信多开器界面截图](https://0mac.cn/wp-content/uploads/2026/12/20261224014401723-wx_gui.png)

## 下载

- **GitHub Releases（推荐）**：<https://github.com/0MAC1112/WeChat-Multi-Open/releases/latest>
- **项目主页**：<https://github.com/0MAC1112/WeChat-Multi-Open>
- **文章介绍与教程**：<https://0mac.cn/archives/124822>

Release 里包含：

| 文件 | 说明 |
| --- | --- |
| `WeChat-Multi-Open-v1.0.0.exe` | 图形界面版，双击运行 |
| `wxmulti-v1.0.0.exe` | 命令行版，适合脚本调用 |
| `WeChat-Multi-Open.bat` | 纯批处理版，双击即可多开 |
| `WeChat-Multi-Open-Usage.txt` | 简明使用说明 |
| `SHA256SUMS.txt` | 发布文件 SHA-256 校验值 |
| `WeChat-Multi-Open-mac-v1.0.0.zip` | **macOS 版**：含 `微信多开器.app`、`wxmulti-mac.command`、`README-mac.txt` |

## 图形界面版用法

1. 双击 `WeChat-Multi-Open-v1.0.0.exe`。
2. 工具会自动识别微信路径（通常是 `C:\Program Files\Tencent\Weixin\Weixin.exe`）；识别不对就点“浏览”手动选择 `Weixin.exe`。
3. 选择“多开份数”（1～10，默认 2）。
4. 保持勾选“启动前先退出当前运行的微信”。多开前微信必须完全退出，否则新实例会自己退出。
5. 点“开始多开”，等待日志显示“多开成功”。

> 聊天记录保存在本地磁盘，正常退出或重启微信不会删除聊天记录。但仍建议重要数据定期备份。

## 命令行版用法

```bat
:: 先退出当前微信，再同时启动 3 个
wxmulti-v1.0.0.exe -n 3 --kill

:: 微信当前未运行时，直接启动 2 个
wxmulti-v1.0.0.exe -n 2

:: 查看当前微信进程和可见窗口
wxmulti-v1.0.0.exe --status

:: 打印自动找到的微信路径
wxmulti-v1.0.0.exe --find
```

参数说明：

| 参数 | 说明 |
| --- | --- |
| `-n, --count` | 同时启动的微信份数，默认 2 |
| `--kill` | 启动前先结束当前微信进程并清理残留插件进程 |
| `--status` | 只查看当前微信进程/窗口，不执行多开 |
| `--find` | 只打印微信路径，不执行多开 |

## 批处理版用法

用记事本打开 `WeChat-Multi-Open.bat`，修改：

```bat
set "N=2"
```

改成你要的份数后保存，双击运行即可。批处理版不会自动结束已运行的微信，运行前请先手动退出微信。

## macOS 版用法

macOS 发布包 `WeChat-Multi-Open-mac-v1.0.0.zip` 解压后包含：

| 文件 | 说明 |
| --- | --- |
| `微信多开器.app` | 图形界面版，双击运行（首次请右键 → 打开） |
| `wxmulti-mac.command` | 命令行 / 脚本版，可在终端调用 |
| `README-mac.txt` | macOS 版简明使用说明 |

### 图形界面版（推荐）

1. 解压后把 `微信多开器.app` 拖到“应用程序”文件夹，右键点击 → 打开 → 再点“打开”（未签名应用首次需要这样放行）。
2. 在弹窗里输入要同时打开的微信份数（1～10，建议 2～5），点“开始多开”。
3. 如果检测到已有微信在运行，会询问“直接多开”（保留现有微信，继续补开到目标份数）还是“退出并重开”（先退出全部实例再重新启动）。
4. 首次多开会自动在 `~/Applications` 下创建微信副本（`WeChat2.app`、`WeChat3.app` …），等几秒到十几秒，弹窗会显示实测结果。
5. 之后在 Dock 中出现多个微信窗口，逐个扫码登录不同账号即可。

> 如果提示“已损坏，无法打开”，在终端执行：`xattr -dr com.apple.quarantine /Applications/微信多开器.app`
> 如果提示“无法验证开发者”，到“系统设置 → 隐私与安全性”里点“仍要打开”。

### 命令行 / 脚本版

```bash
chmod +x wxmulti-mac.command

# 总共打开 3 个（主微信 + 2 个副本；已在运行的实例会保留，只补开缺的）
./wxmulti-mac.command -n 3

# 先退出全部微信实例，再重新打开 3 个
./wxmulti-mac.command -n 3 --kill

# 查看当前微信路径、副本和运行状态
./wxmulti-mac.command --status

# 打印自动找到的微信 App 路径
./wxmulti-mac.command --find

# 退出并删除所有微信副本（恢复原样）
./wxmulti-mac.command --clean
```

参数说明：

| 参数 | 说明 |
| --- | --- |
| `-n, --count` | 总共运行的微信实例数（含主微信），默认 2，范围 1～10 |
| `--kill` | 启动前先退出全部微信实例（主微信 + 副本） |
| `--status` | 查看当前微信路径、副本与运行状态 |
| `--find` | 只打印微信 App 路径，不执行多开 |
| `--clean` | 退出所有实例，并删除 `~/Applications` 下本工具创建的微信副本 |
| `--gui` | 弹窗图形界面模式（`微信多开器.app` 内部使用） |

macOS 版要求：macOS 11 Big Sur 及以上，微信 for Mac 4.x（推荐官网 dmg 版；App Store 版如有问题请改用官网版）。

## 工作原理

微信客户端启动早期会执行单实例检查（互斥体）。本工具在极短时间内并发拉起多个 `Weixin.exe` 进程，让它们全部赶在互斥体创建之前通过检查，从而实现多开。

因此 Windows 上有两个关键点：

1. **多开前微信必须完全退出**；图形界面/命令行带 `--kill` 时会自动处理。
2. 多开份数不要设置过高，建议 2～5 个；同时启动的实例越多，对内存和 CPU 的要求越高，也越容易受微信版本更新影响。

### macOS 上怎么多开

微信 4.0.5 起，macOS 版微信的单实例限制按 App 的 Bundle ID 生效，旧的 `open -n` / 再跑一次主程序的方法已经失效。macOS 版工具的做法：

1. 把原版 `/Applications/WeChat.app` 复制成 `~/Applications/WeChat2.app`、`WeChat3.app` …（APFS 上使用写时克隆，瞬间完成且几乎不额外占空间）；
2. 把每个副本的 Bundle ID 改成 `com.tencent.xinWeChat2` … `com.tencent.xinWeChat10`；
3. 清除扩展属性并重新做本机临时签名（`codesign --force --deep --sign -`）；
4. 逐个启动“原版微信 + 需要的副本”，每个副本都是系统眼里的独立 App，互不冲突。

原版微信不会被修改，副本放在用户目录 `~/Applications`，不需要管理员密码；微信升级后副本会自动比对版本并重建。

## 常见问题

### 提示“微信正在运行”怎么办？

先完全退出微信（托盘图标右键退出，或在任务管理器中结束 `Weixin.exe`），再运行工具；图形界面版勾选“启动前先退出当前运行的微信”即可自动处理。

### 启动后窗口数不够？

- 确认微信真的完全退出后再启动；
- 确认没有其他安全软件拦截进程创建；
- 关闭多余的微信插件窗口后重试；
- 微信大版本更新后，多开机制可能变化，请关注项目 Release 更新。

### 会不会影响聊天记录？

Windows 版工具只负责结束/启动微信主进程和清理 `WeChatAppEx.exe` 插件宿主，不修改微信数据目录。聊天记录保存在本地磁盘，正常退出不会丢失。重要数据请自行定期备份。

macOS 版不会改动原版微信；副本是独立的 App 身份，数据与原版微信分开存放，各账号各自扫码登录即可。

### macOS 提示“无法打开，因为来自身份不明的开发者”或“已损坏”？

这是未签名应用首次打开的正常提示：

- “无法验证开发者”：右键点击 `微信多开器.app` → 打开 → 再点“打开”，或到“系统设置 → 隐私与安全性”里点“仍要打开”；
- “已损坏，无法打开”：在终端执行 `xattr -dr com.apple.quarantine /Applications/微信多开器.app`。

### macOS 多开后少了一个 / 副本创建失败？

- 确认装的是微信 for Mac 4.x（推荐官网 dmg 版 `WeChat.app`）；App Store 版如无法启动请改用官网版；
- 首次创建副本需要几秒到十几秒，请等弹窗结果；
- 微信大版本更新后先执行 `wxmulti-mac.command --clean`，再重新多开即可；
- 想要恢复原样：`wxmulti-mac.command --clean`，或手动删除 `~/Applications/WeChat2.app` ～ `WeChat10.app`。

### 支持哪些系统？

- **Windows**：Windows 10 / 11 x64，微信 4.x（`Weixin.exe`）；旧版 `WeChat.exe` 也能识别；
- **macOS**：macOS 11 Big Sur 及以上（Apple 芯片 / Intel），微信 for Mac 4.x（`WeChat.app`）。

## 从源码运行 / 自行打包

```bat
pip install psutil pyinstaller
python src\wechat_multi.py
```

打包单文件 exe：

```bat
build.bat
```

macOS 版不需要编译环境，在 macOS / Linux 上执行：

```bash
bash mac/build_mac.sh
# 产物：dist/WeChat-Multi-Open-mac-v1.0.0.zip（微信多开器.app + wxmulti-mac.command + README-mac.txt）
```

## 免责声明

本项目仅供个人学习、效率提升和多账号办公管理使用。请遵守微信软件许可协议及当地法律法规，不要用于骚扰、诈骗、刷单、群控或其他违规用途。使用本工具产生的一切后果由使用者自行承担。

## 作者

**博音琴行 · 0mac.cn**  
更多实用工具与教程：<https://0mac.cn/>

## License

[MIT](LICENSE)
