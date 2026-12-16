#!/bin/bash
# macOS 一键构建：双击本文件即可生成未签名 DeepChat.ipa。
set -e
cd "$(dirname "$0")/.."

echo "=============================================="
echo "  DeepChat · Mac 一键构建"
echo "=============================================="
echo ""

echo "开始构建（第一次可能需要几分钟）..."
echo ""
echo "提示：脚本会自动优先查找并选择 Xcode 16.x。"
echo ""

set +e
bash scripts/build-ipa.sh
BUILD_STATUS=$?
set -e

if [ "$BUILD_STATUS" -ne 0 ]; then
  echo ""
  echo "=============================================="
  echo "  构建失败"
  echo "=============================================="
  echo ""
  echo "请查看上面的日志。请确认已安装 Xcode 16.4 或 Xcode 16.x；"
  echo "Xcode 27 及更新版本已不支持 iOS 14 部署目标。"
  echo ""
  read -n 1 -s -r -p "按任意键退出..."
  echo ""
  exit "$BUILD_STATUS"
fi

echo ""
echo "=============================================="
echo "  完成！"
echo "=============================================="
echo ""
echo "DeepChat.ipa 已经生成，并在 Finder 里选中。"
echo "把它传到 iPhone（AirDrop / 文件传输 / iCloud 均可），"
echo "用 TrollStore 打开这个 IPA 就能安装。"
echo ""
open -R DeepChat.ipa
read -n 1 -s -r -p "按任意键关闭窗口..."
echo ""
