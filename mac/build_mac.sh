#!/bin/bash
# 微信多开器 macOS 发布包构建脚本
# 在 macOS / Linux 上都能运行（只用 cp / zip，不需要编译环境）
#
# 用法：
#   bash mac/build_mac.sh            # 产物输出到 dist/WeChat-Multi-Open-mac-v1.0.0.zip
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"
SCRIPT="mac/wxmulti-mac.sh"
VERSION="$(sed -n 's/^VERSION="\([^"]*\)".*/\1/p' "$SCRIPT" | head -n 1)"
VERSION="${VERSION:-1.0.0}"

BUILD_DIR="$ROOT/build/mac"
DIST_DIR="$ROOT/dist"
APP_BUNDLE="$BUILD_DIR/微信多开器.app"
ZIP_NAME="WeChat-Multi-Open-mac-v$VERSION.zip"

rm -rf "$BUILD_DIR"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources" "$DIST_DIR"

# 1) 应用主程序：一个调用 wxmulti-mac.sh --gui 的启动脚本
cp "$SCRIPT" "$APP_BUNDLE/Contents/Resources/wxmulti-mac.sh"
chmod 755 "$APP_BUNDLE/Contents/Resources/wxmulti-mac.sh"

cat > "$APP_BUNDLE/Contents/MacOS/微信多开器" <<'LAUNCHER_EOF'
#!/bin/bash
# 微信多开器.app 启动入口：调用内置脚本的图形界面模式
DIR="$(cd "$(dirname "$0")/.." && pwd)"
exec /bin/bash "$DIR/Resources/wxmulti-mac.sh" --gui
LAUNCHER_EOF
chmod 755 "$APP_BUNDLE/Contents/MacOS/微信多开器"

# 2) Info.plist
cat > "$APP_BUNDLE/Contents/Info.plist" <<PLIST_EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>zh_CN</string>
	<key>CFBundleDisplayName</key>
	<string>微信多开器</string>
	<key>CFBundleExecutable</key>
	<string>微信多开器</string>
	<key>CFBundleIdentifier</key>
	<string>cn.0mac.wxmulti</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>微信多开器</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>$VERSION</string>
	<key>CFBundleVersion</key>
	<string>$VERSION</string>
	<key>LSApplicationCategoryType</key>
	<string>public.app-category.utilities</string>
	<key>LSMinimumSystemVersion</key>
	<string>11.0</string>
	<key>NSHighResolutionCapable</key>
	<true/>
</dict>
</plist>
PLIST_EOF
printf 'APPL????' > "$APP_BUNDLE/Contents/PkgInfo"

# 在真正的 macOS 上顺便做一次本机 ad-hoc 签名（失败也不影响打包）
if [ "$(uname -s)" = "Darwin" ] && command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true
fi

# 3) 命令行版 + 使用说明
cp "$SCRIPT" "$BUILD_DIR/wxmulti-mac.command"
chmod 755 "$BUILD_DIR/wxmulti-mac.command"
cp mac/README-mac.txt "$BUILD_DIR/README-mac.txt"

# 4) 打成 zip（保留可执行权限与符号链接）
rm -f "$DIST_DIR/$ZIP_NAME"
( cd "$BUILD_DIR" && zip -r -y -q "$DIST_DIR/$ZIP_NAME" "微信多开器.app" "wxmulti-mac.command" "README-mac.txt" )
echo "构建完成：$DIST_DIR/$ZIP_NAME"
ls -lh "$DIST_DIR/$ZIP_NAME"
