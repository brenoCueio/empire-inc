# Gera build\EmpireInc.rbxl com todo o código, para abrir no Studio sem sincronização.
Set-Location (Split-Path -Parent $PSScriptRoot)
New-Item -ItemType Directory -Force -Path build | Out-Null
rojo build default.project.json -o build\EmpireInc.rbxl
Write-Host "Gerado: build\EmpireInc.rbxl"
