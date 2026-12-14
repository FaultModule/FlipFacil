# Regras do projeto FlipFacil

Regras para qualquer mudança no addon (código, interface ou documentação).
Leia antes de começar e confira no fim.

## 1. Idioma

- Respostas, documentação (`README.md`, `CHANGELOG.md`) e estas regras: em
  português, com acento.
- Código Lua (comentários e textos que aparecem no jogo): em português,
  **sem acento** nem cedilha (`preco`, `nao`, `voce`). Nenhum arquivo `.lua`
  usa acento hoje.
- Nomes de funções e variáveis: em inglês, no estilo que já existe
  (`BuildModel`, `LastBuy`, `StockCost`).

## 2. Organização em módulos

- Cada arquivo tem **uma responsabilidade**. A primeira linha diz qual:
  `-- FlipFacil: <o que o arquivo faz>`.
- Lógica (contas, dados) fica separada da tela: `Prices/`, `Recipes/`,
  `Market/`, `Trading/`, `Ledger/`, `Report/`, `Leveler/` e `Scan/` não
  criam frames; `UI/` só mostra e chama a lógica.
- Arquivo novo vai no `FlipFacil.toc`, **depois** dos arquivos de que
  depende. A ordem do `.toc` é a ordem de carga.
- A tabela de arquivos em "Estrutura do código" no `README.md` sempre
  mostra todos os arquivos e as funções principais de cada um.

## 3. Como os arquivos conversam (tabela `NS`)

- Todo arquivo começa com `local ADDON_NAME, NS = ...`.
- **Publicar**: no fim do arquivo, `NS.Nome = Nome`, só o que outro arquivo
  usa. O resto é `local`.
- **Usar algo de arquivo carregado antes**: no cabeçalho,
  `local A, B = NS.A, NS.B`.
- **Usar algo de arquivo carregado depois**: chamar `NS.Nome(...)` dentro de
  função, só na hora de usar. Nunca ler `NS.Nome` de arquivo posterior no
  nível do arquivo (ainda é `nil` na carga).
- Um nome só pode ser publicado por um arquivo.
- **Banco salvo**: quem usa `FlipFacilDB` declara
  `local DB` + `NS.OnDBReady(function(db) DB = db end)`. Nunca acessar
  `FlipFacilDB` direto (só `Core/Database.lua`).
- **Estado da sessão** que mais de um arquivo lê ou muda vai em `NS.State`,
  declarado com comentário em `Core/Core.lua`. Hoje: `ahOpen`, `scan`,
  `pendingFocus`. Evite criar campo novo: prefira deixar o estado `local` no
  arquivo dono e expor uma função.
- **Frames** pertencem ao arquivo que cria. Outro arquivo não mexe no frame:
  usa uma função publicada (ex.: `NS.ResetWindowPosition`,
  `NS.SetScanProgress`, `NS.IsPickerShown`).

## 4. Clean code

- Funções curtas, com nome que diz o que fazem. Uma função grande que faz
  várias coisas vira funções menores.
- Sem código repetido: lógica usada em dois lugares vira uma função (ex.:
  `ProfitLine` serve às duas linhas de lucro da ajuda na hora de anunciar;
  `StockCostIn` serve à coluna "% Custo" e, pela `StockCost`, à tela de venda).
- Uma conta mora num lugar só, no módulo de lógica dono do assunto (ex.:
  preço da última compra em `Trading/Purchases.lua`, não no relatório).
- Eventos: cada módulo registra os eventos que são dele. `Core/Events.lua`
  só encaminha os eventos gerais pro módulo dono.
- Constantes com nome (`MAX_ROWS`, `LED_W`), não números soltos no meio do
  código.
- Comentário explica o **porquê** e o formato dos dados, não repete o código.

## 5. Regras de negócio que valem pra todo o addon

- **Lucro sempre depois da taxa do leilão**: `preco * (1 - Fee())`. A taxa
  vem de `DB.fee` (`/ff taxa`).
- **Margem mínima**: `DB.margin` (padrão 15%, `/ff margem`). Preço mínimo pra
  bater a margem: `TargetSell(custo)`.
- **Cores de resultado** (mesmo critério em todo lugar, via `Color(pct)`):
  verde = 10% ou mais, amarelo = 3% ou mais, vermelho = abaixo disso.
  Em telas com margem (ajuda na hora de anunciar): vermelho = prejuízo,
  amarelo = lucro abaixo da margem, verde = bateu a margem. Prejuízo é
  escrito **PREJUIZO**.
- Preço com mais de 1 hora (`STALE`) é antigo: mostrar o relógio (`CLOCK`)
  ou "(antigo)".
- Dinheiro sempre por `Money(cobre)`.

## 6. Interface

- Toda coluna, botão ou caixa nova tem **texto de ajuda** (tooltip) ao
  passar o mouse: o que mostra, de onde vem a conta e a legenda de cores.
- Textos e rótulos não se repetem em cada seção quando podem ficar num
  lugar só (ex.: cabeçalho único de colunas na janela principal).
- Linha que pode ficar comprida: lembrar que os textos não quebram
  (`SetWordWrap(false)`) e cortam no fim. O mais importante vem primeiro.

## 7. API do jogo

- Chamada de API que pode não existir no Forever, ou falhar, vai em `pcall`
  ou com teste antes (`if C_AuctionHouse and C_AuctionHouse.X then`).
- Preferir a API nova com reserva pra antiga, como em `Core/Util.lua`
  (`(C_Item and C_Item.GetItemInfo) or GetItemInfo`).
- Erro que pode se repetir: avisar no chat **uma vez** por sessão (`Say`).

## 8. Banco salvo (`FlipFacilDB`)

- Tabela nova: incluir em `TABLES` (ou `UI_TABLES`) em `Core/Database.lua`.
- Mudança de formato de dados antigos: limpeza/migração em
  `Core/Database.lua`, nunca espalhada pelos módulos.
- Todo campo novo é documentado na tabela "Dados salvos (SavedVariables)"
  do `README.md`.

## 9. Documentação (toda mudança)

- `CHANGELOG.md`: entrada nova na seção da versão não lançada (hoje
  "1.2 (não lançado)"), dizendo o que mudou pra quem usa e onde está no
  código.
- `README.md`: atualizar a descrição da funcionalidade, a tabela de
  comandos (comando novo), "Dados salvos" (campo novo) e "Estrutura do
  código" (arquivo ou função principal nova).
- Comando novo do `/ff`: em `Core/Commands.lua` e também no `Help()`.

## 10. Verificação e entrega

- Não há interpretador Lua na máquina. Antes de entregar, conferir:
  - blocos balanceados (`function`/`if`/`for`/`do` ... `end`);
  - todo nome usado está declarado no arquivo, vem do cabeçalho (`NS`) ou é
    API do WoW;
  - nada é lido de `NS` na carga antes de algum arquivo anterior publicar;
  - todo arquivo `.lua` está no `.toc`.
- Dizer claramente o que **não** foi testado no jogo. Arquivo novo só
  carrega fechando e abrindo o jogo (`/reload` não basta): avisar quando
  criar arquivo.
- Mudança de comportamento só quando pedida. Em refatoração, manter o
  comportamento igual e dizer o que mudou de lugar.
- **Não fazer commit** sem o usuário pedir.
