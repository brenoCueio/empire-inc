# Configuração no Windows, sincronização com o Studio e testes

Guia passo a passo para rodar o Empire Tycoon Inc. no seu PC. Leva uns 15 minutos na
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

### 4.1 Experiência de TESTE (jogar pelo app do Roblox, inclusive no celular)

A TESTE é uma experiência **separada e privada**: dados próprios (`test_`),
botão 🧪 de testes ligado, nunca vista pelo público. Só recebe versões aprovadas
no QA do Studio, a partir da branch `test`.

**Primeira publicação (pelo Studio, sem chave de API):**

1. `git fetch` e `git checkout test` (ou a versão aprovada indicada no STATUS).
2. `rojo build default.project.json -o build/EmpireInc.rbxl` e abra
   `build/EmpireInc.rbxl` no Studio (**não** é o lugar DEV).
3. **Arquivo > Publicar no Roblox como… > Criar nova experiência**, nome
   `Empire Inc. [TESTE]`, dispositivos: Computador, Celular e Tablet.
4. Em **Configurações do jogo**:
   - **Permissões:** Privada.
   - **Lugares > configurar:** Tamanho do servidor = 10.
   - **Segurança:** não precisa ligar "Acesso de API no Studio".
5. Copie o **Universe ID** e o **Place ID** (Creator Hub > experiência).
   Coloque nos dois lugares: `deploy/places.json` (campo `test`) e
   `src/shared/Config/Environment.luau` (`PLACE_IDS.test`). Rode
   `scripts\check.ps1`, faça commit na `test` e no `main`.
6. Gere o arquivo de novo (passo 2) e **Arquivo > Publicar no Roblox** por cima
   da mesma experiência. Agora o HUD mostra "Ambiente: TESTE".

**Jogar no celular:** entre no app do Roblox com a mesma conta. Abra o link da
experiência (`https://www.roblox.com/games/<PlaceId>`) no celular, ou procure em
**Criações**/favoritos. Experiências privadas abrem para o dono e para quem for
adicionado como colaborador ou testador.

**Próximas publicações:** repita os passos 1, 2 e 6, ou use
`scripts\publish-test.ps1` (precisa da chave abaixo). O GitHub também publica
sozinho quando a branch `test` recebe um push com o CI verde, se o secret existir.

**Chave de API (opcional, para publicar por script):**
- Creator Hub > Open Cloud > API Keys: permissão **universe-places /
  universe:publish** só para `Empire Inc. [TESTE]`; nunca inclua a pública.
- Guarde fora do repositório: `%USERPROFILE%\.empire-inc\test-api-key.txt` ou
  o secret `ROBLOX_TEST_API_KEY` no GitHub.

**Amigos:** a experiência continua privada. Adicione-os como colaboradores (ou
pelo recurso de testes da experiência no Creator Hub), nunca deixando pública.

## 5. Sincronizar o código com o Studio

1. Rode `scripts\dev.ps1` (ou `rojo serve`) e deixe a janela aberta.
2. No Studio, com o lugar `Empire Inc. [DEV]` aberto: aba **Plugins > Rojo > Connect**.
3. O código aparece em `ReplicatedStorage.Shared`, `ServerScriptService.Server` e
   `StarterPlayer.StarterPlayerScripts.Client`. Cada arquivo salvo no VS Code
   atualiza o Studio na hora.

Edite sempre os arquivos da pasta `src/`, nunca os scripts dentro do Studio:
o Rojo sobrescreve o que for mudado lá.

## 6. Roteiro de teste da V0.2

Antes: `git pull`, `scripts\dev.ps1` e reconecte o Rojo no Studio (o projeto
agora liga `StreamingEnabled` e cria a pasta `ReplicatedStorage.AssetLibrary`).
Faça cada passo e confira o resultado esperado.

| # | Faça | Resultado esperado |
| --- | --- | --- |
| 1 | **Play** (F5) | Output: `[WorldService] Empire City montada: ... peças, 10 territórios`. Você aparece na frente do seu território (T1 no primeiro teste), com a parcela do meio pavimentada e o resto em gramado com arbustos |
| 2 | Olhe a tela | Cartão com **$5.000,00**, botões Meu território, Construir, Expandir, Mapa e Finanças; minimapa no canto inferior; tutorial "Bem-vindo a Empire City" com **OK** |
| 3 | Clique **OK** e depois **Construir** | Câmera livre de cima. Teste WASD, Q/E, roda do mouse e botão direito arrastando. Barra de baixo com abas Estrutura/Móveis/Decoração e preços |
| 4 | Escolha **Parede** e clique no piso | Fantasma verde vira parede; o saldo cai $60,00; o tutorial some (concluído). Em área de grama o fantasma fica vermelho |
| 5 | Escolha **Piso de madeira** e arraste segurando o clique | Vários pisos em sequência. **R** gira, **X** vende, **C** pinta (escolha cor e material na barra) |
| 6 | Clique em **+$1.000,00 (teste)** várias vezes até passar de $8.000,00 | Saldo sobe |
| 7 | **Expandir** | Parcelas coloridas: dourada (sua), verdes (à venda), cinza (bloqueadas), roxas (premium). Clique numa verde: confirmação com o preço ($7.500,00) |
| 8 | Confirme | A parcela vira piso; o painel mostra o preço da próxima |
| 9 | No painel, **Liberar andar 2** (precisa de $15.000,00) | Andar liberado. Volte a **Construir**, use **▲** (ou PgUp) para o andar 2: objetos pedem piso embaixo |
| 10 | Coloque um **Elevador** no térreo e saia do modo Construir | Chegue perto do elevador: aviso **Usar** (E). Escolha o andar 2 |
| 11 | Clique em **Liberar premium (teste)** | As 16 parcelas roxas e os andares 8 a 10 são liberados (simula os Game Passes, só fora da produção) |
| 12 | **Mapa** (ou tecla M) | Mapa completo com ruas, prédios e territórios (o seu em dourado). Clique na Prefeitura: feixe dourado, alfinete e distância em metros |
| 13 | **Stop** e **Play** de novo | Mesmo saldo, parcelas, andares e construções |
| 14 | **Test > Clients and Servers**, 2 jogadores | Cada um recebe um território diferente; o mapa mostra o nome do outro; ninguém constrói no território do outro |
| 15 | Celular: **Test > Device** | Construir com arrastar/pinça e botão **Colocar**; Expandir com toque |
| 16 | Rode `scripts\check.ps1` | Testes e integração passam e aparece `Tudo certo.` |

Configurações do lugar: **Server Size = 10** (Game Settings → Places).
`StreamingEnabled` já vem ligado pelo Rojo.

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
