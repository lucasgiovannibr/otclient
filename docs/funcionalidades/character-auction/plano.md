---
tipo: analise
status: em-andamento
area: store
versao: "15.40"
---

# Character Auction (venda de personagem): análise e plano de implementação

Feito em 2026-12-06. **Só análise e plano: nada foi implementado nem testado.**
Marcações usadas: **[exe]** = lido do `client.exe` 15.40 (código decompilado, nomes de propriedade ou
`client.en.qm`); **[site]** = tibia.com; **[ASSUMED]** = dedução, vira `ASSUMED(15.40)` no código até ser
confirmada.

## 1. Fontes

| Fonte | O que deu |
|---|---|
| `pacotes 1540\cliente_para_servidor\comercio_npc_players\0x76_CHARACTERTRADECONFIGURATIONACTION` e `decompilado\funcoes\140688590.c` | Pacote de envio |
| `pacotes 1540\servidor_para_cliente\comercio_npc_players\0x80_CHARACTER_TRADE_CONFIGURATION` e `decompilado\funcoes\140674660.c` | Pacote de resposta |
| `PARSE-CLIENT\1540\bin\client.exe` (strings) | Nomes das telas QML, propriedades do controlador, enum das categorias com os números |
| `PARSE-CLIENT\1540\bin\client.en.qm` | Todos os textos em inglês (seção 4) |
| `graphics_resources.rcc\images` | `icon-charactertrade.png` (15x15), `icons-charactertrade-highlights.png` (150x10 = 15 ícones de 10x10), `icon-tibiacointransferable.png`, `icon-edit.png`, `icon-delete.png`, `skin/classic/icon-add.png`, `icon-add-small.png` |
| tibia.com, manual da Store e FAQ "Character Auctions" (entradas 191, 192, 195, 197, 198, 199, 220, 193) | Regras (seção 5). Páginas sem data |
| Não lidos | Notícia 5692 do tibia.com (HTTP 403) e TibiaWiki/Fandom (HTTP 402). O que veio deles apareceu só em trecho de busca e está marcado como a confirmar |

## 2. Como funciona no oficial

