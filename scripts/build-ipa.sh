#!/bin/sh
# 在 macOS 上构建未签名 IPA（TrollStore / 自签工具可直接使用）。
#
# DeepChat 面向 iOS 14。优先使用 Xcode 16.x（macOS 15 构建机自带的 16.4
# 可以构建 14.0 部署目标）；Xcode 26.x 官方只列出 iOS 15+ 部署目标，仅作后备。
# Xcode 27 及更新版本不再接受 14.0 部署目标。
set -e
cd "$(dirname "$0")/.."

if [ -z "${DEVELOPER_DIR:-}" ]; then
  XCODE_APP="$(python3 - <<'PY' 2>/dev/null || true
import glob
import os
import re

def pick(major):
    candidates = []
    for path in glob.glob("/Applications/Xcode_%d*.app" % major):
        name = os.path.basename(path)
        if re.fullmatch(r"Xcode_%d(?:\.\d+)*\.app" % major, name):
            version = [int(part) for part in re.findall(r"\d+", name)]
            candidates.append((version, path))
    candidates.sort()
    return candidates[-1][1] if candidates else ""

app = pick(16)
if not app:
    app = pick(26)
print(app)
PY
)"
  if [ -n "$XCODE_APP" ]; then
    export DEVELOPER_DIR="$XCODE_APP/Contents/Developer"
    echo "使用 $XCODE_APP"
  fi
fi

if ! xcodebuild -version >/dev/null 2>&1; then
  echo "找不到 Xcode。请先安装 Xcode 16.4（或 Xcode 16.x），然后重新运行本脚本。" >&2
  exit 1
fi

XCODE_VERSION="$(xcodebuild -version | awk 'NR==1 {print $2}')"
XCODE_MAJOR="${XCODE_VERSION%%.*}"
case "$XCODE_MAJOR" in
  ''|*[!0-9]*)
    ;;
  *)
    if [ "$XCODE_MAJOR" -ge 27 ]; then
      echo "当前 Xcode $XCODE_VERSION 不再支持 iOS 14 部署目标，无法构建 DeepChat。" >&2
      echo "请安装 Xcode 16.4，并在「Xcode > Settings > Locations」里选择它，" >&2
      echo "或运行：sudo xcode-select -s /Applications/Xcode_16.4.app/Contents/Developer" >&2
      exit 1
    fi
    if [ "$XCODE_MAJOR" -eq 26 ]; then
      echo "警告：当前使用 Xcode $XCODE_VERSION。Xcode 26 官方只支持 iOS 15+ 部署目标，对 iOS 14.0 属于不受支持组合，请检查构建日志。" >&2
    fi
    ;;
esac

xcodebuild -version
echo "开始构建 DeepChat（未签名）..."

xcodebuild \
  -project DeepChat.xcodeproj \
  -scheme DeepChat \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP="build/Build/Products/Release-iphoneos/DeepChat.app"
if [ ! -d "$APP" ]; then
  echo "构建失败：找不到 $APP" >&2
  exit 1
fi

rm -rf Payload DeepChat.ipa
mkdir Payload
cp -R "$APP" Payload/
zip -qry DeepChat.ipa Payload

echo ""
echo "IPA 已生成：$(pwd)/DeepChat.ipa"
