on run
	set titleText to "微信多开器 · 博音琴行 / 0mac.cn"
	set appPath to do shell script "if [ -d /Applications/WeChat.app ]; then printf '%s' /Applications/WeChat.app; elif [ -d \"$HOME/Applications/WeChat.app\" ]; then printf '%s' \"$HOME/Applications/WeChat.app\"; else mdfind \"kMDItemCFBundleIdentifier == 'com.tencent.xinWeChat'\" | head -n 1; fi"
	if appPath is "" then
		display alert "没有找到微信" message "请先安装微信 for Mac（WeChat.app）到“应用程序”文件夹后再试。" as critical
		return
	end if

	set runningCount to (do shell script "c=$(pgrep -x WeChat 2>/dev/null | wc -l | tr -d ' '); if [ \"$c\" = \"0\" ]; then c=$(pgrep -x Weixin 2>/dev/null | wc -l | tr -d ' '); fi; echo $c") as integer
	set killFlag to ""
	if runningCount > 0 then
		set choice to button returned of (display dialog "检测到微信正在运行（" & runningCount & " 个进程）。" & return & return & "多开前需要先完全退出当前微信，是否现在退出并继续？" buttons {"取消", "退出并多开"} default button "退出并多开" with title titleText with icon caution)
		if choice is "取消" then return
		set killFlag to " --kill"
	end if

	set nText to text returned of (display dialog "请输入要同时打开的微信份数（1-10）：" default answer "2" buttons {"取消", "开始多开"} default button "开始多开" with title titleText with icon note)
	try
		set n to nText as integer
	on error
		display alert "份数无效" message "请输入 1-10 之间的数字。" as warning
		return
	end try
	if n < 1 or n > 10 then
		display alert "份数无效" message "请输入 1-10 之间的数字。" as warning
		return
	end if

	set helperPath to POSIX path of (path to me) & "Contents/Resources/wxmulti-mac.sh"
	set cmd to (quoted form of helperPath) & " -n " & (n as text) & killFlag
	try
		set resultText to do shell script cmd
		display dialog resultText buttons {"好"} default button "好" with title titleText with icon note
	on error errMsg
		display alert "多开失败" message errMsg as critical
	end try
end run