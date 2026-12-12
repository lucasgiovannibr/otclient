---
tipo: funcionalidade
status: vivo
area: roda
versao: "15.40"
---

# Roda do Destino, Gem Atelier e Fragment Workshop (mapa do sistema)

> **Atualização 2026-12-04:** depois deste levantamento a Roda foi auditada e corrigida (Grupos A a E: +5 vida/mana/capacidade por grau, perks de Revelation, Conviction, Beam, Mitigation etc.). Os valores atuais e o que falta estão em `docs/funcionalidades/roda-do-destino/analise-completa.md`; onde este guia divergir, vale o 24.

Levantamento de **2026-12-03** (só leitura, nada alterado em código). Serve de ponto de partida para corrigir,
otimizar e completar o sistema por partes. Detalhes de tela em `docs/referencia/catalogo-modulos.md` ("Wheel of Destiny"),
protocolo em `docs/projeto/analise-update-1540.md` (seções 2.1 e 6) e pendências em `docs/projeto/pendencias-1540.md`.

## 1. Peças e onde ficam

| Peça | Cliente (OTClient) | Servidor (Canary) |
|---|---|---|
| Janela e abas (Wheel, Gem Atelier, Fragment Workshop) | `modules/game_wheel/wheel.lua`, `wheel.otui`, `styles/{wheelMenu,gemMenu,fragmentMenu}.otui` | n/a |
| Estado da Roda, pontos, presets, importar/exportar | `classes/wheelclass.lua` (`WheelOfDestiny`), `classes/wheelnode.lua`, `classes/geometry.lua`, `classes/buttons.lua` | `creatures/players/components/wheel/player_wheel.{cpp,hpp}` |
| Bônus por fatia e textos | `classes/bonus.lua` (`WheelBonus`, `WheelConsts`, ordem das convicções) | `io/io_wheel.cpp` (tabelas de augments por vocação) |
| Encaixes de gema (8) | `classes/vessels.lua` (`GemVessels`) | `PlayerWheel::getUnlockedVessels`, `setActiveGem`, `removeActiveGem` |
| Gem Atelier (revelar, reshape, destruir, travar, equipar) | `classes/gematelier.lua` (`GemAtelier`) | `wheel_gems.{cpp,hpp}`, `PlayerWheel::revealGem/reshapeGem/destroyGem/toggleGemLock` |
| Fragment Workshop (graus I a IV, Bonus Summary) | `classes/workshop.lua` (`Workshop`) | `PlayerWheel::improveGemGrade`, `gemsGradeKV`, `getGemGrade` |
| Textos e ícones dos mods | `classes/icons.lua` (`RegularGemDescription`, `SupremeGemDescription`, `FlatSupremeMods`, `VocationSupremeMods`, `BasicMods`) | `enums/player_wheel.hpp` (`WheelGemBasicModifier_t`, `WheelGemSupremeModifier_t`) |
| Perks de magia e especiais | `classes/perks.lua` (`GemPerks`) | `io_wheel.cpp` (`initialize{Druid,Knight,...}Spells`) |
| Protocolo | `src/client/protocolgameparse.cpp` (`parseOpenWheelWindow`, `parseOpenWheelWindowVessels`, `parseGemAtelierResponse`), `protocolgamesend.cpp`, `game.cpp` | `protocolgame.cpp` (0x61, 0x62, 0xE7, envio 0x5F e 0xC5), `protocol_profile.cpp` (perfil 1540) |
| Saldos exibidos (ouro, lesser e greater fragment) | `onResourceBalance` em `wheel.lua` (`ResourceTypes.LESSER_FRAGMENT`, `GREATER_FRAGMENT`) | recursos enviados pelo servidor |

Tamanhos (linhas): `wheelclass.lua` 2989, `bonus.lua` 1888, `icons.lua` 1143, `workshop.lua` 680, `gematelier.lua` 464,
`wheelMenu.otui` 2713. O servidor tem `player_wheel.cpp` com 4249 linhas e `wheel_gems.cpp` com 948.

## 2. Fluxo de dados

1. Botão do painel principal (`game_mainpanel`, `wheelButton`) chama `toggle()`. Com cliente `< 1540` mostra aviso e não abre.
2. `g_game.openWheel(playerId)` envia **0x61** (`u32 playerId`).
3. Servidor responde **0x5F**. O C++ do cliente lê (ramo 1540) e dispara `g_game.onDestinyWheelVessels`; `GemVessels.onDestinyWheel` monta o estado (`WheelOfDestiny.create`).
4. Gem Atelier e Workshop usam o mesmo estado (`atelierGems`, `basicModsUpgrade`, `supremeModsUpgrade`, `equipedGems`).
5. Ações de gema: `g_game.gemAction(ação, ...)` envia **0xE7** (0 destruir, 1 revelar, 2 reshape, 3 travar, 4 melhorar grau; 5 confirmar o Reshape, ver Parte 7). Resposta **0xC5** (`onGemAtelierGem`, `onGemAtelierMods`) e novo 0x5F.
6. Aplicar a Roda: `sendApplyWheelVessels(pontos, vessels)` envia **0x62** (36 `u16`, `u8 máscara`, um `u16` por bit ligado).
7. Presets (nome, pontos, gemas) ficam no cliente (`loadWheelPresets`/`saveWheelPresets`) e saem em código de exportação (8 bytes de gemas).

