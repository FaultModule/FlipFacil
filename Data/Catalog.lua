-- FlipFacil: monta o catalogo de receitas (Catalogo.lua) na primeira vez que alguem precisa
local ADDON_NAME, NS = ...
local PRESETS = NS.PRESETS

-- Catalogo, montado na primeira vez que alguem precisa:
--   byKey[chave] = receita. Chave = itemID do produto; outra receita do
--     mesmo produto (ex.: Transmute: Iron to Gold faz Gold Bar, que a
--     Mining tambem faz) usa -feitico
--   list = todas as receitas; bySpell[feitico] = receita
--   gatherList = itens de coleta (ervas, minerios, couros, peixes): nao tem
--     receita, so o preco; isGather[itemID] = true
--   vendor[itemID] = preco aproximado no NPC; names[itemID] = nome em ingles
local Catalog

local CAT
function Catalog()
  if CAT then return CAT end
  CAT = { byKey = {}, list = {}, bySpell = {}, gatherList = {}, isGather = {}, vendor = {}, names = {} }
  local function Add(r)
    CAT.list[#CAT.list + 1] = r
    CAT.byKey[r.key or r.out] = r
    if r.spell and not CAT.bySpell[r.spell] then CAT.bySpell[r.spell] = r end
  end
  local data = NS and NS.catalog
  if type(data) ~= "table" or type(data.recipes) ~= "string" then
    for _, p in ipairs(PRESETS) do
      local mats = {}
      for _, m in ipairs(p[5]) do mats[#mats + 1] = { id = m[1], n = m[2], q = m[3] } end
      Add({ prof = p[1], out = p[2], n = p[3], made = p[4], mats = mats, src = "padrao" })
    end
    return CAT
  end
  local names = data.names or {}
  CAT.names, CAT.vendor = names, data.vendor or {}
  -- "# Profissao" e depois uma receita por linha:
  -- produto quantos nivel feitico material*qtd ... [alt]
  local prof
  for line in data.recipes:gmatch("[^\r\n]+") do
    local p = line:match("^#%s*(.-)%s*$")
    if p then
      prof = p
    elseif prof then
      local out, made, skill, spell, rest = line:match("^(%d+) ([%d%.]+) (%d+) (%d+)(.*)$")
      out, spell = tonumber(out), tonumber(spell)
      if out then
        local mats = {}
        for id, q in rest:gmatch("(%d+)%*([%d%.]+)") do
          id = tonumber(id)
          mats[#mats + 1] = { id = id, q = tonumber(q), n = names[id] }
        end
        local r = { prof = prof, out = out, n = names[out], made = tonumber(made) or 1, mats = mats,
          skill = tonumber(skill), spell = spell > 0 and spell or nil, src = "padrao" }
        if rest:find("alt%s*$") and r.spell then r.key = -r.spell end
        if #mats > 0 and (r.key or not CAT.byKey[out]) then Add(r) end
      end
    end
  end
  for p, ids in pairs(data.gather or {}) do
    for id in ids:gmatch("%d+") do
      id = tonumber(id)
      CAT.gatherList[#CAT.gatherList + 1] = { prof = p, out = id, n = names[id], made = 1, mats = {},
        gather = true, src = "coleta" }
      CAT.isGather[id] = true
    end
  end
  return CAT
end

NS.Catalog = Catalog
