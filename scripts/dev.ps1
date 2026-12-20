# Liga a sincronização com o Roblox Studio. Deixe esta janela aberta enquanto trabalha.
# No Studio: abra um lugar de DESENVOLVIMENTO > aba Plugins > Rojo > Connect.
Set-Location (Split-Path -Parent $PSScriptRoot)
rojo serve default.project.json
