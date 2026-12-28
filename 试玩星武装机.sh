#!/usr/bin/env bash
# 复用项目启动器、资源检查和本地卡组，直接打开星武装机选关页。
set -euo pipefail
cd -- "$(dirname -- "$0")"
exec bash ./启动游戏.sh res://scenes/StarOpening.tscn "$@"