## 3. Regras 15.40 já implementadas

- Sem domínio e sem afinidade: qualquer gema entra em qualquer encaixe da mesma qualidade.
- 8 encaixes nas qualidades `{lesser, regular, greater, lesser, greater, regular, greater, greater}`; o enésimo perk Gem Vessel completo (fatias 5, 7, 10, 15, 22, 27, 30, 32) abre o enésimo encaixe.
- Revelation Mastery nas fatias 9, 17, 20, 28 (+125 pontos no domínio do quadrante).
- Reshape: 125k + 1 lesser, 1kk + 2 lesser, 5kk + 3 greater (mod 0, 1, 2). Botão desativado sem ouro, fragmentos, fora do estado de troca ou com a gema travada (tooltip "Unlock the gem before reshaping it.", adicionado em 2026-12-03 após o teste da Parte 3).
- Workshop: +5 vida, mana e capacidade por grau; 1 ponto de promoção por mod no grau máximo; grau desbloqueado vale sempre.
- Limites do planner: recuo de cooldown 50%, resistência de gemas 30% somada, alcance 10, cadeia 12.
- Perks de magia iguais em todas as vocações por par de fatias (6/21, 8/29, 11/26, 13/24, 16/31).

## 4. Pacotes oficiais: conferência (2026-12-03)

