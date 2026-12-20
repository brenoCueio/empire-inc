#!/usr/bin/env bash
# Roda as mesmas verificações do CI (macOS/Linux). No Windows use scripts\check.ps1.
set -euo pipefail
cd "$(dirname "$0")/.."
stylua --check src tests
[ -f roblox.yml ] || selene generate-roblox-std
selene src
lune run tests/run
mkdir -p build && rojo build default.project.json -o build/EmpireInc.rbxl
lune run tests/integration/ServerSmoke
echo "Tudo certo."
