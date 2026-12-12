---
tipo: funcionalidade
status: vivo
area: store
versao: "15.40"
---

# Store: notas de implementação

Seções extraídas de `projeto/ambiente-local.md` na reorganização de 2026-12-06 (texto original, sem alteração; cada seção mantém a data em que foi escrita).

## Casks e revalidação da compra (2026-12-03)

- Servidor (Lua, vale ao reiniciar; originais em `D:/OT SERVER/backup/store-casks-2026-12-03/`):
  - Casks: a categoria `Casks` (`catalog/consumables_casks.lua`) tem `transferableOnly = true`; `gamestore.lua` marca cada
    oferta e `canPayForOffer`/`makeCoinTransaction` (`player.lua`) cobram só as coins transferíveis, nunca as normais. Alerta:
    "You don't have enough transferable coins.". O cliente já seguia essa regra (nome termina em "Cask").
  - Revalidação: `parseBuyStoreOffer` (`parsers.lua`) chama `canBuyOffer` também na compra com coins (antes só com tokens), então um
    pacote forjado não compra produto indisponível, já possuído ou desativado; o aviso é o motivo do `canBuyOffer`.
- Testes: `tests/lua/test_gamestore_purchase_rules.lua` (novo; casks com coins normais recusados e sem cobrança, com
  transferíveis comprados, oferta não-cask ainda usa coins normais, montaria já possuída recusada, oferta desativada
  recusada). Os demais testes da Store do servidor também passam (bootstrap, entregas, tokens, banners, task board).
  `test_gamestore_cosmetic_tokens.lua` foi corrigido (jogador simulado sem `getClient` desde a 15.40 e `coin_type` 3).
  Rodados no LuaJIT do OTClient com módulo temporário. **Falta ver em jogo** (comprar um cask só com coins normais e
  com transferíveis; tentar comprar algo já possuído).

## Destino dos banners da Home (2026-12-03)

- Servidor (Lua, vale ao reiniciar; originais em `D:/OT SERVER/backup/store-banners-2026-12-03/`): `HomeBanners.offers`
  em `data/modules/scripts/gamestore/gamestore.lua` (nome do produto na mesma posição de `images`: "Full Armoured
  Archer Outfit" e "Podium of Tenacity") e `sendHomePage` em `data/libs/gamestore/senders.lua` manda o id da oferta no
  banner tipo 4 (0 se o nome não existir). O cliente não mudou: `openBanner` pede a oferta e a Store abre a categoria
  com ela focada.
- Teste: `tests/lua/test_gamestore_home_banners.lua` (catálogo real: cada banner resolve para uma oferta e uma
  categoria). Rodado no LuaJIT do OTClient com módulo temporário. **Falta ver em jogo** (clicar nos dois banners).

## Details do History (2026-11-29)

Código enviado ao fork (`container-sort`, commit `fa1fea9`) e já copiado para a pasta local do Canary.
O `canary.exe` do build (Actions, run 46323467564) foi instalado em 2026-11-29; o anterior está em
`canary-main\backup-exe\2026-11-29-history-details\`. Falta iniciar o servidor (a migration 60 cria
`store_history_market`) e testar uma venda real. Só vendas de coins feitas depois disso aparecem no
History com Details.

## Pendências da Store (2026-11-29)

Character Auction e destino do clique nos banners da Home: ver a seção "Pendente" de `docs/funcionalidades/store/analise.md`.

## Promoção na Store (preço antigo e prazo)

Desde 2026-12-12 a promoção segue o oficial: nas listas, na Home e no painel do produto o preço antigo aparece riscado dentro da caixa de preço, e o tooltip traz o desconto e o tempo (`-20%, 3 d left`, `getSaleShort` em `modules/game_store/game_store.lua`). Os textos antigos "Before: / Ends in" saíram. Regras em `docs/referencia/catalogo-modulos.md` (Store).

## Indicador no botão Store (pacote 0x19)

O servidor envia `0x19` (u8 sale, u8 new) no login a clientes 1540 ou mais (script `data/scripts/creaturescripts/player/store_button_indicators.lua`, só Lua, vale ao reiniciar). Sale = alguma oferta em `STATE_SALE` ainda válida (mesma regra do dia do mês das páginas); new = alguma oferta em `STATE_NEW`. Como o catálogo marca ofertas novas sem prazo, o selo "new" fica aceso enquanto houver alguma. No cliente, `parseStoreButtonIndicators` (C++, precisa do `otclient.exe` recompilado) chama `g_game.onStoreButtonIndicators`, e `modules/game_mainpanel/mainpanel.lua` mostra/esconde `flagNew` e `flagSale` sobre o botão; ao sair do jogo somem. Imagens e posição dos selos no botão: `ASSUMED(15.40)`.

## Grupos, popularidade e novidade na Store

- **Layout 15.40 conferido** em `pacotes 1540/servidor_para_cliente/store/0xFC_STOREOFFERS.txt`: o cabeçalho tem u8 + lista de strings (o menu "Show All") e cada produto termina em u8 tryOn, **string16**, u16, u32, bool, u16. O campo que o OTClient lia como `collection` (u16) é na verdade uma string; vazia tem os mesmos 2 bytes do u16 0. Que essa string seja o nome do grupo do produto é `ASSUMED(15.40)` (combina com o menu do cabeçalho).
- Cliente: para 1540 o C++ lê `offer.collectionName` (string; 1311 a 1539 continuam com o u16 `collection`). `game_store.lua` filtra pelo grupo escolhido em "Show All" e ordena "Most Popular First" por `popularityScore` (empate: ordem do catálogo); "Newest First" já usava `stateNewUntil`. Precisa do `otclient.exe` recompilado.
- Servidor (só Lua, vale ao reiniciar): `store.lua` tem `getPopularityScore(name)` (lê `store_history` com `coin_amount < 0`, soma as linhas "Nome (detalhe)", teto u16, cache de 10 min) e `getNewUntil(offer)`; `senders.lua` (`sendShowStoreOffers`) envia os grupos no cabeçalho e, por produto, grupo/popularidade/novidade. Para criar um grupo, ponha `group = "Nome"` nas ofertas do catálogo; nada foi inventado.
- Testes: `tests/lua/test_gamestore_popularity_groups.lua` (decodifica a página inteira no layout oficial). Backup dos originais em `D:\OT SERVER\backup\store-popularity-groups-2026-12-03\`.

## Compras de coins no Market no History

`Game::playerAcceptMarketOffer` (`src/game/game.cpp`, função `recordMarketCoinTransaction`) agora grava no `store_history` a linha de **compra** de coins (coin_type 1, valor positivo, descrição "Purchased via the Market", `ASSUMED(15.40)`: o texto oficial não foi encontrado) e os dados em `store_history_market`, para o comprador, nas duas direções da oferta (aceitar oferta de compra ou de venda). A venda segue como antes ("Transferred via the Market", valor negativo). `senders.lua` marca as duas descrições com o botão Details; o pedido de detalhes (opcode 225) usa a mesma tabela. Compilado com `D:\canary-build-compilar.cmd` (sem instalar). Original em `D:\OT SERVER\backup\market-history-purchases-2026-12-03\game.cpp`. Sem o `canary.exe` novo, compras não aparecem no History.
