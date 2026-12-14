-- FlipFacil: relatorio: secoes e linhas usadas pela janela principal e pelo /ff chat
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local BOLTS, DUSTS, END, ESSENCES, GRAY = NS.BOLTS, NS.DUSTS, NS.END, NS.ESSENCES, NS.GRAY
local NAMES, AddSalesLine, Ago = NS.NAMES, NS.AddSalesLine, NS.Ago
local ChainNames, Color, FavKey, Fee = NS.ChainNames, NS.Color, NS.FavKey, NS.Fee
local FillNames, FmtQty, GetRecipe, ItemName = NS.FillNames, NS.FmtQty, NS.GetRecipe, NS.ItemName
local MID, Market, MatCost, Money, NameOf = NS.MID, NS.Market, NS.MatCost, NS.Money, NS.NameOf
local NpcPrice, OutPrice, Pct, Price = NS.NpcPrice, NS.OutPrice, NS.Pct, NS.Price
local RecipeProfit, SalesRate, SalesText = NS.RecipeProfit, NS.SalesRate, NS.SalesText
local LastBuy, TargetSell = NS.LastBuy, NS.TargetSell
local StockCostIn, Totals = NS.StockCostIn, NS.Totals
local DisenchantDeals, MaxBuy, ProfitFloor = NS.DisenchantDeals, NS.MaxBuy, NS.ProfitFloor

---------------------------------------------------------------------------
-- Relatorio: secoes com linhas, usadas pela janela (interativa) e pelo chat
---------------------------------------------------------------------------
-- Cada linha (row) tem:
--   line1, line2   texto pro /ff chat (line2 e opcional)
--   name, sub      nome e complemento em cinza (janela)
--   value, pct     texto da direita (lucro ou preco) e o % pra ordenar
--   money, profit  lucro em texto sem o % e em cobre (a janela mostra o
--                  money e o % num selo colorido; os graficos usam profit)
--   icon, link     itemID do icone e do link no chat (Shift+clique)
--   stale          preco com mais de 1 hora (icone de relogio)
--   warn           aviso curto em ambar logo depois do nome ("pico +46%":
--                  o lucro depende de um preco acima da media de 7 dias)
--   tip(tt)        monta o tooltip com o detalhe da conta
--   queries        buscas do clique (a ultima fica na tela do leilao)
--   fav, watch     itemID que o botao direito tira dos favoritos/OUTROS
local FAV_SORTS -- ordens dos FAVORITOS (definida abaixo)

local RecipeTipBody, BuildModel, BuildReport                           -- definidas abaixo

local GOLD = "|cffffd100"
local NO_PRICE = GRAY .. "sem preco" .. END

local function StaleTag(a, b)
  return (a or b) and (GRAY .. " (antigo)" .. END) or ""
end

-- " (ha 5 min)" em cinza
local function AgeText(t)
  return t and (GRAY .. " (" .. Ago(t) .. ")" .. END) or ""
end

-- busca exata no leilao (nome entre aspas)
local function Exact(name)
  return name and ('"' .. name .. '"') or nil
end

-- "10s 0c  50%" na cor do lucro
local function ProfitText(profit, pct)
  return string.format("%s%s  %.0f%%|r", Color(pct), Money(profit), pct)
end

-- lucro da linha: o texto inteiro (value, pro chat) e as partes que a
-- janela mostra separadas (money e o selo do %)
local function SetProfit(row, profit, pct)
  row.pct, row.profit, row.money, row.value = pct, profit, Money(profit), ProfitText(profit, pct)
end

-- como ProfitText, mas com PREJUIZO escrito quando perde
local function ResultText(profit, pct)
  if profit >= 0 then return ProfitText(profit, pct) end
  return string.format("%sPREJUIZO %s  %.0f%%|r", Color(pct), Money(-profit), pct)
end

-- o item que voce vende numa linha esta num pico (Market: spike)? qty =
-- quantas unidades dele a conta vende, cost = o que voce paga agora.
-- { pct acima da media, med, profit e profitPct vendendo pela media } ou nil
local function SpikeOf(sellId, qty, cost)
  local mk = Market(sellId)
  if not (mk and mk.spike) then return nil end
  local profit = qty * mk.med * (1 - Fee()) - cost
  return { pct = mk.diff * 100, med = mk.med, profit = profit, profitPct = Pct(profit, cost) }
end

-- o pico no tooltip da linha: quanto acima da media e o resultado se o preco voltar
local function SpikeTip(tt, name, s)
  tt:AddLine(string.format("%sPico: %s agora %.0f%% acima da media de 7 dias (%s)%s", MID, name, s.pct,
    Money(s.med), END), 1, 1, 1, true)
  tt:AddDoubleLine("Se voltar pra media:", ResultText(s.profit, s.profitPct), 1, 0.82, 0, 1, 1, 1)
end

