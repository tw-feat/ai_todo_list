#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

"$ROOT/scripts/test.sh"

DEVELOPER_DIR_PATH=$(xcode-select -p 2>/dev/null || true)
case "$DEVELOPER_DIR_PATH" in
    *Xcode.app*) ;;
    *)
        echo "需要安装完整 Xcode，并用 xcode-select 指向 Xcode.app。" >&2
        exit 2
        ;;
esac

xcodebuild \
    -project AIToDoRPG.xcodeproj \
    -scheme AIToDoRPG \
    -sdk iphonesimulator \
    -destination 'generic/platform=iOS Simulator' \
    CODE_SIGNING_ALLOWED=NO \
    build
