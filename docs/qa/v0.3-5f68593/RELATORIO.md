# QA manual — V0.3 (main 5f68593)

Data: 21/12/2026, das 13h08 às 13h19 (horário de Brasília). Studio no PC do
Breno, lugar "Empire Inc. [DEV]", Rojo 7.8.1 reconectado. O roteiro da V0.3a
(357a3fe) começou e foi trocado no meio pelo da V0.3. A parte da V0.3a que foi
testada está no fim.

Resumo:
- 9 passos OK.
- 1 FALHOU: o custo por minuto da loja aberta não é cobrado.
- 2 não testados: o prompt "Repor" e o FPS com 12 clientes.
- Nenhum erro de script do jogo no Output, e nenhum aviso de `[ShopService]`.

| Passo | Resultado | Capturas |
| --- | --- | --- |
| 1 Menu com Minha loja; painel fechado, nível 1 | OK* | 01 |
| 2 Montar e abastecer demo | OK | 02 |
| 3 Requisitos ✅✅✅, expositores, caixa positivo | OK | 03 |
| 4 Prompt "Repor" perto da prateleira | Não testado | — |
| 5 Clientes entram, compram, fila e saem | OK | 05a, 05b |
| 6 Clientes, vendas, faturamento, nota, XP | OK | 06 |
| 7 Preços ±5%, limites −20% e +40% | OK | 07a, 07b |
| 8 Fechar a loja | OK | 08 |
| 9 Atalho "Comprar mercadoria" | OK | 09 |
| 10 Parar e dar Play mantém o estado | OK | 10 |
| 11 FPS com 12 clientes | Não medido | — |
| 12 iPhone: painel cabe | OK (ressalva) | 12 |
| Custo aberta $/min sai do caixa | **FALHOU** | 06, 08, 10, 12 |
| Hortifrúti estraga a cada 10 min | Não observado | — |

## Detalhes

1. **OK\*.** O menu tem 6 botões, com "Minha loja" no lugar de "Fornecedor".
   O painel abriu com "Fechada" e "Nível 1 (0/100 XP)". Como o perfil já tinha a
   loja montada nos testes anteriores, Porta e Caixa já vinham ✅; só "Produto
   exposto" estava ❌.
2. **OK.** Os avisos apareceram na hora: "Chegou à doca: 5× Macarrão / Biscoito
   / Banana" e "Repôs 490 unidades nos expositores". Não tirei print das
   etiquetas sobre as prateleiras.
3. **OK.** Os três requisitos ficaram ✅. A lista mostra produto e unidades, por
   exemplo "Banana (80/96)". O caixa da loja ficou em $11.887.
5. **OK.**
   - Logo depois de abrir, um cliente entrou pela porta (05a).
   - Em cerca de 2 minutos houve vários clientes dentro da loja (05b).
   - Não vi nenhum travar na porta. Não acompanhei o trajeto até as prateleiras.
6. **OK.** Depois de uns 2 minutos aberta, o painel mostrava:
   - 3 clientes, 12 vendas, 36 unidades vendidas e nenhuma desistência;
   - faturamento de $328, nota ★4.2 e 96 de 100 XP.

   A loja subiu para o nível 2 logo depois. As unidades da lista diminuíram, por
   exemplo Banana 80 → 73.
7. **OK.** Refrigerante: com +5% nove vezes, o preço parou em $8,00 (+40%) e o
   botão desativou. Água: com −5% cinco vezes, parou em $2,00 (−20%) e o botão
   desativou. Os produtos fora do padrão ficam coloridos.
8. **OK.** Depois de fechar, os clientes caíram de 3 para 1 em 40 s, e o 1 que
   ficou terminou a compra (vendas de 18 para 20).
9. **OK.** O botão abre o Centro de distribuição.
10. **OK.** Com a loja aberta, parei e dei Play de novo. Ela voltou "Aberta", no
    nível 2, com as vendas, a nota e o estoque mantidos (10).
    - Na primeira troca de versão (de 80729b3 para 5f68593), a loja aberta voltou
      "Fechada".
    - Não testei de novo.
11. **Não medido.** O Studio desta experiência pede "Confio neste código" na
    Barra de comandos e eu não digito essa frase, então não rodei o contador de
    FPS. Visualmente, com 2 a 3 clientes, não houve travadas.
12. **OK com ressalva.** No iPhone 14, o painel cabe na tela e os botões ficam
    visíveis. A letra fica muito pequena, e o minimapa encosta na borda direita
    do painel.

**Custo aberta — FALHOU.** O painel mostra "Custo aberta: $13,00/min", e as
despesas subiram de $3.113 para $3.139 nos primeiros 2 minutos aberta. Depois
disso pararam em $3.139 por mais uns 5 minutos, ainda com a loja aberta (06, 08,
10, 12). Elas continuaram assim depois de parar e dar Play.

## V0.3a (357a3fe), testada parcialmente antes da troca

- **HUD (00a).** "Ambiente: DEV" fica legível sobre um fundo escuro. O menu tem 6
  botões e não cobre o saldo.
- **Fornecedor (00b).**
  - Mostra cartões com ícone, nome, categoria, tamanho da caixa e custo, além do
    caixa da loja de $0,00.
  - O perfil já tinha a doca, então apareceu "0 de 36" sem aviso, e os passos
    2–3 sem doca não foram testados.
- **Sem caixa na loja: FALHOU.** Cliquei em +1 com o caixa da loja em $0 e nenhum
  aviso apareceu (o pedido foi recusado em silêncio). Na V0.3 os avisos aparecem
  normalmente, então vale conferir esse caso específico.
- **Aporte e pedido (00c).**
  - Aportar $10.000 → caixa da loja $10.000.
  - Pedir +5 refrigerante → caixa da loja $9.712 (−$288), com "chega em 4:57".
- **Depósito cheio (00d).** Com 35 caixas a caminho, o +5 seguinte foi recusado.
  Também não apareceu aviso nesse caso.

## Output

- Nenhum erro de script do jogo.
- Erros do próprio Studio ao carregar o modelo de carro da biblioteca:
  `Failed to fetch TexturePack ... CarA ... Chrome_SA` e
  `ContentId rbxassetid://14922346201 failed: Asset type does not match
  requested type`. O carro aparece mesmo assim.
- `[Rojo-Warn] Disconnected from an error: WebSocket error 400` ao reiniciar o
  `rojo serve`. Reconectou normalmente.
