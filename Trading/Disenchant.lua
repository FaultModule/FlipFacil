-- FlipFacil: valor de desencanto de um item
local ADDON_NAME, NS = ...
local DE, ID, NAMES, Fee, GetIlvl, GetInfo = NS.DE, NS.ID, NS.NAMES, NS.Fee, NS.GetIlvl, NS.GetInfo
local Price = NS.Price

---------------------------------------------------------------------------
-- Desencanto
---------------------------------------------------------------------------
-- retorna valor medio (ja sem taxa) ou nil, lista de itens sem preco
local function DisenchantValue(link)
  local _, _, quality, ilvl, _, _, _, _, _, _, _, classID = GetInfo(link)
  if not quality or (classID ~= 2 and classID ~= 4) then return end
  if quality ~= 2 and quality ~= 3 then return end
  local detailed = GetIlvl and GetIlvl(link)
  ilvl = detailed or ilvl
  if not ilvl or ilvl < 5 then return end

  local row
  for _, r in ipairs(DE) do
    if ilvl >= r[1] and ilvl <= r[2] then row = r break end
  end
  if not row then row = DE[#DE] end

  local missing, anyStale = {}, false
  local function P(id)
    local p, stale = Price(id)
    if not p then missing[#missing + 1] = NAMES[id] or tostring(id) return 0 end
    if stale then anyStale = true end
    return p
  end

  local value
  if quality == 2 then
    local wd, we = 0.75, 0.20          -- armadura: mais po
    if classID == 2 then wd, we = 0.20, 0.75 end -- arma: mais essencia
    value = wd * row[4] * P(row[3]) + we * row[6] * P(row[5])
    if row[7] then value = value + 0.05 * P(row[7]) end
  else
    value = P(row[7] or ID.SGlim)
  end
  if #missing > 0 then return nil, missing, ilvl end
  return value * (1 - Fee()), nil, ilvl, anyStale
end

NS.DisenchantValue = DisenchantValue
