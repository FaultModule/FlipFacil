-- FlipFacil: extrato: totais por periodo, saldo por item e custo do estoque
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local ESS_PAIR, NAMES, Fee, GetRecipe = NS.ESS_PAIR, NS.NAMES, NS.Fee, NS.GetRecipe
local IdForName, ItemName, NameOf, Net = NS.IdForName, NS.ItemName, NS.NameOf, NS.Net
local MyProfessions, Price, PriceByName = NS.MyProfessions, NS.Price, NS.PriceByName
local StockCost
local DE_LABEL = "desencanto" -- "usou 12 em desencanto" (o item vira varios produtos)

-- "a receber": quantas unidades e quanto vai chegar. Exato quando veio da
-- aba Leiloes; so com o aviso do jogo, supoe que o lote todo vendeu
local function PendInfo(e)
  local q, assumed = e.q, false
  if not q and e.upTo then q, assumed = e.upTo, true end
  local v = e.v
  if not v and e.gross then v = Net(e.gross) end
  if not v and e.unit and q then v = Net(e.unit * q) end
  return q, v, assumed
end

-- receita (ou conversao de essencia) que faz o item: mats { id, n, per }, made
-- algum personagem seu tem a profissao (o addon ja leu ela, ou e deste)?
local function KnowsProf(name)
  if DB.profRead[name] then return true end
  for _, p in ipairs(MyProfessions()) do
    if p.name == name then return true end
  end
  return false
end

