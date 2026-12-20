# Configuração no Windows, sincronização com o Studio e testes

Guia passo a passo para rodar o Empire Inc. no seu PC. Leva uns 15 minutos na
primeira vez.

## 1. O que instalar antes

| Programa | Para quê | Onde |
| --- | --- | --- |
| Roblox Studio | Testar o jogo | [create.roblox.com](https://create.roblox.com/) |
| Git for Windows | Baixar e enviar o código | [git-scm.com/download/win](https://git-scm.com/download/win) |
| VS Code (recomendado) | Editar o código | [code.visualstudio.com](https://code.visualstudio.com/) |

No VS Code, instale as extensões **Luau Language Server**, **Selene** e **StyLua**.

## 2. Baixar o projeto

Recomendado: guardar o projeto no HD externo, dentro da pasta `Roblox Servidor`.
Os scripts nunca usam caminhos fixos nem letra de unidade, então tanto faz se o
HD aparece como `D:` num computador e `E:` no outro.

Abra o PowerShell dentro de `Roblox Servidor` (no Explorador de Arquivos:
clique com o botão direito na pasta > **Abrir no Terminal**) e rode:

```powershell
git clone https://github.com/brenoCueio/empire-inc.git
cd empire-inc
```

O Git vai pedir login no GitHub na primeira vez (uma janela do navegador abre).

## 3. Configuração automática

Faça isto **uma vez em cada computador** (as ferramentas ficam instaladas no
usuário do Windows de cada PC, e o código fica no HD ou no GitHub).


Dê **dois cliques em `setup.cmd`** (na raiz do projeto). Ele:

1. confere o Git;
2. instala o **Rokit** (gerenciador de ferramentas), se ainda não tiver;
3. instala as versões exatas de Rojo, Selene, StyLua, Lune e Wally (`rokit.toml`);
4. instala o **plugin do Rojo** no Roblox Studio;
5. roda as verificações e os testes automáticos.

Se aparecer "rokit não é reconhecido", feche e abra o PowerShell (ou o
`setup.cmd`) de novo: o instalador acabou de mudar o PATH.

## 4. Criar a experiência de desenvolvimento (uma vez só)

O jogo público nunca é usado para desenvolver. Crie uma experiência separada:

1. No Roblox Studio: **File > New > Baseplate**.
2. **File > Publish to Roblox As...** com o nome `Empire Inc. [DEV]`, deixando a experiência **privada**.
3. **Home > Game Settings > Security** e ligue **Enable Studio Access to API Services** (necessário para salvar dados no Studio).
4. Salve o arquivo do lugar onde preferir (fora da pasta do projeto).

A experiência de **TESTE** (`Empire Inc. [TESTE]`) é criada do mesmo jeito antes
do beta. Depois, coloque os PlaceIds dela e da produção em
`src/shared/Config/Environment.luau`. A experiência pública só é criada e
publicada pelo dono.

## 5. Sincronizar o código com o Studio

1. Rode `scripts\dev.ps1` (ou `rojo serve`) e deixe a janela aberta.
2. No Studio, com o lugar `Empire Inc. [DEV]` aberto: aba **Plugins > Rojo > Connect**.
3. O código aparece em `ReplicatedStorage.Shared`, `ServerScriptService.Server` e
   `StarterPlayer.StarterPlayerScripts.Client`. Cada arquivo salvo no VS Code
   atualiza o Studio na hora.

Edite sempre os arquivos da pasta `src/`, nunca os scripts dentro do Studio:
o Rojo sobrescreve o que for mudado lá.

## 6. Roteiro de teste da Etapa 0

Faça cada passo e confira o resultado esperado.

| # | Faça | Resultado esperado |
| --- | --- | --- |
| 1 | **Play** (F5) | No Output: `[DataService] ambiente: dev` e `[Empire Inc.] servidor iniciado`. No canto da tela: Patrimônio E$ 5.000, Diamantes 0, Ambiente: DEV e o botão verde |
| 2 | Clique em **+E$ 1.000 (teste)** | Patrimônio passa para E$ 6.000 |
| 3 | **Stop** e **Play** de novo | Continua E$ 6.000 (dados salvos) |
| 4 | Aba **Test > Clients and Servers**, 2 jogadores, **Start** | Cada jogador tem o próprio patrimônio; clicar num não muda o outro |
| 5 | Na janela de um jogador, na **Command Bar**: `game.ReplicatedStorage.Remotes.DevCommand:FireServer("addCash", -500)` | Nada muda; o Output do servidor mostra `[Security] ... argumentos inválidos` |
| 6 | Na mesma Command Bar: `for i = 1, 50 do game.ReplicatedStorage.Remotes.DevCommand:FireServer("addCash", 1) end` | O saldo sobe só uns poucos E$, não 50: o limite de taxa bloqueou o resto e o Output mostra `limite de taxa` |
| 7 | Rode `scripts\check.ps1` | `Resultado: 49 passaram, 0 falharam` e `Tudo certo.` |

Se algum resultado for diferente, copie o Output do Studio e mande para o
agente que está desenvolvendo.

## 7. Rotina do dia a dia

```powershell
git pull                 # pega as novidades
scripts\dev.ps1          # liga a sincronização
# ... testa no Studio ...
scripts\check.ps1        # formatação, lint e testes antes de enviar
git add -A
git commit -m "Descreva o que mudou"
git push
```

## 8. Trabalhar em dois computadores

O **GitHub é a fonte principal**: o que não foi enviado com `git push` não
existe para o outro computador nem para outra IA.

| Quando | Faça |
| --- | --- |
| Ao começar a trabalhar em qualquer PC | `git pull` |
| Ao terminar (ou antes de trocar de PC) | `scripts\check.ps1`, depois `git add -A`, `git commit -m "..."` e `git push` |
| PC novo | Passos 1 a 3 deste guia; o resto vem do GitHub |

Se o HD externo for usado nos dois PCs, ainda assim faça `git push` ao terminar:
assim o progresso fica salvo mesmo se o HD se perder.

Para continuar com outra IA (Codex, outro chat do Claude), basta apontar para
este repositório: o `AGENTS.md` explica as regras e o `STATUS.md` diz onde o
projeto parou.

## Problemas comuns

| Mensagem | Solução |
| --- | --- |
| `You must publish this place to the web to access DataStore` | Faça o passo 4 (publicar a experiência DEV e ligar o acesso às APIs) |
| `rokit`, `rojo` ou `lune` "não é reconhecido" | Feche e abra o terminal; se continuar, rode `setup.cmd` de novo |
| Rojo não conecta | Confira se `scripts\dev.ps1` está aberto e se a porta 34872 não está em uso |
| `running scripts is disabled on this system` | Use o `setup.cmd` ou rode com `powershell -ExecutionPolicy Bypass -File scripts\setup.ps1` |
| "Seus dados ainda estão sendo salvos em outro servidor" | Normal se você reabriu o teste muito rápido; espere 1 minuto |
