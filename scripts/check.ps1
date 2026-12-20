# Roda as mesmas verificações do CI: formatação, lint e testes automáticos.
$ErrorActionPreference = "Stop"
Set-Location (Split-Path -Parent $PSScriptRoot)

Write-Host "==> Formatação (StyLua)" -ForegroundColor Cyan
stylua --check src tests
if ($LASTEXITCODE -ne 0) { Write-Host "Rode 'stylua src tests' para corrigir." -ForegroundColor Yellow; exit 1 }

Write-Host "==> Lint (Selene)" -ForegroundColor Cyan
if (-not (Test-Path "roblox.yml")) { selene generate-roblox-std }
selene src
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "==> Testes automáticos (Lune)" -ForegroundColor Cyan
lune run tests/run
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "==> Monta o jogo (Rojo)" -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path build | Out-Null
rojo build default.project.json -o build/EmpireInc.rbxl
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "==> Teste de integração do servidor" -ForegroundColor Cyan
lune run tests/integration/ServerSmoke
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "Tudo certo." -ForegroundColor Green