Fonte: pseudocódigo do `client.exe` 15.40 em `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\decompilado\funcoes\`
(`140675e00` = 0x5F, `140672750` = 0xC5, `1406889b0` = 0x62, `140687000` = 0xE7). O tradutor automático marcava todos
como "revisar" por não interpretar as condições; lendo o pseudocódigo direto, **o cliente OTClient bate byte a byte**:

| Pacote | Resultado |
|---|---|
| S→C 0x5F | `u32 id, bool canView` e, se 1: `u8 changeState, u8 vocação, u16 pontos, u16 extras, 36 u16, u16 n {u16 item, u8 pontos}, bool monk, u16 hunting, u8 máscara` (bit 0x80 = encaixe 1 ... 0x01 = encaixe 8, um `u16` por bit ligado), `u16 n` gemas `{u16 id, bool travada, u8 qualidade, u8 mod1, [u8 mod2 se qualidade 1 ou 2], [u8 mod3 se 2]}`, `u8 n {u8,u8}` básicos, `u8 n {u8,u8}` supremos. Nada depois. **Confirmado.** |
| C→S 0x62 | 36 `u16` (0x24), `u8 máscara` (índice 0 = 0x80), `u16` por encaixe diferente de -1. **Confirmado**, inclusive o bit do primeiro encaixe. |
| S→C 0xC5 | `u8 tipo`; 0: `u16 gem`; 1: `u8 qualidade, u8 mod1, [u8 mod2 se qualidade 1 ou 2], [u8 mod3 se 2]`. **Confirmado** (o tradutor mostrava mod2 sempre por falta de leitura da condição). A mensagem protobuf se chama `GameserverMessageGemAtelierGemResponse` e guarda uma `Gem`. |
| C→S 0xE7 | `u8 ação`; 0 e 3: `u16 gem`; 1: `u8 qualidade`; 2: `u16 gem, u8 slot do mod`; 4: `bool, u8 posição`; 5: `u16 gem, u8 slot`. **Confirmado.** |

**Defeito achado e corrigido no servidor:** `ProtocolGame::sendGemAtelierGemRevealed`
(`canary-main/src/server/network/protocol/protocolgame.cpp`) mandava `0xC5` + `u16` **sem o byte de tipo**. O cliente lê o
tipo primeiro, então um byte do índice virava tipo e o outro virava opcode solto, que descarta o resto da mensagem
(inclusive o 0x5F que vem logo depois do Revelar). Agora manda `0xC5, 0x00, u16`. Original em
`D:\OT SERVER\backup\canary-1540-protocolo-2026-12-03\protocolgame.cpp`. **Compilado e instalado em 2026-12-03** (backup do exe anterior em `backup-exe/2026-12-03-before-gem-c5/`; **Revelar testado em jogo pelo usuário (2026-12-03): funciona**; regra do projeto:
servidor fechado e backup em `backup-exe/` antes de trocar).

**Ainda é hipótese** (precisa de captura): o fluxo oficial do Reshape. O client.exe tem `TGemAtelierReshapeModDialogController`, a
ação 2 manda gem + slot, a ação 5 também (gem + slot) e a resposta 0xC5 tipo 1 devolve uma gema (qualidade e mods). Leitura
provável: ação 2 pede a nova opção, o servidor responde com 0xC5 tipo 1 e a ação 5 confirma ou mantém. O Canary atual **aplica e cobra
na ação 2 e nunca manda 0xC5 tipo 1**; o OTClient trabalha assim e funciona, mas o "manter o mod atual" não existe. Também
não se sabe se o `bool` da ação 4 é "supremo" ou "básico": o cliente manda supremo = 0 e o servidor trata 0 como Greater,
o que é coerente com o Canary e foi usado em jogo.
- `onGemAtelierGem` e `onGemAtelierMods` chegam ao Lua, mas **nenhum módulo os usa** hoje.
- Pacote **0xBB** `SHAPEDPERKRESHAPEOFFERS` é da Proficiência, não da Roda.

### 4.1 Reshape e regras oficiais (investigação de 2026-12-03)

Textos do cliente oficial (`PARSE-CLIENT/1540/bin/client.en.qm`) e sinais Qt do `client.exe`:

- Texto do Reshape de gema: "lets you randomly re-roll each mod of the gem". O "manter o perk atual" do `qm` é da **Proficiência** (perks moldados), não da gema; para gema o `qm` não traz essa opção. A frase "pode manter o mod atual" das notícias continua sem confirmação.
- Ações 2 e 5 são emitidas por **sinais Qt** do controlador (`FUN_1406faf40` = ação 2, `FUN_1406fb050` = ação 5, ambas `gem u16 + slot u8`), sem chamador direto no decompilado. O fluxo entre elas não dá para ler só pelo Ghidra: **só captura real fecha**.
- Conclusão de 2026-12-03 (substituída em 2026-12-05, Parte 7): o Reshape ficava em um clique. Com o print oficial do diálogo, o fluxo em dois passos foi implementado como `ASSUMED(15.40)`.

Regras que o cliente oficial mostra (mensagens de erro), comparadas com o Canary atual (itens "falta" vão para a parte Servidor):

| Ação | Regra oficial | Canary hoje |
|---|---|---|
| Revelar | protection zone, Premium, ouro, ter gema não revelada, máximo de gemas reveladas ("You can carry a maximum of %1 revealed gems") | só ouro e gema; **falta** zona, limite (o valor %1 é desconhecido) |
| Reshape | protection zone, Premium, ouro, fragmentos "na posição", gema **destravada** | zona, Premium, ouro e fragmentos ok; **falta** checar travada |
| Destruir ("Dismantle") | protection zone, Premium, destravada, **fora do encaixe e com a configuração aplicada** | só destravada (e remove do encaixe sozinho); **falta** zona e fora-do-encaixe |
| Travar/destravar | protection zone | **falta** zona |
| Colocar/remover do encaixe | protection zone, Premium | Premium ok (0x62); **falta** zona |
| Melhorar grau (Workshop) | fragmentos e ouro; Workshop não abre ao ver a Roda de outro jogador | **falta** conferir zona |

### 4.2 Regras do servidor (parte 3, 2026-12-03)

Em `player_wheel.cpp` (`requireProtectionZone`, `WHEEL_MAX_REVEALED_GEMS = 225` em `wheel_definitions.hpp`). Originais em `D:\OT SERVER\backup\canary-1540-servidor-roda-2026-12-03\`.
- Revelar, destruir, travar, Reshape e melhorar grau: só em protection zone (mensagem oficial) e com Premium.
- Revelar: máximo de 225 gemas reveladas.
- Destruir: recusa gema travada e gema que está em um encaixe.
- Reshape: recusa gema travada.
- **Corrigido (falha de segurança):** `improveGemGrade` usava a posição do cliente como índice das tabelas de grau (49 e 95 posições) sem conferir; uma posição alta lia/gravava fora do vetor. Agora é conferida.
- Cliente: tooltip de Revelar dizia "temple" e misturava a frase de gema sem revelar; agora usa o texto oficial de protection zone (`GemStaticTooltips[2]`, e `[4]` no Reshape).
- Fora do escopo por falta de fonte: exigir que o mod melhorado exista em alguma gema do jogador.

### 4.3 Mods supremos: o que o client.exe 15.40 revela (parte 1, 2026-12-03)

A função `FUN_140e88650` do `client.exe` (string "Invalid SupremeMod value", achada com `ghidra-scripts\consultar-string.ps1`;
saída em `PARSE-CLIENT\dados-protocolo\decompilado\str_Invalid_SupremeMod_value.c`) valida o id do mod supremo que o servidor
envia. **São 114 ids válidos (0 a 113)**; o `WheelGemSupremeModifier_t` do Canary só tem 93 (0 a 92). Layout oficial (tipo de cada id:
0 Dodge, 1 Critical Extra Damage, 2 Life Leech, 3 Mana Leech, **4 augment de magia**, **5 Revelation Mastery**):

| Ids | Conteúdo | Conferido |
|---|---|---|
| 0 a 5 | gerais (5 = Gift of Life, 4 = Ultimate Healing) | igual ao Canary |
| 6 a 23 | Knight (RM em 21, 22, 23) | igual |
| 24 a 41 | Paladin (RM em 39, 40, 41) | igual |
| 42 a 58 | Sorcerer (RM em 56, 57, 58) | igual |
| 59 a 75 | Druid (RM em 73, 74, 75) | igual |
| 76 a 93 | Monk (RM em 91, 92, 93) | Canary vai até 92: **falta 1** |
| **94 a 113** | **20 ids novos, todos augments de magia (tipo 4)** | **ausentes no Canary e no cliente** |

Os 20 ids novos = os "4 supreme mods novos por vocação" das notícias (5 x 4). A ordem por vocação (94 a 97 Knight, 98 a 101 Paladin, 102 a
105 Sorcerer, 106 a 109 Druid, 110 a 113 Monk) é **provável, não confirmada**. O texto de cada um (magia e efeito: dano, crítico ou recarga) e os
valores por grau **não estão nesta função**; só aparecem no cliente oficial ao ver uma gema com o mod. O padrão dos existentes é dois por
magia (Base Damage + Critical Extra Damage), então os 4 novos devem ser as duas magias novas de cada vocação.

Impacto no que já existe: `m_supremeGrades` do Canary tem 95 posições (precisa de 114); o servidor manda 23 supremos por vocação (`0x17` fixo)
e o cliente mostra 69 de 73 mods. Para fechar é preciso, **para cada id 94 a 113: magia, efeito e valores dos graus I a IV**.

**Resolvido pelo executável (2026-12-03):** a tabela completa dos mods supremos (magia, efeito e valores dos 4 graus) está dentro do `client.exe` e foi extraída para
`docs/funcionalidades/roda-do-destino/mods-supremos.md` (dados brutos em `PARSE-CLIENT/dados-protocolo/mods_supremos_1540.json`). Os 20 ids novos (94 a 113) têm magia, efeito e valores; só os
pares "efeito 10 e 5" (Chivalrous Challenge e Lightning) e a magia oficial 317 (Druid, provável Forked Glacier) continuam sem nome. Além disso, **23 mods atuais têm valor diferente do oficial**.
**Aplicado (2026-12-03, sem teste em jogo):** Canary (`enums/player_wheel.hpp` com ids 94 a 113, `wheel_gems.cpp` com os 23 valores corrigidos e os mods novos,
listas por vocação, `m_supremeGrades` com 114 posições, contagem de mods no pacote 0x5F agora por vocação em vez de fixa em 0x17, os dois mods de "efeitos" fora do sorteio em
`Vocation::getSupremeGemModifiers`) e cliente (`icons.lua`, `workshop.lua`). Também corrigido: Ice Burst é 61/62 e Terra Burst 63/64 (estavam trocados nos dois lados);
Druid Nature's Embrace recarga 10 s (era 5), Monk Focus Serenity 150 s (era 300) e Spirit Mend agora escala por grau. Gemas já guardadas com os ids 61 a 64 trocam de magia.
Backups em `D:\OT SERVER\backup\canary-1540-mods-supremos-2026-12-03\`.

## 5. O que sabemos que falta (lista viva)

1. **Mods supremos novos**: 4 por vocação (oficial 73 contra nossos 69). Bloqueado por falta de dado (nome, valores dos graus I a IV, id). O servidor tem 93 supremos no enum (6 gerais + 17 ou 18 por vocação). Dado só sai de prints do Atelier oficial ou do planner.
2. **Visual** dos graus II a IV bloqueados no Workshop e cor dos encaixes travados: diferem um pouco do oficial.
3. **Reshape no servidor**: só o fluxo principal foi testado em jogo ("manter o mod atual" não confirmado).
4. **Sem valor nos dados**: +1 de alcance do Flurry of Blows e duração do Divine Dazzle.
5. **Captura real** só para o fluxo do Reshape (ações 2 e 5, 0xC5 tipo 1); o resto do protocolo já foi conferido com o pseudocódigo oficial.
6. Códigos de exportação antigos (4 bytes de gemas) não trazem as gemas certas.
7. Fragment Workshop e Atelier em qualquer protection zone: conferir se o servidor valida a regra (hoje só a regra de templo do Reshape está descrita).
8. Teto de resistência 30% (por elemento ou somado: fontes divergem).

## 6. Pontos para investigar na fase de revisão (ainda sem verificação)

- Tamanho de `wheelclass.lua` e `bonus.lua`: tabelas e lógica misturadas; candidato a dividir por responsabilidade.
- `onGameStart` usa `>= 1310` para carregar presets, mas `toggle` bloqueia `< 1540`; revisar a coerência.
- `exportCodeWindow` é destruído duas vezes seguidas em `onGameEnd` (código repetido).
- Testes: só offline com pacotes simulados; falta roteiro em jogo para Atelier e Workshop (como o `docs/funcionalidades/stash/roteiro-teste.md`).

## 7. Como seguir (uma parte por vez, só passa para a próxima quando a atual estiver fechada)

Ordem proposta, cada parte com critério de pronto próprio:

1. **Dados e regras**: fechar os 4 mods supremos por vocação, tetos, Reshape (fonte: planner oficial e `client.en.qm`).
2. **Protocolo**: capturar/confirmar 0x5F, 0xC5, 0xE7, 0x62 e remover `ASSUMED(15.40)`.
3. **Servidor**: validar regras (zona de proteção, Premium, custos) e persistência.
4. **Cliente/tela**: Atelier e Workshop conforme prints; ajustes de visual.
5. **Organização e otimização** do código Lua.


## Parte 4: visual (2026-12-03)

- **Ícones dos mods supremos**: `data/images/game/wheel/icons-skillwheel-suprememods.png` tinha 94 ícones (3290 px) e os ids 94..113 caíam fora da imagem. Trocada pela oficial de `graphics_resources.rcc` (3990 px, 114 ícones; mesma ordem, só cor diferente). Original guardado em `D:\OT SERVER\backup\cliente-1540-workshop-2026-12-03\`. Atelier e Workshop cortam por `id * 35`, sem mudança de código.
- Graus II-IV bloqueados no Workshop: o código já deixa em preto e branco e cinza (`#707070`) o que está acima do grau atual; falta conferir em jogo.
- Textos "Special effect" dos ids 97 e 105 seguem como `ASSUMED(15.40)`: o `client.en.qm` não traz a descrição do efeito 10+5.
- **Centralização**: os ícones supremos 0..3 (mods gerais) têm o desenho de 30x30 colado no canto inferior esquerdo do quadro de 35x35 (tanto na imagem antiga quanto na oficial), então apareciam deslocados. `SupremeIconClip(id)` em `gematelier.lua` recorta só o desenho (`id*35 5 30 30`) e é usada no Atelier, nos encaixes e no Workshop. Os outros 110 estão centralizados (medido pelo centro de massa do alfa).
- **Selo dentro da imagem**: nos ícones supremos 4..113 o selo do canto superior direito faz parte da arte, então o círculo fica embaixo à esquerda da célula de 35x35. O Workshop compensa com `margin-left: 3` e `margin-bottom: 2` (`fragmentMenu.otui`); o Atelier e os encaixes (`drawMod` em `gematelier.lua`) agora usam os mesmos valores.
- **Parte 4 fechada (2026-12-03)**: ícones oficiais, centralização (mods 0..3 e ícones com selo) e botão de Reshape com gema travada confirmados em jogo. Resta só o texto oficial dos efeitos dos ids 97 e 105 (`ASSUMED(15.40)`), que depende de captura real.

