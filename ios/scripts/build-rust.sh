#!/bin/bash
# 编译 iOS 的 Rust 核心（ios/native）成静态库：
#   build/rust/iphoneos/libairhand_ios.a         真机（aarch64-apple-ios）
#   build/rust/iphonesimulator/libairhand_ios.a  模拟器（lipo 合并 x86_64 + aarch64）
#
# 用法：build-rust.sh [iphoneos|iphonesimulator|all] [release|debug]
# Xcode 的构建阶段会按当前的 SDK 调用它（PLATFORM_NAME），也可以手动运行。
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLATFORM="${1:-${PLATFORM_NAME:-all}}"
PROFILE="${2:-release}"

export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
unset SDKROOT IPHONEOS_DEPLOYMENT_TARGET MACOSX_DEPLOYMENT_TARGET TARGET_DEVICE_PLATFORM_NAME || true
export IPHONEOS_DEPLOYMENT_TARGET=14.5

build_single() {
  local target="$1" outdir="$2"
  local flag=""
  [ "$PROFILE" = "release" ] && flag="--release"
  (cd "$HERE/native" && cargo build $flag --lib --target "$target")
  local src="$HERE/native/target/$target/$PROFILE/libairhand_ios.a"
  local dst="$HERE/build/rust/$outdir/libairhand_ios.a"
  mkdir -p "$(dirname "$dst")"
  cp "$src" "$dst"
}

build_device() {
  build_single aarch64-apple-ios iphoneos
}

build_simulator() {
  local flag=""
  [ "$PROFILE" = "release" ] && flag="--release"
  (cd "$HERE/native" && cargo build $flag --lib --target x86_64-apple-ios-sim)
  (cd "$HERE/native" && cargo build $flag --lib --target aarch64-apple-ios-sim)
  local outdir="$HERE/build/rust/iphonesimulator"
  mkdir -p "$outdir"
  lipo -create \
    "$HERE/native/target/x86_64-apple-ios-sim/$PROFILE/libairhand_ios.a" \
    "$HERE/native/target/aarch64-apple-ios-sim/$PROFILE/libairhand_ios.a" \
    -output "$outdir/libairhand_ios.a"
}

case "$PLATFORM" in
  iphoneos) build_device ;;
  iphonesimulator) build_simulator ;;
  all)
    build_device
    build_simulator
    ;;
  *) echo "unknown platform $PLATFORM" >&2; exit 1 ;;
esac