local function RecipeOf(it)
  local id = it.id or IdForName(it.n)
  if not id then return nil end
  local r = GetRecipe(id)
  -- receita do catalogo de profissao que voce nao tem: nao da pra supor
  -- que voce fabricou
  if r and r.src == "padrao" and not KnowsProf(r.prof) then r = nil end
  if r and r.mats then
    local mats = {}
    for _, m in ipairs(r.mats) do mats[#mats + 1] = { id = m.id, n = NameOf(m.id, m.n), per = m.q } end
    return mats, r.made or 1
  end
  local pair = ESS_PAIR[id]
  if pair then
    local other = NameOf(pair.other, NAMES[pair.other])
    if pair.kind == "greater" then return { { id = pair.other, n = other, per = 3 } }, 1 end -- 3 Lesser -> 1 Greater
    return { { id = pair.other, n = other, per = 1 } }, 3                                   -- 1 Greater -> 3 Lesser
  end
end

-- totais do periodo e por item. Cada item tem um estoque (quantidade e
-- quanto custou), contado em ordem de tempo. Fabricar leva o custo dos
-- materiais junto pro produto (Copper Bar + Tin Bar compradas -> Bronze
-- Bar): o lucro aparece no que voce vendeu e o material fica dentro dele.
-- Venda com o dinheiro a caminho ("a receber") ja conta, pela estimativa.
-- Saldo de cada item = voltou + a caminho - gastou - custo dos materiais
-- + custo que foi pra outros produtos; a soma de todos e o saldo geral
-- (T.saldo). it.realized = saldo sem contar o custo do que ainda nao vendeu
-- (o lucro ou prejuizo do que ja vendeu; os graficos usam).
-- T.pendOf[movimento "a receber"] = { q, v, assumed }: quanto ele vale, ja
-- limitado ao que falta do lote (a janela do extrato mostra esse valor).
-- T.pendN conta os avisos sem quantidade do mesmo anuncio como um so
local function Totals(from)
  local T = { spent = 0, got = 0, pend = 0, pendN = 0, stock = 0, items = {}, pendOf = {} }
  local items = T.items
  local function It(n, id)
    local key = n or "?"
    local it = items[key]
    if not it then
      it = { n = key, spent = 0, got = 0, pend = 0, qb = 0, qs = 0, qp = 0, qm = 0, qu = 0,
        costIn = 0, costOut = 0, poolQ = 0, poolC = 0, usedIn = {}, from = {}, fromQ = {}, fromId = {} }
      items[key] = it
    end
    it.id = it.id or id
    return it
  end
  -- material que um craft visto (movimento "fez") ainda vai usar: a
  -- fabricacao estimada nao pode pegar dele
  local reserve = {}
  -- tira q unidades do estoque (nil = tudo): custo que sai junto, quanto saiu
  local function Take(it, q)
    local take = q and math.min(q, it.poolQ) or it.poolQ
    if take <= 0 then return 0, 0 end
    local c = it.poolC * take / it.poolQ
    it.poolQ, it.poolC = it.poolQ - take, it.poolC - c
    return c, take
  end
  -- fabricou "crafts" vezes: materiais saem do estoque com o custo e o
  -- produto entra com ele. guessed = estimado (o addon nao viu o craft):
  -- so usa material que esta no estoque (comprado ou feito no periodo) e
  -- que nenhum craft visto vai usar
  local function Craft(prod, made, mats, crafts, guessed)
    local cost = 0
    for _, m in ipairs(mats) do
      local need = (m.per or 1) * crafts
      local mi
      if guessed then mi = items[m.n] else mi = It(m.n, m.id) end
      if mi then
        local c, took
        if guessed then
          c, took = Take(mi, math.max(0, math.min(need, mi.poolQ - math.max(0, reserve[m.n] or 0))))
        else
          reserve[m.n] = (reserve[m.n] or 0) - need
          c, took = Take(mi, need)
        end
        local used = guessed and took or need
        if used > 0 then
          mi.qu = mi.qu + used
          mi.costOut = mi.costOut + c
          mi.usedIn[prod.n] = (mi.usedIn[prod.n] or 0) + used
          prod.from[mi.n] = (prod.from[mi.n] or 0) + c
          prod.fromQ[mi.n] = (prod.fromQ[mi.n] or 0) + used
          prod.fromId[mi.n] = prod.fromId[mi.n] or mi.id or m.id
          cost = cost + c
        end
      end
    end
    local q = made * crafts
    prod.qm = prod.qm + q
    prod.costIn = prod.costIn + cost
    if prod.id then -- encantamento nao vira item: o custo fica como gasto dele
      prod.poolQ, prod.poolC = prod.poolQ + q, prod.poolC + cost
    end
    if guessed then prod.guessed = true end
  end
  -- desencantou q unidades: o item sai do estoque e o custo dele vai pro
  -- que saiu, dividido pelo valor no leilao (sem preco: pela quantidade)
  local function Disenchant(src, q, out)
    reserve[src.n] = (reserve[src.n] or 0) - q
    local c = Take(src, q)
    src.qu = src.qu + q
    src.costOut = src.costOut + c
    src.usedIn[DE_LABEL] = (src.usedIn[DE_LABEL] or 0) + q
    local weights, total = {}, 0
    for i, o in ipairs(out) do
      weights[i] = ((o.id and Price(o.id)) or PriceByName(o.n) or 1) * (o.q or 1)
      total = total + weights[i]
    end
    for i, o in ipairs(out) do
      local share = total > 0 and c * weights[i] / total or 0
      local prod = It(o.n, o.id)
      prod.qm = prod.qm + (o.q or 1)
      prod.costIn = prod.costIn + share
      prod.poolQ, prod.poolC = prod.poolQ + (o.q or 1), prod.poolC + share
      prod.from[src.n] = (prod.from[src.n] or 0) + share
      prod.fromQ[src.n] = (prod.fromQ[src.n] or 0) + q
      prod.fromId[src.n] = prod.fromId[src.n] or src.id
      prod.fromDE = true
    end
  end
  -- vendeu mais do que comprou/fez: se os materiais da receita estao no
  -- estoque, supoe que voce fabricou (craft de antes do addon ver, ou
  -- conversao de essencia). need = quanto faltou (nil = nao sabe)
  local function Guess(it, need)
    local mats, made = RecipeOf(it)
    if not mats then return end
    -- quantos crafts os materiais livres pagam: o mais escasso manda (falta
    -- de um material trava a receita)
    local crafts
    for _, m in ipairs(mats) do
      local mi = items[m.n]
      local free = mi and (mi.poolQ - math.max(0, reserve[m.n] or 0)) or 0
      local c = math.floor(math.max(0, free) / (m.per or 1) + 1e-9)
      crafts = crafts and math.min(crafts, c) or c
    end
    crafts = crafts or 0
    if need then crafts = math.min(crafts, math.ceil(need / made)) end
    if crafts > 0 then Craft(it, made, mats, crafts, true) end
  end
  -- vendeu: sai do estoque (sem quantidade: o que tinha)
  local function Sell(it, q)
    if (q and it.poolQ < q) or (not q and it.poolQ <= 0) then Guess(it, q and (q - it.poolQ)) end
    Take(it, q)
  end

  -- venda de antes do extrato nunca conta; o que esta a caminho do correio
  -- conta em qualquer periodo
  local function In(e)
    if e.pre then return false end
    return e.k == "receber" or not from or (e.t or 0) >= from
  end
  for _, e in ipairs(DB.ledger) do
    if e.k == "fez" and In(e) then
      for _, m in ipairs(e.mats or {}) do
        reserve[m.n] = (reserve[m.n] or 0) + (m.per or 1) * (e.crafts or 1)
      end
    elseif e.k == "desenc" and In(e) and e.n then
      reserve[e.n] = (reserve[e.n] or 0) + (e.q or 1)
    end
  end
  -- quanto falta vender de cada lote (anuncio): comeca no lote do primeiro
  -- aviso (upTo) e desconta toda venda do anuncio, exata ou estimada. O
  -- aviso sem quantidade (que supoe o lote todo) fica limitado ao que falta:
  -- varios avisos do mesmo lote nunca somam mais que ele
  local lotLeft = {}
  local bareSeen = {} -- anuncios com aviso sem quantidade ja contado em pendN
  -- desconta q do lote do anuncio; estimated = supoe o lote todo (corta no
  -- que falta). Devolve a quantidade que vale
  local function LotTake(e, q, estimated)
    if not e.auction or not q then return q end
    local left = lotLeft[e.auction]
    if left == nil then left = e.upTo end
    if left == nil then return q end -- sem o tamanho do lote: nao da pra limitar
    if estimated then q = math.max(0, math.min(q, left)) end
    lotLeft[e.auction] = math.max(0, left - q)
    return q
  end
  for _, e in ipairs(DB.ledger) do
    if In(e) then
      local v = e.v or 0
      local q = (e.q and e.q > 0) and e.q or nil -- extrato antigo tinha venda com 0
      local it = It(e.n, e.id)
      if e.k == "compra" then
        T.spent, it.spent = T.spent + v, it.spent + v
        it.qb = it.qb + (q or 0)
        it.poolQ, it.poolC = it.poolQ + (q or 0), it.poolC + v
      elseif e.k == "deposito" then
        T.spent, it.spent = T.spent + v, it.spent + v
      elseif e.k == "fez" then
        Craft(it, e.made or 1, e.mats or {}, e.crafts or 1, false)
      elseif e.k == "desenc" then
        Disenchant(it, e.q or 1, e.out or {})
      elseif e.k == "venda" then
        LotTake(e, q, false)
        Sell(it, q)
        T.got, it.got = T.got + v, it.got + v
        if q then it.qs = it.qs + q else it.qsUnknown = true end
      elseif e.k == "receber" then
        local pq, pv, assumed = PendInfo(e)
        pq = LotTake(e, pq, assumed)
        if assumed and pq and e.unit then pv = Net(e.unit * pq) end
        T.pendOf[e] = { q = pq, v = pv, assumed = assumed }
        if not (assumed and e.auction and bareSeen[e.auction]) then T.pendN = T.pendN + 1 end
        if assumed and e.auction then bareSeen[e.auction] = true end
        if pv then
          T.pend, it.pend = T.pend + pv, it.pend + pv
        else
          it.pendUnknown = true
        end
        if pq then
          it.qp = it.qp + pq
          if assumed then it.qpGuess = true end
          Sell(it, pq)
        else
          -- so o aviso, sem quantidade: nao mexe no estoque (tirar tudo
          -- zerava o custo do que sobrou)
          it.qpUnknown = true
        end
      end
    end
  end
  -- estoque: o que ficou (comprado ou fabricado no periodo), pelo leilao
  for _, it in pairs(items) do
    it.left = math.floor(it.poolQ + 1e-6)
    if it.left > 0 and it.id then
      local p = Price(it.id) or PriceByName(it.n)
      if p then
        it.stockValue = p * it.left * (1 - Fee())
        T.stock = T.stock + it.stockValue
      end
    end
    it.saldo = math.floor(it.got + it.pend - it.spent - it.costIn + it.costOut + 0.5)
    -- lucro realizado: o que voltou menos o custo so do que ja vendeu (o
    -- custo do que sobrou, poolC, ainda nao virou lucro nem prejuizo)
    it.realized = math.floor(it.got + it.pend - it.spent - it.costIn + it.costOut + it.poolC + 0.5)
  end
  -- saldo do periodo = o que voltou + o que esta a caminho - o que gastou
  T.saldo = T.got + T.pend - T.spent
  return T
end

-- custo por unidade do que sobrou de um item no extrato (comprado, ou
-- fabricado com o custo dos materiais, e ainda nao vendido): custo, quantas
-- unidades. nil sem estoque com custo (fabricado so com material de farm
-- entra com custo zero: nao serve de referencia)
-- mesmo custo, lido de um Totals ja calculado (items = Totals(nil).items):
-- custo, quantas unidades, de onde veio ("comprado", "fabricado",
-- "desencanto" ou juntos)
local function StockCostIn(items, id)
  local n = id and (ItemName(id) or NAMES[id])
  local it = n and items[n]
  if not it or it.poolQ < 1 or it.poolC <= 0 then return nil end
  local src = {}
  if it.qb > 0 then src[#src + 1] = "comprado" end
  if it.fromDE then
    src[#src + 1] = "desencanto"
  elseif it.qm > 0 then
    src[#src + 1] = "fabricado"
  end
  return it.poolC / it.poolQ, math.floor(it.poolQ + 1e-6), table.concat(src, " + ")
end

StockCost = function(id)
  return StockCostIn(Totals(nil).items, id)
end

-- ultima venda do item no extrato (dinheiro ja pego ou a caminho): preco
-- por unidade antes da taxa, quando. nil sem venda com preco
local function LastSale(id)
  local L = DB and DB.ledger
  for i = #(L or {}), 1, -1 do
    local e = L[i]
    if e.id == id and (e.k == "venda" or e.k == "receber") then
      local q, gross = e.q, e.bid or e.gross
      if q and q > 0 and gross and gross > 0 then return gross / q, e.t end
      if e.unit and e.unit > 0 then return e.unit, e.t end
      if e.buyout and e.buyout > 0 then return e.buyout / ((q and q > 0) and q or 1), e.t end
    end
  end
end

NS.StockCost = StockCost
NS.StockCostIn = StockCostIn
NS.LastSale = LastSale
NS.PendInfo = PendInfo
NS.Totals = Totals