## Parte 5: código (2026-12-03)

Feito (`wheel.lua`, sem teste em jogo):
- Bloco duplicado de `exportCodeWindow` no `onGameEnd` removido.
- **Removido em 2026-12-05 (cliente de versão única, `docs/referencia/versao-unica.md`)**: a constante `WHEEL_MIN_CLIENT_VERSION` e as duas checagens abaixo. Histórico: versão mínima numa constante, `WHEEL_MIN_CLIENT_VERSION = 1540`, usada no `onGameStart` (antes `>= 1310`) e no `toggle` (antes `< 1540`). Com cliente abaixo de 15.40 o módulo se descarrega sozinho, em vez de mostrar a caixa de aviso.

Feito (sem teste em jogo): os presets saíram do `wheelclass.lua` para `classes/presets.lua` (criar, renomear, apagar, importar, exportar, salvar e carregar; 988 linhas). O `wheelclass.lua` ficou com 2005 linhas. O `wheel.otmod` carrega `classes/presets` logo depois de `classes/wheelclass`. `normalizeEquipedGems` e `defaultExportString` agora também existem como `WheelOfDestiny.normalizeEquipedGems` e `WheelOfDestiny.defaultExportString`, e o `presets.lua` os pega por apelido local. Conferido por script: as 67 funções são as mesmas, nenhuma linha se perdeu e só entraram 6 linhas novas. Backup dos originais em `D:\OT SERVER\backup\cliente-1540-presets-2026-12-03\`.

Ainda não feito: `bonus.lua` (1888 linhas, quase só tabela de dados); dividir só se for editar muito.

Coluna **Points** da lista de presets: mostra os pontos gastos (soma de `pointInvested`), não os que sobram. O preset ativo atualiza ao vivo por `WheelOfDestiny.refreshActivePresetPoints()` (chamada em `checkApplyButton`); os demais mostram o valor salvo. Confirmado em jogo.

**Parte 5 fechada (2026-12-03)**: presets em `classes/presets.lua` e correções do `wheel.lua` confirmadas em jogo. O `bonus.lua` fica como está.


## Parte 6: revisão visual com os prints oficiais (2026-12-05)

Comparação pixel a pixel com quatro prints do cliente oficial 15.40 (conta **free**, fora de troca: Wheel of Destiny, Gem Atelier,
Fragment Workshop e o diálogo Reshape). Teste **offline** (jogador e pacotes simulados), em inglês e português; falta o teste em jogo.

**Confirmado pelos prints e pelo `client.en.qm`**

- O diálogo **Reshape** de gema existe na 15.40: título "Reshape", cards "Current Mod" e "New Mod", botões "Keep" e "Replace"
  (chaves `skill_wheel_mod_reshape_dialog_*`). Isso corrige a nota da seção 4.1: o "manter o mod atual" vale para gema. O cliente
  e o Canary passaram a usar o fluxo em dois passos (ação 2, 0xC5 tipo 1, ação 5), ver **Parte 7**; a ordem dos pacotes segue **sem captura**.
- Textos oficiais usados: aviso de Premium e ajuda do painel Information, tooltips de Reshape, Dismantle e Enhance, confirmação
  "Dismantle Gem", tooltip dos pontos de promoção, "You haven't made any changes in the Wheel of Destiny." e o aviso de fechar sem salvar.

**O que mudou no cliente**

- Abas do topo: eram imagens com o texto desenhado (recorte antigo). Agora são `WheelTabButton` com texto real e os ícones oficiais
  (`icon-skillwheel-large`, `icon-gematelier`, `icon-fragmentworkshop`).
- Rodapé: botão da Store (botão azul + `icon-store-16x10`), números com a fonte `verdana-11px-antialised-wide` (mesma textura,
  1px entre os dígitos, largura igual à do oficial).
- **Ok, Apply e Reset** só ficam ativos com alteração pendente (pontos ou gemas diferentes do que o servidor tem); sem alteração
  mostram o tooltip oficial. **Reset** desfaz o que ainda não foi aplicado (`revertWheelChanges`, `ASSUMED(15.40)`: antes zerava a
  roda e enviava). **Close** sempre ativo; com alteração pendente pergunta se quer salvar (`closeWheel`). O estado de referência
  fica em `WheelOfDestiny.serverState` (gravado no 0x5F e a cada Apply).
- Fatias preenchidas: a cor era sólida. Agora é translúcida (`WHEEL_FILL_OPACITY`) com o shader `wheel_slice`, e a textura do fundo
  da roda aparece por baixo.
- Shaders de widget: `image-shader:` e `setImageShader` **não existem**; só `shader:` no OTUI e `setShader(nome)`. O shader precisa
  multiplicar por `u_Color` e `u_Opacity`, senão a opacidade do widget é ignorada. O cinza dos graus travados e das gemas em
  encaixe travado usa `widget_grayscale` (`modules/corelib/shaders/`, registrado em `corelib/ui/uiproficiencyperk.lua`).
- Painel Information parado: aviso de Premium (laranja) para conta free, texto de ajuda para Premium.
- Revelation Perks em ordem alfabética, com "Gift of Life", nome cortado com "..." e ⓘ por linha; ⓘ nos títulos Conviction Perks e
  Vessels; Mitigation "0%".
- Gem Atelier: mods centralizados, linhas do Gem Revelation e nomes em duas linhas no passo de 13px, textos oficiais.
- Fragment Workshop: círculos com passo de 103px, textos de grau centrados no círculo, coluna direita do resumo alinhada à
  esquerda, custo no formato "5,000 k", moldura de seleção por fora do card.

**Diferenças que restaram**

- Títulos dos painéis (Selection, Dedication Perks, Bonus Summary...) e "Current Preset": no oficial o texto é cerca de 10% mais
  largo (espaçamento fracionado da fonte); com fonte bitmap não dá para igualar (1px a mais por letra passa do ponto).
- Título "Information" da aba pequena ainda vem de imagem com texto (7px à direita do oficial).
- Custos do Reshape no painel Modify Gem usam "1 kk"/"5 kk"; não há print oficial desse painel com gema selecionada.
- A cor exata das fatias cheias não foi medida em print oficial com fatia completa (só a transparência foi ajustada).

## Parte 7: diálogo Reshape em dois passos (2026-12-05)

Fonte: print oficial do diálogo (15.40) e nomes do `client.exe` (`attemptReshapeGem`, `reshapeGem(GemId, ModIdx)`,
`temporaryReshapedGemChanged`, `TGemAtelierReshapeModDialogController` com `confirmReshape`/`cancelReshape`/`chooseNewMod`,
`GemAtelierGemReshapeDialog.qml`, `ModReshapeData`). Os bytes dos pacotes são os já conferidos (seção 4); **a ordem do fluxo é
suposição** `ASSUMED(15.40)`, sem captura real.

Fluxo implementado:

1. Botão Reshape do mod: cliente envia **0xE7 ação 2** (`u16 gema, u8 slot`).
2. Servidor valida (protection zone, Premium, gema destravada, ouro, fragmentos), **cobra**, sorteia o mod novo e guarda a oferta
   em memória (`PlayerWheel::m_pendingGemReshape`: uuid da gema, slot, mod). A gema **não** muda. Responde **0xC5 tipo 1**
   (`u8 qualidade, mods...`) com a gema como ficaria (`sendGemAtelierReshapedGem`) e reenvia saldos e a janela.
3. Cliente (`GemAtelier.onReshapeOffer`, ligado a `g_game.onGemAtelierMods`) abre o `ReshapeDialog`: "Current Mod" e "New Mod".
4. **Replace**: cliente envia **0xE7 ação 5** (`u16 gema, u8 slot`); servidor (`PlayerWheel::confirmReshapeGem`) aplica a oferta se
   gema e slot conferem. **Keep** (ou Esc): só fecha, nada é enviado; o custo já foi pago.
5. A oferta vive só em memória: perde-se ao deslogar ou ao pedir outro Reshape. Ação 5 sem oferta é ignorada.

Onde está:

- Cliente (só Lua/OTUI, sem recompilar): `classes/gematelier.lua` (`showReshapeDialog`, `GemAtelier.onReshapeOffer`,
  `GemAtelier.closeReshapeDialog`, `ACTION_CONFIRM_RESHAPE`), `styles/gemMenu.otui` (`ReshapeDialog` 574x236, `ReshapeModCard`),
  `wheel.lua` (liga o evento; fecha o diálogo ao esconder a janela), `pt.lua` ("Mod atual", "Novo mod", "Manter", "Substituir").
  Um 0xC5 tipo 1 sem pedido pendente não abre nada. Enquanto o diálogo está aberto, um escudo cobre a janela da Roda.
- A moldura dourada do botão Replace é o componente `TibiaRectangleHighlight` (imagem oficial `rectangle-highlight.png`, 1 px por fora do botão, como no QML `0x18798b0`); ver `docs/referencia/design-system.md`. No print a moldura parece mais pálida que a imagem (compressão do print ou outra origem): conferir em jogo.
- **Luz que corre na moldura do Replace**: no cliente oficial uma luz percorre a borda dourada (relato do usuário; no print a
  borda esquerda e a de cima estão quase brancas). No `client.exe` não há recurso para isso: `TibiaRectangleHighlight` é um
  `BorderImage` parado e o `ButtonHighlightAnimation` (folha `button-store-animation.png`) é o brilho diagonal **dentro** do
  botão Store, que não é o efeito daqui. Por isso a luz é feita em Lua (`startReshapeShine` em `gematelier.lua`): 48 pontos
  brancos de 1 px sobre a moldura, com opacidade em degradê linear (pico no meio, zero nas pontas), uma volta a cada 2 s,
  sentido horário. `ASSUMED(15.40)`: comprimento,
  velocidade, cor e sentido; ajustar comparando com o cliente oficial.
- Canary: `enums/player_wheel.hpp` (`WheelGemAction_t::ConfirmReshape = 5`), `player_wheel.{hpp,cpp}` (`reshapeGem` em dois
  passos, `confirmReshapeGem`, `PendingGemReshape`), `protocolgame.{hpp,cpp}` (leitura da ação 5, `sendGemAtelierReshapedGem`),
  `game.cpp` (protocolo antigo: reshape e confirmação seguidos, comportamento anterior mantido). Originais em
  `D:\OT SERVERackup\wheel-reshape-dialog-2026-12-05\`.

**Atenção à dupla cliente/servidor**: com o cliente novo e o `canary.exe` antigo, o Reshape continua funcionando em um clique
(o servidor antigo não manda 0xC5 tipo 1, o diálogo não abre). Com o servidor novo e um cliente sem o diálogo, o ouro é cobrado
e o mod nunca troca.

Testado: **offline** (pacotes e jogador simulados) em inglês e português: clique envia ação 2, a oferta abre o diálogo, Replace
envia ação 5 e fecha, Keep fecha sem enviar, oferta sem pedido não abre nada; comparação lado a lado com o print. Canary:
**compilado** (`D:\canary-buildin\canary.exe`, 2026-12-05 11:58), ainda **não instalado nem testado em jogo**.

Roteiro de teste em jogo (depois de instalar o `canary.exe` novo):

1. Em protection zone, com Premium, gema destravada, ouro e fragmentos: anotar ouro, fragmentos e o mod. Clicar em Reshape.
   Esperado: diálogo com o mod atual à esquerda e outro mod à direita; ouro e fragmentos já descontados.
2. **Keep**: diálogo fecha, a gema mantém o mod antigo, o custo não volta.
3. Reshape de novo e **Replace**: a gema passa a mostrar o mod novo; o Bonus Summary da Roda acompanha se a gema está equipada.
4. Reshape, e com o diálogo aberto deslogar; ao voltar a gema tem o mod antigo (oferta perdida, custo pago).
5. Repetir nos três slots (lesser, regular, supreme) e conferir que gema travada, sem ouro ou fora de protection zone não abre diálogo.
6. Diferenças visuais conhecidas: título do card 1 px mais baixo que o oficial; o leve brilho dourado dentro do botão Replace não é reproduzido.

## Parte 8: cor das fatias pelo planner oficial e ajustes do teste em jogo (2026-12-05)

Fonte: planner oficial (tibia.com, `wheelofdestinyplanner.min.js`, lido em 2026-12-05) e print oficial da roda completa.

**Cor das fatias.** O planner desenha cada fatia sobre o fundo com `globalCompositeOperation = "lighter"` (soma):

- fatia disponível: a forma inteira na cor "unlocked"; parte preenchida (do centro para fora): cor "fill" por cima;
- cores `#rrggbbaa`: verde `#46b21c31` / `#94c4126b`, vermelho `#ae143431` / `#ef1a386b`, verde-água `#198d4031` / `#18cd8f6b`,
  roxo `#841d9e31` / `#e618da6b`; fatia sob o mouse `#80808067`.