-- lucro por hora possivel de uma linha: lucro por unidade x vendas por
-- hora no leilao (favoritos ja vem divididos pelo que a receita faz). nil
-- sem giro medido
local function RowProfitHour(row)
  if row.profitHour then return row.profitHour end
  if row.profit and row.rate and row.rate > 0 then return row.profit * row.rate end
end

-- ordena do mais lucrativo pro menos; sem preco vai pro fim
local function BySortPct(a, b)
  if a.pct == nil then return false end
  if b.pct == nil then return true end
  return a.pct > b.pct
end

-- ordem dos FAVORITOS (botao direito no titulo da secao troca):
-- lucro %, giro (vendas/h) ou lucro por hora possivel
FAV_SORTS = { "%", "giro", "lucro/h" }

local function ByKeyThenPct(key)
  return function(a, b)
    local ka, kb = a[key], b[key]
    if ka and kb and ka ~= kb then return ka > kb end
    if ka and not kb then return true end
    if kb and not ka then return false end
    return BySortPct(a, b)
  end
end

-- linha "Media 7 dias" nos tooltips das linhas (com 2 observacoes ou mais)
local function MarketTip(tt, id)
  local mk = Market(id)
  if mk and mk.obs >= 2 then tt:AddDoubleLine("Media 7 dias:", mk.text, 1, 1, 1, 1, 1, 1) end
  return mk
end

