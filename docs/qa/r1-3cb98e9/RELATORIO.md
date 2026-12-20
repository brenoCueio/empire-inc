# QA manual — main 3cb98e9 (R1 + início do R3)

Data: 20/12/2026. Studio no PC do Breno, Rojo 7.8.1, experiência DEV local (place
salvo em arquivo). Capturas nesta pasta. As capturas do hotfix anterior (068cc40)
estão em `../v0.2-r0/`.

Resumo: 9 OK, 5 FALHOU. Os dois problemas mais graves são os modelos importados
deitados ou achatados (casa C e itens da aba Loja) e os carros, que não aparecem.

| Passo | Resultado | Capturas |
| --- | --- | --- |
| 1 HUD | FALHOU (leve) | 01a, 01b |
| 2 Placas | OK (com ressalva) | ../v0.2-r0/02* , 11-replay |
| 3 Construir | FALHOU | 03a, 03b, 04a, 04b |
| 4 Colocar, mover, duplicar, arrastar | OK (com ressalvas) | 04c, 04d |
| 5 Andar 2 | OK | 05-andar2-grade |
| 6 Sair do Construir | OK | (ver 11-replay) |
| 7 Expandir | OK | ../v0.2-r0/07* |
| 8 Mapa | FALHOU (leve) | 08-mapa-sobreposto |
| 9 Elevador | OK | ../v0.2-r0/09* |
| 10 Menus | OK | 10-financas |
| 11 Parar e jogar de novo | OK | 11-replay |
| 12 Dois jogadores | OK | 12a, 12b |
| 13 iPhone 14 e iPad | FALHOU | 13a–13d |
| 14 Cidade | FALHOU | 14a–14e |
| Extra FPS e memória | OK | extra-fps-memoria |

## Detalhes

**1 HUD — FALHOU (leve).** Menu de ícones à esquerda, saldo no topo e minimapa
embaixo à direita aparecem e estão alinhados. A pílula "Diamantes:" é curta e
corta o valor; às vezes o "0" vaza para fora. O rótulo "Ambiente: DEV" é minúsculo.

**2 Placas — OK.** "TERRENO 1 / SEU TERRITÓRIO" legível de frente e de trás. O
poste ainda cobre parte do endereço ("Montanh▌s").

**3 Construir — FALHOU.** Barra no topo (Modo Construção, Andar, saldo, itens,
Sair), ferramentas à esquerda, setas de andar à direita e painel com 6 abas
funcionam. Problemas:
- Na aba Loja, balcão, prateleira, gôndola e caixa aparecem como miniaturas
  minúsculas (a câmera da miniatura não enquadra o modelo).
- Os modelos importados ficam achatados ou deitados no terreno. Medidas no
  Studio (largura, altura, profundidade em studs): balcão 8 × 1,76 × 4,
  prateleira 8 × 3,0 × 4, geladeira 4 × 2,3 × 4, caixa 12 × 1,76 × 4. Uma
  geladeira deveria ter uns 7 de altura. Ver 04b.
- A grade não aparece nas parcelas do andar 1 (o piso de ladrilhos é claro e a
  grade some). No andar 2 a grade aparece bem (05).
- O título do painel de detalhe corta ("Escolha um item no...").

**4 Colocar, mover, duplicar, arrastar — OK com ressalvas.** Mover (M): clicar no
item e no destino moveu a prateleira (04c). Duplicar (F): clicar num piso de
madeira escolheu o mesmo item e o clique seguinte colocou outro (−$30). Arrastar
com o botão segurado colocou só o piso inicial e o final (04d); arrasto rápido
pula as células do meio. Vale preencher a linha entre as células. Esc para
cancelar o Mover não foi testado.

**5 Andar 2 — OK.** No andar 1, a laje do andar 2 aparece quase transparente. No
andar 2, a grade aparece e os itens do andar 1 ficam visíveis embaixo.

**6 Sair do Construir — OK.** A câmera volta ao personagem e ele anda.

**7 Expandir — OK** (testado no 068cc40). Compra com confirmação, câmera volta.
Os rótulos "Expansão Premium" se sobrepõem.

**8 Mapa — FALHOU (leve).** Ruas, territórios (1 Você, outros Livre) e locais
aparecem. O HUD cobre o título do mapa, a lista de jogadores cobre o botão
Fechar, e os nomes nas bordas são cortados ("GARAGEM & CONCESSIO",
"RO DE DISTRIBUIÇÃO").

**9 Elevador — OK** (068cc40). O aviso "Usar" fica visível atrás do painel.

**10 Menus — OK.** Finanças abre e fecha. Não há Loja, Ajuda ou PT/EN no HUD do
jogo; o idioma segue o do Roblox. Nada travou.

**11 Parar e jogar de novo — OK.** Saldo, parcelas e construções voltaram. Sem
trava de sessão desta vez. Obs.: Shift+F5 no Studio para o teste (não mostra
FPS); usei o Command Bar para medir.

**12 Dois jogadores — OK.** Player1 ficou com o território 2 e Player2 com o 1;
o ranking mostra os dois com $5.000. O clique fora da parcela própria não
colocou nada; dentro colocou (−$30). O PlaceItem só aceita células da grade do
próprio jogador, então não dá para construir no território de outro. Não testei
o envio forjado de remotes porque o Studio pede a frase de segurança no Command
Bar do cliente, que não posso confirmar.

**13 iPhone 14 e iPad — FALHOU.**
- iPhone 14: HUD e menu muito pequenos (alvos de toque abaixo de 44 px); os
  botões de teste ficam sobre o joystick; o minimapa ocupa muito da tela.
- O joystick continua visível no Construir e cobre ferramentas e catálogo.
- iPad: o botão de pular fica sobre o minimapa.

**14 Cidade — FALHOU.**
- Praça com bancos e arbustos importados (14a): OK.
- Casas: A e B de pé, mas a casa C (DogeABit, 9 cópias) está deitada de lado
  (14b, 14c).
- Carros: `Workspace.City.ParkedCars` tem 0 filhos; nenhum carro foi colocado.
- Vista de cima de dia (14d) e de noite (14e): a névoa clara esconde a cidade de
  longe e continua azul-clara à noite.
- Peças: servidor 12.050 BaseParts no Workspace; cliente 3.766 (streaming
  ligado); o log diz "Empire City montada: 3453 peças".

**Extra — OK.** 1 jogador: 60 FPS (RenderStepped, 5 s). Memória total do Studio
3.223 MB (inclui o editor, não só o jogo). 8.252 instâncias no Workspace do
cliente.

## Provável causa dos modelos deitados

`AssetLibrary.place` usa a orientação de `GetBoundingBox()`, que segue a
PrimaryPart do modelo. Quando ela está girada (casa C, itens da Loja), forçar a
caixa a ficar de pé deita o modelo, e o `fit` encolhe pela medida errada.
Sugestão: calcular a caixa alinhada ao mundo (sem a rotação da PrimaryPart) ou
guardar uma rotação de correção por asset em `Assets.luau`.

## Output

Nenhum erro de script do jogo durante os testes. Avisos vistos:
- `[Rojo-Warn] Instance ... not found in InstanceMap during sync replacement`
  (5x), na troca de commit com o Rojo antigo. Reiniciei o Rojo e sumiram.
- "Clipboard text is not valid JSON" — vem de um Ctrl+V meu no viewport, não do
  jogo.
