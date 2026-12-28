# QA visual — V50-b, elevador (8fc48ba)

Data: 28/12/2026, 10h32–10h41 (Brasília). Studio no PC da empresa, lugar DEV,
um jogador. Mesmo método do [relatório v50-a](../v50-a/RELATORIO.md): cliques
automatizados, comandos só para ler valores e levar o meu personagem.

Verificações automáticas em 8fc48ba: 176 de unidade e 138 do servidor, tudo certo.

## Resultado

O transporte funciona. **A animação do elevador está quebrada** e a fila com
visitantes não existe no código atual.

| Passo | Resultado | Capturas |
| --- | --- | --- |
| 1 Elevador no térreo, andar 3 liberado e com piso | OK (liberei também o andar 4 com um clique a mais) | — |
| 2 Faixa azul de desembarque no Construir | OK para a faixa; o texto "Desembarque" não ficou legível nos prints | 2-faixa-desembarque |
| 3 Ir ao 3º andar com a caixa na mão | OK: 6,1 s entre o clique e o aviso "3º andar."; a caixa (água, 12 un.) continuou na mão. A volta ao térreo também funcionou | 3-escolha-do-andar, 3-chegada-3-andar |
| 4 Dois jogadores chamando juntos | **Pendente** na tela. Pelo código não acontece, ver problema 2 | — |
| 5 Chamar e sair de perto | OK: "Você saiu da parada e o elevador seguiu sem você", sem teleporte | 5-saiu-da-parada |
| 6 Objeto na saída do 3º andar | OK: chamada recusada. O 2º andar, sem piso, também foi recusado | 6-mesa-na-saida, 6-bloqueado, 6-sem-piso |
| 7 Painel com o andar e porta deslizando | **Falhou**: a porta desliza, mas sai do lugar; o painel fica sempre em "1" | 7-porta-desliza |

## Problemas encontrados

1. **Cabine e portas saem do lugar e não voltam.** A cada viagem a origem muda.
   Com a cabine no térreo, a peça estava na altura 241 em vez de 1,5; na viagem
   seguinte, com a cabine no 3º andar, em 289 em vez de ~25,5. As portas ficaram
   ao lado do elevador e o painel não mudou de "1". Suspeita, lendo
   `ElevatorController.luau:131`: a tabela `anims` é fraca por Instance, a
   entrada é descartada e a posição de repouso é refeita com a peça já
   deslocada. Isso não foi provado.
2. **Visitante não usa o elevador.** `useElevator` procura o elevador só na
   planta de quem chamou. Por isso a mensagem "Elevador ocupado. 1 na sua
   frente" não tem como aparecer hoje.
3. Durante a viagem o jogador fica parado no andar de origem e só no fim aparece
   no destino.
4. Ao colocar a mesa bem na saída, o Construir não avisou que o desembarque
   ficaria bloqueado.
5. Com uma caixa na mão, o botão "Largar caixa" cobre parte do catálogo do
   Construir.

## Pendente

- Teste com 2 clientes: exige mais memória livre do que este PC tinha.
- Repetir os passos 3 e 7 depois da correção da animação.
