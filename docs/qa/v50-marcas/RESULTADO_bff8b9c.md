# Resultado do teste na tela: 808103b até bff8b9c

Studio Play no lugar DEV, sempre em Modo de teste, com dinheiro de teste. Nenhuma cobrança
real foi ligada e o terreno real (Mercado da Esquina) voltou intacto ao sair do Play.

## Shopping com 100 clientes (c9cbdf1, 60 minutos)

| Minuto | fps | Memória | Entraram | Compraram | Desistiram | Faltou | Gôndolas vazias |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 20 | 52 | 3999 | 908 | 736 | 112 | 23 | 0/44 |
| 30 | 53 | 4010 | 1367 | 1129 | 179 | 43 | 1/44 |
| 40 | 51 | 4024 | 1813 | 1508 | 244 | 61 | 0/44 |
| 60 | 50 | 4072 | 2788 | 2340 | 387 | 99 | 1/44 |

- 84% compram no minuto 60 (eram 42% em e9eab85). Nenhum bloqueio.
- O repositor funciona: as gôndolas ficam cheias. No medidor, repor/10s e estocar ficam em 0,
  o que parece contador errado, não falta de reposição.
- No minuto 60 só o Forno industrial estava vazio (0/30).

## Limite de itens

| Itens | Peças 3D | Bytes | Montagem | fps | Memória |
| --- | --- | --- | --- | --- | --- |
| 3000 | 14633 | 183616 | 7,7 s | 58 | 4126 |
| 6000 | 27123 | 366808 | 16,4 s | 52 | 4240 |
| 10000 | 40307 | 603326 | 31,3 s | 43 (36 olhando as plantas) | 4035 |

- Trocar de andar não travou em nenhum tamanho.
- Defeito (já enviado): passar de 6000 para 10000, e "Sair do modo de teste" com 6000 itens,
  estouram o tempo do servidor ("Script timeout", SecurityService:71) e o jogador sai do modo de
  teste sem território. Parar e voltar o Play resolve.
- Em bff8b9c a barra do Construir mostra "N/50000 peças 3D".
- Loja aberta 2 min com 10000 itens: não feito.

## bff8b9c: avisos e passos que estavam travados

- Avisos aparecem: "Ver drive-thru" na cabine, "Ver posto" na bomba e "Configurar" no totem
  azul do estacionamento.
- Drive-thru: "Parar de receber carros" mostra "Fechado por você"; "Voltar a receber carros"
  reabre. Com um pedaço da pista retirado ao lado do totem, o painel diz "Os carros não chegam
  ao totem. Ligue a rua a uma pista de 3 blocos, dois blocos à frente dele." Desfazer volta a
  "Aberto e recebendo carros".
- Posto: com 877 de 1.000 L, "+250 L" é recusado com "Não cabe no tanque". Com 662 L a compra
  passa: "250 L de gasolina comprados por $1.350,00. O caminhão chega em 2 minutos". O caminhão
  chegou, descarregou e foi embora; o tanque subiu.
- Estacionamento: "Todos pagam" liga com o aviso "O movimento cai 8%". Depois de 2 minutos o
  painel ainda dizia "0 carros pagaram $0,00 nesta visita", e Finanças não tem linha de
  estacionamento em "Resultado por negócio". Vale conferir se os carros do shopping usam essas
  vagas.

## Venda só na banca ("Terreno vazio")

- Terreno vazio com banca de hortifrúti, balcão com caixa e parede com porta.
- "Abastecer móveis colocados": "Móveis abastecidos: 1 peças, 48 unidades".
- Expositores: Banca de hortifrúti, Banana 48/48. Loja aberta: 36/48 com 1 minuto, 26/48 com
  2 minutos; 7 vendas, 22 unidades, 3 desistiram. A banca vende sozinha.

## Marcas e açaí

- "marca acai" no Construir dá 18 resultados.
- No Fornecedor os produtos de açaí usam as cores da marca e o nome dela aparece embaixo da
  miniatura.
- Passo 15: a compra de polpa com entrega pede porta de doca no terreno vazio e, no shopping,
  o depósito está cheio ("Faltam 1 espaços no depósito"). O caminhão com a marca no baú fica
  para Breno testar.
- Passo 16: 60 clientes no shopping, fps 51 com a açaiteria na tela e 55 fora dela.
- Breno testa: passos 12, 13, 17 e 18 (copo na mão, sacola, nome da marca de perto nos
  produtos, roupas uma a uma, ferramentas na cartela) e o passo 16 no celular.

## Ainda não testado

Peças novas de 0sm (concessionária, oficina, autopeças, hotel, escritório), roteiro da padaria,
máquinas e fichas, e seguir um carro do totem às duas janelas com a sacola.
