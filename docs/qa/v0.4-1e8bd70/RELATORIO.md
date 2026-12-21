# QA manual — V0.4 (test 1e8bd70 → publicado 55cc130)

Data: 21/12/2026, 14h22–15h45 (Brasília). Studio no PC do Breno, lugar DEV.
Publicado na **Empire Inc. [TESTE]** (privada, "disponível apenas para você e
seus colaboradores") a partir da branch `test` em **55cc130**.

## Verificações automáticas

- `cbecfd8` (merge com 1e8bd70): 153 unidade ok, fumaça 113 ok, 0 falhas.
- `55cc130` (o que foi publicado): 156 unidade ok, fumaça 114 ok, 0 falhas.
  Play rápido nessa versão: sem erro vermelho; carro estacionado, cliente R15 andando, botão "Fornecedor" no menu (10).

## Roteiro

| Passo | Resultado | Capturas |
| --- | --- | --- |
| 1 Perfil v10, saldo único | OK | 01, 09 |
| 2 Código BRENODINHEIROTESTE | OK na conta do Breno | 02 |
| 2 Outra conta: "Código inválido" | **Breno testa** | — |
| 3 Shift corre / botão 🏃 no celular | **Breno testa** | — |
| 4 Empresa demo montada | OK (porta de aço não conferida) | 04 |
| 5 Pegar/guardar/repor/largar caixa | Parcial; resto **Breno testa** | 04 |
| 6 Funcionários | OK | 06a–06c |
| 7 Vendas com caixa contratado | OK | 07 |
| 7 Sem caixa, só com o dono no balcão | **Breno testa** | — |
| 8 Construir: faixa, aviso, câmera volta | OK; T/G inclinar parcial | 08a–08c |
| 9 Picape sem quadrado no emoji | OK | 09 |
| 9 Descarga na área de recebimento | **Breno testa** | — |

**1.** Sem erro no Output. O painel "Minha empresa" mostra só "Saldo", e o fornecedor "Seu saldo"; não existe mais aportar/retirar.

**2.** "Código resgatado: você recebeu $100.000,00"; saldo $21.066 → $121.066.

**4/5.** A demo montou a empresa com expositores numerados, balcão e escada. "Repor" de mãos vazias responde "Pegue uma caixa no depósito para repor." Não achei a faixa amarela nem a porta de aço navegando só pelo teclado.

**6.** Contratar caixa, estoquista e repositor mostra "Caixa contratado ($6,00/min)" etc. e "Salários: $16,00/min". Os bonecos aparecem com nome ("Caixa 1", "Estoquista 1", "Repositor 1"), e o estoque do depósito foi baixando enquanto o repositor trabalhava.

**7.** Com caixa contratado e empresa aberta, as vendas subiram de 161 para 198 unidades em cerca de 2 minutos; o saldo subiu de $126.066 para $126.273.

**8.** No Construir, a prateleira em cima da empresa mostrou faixa vermelha e "⚠ Área de uso bloqueada: clientes ou funcionários não vão…". Ao sair, a câmera voltou ao personagem e ele andou. T mudou a câmera, mas não deu para confirmar a inclinação com certeza.

## Problemas encontrados

1. **Personagem preso na vitrine:** o ponto de nascimento fica colado na frente da empresa, entre os vasos e o vidro. Depois de montar a demo, o personagem ficou preso dentro da vitrine e só saiu com Stop/Play.
2. O aviso "Expositor · Repor (E)" continua na tela dentro do modo Construir.
3. "Montar a demo" também deu +$5.000 no saldo (pode ser intencional).

## Breno testa

- Código em outra conta ("Código inválido").
- Shift para correr e o botão 🏃 no celular.
- Porta de garagem de aço na lateral direita e faixa amarela com caixas.
- Pegar caixa (braços à frente), guardar no porta-paletes, repor no expositor e largar caixa.
- Sem caixa contratado: vender só com o dono perto do balcão.
- T/G para inclinar a câmera no Construir.
- Picape: descarga na área de recebimento, curvas.
- Jogo pelo celular.