-- detalhe de uma receita no tooltip (janela principal e de receitas)
function RecipeTipBody(tt, r)
  tt:AddLine(NameOf(r.out, r.n) .. (r.made ~= 1 and (" x" .. FmtQty(r.made)) or ""), 1, 1, 1)
  local src = (r.src == "padrao" and ("catalogo do addon" .. (r.chk and ", conferida com o jogo" or "")
      .. (r.skill and (", nivel " .. r.skill) or "")))
    or (r.src == "manual" and "receita criada a mao (/ff receita)")
    or (r.learned and "importada do jogo, aprendida" or "importada do jogo")
  tt:AddLine((r.prof or "?") .. " - " .. src, 0.6, 0.6, 0.6)
  if r.src == "padrao" and not r.chk then
    tt:AddLine("Base do Classic: o Forever mudou algumas receitas. Abra a profissao (ou o link dela no "
      .. "chat) pra ler a versao do jogo.", 0.6, 0.6, 0.6, true)
  end
  local missingMat, anyEst, anyMade = false, false, false
  for _, m in ipairs(r.mats) do
    local p, _, npc, t, est, sub, buy = MatCost(m, r)
    if not p then missingMat = true end
    if est then anyEst = true end
    local right = p and (Money(p * m.q) .. ((sub and (GRAY .. " (fazer)" .. END))
      or (npc and (est and " (NPC ~)" or " (NPC)")) or AgeText(t))) or NO_PRICE
    tt:AddDoubleLine(FmtQty(m.q) .. "x " .. NameOf(m.id, m.n), right, 1, 1, 1, 1, 1, 1)
    if sub then
      -- material que sai mais barato fazendo: com o que, e quanto custaria pronto
      anyMade = true
      local crafts = m.q / ((sub.made and sub.made > 0) and sub.made or 1)
      local parts = {}
      for _, mm in ipairs(sub.mats) do parts[#parts + 1] = FmtQty(mm.q * crafts) .. " " .. NameOf(mm.id, mm.n) end
      tt:AddDoubleLine("    fazer: " .. table.concat(parts, " + ") .. " (" .. (sub.prof or "?") .. ")",
        "pronto: " .. (buy and Money(buy * m.q) or "sem preco"), 0.6, 0.6, 0.6, 0.6, 0.6, 0.6)
    end
  end
  if anyMade then
    tt:AddLine("fazer = o material sai mais barato fazendo do que comprando pronto (receita da mesma "
      .. "profissao ou de uma profissao sua).", 0.6, 0.6, 0.6, true)
  end
  if missingMat then
    -- comum em culinaria: tempero e afins vendidos por NPC
    tt:AddLine("Material sem preco: pesquise no leilao; se for vendido por NPC (temperos, linha, "
      .. "frasco...), abra o vendedor uma vez.", 0.6, 0.6, 0.6, true)
  end
  if anyEst then
    tt:AddLine("NPC ~ = preco aproximado do catalogo; abra um vendedor que venda o item pra ficar o "
      .. "preco certo.", 0.6, 0.6, 0.6, true)
  end
  local sell, _, st = OutPrice(r)
  tt:AddDoubleLine("Venda no leilao:", sell
    and ((r.made ~= 1 and (FmtQty(r.made) .. "x ") or "") .. Money(sell) .. AgeText(st)) or NO_PRICE,
    1, 0.82, 0, 1, 1, 1)
  MarketTip(tt, r.out)
  local pct, _, profit = RecipeProfit(r)
  if pct then
    tt:AddDoubleLine("Lucro (taxa " .. (DB.fee or 0) .. "%):", ProfitText(profit, pct), 1, 0.82, 0, 1, 1, 1)
    if #r.mats == 1 then
      local m = r.mats[1]
      tt:AddDoubleLine("Compre " .. NameOf(m.id, m.n) .. " ate (margem " .. FmtQty(DB.margin or 15) .. "%):",
        Money(MaxBuy(sell * r.made * (1 - Fee()) / m.q)), 1, 0.82, 0, 1, 1, 1)
    end
  end
  local rate = AddSalesLine(tt, r.out)
  if rate and pct then
    tt:AddDoubleLine("Lucro/h possivel:", Money(profit * rate / r.made), 1, 0.82, 0, 1, 1, 1)
    tt:AddLine("(se voce vendesse tudo que o mercado compra por hora)", 0.6, 0.6, 0.6)
  end
end

-- buscas do clique numa receita: o produto, os materiais e os materiais
-- dos materiais que da pra fazer (conta em cadeia); o material principal
-- (o que voce compra) vai por ultimo e exato, pra ficar na tela
local function RecipeQueries(r)
  FillNames(r)
  local names, primary = {}, nil
  names[#names + 1] = ItemName(r.out) or r.n
  for _, m in ipairs(r.mats) do
    if not NpcPrice(m.id) then -- material de NPC nao precisa de busca
      local n = ItemName(m.id) or m.n
      if primary == nil then primary = n else names[#names + 1] = n end
    end
  end
  ChainNames(r, names)
  if not primary then primary = table.remove(names, 1) end -- tudo de NPC: mostra o produto
  local list, seen = {}, {}
  for _, n in ipairs(names) do
    if n ~= primary and not seen[n] then seen[n] = true list[#list + 1] = n end
  end
  if primary then list[#list + 1] = Exact(primary) end
  return list
end

-- linha do relatorio pra uma receita favorita
local function FavRow(r)
  local name = NameOf(r.out, r.n) .. (r.made ~= 1 and (" x" .. FmtQty(r.made)) or "")
  local tag = GRAY .. "  [" .. (r.prof or "?") .. "]" .. END
  local rate, hours = SalesRate(r.out)
  local row = { name = name, icon = r.out, link = r.out, fav = FavKey(r), value = NO_PRICE,
    giroItem = r.out, rate = rate, giro = SalesText(rate, hours),
    queries = RecipeQueries(r), tip = function(tt) RecipeTipBody(tt, r) end }
  local pct, missing, profit, cost, sell, stale = RecipeProfit(r)
  if not pct then
    row.line1 = "  " .. name .. ": " .. GRAY .. "pesquise: " .. table.concat(missing, ", ") .. END .. tag
    return row
  end
  row.stale = stale
  SetProfit(row, profit, pct)
  if rate then row.profitHour = profit * rate / r.made end
  row.line1 = string.format("  %s: %sLucro %s (%.0f%%)%s%s%s",
    name, Color(pct), Money(profit), pct, END, StaleTag(stale), tag)
  local mats = {}
  for _, m in ipairs(r.mats) do
    local _, _, npc, _, _, sub = MatCost(m, r)
    mats[#mats + 1] = FmtQty(m.q) .. "x " .. NameOf(m.id, m.n) .. (sub and " (fazer)" or npc and " (NPC)" or "")
  end
  local l2 = "      " .. table.concat(mats, " + ") .. " = " .. Money(cost)
    .. "  |  venda " .. (r.made ~= 1 and (FmtQty(r.made) .. "x ") or "") .. Money(sell)
  if #r.mats == 1 then
    -- receita de 1 material so (minerio -> barra): ate quanto pagar nele
    local m = r.mats[1]
    l2 = l2 .. "  |  " .. NameOf(m.id, m.n) .. " ate " .. Money(MaxBuy(sell * r.made * (1 - Fee()) / m.q))
  end
  if rate then l2 = l2 .. "  |  vende " .. SalesText(rate, hours) end
  row.line2 = GRAY .. l2 .. END
  return row
end

-- linha so de preco (pos, itens acompanhados)
local function PriceRow(id, name)
  local p, s, t = Price(id)
  local rate, hours = SalesRate(id)
  local row = { name = name, icon = id, link = id, value = p and Money(p) or NO_PRICE, stale = s,
    giroItem = id, rate = rate, giro = SalesText(rate, hours), queries = { Exact(name) } }
  row.line1 = "  " .. name .. ": " .. (p and (Money(p) .. StaleTag(s)) or NO_PRICE)
  row.tip = function(tt)
    tt:AddLine(name, 1, 1, 1)
    tt:AddDoubleLine("Leilao (menor):", p and (Money(p) .. AgeText(t)) or NO_PRICE, 1, 1, 1, 1, 1, 1)
    MarketTip(tt, id)
    AddSalesLine(tt, id)
  end
  return row
end

-- itens que voce produz (fabrica ou tira de desencanto): pra eles, preco
-- abaixo da media quer dizer "segure, nao venda agora", nao "compre"
local function MadeItems()
  local made = {}
  for key in pairs(DB.favs) do
    local r = GetRecipe(key)
    if r and r.out then made[r.out] = true end
  end
  for _, e in ipairs(DB.ledger) do
    if e.k == "fez" and e.id then
      made[e.id] = true
    elseif e.k == "desenc" then
      for _, o in ipairs(e.out or {}) do
        if o.id then made[o.id] = true end
      end
    end
  end
  return made
end

-- itens que voce compra pra usar ou revender: materiais dos favoritos,
-- OUTROS e MINHAS COMPRAS, fora material de NPC e o que voce mesmo produz
local function BuyItems()
  local set = {}
  for id in pairs(DB.watch) do set[id] = true end
  for id in pairs(DB.purchases) do set[id] = true end
  for key in pairs(DB.favs) do
    local r = GetRecipe(key)
    if r then
      for _, m in ipairs(r.mats) do set[m.id] = true end
    end
  end
  local made = MadeItems()
  for id in pairs(set) do
    if NpcPrice(id) or made[id] then set[id] = nil end
  end
  return set
end

-- linha da secao MATERIAL BARATO: item que voce compra, abaixo da media de
-- 7 dias e sem queda do mercado (Market: flip). Com a foto recente das
-- listagens (book), o lucro total de comprar o que esta barato e revender
-- pela media, no maximo o que o leilao vende em um dia (ordena a secao)
local function FlipRow(id, mk)
  local f = mk.flip
  local b = f.book
  local name = NameOf(id, NAMES[id])
  local rate, hours = SalesRate(id)
  local row = { name = name, icon = id, link = id, total = b and b.profit,
    sub = b and ("total ~" .. Money(b.profit) .. " em " .. FmtQty(b.units) .. " un.") or "nao conferido",
    giroItem = id, rate = rate, giro = SalesText(rate, hours), queries = { Exact(name) } }
  SetProfit(row, f.profit, f.pct)
  row.line1 = string.format("  %s: agora %s, media 7 dias %s  ->  %sLucro %s (%.0f%%)%s", name,
    Money(mk.cur), Money(mk.med), Color(f.pct), Money(f.profit), f.pct, END)
  row.line2 = GRAY .. "      compre ate " .. Money(f.upTo)
    .. (b and ("  |  " .. FmtQty(b.cheap) .. " un. ate esse preco, lucro total ~" .. Money(b.profit))
      or "  |  nao conferido: pesquise o item")
    .. "  |  preco de " .. mk.days .. " dias" .. (rate and ("  |  vende " .. SalesText(rate, hours)) or "") .. END
  row.tip = function(tt)
    tt:AddLine(name, 1, 1, 1)
    tt:AddLine("Material barato: abaixo da media de 7 dias. Bom pra fazer estoque, ou pra revender pela media.",
      0.6, 0.6, 0.6, true)
    tt:AddDoubleLine("Leilao agora (menor de outro vendedor):", Money(mk.cur), 1, 1, 1, 1, 1, 1)
    tt:AddDoubleLine("Media 7 dias:", mk.text, 1, 1, 1, 1, 1, 1)
    tt:AddDoubleLine("Revendendo pela media (taxa " .. FmtQty(DB.fee or 0) .. "%):", ProfitText(f.profit, f.pct)
      .. " cada", 1, 0.82, 0, 1, 1, 1)
    tt:AddDoubleLine("Compre ate (margem " .. FmtQty(DB.margin or 15) .. "%):", Money(f.upTo), 1, 0.82, 0, 1, 1, 1)
    if b then
      tt:AddDoubleLine("A venda ate esse preco:", FmtQty(b.cheap) .. " un" .. AgeText(b.t), 1, 1, 1, 1, 1, 1)
      tt:AddDoubleLine("Perto da media (10% pra cima ou pra baixo):", FmtQty(b.near) .. " un", 1, 1, 1, 1, 1, 1)
      tt:AddDoubleLine("Lucro total possivel:", "~" .. Money(b.profit) .. " (" .. FmtQty(b.units) .. " un)",
        1, 0.82, 0, 1, 1, 1)
      if b.units < b.cheap then
        tt:AddLine("Limitado ao que o leilao vende em um dia (vende/h x 24).", 0.6, 0.6, 0.6, true)
      end
      tt:AddLine("Baixa passageira: o grosso dos anuncios continua perto da media.", 0.6, 0.6, 0.6, true)
    else
      tt:AddLine("Nao conferido: sem foto recente das listagens. Clique na linha (ou nas setinhas da secao) pra "
        .. "pesquisar e ver se e baixa passageira ou queda do mercado.", 1, 0.5, 0.25, true)
    end
    AddSalesLine(tt, id)
    tt:AddLine("Media de " .. mk.obs .. " observacoes em " .. mk.days .. " dias. Item que vende pouco "
      .. "(vende/h baixo) demora pra revender.", 0.6, 0.6, 0.6, true)
  end
  return row
end

-- linha da secao COMPRAR PRA DESENCANTAR. A coluna da direita mostra o
-- "compre ate" (o numero que serve na hora de comprar: continua certo se o
-- preco mudar); o preco de agora fica ao lado do nome. O % (cor e ordem) e
-- o quanto o preco de agora esta abaixo do limite, em lucro estimado. O
-- lucro em ouro so no tooltip: e uma media, so vale em quantidade
local DEAL_ROWS = 15 -- o resto fica de fora (lista pode ser grande)
local function DealRow(d)
  local name = NameOf(d.id)
  local row = { name = name, icon = d.id, link = d.id, pct = d.pct, stale = d.stale,
    sub = "agora " .. Money(d.price),
    value = string.format("%sate %s  %.0f%%|r", Color(d.pct), Money(d.upTo), d.pct), queries = { Exact(name) },
    money = "ate " .. Money(d.upTo), profit = d.profit }
  row.line1 = string.format("  %s: %scompre ate %s%s  (agora %s, %.0f%%)%s", name, Color(d.pct), Money(d.upTo),
    END, Money(d.price), d.pct, StaleTag(d.stale))
  row.line2 = GRAY .. "      desencanto ~" .. Money(d.de) .. " por item (media)" .. END
  row.tip = function(tt)
    tt:AddLine(name, 1, 1, 1)
    tt:AddLine("Comprar e desencantar: o que sai dele vale mais que o preco.", 0.6, 0.6, 0.6, true)
    tt:AddDoubleLine("Compre ate (margem " .. FmtQty(DB.margin or 15) .. "%):", Money(d.upTo), 1, 0.82, 0, 1, 1, 1)
    tt:AddDoubleLine("Leilao agora (menor):", Money(d.price) .. AgeText(d.t), 1, 1, 1, 1, 1, 1)
    tt:AddDoubleLine("Desencanto (media, taxa " .. FmtQty(DB.fee or 0) .. "%):", Money(d.de), 1, 1, 1, 1, 1, 1)
    tt:AddDoubleLine("Lucro estimado por item:", "~" .. ProfitText(d.profit, d.pct), 1, 1, 1, 1, 1, 1)
    tt:AddLine("O lucro e uma media: cada item da uma quantidade diferente de po e as vezes essencia, e "
      .. "so o anuncio mais barato esta nesse preco. Vale em quantidade: compre os que estiverem ate o "
      .. "limite.", 0.6, 0.6, 0.6, true)
  end
  return row
end

-- coluna "% custo": lucro % vendendo agora pelo menor anuncio (ja sem a
-- taxa) sobre quanto custou o que voce tem do item. O custo e o do estoque
-- no extrato (compra, fabricacao com o custo dos materiais ou desencanto);
-- sem estoque com custo, o da ultima compra. items = Totals(nil).items
local function AddCostPct(row, items)
  local id = type(row.link) == "number" and row.link or nil
  if not id then return end
  local unit, q, src = StockCostIn(items, id)
  local label, t
  if unit then
    label = "Custo do estoque (" .. src .. ", " .. FmtQty(q) .. " un.):"
  else
    unit, src, t = LastBuy(id)
    if not unit then return end
    label = "Pago (" .. src .. "):"
  end
  local p = Price(id)
  if not p then return end
  local profit = p * (1 - Fee()) - unit
  local pct = Pct(profit, unit)
  row.buyPct = pct
  row.buyText = string.format("%s%.0f%%|r", Color(pct), pct)
  -- textos prontos pro tooltip (a janela nao enxerga ProfitText/AgeText)
  row.buyInfo = {
    label, Money(unit) .. AgeText(t),
    "Vendendo agora a " .. Money(p) .. " (taxa " .. FmtQty(DB.fee or 0) .. "%):",
    ProfitText(profit, pct) .. " cada",
  }
end

-- todas as secoes do relatorio, ja calculadas
function BuildModel()
  local fee = Fee()
  local S = {}

  -- favoritos (receitas de qualquer profissao)
  local fRows = {}
  for out in pairs(DB.favs) do
    local r = GetRecipe(out)
    if r then fRows[#fRows + 1] = FavRow(r) end
  end
  local favSort = FAV_SORTS[DB.ui.favSort or 1]
  if favSort == "giro" then table.sort(fRows, ByKeyThenPct("rate"))
  elseif favSort == "lucro/h" then table.sort(fRows, ByKeyThenPct("profitHour"))
  else table.sort(fRows, BySortPct) end
  S[#S + 1] = { key = "fav", title = "FAVORITOS", note = "aba Receitas pra escolher, melhores primeiro",
    sortLabel = favSort ~= "%" and favSort or nil, valueLabel = "lucro",
    rows = fRows, empty = {
      line1 = "  " .. GRAY .. "nenhum ainda - clique em Receitas e escolha" .. END,
      name = "Nenhum favorito ainda", value = GRAY .. "clique pra escolher" .. END,
      onClick = function() NS.TogglePicker() end, clickHint = "escolher receitas favoritas",
      tip = function(tt)
        tt:AddLine("Favoritos", 1, 1, 1)
        tt:AddLine("Escolha receitas de qualquer profissao (ex: minerio -> barra) pra ver aqui "
          .. "o lucro de comprar o material, fazer e revender.", 0.8, 0.8, 0.8, true)
      end } }

  -- material barato: item que voce compra, abaixo da media e sem queda do
  -- mercado (flip); com lucro total conhecido primeiro
  local mRows = {}
  for id in pairs(BuyItems()) do
    local mk = Market(id)
    if mk and mk.flip then mRows[#mRows + 1] = FlipRow(id, mk) end
  end
  table.sort(mRows, ByKeyThenPct("total"))
  S[#S + 1] = { key = "flip", title = "MATERIAL BARATO",
    note = "o que voce compra, abaixo da media de 7 dias: mais lucro total primeiro", valueLabel = "lucro",
    rows = mRows, empty = {
      line1 = "  " .. GRAY .. "nenhum material que voce compra esta abaixo da media agora" .. END,
      name = GRAY .. "nada barato agora" .. END, value = "",
      tip = function(tt)
        tt:AddLine("Material barato", 1, 1, 1)
        tt:AddLine("Aqui aparece o que voce compra (materiais dos favoritos, OUTROS e MINHAS COMPRAS; fora "
          .. "material de NPC e o que voce mesmo fabrica ou desencanta) quando o menor preco de agora (da "
          .. "ultima hora, sem o seu anuncio) esta abaixo da media de 7 dias o bastante pra revender pela "
          .. "media com a sua margem (" .. FmtQty(DB.margin or 15) .. "%), ja tirando a taxa.", 0.8, 0.8, 0.8, true)
        tt:AddLine("Queda do mercado nao aparece: quando ja tem mais anuncio barato do que perto da media, "
          .. "a media e que esta atrasada.", 0.8, 0.8, 0.8, true)
        tt:AddLine("A media precisa de preco de pelo menos 2 dias: pesquise em dias diferentes.",
          0.8, 0.8, 0.8, true)
      end } }

  -- essencias: Greater <-> 3 Lesser
  local eRows = {}
  for _, e in ipairs(ESSENCES) do
    local l, ls, lt = Price(e[2])
    local g, gs, gt = Price(e[3])
    local lname, gname = NAMES[e[2]], NAMES[e[3]]
    local row = { name = e[1], icon = e[3], link = e[3], value = NO_PRICE, queries = { e[1] .. " Essence" },
      giroItem = e[3] }
    local how, profit, spike
    if l and g then
      local p1 = 3 * l * (1 - fee) - g   -- Greater -> 3 Lesser
      local p2 = g * (1 - fee) - 3 * l   -- 3 Lesser -> Greater
      local cost, buy
      if p1 >= p2 then how, profit, cost, buy = "Greater -> 3 Lesser", p1, g, e[3]
      else how, profit, cost, buy = "3 Lesser -> Greater", p2, 3 * l, e[2] end
      row.pct = Pct(profit, cost)
      row.sub, row.stale = how, ls or gs
      SetProfit(row, profit, row.pct)
      row.icon, row.link = buy, buy
      row.giroItem = (buy == e[3]) and e[2] or e[3] -- giro de quem voce vende
      row.queries[2] = Exact(NAMES[buy]) -- o que comprar fica na tela do leilao
      -- vende 1 Greater (comprou 3 Lesser) ou 3 Lesser (comprou 1 Greater)
      spike = SpikeOf(row.giroItem, (buy == e[2]) and 1 or 3, cost)
      if spike then row.warn = string.format("pico +%.0f%%", spike.pct) end
      row.line1 = string.format("  %s: %s%s  %s (%.0f%%)%s%s%s",
        e[1], Color(row.pct), how, Money(profit), row.pct, END, StaleTag(ls, gs),
        row.warn and ("  " .. MID .. row.warn .. END) or "")
      row.line2 = GRAY .. "      Greater " .. Money(g) .. "   |   3 Lesser " .. Money(3 * l) .. END
    else
      row.line1 = "  " .. e[1] .. ": " .. NO_PRICE
    end
    row.tip = function(tt)
      tt:AddLine("Essencia " .. e[1] .. "  (1 Greater = 3 Lesser)", 1, 1, 1)
      tt:AddDoubleLine(gname .. ":", g and (Money(g) .. AgeText(gt)) or NO_PRICE, 1, 1, 1, 1, 1, 1)
      tt:AddDoubleLine("3x " .. lname .. ":", l and (Money(3 * l) .. AgeText(lt)) or NO_PRICE, 1, 1, 1, 1, 1, 1)
      if row.pct then
        tt:AddDoubleLine(how .. " (taxa " .. (DB.fee or 0) .. "%):", ProfitText(profit, row.pct),
          1, 0.82, 0, 1, 1, 1)
      end
      if spike then SpikeTip(tt, (row.giroItem == e[3]) and gname or lname, spike) end
      AddSalesLine(tt, row.giroItem)
    end
    row.rate, row.giro = SalesRate(row.giroItem), SalesText(SalesRate(row.giroItem))
    eRows[#eRows + 1] = row
  end
  table.sort(eRows, BySortPct)
  S[#S + 1] = { key = "ess", title = "ESSENCIAS", note = "taxa " .. (DB.fee or 0) .. "%, melhores primeiro",
    valueLabel = "lucro", rows = eRows }

  -- tecido -> Bolt
  local bRows = {}
  for _, b in ipairs(BOLTS) do
    local c, cs, ct = Price(b[2])
    local bolt, bs, bt = Price(b[3])
    local cloth, boltName = NAMES[b[2]], NAMES[b[3]]
    local rate, hours = SalesRate(b[3])
    local row = { name = b[1] .. " -> Bolt", icon = b[3], link = b[3], value = NO_PRICE,
      giroItem = b[3], rate = rate, giro = SalesText(rate, hours), queries = { boltName, Exact(cloth) } }
    local profit
    if c and bolt then
      local cost = c * b[4]
      profit = bolt * (1 - fee) - cost
      row.pct = Pct(profit, cost)
      row.stale = cs or bs
      SetProfit(row, profit, row.pct)
      row.line1 = string.format("  %s: %sLucro %s (%.0f%%)%s%s",
        b[1], Color(row.pct), Money(profit), row.pct, END, StaleTag(cs, bs))
      row.line2 = GRAY .. "      " .. b[4] .. "x tecido " .. Money(cost) .. "  |  Bolt " .. Money(bolt)
        .. "  |  tecido ate " .. Money(MaxBuy(bolt * (1 - fee) / b[4])) .. END
    else
      row.line1 = "  " .. b[1] .. ": " .. NO_PRICE
    end
    row.tip = function(tt)
      tt:AddLine(boltName, 1, 1, 1)
      tt:AddDoubleLine(b[4] .. "x " .. cloth .. ":", c and (Money(c * b[4]) .. AgeText(ct)) or NO_PRICE,
        1, 1, 1, 1, 1, 1)
      tt:AddDoubleLine("Venda do Bolt:", bolt and (Money(bolt) .. AgeText(bt)) or NO_PRICE, 1, 0.82, 0, 1, 1, 1)
      if row.pct then
        tt:AddDoubleLine("Lucro (taxa " .. (DB.fee or 0) .. "%):", ProfitText(profit, row.pct), 1, 0.82, 0, 1, 1, 1)
        tt:AddDoubleLine("Compre " .. cloth .. " ate (margem " .. FmtQty(DB.margin or 15) .. "%):",
          Money(MaxBuy(bolt * (1 - fee) / b[4])), 1, 0.82, 0, 1, 1, 1)
      end
      AddSalesLine(tt, b[3])
    end
    bRows[#bRows + 1] = row
  end
  table.sort(bRows, BySortPct)
  S[#S + 1] = { key = "bolt", title = "TECIDOS -> BOLT", note = "melhores primeiro", valueLabel = "lucro",
    rows = bRows }

  -- comprar pra desencantar: itens com preco que valem mais desencantados
  local deRows = {}
  for i, d in ipairs(DisenchantDeals()) do
    if i > DEAL_ROWS then break end
    deRows[#deRows + 1] = DealRow(d)
  end
  S[#S + 1] = { key = "deal", title = "COMPRAR PRA DESENCANTAR",
    note = "itens do leilao que valem mais desencantados, melhores primeiro", valueLabel = "compre ate",
    rows = deRows, empty = {
      line1 = "  " .. GRAY .. "nenhum item visto no leilao vale mais desencantado agora" .. END,
      name = GRAY .. "nada vale desencantar agora" .. END, value = "",
      tip = function(tt)
        tt:AddLine("Comprar pra desencantar", 1, 1, 1)
        tt:AddLine("Aqui aparece o equipamento verde ou azul visto no leilao nas ultimas 24 h cujo "
          .. "preco esta abaixo do valor do desencanto com a sua margem (" .. FmtQty(DB.margin or 15)
          .. "%), ja tirando a taxa.", 0.8, 0.8, 0.8, true)
        tt:AddLine("O addon so conhece o preco do que voce ja viu: navegue pelas categorias de armadura e "
          .. "arma no leilao. Precisa tambem do preco dos pos e essencias (Pesquisar tudo).",
          0.8, 0.8, 0.8, true)
      end } }

  -- minhas compras: custo pago e venda minima
  local pRows = {}
  for id, p in pairs(DB.purchases or {}) do
    local name = p.n or NAMES[id] or tostring(id)
    local target = TargetSell(p.unit)
    local rate, hours = SalesRate(id)
    local row = { name = name, icon = id, link = id, sub = "pago " .. Money(p.unit) .. " x" .. p.qty,
      value = "min " .. Money(target), giroItem = id, rate = rate, giro = SalesText(rate, hours),
      queries = { Exact(name) } }
    row.line1 = string.format("  %s: comprado %s x%d  ->  venda minima %s", name, Money(p.unit), p.qty, Money(target))
    row.tip = function(tt)
      local ah, _, t = Price(id)
      tt:AddLine(name, 1, 1, 1)
      tt:AddDoubleLine("Comprado (media):", Money(p.unit) .. "  x" .. p.qty, 1, 1, 1, 1, 1, 1)
      tt:AddDoubleLine("Lucro acima de:", Money(ProfitFloor(p.unit)), 1, 1, 1, 1, 1, 1)
      tt:AddDoubleLine("Venda p/ margem " .. FmtQty(DB.margin or 15) .. "%:", Money(target), 1, 0.82, 0, 1, 1, 1)
      tt:AddDoubleLine("Leilao agora:", ah and (Money(ah) .. AgeText(t)) or NO_PRICE, 1, 1, 1, 1, 1, 1)
      MarketTip(tt, id)
      AddSalesLine(tt, id)
      tt:AddLine("margem " .. (DB.margin or 15) .. "%, taxa " .. (DB.fee or 0)
        .. "%  |  /ff vendi [item] apaga o registro", 0.6, 0.6, 0.6)
    end
    pRows[#pRows + 1] = row
  end
  table.sort(pRows, function(a, b) return a.name < b.name end)
  S[#S + 1] = { key = "buy", title = "MINHAS COMPRAS", valueLabel = "venda min.", rows = pRows, empty = {
    line1 = "  " .. GRAY .. "nenhuma (use /ff comprei [item] preco)" .. END,
    name = GRAY .. "nenhuma ainda" .. END, value = "",
    tip = function(tt)
      tt:AddLine("Minhas compras", 1, 1, 1)
      tt:AddLine("Material comprado no leilao e registrado sozinho, com o preco pago. "
        .. "Pra outros itens: /ff comprei [item] preco [qtd]", 0.8, 0.8, 0.8, true)
    end } }

  -- pos de desencanto
  local dRows = {}
  for _, id in ipairs(DUSTS) do
    dRows[#dRows + 1] = PriceRow(id, NAMES[id])
  end
  S[#S + 1] = { key = "dust", title = "POS (desencanto)", valueLabel = "preco", rows = dRows }

  -- itens favoritados sem receita conhecida (/ff fav): so o preco
  local wRows = {}
  for id, n in pairs(DB.watch) do
    local row = PriceRow(id, NameOf(id, type(n) == "string" and n or nil))
    row.watch = id
    wRows[#wRows + 1] = row
  end
  table.sort(wRows, function(a, b) return a.name < b.name end)
  S[#S + 1] = { key = "watch", title = "OUTROS (so preco de venda)", valueLabel = "preco", rows = wRows,
    hideEmpty = true }
  local items = Totals(nil).items -- o extrato uma vez so, pra todas as linhas
  for _, s in ipairs(S) do
    for _, row in ipairs(s.rows) do AddCostPct(row, items) end
  end
  return S
end

-- relatorio em texto (/ff chat)
function BuildReport()
  local L = {}
  for _, s in ipairs(BuildModel()) do
    if not (s.hideEmpty and #s.rows == 0) then
      if #L > 0 then L[#L + 1] = " " end
      L[#L + 1] = GOLD .. s.title .. END .. (s.note and (GRAY .. "  (" .. s.note .. ")" .. END) or "")
      if #s.rows == 0 and s.empty then L[#L + 1] = s.empty.line1 end
      for _, row in ipairs(s.rows) do
        L[#L + 1] = row.line1
        if row.line2 then L[#L + 1] = row.line2 end
      end
    end
  end
  L[#L + 1] = " "
  L[#L + 1] = GRAY .. "Verde = bom (10%+)  Amarelo = fraco  Vermelho = nao compensa" .. END
  return L
end

NS.FAV_SORTS = FAV_SORTS
NS.RecipeTipBody = RecipeTipBody
NS.BuildModel = BuildModel
NS.BuildReport = BuildReport
NS.RowProfitHour = RowProfitHour