No cliente:

- **Motor (C++)**: novo `CompositionMode::LIGHTER` (`GL_SRC_ALPHA, GL_ONE`) e propriedade de widget `image-blend-add: true`
  (Lua `setImageBlendAdd`/`isImageBlendAdd`, em `meta.lua`). Exige o `otclient.exe` de 2026-12-05 12:40 em diante; no
  executável antigo a propriedade é ignorada e a fatia sai com mistura normal (mais apagada).
- **Lua**: `WHEEL_SLICE_COLORS` e `WHEEL_HOVER_COLOR` em `wheel.lua` (`setupSliceColors`); as imagens de
  `wheel-colors/` só dão a **forma** (alfa), a cor vem do `image-color` pelo shader `shaders/mask.frag`. Nenhuma imagem
  nova: não gerar imagem por fatia.
- Conferido offline: os pixels das quatro cores completas batem com o print oficial (ex.: verde 113,154,51 sobre a
  célula clara do fundo).

**Outros ajustes** (todos testados offline, jogador e pacotes simulados):

- Lista **Vessels**: valores sempre com sinal; `%` em aumentos, mitigação e mods supremos de porcentagem; aumento de
  cooldown mostra "-2s"; o nome usa a largura livre e só é encurtado se não couber (`vesselValueText`, `configureVessels`).
  Antes a soma de dois mods perdia o "+" e o `%`.
