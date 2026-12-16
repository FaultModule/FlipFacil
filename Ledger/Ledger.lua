-- FlipFacil: extrato: registra compras, vendas, depositos, fabricacao e desencanto
local ADDON_NAME, NS = ...
local State = NS.State
local DB
NS.OnDBReady(function(db) DB = db end)
local ESSENCES, NAMES, After, Fee, GetInfo = NS.ESSENCES, NS.NAMES, NS.After, NS.Fee, NS.GetInfo
local ItemName, Money, NameOf, Say = NS.ItemName, NS.Money, NS.NameOf, NS.Say
local CanDisenchant, OwnChanged = NS.CanDisenchant, NS.OwnChanged
local LedgerAdd

---------------------------------------------------------------------------
-- Extrato: quanto saiu (compras) e quanto voltou (vendas) no leilao
---------------------------------------------------------------------------
-- DB.ledger = movimentos, do mais antigo pro mais novo:
--   { t, k, id, n, q, v, ... }   v = valor em cobre (sempre positivo)
--   k = "compra"    comprou no leilao (commodity ou item com compra direta)
--   k = "venda"     pegou no correio o dinheiro de uma venda: v = preco de
--                   venda menos a taxa do leilao (bid, cut, dep, who = nota)
--   k = "receber"   o jogo avisou que achou comprador; o dinheiro esta a
--                   caminho do correio (chega 1h depois). q/gross exatos
--                   vem da aba Leiloes do leilao; so com o aviso, unit e
--                   upTo (o lote anunciado)
--   k = "deposito"  deposito perdido: o anuncio expirou ou foi cancelado
--                   (est = estimado: o addon nao viu o anuncio ser criado)
--   k = "fez"       fabricou (leva o custo dos materiais pro produto)
--   k = "desenc"    desencantou q unidades do item id; out = { { id, n, q } }
--                   o que saiu (po, essencia, fragmento). O custo do item
--                   vai pro que saiu
-- Quando voce pega o dinheiro no correio, o "a receber" vira "venda" no
-- mesmo lugar (hora em que achou comprador; took = hora que pegou; mailAt =
-- hora prevista da carta), com o valor exato da nota do leilao. "A receber"
-- cuja carta nao estava no correio 1h depois da hora prevista sai sozinho
-- (com mais de 50 cartas no correio, fica e o chat avisa).
-- pre = venda de anuncio de antes do extrato comecar (DB.ledgerFrom, ou
-- /ff limparextrato): o custo dela nao esta no extrato, entao nao conta.
-- DB.auctions[auctionID] = seus anuncios, pra saber o que vendeu (o aviso
-- do jogo so traz o numero do anuncio): { id, n, q, unit ou buyout, dep, t,
-- dur, q0, qAt } (dur = duracao: 1 = 12h, 2 = 24h, 3 = 48h; q0 = quanto
-- estava a venda na hora qAt, a base pra saber quanto o anuncio vendeu)

local LEDGER_CAP = 3000
local DAY = 86400
local MAIL_DELAY = 3600 -- o dinheiro da venda chega no correio 1h depois
local pendingPost        -- anuncio que o jogo ainda vai confirmar
local pendingBids = {}   -- compras diretas de item esperando confirmacao
local mailCache, taken = {}, {} -- notas de venda do correio, por indice
local mailSession = { n = 0, v = 0, pre = 0 } -- vendas pegas desde que abriu o correio
local nameToId = {}
local soldNow = {} -- anuncio -> hora do aviso de venda (nesta sessao)
local lastOwned = 0 -- ultima vez que leu a aba Leiloes

