# QA manual — V0.3b (main 5ba1b5b): missões e picape

Data: 21/12/2026, das 14h05 às 14h10 (horário de Brasília). Studio no PC do
Breno, lugar DEV. **Não publiquei na TESTE**, porque `scripts\check.ps1` falha
neste commit (veja abaixo).

## scripts\check.ps1 — FALHOU

O teste falha tanto na `main` (5ba1b5b) quanto no merge `main → test`:

    FALHA retirada volta para a carteira
    Fumaça do servidor: 108 ok, 1 falha(s)

O teste está em `tests/integration/ServerSmoke.luau:773`. Ele espera
`personal.cash == personalAfterFund + 1000 - 288` depois da retirada.

Hipótese, ainda não confirmada: a missão "faça um pedido" (V0.3e) agora paga
uma recompensa na carteira, e o valor esperado do teste não conta com ela. Se for
isso, basta atualizar o teste. O jogo não mostrou erro.

O merge `main → test` foi desfeito localmente e não foi enviado.

## Roteiro

| Passo | Resultado | Capturas |
| --- | --- | --- |
| 1 Perfil migra para v9 sem erro | OK | 01 |
| 2 Missão 1/9 e recompensa do 1º pedido | Não testável neste perfil | 01 |
| 3 Missões avançam com a demo | Não testável neste perfil | — |
| 4 Modo Entrega/Picape muda o preço | OK | 04a, 04b |
| 4 Título no iPhone | Não testado | — |
| 5 Chamar picape e dirigir | Parcial | 05a–05d |
| 6 Carregar no pátio do CD | Não testado | — |
| 7 Carregar longe do pátio recusa | OK | 07 |
| 8 Descarregar na doca / caçamba vazia | Não testado | — |
| 9 Carga continua depois de sair | Não testado | — |
| 10 2º jogador tirado do banco | Não testado | — |

**1 — OK.** Sem erro no Output. O cartão de missão aparece embaixo no centro.
Como o perfil já tinha loja, pedidos e vendas, a migração já chegou em
"Missão 8/9: Venda 500 unidades (161/500)". O saldo pessoal foi de $4.560 para
$13.814, o que parece ser as recompensas das missões já cumpridas.

**4 — OK.** O botão "Entrega (+15%, 5 min)" / "Picape (preço de tabela)"
alterna o modo: refrigerante de $58 para $50, água de $29 para $25 e arroz de
$202 para $175.

**7 — OK.** Antes de chamar a picape, "Carregar +5" mostra "Chame a picape
primeiro (painel do fornecedor)". Não testei o caso da picape longe do pátio.

**5 — Parcial.**
- O botão "Chamar picape" fecha o painel e avisa "Sua picape está na rua em
  frente ao terreno". A picape azul aparece lá (05a).
- Andando até ela, o boneco senta no banco (05b).
- W anda para frente (05c) e S dá ré (05d), estável, sem capotar.
- Não testei as curvas. A minha ferramenta só segura uma tecla por vez, e
  virar exige W + A/D juntos.
- O prompt "Descarregar (E)" aparece mesmo com o jogador sentado ao volante.

**Detalhes visuais:** o emoji da picape não aparece nos botões "Chamar picape" e
"Picape (preço de tabela)", que mostram um quadrado vazio no lugar.

FPS: não medido (a Barra de comandos pede "Confio neste código"). Ao dirigir,
não houve travadas visíveis.

## Output

Nenhum erro vermelho durante o teste.