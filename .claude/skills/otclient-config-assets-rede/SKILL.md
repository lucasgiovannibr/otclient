---
name: otclient-config-assets-rede
description: Configurações e assets do OTClient: config.otml e clientoptions.json do usuário, chave store_skip_purchase_confirmation, imagens da Store só pela URL (servidor web em HTTP/1.1), fontes .otfont e imagens oficiais. Use ao gravar preferências, adicionar imagens ou fontes, ou investigar por que uma imagem não aparece.
---

> Cópia de `docs/skills/otclient-config-assets-rede.md`. Ao alterar uma, altere a outra (ou rode `python tools/sync_skills.py`).

# Skill: configurações, assets, fontes e rede

## Objetivo e escopo

Usar ao gravar preferências do usuário, adicionar imagens ou fontes, baixar imagens por HTTP ou
diagnosticar por que uma imagem não aparece. Cobre `config.otml`, `clientoptions.json`,
`g_settings`, `.otfont`, `graphics_resources.rcc` e o download de imagens da Store.

## Quando NÃO usar

- Para o visual de uma janela (molduras, cores, fontes de texto): `otclient-design-visual`.
- Para copiar um print: `otclient-ui-reproducao-prints` (esta skill só cuida de onde a imagem ou a fonte é gravada e carregada).
- Para dados que vêm do servidor de jogo: `otclient-servidor-cliente`.

## Regras e padrões consolidados

### Arquivos de configuração do usuário

- Pasta: `%APPDATA%\otcr\otclient\otclient\`.
- `config.otml`: chaves de `g_settings` (`g_settings.set`, `getBoolean` etc.).
- `settings\clientoptions.json`: opções do cliente, atalhos e conjuntos de hotkeys.
- Testes não podem estragar esses arquivos: fazer backup antes e restaurar depois
  (o `clientoptions.json` precisa de backup explícito).
- Nunca restaurar nem sobrescrever atalhos do usuário sem um "sim" (já houve perda de F1/F2 num set de
  hotkeys durante testes). A cópia de segurança de um teste vive na pasta de rascunho da sessão, que é
  temporária.
- Dados por personagem: `characterdata/<id>/` na pasta de escrita.

### Chave da Store

- Opção `confirmStorePurchases` (client_options, padrão `true`, gravada no `config.otml`):
  em Opções > Misc. > Gameplay, "Confirm Store Purchases". Desligada, "Buy" compra direto.
  A janela de confirmação a desliga quando o usuário marca "Do not show this dialog again!"
  **e** confirma com "Buy"; marcar e clicar "Cancel" não muda nada. O botão Reset da aba a religa.
- Chave antiga `store_skip_purchase_confirmation`: se existir, a Store a apaga na primeira compra
  e desliga a opção (migração).

### Imagens

- Referência oficial: `graphics_resources.rcc/images` (+ `skin/classic`, `dynamic`).
- Store: figuras de produto, categoria e banner vêm **somente** de `coinImagesURL`
  (`13/<ícone>`, `64/<produto>`, caminho do banner). Locais ficam só as figuras da interface
  (botões, moedas, ícone Home, `dynamic-image-error`; o `dynamic-image-loading` fica em `data/images/ui/`, também usado pela Task Board).
- Exceção: camas não precisam de imagem no site. O servidor manda só o nome da figura, e o cliente as
  desenha pelos dois itens (tabela `STORE_BEDS` em `game_store.lua`, `UIItem:setSouthPartnerId`).
  Cama nova no catálogo do servidor precisa de uma linha na tabela, senão volta a usar a imagem.
- O mesmo vale para as figuras `Hireling_*.png` (habilidades, trajes, troca de nome e sexo):
  tabela `STORE_HIRELINGS`, com o outfit masculino de `HIRELING_OUTFITS_TABLE` e as cores do jogador.
  Traje novo no servidor precisa de uma linha na tabela.
- O servidor web das imagens precisa responder em **HTTP/1.1** (Apache, nginx e XAMPP respondem;
  `python -m http.server` precisa de `--protocol HTTP/1.1`). Em 1.0 o cliente dá
  "Cannot parse response code".
- Timeout de download: cerca de 2 s por imagem, uma por vez; com o endereço fora do ar a loja fica
  muito tempo com "carregando".
- `127.0.0.1` só serve para o próprio computador; para jogadores remotos usar IP/domínio do servidor.
- Não usar `localhost` no `coinImagesURL` com `php artisan serve`: ele escuta só em IPv4, o cliente
  tenta `::1` primeiro e o timeout de 2 s estoura ("Cannot connect ... Cancelled"). Usar `127.0.0.1`.
- Imagens com direitos da CipSoft (cache do cliente oficial, recortes de print): avisar antes de
  distribuir ou commitar.

### Codificação

- `data/locales/pt.lua`, `de`, `es` e `sv` são cp1252: editar sem regravar em UTF-8.

### Fontes

- Formato `.otfont`: `name`, `texture`, `height`, `glyph-size`, `space-width`, `spacing`,
  `y-offset`. Larguras dos glifos calculadas pela transparência da textura.
- Fontes criadas: `store-description` (Verdana Bold-11px com linhas 13px) e
  `store-description-italic` (mesma textura inclinada até 2px).
- Fontes medidas: `Verdana Bold-11px`, `-new`, `verdana-11px-antialised` (mais estreita), `-10px`.
- O nome de uma fonte é o `name:` de dentro do `.otfont`; nome errado cai na fonte padrão e só
  registra "Font ... not found" no log.
- Fontes são carregadas pelo módulo `client_styles` (`g_fonts.importFont`).

## Checklist / fluxo de trabalho

1. Preferência nova: escolher nome de chave claro, gravar só com confirmação do usuário e
   documentar como desfazer.
2. Imagem nova: procurar primeiro em `graphics_resources.rcc`; comparar pixels com a atual.
3. Download por HTTP: testar com servidor local em HTTP/1.1, com arquivo existente, inexistente
   (404) e endereço fora do ar.
4. Fonte nova: medir larguras no cliente e comparar com o print.
5. Antes de testar, backup de `config.otml` e `clientoptions.json`; restaurar no fim.

## Exemplos já resolvidos

- **Store só pela URL**: removidas as imagens copiadas para o módulo e o mapeamento de nomes; teste
  com servidor temporário em `127.0.0.1:8765` mostrou imagens carregando e "?" nas ausentes.
- **HTTP/1.0 vs 1.1**: primeiro teste falhou em todas as imagens por causa do protocolo do servidor
  de teste, não do cliente.
- **Confirmação de compra**: testes registraram "No" sem mudar nada, "Yes" com caixa marcada
  desligando `confirmStorePurchases`, compra seguinte direta, e a caixa em Opções religando.
- **Descrição da Store** em itálico: fonte gerada porque não havia Verdana Bold itálica.