function LedgerAdd(e)
  if not DB or not DB.ledger then return end
  e.t = e.t or time()
  local L = DB.ledger
  L[#L + 1] = e
  while #L > LEDGER_CAP do table.remove(L, 1) end
  if NS.RefreshLedger then NS.RefreshLedger() end
end

-- "Item" a partir de um link ou do texto do aviso do jogo
local function PatternFrom(fmt)
  if type(fmt) ~= "string" then return nil end
  local p = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
  p = p:gsub("%%%%s", "(.+)")
  return "^" .. p .. "$"
end
local SOLD_PATTERN = PatternFrom(ERR_AUCTION_SOLD_S) -- "A buyer has been found for your auction of %s."

local function CleanName(s)
  if type(s) ~= "string" or s == "" then return nil end
  s = s:match("%[(.-)%]") or s
  return (SOLD_PATTERN and s:match(SOLD_PATTERN)) or s
end

-- itemID pelo nome (as vendas chegam do correio so com o nome)
local function IdForName(n)
  if not n then return nil end
  if nameToId[n] then return nameToId[n] end
  local id
  for i = #DB.ledger, 1, -1 do
    local e = DB.ledger[i]
    if e.id and e.n == n then id = e.id break end
  end
  if not id then
    for pid, p in pairs(DB.purchases) do
      if p.n == n then id = pid break end
    end
  end
  if not id then
    for _, r in pairs(DB.recipes) do
      if r.n == n then id = r.out break end -- a chave pode ser -feitico
    end
  end
  if not id then -- essencias, pos, tecidos (nomes fixos do addon)
    for nid, nn in pairs(NAMES) do
      if nn == n then id = nid break end
    end
  end
  if not id then
    local _, link = GetInfo(n)
    id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
  end
  if id then nameToId[n] = id end
  return id
end

-- anuncios: guarda o que voce anunciou (o aviso de venda so traz o numero
-- do anuncio) e o deposito pago (perdido se expirar ou cancelar)
local function ItemIDAt(loc)
  if not (C_Item and C_Item.GetItemID) then return nil end
  local ok, id = pcall(C_Item.GetItemID, loc)
  return ok and id or nil
end

if C_AuctionHouse and C_AuctionHouse.PostCommodity then
  pcall(hooksecurefunc, C_AuctionHouse, "PostCommodity", function(loc, duration, quantity, unitPrice)
    local id = ItemIDAt(loc)
    if not id then return end
    local dep
    if C_AuctionHouse.CalculateCommodityDeposit then
      local ok, d = pcall(C_AuctionHouse.CalculateCommodityDeposit, id, duration, quantity)
      if ok then dep = d end
    end
    pendingPost = { id = id, q = quantity or 1, unit = unitPrice, dep = dep, dur = duration, t = time() }
  end)
end
if C_AuctionHouse and C_AuctionHouse.PostItem then
  pcall(hooksecurefunc, C_AuctionHouse, "PostItem", function(loc, duration, quantity, bid, buyout)
    local id = ItemIDAt(loc)
    if not id then return end
    local dep
    if C_AuctionHouse.CalculateItemDeposit then
      local ok, d = pcall(C_AuctionHouse.CalculateItemDeposit, loc, duration, quantity)
      if ok then dep = d end
    end
    -- item nao empilha: cada unidade vira um anuncio. So com lance (sem
    -- preco de compra) nao aparece na foto do giro (ItemBook)
    pendingPost = { id = id, q = quantity or 1, buyout = buyout or bid, dep = dep, dur = duration, each = true,
      t = time(), bidOnly = not (buyout and buyout > 0) or nil }
  end)
end

-- preco por unidade de um anuncio seu (como na foto do giro)
local function UnitPrice(a)
  return a.unit or (a.buyout and math.floor(a.buyout / math.max(1, a.q or 1) + 0.5))
end

local function OnAuctionCreated(auctionID)
  local p = pendingPost
  if not p or not auctionID then return end
  local per = p.each and p.q > 1
  local a = { id = p.id, n = ItemName(p.id), t = time(), unit = p.unit, buyout = p.buyout,
    q = per and 1 or p.q, dep = p.dep and (per and math.floor(p.dep / p.q + 0.5) or p.dep), dur = p.dur }
  a.q0, a.qAt = a.q, a.t
  DB.auctions[auctionID] = a
  if not p.bidOnly then OwnChanged(a.id, UnitPrice(a), a.q, p.t) end -- a foto do giro ganha o anuncio
  if per then
    p.left = (p.left or p.q) - 1
    if p.left > 0 then return end
  end
  pendingPost = nil
end

-- o que chega de uma venda: o leilao fica com a taxa (arredonda pra baixo,
-- como a nota do correio)
local function Net(gross) return gross - math.floor(gross * Fee()) end

local function SameItem(e, id, n) return (id and e.id == id) or (n and e.n == n) end

-- anuncio expirou ou foi cancelado: o deposito nao volta. Mas o jogo tambem
-- avisa que o anuncio saiu da lista quando ele VENDE (ai o deposito volta
-- junto com o dinheiro): espera uns segundos e, se veio aviso de venda do
-- mesmo anuncio, nao conta perda nenhuma
local lostWait = {} -- anuncios esperando pra ver se foi venda

-- deposito de um anuncio que o addon nao viu criar (anunciado antes de ele
-- guardar o deposito, ou por outro caminho): o que o jogo cobra pela duracao
-- minima que bate com o tempo que faltava quando o addon viu o anuncio
-- (a.dur). So commodity; nil se o jogo nao calcular
local function EstimateDeposit(a)
  local CA = C_AuctionHouse
  if not (CA and CA.CalculateCommodityDeposit and a.id and a.q) then return nil end
  local ok, d = pcall(CA.CalculateCommodityDeposit, a.id, a.dur or 1, a.q)
  d = ok and tonumber(d)
  if d and d > 0 then return d end
end

local depUnknownSaid = false -- aviso de deposito sem valor: uma vez por sessao
local function AuctionLost(auctionID)
  local a = auctionID and DB.auctions[auctionID]
  if not a or lostWait[auctionID] then return end -- sem anuncio, ou outro aviso do mesmo
  lostWait[auctionID] = true
  local lostAt = time()
  After(3, function()
    lostWait[auctionID] = nil
    -- foi venda: o anuncio fica (commodity vendido em parte continua na
    -- lista, e o proximo aviso de venda precisa do preco e do deposito dele)
    local sold = soldNow[auctionID]
    if sold and math.abs(sold - lostAt) <= 10 then return end
    if DB.auctions[auctionID] == a then DB.auctions[auctionID] = nil end
    OwnChanged(a.id, UnitPrice(a), -(a.q or 1), lostAt) -- sai da foto do giro sem contar como venda
    local dep, est = a.dep, nil
    if not dep then dep, est = EstimateDeposit(a), true end
    if dep and dep > 0 then
      LedgerAdd({ k = "deposito", id = a.id, n = ItemName(a.id) or a.n, q = a.q, v = dep, est = est,
        auction = auctionID })
    elseif not a.dep and not depUnknownSaid then
      depUnknownSaid = true
      Say("o deposito perdido do anuncio de " .. (ItemName(a.id) or a.n or "?") .. " nao entrou no extrato: o "
        .. "addon nao viu o anuncio ser criado e o jogo nao calcula o deposito desse tipo de item.")
    end
  end)
end

-- pede ao leilao a lista dos seus anuncios (aba Leiloes): o que vendeu traz
-- a quantidade e o valor exatos. So com o leilao aberto e sem pesquisa
-- rodando; a resposta chega no OWNED_AUCTIONS_UPDATED
local OWNED_GAP = 10 -- segundos entre leituras da aba Leiloes
local ownedRetry = false -- ja tem uma leitura marcada pra depois
local function RequestOwned()
  local CA = C_AuctionHouse
  if not State.ahOpen or State.scan or not (CA and CA.QueryOwnedAuctions) then return end
  local wait = OWNED_GAP - math.abs(time() - lastOwned)
  if wait > 0 then
    -- leu ha pouco: le de novo quando der (senao a venda nova fica sem o
    -- valor exato ate a proxima vez que o leilao abrir)
    if not ownedRetry then
      ownedRetry = true
      After(wait + 1, function() ownedRetry = false RequestOwned() end)
    end
    return
  end
  if CA.IsThrottledMessageSystemReady and not CA.IsThrottledMessageSystemReady() then return end
  lastOwned = time()
  pcall(CA.QueryOwnedAuctions, {})
end

-- o jogo avisou que achou comprador: entra "a receber" ate o dinheiro chegar
local function AuctionSold(text, auctionID)
  local now = time()
  if auctionID then soldNow[auctionID] = now end
  local a = auctionID and DB.auctions[auctionID]
  local e = { k = "receber", auction = auctionID, mailAt = now + MAIL_DELAY }
  if a then
    e.id, e.n = a.id, ItemName(a.id) or a.n
    if a.unit then
      -- commodity: pode ter vendido so parte do lote; a aba Leiloes (ou o
      -- correio) diz quanto
      e.unit, e.upTo = a.unit, a.q
    else
      -- item: vendeu pelo preco de compra (ou por lance, a nota diz)
      e.q, e.buyout = a.q, a.buyout
      e.v = a.buyout and Net(a.buyout)
      DB.auctions[auctionID] = nil
    end
  else
    e.n = CleanName(text)
    e.id = IdForName(e.n)
  end
  LedgerAdd(e)
  After(2, RequestOwned) -- com o leilao aberto: confere o exato na aba Leiloes
end

-- compra direta de item (nao commodity): o jogo usa PlaceBid com o valor
-- de compra; confirma no AUCTION_HOUSE_PURCHASE_COMPLETED
if C_AuctionHouse and C_AuctionHouse.PlaceBid then
  pcall(hooksecurefunc, C_AuctionHouse, "PlaceBid", function(auctionID, amount)
    if not auctionID or not amount or not C_AuctionHouse.GetAuctionInfoByID then return end
    local ok, info = pcall(C_AuctionHouse.GetAuctionInfoByID, auctionID)
    if not ok or type(info) ~= "table" then return end
    -- lance (abaixo do preco de compra) pode nao ganhar: so compra direta
    if not info.buyoutAmount or amount < info.buyoutAmount then return end
    local id = info.itemKey and info.itemKey.itemID
    pendingBids[auctionID] = { id = id, n = (id and ItemName(id)) or CleanName(info.itemLink),
      q = info.quantity or 1, v = amount }
  end)
end

local function OnPurchaseCompleted(auctionID)
  local p = auctionID and pendingBids[auctionID]
  if not p then return end -- commodity tambem dispara este evento: ja foi contada
  pendingBids[auctionID] = nil
  LedgerAdd({ k = "compra", id = p.id, n = p.n, q = p.q, v = p.v })
  Say("compra registrada no extrato: " .. (p.n or "?") .. (p.q > 1 and (" x" .. p.q) or "")
    .. " por " .. Money(p.v))
end

-- nota de venda de uma carta do correio (so "seller" com dinheiro)
local function ReadInvoice(i)
  if not (GetInboxInvoiceInfo and GetInboxHeaderInfo) then return nil end
  local okI, kind, item, buyer, bid, _, dep, cut, _, _, count = pcall(GetInboxInvoiceInfo, i)
  if not okI or kind ~= "seller" or not item then return nil end
  local okH, _, _, _, subject, money = pcall(GetInboxHeaderInfo, i)
  if not okH or not money or money <= 0 then return nil end -- dinheiro ja foi pego
  -- quantidade: da nota (em commodity ela vem 0 neste cliente); se nao, do
  -- assunto "Auction successful: Item (5)"; se nao, o OnTakeMail estima
  if not count or count <= 0 then
    count = type(subject) == "string" and tonumber(subject:match("%((%d+)%)%s*$")) or nil
  end
  return { n = item, who = buyer, bid = bid or 0, dep = dep or 0, cut = cut or 0, q = count,
    money = money }
end

local function Sig(inv) return table.concat({ inv.n, inv.q, inv.bid, tostring(inv.who), inv.money }, "|") end

-- foto das cartas de venda (o indice de cada uma), tirada antes de voce
-- pegar o dinheiro; a carta ja pega continua marcada ate o servidor tirar.
-- Quando a caixa encolhe, as cartas pegas sairam e as outras subiram de
-- indice: a marca nao passa pra carta de baixo (venda de commodity igual,
-- mesmo item, quantidade e valor, tem a mesma assinatura)
local mailCount = 0
-- o correio tem mais cartas do que o jogo mostra (contado com ele aberto:
-- depois de fechar, o jogo pode nao contar mais as cartas)
local mailHidden = false
local mailTotal = 0 -- cartas no correio, contando as que o jogo nao mostra
local function RefreshMailCache()
  local old, oldTaken = mailCache, taken
  mailCache, taken = {}, {}
  local n, total = 0, 0
  if GetInboxNumItems then n, total = GetInboxNumItems() end
  n = n or 0
  mailHidden = (total or 0) > n
  mailTotal = total or n
  local shrank = n < mailCount
  mailCount = n
  for i = 1, n do
    local inv = ReadInvoice(i)
    mailCache[i] = inv
    if not shrank and inv and oldTaken[i] and old[i] and Sig(old[i]) == Sig(inv) then taken[i] = true end
  end
end

-- valor bruto (antes da taxa) de um "a receber", quando da pra saber
local function PendGross(e)
  if e.gross then return e.gross end
  if e.unit and e.q then return e.unit * e.q end
  if e.buyout then return e.buyout end
end

-- quantas unidades um "a receber" tem, quando da pra saber
local function PendQty(e)
  if e.q then return e.q end
  if e.gross and e.unit and e.unit > 0 then return math.floor(e.gross / e.unit + 0.5) end
end

-- hora prevista da carta de uma venda (sem ela: 1h depois da venda)
local function MailTime(e) return e.mailAt or ((e.t or 0) + MAIL_DELAY) end

-- quais "a receber" esta carta paga, do mais antigo pro mais novo (os de
-- antes do extrato por ultimo). Cada
-- comprador de um commodity gera um aviso de venda, mas o jogo junta as
-- vendas numa carta so: uma carta pode pagar varios. Entram so os do mesmo
-- item que ja podiam ter chegado (o dinheiro leva 1h):
--   1. um com o valor exato da aba Leiloes (= valor da carta): so ele
--   2. senao, os de mesmo preco por unidade (ou sem preco) ate fechar a
--      carta: os de valor conhecido somam o valor; os so com o aviso contam
--      como pelo menos 1 unidade, enquanto faltar unidade ou dinheiro.
--      Sem quantidade na carta, so um "a receber" sem valor entra
-- Lista vazia: venda que o addon nao viu (offline, antes)
local MAIL_SLACK = 300 -- carta que chega um pouco antes da hora prevista
local function MatchPending(inv, now)
  -- os do extrato vem antes dos de antes dele ("pre"): aviso velho que nunca
  -- casou com carta nao pode puxar uma venda de agora pra fora do lucro
  local due, old = {}, {}
  for j, e in ipairs(DB.ledger) do
    if e.k == "receber" and e.n == inv.n and MailTime(e) <= now + MAIL_SLACK then
      local list = e.pre and old or due
      list[#list + 1] = j
    end
  end
  for _, j in ipairs(old) do due[#due + 1] = j end
  for _, j in ipairs(due) do
    local g = DB.ledger[j].gross
    if g and math.abs(g - inv.bid) <= 1 then return { j } end
  end
  local unit = inv.q and inv.q > 0 and inv.bid / inv.q or nil
  local qLeft = inv.q
  if not qLeft then
    -- carta sem quantidade (commodity neste cliente): venda / preco anunciado
    for _, j in ipairs(due) do
      local u = DB.ledger[j].unit
      if u and u > 0 then
        local q = math.floor(inv.bid / u + 0.5)
        if q >= 1 and math.abs(inv.bid / u - q) < 0.01 then qLeft, unit = q, u end
        break
      end
    end
  end
  local picked, sum = {}, 0
  for _, j in ipairs(due) do
    if sum >= inv.bid - 1 or (qLeft and qLeft <= 0) then break end
    local e = DB.ledger[j]
    if not unit or not e.unit or math.abs(e.unit - unit) <= 1 then
      local g = PendGross(e)
      if g then
        if sum + g <= inv.bid + 1 then
          picked[#picked + 1], sum = j, sum + g
          if qLeft then qLeft = qLeft - (PendQty(e) or 1) end
        end
      elseif qLeft or #picked == 0 then
        picked[#picked + 1], sum = j, sum + (e.unit or 0)
        if qLeft then qLeft = qLeft - 1 else break end
      end
    end
  end
  return picked
end

-- quantidade vendida de uma carta sem quantidade: commodity vende pelo
-- preco anunciado (venda / preco); item que nao empilha: 1
local function InvoiceQty(inv, id, pends)
  local unit
  for _, e in ipairs(pends) do
    if e.unit then unit = e.unit break end
  end
  if not unit then
    for _, a in pairs(DB.auctions) do
      if a.unit and (ItemName(a.id) or a.n) == inv.n then unit = a.unit break end
    end
  end
  local q = unit and unit > 0 and math.floor(inv.bid / unit + 0.5) or nil
  if q and q < 1 then q = nil end
  if not q and #pends == 1 then q = pends[1].q end
  if not q and id and select(8, GetInfo(id)) == 1 then q = 1 end
  return q
end

-- pegou o dinheiro de uma carta: se for venda do leilao, entra no extrato.
-- A venda fica no lugar do primeiro "a receber" que a carta paga (na hora
-- em que achou comprador); os outros que ela pagou saem
local function OnTakeMail(i)
  if not DB or not DB.ledger or not i or taken[i] then return end
  local inv = mailCache[i] or ReadInvoice(i)
  if not inv then return end
  taken[i] = true
  local now = time()
  local L = DB.ledger
  local idx = MatchPending(inv, now)
  local pends = {}
  for k, j in ipairs(idx) do pends[k] = L[j] end
  local pend = pends[1]
  local id = IdForName(inv.n)
  local net = inv.bid - inv.cut
  local e = { k = "venda", id = id, n = inv.n, q = inv.q or InvoiceQty(inv, id, pends), v = net, bid = inv.bid,
    cut = inv.cut, dep = inv.dep, who = inv.who, took = now }
  if pend then
    -- mailAt fica: ate a hora da carta a venda ainda aparece na aba Leiloes,
    -- e a leitura dela nao pode virar outro "a receber" (SyncSold)
    e.t, e.auction, e.row, e.pre, e.mailAt = pend.t, pend.auction, pend.row, pend.pre, pend.mailAt
    L[idx[1]] = e
    -- tira os outros de tras pra frente (a lista vem fora de ordem: os
    -- "pre" vao no fim)
    local rest = {}
    for k = 2, #idx do rest[#rest + 1] = idx[k] end
    table.sort(rest, function(a, b) return a > b end)
    for _, j in ipairs(rest) do table.remove(L, j) end
    if NS.RefreshLedger then NS.RefreshLedger() end
  else
    -- o dinheiro leva 1h: carta pega menos de 1h depois do extrato comecar
    -- e de venda de antes dele (o custo dela nao esta no extrato)
    if DB.ledgerFrom and now - MAIL_DELAY < DB.ledgerFrom then e.pre = true end
    LedgerAdd(e)
  end
  if e.pre then
    mailSession.pre = mailSession.pre + 1
  else
    mailSession.n, mailSession.v = mailSession.n + 1, mailSession.v + net
  end
end

for _, fn in ipairs({ "TakeInboxMoney", "AutoLootMailItem" }) do
  if _G[fn] then pcall(hooksecurefunc, fn, OnTakeMail) end
end

-- "a receber" cuja carta ja devia estar no correio quando voce abriu e nao
-- estava (nem ficou la sem pegar): o aviso nunca vai virar dinheiro (venda
-- lida duas vezes, aviso repetido, carta perdida). Sai do extrato com um
-- aviso no chat; se a carta aparecer depois, ela entra como venda quando
-- voce pegar. Roda quando voce fecha o correio
local MAIL_GRACE = 3600 -- carta atrasada: espera mais 1h alem da hora prevista
local MAIL_GONE_SHOW = 5 -- itens citados no aviso do chat
local mailOpenedAt, inboxRead -- correio aberto: quando abriu; o jogo ja mandou a caixa
-- "a receber" cuja carta ja devia ter chegado quando voce abriu o correio
local function MailLate(e, openedAt)
  return e.k == "receber" and MailTime(e) + MAIL_GRACE <= openedAt
end

-- mais cartas do que o jogo mostra: a carta atrasada pode estar escondida,
-- entao nada sai (tirar uma venda de verdade esconderia o dinheiro dela no
-- extrato ate voce pegar). Avisa no chat quantos avisos esperam, pra voce
-- saber por que o extrato nao limpou
local function WarnHidden(openedAt)
  local late = 0
  for _, e in ipairs(DB.ledger) do
    if MailLate(e, openedAt) then late = late + 1 end
  end
  if late == 0 then return end
  Say(string.format("extrato: o correio tem %d cartas e o jogo mostra so %d. %d aviso%s de venda com a carta "
    .. "atrasada %s no extrato: pegue algumas cartas, feche e abra o correio de novo.", mailTotal, mailCount,
    late, late > 1 and "s" or "", late > 1 and "ficam" or "fica"))
end

local function DropMissing(openedAt)
  if mailHidden then return WarnHidden(openedAt) end
  local waiting = {} -- itens com carta de venda ainda no correio
  for i, inv in pairs(mailCache) do
    if inv and not taken[i] then waiting[inv.n] = true end
  end
  local L, gone = DB.ledger, {}
  for i = #L, 1, -1 do
    local e = L[i]
    if MailLate(e, openedAt) and not waiting[e.n] then
      gone[#gone + 1] = (e.n or "?") .. ((e.q and e.q > 1) and (" x" .. e.q) or "")
      table.remove(L, i)
    end
  end
  if #gone == 0 then return end
  if NS.RefreshLedger then NS.RefreshLedger() end
  local list = table.concat(gone, ", ", 1, math.min(#gone, MAIL_GONE_SHOW)) .. (#gone > MAIL_GONE_SHOW and ", ..." or "")
  Say(string.format("extrato: %d aviso%s de venda sem carta no correio %s do extrato (%s). Se a carta aparecer, "
    .. "ela entra quando voce pegar.", #gone, #gone > 1 and "s" or "", #gone > 1 and "sairam" or "saiu", list))
end

-- poe um movimento na ordem de tempo (venda vista agora que aconteceu antes)
local function InsertByTime(e)
  local L = DB.ledger
  local pos = #L + 1
  while pos > 1 and (L[pos - 1].t or 0) > e.t do pos = pos - 1 end
  table.insert(L, pos, e)
  while #L > LEDGER_CAP do table.remove(L, 1) end
end

-- O jogo usa o numero do anuncio em todas as vendas parciais do mesmo lote
-- (na aba Leiloes e no aviso), e a hora da carta que a aba Leiloes informa
-- nao separa uma venda da outra neste cliente: a mesma venda lida de novo
-- vinha com outra hora e virava mais um "a receber" (20 Greater Mystic
-- Essence vendidas viraram 76 no extrato). Cada leitura mostra cada venda a
-- caminho uma vez so: as vendas lidas de um anuncio casam, uma pra uma e
-- pelo valor, com as linhas dele que ainda esperam a carta. So o que sobra
-- e venda nova
local ROW_NEAR = 900 -- aviso sem numero de anuncio: ate 15 min da hora da venda
local ROW_GONE = 120 -- carta chegou ha mais que isso: a venda ja saiu da aba Leiloes

-- uma venda lida na aba Leiloes: valor total antes da taxa, quantidade e
-- hora prevista da carta (nil quando o jogo nao diz)
local function SoldInfo(info, now)
  local gross = info.buyoutAmount or info.bidAmount
  return { gross = (gross and gross > 0) and gross or nil,
    q = (info.quantity and info.quantity > 0) and info.quantity or nil,
    mailAt = info.timeLeftSeconds and (now + info.timeLeftSeconds) or nil }
end

-- a linha tem o valor desta venda? (a venda ja pega guarda o valor da carta
-- em bid). Sem valor de um dos lados: serve
local function SameValue(e, gross)
  local v = e.gross or e.bid
  return not v or not gross or v == gross
end

local function ByMailTime(a, b) return MailTime(a) < MailTime(b) end

-- linhas ja ligadas ao anuncio cuja venda ainda pode aparecer na aba
-- Leiloes, na ordem da carta: open = a carta nao chegou; late = chegou ha
-- menos de ROW_GONE (a aba pode demorar um pouco pra tirar a venda)
local function LinkedSales(L, aid, now)
  local open, late = {}, {}
  for _, e in ipairs(L) do
    if (e.k == "receber" or e.k == "venda") and e.row == aid then
      local m = MailTime(e)
      if m > now then
        open[#open + 1] = e
      elseif m > now - ROW_GONE then
        late[#late + 1] = e
      end
    end
  end
  table.sort(open, ByMailTime)
  table.sort(late, ByMailTime)
  return open, late
end

-- tira da lista a primeira linha com o valor da venda (a mesma venda lida de novo)
local function TakeSameValue(list, gross)
  for i, e in ipairs(list) do
    if SameValue(e, gross) then return table.remove(list, i) end
  end
end

-- "a receber" ainda sem linha da aba Leiloes, o mais perto da hora da venda,
-- entre os que passam no filtro ok (maxD = distancia maxima, em segundos).
-- Sem a hora da venda: o mais antigo
local function ClosestNotice(L, soldT, ok, maxD)
  local best, bestD
  for _, e in ipairs(L) do
    if e.k == "receber" and not e.row and ok(e) then
      local d = soldT and math.abs((e.t or 0) - soldT) or 0
      if (not maxD or d <= maxD) and (not bestD or d < bestD) then best, bestD = e, d end
    end
  end
  return best
end

-- carta desta venda ja pega antes de ler a aba Leiloes? (venda do anuncio
-- que nao passou pela aba, com o mesmo valor e a carta chegando agora)
local function AlreadyTaken(L, aid, gross, now)
  for _, e in ipairs(L) do
    if e.k == "venda" and e.auction == aid and not e.row and SameValue(e, gross)
        and MailTime(e) > now - ROW_GONE then
      return true
    end
  end
  return false
end

-- venda lida que nenhuma linha com carta a caminho explica: o aviso de
-- venda dela (do mesmo anuncio); senao, linha cuja carta acabou de chegar
-- (late: a aba ainda mostra a venda); senao, aviso sem numero do mesmo
-- item, perto da hora; senao, um "a receber" novo (vendeu com voce offline,
-- ou o aviso se perdeu). O aviso vem antes da linha que ja chegou: venda
-- nova de mesmo valor nao pode ser confundida com a de antes. nil = a carta
-- dela ja foi pega
local function NoticeOrNew(L, aid, id, n, r, now, late)
  local soldT = r.mailAt and (r.mailAt - MAIL_DELAY) or nil
  local e = ClosestNotice(L, soldT, function(x) return x.auction == aid end)
    or TakeSameValue(late, r.gross)
    or ClosestNotice(L, soldT, function(x) return not x.auction and SameItem(x, id, n) end, ROW_NEAR)
  if e then return e end
  if AlreadyTaken(L, aid, r.gross, now) then return nil end
  e = { k = "receber", t = soldT or now, id = id, n = n, auction = aid }
  -- vendeu antes do extrato comecar: quando o dinheiro chegar, nao conta
  if DB.ledgerFrom and soldT and soldT < DB.ledgerFrom - 60 then e.pre = true end
  InsertByTime(e)
  return e
end

-- "deposito perdido" na hora da venda: era o jogo tirando o anuncio vendido
-- da lista (versao antiga do addon contava como perda)
local function DropSaleDeposit(L, aid, id, n, soldT)
  for j = #L, 1, -1 do
    local e = L[j]
    if e.k == "deposito" and (e.auction == aid
        or (not e.auction and SameItem(e, id, n) and math.abs((e.t or 0) - soldT) <= 120)) then
      table.remove(L, j)
    end
  end
end

-- completa o "a receber" com a quantidade e o valor exatos da aba Leiloes.
-- A hora da carta so anda pra tras: leitura atrasada nao empurra a carta
-- pra depois (o "a receber" nao venceria nunca)
local function FillSold(L, e, aid, id, n, r)
  e.row, e.id, e.n = aid, e.id or id, e.n or n
  if r.q then e.q = r.q end
  if r.gross then e.gross, e.v = r.gross, Net(r.gross) end
  if r.mailAt and (not e.mailAt or r.mailAt < e.mailAt) then e.mailAt = r.mailAt end
  DropSaleDeposit(L, aid, id, n, e.t or 0)
end

-- as vendas de um anuncio lidas agora (rows): cada uma casa com uma linha ja
-- ligada a ele com a carta a caminho (mesmo valor, na ordem da carta); a que
-- sobra vai pro aviso dela ou vira venda nova. true se mudou algo
local function SyncSold(aid, id, n, rows, now)
  local L = DB.ledger
  table.sort(rows, function(a, b) return (a.mailAt or now) < (b.mailAt or now) end)
  local open, late = LinkedSales(L, aid, now)
  local changed = false
  for _, r in ipairs(rows) do
    local e = TakeSameValue(open, r.gross) or NoticeOrNew(L, aid, id, n, r, now, late)
    if e and e.k == "receber" then -- venda: o dinheiro ja foi pego, nada a completar
      FillSold(L, e, aid, id, n, r)
      changed = true
    end
  end
  return changed
end

-- O jogo as vezes repete o aviso de venda e a venda na aba Leiloes: em
-- 15/12 as vendas de 22 e de 12 Bolt of Woolen Cloth de um anuncio vieram 4
-- vezes cada, e o extrato ficou com 102 unidades a mais do que o anuncio
-- tinha. As linhas de um anuncio nao podem somar mais do que ele vendeu
-- desde a base (q0 na hora qAt, menos left = o que ainda esta a venda; 0
-- quando a leitura nao trouxe a parte a venda): o que passa sai, do "a
-- receber" mais novo pro mais velho. Se a carta de uma linha tirada chegar,
-- ela entra quando voce pegar. Devolve as unidades tiradas
local function TrimOversold(L, aid, a, left)
  if not (a.q0 and a.qAt) then return 0 end
  local cap = a.q0 - left
  local lines, sum = {}, 0
  for j, e in ipairs(L) do
    if (e.k == "receber" or e.k == "venda") and (e.row == aid or e.auction == aid)
        and (e.t or 0) >= a.qAt and e.q then
      lines[#lines + 1], sum = j, sum + e.q
    end
  end
  local cut = 0
  for k = #lines, 1, -1 do
    if sum <= cap then break end
    local e = L[lines[k]]
    if e.k == "receber" then
      table.remove(L, lines[k])
      sum, cut = sum - e.q, cut + e.q
    end
  end
  return cut
end

-- TrimOversold em cada anuncio com venda lida agora (sold), com um aviso no
-- chat (active = anuncio ainda a venda -> DB.auctions dele). true se tirou
-- alguma linha
local function TrimRepeats(sold, active)
  local L, cuts = DB.ledger, {}
  for aid in pairs(sold) do
    local a = active[aid] or DB.auctions[aid]
    local cut = a and TrimOversold(L, aid, a, active[aid] and a.q or 0) or 0
    if cut > 0 then cuts[#cuts + 1] = (ItemName(a.id) or a.n or "?") .. " x" .. cut end
  end
  if #cuts == 0 then return false end
  Say("extrato: venda repetida pelo jogo saiu do extrato (" .. table.concat(cuts, ", ")
    .. "): o anuncio nao tinha tudo isso pra vender.")
  return true
end

-- leu a aba Leiloes: vendas a caminho (exatas) e anuncios ativos (preco por
-- unidade e quanto falta vender de cada lote)
local function SyncOwned()
  local CA = C_AuctionHouse
  if not (CA and CA.GetNumOwnedAuctions and CA.GetOwnedAuctionInfo) then return end
  local okN, num = pcall(CA.GetNumOwnedAuctions)
  if not okN or type(num) ~= "number" then return end
  lastOwned = time()
  local SOLD = (Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold) or 1
  local now, seen, changed = time(), {}, false
  local sold = {} -- anuncio -> { id, n, rows = vendas lidas agora }
  local active = {} -- anuncio ainda a venda nesta leitura -> DB.auctions dele
  for i = 1, num do
    local ok, info = pcall(CA.GetOwnedAuctionInfo, i)
    local aid = ok and type(info) == "table" and info.auctionID
    local id = aid and info.itemKey and info.itemKey.itemID
    if id then
      seen[aid] = true
      local n = ItemName(id) or CleanName(info.itemLink)
      if info.status == SOLD then
        sold[aid] = sold[aid] or { id = id, n = n, rows = {} }
        table.insert(sold[aid].rows, SoldInfo(info, now))
      else
        local a = DB.auctions[aid]
        if not a then
          a = { id = id, n = n, t = now }
          DB.auctions[aid] = a
        end
        a.q = info.quantity or a.q
        if not a.q0 then a.q0, a.qAt = a.q, now end -- anuncio de antes do q0: a base e esta leitura
        active[aid] = a
        if not a.buyout and info.buyoutAmount and info.buyoutAmount > 0 then a.unit = info.buyoutAmount end
        -- sem deposito guardado: a duracao minima (1 = 12h, 2 = 24h, 3 = 48h)
        -- que explica o tempo que falta, pra estimar a perda se cancelar
        if not a.dep and not a.dur and info.timeLeftSeconds then
          local s = info.timeLeftSeconds
          a.dur = (s > DAY and 3) or (s > DAY / 2 and 2) or 1
        end
      end
    end
  end
  for aid, s in pairs(sold) do
    if SyncSold(aid, s.id, s.n, s.rows, now) then changed = true end
  end
  if TrimRepeats(sold, active) then changed = true end
  -- anuncio que saiu da lista sem o addon ver (cancelou/expirou/vendeu)
  for aid, a in pairs(DB.auctions) do
    if not seen[aid] and now - (a.t or 0) > 60 then DB.auctions[aid] = nil end
  end
  if changed and NS.RefreshLedger then NS.RefreshLedger() end
end

-- "a receber" velho (o correio apaga a carta em 30 dias) e anuncios vencidos
local function Prune()
  local now, L = time(), DB.ledger
  if not DB.ledgerFrom then
    -- extrato de antes desta versao: comeca no primeiro movimento. Carta
    -- pega na primeira hora era de venda de antes (o dinheiro leva 1h)
    DB.ledgerFrom = (L[1] and L[1].t) or now
    for _, e in ipairs(L) do
      if e.k == "venda" and (e.t or 0) < DB.ledgerFrom + MAIL_DELAY then e.pre = true end
    end
  end
  -- vendas com a hora em que acharam comprador
  local sold = {}
  for _, e in ipairs(L) do
    if e.k == "receber" or (e.k == "venda" and e.took) then sold[#sold + 1] = e end
  end
  for i = #L, 1, -1 do
    local e = L[i]
    if e.k == "receber" and now - (e.t or 0) > 31 * DAY then
      table.remove(L, i)
    elseif e.k == "deposito" then
      -- "deposito perdido" no mesmo segundo de uma venda do mesmo item: era o
      -- jogo tirando o anuncio vendido da lista (versao antiga contava)
      for _, s in ipairs(sold) do
        if SameItem(s, e.id, e.n) and math.abs((s.t or 0) - (e.t or 0)) <= 3 then
          table.remove(L, i)
          break
        end
      end
    end
  end
  for id, a in pairs(DB.auctions) do
    if now - (a.t or 0) > 3 * DAY then DB.auctions[id] = nil end
  end
end

-- fabricacao: o jogo avisa cada feitico que deu certo (o craft e um
-- feitico com o mesmo numero da receita lida). Vira um movimento "fez", que
-- nao mexe no dinheiro: so leva o custo dos materiais pro produto.
local spellIndex, spellBuilt = {}, 0
local function RecipeForSpell(spellID)
  local r = spellIndex[spellID]
  -- receita nova (profissao lida agora): refaz o indice, no maximo a cada 5s
  if not r and time() - spellBuilt >= 5 then
    spellIndex, spellBuilt = {}, time()
    for _, rr in pairs(DB.recipes) do
      if rr.spell then spellIndex[rr.spell] = rr end
    end
    for sid, rr in pairs(DB.spells) do spellIndex[sid] = spellIndex[sid] or rr end
    r = spellIndex[spellID]
  end
  return r
end

-- crafts da mesma receita viram uma linha so ("fez 20 Bronze Bar") enquanto
-- nao passam CRAFT_MERGE segundos entre um e outro
local CRAFT_MERGE = 300
local openCraft = {} -- receita (key) -> linha "fez" mais nova dela nesta sessao

-- itens de um craft (produto e materiais), por id e por nome
local function CraftItems(id, n, mats)
  local s = {}
  if id then s[id] = true end
  if n then s[n] = true end
  for _, m in ipairs(mats) do
    if m.id then s[m.id] = true end
    if m.n then s[m.n] = true end
  end
  return s
end

-- o movimento mexe em algum item do conjunto (nele, no que usou ou no que
-- saiu dele)?
local function Touches(e, s)
  if (e.id and s[e.id]) or (e.n and s[e.n]) then return true end
  for _, list in ipairs({ e.mats or {}, e.out or {} }) do
    for _, m in ipairs(list) do
      if (m.id and s[m.id]) or (m.n and s[m.n]) then return true end
    end
  end
  return false
end

-- linha "fez" da receita que ainda pode receber mais crafts. Compra ou venda
-- de outro item no meio nao atrapalha (fabricar enquanto compra no leilao),
-- mas movimento do produto ou de um material sim: o extrato conta em ordem
-- de tempo, e juntar na linha de antes usaria um material que, nessa ordem,
-- ainda nao tinha sido comprado (mesma regra do desencanto)
local function OpenCraftLine(key, s, now)
  local L = DB.ledger
  local f = openCraft[key]
  if not f then -- depois de /reload: so a ultima linha do extrato, como antes
    local last = L[#L]
    if last and last.k == "fez" and last.spell == key then f = last end
  end
  if not f or now - (f.tl or f.t or 0) >= CRAFT_MERGE then return nil end
  for i = #L, 1, -1 do
    local e = L[i]
    if e == f then return f end
    if Touches(e, s) then return nil end
  end
end

local function AddCraft(key, id, n, made, mats, crafts)
  local now = time()
  local last = OpenCraftLine(key, CraftItems(id, n, mats), now)
  if last then
    last.crafts, last.tl = last.crafts + crafts, now
    last.q = last.crafts * last.made
    if NS.RefreshLedger then NS.RefreshLedger() end
    return
  end
  local e = { k = "fez", spell = key, id = id, n = n, made = made, crafts = crafts, q = made * crafts,
    mats = mats, tl = now }
  LedgerAdd(e)
  openCraft[key] = e
end

local function OnCraft(r)
  local mats = {}
  for _, m in ipairs(r.mats or {}) do mats[#mats + 1] = { id = m.id, n = NameOf(m.id, m.n), per = m.q } end
  AddCraft(r.spell, r.out, r.out and NameOf(r.out, r.n) or r.rname, r.made or 1, mats, 1)
end

-- conversao de essencia (clicar nela: 1 Greater <-> 3 Lesser) nao e receita:
-- o addon compara as bolsas a cada mudanca. Greater -1 com Lesser +3 (ou o
-- contrario, na mesma proporcao) = converteu
local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local essCount -- quantas de cada essencia tinha na ultima olhada
local function CheckEssences()
  if not GetCount then return end
  local now = {}
  for _, e in ipairs(ESSENCES) do
    now[e[2]], now[e[3]] = GetCount(e[2]) or 0, GetCount(e[3]) or 0
  end
  local old = essCount
  essCount = now
  if not old then return end
  for _, e in ipairs(ESSENCES) do
    local L, G = e[2], e[3]
    local dL, dG = now[L] - old[L], now[G] - old[G]
    local lesser = { id = L, n = NameOf(L, NAMES[L]) }
    local greater = { id = G, n = NameOf(G, NAMES[G]) }
    if dG < 0 and dL == -3 * dG then      -- 1 Greater -> 3 Lesser
      AddCraft("ess" .. G, L, lesser.n, 3, { { id = G, n = greater.n, per = 1 } }, -dG)
    elseif dG > 0 and dL == -3 * dG then  -- 3 Lesser -> 1 Greater
      AddCraft("ess" .. L, G, greater.n, 1, { { id = L, n = lesser.n, per = 3 } }, dG)
    end
  end
end

-- desencanto: o feitico nao diz qual item foi. O item vem do ultimo clique
-- na bolsa (o gancho roda depois do clique, quando o feitico ja pegou o
-- alvo) conferido com o nome que o jogo manda no UNIT_SPELLCAST_SENT; sem
-- clique (macro), so pelo nome. O que saiu vem da janela de saque logo
-- depois do feitico dar certo
local DE_SPELL = 13262       -- Disenchant
local DE_CLICK_WAIT = 2      -- segundos entre o clique na bolsa e o feitico sair
local DE_CAST_MAX = 6        -- o feitico leva uns 3s: clique mais velho que isso nao e dele
local DE_LOOT_WAIT = 5       -- segundos entre o feitico e a janela de saque
local DE_MERGE = 300         -- desencantos seguidos do mesmo item viram uma linha
local lastUse                -- ultimo item clicado na bolsa
local deTarget, deDone       -- inicio do desencanto (nome do alvo); feito, esperando o saque
local deLast                 -- item do ultimo desencanto gravado (reserva sem clique nem nome)

local SpellName = (C_Spell and C_Spell.GetSpellName) or (GetSpellInfo and function(id) return (GetSpellInfo(id)) end)
local function IsDisenchant(spellID)
  if spellID == DE_SPELL then return true end
  if not (SpellName and spellID) then return false end
  local ok, n = pcall(SpellName, spellID)
  local okDE, de = pcall(SpellName, DE_SPELL)
  return ok and okDE and n ~= nil and n == de
end

local ContainerLink = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
-- nome do link ("Gloves of the Monkey"): e o que o jogo manda como alvo;
-- n = nome base (o do extrato)
local function OnUseContainerItem(bag, slot)
  if not ContainerLink then return end
  local ok, link = pcall(ContainerLink, bag, slot)
  local id = ok and type(link) == "string" and tonumber(link:match("item:(%d+)"))
  if id then lastUse = { id = id, n = ItemName(id) or CleanName(link), full = CleanName(link), t = GetTime() } end
end
-- clicar no item com o feitico esperando alvo pode passar por qualquer um
for _, fn in ipairs({ "UseContainerItem", "PickupContainerItem" }) do
  if C_Container and C_Container[fn] then pcall(hooksecurefunc, C_Container, fn, OnUseContainerItem) end
  if _G[fn] then pcall(hooksecurefunc, fn, OnUseContainerItem) end
end

-- itens da janela de saque: { { id, n, q } }
local function LootItems()
  local out = {}
  for slot = 1, (GetNumLootItems and GetNumLootItems()) or 0 do
    local link = GetLootSlotLink and GetLootSlotLink(slot)
    local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    if id then
      local _, name, q = GetLootSlotInfo(slot)
      out[#out + 1] = { id = id, n = ItemName(id) or name, q = (q and q > 0) and q or 1 }
    end
  end
  return out
end

-- junta o que saiu de um desencanto no que ja saiu antes (mesma linha)
local function MergeOut(into, out)
  for _, o in ipairs(out) do
    local found
    for _, x in ipairs(into) do
      if x.id == o.id then x.q, found = x.q + o.q, true break end
    end
    if not found then into[#into + 1] = { id = o.id, n = o.n, q = o.q } end
  end
end

-- linha de desencanto do mesmo item, dos ultimos DE_MERGE segundos, que
-- ainda pode receber mais um: avisos de venda e outros itens no meio nao
-- atrapalham, mas outro movimento do proprio item (comprou mais, fabricou,
-- vendeu) sim: o extrato conta em ordem de tempo, e juntar na linha de
-- antes tiraria do estoque um item que, nessa ordem, ainda nao existia
local function OpenDisenchantLine(src, now)
  local L = DB.ledger
  for i = #L, 1, -1 do
    local e = L[i]
    if now - (e.tl or e.t or 0) >= DE_MERGE then return nil end
    if e.id == src.id then
      if e.k == "desenc" then return e end
      return nil
    end
  end
end

local function AddDisenchant(src, out)
  local now = time()
  local last = OpenDisenchantLine(src, now)
  if last then
    last.q, last.tl = last.q + 1, now
    MergeOut(last.out, out)
    if NS.RefreshLedger then NS.RefreshLedger() end
    return
  end
  local first = {}
  MergeOut(first, out)
  LedgerAdd({ k = "desenc", id = src.id, n = src.n, q = 1, out = first, tl = now })
end

-- o jogo manda o nome do alvo (o item) quando o feitico comeca
local function OnSpellSent(target, spellID)
  if not IsDisenchant(spellID) then return end
  deTarget = { n = type(target) == "string" and target ~= "" and target or nil, t = GetTime() }
end

-- qual item foi desencantado: o clique na bolsa perto do inicio do feitico
-- (com o mesmo nome, se o jogo mandou); senao, o nome; senao, o item do
-- desencanto anterior (numa sequencia e quase sempre o mesmo). Clique em
-- item que nao desencanta nao conta: mexer numa pilha de po logo antes do
-- feitico gravava "desencantou Strange Dust"
local function DisenchantSource()
  local sent, u = deTarget, lastUse
  deTarget, lastUse = nil, nil -- um clique so vale pra um desencanto
  if u and CanDisenchant(u.id) == false then u = nil end
  if sent then
    if u and math.abs(u.t - sent.t) <= DE_CLICK_WAIT and (not sent.n or sent.n == u.n or sent.n == u.full) then
      return u
    end
    local id = sent.n and IdForName(sent.n)
    if id and CanDisenchant(id) ~= false then return { id = id, n = sent.n, full = sent.n } end
  elseif u and GetTime() - u.t <= DE_CAST_MAX then
    return u -- cliente sem o aviso de inicio do feitico
  end
  local last, named = deLast, sent and sent.n
  if last and GetTime() - last.t <= DE_MERGE and (not named or named == last.n or named == last.full) then
    return { id = last.id, n = last.n, full = last.full }
  end
end

local function OnDisenchantCast()
  local src = DisenchantSource()
  if src then deDone = { id = src.id, n = src.n, full = src.full, t = GetTime() } end
end

local function OnLootReady()
  local d = deDone
  if not d or GetTime() - d.t > DE_LOOT_WAIT then return end
  local out = LootItems()
  if #out == 0 then return end -- a lista ainda nao chegou: espera o proximo aviso
  deDone = nil
  deLast = { id = d.id, n = d.n, full = d.full, t = GetTime() }
  AddDisenchant(d, out)
end

local lf = CreateFrame("Frame")
for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "MAIL_SHOW", "MAIL_INBOX_UPDATE", "MAIL_CLOSED",
  "LOOT_READY", "LOOT_OPENED", "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", "AUCTION_HOUSE_AUCTION_CREATED",
  "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_CANCELED", "AUCTION_HOUSE_AUCTIONS_EXPIRED",
  "BAG_UPDATE_DELAYED", "OWNED_AUCTIONS_UPDATED", "AUCTION_HOUSE_SHOW" }) do
  pcall(lf.RegisterEvent, lf, ev)
end
-- so os feiticos do proprio personagem
for _, ev in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_SENT" }) do
  if not (lf.RegisterUnitEvent and pcall(lf.RegisterUnitEvent, lf, ev, "player")) then
    pcall(lf.RegisterEvent, lf, ev)
  end
end
lf:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
  if not DB or not DB.ledger then return end
  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    if a1 == "player" and a3 then
      if IsDisenchant(a3) then
        OnDisenchantCast()
      else
        local r = RecipeForSpell(a3)
        if r then OnCraft(r) end
      end
    end
  elseif event == "UNIT_SPELLCAST_SENT" then
    if a1 == "player" then OnSpellSent(a2, a4) end
  elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
    OnLootReady()
  elseif event == "BAG_UPDATE_DELAYED" then
    CheckEssences()
  elseif event == "MAIL_SHOW" then
    mailOpenedAt, inboxRead = time(), false
    RefreshMailCache()
  elseif event == "MAIL_INBOX_UPDATE" then
    if mailOpenedAt then inboxRead = true end
    RefreshMailCache()
  elseif event == "MAIL_CLOSED" then
    -- o jogo pode mandar MAIL_CLOSED duas vezes: so a primeira confere
    if inboxRead then DropMissing(mailOpenedAt) end
    mailOpenedAt, inboxRead = nil, false
    if mailSession.n > 0 then
      Say(string.format("correio: %d venda%s no extrato (+%s). /ff extrato", mailSession.n,
        mailSession.n > 1 and "s" or "", Money(mailSession.v)))
    end
    if mailSession.pre > 0 then
      Say(string.format("correio: %d venda%s de anuncio de antes do extrato comecar (fica no extrato, "
        .. "mas nao conta no saldo).", mailSession.pre, mailSession.pre > 1 and "s" or ""))
    end
    mailSession.n, mailSession.v, mailSession.pre = 0, 0, 0
    mailCache, taken = {}, {}
  elseif event == "OWNED_AUCTIONS_UPDATED" then
    SyncOwned()
  elseif event == "AUCTION_HOUSE_SHOW" then
    After(3, RequestOwned) -- confere vendas a caminho na aba Leiloes
  elseif event == "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION" then
    local N = Enum and Enum.AuctionHouseNotification
    if N and a1 == N.AuctionSold then
      AuctionSold(a2, a3)
    elseif N and a1 == N.AuctionExpired then
      AuctionLost(a3)
    end
  elseif event == "AUCTION_HOUSE_AUCTION_CREATED" then
    OnAuctionCreated(a1)
  elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
    OnPurchaseCompleted(a1)
  elseif event == "AUCTION_CANCELED" or event == "AUCTION_HOUSE_AUCTIONS_EXPIRED" then
    AuctionLost(a1)
  elseif event == "PLAYER_ENTERING_WORLD" then
    Prune()
    essCount = nil
    CheckEssences() -- primeira olhada nas bolsas (nao conta como conversao)
  end
end)

NS.LedgerAdd = LedgerAdd
NS.DAY = DAY
NS.MailTime = MailTime
NS.IdForName = IdForName
NS.Net = Net
NS.RequestOwned = RequestOwned
