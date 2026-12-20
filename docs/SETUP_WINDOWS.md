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
4. Em **Game Settings > Places**, abra o lugar e ponha **Server Size = 10** (o mesmo valor de `MAX_PLAYERS` em `src/shared/Config/Game.luau`). Faça o mesmo nas experiências de TESTE e produção.
5. Salve o arquivo do lugar onde preferir (fora da pasta do projeto).

A experiência pública só é criada e publicada pelo dono.

### 4.1 Experiência de TESTE (para jogar com amigos pelo app do Roblox)

Faça uma vez, quando a V0.1 passar no roteiro da seção 6:

1. Repita os passos 1 e 2 acima com o nome `Empire Inc. [TESTE]`, também **privada**.
2. No [Creator Hub](https://create.roblox.com/dashboard/creations), abra a
   experiência e copie o **Universe ID** (na página da experiência) e o
   **Place ID** (em **Places**).
3. Coloque os dois números em `deploy/places.json` (campo `test`) **e** em
   `src/shared/Config/Environment.luau` (`PLACE_IDS.test`). Um teste automático
   confere que os dois arquivos batem e que TESTE nunca é igual à produção.
4. Crie uma chave em **Creator Hub > Open Cloud > API Keys**:
   - permissão **universe-places / universe:publish**, adicionando **só** a
     experiência `Empire Inc. [TESTE]`;
   - nunca inclua a experiência pública na chave.
5. Guarde a chave **fora do repositório**, de um destes jeitos:
   - arquivo `%USERPROFILE%\.empire-inc\test-api-key.txt` (para publicar do seu PC);
   - secret `ROBLOX_TEST_API_KEY` no GitHub (**Settings > Secrets and variables >
     Actions**), para o GitHub publicar sozinho a cada versão aprovada no CI.
6. Publicar: `scripts\publish-test.ps1`. Ele roda todas as verificações antes e
   recusa publicar se o alvo não estiver configurado ou se for igual à produção.
7. Acesso dos amigos: a experiência continua privada. O Roblox muda essas opções
   com frequência; hoje há duas saídas, que vamos confirmar juntos quando chegar a
   hora: adicionar os amigos como colaboradores, ou usar o recurso de testes
   fechados (betas) da experiência no Creator Hub.

## 5. Sincronizar o código com o Studio

1. Rode `scripts\dev.ps1` (ou `rojo serve`) e deixe a janela aberta.
2. No Studio, com o lugar `Empire Inc. [DEV]` aberto: aba **Plugins > Rojo > Connect**.
3. O código aparece em `ReplicatedStorage.Shared`, `ServerScriptService.Server` e
   `StarterPlayer.StarterPlayerScripts.Client`. Cada arquivo salvo no VS Code
   atualiza o Studio na hora.

Edite sempre os arquivos da pasta `src/`, nunca os scripts dentro do Studio:
o Rojo sobrescreve o que for mudado lá.

## 6. Roteiro de teste da V0.1

Faça cada passo e confira o resultado esperado.

| # | Faça | Resultado esperado |
| --- | --- | --- |
| 1 | **Play** (F5) | No Output: `[DataService] ambiente: dev` e `[Empire Inc.] servidor iniciado`. Você nasce na praça central com a fonte e o totem EMPIRE INC. |
| 2 | Olhe a tela | Cartão no canto com E$ 5.000, Diamantes 0 e Ambiente: DEV. No topo, o tutorial "Escolha seu terreno" e uma seta dourada saindo do personagem |
| 3 | Siga a seta até uma placa dourada | A placa diz "À venda" e "Grátis". Ao chegar perto aparece o aviso "Pegar este terreno" (segure E, ou toque no celular) |
| 4 | Segure **E** | Aviso de terreno conquistado; a placa passa a mostrar seu nome; a seta some; o tutorial mostra a mensagem de boas-vindas com **OK** |
| 5 | Tente pegar outro terreno | Não aparece mais o aviso "Pegar este terreno" (limite de 1 terreno na V0.1) |
| 6 | Clique em **Finanças** | Painel com patrimônio pessoal, caixa das empresas, faturamento, despesas e lucro (empresas ainda vazias) |
| 7 | Clique em **+E$ 1.000 (teste)** | Patrimônio passa para E$ 6.000 |
| 8 | Ande para longe e clique em **Meu terreno** | Você é levado para a frente do seu terreno |
| 9 | **Stop** e **Play** de novo | Continua E$ 6.000, o terreno é seu e você nasce na frente dele |
| 10 | Aba **Test > Clients and Servers**, 2 jogadores, **Start** | Cada um tem seu dinheiro; um não consegue pegar o terreno do outro |
| 11 | Na Command Bar de um jogador: `game.ReplicatedStorage.Remotes.DevCommand:FireServer("addCash", -500)` | Nada muda; o Output do servidor mostra `[Security] ... argumentos inválidos` |
| 12 | Celular: **Test > Device** e escolha um celular | Botões grandes e legíveis; dá para pegar o terreno tocando no aviso |
| 13 | Rode `scripts\check.ps1` | Testes automáticos e o teste de integração passam e aparece `Tudo certo.` |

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
