#!/bin/bash
# 在 macOS + Xcode 上把当前源码（含 SR150C 适配补丁）构建成未签名 IPA。
# 用法：
#   bash Tools/build_ipa.sh [输出目录]
# 前置：macOS、Xcode 命令行工具、python3；iPhone 真机安装需另做自签/越狱处理。
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
out_dir="${1:-$project_root/build/ipa}"
build_root="$project_root/build/source"
scheme="TDSCarKit"
app_name="TDSCarKit.app"

# MFi 身份材料（certificate.p7b / leaf.cer / private.x963）应放在 App/BundledIdentity/。
# 这些文件被 .gitignore 忽略，需从官方 IPA 解包后手动放入；缺失时仍继续编译，
# 但上车后 CarPlay 身份握手会失败（仅用于先验证工程能否过编译）。
identity_dir="$project_root/App/BundledIdentity"
for f in certificate.p7b leaf.cer private.x963; do
  if [[ ! -f "$identity_dir/$f" ]]; then
    echo "警告：缺少身份文件 App/BundledIdentity/$f：实车 CarPlay 身份握手会失败。" >&2
  fi
done

cd "$project_root"

# 沿用官方 bundle id，便于在越狱设备上覆盖安装原包；可用 TDS_BUNDLE_IDENTIFIER 覆盖。
export TDS_BUNDLE_IDENTIFIER="${TDS_BUNDLE_IDENTIFIER:-com.hanlinzhou.SameDeviceCarPlayPoC}"

python3 Tools/generate_project.py

# CODE_SIGNING_ALLOWED=NO：产出未签名 .app；本脚本不做 Apple 签名。
xcodebuild -project TDSCarKit.xcodeproj -scheme "$scheme" \
  -configuration Release -sdk iphoneos \
  -derivedDataPath "$build_root" \
  CODE_SIGNING_ALLOWED=NO \
  build

app_path="$build_root/Build/Products/Release-iphoneos/$app_name"
if [[ ! -d "$app_path" ]]; then
  echo "未找到构建产物：$app_path" >&2
  exit 1
fi

rm -rf "$out_dir"
mkdir -p "$out_dir/Payload"
cp -R "$app_path" "$out_dir/Payload/$app_name"

ipa_path="$out_dir/CarWithin-SR150C.ipa"
(cd "$out_dir" && zip -qr "$ipa_path" Payload)

echo
echo "IPA 已生成：$ipa_path"
echo "注意：该包为未签名。越狱设备可直接侧载；非越狱设备需用个人 Apple ID 自签（AltStore/Sideloadly，7 天有效）或企业证书重签。"
