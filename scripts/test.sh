#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
CACHE="$ROOT/.build/cache"

mkdir -p "$CACHE"
cd "$ROOT"

export CLANG_MODULE_CACHE_PATH="$CACHE"
export SWIFTPM_MODULECACHE_OVERRIDE="$CACHE"

swift test
