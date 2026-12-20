# Publica o jogo na experiência de TESTE (Empire Inc. [TESTE]) pelo Open Cloud.
# NUNCA publica na produção: o script só conhece o alvo "test".
#
# Uso: scripts\publish-test.ps1
# Precisa:
#   - deploy\places.json com test.universeId e test.placeId preenchidos;
#   - a chave de API (permissão universe:publish SÓ para a experiência de TESTE) em
#     uma destas opções (nunca dentro do repositório):
#       variável de ambiente EMPIRE_TEST_API_KEY, ou
#       arquivo %USERPROFILE%\.empire-inc\test-api-key.txt

$ErrorActionPreference = "Stop"
Set-Location (Split-Path -Parent $PSScriptRoot)

$places = Get-Content "deploy\places.json" -Raw | ConvertFrom-Json
$placeId = [int64]$places.test.placeId
$prodPlaceId = [int64]$places.prod.placeId
if ($placeId -eq 0) {
    Write-Host "Preencha test.placeId em deploy\places.json (veja docs\SETUP_WINDOWS.md)." -ForegroundColor Red
    exit 1
}
if ($prodPlaceId -ne 0 -and $placeId -eq $prodPlaceId) {
    Write-Host "Bloqueado: o alvo de teste é igual à produção." -ForegroundColor Red
    exit 1
}

$apiKey = $env:EMPIRE_TEST_API_KEY
$keyFile = Join-Path $env:USERPROFILE ".empire-inc\test-api-key.txt"
if (-not $apiKey -and (Test-Path $keyFile)) { $apiKey = (Get-Content $keyFile -Raw).Trim() }
if (-not $apiKey) {
    Write-Host "Chave de API não encontrada. Salve em $keyFile" -ForegroundColor Red
    exit 1
}

Write-Host "==> Verificações e testes" -ForegroundColor Cyan
& (Join-Path $PSScriptRoot "check.ps1")
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "==> Gerando o arquivo do jogo" -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path build | Out-Null
rojo build default.project.json -o build\EmpireInc.rbxl
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "==> Publicando na experiência de TESTE ($placeId)" -ForegroundColor Cyan
# O JSON vai num arquivo para não depender de como o PowerShell passa aspas ao curl.
$requestFile = "build\publish-request.json"
Set-Content -Path $requestFile -Encoding ascii -Value "{""assetId"": $placeId, ""assetType"": ""Place"", ""published"": true}"
$response = curl.exe --silent --show-error --fail-with-body --request PATCH `
    "https://apis.roblox.com/assets/v1/assets/$placeId" `
    --header "x-api-key: $apiKey" `
    --form "request=<$requestFile" `
    --form "fileContent=@build/EmpireInc.rbxl;type=application/octet-stream"
if ($LASTEXITCODE -ne 0) { Write-Host $response -ForegroundColor Red; exit 1 }

$operation = ($response | ConvertFrom-Json).path
for ($i = 0; $i -lt 30; $i++) {
    Start-Sleep -Seconds 2
    $status = curl.exe --silent --show-error "https://apis.roblox.com/assets/v1/$operation" --header "x-api-key: $apiKey" | ConvertFrom-Json
    if ($status.done) {
        if ($status.error) { Write-Host ($status.error | ConvertTo-Json) -ForegroundColor Red; exit 1 }
        Write-Host "Publicado na experiência de TESTE. Versão: $($status.response.revisionId)" -ForegroundColor Green
        exit 0
    }
}
Write-Host "A publicação não terminou em 60 s; confira no Creator Hub." -ForegroundColor Yellow
