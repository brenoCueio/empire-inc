# Roteiro de tela: navegação dos NPCs e 30 minutos do shopping (TESTE, test bdea470)

Objetivo: confirmar na tela as correções da rodada 15:40 (clientes e funcionários travados)
e acompanhar 30 minutos de operação do shopping demonstrativo.

## Código de diagnóstico (barra de comandos do Studio, vista "Servidor" no Play)

Cole numa linha só. Imprime a cada 30 s, por 30 minutos, quem entrou, comprou e desistiu
(com o motivo), a multidão e a última desistência por caminho:

```lua
task.spawn(function() local R=game:GetService("ReplicatedStorage") for i=1,61 do print(os.date("%H:%M:%S"),"VISITAS",R:GetAttribute("EmpireVisits"),"| MULTIDAO",R:GetAttribute("EmpireCrowd"),"| BLOQUEIO",R:GetAttribute("EmpireLastBlock")) task.wait(30) end end)
```

Leitura: `desistiram=N (técnicas=M)`. Técnicas são defeito nosso: `blockedShelf`
(não chegou à prateleira), `blockedCheckout` (sem caminho até o caixa), `stuckCheckout`
(parou no caminho do caixa), `farCheckout` (chegou perto mas fora do balcão). As outras
(`browse`, `missing`, `queueFull`, `slowQueue`, `noCabin`) são decisão do cliente.
O mesmo texto aparece no medidor (F9 do jogo, campo "visitas:").

## Passos

1. Modo de teste, montar o shopping, lotação 100. Colar o código acima.
2. Entrada: os clientes passam pela porta do átrio em faixas, sem bolo parado na porta.
3. Prateleiras: dois clientes na mesma prateleira ficam lado a lado, não um dentro do outro.
4. Filas: com os 4 caixas, cada fila cresce para trás do seu caixa e não entra na do vizinho.
5. Caixa: clientes de prateleiras longe (andar de cima pela escada rolante) chegam e pagam,
   em vez de desistir no caminho.
6. Travamento: quem encosta numa quina recua um passo de lado e segue, sem sumir nem pular.
7. Funcionários: estoquista leva caixas da doca ao depósito; repositor enche as prateleiras.
8. 30 minutos: anotar as linhas do código nos minutos 5, 15 e 30. Meta: `técnicas=0` ou
   perto disso; cada desistência técnica vem com o ponto em `BLOQUEIO` para investigarmos.
9. Ainda no mesmo período (item 2 do Breno): carros chegando e estacionando, desembarque,
   cesta, retirada dos produtos, efeito de dinheiro, sacola na saída, volta ao carro,
   estoque diminuindo e aumentando, salários e lucro em Finanças.

Referência sem tela (teste automático): 30 minutos simulados do shopping deram
360 entraram, 308 compraram, 48 desistiram (29 só olhando, 19 sem o produto), 0 técnicas.