- Painéis **Selection** e **Information**: texto do Conviction Perk com quebra automática (`convictionParagraph`,
  `text-wrap`), sem cortar à direita; barra "0 / N" sem o pixel colorido quando a fatia está vazia
  (`WheelOfDestiny.setSliceProgress`).
- Botão da **Store** no rodapé: só para conta free (`showInformationIdle`).
- **Gemas ao zerar os pontos**: `resetWheel` não tira mais as gemas dos encaixes; gema em encaixe travado fica sem
  efeito e volta a valer quando o perk Gem Vessel é preenchido (o Canary já guardava assim: só os encaixes abertos contam).
- **Reshape sem janela em jogo**: acontece com o `canary.exe` antigo (ver Parte 7); o diálogo só abre com o servidor novo.

**Ajustes do segundo teste em jogo (2026-12-05):**

- Barra do painel **Information** (`dedicationPB2`): a imagem era recolocada logo depois de removida, por isso o pixel
  continuava em 0; agora só é posta com pontos (`> 0`).
- Lista **Vessels**: linhas de 16px (eram 20), como as de Dedication Perks.
- **Reshape**: o diálogo toma o lugar da janela da roda (a roda é escondida ao abrir e volta em Keep/Replace), como a
  caixa de "alterações não salvas"; janelas não ficam sobrepostas. Com o diálogo aberto o atalho da roda é ignorado
  (`GemAtelier.isReshapeOpen`).
