-- FlipFacil: Upar profissao: monta o plano (passos, compras e sobras) e o custo
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local LEVEL_NAMES, LEVEL_RECIPES, LEVEL_ROUTES = NS.LEVEL_NAMES, NS.LEVEL_RECIPES, NS.LEVEL_ROUTES
local VENDOR_ITEMS, Fee, ItemName, MatCost = NS.VENDOR_ITEMS, NS.Fee, NS.ItemName, NS.MatCost
local MyProfessions, NpcPrice, Price = NS.MyProfessions, NS.NpcPrice, NS.Price
local PriceByName = NS.PriceByName

local MAX_SKILL = 300
local function LS() return DB.ui.level end

-- a profissao no seu personagem (nil se nao tem): { name, rank, skillLine }
local function MyProf(name)
  for _, p in ipairs(MyProfessions()) do
    if p.name == name then return p end
  end
end

-- seu nivel na profissao: o do jogo agora ou o de quando o addon leu
local function CurrentSkill(name)
  local p = MyProf(name)
  if p and p.rank then return p.rank end
  local pr = DB.profRead[name]
  return pr and pr.skill
end

-- profissoes com rota: as suas primeiro, depois as outras
local function LevelProfs()
  local list, seen, rest = {}, {}, {}
  for _, p in ipairs(MyProfessions()) do
    if LEVEL_ROUTES[p.name] and not seen[p.name] then
      seen[p.name] = true
      list[#list + 1] = p.name
    end
  end
  for name in pairs(LEVEL_ROUTES) do
    if not seen[name] then rest[#rest + 1] = name end
  end
  table.sort(rest)
  for _, n in ipairs(rest) do list[#list + 1] = n end
  return list
end

-- receitas lidas da profissao, pelo nome da receita ou do item (minusculo)
local function RecipeIndex(prof)
  local idx = {}
  for _, r in pairs(DB.recipes) do
    if r.prof == prof then
      if r.rname then idx[r.rname:lower()] = r end
      local n = ItemName(r.out) or r.n
      if n and not idx[n:lower()] then idx[n:lower()] = r end
    end
  end
  for _, r in pairs(DB.spells) do
    if r.prof == prof and r.rname and not idx[r.rname:lower()] then idx[r.rname:lower()] = r end
  end
  return idx
end

-- receitas da tabela LEVEL_RECIPES no mesmo formato das lidas do jogo
-- (src = "rota"), pelo nome e pelo item que fazem
local builtin = {}
local function Builtin(prof)
  local b = builtin[prof]
  if b then return b end
  b = { byName = {}, byOut = {} }
  for name, d in pairs(LEVEL_RECIPES[prof] or {}) do
    local mats = {}
    for _, m in ipairs(d[3]) do mats[#mats + 1] = { id = m[1], q = m[2], n = LEVEL_NAMES[m[1]] } end
    local r = { prof = prof, rname = name, out = d[1], n = (d[1] and LEVEL_NAMES[d[1]]) or name,
      made = d[2], mats = mats, src = "rota" }
    b.byName[name:lower()] = r
    if r.out then b.byOut[r.out] = r end
  end
  builtin[prof] = b
  return b
end

-- receita da mesma profissao que faz o item (pra decidir fazer x comprar)
local function MakerOf(id, prof)
  local r = DB.recipes[id]
  if r and r.prof == prof then return r end
  return Builtin(prof).byOut[id]
end

local function IsVendorItem(id)
  return NpcPrice(id) ~= nil or VENDOR_ITEMS[id] ~= nil
end

-- preco no leilao pelo ID ou, se o jogo ainda nao carregou o item, pelo nome
local function AHPrice(id)
  local p = Price(id)
  if not p and LEVEL_NAMES[id] then p = PriceByName(LEVEL_NAMES[id]) end
  return p
end

-- custo de 1 unidade de material: comprar (leilao ou NPC) ou fazer, quando
-- e produto de outra receita da mesma profissao e sai mais barato.
-- Retorna preco, como ("leilao", "NPC" ou "fazer"), receita (se fazer)
local function UnitCost(m, prof, depth)
  local p, _, npc, _, est = MatCost(m)
  local r = depth < 3 and MakerOf(m.id, prof)
  if r then
    local c = 0
    for _, mm in ipairs(r.mats) do
      local u = UnitCost(mm, prof, depth + 1)
      if not u then c = nil break end
      c = c + u * mm.q
    end
    -- so faz quando ja sabe o preco do leilao e fazer sai mais barato: sem
    -- preco, compra (e pede pra pesquisar), senao vira cascata absurda
    -- (Rugged Leather <- 6 Thick Leather <- 36 Heavy Leather)
    if c and p and c / r.made < p then return c / r.made, "fazer", r end
  end
  -- "NPC ~": preco aproximado do catalogo (nenhum vendedor aberto ainda)
  if p then return p, npc and (est and "NPC ~" or "NPC") or "leilao" end
end

-- plano de "from" ate "to": passos, lista de compras e sobras.
-- inv = o que os passos ja fizeram e ainda nao foi usado
local function BuildPlan(prof, from, to)
  local plan = { steps = {}, buy = {}, left = {}, total = 0, missing = 0, npcMissing = 0, notRead = 0,
    leftValue = 0, builtin = 0 }
  local route = LEVEL_ROUTES[prof]
  if not route then return plan end
  local idx, inv, buy, missingIds = RecipeIndex(prof), {}, {}, {}
  local read = DB.profRead[prof]

  -- arranja qty do material pro passo: usa o que sobrou, faz ou compra
  local function Acquire(m, qty, step, depth)
    local have = inv[m.id] or 0
    local use = math.min(have, qty)
    if use > 0 then
      inv[m.id] = have - use
      step.reuse[#step.reuse + 1] = { m = m, q = use }
    end
    qty = qty - use
    if qty <= 0 then return end
    local p, how, r = UnitCost(m, prof, depth)
    if how == "fazer" then
      local n = math.ceil(qty / r.made)
      step.extra[#step.extra + 1] = { r = r, n = n }
      for _, mm in ipairs(r.mats) do Acquire(mm, mm.q * n, step, depth + 1) end
      local left = n * r.made - qty
      if left > 0 then inv[m.id] = (inv[m.id] or 0) + left end
      return
    end
    local b = buy[m.id]
    if not b then
      b = { id = m.id, n = m.n, q = 0, unit = p, how = how }
      buy[m.id] = b
    end
    b.q = b.q + qty
    if p then
      step.cost = step.cost + p * qty
    elseif VENDOR_ITEMS[m.id] then
      step.npcMissing = true -- de vendedor, preco ainda nao visto
      missingIds[m.id] = "npc"
    else
      step.missing = true
      missingIds[m.id] = "ah"
    end
  end

  for _, s in ipairs(route) do
    local lo, hi = math.max(s[1], from), math.min(s[2], to)
    if hi > lo then
      -- receita lida da janela da profissao; se nao tem, a da tabela do addon
      local r = idx[s[3]:lower()] or Builtin(prof).byName[s[3]:lower()]
      if r and r.src == "rota" then plan.builtin = plan.builtin + 1 end
      local step = { lo = lo, hi = hi, name = s[3], r = r, cost = 0, reuse = {}, extra = {},
        crafts = math.ceil(s[4] * (hi - lo) / (s[2] - s[1])) }
      if r then
        for _, m in ipairs(r.mats) do Acquire(m, m.q * step.crafts, step, 0) end
        if r.out then inv[r.out] = (inv[r.out] or 0) + step.crafts * r.made end
        plan.total = plan.total + step.cost
        -- o jogo disse que ela estava cinza no nivel em que o addon leu
        if r.diff == 3 and read and read.skill and read.skill >= lo and read.skill < hi then
          step.grey = true
        end
      else
        plan.notRead = plan.notRead + 1
      end
      plan.steps[#plan.steps + 1] = step
    end
  end

  for _, b in pairs(buy) do
    b.n = ItemName(b.id) or b.n
    plan.buy[#plan.buy + 1] = b
  end
  table.sort(plan.buy, function(a, b)
    local ca, cb = (a.unit or 0) * a.q, (b.unit or 0) * b.q
    if ca ~= cb then return ca > cb end
    return (a.n or "") < (b.n or "")
  end)
  for _, kind in pairs(missingIds) do
    if kind == "npc" then plan.npcMissing = plan.npcMissing + 1 else plan.missing = plan.missing + 1 end
  end
  -- sobras: o que os passos fizeram e nenhum outro passo usou
  for id, q in pairs(inv) do
    q = math.floor(q)
    if q > 0 then
      local p = AHPrice(id)
      local v = p and p * q * (1 - Fee())
      plan.left[#plan.left + 1] = { id = id, q = q, value = v }
      plan.leftValue = plan.leftValue + (v or 0)
    end
  end
  table.sort(plan.left, function(a, b) return (a.value or 0) > (b.value or 0) end)
  return plan
end

NS.MAX_SKILL = MAX_SKILL
NS.LS = LS
NS.MyProf = MyProf
NS.CurrentSkill = CurrentSkill
NS.LevelProfs = LevelProfs
NS.MakerOf = MakerOf
NS.IsVendorItem = IsVendorItem
NS.UnitCost = UnitCost
NS.BuildPlan = BuildPlan
