# Empire Tycoon Inc. - configuração automática no Windows.
# Rode com: clique duplo em setup.cmd (na raiz do projeto)
# ou:       powershell -ExecutionPolicy Bypass -File scripts\setup.ps1
#
# O que faz:
#   1. Confere o Git.
#   2. Instala o Rokit (gerenciador de ferramentas) se ainda não existir.
#   3. Instala as versões exatas de rojo, selene, stylua, lune e wally (rokit.toml).
#   4. Instala o plugin do Rojo no Roblox Studio.
#   5. Roda as verificações e os testes automáticos.

$ErrorActionPreference = "Stop"
Set-Location (Split-Path -Parent $PSScriptRoot)

function Step($text) { Write-Host "`n==> $text" -ForegroundColor Cyan }

Step "Conferindo o Git"
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host "Git não encontrado. Instale em https://git-scm.com/download/win e rode de novo." -ForegroundColor Red
    exit 1
}
git --version

Step "Conferindo o Rokit"
$rokitBin = Join-Path $env:USERPROFILE ".rokit\bin"
if (-not (Get-Command rokit -ErrorAction SilentlyContinue)) {
    Write-Host "Instalando o Rokit (instalador oficial)..."
    Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression
    $env:Path = "$rokitBin;$env:Path"
}
rokit --version

Step "Instalando as ferramentas do projeto (rokit.toml)"
rokit install --no-trust-check
$env:Path = "$rokitBin;$env:Path"

Step "Instalando o plugin do Rojo no Roblox Studio"
rojo plugin install

Step "Gerando a biblioteca do Roblox para o Selene"
selene generate-roblox-std

Step "Rodando verificações e testes"
& (Join-Path $PSScriptRoot "check.ps1")

Write-Host "`nPronto! Agora rode: scripts\dev.ps1  (ou: rojo serve)" -ForegroundColor Green
Write-Host "Depois, no Roblox Studio: aba Plugins > Rojo > Connect." -ForegroundColor Green
