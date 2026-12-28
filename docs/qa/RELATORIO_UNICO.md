# Relatório do roteiro único

Data: 28/12/2026, 14h50–15h46 (Brasília). PC da empresa, um jogador.
Roteiro: [ROTEIRO_UNICO.md](ROTEIRO_UNICO.md). Prints em [roteiro-unico](roteiro-unico/).

| Onde | Código |
| --- | --- |
| Studio, lugar DEV, 1ª passada | `test` 6c9ff9e |
| Studio, reteste dos blocos 1 a 3 | `test` 4678cce |
| Studio, reteste do bloco 4 | `test` b27cb94 (`main` 629d94f) |
| App, TESTE privada | revisões 61 e 62 |

**O bloco 5 (10cca32) ainda não foi visto na tela.**

Como testei: cliques e teclas automatizados, mais comandos no Studio que
disparam os mesmos pedidos do jogo (as regras do servidor valem). Usei comandos
para levar o personagem de um ponto a outro, mover a van e ler valores. Não usei
comandos para dar dinheiro nem estoque, além das ferramentas de teste do jogo.

Verificações automáticas em 629d94f: 262 de unidade e 236 do servidor, sem falhas.

## Reteste das correções

| Item | Resultado | Print |
| --- | --- | --- |
| Letreiros do shopping e do quiosque, totem, caixa eletrônico, vaga | OK pelo lado do cliente, com o item sem girar | 06 |
| Marca: letreiro, totem e outdoor | OK. O outdoor precisa ser girado para a rua | 02, 06 |
| Van no nível 5 e rádio no nível 3 | OK, com a empresa no nível 5: van $45.000 e rádio $1.500 cobrados uma vez | — |
| Finanças e aba Marca | OK, rolam até os botões | 07, 08 |
| Caixa único cercado | OK: 44 s sem venda no caixa; voltou a vender com a frente aberta | — |
| Prateleira cercada | OK: ficou em 96 unidades por 90 s enquanto as livres vendiam | 05 |
| Entardecer | OK em 629d94f: céu azul, horizonte rosado, fachada legível | 01 antes, 02 depois |
| Placa "Rua das Montanhas" | OK dos dois lados, ao lado do poste | — |
| Mapa grande | Ressalva: na tela cheia do app só "Centro de Distribuição" cobre o 7 e "Garagem" encosta no 4; na janela menor do Studio mais nomes se cobrem | 09, 10, 11 |
| Estoquista em caminho longo | OK em 629d94f: entrega cerca de uma caixa por minuto. Em 4678cce não entregava nenhuma | 13 |
| Estoquista com o depósito fechado por paredes | OK: desiste em 18 s e a caixa continua na doca | — |

## Roteiro

| Item | Resultado | Print |
| --- | --- | --- |
| Elevador, 3 idas e voltas | OK: cabine, portas e painel certos | 03 |
| Vitrine sobre a parede, desfazer e refazer | OK | 04 |
| Fornecedor: busca "feijao", abas, prazo 12×, multa | OK | — |
| Restaurante, açaí, sorvete, lanches | OK: abastecem, vendem e as mesas são limpas | — |
| Banco | OK: reabastecer, cliente no terminal, tarifa de $5 | — |
| Shopping | OK para alugar as duas unidades. Encerrar contrato não testado | 17 |
| Concessionária | OK: compra por $32.900, venda por $40.500 | 18 |
| Cinema, hotel, academia | OK: sessões, quarto ocupado e arrumado, aparelhos higienizados | 12 |
| Moda, joalheria, eletrônicos | OK: venderam e apareceram em Finanças | 12 |
| Oficina | OK com a peça no depósito: freios $260, bateria $520, palhetas $90. As peças foram levadas à mão | — |
| Van | OK: 24 caixas, 25ª recusada, troca para picape recusada com carga, 24 descarregadas. Não dirigi o trajeto | 15 |
| Duas portas de doca | Falha: o aviso continuou em "5 min" | — |
| Empréstimo | OK: parcela por minuto e "Quitar agora" | 08 |
| Panfletos | OK: cobrados uma vez, +20% | — |
| Trânsito | OK: mão à direita, sem colisão com o jogador | — |
| Idioma inglês e atalhos | Ressalva: etiquetas das prateleiras já montadas e "Largar caixa" ficaram em português. No Studio, F1 abre a ajuda do Studio; no app funciona | 14 |
| Parar e voltar | OK em 6c9ff9e: 254 itens e o estoque voltaram. O saldo caiu de $142.742 para $141.129, valor próximo de uma parcela de $1.623 do empréstimo | — |

## App da TESTE

Entrou com o progresso salvo. F1, M e P funcionaram. A marca "Mercado da
Esquina" passou no filtro e foi salva (prints 19 e 21).

- **Defeito:** os painéis se empilham pelos atalhos. Mapa, Fornecedor e Minha
  empresa ficaram abertos juntos, e o HUD voltou por cima do mapa (print 20).
- O app fechou sozinho uma vez. O log só mostra avisos repetidos de memória
  antes do fim, então a causa provável é a falta de memória do PC.
- O botão Fechar às vezes não respondeu ao clique automático, no Studio e no
  app. Não confirmado como defeito: falta um clique normal de uma pessoa.

## Desempenho no PC

Um minuto andando na loja e no pátio, com 18 personagens (print 16):

`[Perf] device=pc view=1914x693 fps=49 med=16.6ms p95=24.0ms mem=649MB in=4KB/s out=1KB/s territorio=1502 pecas_ws=6409 npcs=18`

## Em aberto

Corrigidos no bloco 5, segundo o commit 10cca32, e **a retestar**: prioridade do
estoquista (as peças ficavam atrás de 20 caixas de biscoito e a oficina seguia em
"Aguardando peça: 6"), prazo com duas docas, aviso "Sua picape" ao chamar a van,
etiquetas em inglês e nomes no mapa.

Não testado:

- Dois jogadores: o PC fica com menos de 1 GB livre só com o Studio aberto.
- Celular, demo em perfil novo e nome com palavrão no filtro (não quis arriscar
  a conta do Breno).
- Encerrar contrato do shopping, guichê do banco sem caixa eletrônico, pedido
  para viagem com as mesas cheias, café lançado em Cafeteria na compra.