O jogador abre a Store e clica no botão do leilão (tooltip **[exe]**: "Set up an auction to sell your current
character."). Abre a janela "Character Auction Settings (N/3)", com três páginas **[exe]**:

1. **Conditions**: texto de introdução e a lista de condições vinda do servidor, cada uma com sim/não. Com
   alguma condição não cumprida, não dá para avançar (`hasUnfulfilledConditions`).
2. **Configuration**: painel do personagem (título `nome (level) | vocação | tipo de mundo`, outfit, até
   **4 itens** e até **5 "sales arguments"**), preço inicial (campo numérico, mínimo vindo do servidor) e data e
   hora de término (calendário + hora + minuto, dentro do intervalo vindo do servidor, em hora local). Cada
   escolha abre uma subtela: seletor de item, seletor de destaque (com filtro de texto), seletor de data.
3. **Confirmation**: resumo com preço, taxa, término e avisos; botão "Confirm".

Rodapé: saldo de Tibia Coins transferíveis, botões Cancel / Previous / Next / Confirm.

O leilão em si (lances, pagamento, entrega) acontece **no site**, na seção Char Bazaar. O cliente tem só mais
uma tela ligada ao assunto: "Character Auction Won" (pagamento pendente de quem ganhou, seção 4.4).

## 3. Protocolo

Conferido no `client.exe` em 2026-12-06 (fase 0). Nomes de campo vêm das propriedades do controlador QML; o
que continua dedução está marcado **[ASSUMED]**. Nada foi visto em tráfego real.

### 3.1 Cliente → servidor: `0x76`

```
u8  action        0 = requestConditions, 1 = pedir itens e destaques,
                  2 = requestCheckConfiguration, 3 = requestConfirmConfiguration
se action == 2 ou action == 3:
    u32 minimumBid                 (preço inicial escolhido)
    u32 auctionEndTimestamp
    u8  n   x { u16 itemId, [u8 upgradeTier] }      itens destacados (máx. 4)
    u8  n   x { u16 itemId, [u8 upgradeTier] }      itens da Store escolhidos como destaque
    u8  n   x { u16 highlightId }                   destaques de texto
```

- Números das ações: confirmados nas quatro funções que montam a mensagem (`FUN_1405997c0` = 0,
  `FUN_1405998a0` = 1, `FUN_1405999f0` = 2, `FUN_1403706d0` = 3).
- **Ao abrir a janela** (`showDialog`, `FUN_14036ffd0`) o cliente envia a ação 0 e logo depois a ação 1, e
  limpa as escolhas anteriores. Antes de enviar a ação 1 ele esvazia as três listas guardadas (itens, itens
  da Store, destaques). A página 1 também tem `requestConditions` para pedir as condições de novo.
- O cliente guarda itens da Store e destaques de texto num conjunto só (`FUN_1403702d0`): id abaixo de 0x10000
  é destaque de texto; id a partir de 0x10000 é item da Store, com `id = itemId + 0xFFFF`. Por isso o limite
  de 5 vale para a soma da segunda lista com a terceira. Nos itens da Store o tier vai 0.
- `[u8 upgradeTier]` só vai para item com **classificação de upgrade**. O teste é `FUN_14069fbe0`, o mesmo
  do pacote de item (`140656be0`), onde ele fica entre o bloco do podium e o da duração, que é a posição do
  tier no layout conhecido (`protocolgameparse.cpp:3872`). O conjunto é preenchido a partir de uma flag do
  appearance (`FUN_14069de40`). No Canary o teste certo é `upgradeClassification > 0`, como em
  `protocolgame.cpp:2187`; o `itemTypeHasSubtype` usado hoje no `0x76` está errado.
- Ao pedir a conferência (ação 2) o cliente apaga o resumo anterior.

### 3.2 Servidor → cliente: `0x80`

```
u8 dataType
0 (BaseData):
    str  characterName
    u16  characterLevel
    u8   vocation                  (cliente usa valor % 10 = vocação base; valor >= 10 = promovido)
    outfit: u16 lookType
            se != 0: u8 head, u8 body, u8 legs, u8 feet, u8 addons
            se == 0: u16 itemId
    u8   characterWorldType
    u32  minimumAuctionEndTimestamp
    u32  maximumAuctionEndTimestamp
    u16  minimumMinimumBid
    u8   n  x { str texto da condição, bool cumprida }
1 (itens do personagem, para o seletor de item):
    u16  n  x { u16 itemId, [u8 upgradeTier], u32 quantidade }
2 (itens da Store, entram no seletor de destaque na categoria 4):
    u16  n  x { u16 itemId, [u8 upgradeTier], u32 quantidade }
3 (destaques de texto):
    u8   n  x { u8 categoria, str nome da categoria,
                u16 m x { u16 highlightId, str texto } }
4 (resumo):
    u16  taxa do leilão
    u8   n  x { str erro }
```

Comportamento do cliente ao receber (`FUN_140370ef0`, `FUN_140370870`):

- **Tipo 0:** as três flags do outfit vão ligadas (cores, addons, item quando `lookType` é 0), conferido no
  assembly da chamada. Qualquer condição com `false` impede avançar. O término escolhido começa no **máximo**
  permitido quando está fora do intervalo; o preço começa no mínimo.
- **Tipo 1:** refaz a lista do seletor de item e limpa os itens já escolhidos.
- **Tipos 2 e 3:** refazem a lista do seletor de destaque. Cada item da Store vira uma linha da categoria 4
  ("Store Items") com o texto `%1x %2` (quantidade, nome do item).
- **Tipo 4:** com taxa diferente de 0, monta a página de confirmação: primeiro cada `str` do servidor como
  erro (qualquer um liga `hasConfirmationError` e bloqueia o Confirm), depois os textos fixos nesta ordem:
  preço inicial, término, taxa, aviso das coins, reembolso de 14 dias, privacidade. Com taxa 0 a lista fica
  vazia.

Resposta a cada ação: ação 0 → tipo 0; ação 1 → tipos 1, 2 e 3; ação 2 → tipo 4. Para a ação 3 a resposta
é **[ASSUMED]**: tipo 4 com erros se algo falhar; se der certo, fim de sessão com o motivo 4.

Categorias de destaque (números lidos da tabela do enum); o número é também o índice do ícone no sprite de
10x10:

| # | Categoria | # | Categoria | # | Categoria |
|---|---|---|---|---|---|
| 0 | Skills | 5 | Store Assets | 10 | Daily Reward Streak |
| 1 | Gold | 6 | Quests | 11 | Character World Transfer |
| 2 | Achievements | 7 | Bestiary | 12 | Exaltation Summary |
| 3 | Blessings | 8 | Cyclopedia Map | 13 | Bosstiary |
| 4 | Store Items | 9 | Prey / Hunting Tasks | 14 | Promotion Points Bonus |

### 3.3 Pacotes vizinhos

- `0xDF` CREDITBALANCE: `bool, u32 coins, u32 transferíveis, u32 reservadas`. O cliente já lê o terceiro valor
  (`RESOURE_COIN_AUCTION`); desde a fase 2 o Canary manda `accounts.coins_reserved` (C++ e `senders.lua`). Tooltip oficial: "Transferable Tibia Coins
  (%1 of your Tibia Coins are currently reserved<br />for e.g. character auctions or other features.)".
- Fim de sessão (`0x18`), enum oficial lido do executável: 0 = confirm quit game, 1 = offline training,
  2 = takeover, 3 = character dead timeout, **4 = character trade**, 99 = other, 100 = reject quit game.
  No Canary o enum (`server_definitions.hpp:51`) ganhou `SESSION_END_CHARACTER_TRADE` (4) na fase 2.
- Personagem em leilão tentando logar: o cliente oficial não tem texto próprio; mostra a janela de erro de
  login ("Sorry") com a frase mandada pelo servidor no `0x14`. Frase oficial, de print do cliente (2021): "You cannot log in with an auctioned character!"; é a que o Canary manda (`ASSUMED(15.40)`: que não mudou na 15.40).
- Login (resposta JSON, objeto `session`): `charactertradepayments` é uma lista de objetos com um texto, um
  inteiro e um inteiro de 64 bits (`FUN_140605810`). Chaves, lidas do executável: `name` (texto), `dueamount`
  (inteiro) e `duetimestamp` (64 bits).
- Lista de personagens e VIP: o cliente tem a marca "Traded Character" com o aviso "Traded character: This
  character has been transferred from another account within the last 30 days. Be careful since this usually
  means that the character is now used by another player." (`edit_recently_traded_warning`). Fica para a fase 7.

## 4. Textos oficiais (`client.en.qm`)

### 4.1 Janela e página 1
- Título: `Character Auction Settings (%1/3)`
- Introdução: `Here you can set up an auction to sell the character you are currently logged in with. The auction will be running on the Tibia website in the section Char Bazaar.<br><br>If you like to put this character up for auction, the following conditions must be met:`
- Os textos de cada condição vêm do servidor (não estão no cliente).

### 4.2 Página 2
- Dica: `Select here the starting price for your character's auction and choose at which day and time your auction should end. Note that your local time is used here.<br><br>Moreover, you can select here some sales arguments which should be displayed for your character. Show your rarest and most valuable items, your best skills, your greatest achievements or other outstanding features of your character!<br>All items and features you select here, will be displayed on the auction overview page on the Tibia website. Everything else can only be viewed by checking the details for your character.`
- Título do painel: `%1 (%2) | %3 | %4`
- `The starting price for your auction lies at` · `Your auction will end at`
- Tooltip do preço: `The starting price must be equal or higher than %1` + ícone de coin transferível
- `Add sales argument #%1` · `Select an outstanding feature of your character` · `Remove sales argument`
- `Select an item which should be highlighted in the auction` · `Remove item`
- Seletor de data: `Select the time and date your auction should end.<br>The auction may end between %1 and %2.` · `End time:`
- Categoria e modelo dos itens da Store: `Store Items` · `%1x %2`

### 4.3 Página 3
- `If you have selected everything correctly and you are sure that you want to put up this character for auction, "Confirm" your choice.<br><br>Go back to a "Previous" page to change your current set up. If you have changed your mind and do not want to sell this character anymore, simply "Cancel" this set up.`
- `You will be auctioning your character {#ffffff|%1} with a starting price of {#ffffff|%2}` + ícone
- `By confirming the auction, an auction fee of {#ffffff|%1}` + ícone + ` becomes due which will be deducted from your account's Tibia Coins balance. Further, 12% of the auction's sales revenue will be kept by CipSoft as commission.`
- `The auction will start at the next server save and end on {#ffffff|%1}`
- `The 14 days refund period for certain services purchased in the Store expires by putting this character on auction.`
- `Important: Note that the Tibia Coins you receive for selling your character may be partly or completely non-transferable up to 120 days after the auction has ended. Non-transferable Tibia Coins cannot be sold in the Market or gifted to other accounts.`
- `Finally, make sure to remove all items (e.g. letters or other writable documents) with sensitive data (addresses, passwords etc.) your character may have in its depot or inventory before you confirm the auction.`

### 4.4 Pagamento pendente (quem ganhou)
- Título `Character Auction Won`; botão `Remind Me Later`
- `Congratulations! You won an auction for a Tibia character! Unfortunately, you <font color='#FFFFFF'>do not have enough transferable Tibia Coins</font> on your account to pay for the auction.<br/><br/>To complete the trade, you need to have at least the amount of transferable Tibia Coins shown below.`
- Linha: `<font color='#FFFFFF'>%1</font>: %2` + ícone + ` due before %3`

## 5. Regras

### 5.1 Para colocar à venda **[site, FAQ 220]**
Conta: só um personagem em leilão por vez; sem nível de conduta laranja ou vermelho; coins transferíveis
suficientes para a taxa; protegida por autenticação de dois fatores.
Personagem: level 8 ou mais; sem casa, sem lance em casa e sem transferência de casa aceita; fora de guild e
sem pedido de entrada aberto; sem oferta ativa no Market; não agendado para exclusão; sem skull; sem World
Transfer aberto nem voucher; em protection zone. Casado pode, e é divorciado na transferência.

### 5.2 Valores
| Regra | Valor | Fonte |
|---|---|---|
| Taxa | 50 TC transferíveis | [site, FAQ 197] |
| Comissão | 12% do valor da venda | [exe, texto da confirmação] |
| Arredondamento da comissão | para baixo | trecho de busca, a confirmar |
| Preço inicial mínimo | 57 TC | trecho de busca (Fandom), a confirmar; no cliente vem do servidor |
| Duração | 1 a 28 dias | trecho de busca, a confirmar; no cliente vem do servidor |
| Início | no próximo server save | [exe] |
| Destaques | 4 itens + 5 argumentos | [site] e [exe: `cMAXIMUM_ITEMS_COUNT`, `cMAXIMUM_HIGHLIGHT_COUNT`] |
| Coins recebidas | podem ficar não transferíveis por até 120 dias | [site, FAQ 199] e [exe] |

### 5.3 Cancelamento **[site, FAQ 195]**
Antes de começar: cancela e recupera a taxa. Começou e sem lance: cancela e perde os 50 TC. Com lance: não
cancela. (A FAQ 197 diz que a taxa "não é reembolsável"; vale para leilão que terminou sem venda.)

### 5.4 Lances **[site, FAQ 192]**
Só com coins transferíveis. O comprador informa um limite; paga só o necessário para ficar à frente (lance
mínimo sobe para o limite do segundo + 1). Reserva de 10% do limite, mínimo 51 TC, cumulativa. No fim, paga
automático se houver saldo; senão, 7 dias para pagar; sem pagar, perde a reserva e o leilão é anulado. Pago, o
personagem aparece na lista após o próximo server save.

### 5.5 O que vai junto **[site, FAQ 198]**
Tudo o que o personagem tem quando o leilão é criado: inventário, depot, inbox, Store inbox, stash, mounts,
outfits, hirelings (com nome novo gerado), skills, level, quests, achievements, blessings, reward streak,
imbuements, títulos, bestiário, charms. Continua no mesmo mundo. Transferência direta entre contas não existe
**[site, FAQ 193]**.

### 5.6 Sem fonte oficial lida
Bloqueio de login durante o leilão, prazo para revender, requisitos da conta compradora, lista VIP. Decidir
na fase 0 (seção 7).

### 5.7 Decisões do usuário (2026-12-06)
- Valores iguais aos do oficial: taxa 50 TC, comissão 12%, preço mínimo 57 TC, duração 1 a 28 dias (os dois
  últimos ficam em `config.lua`, por virem de fonte a confirmar).
- **Não** exigir autenticação de dois fatores (a condição não entra na lista).
- Personagem em leilão não loga: o servidor recusa com a janela de erro de login (`0x14`). O texto vem do
  servidor; o cliente oficial não o traz, então a frase é `ASSUMED(15.40)`.
- As coins recebidas pelo vendedor entram como **transferíveis** (sem a carência de 120 dias). O aviso
  `charactertrade_confirmation_insecure_coins` da página 3 fica de fora por não valer aqui.

## 6. Situação atual

| Lugar | O que existe |
|---|---|
| OTClient | Protocolo pronto (fase 3): lê o `0x80`, envia o `0x76`, eventos `g_game.onCharacterTrade*` e funções `g_game.*CharacterTrade*`. Janela pronta (fase 4): módulo `modules/game_charactertrade`, aberto pelo botão `btnAuction` da Store; a Store mostra as coins reservadas no tooltip do saldo. Falta o pagamento pendente de quem ganhou (fase 7) |
| Canary | Fases 1, 2 e 5 feitas: regras, gravação do leilão, protocolo (`0x76` lido de verdade, `0x80` tipos 0 a 4, fim de sessão 4, login recusado, coins reservadas no `0xDF`) e ciclo (início, fim, cobrança, mudança de conta, anulação, cancelamento). Os lances só existem quando o site gravar (fase 6) |
| Site (`D:\OT SERVER\WEBSITE`, Laravel) | Menu "Bazaar" com `/bazaar` e `/bazaar/history` em `config/ot.php:80`; sem implementação |
| Banco | Migração 63 (fase 1): `accounts.coins_reserved` e tabelas `character_auctions`, `character_auction_highlights`, `character_auction_bids`. Já aplicada no banco real em 2026-12-06 (teste do ciclo, fase 5) |

## 7. Cronograma

Cada fase termina com o teste indicado. Estimativas em dias de trabalho.

### Fase 0: fechar as suposições (feita em 2026-12-06)
Resultado na seção 3 (protocolo) e na 5.7 (decisões). Segunda conferência no mesmo dia fechou o byte de tier, a ação 1 e as chaves de
`charactertradepayments`. Continuam `ASSUMED(15.40)`: a resposta do servidor à ação 3 quando dá certo e a
frase do erro de login (não está no cliente e não foi achada em fonte oficial).

### Fase 1: banco e núcleo no Canary (feita em 2026-12-06)
Arquivos (originais guardados em `D:\OT SERVER\backup\character-auction-2026-12-06\`):

| Arquivo (Canary) | Conteúdo |
|---|---|
| `data-otservbr-global/migrations/63.lua`, `schema.sql` | `accounts.coins_reserved`; `character_auctions` (id, player_id, seller_account_id, status, start_bid, current_bid, bid_limit, bidder_account_id, fee, commission_percent, created_at, start_at, end_at, payment_due_at, finished_at); `character_auction_highlights` (auction_id, kind, position, item_id, tier, amount, highlight_id, category, text); `character_auction_bids` (auction_id, account_id, bid_limit, reserved, created_at) |
| `config.lua`, `src/config/config_enums.hpp`, `configmanager.cpp` | `characterAuctionEnabled` (true), `characterAuctionFee` (50), `characterAuctionCommissionPercent` (12), `characterAuctionMinBid` (57), `characterAuctionMinDays` (1), `characterAuctionMaxDays` (28), `characterAuctionMinLevel` (8) |
| `src/game/character_auction/character_auction_rules.hpp/.cpp` | Regras sem dependência do jogo: as 20 condições (5.1; textos oficiais, ver "Textos do servidor pelos prints oficiais"), próximo server save, janela de datas, id de destaque (`categoria << 8 | índice`), validação da configuração, comissão arredondada para baixo |
| `src/game/character_auction/character_auction.hpp/.cpp` | `g_characterAuction()`: lê o jogador (condições, itens, itens da Store, destaques), `checkConfiguration` (ação 2), `createAuction` (ação 3), `isPlayerOnAuction` (para recusar o login na fase 2) |
| `tests/unit/game/character_auction_rules_test.cpp` | 12 testes das regras, com valores rejeitados e aceitos |

Os quatro arquivos novos estão em `src/game/CMakeLists.txt` e `vcproj/canary.vcxproj`; o teste, em
`tests/unit/game/CMakeLists.txt`.

Como ficou:
- **Status do leilão** (`character_auctions.status`): 0 pendente (começa no próximo server save), 1 em
  andamento, 2 aguardando pagamento, 3 encerrado, 4 cancelado, 5 anulado (vencedor não pagou). Os status 0, 1 e
  2 contam como "personagem em leilão".
- **Início e fim**: início no próximo `globalServerSaveTime` (hora local do servidor); o fim pedido tem de ficar
  entre `início + characterAuctionMinDays` e `início + characterAuctionMaxDays`.
- **Taxa**: na criação, numa transação só, a taxa sai de `coins_transferable` e vai para `coins_reserved` (linha
  da conta travada com `FOR UPDATE`, para duas confirmações não gastarem as mesmas coins). Fica reservada porque
  o cancelamento antes do início a devolve (5.3); a fase 5 decide quando ela é consumida.
- **Itens oferecidos** (tipo 1 do `0x80`): inventário, depot, inbox e stash, somados por id e tier. **Itens da
  Store** (tipo 2): o Store inbox.
- **Destaques** (tipo 3), só os que têm valor: Skills (magic level e skills acima de 10), Gold (banco +
  inventário), Achievements (pontos e quantidade), Blessings, Store Assets (outfits), Bestiary (charm points),
  Prey and Hunting Tasks (wildcards e pontos), Exaltation Forge (dust), Bosstiary (boss points).
- **Limites**: 4 itens; itens da Store + destaques de texto somam no máximo 5; repetido ou que o personagem não
  tem mais é recusado; preço inicial de `characterAuctionMinBid` até 999.999.999.

`ASSUMED(15.40)` desta fase (o cliente oficial só mostra o que o servidor manda): os textos das condições e dos
erros, quais destaques são oferecidos e como cada um é escrito, e o teto de 999.999.999 no preço inicial.

O serviço lê a lista de itens do inventário, que é privada em `Player`; por isso `player.hpp` ganhou
`friend class CharacterAuction;`.

O que foi testado (2026-12-06):
- Regras: os 12 testes passaram, compilados com o `cl.exe` e um substituto mínimo do gtest (a build local tem
  `CANARY_BUILD_TESTS=OFF`, então o alvo `canary_ut` não foi rodado).
- Build local completa (`D:\canary-build-compilar.cmd`) sem erro; saída em `D:\canary-build\bin\canary.exe`,
  **não instalada** no servidor.
- **Não testado**: a migração 63 e a gravação do leilão no banco (`createAuction`) nunca rodaram; o servidor
  não foi subido com este executável.

A chamada pelo protocolo, a recusa do login e as coins reservadas no `0xDF` vieram na fase 2.

### Fase 2: protocolo no Canary (feita em 2026-12-06)
Originais em `D:/OT SERVER/backup/character-auction-2026-12-06/fase2/`.

| Arquivo (Canary) | Mudança |
|---|---|
| `src/game/character_auction/character_auction_wire.hpp/.cpp` (novo) | Monta o conteúdo do `0x80` (tipos 0 a 4) em bytes, fora do `ProtocolGame`, para dar para conferir sem conexão. Enums `CharacterAuctionDataType` e `CharacterAuctionAction` |
| `character_auction.hpp/.cpp` | `getBaseData` (página 1), `getReservedCoins`; com o leilão desligado a página 1 ganha uma condição não cumprida |
| `protocolgame.cpp/.hpp` | `parseCharacterTradeConfigurationAction` lê o `0x76` de verdade e responde; `sendCharacterTradeData`; recusa do login; `0xDF` com as coins reservadas |
| `server_definitions.hpp` | `SESSION_END_CHARACTER_TRADE` (4) |
| `player.hpp`, `player_functions.cpp/.hpp` | `coinReservedBalance`; `player:getReservedCoins()` em Lua |
| `data/libs/gamestore/senders.lua` | O saldo enviado pela Store manda `player:getReservedCoins()` no lugar do 0 |
| `tests/unit/game/character_auction_wire_test.cpp` (novo) | 6 testes dos bytes de cada tipo |

Como ficou:
- **Leitura do `0x76`**: o byte de tier é lido só para item com `upgradeClassification > 0` (antes usava
  `itemTypeHasSubtype`, errado).
- **Respostas**: ação 0 → tipo 0; ação 1 → tipos 1, 2 e 3, nessa ordem; ação 2 → tipo 4 com a taxa e os erros;
  ação 3 → tipo 4 com os erros se falhar; se der certo, o personagem é salvo, recebe o fim de sessão 4 e sai do
  jogo.
- **Outfit do tipo 0**: escrito à mão no layout oficial (sem montaria e sem os extras de OTCR que `AddOutfit`
  acrescenta). O parse da fase 3 tem de ler igual.
- **Login**: personagem com leilão pendente, em andamento ou aguardando pagamento é recusado logo depois do
  pré-carregamento, com a frase da seção 3.3.
- **Freio**: cada ação é ignorada se repetida em menos de 500 ms (cada uma lê o personagem inteiro).
- **Lista de itens**: cortada para caber numa mensagem (20.000 bytes, perto de 3.000 itens diferentes).
- A taxa do tipo 4 nunca vai 0 (com 0 o cliente deixa a página de confirmação vazia).

`ASSUMED(15.40)` desta fase: números do tipo de mundo no tipo 0 (0 Open PvP, 1 Optional PvP, 2 Hardcore PvP),
a resposta à ação 3 quando dá certo e a frase do login.

O que foi testado (2026-12-06):
- Bytes do `0x80`: 6 testes comparam o que o servidor gera com o layout da seção 3.2 (mais os 12 das regras),
  rodados com `cl.exe` e um substituto mínimo do gtest.
- Build local completa (`D:/canary-build-compilar.cmd`) sem erro; saída em `D:/canary-build/bin/canary.exe`, **não instalada** no servidor.
- **Não testado**: nada disto rodou em jogo; o servidor não foi subido com o executável novo e nenhum cliente
  mandou o `0x76` (o OTClient ainda não tem a janela).

### Fase 3: protocolo no OTClient (feita em 2026-12-06)
| Arquivo (OTClient) | Mudança |
|---|---|
| `src/client/protocolcodes.h`, `modules/gamelib/protocol.lua` | `GameServerCharacterTradeConfiguration` (0x80) sem o "Unused"; novo `ClientCharacterTradeConfigurationAction` (0x76) |
| `src/client/protocolgameparse.cpp` | `parseCharacterTradeConfiguration`: tipos 0 a 4 no layout da seção 3.2; tipo desconhecido lança erro |
| `src/client/protocolgamesend.cpp` | `sendCharacterTradeConfigurationAction`: layout da seção 3.1 |
| `src/client/game.cpp/.h`, `luafunctions.cpp`, `meta.lua` | Funções `g_game` abaixo; `ProtocolGame:sendCharacterTradeConfigurationAction` só para o teste de bytes |
| `modules/gamelib/const.lua` | `SessionEndReason` (4 = `CharacterTrade`) e `CharacterTradeHighlightCategory` (0 a 14) |
| `tests/lua/charactertrade/` | Suíte offline do protocolo |

Eventos (servidor → Lua):

| Evento | Argumentos |
|---|---|
| `g_game.onCharacterTradeBaseData` | `name, level, vocation, outfit, worldType, minimumEnd, maximumEnd, minimumBid, conditions` (`conditions` = lista de `{ texto, cumprida }`) |
| `g_game.onCharacterTradeItems` | `items` = lista de `{ itemId, tier, quantidade }` |
| `g_game.onCharacterTradeStoreItems` | idem, para os itens da Store |
| `g_game.onCharacterTradeHighlights` | `groups` = lista de `{ categoria, nome, { { highlightId, texto }, ... } }` |
| `g_game.onCharacterTradeSummary` | `fee, errors` (lista de textos) |

Funções (Lua → servidor): `g_game.requestCharacterTradeConditions()` (ação 0),
`g_game.requestCharacterTradeItems()` (ação 1), `g_game.checkCharacterTradeConfiguration(minimumBid, auctionEnd,
items, storeItems, highlights)` (ação 2) e `g_game.confirmCharacterTradeConfiguration(...)` (ação 3, mesmos
argumentos). `items` e `storeItems` são listas de `{ itemId, tier }`; `highlights`, lista de ids.

Detalhes:
- O outfit do tipo 0 é lido com `getOutfit(msg, false)`: sem montaria e sem os extras de OTCR, igual ao que o
  Canary escreve.
- O byte de tier (leitura e envio) usa o mesmo teste do Search Locker: só item com classificação.
- Fim de sessão com o motivo 4: o cliente oficial não tem texto próprio para ele; aqui, como nos outros motivos,
  o cliente volta para a lista de personagens (`characterlist.lua`, `onGameSessionEnd`).

O que foi testado (2026-12-06):
- Offline, com pacotes simulados (`tools/run_lua_tests.ps1 -Suite charactertrade -Exe ..\otclient-build\bin\otclient.exe`): 10 de 10 passaram. Cada `0x80` passa pelo leitor C++ real seguido de um segundo pacote (pega byte a mais ou a menos) e cada `0x76` é comparado byte a byte. Build local do cliente sem erro; o `otclient.exe` da raiz **não** foi trocado.
- **Não testado**: com o servidor real. Cliente e Canary ainda não trocaram nenhum pacote do leilão.

### Fase 4: janela no OTClient (feita em 2026-12-06)

Módulo `modules/game_charactertrade` (`charactertrade.otmod`, `.otui`, `.lua`; módulo sandboxed com o estado numa
tabela só, carregado por `game_interface/interface.otmod`). Abre por `modules.game_charactertrade.show()`, chamado
pelo botão `btnAuction` da Store.

Layout refeito em 2026-12-06 a partir de 8 prints do cliente oficial (prints de 2021: prováveis na 15.40, a
confirmar). Medidas, com origem no canto da janela:

| Parte | Medida oficial |
|---|---|
| Janela | 776x535 (`NewMainWindow`) |
| Página 1 | uma caixa em relevo x 14..762, y 29..488: texto (x 25, linhas de 13px) e lista escura afundada (`#373737`) com ícone em x 32 e texto em x 44, linhas de 13px sem alternância |
| Card do personagem (páginas 2 e 3) | `TitledBox` x 14..762, y 29..210; outfit sem moldura centrado em (51,85); slots 34x34 em x 88/124, y 51/87; preço: campo 60x16 em x 446 com a moeda ao lado; término em branco `AAAA-MM-DD, HH:MM` com botão 12x12 de editar; separador em y 126; 5 linhas de argumento a cada 15px, botão 12x12 em x 19 |
| Caixa de baixo (páginas 2 e 3) | em relevo, x 14..762, y 217..488: explicação, **ou** o seletor aberto, **ou** (página 3) explicação e lista do resumo |
| Rodapé | separador em y 495; saldo 104x20 em x 14 com a moeda dentro; botões 64x20 em y 501, a 5px um do outro, o último a 14px da borda |

| Parte | O que faz |
|---|---|
| Página 1 | Texto de 4.1 e a lista de condições do `0x80` tipo 0, com `icon-yes`/`icon-no`. "Next" só liga com todas cumpridas |
| Página 2 | Card do personagem (nome, level, vocação, tipo de mundo, outfit), 4 slots de item ("+" no vazio, lixeira no canto do cheio), 5 linhas de argumento de venda (botão "+" na vazia, lixeira na cheia; texto ou item da Store, 5 no total), preço inicial (só dígitos, mínimo do servidor) e término, repetido embaixo em UTC |
| Seletores | Abrem **dentro da caixa de baixo**, no lugar da explicação; o card fica esmaecido e travado e o rodapé passa a ter só "Ok" e "Cancel". Um clique marca, "Ok" (ou duplo clique) aplica, "Cancel"/Esc fecha só o seletor. Item: busca com botão de limpar e grade de células 34x34 (até 1000). Argumento: busca e lista com título de categoria centrado e linhas de 16px com ícone (itens da Store como categoria 4). Data: calendário do mês (segunda a domingo, 6 semanas, setas de mês, dias fora do intervalo do servidor apagados) e "End time:" com hora e minuto |
| Página 3 | "Next" manda o `0x76` ação 2 e espera o `0x80` tipo 4 (10 s). O card fica esmaecido. A lista mostra os erros do servidor em vermelho e os textos de 4.3 (`icon-yes` nas três primeiras linhas, `icon-exclamationmark` nos avisos, data `AAAA-MM-DD, HH:MM:SS`); "Confirm" (ação 3) é o botão **azul** (`button-blue-up/down`), só liga com taxa diferente de 0 e nenhum erro, e só uma vez |
| Rodapé | Saldo de coins transferíveis, com as reservadas no tooltip; "Previous", "Next"/"Confirm", "Cancel". Botão desativado só esmaece (sem quadriculado), como no print |

- Ao abrir: `0x76` ação 0 e depois ação 1, como o oficial. Lista nova de itens limpa os itens escolhidos;
  argumento que sumiu da lista é retirado.
- Fim de jogo fecha a janela; reabrir começa do zero.
- Imagens do rcc: `icons-charactertrade-highlights.png` (em `game_charactertrade/images/`, 15 ícones de 10x10,
  um por categoria), `icon-add.png` e `icon-exclamationmark.png` (`data/images/icons/`). `icon-delete.png` saiu de
  `game_cyclopedia/images/character/` para `data/images/icons/` (dois módulos usam). `icon-edit` e
  `icon-add-small` já existiam.
- Textos em inglês via `tr()` com tradução em `data/locales/pt.lua` (mais os dias da semana e "Search"/"End time:" do calendário e da busca). Os textos das condições e dos
  argumentos vêm do servidor, em inglês.
- Store: tooltip do saldo transferível com as coins reservadas (`onParseStoreGetCoin`).

Refinamento por blocos (2026-12-06), cada bloco ampliado e comparado com o print (oficial em cima, nosso embaixo):

- **Campos de texto** (`CharacterTradeEdit`): borda afundada de 1px desenhada pelo próprio widget. O `TextQtEdit`
  prende a borda a um padding de 4; mudar o padding dele faz a borda sumir (foi o defeito da primeira versão).
- **Busca**: o campo vai até a borda direita e o botão X (`button-clear-20x20`, 17x17) fica **dentro** dele; dica
  "Type to search".
- **Preço**: campo 60x16 em posição fixa (x 446), número branco a 1px da borda direita, moeda a 6px.
- **Slot vazio**: botão em relevo com o "+" (não a moldura escura de item); cheio: item com botão 12x12 de lixeira
  no canto. Slots a 3px um do outro.
- **Argumentos**: botão 12x12, ícone a 17px e texto a 32px do botão; texto da linha vazia em `#c0c0c0`.
- **Card travado** (seletor aberto ou página 3): cada texto vai para `#777777` e os ícones ficam esmaecidos; a
  opacidade do painel não chega aos filhos.
- **Seletor de argumento**: título de categoria com 26px (linha a 22px), ícone a 3px e texto a 18px.
- **Calendário**: desde 2026-12-12 é o `TibiaCalendar` do design system, com as medidas do executável 15.40 (moldura de
  250, linha do mês de 20 em `#484848`, separadores dentro das células) no lugar das dos prints de 2021; linha "End time:"
  centrada inteira sob o calendário.
- **Listas** (condições e resumo): ícone a 6px, 13px por linha de texto também nas linhas quebradas.
- **Rodapé**: botões a 6px um do outro.
- **Menu dos combos de hora e minuto**: o estilo base `QtComboBoxPopupScrollMenu` (`data/styles/10-comboboxes.otui`)
  recortava fora da imagem `combobox_square.png` (98x80) e o menu saía sem fundo; corrigido no estilo base, com
  linhas de 20px.
- **Tooltip preso**: as linhas de argumento são recriadas a cada redesenho; o tooltip é escondido antes e a linha
  travada (seletor aberto, página 3) não leva tooltip. Conferido só pela suíte offline (campo `tooltip` vazio),
  não com o mouse.
- **Aviso do preço** (`problem`, texto vermelho ao lado da moeda): vai até 8px da borda direita do card e quebra
  em linhas (`setProblem` ajusta a altura); em português a frase é mais longa e saía da janela.
- **Store e leilão nunca juntos**: `show()` esconde a Store (`modules.game_store.hide()`) ao abrir a janela.
  Fechar o leilão **não** reabre a Store. Escolha nossa: o comportamento do oficial não foi conferido.
- **Quebra de linha do motor** (`BitmapFont::wrapText`, `src/framework/graphics/bitmapfont.cpp`): quando a linha
  estourava exatamente num espaço, a palavra levada para a linha seguinte perdia a largura e essa linha passava
  da borda (a dica da página 2 em português cortava "marcantes do"). Corrigido no C++; vale para todo texto com
  `text-wrap` do cliente e exige o `otclient.exe` de 2026-12-06 13:04 ou mais novo.

Diferenças do oficial, de propósito:
- A linha abaixo do término mostra o instante em **UTC**; o oficial mostra na hora dos servidores dele (CEST),
  e o nosso cliente não sabe o fuso do servidor.
- O contador do item mostra no máximo 100 (limite do `UIItem`); a quantidade inteira está no tooltip.
- A página 3 escreve "Tibia Coins" por extenso onde o oficial põe o ícone da moeda no meio da frase.
- O aviso das coins intransferíveis por até 120 dias não aparece (decisão 5.7: aqui chegam transferíveis).
- `ASSUMED(15.40)`: os números do tipo de mundo (0 Open, 1 Optional, 2 Hardcore) são os que o nosso Canary manda.

O que foi testado (2026-12-06):
- Offline, com jogador e respostas do servidor simulados
  (`tools/run_lua_tests.ps1 -Suite charactertradewindow -Exe ..\otclient-build\bin\otclient.exe`): 24 de 24
  passaram com o layout novo (inclui o aviso do preço em português dentro do card e a Store escondida ao
  abrir), com 17 capturas conferidas contra os prints oficiais (espera, condição não
  cumprida, página 2 vazia e cheia, seletor de item, de argumento e de data, preço abaixo do mínimo, data antes do
  mínimo, espera do resumo, erro do servidor, resumo limpo, página 2, calendário e página 3 em português).
- **Não testado**: em jogo. A janela ainda não falou com o Canary real.
- `otclient.exe` da raiz trocado pelo da build local em 2026-12-06 (anterior em `backup-exe/2026-12-06-character-auction/`) e de novo às 13:04 com a correção da quebra de linha (anterior em `backup-exe/2026-12-06-quebra-de-linha/`; suítes bugreport 27, taskboard 53, rewardwall 11 e charactertrade 10 passaram com ele). Com executável antigo, o botão da Store mostra um aviso em vez de falhar (`show()` confere `g_game.requestCharacterTradeConditions`); esse aviso só teve a sintaxe conferida.
- Limite do teste: os textos fixos do `.otui` (rótulos do preço e do término, dias da semana, "Search:", "End time:", "Previous", "Cancel") são traduzidos
  quando a janela é criada; a captura em português troca o idioma com a janela aberta e por isso os mostra em
  inglês. As traduções existem em `pt.lua`.

### Fase 5: ciclo do leilão no Canary (feita em 2026-12-06)
Originais em `D:/OT SERVER/backup/character-auction-2026-12-06/fase5/`.

| Arquivo (Canary) | Conteúdo |
|---|---|
| `character_auction_rules.hpp/.cpp` | `nextTransition` (qual passo dar agora), `settle` (quanto cobrar, devolver e pagar), `cancelOutcome`, `isActive`, `PaymentDays = 7` |
| `character_auction_cycle.cpp` (novo; em `src/game/CMakeLists.txt` e `vcproj/canary.vcxproj`) | `g_characterAuction().processAuctions()` e `cancelAuction(id)` |
| `src/canary_server.cpp` | Roda o ciclo na subida, logo depois das migrações e antes de carregar qualquer dado |
| `data/scripts/globalevents/global_server_save.lua` | Roda o ciclo no server save (`Game.processCharacterAuctions()`) |
| `game_functions.cpp/.hpp` | `Game.processCharacterAuctions()` (tabela com as contagens, ou `nil` se desligado) e `Game.cancelCharacterAuction(id)` (`true, taxaDevolvida` ou `false, motivo`) |
| `data/scripts/talkactions/god/character_auction.lua` | `/auction process` e `/auction cancel <id>` (god), para teste e suporte |
| `tests/unit/game/character_auction_rules_test.cpp` | 7 testes novos (19 no total) |

Passos do ciclo (um por vez; cada um é uma transação que trava a linha do leilão e relê o estado, então um
passo interrompido é refeito na próxima rodada e nunca aplicado duas vezes):

| Estado | Quando | O que acontece |
|---|---|---|
| 0 pendente | chegou `start_at` | vira 1 (em andamento); se o fim também já passou, fecha na mesma rodada |
| 1 em andamento, sem lance | chegou `end_at` | vira 3 (encerrado); a taxa do vendedor sai da reserva de vez |
| 1 em andamento, com lance | chegou `end_at` | devolve a reserva de quem perdeu e tenta cobrar o ganhador |
| cobrança deu certo | | reserva do ganhador abate o preço (o excesso volta), o resto sai das coins transferíveis; vendedor recebe o preço menos a comissão (para baixo), transferível; a taxa é consumida; o personagem muda de conta; vira 3 |
| cobrança faltou saldo | | vira 2 (aguardando pagamento) com prazo de 7 dias; cada rodada tenta de novo |
| 2 aguardando pagamento | passou o prazo | vira 5 (anulado): o ganhador perde a reserva, a taxa do vendedor é consumida, o personagem volta a logar na conta do vendedor |

Mudança de conta (tudo no banco, com o personagem offline): `players.account_id`; divórcio dos dois lados
(`marriage_status` 0, `marriage_spouse` -1; se o ex-cônjuge estiver online, a memória dele também é limpa);
hirelings ganham nome novo; saem `guild_membership`, `guild_invites` e a entrada do personagem na lista VIP da
conta compradora (a lista VIP é da conta, não vai junto).

Cancelamento (5.3): pendente devolve a taxa; em andamento sem lance cancela e perde a taxa; com lance, aguardando
pagamento ou já fechado, recusa.

Histórico: cada entrada ou saída de coins grava em `coins_transactions` e em `store_history` (aparece no
histórico da Store).

O que a fase 6 (site) precisa respeitar: o ciclo lê `current_bid` e `bidder_account_id` de `character_auctions` e
a soma de `reserved` por conta em `character_auction_bids`; a reserva de cada lance tem de estar também em
`accounts.coins_reserved`.

`ASSUMED(15.40)` desta fase (sem fonte oficial): a reserva perdida pelo ganhador que não paga não vai para
ninguém; a taxa é consumida na anulação; a cobrança é tentada de novo sozinha a cada rodada durante os 7 dias
(no oficial o ganhador paga pelo site); os nomes novos dos hirelings (lista nossa, 8 por sexo).

Limites conhecidos:
- O ciclo só roda na subida e no server save. Um leilão que vence às 15h só fecha no próximo server save (ou com
  `/auction process`).
- Se o servidor não reinicia no server save, os hirelings do personagem vendido ficam com o nome antigo na
  memória do Lua (`hireling.lua`) até o próximo reinício, e a lâmpada no inventário mantém a descrição antiga.
- Personagem online na hora da venda (não deveria acontecer, o login é recusado): a venda é adiada e fica no log.

O que foi testado (2026-12-06):
- Regras: 25 testes (19 de regras + 6 do fio) passaram com o `cl.exe` e o substituto do gtest. Cobrem cada
  transição, servidor desligado além do fim, leilão fechado que não anda mais, saldo exato e um coin a menos,
  reserva maior que o preço, preço máximo sem estouro e cada caso de cancelamento.
- Ciclo no banco real (`otservbr-global`, MySQL do contêiner `ot-mysql`), com o `canary.exe` de
  `D:\canary-build\bin` rodando numa pasta só com `config.lua`, `key.pem` e as migrações: ele aplica a migração,
  roda o ciclo e para ao não achar os dados do jogo (o servidor não chega a abrir portas). Backup do banco antes:
  `D:\OT SERVER\backup\character-auction-2026-12-06\banco-antes-teste-ciclo\otservbr-global.sql`.
  - **Migração 63 aplicada no banco real** (`db_version` 63, `accounts.coins_reserved` e as três tabelas). O
    `canary.exe` antigo do servidor continua subindo com o banco assim.
  - 9 leilões de teste (contas 990101.., personagens 991001..), conferidos linha a linha: pendente que começa;
    pendente já vencido que começa e fecha na mesma rodada; venda com reserva + saldo exatos e devolução da
    reserva de quem perdeu; ganhador sem saldo (aguardando, prazo de 7 dias); prazo vencido (anulado, reserva
    perdida); pagamento atrasado que entra na rodada seguinte; reserva maior que o preço (excesso devolvido);
    leilão encerrado e leilão em andamento que não mudam.
  - Na venda: conta do personagem trocada, casamento desfeito dos dois lados, hirelings renomeados, convite de
    guild apagado, entrada na lista VIP do comprador apagada (a de outra conta ficou), `coins_transactions` e
    `store_history` com uma linha por movimento, comissão para baixo (880 de 1000, 264 de 300, 51 de 57).
  - Segunda rodada sem mudar nada no banco: nenhuma alteração (0 passos).
  - Os dados de teste foram apagados e os contadores `AUTO_INCREMENT` voltaram ao valor anterior. Cenários e
    relatórios guardados em `D:\OT SERVER\backup\character-auction-2026-12-06\teste-ciclo\`.
- **Não testado**: `cancelAuction` (só é chamado pelo Lua, que não carrega nesse modo de execução; usa as mesmas
  funções de reserva e status que o ciclo), o ciclo chamado pelo server save com o servidor aberto, e a criação
  do leilão pela janela (`createAuction`). Ficam para a fase 8.
- `canary.exe` do servidor trocado pelo da build local em 2026-12-06 (anterior, com o `.pdb`, em `backup-exe/2026-12-06-character-auction/` na pasta do servidor). Subida conferida no log: protocolo 15.40, "Weapon proficiencies loaded!", servidor online, nenhum erro nem aviso (o que inclui o carregamento de `character_auction.lua` e do server save alterado).
- Sem histórico, de propósito: a reserva perdida na anulação e a taxa consumida não geram linha nova (a taxa já
  foi registrada quando reservada).

### Textos do servidor pelos prints oficiais (2026-12-06)

Os prints do cliente oficial (2021) mostram textos que o servidor manda. O Canary passou a mandar os mesmos;
continua `ASSUMED(15.40)` que eles não mudaram na 15.40. Originais em
`D:/OT SERVER/backup/character-auction-2026-12-06/textos-oficiais/`.

- **Condições (página 1)**: 20 linhas, na ordem e com a redação do print ("Your character may only hold allowed
  items.", "You may not have any open character trade auctions.", ..., "There may not be an open namelock for the
  character."). Casa própria, lance em casa e transferência de casa viraram linhas separadas, assim como membro de
  guild e pedido de guild. Linha nova conferida de verdade: "Your character may not have a logout block." (PZ lock
  ou em combate).
- **Fora da lista**: "Your account must be protected by two-factor authentication." (decisão 5.7: sem 2FA).
- **Sempre cumpridas**, porque o Canary não tem o sistema: itens permitidos, conduct level, Tournament, Character
  World Transfer pendente, transação pendente da Store, Store em sincronia e namelock (personagem com namelock
  nem entra). A transferência de casa só é vista do lado de quem entrega a casa.
- **Argumentos de venda**, redação do print: `103 Sword Fighting (Loyalty bonus not included)`,
  `38810 Gold total in bank, inventory and depot` (sem separador de milhar; agora soma também as moedas do depot),
  `9 Achievement Points`, uma linha `Achievement "Nome" accomplished` por conquista,
  `Blessings active: 5/7, Twist of Fate active: no` (sempre oferecida) e
  `Total Charm Points 30, Unused Charm Points: 30`. Cada categoria aceita no máximo 256 linhas (o índice é um
  byte do id).
- Continuam com redação nossa (`ASSUMED(15.40)`): a linha do Magic Level (mesmo molde das skills), Store Assets,
  Prey and Hunting Tasks, Exaltation Forge e Bosstiary. "Character World Transfer available" não é oferecida
  (o Canary não tem transferência de mundo).
- **Recusa no login**: "You cannot log in with an auctioned character!".
- Cliente: a busca dos seletores voltou a ter a dica "Type to search", como no print.
- Testado: 25 testes unitários (regras e bytes) passam, compilados à parte; build local do Canary sem erro
  (`D:/canary-build/bin/canary.exe`, 2026-12-06 12:02), instalada no servidor em 2026-12-06 (anterior em `backup-exe/2026-12-06-textos-oficiais-leilao/`). Log da subida: protocolo 15.40, "Weapon proficiencies loaded!", online, nenhum erro ou aviso. Nada conferido em jogo.

### Fase 6: site Char Bazaar (5 dias)
- Laravel: `/bazaar` (leilões atuais, filtros), `/bazaar/{id}` (detalhes do personagem), lance com limite e
  reserva de 10% (mín. 51), `/bazaar/history` (últimos 30 dias), "meus leilões" com cancelamento, pagamento
  pendente.
- Lances gravam direto no banco em transação; o Canary só lê no server save e no fechamento.

### Fase 7: pagamento pendente no cliente e acabamento (2 dias)
- Tela "Character Auction Won" no login (seção 4.4), alimentada pelo login.
- Atualizar `docs/funcionalidades/store/analise.md`, o guia de protocolo, 07, 11 e 14, e escrever o roteiro de teste em jogo.

### Fase 8: teste em jogo de ponta a ponta (2 dias)
Build local do Canary e do OTClient (com backup dos executáveis), criar leilão, dar lances pelo site com duas
contas, fechar no server save, logar com o personagem na conta nova; repetir para cancelamento e não pagamento.

Total: cerca de 24 dias restantes de trabalho. Ordem obrigatória: 0 → 1 → 2 → 3 → 4; as fases 5 e 6 podem andar juntas
depois da 2; a 7 depende da 5.
