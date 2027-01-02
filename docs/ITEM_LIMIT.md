# Limite de itens por terreno

Pedido do Breno (2027-01-01): "tira limite de itens no território ou aumenta
muito, senão não adianta nada". O limite era de 1.500 itens; o shopping
demonstrativo sozinho usa 1.424.

## O que vale agora

| Limite (`Config/Estate.luau`) | Valor | O que protege |
| --- | --- | --- |
| `MAX_ITEMS` | 10.000 itens | O salvamento |
| `MAX_PARTS` | 50.000 peças 3D | O celular do dono |

**O limite real passa a ser o de peças 3D.** Um piso usa 2, uma parede com
janela usa 7, um caixa usa 33. O shopping usa 6.843 (média de 4,8 por item), e
nesse ritmo os dois limites chegam quase juntos. Um terreno só de equipamentos
para antes de 10.000 itens.

Para comparar: as 25 parcelas ocupadas com dois shoppings e prédios de 10 andares
deram 10.000 itens e 38 mil peças (`Logic/DemoFill`).

Baixar um destes números não apaga nada do que já foi construído: a conferência
só acontece ao pôr mais uma peça.

## Medidas (Lune, no container; 2027-01-02)

| Medida | 1.424 itens | 9.968 itens antes | 9.968 itens agora |
| --- | --- | --- | --- |
| Conferir um lugar (a cada célula do mouse) | 4,6 ms | 34 ms | 1,4 ms |
| Uma passada da loja pelos expositores | 0,4 ms | 3,0 ms | 0,7 ms |
| Acesso e vagas, terreno parado (a cada segundo) | 0,6 ms | 5,7 ms | pulado |
| Salvamento do layout | 116 KB | 815 KB | 815 KB |

- **Salvamento:** uma chave do DataStore aceita 4.194.304 bytes. Com as 10.000
  peças no pior caso (nome mais comprido, pintadas, com detalhe) o layout usa 1,14
  MB. O `PerformanceSpec` reprova se passar da metade. O formato do perfil não mudou.
- **Acima de 10.000:** o pior caso do layout mais as prateleiras cresce em direção
  ao máximo da chave, e um salvamento recusado faria o jogador perder progresso. Para passar
  disso é preciso dividir o terreno em mais de uma chave.

## O que mudou no código

- `BuildLogic.near`: pôr, mover, trocar e copiar conferem só as peças em volta.
- `LayoutView`: a loja, as máquinas e a equipe percorrem só as peças que
  funcionam (sem piso, parede e forro). Quem põe, tira ou move chama `touch`.
- `AccessService`: só refaz a conferência quando o terreno muda (e a cada 15 s).
- `Parking`: ignora andares onde nenhum carro passa.
- `BuildService.modelOf`: acha o modelo da peça sem procurar na pasta toda. O
  terreno é montado de baixo para cima, por tempo (6 ms por quadro).
- Trocar de terreno no meio da montagem (Modo de teste) para a montagem antiga.
  Antes, acima de 150 itens, peças de um terreno podiam sobrar no outro.
- Cliente: o layout é guardado e atualizado quando uma peça entra ou sai; a
  transparência dos andares só mexe nas peças que mudaram.

## Ainda não medido

Nada foi visto no Roblox. Falta o que só o aparelho mostra: memória, quadros por
segundo e tempo de carregar com 50 mil peças no celular, e a memória do servidor
com vários terrenos cheios. Roteiro: [v50-limite](qa/v50-limite/ROTEIRO.md). Se o
celular não aguentar, o número a baixar é `MAX_PARTS`.
