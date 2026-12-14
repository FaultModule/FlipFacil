-- FlipFacil: linhas do FlipFacil no tooltip dos itens
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local ESS_PAIR, Ago, Color, DisenchantValue = NS.ESS_PAIR, NS.Ago, NS.Color, NS.DisenchantValue
local Fee, FmtQty, GetRecipe, Market, Money = NS.Fee, NS.FmtQty, NS.GetRecipe, NS.Market, NS.Money
local NameOf, Price, RecipeProfit = NS.NameOf, NS.Price, NS.RecipeProfit
local RecipesUsing, SalesRate, SalesText = NS.RecipesUsing, NS.SalesRate, NS.SalesText
local LastSale, TargetSell = NS.LastSale, NS.TargetSell
local MaxBuy, ProfitFloor = NS.MaxBuy, NS.ProfitFloor
local RECENT_SALE = 86400 -- venda das ultimas 24 h aparece no tooltip

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
local function AddLines(tt, link)
  if not DB or not link then return end
  local id = tonumber(link:match("item:(%d+)"))
  if not id then return end

  local ah, ahStale, ahT = Price(id)
  local added = false
  local function Line(l, r, cr, cg, cb)
    -- cabecalho: deixa claro de qual addon vem as linhas
    if not added then tt:AddLine("|cff2ee6a6FlipFacil|r") added = true end
    if r then tt:AddDoubleLine(l, r, 0.2, 1, 0.6, cr or 1, cg or 1, cb or 1)
    else tt:AddLine(l, 0.2, 1, 0.6) end
  end

  if ah then
    local age = ahT and (" |cff8b949e(" .. Ago(ahT) .. ")|r") or (ahStale and " |cff8b949e(antigo)|r" or "")
    Line("Leilao (menor):", Money(ah) .. age)
  end
  -- media dos ultimos 7 dias (com 2 observacoes ou mais: com 1 e so o preco de agora)
  local mk = Market(id)
  if mk and mk.obs >= 2 then
    Line("Media 7 dias:", mk.text)
    if mk.flip then
      Line(string.format("ABAIXO DA MEDIA! Revendendo pela media: lucro ~%s (%.0f%%)",
        Money(mk.flip.profit), mk.flip.pct), nil)
      Line("Compre pra revender ate:", Money(mk.flip.upTo))
      if not mk.flip.book then Line("|cff8b949e(nao conferido: pesquise o item pra ver se nao e queda)|r", nil) end
    elseif mk.drop then
      Line("|cffe3b341Preco caiu: mais anuncio barato que perto da media (nao e barganha)|r", nil)
    end
  end
  local rate, hours = SalesRate(id)
  if rate then Line("Vende no leilao (estim.):", SalesText(rate, hours)) end

  -- vendeu ha pouco: antes de recomprar, lembra o preco que voce vendeu
  local sold, soldT = LastSale(id)
  if sold and soldT and time() - soldT < RECENT_SALE then
    Line("Voce vendeu " .. Ago(soldT) .. " por:", Money(sold) .. " cada")
  end

  local bought = DB.purchases[id]
  if bought then
    Line("Comprado (media):", Money(bought.unit) .. "  x" .. bought.qty)
    Line("Lucro acima de:", Money(ProfitFloor(bought.unit)))
    Line("Venda p/ margem " .. FmtQty(DB.margin or 15) .. "%:", Money(TargetSell(bought.unit)))
  end

  local de, missing, ilvl, deStale = DisenchantValue(link)
  if de then
    local limit = MaxBuy(de)
    Line("Desencanto ~ (nivel " .. ilvl .. "):", Money(de) .. (deStale and " |cff8b949e(antigo)|r" or ""))
    Line("Compre para desencantar ate:", Money(limit))
    if ah then
      if ah <= limit then
        Line("OPORTUNIDADE! Lucro ~ " .. Money(de - ah), nil)
      elseif ah > de * 1.3 then
        Line("Vale mais vender inteiro do que desencantar", nil)
      end
    end
  elseif missing then
    Line("Desencanto: pesquise no leilao:", nil)
    Line("  " .. table.concat(missing, ", "), nil)
  end

  local pair = ESS_PAIR[id]
  if pair and ah then
    local other = Price(pair.other)
    if other then
      if pair.kind == "lesser" then
        Line("3 destas:", Money(ah * 3) .. "  |  Greater: " .. Money(other))
      else
        Line("3 Lesser:", Money(other * 3) .. "  |  Esta: " .. Money(ah))
      end
    end
  end

  -- receitas favoritas: lucro de fazer este item...
  local fr = DB.favs[id] and GetRecipe(id)
  if fr then
    local pct, _, profit, cost = RecipeProfit(fr)
    if pct then
      Line("Custo pra fazer (" .. (fr.prof or "?") .. "):", Money(cost / fr.made) .. " cada")
      Line("Lucro fazendo e vendendo:", string.format("%s%s (%.0f%%)|r", Color(pct), Money(profit), pct))
    end
  end
  -- ...e de transformar este item (ex: minerio -> barra), por craft
  local uses = RecipesUsing(id, true)
  for i = 1, math.min(3, #uses) do
    local r = uses[i]
    local pct, _, profit = RecipeProfit(r)
    if pct then
      Line("-> " .. NameOf(r.out, r.n) .. ":", string.format("%s%s (%.0f%%)|r", Color(pct), Money(profit), pct))
    end
  end

  if added then tt:Show() end
end

local function OnTooltip(tt)
  if not tt or not tt.GetItem then return end
  local _, link = tt:GetItem()
  if link then AddLines(tt, link) end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnTooltip)
else
  GameTooltip:HookScript("OnTooltipSetItem", OnTooltip)
  if ItemRefTooltip then ItemRefTooltip:HookScript("OnTooltipSetItem", OnTooltip) end
end
