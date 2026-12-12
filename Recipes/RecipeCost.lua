-- FlipFacil: custo dos materiais (com conta em cadeia) e lucro das receitas
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local AllRecipes, Fee, ItemName, NameOf = NS.AllRecipes, NS.Fee, NS.ItemName, NS.NameOf
local NpcPrice, Pct, Price, PriceByName = NS.NpcPrice, NS.Pct, NS.Price, NS.PriceByName

-- Custo de 1 unidade de material: MatCost(m) = o mais barato entre leilao e
-- vendedor (NPC). Retorna preco, antigo, veio_do_npc, quando (preco do
-- leilao), npc_aproximado (preco do catalogo, nao de um vendedor que voce
-- abriu).
-- MatCost(m, top) = conta em cadeia, pra receita "top": se o material e
-- produto de outra receita que quem faz "top" pode fazer, e fazer sai mais
-- barato que comprar (ou nao tem preco pra comprar), vale o custo de fazer
-- (ex.: Bronze Bar pelo preco de fundir Copper Bar + Tin Bar, que por sua
-- vez podem sair do minerio). Ate 3 niveis. Retorna tambem, quando faz:
-- 6) a receita usada e 7) o preco de comprar (nil = sem preco).
-- A janela Upar usa so o MatCost(m): ela decide fazer x comprar sozinha,
-- com as quantidades.
-- ChainNames(r, names): poe em names os materiais dos materiais (o que a
-- conta em cadeia precisa pesquisar), sem material de NPC.
local MatCost, ChainNames

local CHAIN_DEPTH = 3
local NONE = {}
local makers, makersAt -- itemID -> receitas que fazem o item (refeito a cada 3s)
-- resultado por profissao e material, no mesmo frame e sem preco novo no meio
-- (memoH = ultima linha do historico: o SavePrice sempre poe uma nova)
local memo, memoAt, memoH = {}, nil, nil

local function Makers(id)
  local now = GetTime and GetTime() or 0
  if not makers or now - makersAt > 3 or now < makersAt then
    makers, makersAt = {}, now
    for _, r in ipairs(AllRecipes()) do
      if r.out and r.mats and #r.mats > 0 then
        local l = makers[r.out]
        if not l then l = {} makers[r.out] = l end
        l[#l + 1] = r
      end
    end
  end
  return makers[id] or NONE
end

-- quem faz uma receita da profissao "prof" pode fazer a receita r? Da mesma
-- profissao, criada a mao, ou de uma profissao que algum personagem seu tem
-- (o addon ja leu ela)
local function CanMake(r, prof)
  return r.src == "manual" or (prof ~= nil and r.prof == prof) or DB.profRead[r.prof] ~= nil
end

local function BuyCost(m)
  local ah, stale, t = Price(m.id)
  if not ah and m.n then ah, stale, t = PriceByName(m.n) end
  local npc, est = NpcPrice(m.id)
  if npc and (not ah or npc <= ah) then return npc, false, true, nil, est end
  return ah, stale, false, t
end

-- visiting = itens sendo calculados agora (receita que volta pra um deles
-- fica de fora: ex. transmutacao de ida e volta)
local function ChainCost(m, prof, depth, visiting)
  local p, stale, npc, t, est = BuyCost(m)
  if depth >= CHAIN_DEPTH or visiting[m.id] then return p, stale, npc, t, est end
  local best, bestR, bestStale, bestEst
  visiting[m.id] = true
  for _, r in ipairs(Makers(m.id)) do
    if CanMake(r, prof) then
      local c, anyStale, anyEst = 0, false, false
      for _, mm in ipairs(r.mats) do
        local u, s, _, _, e = ChainCost(mm, prof, depth + 1, visiting)
        if not u then c = nil break end
        c = c + u * mm.q
        if s then anyStale = true end
        if e then anyEst = true end
      end
      if c then
        c = c / ((r.made and r.made > 0) and r.made or 1)
        if not best or c < best then best, bestR, bestStale, bestEst = c, r, anyStale, anyEst end
      end
    end
  end
  visiting[m.id] = nil
  if best and (not p or best < p) then return best, bestStale, false, nil, bestEst, bestR, p end
  return p, stale, npc, t, est
end

function MatCost(m, top)
  if not top then return BuyCost(m) end
  local now = GetTime and GetTime() or 0
  local h = DB.history[#DB.history]
  if now ~= memoAt or h ~= memoH then memo, memoAt, memoH = {}, now, h end
  local prof = top.prof or "?"
  local pm = memo[prof]
  if not pm then pm = {} memo[prof] = pm end
  local hit = pm[m.id]
  if not hit then
    hit = { ChainCost(m, top.prof, 0, {}) }
    pm[m.id] = hit
  end
  return hit[1], hit[2], hit[3], hit[4], hit[5], hit[6], hit[7]
end

local function AddChain(r, prof, names, depth, seen)
  for _, m in ipairs(r.mats) do
    for _, sub in ipairs(Makers(m.id)) do
      if not seen[sub] and CanMake(sub, prof) then
        seen[sub] = true
        for _, mm in ipairs(sub.mats) do
          local n = ItemName(mm.id) or mm.n
          if n and not NpcPrice(mm.id) then names[#names + 1] = n end
        end
        if depth + 1 < CHAIN_DEPTH then AddChain(sub, prof, names, depth + 1, seen) end
      end
    end
  end
end

function ChainNames(r, names)
  if r.mats then AddChain(r, r.prof, names, 0, {}) end
  return names
end

-- preco de venda do produto no leilao: preco, antigo, quando
local function OutPrice(r)
  local p, stale, t = Price(r.out)
  if not p and r.n then p, stale, t = PriceByName(r.n) end
  return p, stale, t
end

-- lucro de comprar os materiais (ou fazer, quando sai mais barato: veja
-- MatCost), fazer e vender o produto no leilao.
-- Retorna pct, nil, lucro, custo, venda unitaria, antigo
-- ou nil + lista do que falta preco
local function RecipeProfit(r)
  local cost, missing, anyStale = 0, {}, false
  for _, m in ipairs(r.mats) do
    local p, stale = MatCost(m, r)
    if p then
      cost = cost + p * m.q
      if stale then anyStale = true end
    else
      missing[#missing + 1] = NameOf(m.id, m.n)
    end
  end
  local sell, sellStale = OutPrice(r)
  if not sell then missing[#missing + 1] = NameOf(r.out, r.n) end
  if #missing > 0 then return nil, missing end
  local profit = sell * r.made * (1 - Fee()) - cost
  return Pct(profit, cost), nil, profit, cost, sell, anyStale or sellStale
end

NS.MatCost = MatCost
NS.ChainNames = ChainNames
NS.OutPrice = OutPrice
NS.RecipeProfit = RecipeProfit
