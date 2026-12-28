# QA visual — V50-a (ca570db, reteste em ff92f4a, app na rev. 25)

Data: 28/12/2026, 9h36–10h49 (Brasília). Studio no PC da empresa, lugar DEV,
um jogador, com o Rojo servindo a branch `test`. App Roblox na experiência
privada TESTE. Produção não foi tocada.

## Como foi testado

- Cliques e teclas automatizados no Studio e no app, com prints da tela.
- No Studio, usei a barra de comandos só para **ler** valores (saldo, estoque,
  distâncias, avisos), mover a câmera e levar o meu personagem de um lugar a
  outro. Nenhum valor do jogo foi alterado por comando.
- "OK" significa que vi o resultado na tela ou nos valores lidos. O que não vi
  está como **pendente**.

## Verificações automáticas

| Versão | Resultado |
| --- | --- |
| ca570db | tudo certo, 119 do servidor |
| ff92f4a | 170 unidade e 137 do servidor ok; **Selene falhou** (variável `top` repetida em BuildController), corrigido em 67365c5 |
| 8fc48ba | tudo certo: 176 unidade e 138 do servidor |

## Roteiro

| Passo | Resultado | Capturas |
| --- | --- | --- |
| a / 15 Nome, ambiente e revisão no app | OK: "Empire Tycoon Inc. · TEST · **rev. 25**" (o jogo escreve TEST, não TESTE) | app-rev25 |
| b Personagem livre ao nascer | Parcial: livre com a demo já salva. Demo nova em perfil novo: **pendente** | b-nasce-livre |
| c "Repor (E)" some no Construir e volta | OK | c-prompt-antes, c-prompt-construir, c-prompt-depois |
| d Janela dupla no lugar de 2 paredes | OK: aviso, cobrou $80, as 2 paredes saíram | d-janela-aviso, d-janela-trocada |
| e Vidro fumê, tijolo e aço escovado salvos | OK, inclusive depois de sair e voltar | e-acabamentos, e-acabamentos-salvos |
| f / 12 Dinheiro só com o cliente no caixa | OK em ff92f4a: cerca de 25 vendas a 0,7–1,0 stud do caixa. Em ca570db houve 2 vendas longe (11,9 e 9,7 studs) | f-venda-no-caixa |
| 12 Cliente escolhe só ao chegar à prateleira | OK sem obstáculos (3,8–4,6 studs). Falha com parede no meio, ver problema 2 | — |
| g Sobra volta ao depósito; largar caixa | OK, nenhuma unidade perdida | g-expositor-cheio, g-sobra-na-mao |
| h Estoque muda só quando o funcionário chega | OK (4,1–5,3 studs do destino) | — |
| i Parede no caminho do repositor | OK: desistiu a cada ~17 s, porta-paletes 20 e expositor 65 parados; sem a parede, entregou 65 → 75 | i-paredes-no-caminho |
| 11 Portas de parede deslizam | OK na porta dupla, com jogador e cliente. Porta simples: **pendente** | 11-porta-fechada, 11-porta-jogador, 11-porta-cliente |
| 13 Desfazer e refazer | OK em ff92f4a pelos botões; OK no app com Ctrl+Z e Ctrl+Y (preço cheio de volta) | r-desfazer-janela, r-venda-desfeita |
| 14 Braços à frente com caixa | OK no repositor. Estoquista de perto com caixa: **pendente** | 14-repositor-caixa |
| j Output sem erro vermelho | OK, nenhum erro de script. Um aviso amarelo na 8fc48ba: "volta da loja demorou 638 ms" | — |

Defeitos vistos em ca570db e já corrigidos: p-avisos-0-de-9,
13-desfazer-janela-ca570db e 13-desfazer-venda-ca570db.

## Reteste das correções (ff92f4a)

| Item | Resultado |
| --- | --- |
| Avisos "Repor (E)" ao entrar | OK em 2 entradas: 9 de 9 e depois 11 de 11 (em ca570db era 0 de 9 na primeira). Terceira entrada: **pendente**. Fui a 2.750 studs e voltei com 11 de 11, mas as peças não chegaram a sair da memória, então a volta pelo streaming **não foi exercitada** |
| Desfazer a janela | OK: voltam as 2 paredes, com a cor, e exatamente $80 |
| Vender e desfazer | OK: o saldo volta igual e repetir não dá ganho |
| Cliente que não chega ao caixa | OK: com o caixa cercado, nenhuma venda por ~50 s |
| Textos Desfazer, Refazer e X; ícone de Escadas; 2 linhas de cor | OK |
| Painel de acabamentos em português | **Falhou**: abre em inglês no Studio e no app |

Novidades vistas: favoritos, busca, máquina de café, vitrine de salgados,
fornecedor com a linha Cafeteria, produto fixo no expositor e Finanças por
negócio. Funcionam (n-cafe-e-salgados, n-produto-fixo, n-fornecedor-cafeteria,
n-financas-por-negocio).

## Problemas encontrados

1. **Painel de acabamentos em inglês** com o jogo em português
   (app-acabamentos-em-ingles). Os textos são montados antes de o idioma chegar.
2. **Cliente compra através da parede:** com paredes na frente, um cliente
   parou a 7,6 studs da prateleira, do outro lado, e levou os produtos. Com o
   caixa cercado, uma venda saiu a 3,4 studs, também através da parede.
3. **Progresso perdido ao parar o Play no Studio:** nas 3 vezes medidas sumiu o
   que veio depois do último salvamento (até ~70 s). No app, uma medição: mudei
   a planta, fechei o jogo em cerca de 3 s e tudo voltou salvo
   (app-salvou-ao-sair). A correção 8529644 ainda não foi reconferida.
4. A compra de café entra como despesa do Varejo, então a Cafeteria mostra
   lucro igual ao faturamento.
5. Em Finanças, todas as linhas de "Últimas movimentações" dizem "Movimentação".
6. Visual: aviso de posição cortado ("Gire com R ou"); ícone de Vender escuro
   até ser selecionado; aviso cobre o botão "Abrir empresa"; o nome do jogo fica
   parcialmente atrás do menu na janela menor do Studio.

## Pendente

- Demo nova em perfil novo e teste com 2 jogadores: este PC tem 8 GB e estava
  com menos de 1 GB livre, sem espaço para abrir mais Studios.
- Porta simples, estoquista de perto com caixa, volta pelo streaming e a
  terceira entrada.
- **Breno testa:** celular e outra conta.

## Estado deixado

- DEV (perfil de teste): café e vitrine de salgados, elevador, andares 3 e 4
  liberados, paredes e janela de teste no quintal e empresa aberta.
- TESTE: a planta ficou como estava. O saldo mudou poucos dólares pelo piso
  de teste e pelos salários do tempo aberto.
