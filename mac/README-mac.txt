微信多开器 macOS 版 v1.0.0
作者：博音琴行 · 0mac.cn
项目地址：https://github.com/0MAC1112/WeChat-Multi-Open
文章教程：https://0mac.cn/archives/124822

【系统要求】
- macOS 11 Big Sur 及以上（Apple 芯片 / Intel 均可）
- 已安装微信 for Mac 4.x（推荐官网 dmg 版 WeChat.app；App Store 版如无法启动请改用官网版）

【方式一：微信多开器.app（图形界面，推荐）】
1. 解压 WeChat-Multi-Open-mac-v1.0.0.zip，把“微信多开器.app”拖到“应用程序”文件夹。
2. 首次打开：右键点击 app → 打开 → 再点“打开”。
   如果系统提示“无法打开，因为来自身份不明的开发者”，到“系统设置 → 隐私与安全性”里点“仍要打开”。
   如果提示“已损坏，无法打开”，打开“终端”执行：
   xattr -dr com.apple.quarantine /Applications/微信多开器.app
3. 在弹窗里输入要同时打开的微信份数（1-10，建议 2-5），点“开始多开”。
   如果检测到已有微信在运行，会询问“直接多开”（保留现有微信，继续补开到目标份数）
   还是“退出并重开”（先退出全部微信实例再重新启动）。
4. 首次多开会自动创建微信副本，需要等几秒到十几秒；完成后会把实测结果弹窗显示。
5. 之后在 Dock 中出现多个微信窗口，逐个扫码登录不同账号即可。

【方式二：命令行脚本 wxmulti-mac.command】
在“终端”里把文件拖进去，或执行：
  chmod +x wxmulti-mac.command
  ./wxmulti-mac.command -n 3           # 总共打开 3 个（已有 1 个主微信时再补 2 个副本）
  ./wxmulti-mac.command -n 3 --kill    # 先退出全部微信实例，再重新打开 3 个
  ./wxmulti-mac.command --status       # 查看当前微信路径、副本和运行状态
  ./wxmulti-mac.command --find         # 只打印微信 App 路径
  ./wxmulti-mac.command --clean        # 退出并删除所有微信副本

参数：
  -n, --count N   总共运行的微信实例数（含主微信），默认 2，范围 1-10
  --kill          启动前先退出全部微信实例（主微信 + 副本）
  --status        查看当前实例 / 副本状态
  --find          打印微信 App 路径
  --clean         退出所有实例，并删除 ~/Applications 下本工具创建的微信副本
  --gui           弹窗图形界面（微信多开器.app 使用的就是它）
  -v              查看版本

【工作原理】
微信 4.0.5 起，macOS 版微信的单实例限制按 App 的 Bundle ID 生效，旧的
“open -n”或“直接再跑一次 WeChat 主程序”的方法已经失效。
本工具的做法：
1. 把原版 /Applications/WeChat.app 复制成 ~/Applications/WeChat2.app、WeChat3.app …；
2. 把每个副本的 Bundle ID 分别改成 com.tencent.xinWeChat2、…、com.tencent.xinWeChat10；
3. 清除扩展属性并重新进行本机临时签名（codesign --force --deep --sign -）；
4. 逐个启动原版微信 + 需要的副本，每个副本都是系统眼里的独立 App，互不冲突。
原版微信不会被修改；副本放在 ~/Applications（用户目录，不需要管理员密码）。
APFS 磁盘上复制使用写时克隆，瞬间完成且几乎不额外占空间。
微信升级后副本版本会自动比对并重建，无需手动处理。

【注意事项】
- 聊天记录保存在本地磁盘，退出微信不会删除记录；但副本是独立的 App 身份，
  数据与原版微信分开存放（各账号各自登录即可），重要数据请自行定期备份。
- 建议一次 2-5 个，数量过多会明显占用内存和 CPU。
- 想要恢复原样：执行 ./wxmulti-mac.command --clean，或手动删除 ~/Applications/WeChat2.app ~ WeChat10.app。
- 微信大版本更新后如多开失效，请先执行一次 --clean 再重新多开，或关注项目 Release 更新。
- 本工具与微信官方无关，不会修改原版微信文件，也不会上传任何数据。
- 请遵守微信软件许可协议及当地法律法规，仅用于个人学习与正常办公效率场景。