- Painel **Modify Gem** (`AtelierModEntry`, `drawModEntry`): o texto do mod tinha altura fixa de 2 linhas e cortava em
  cima e embaixo quando quebrava em 3 ou 4. Agora a altura segue o número de linhas, o resto da entrada desce, a lista
  começa 6px abaixo do botão (eram 22) e, se a soma passar da altura da lista (`LIST_HEIGHT`), as entradas cedem a
  faixa livre de baixo. O texto usa a largura toda do painel (144px). Sem print oficial com gema selecionada: layout
  ASSUMED(15.40).

- Lista de gemas do Atelier: 12 por página (3 filas de 4), como no oficial; eram 8 (`GEMS_PER_PAGE`, `num-lines` em `gemMenu.otui`).

## Parte 9: botões de pontos (2026-12-12)

Regras lidas no QML (`SkillWheelTileInformation.qml`) e no `client.exe` 15.40, testadas offline (suíte `autorepeat`):

- Passo de -1/+1 e do botão direito: 1; Shift 10; Ctrl 100; os dois 1000 (`getPointStep`). Segurar -1/+1 repete de 1 em 1.
- Adicionar é limitado pelos pontos livres e pelo que cabe na fatia; tirar, pelo que a fatia tem (`addPoints`, `removePoints`).
- Botão direito na fatia: sem tecla enche; com tecla soma o passo (Alt sozinho = 1); fatia cheia, ou sem pontos livres, é esvaziada.
- `changeState` 1 soma e tira, 2 só soma, qualquer outro só mostra. `canAddPoints` sozinho é a regra das fatias, usada também
  para conferir os pontos que vêm do servidor; para o jogador, usar `canIncrease`.
- O painel atrás dos botões (`addArea`, `rmvArea`) diz por que estão desativados, com os textos oficiais.
