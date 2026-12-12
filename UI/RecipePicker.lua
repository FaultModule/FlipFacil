-- FlipFacil: janela Receitas: escolher favoritos de qualquer profissao
local ADDON_NAME, NS = ...
local State = NS.State
local DB
NS.OnDBReady(function(db) DB = db end)
local END, GRAY, ROW_H, AddSalesLine, Ago = NS.END, NS.GRAY, NS.ROW_H, NS.AddSalesLine, NS.Ago
local AllRecipes, Catalog, ChainNames, Color = NS.AllRecipes, NS.Catalog, NS.ChainNames, NS.Color
local FavKey, Fee, FillNames, FmtQty = NS.FavKey, NS.Fee, NS.FillNames, NS.FmtQty
local GetIcon, GetRecipe, ItemName = NS.GetIcon, NS.GetRecipe, NS.ItemName
local LinkToChat, Market, Money, NameOf = NS.LinkToChat, NS.Market, NS.Money, NS.NameOf
local NpcPrice, Price, RecipeProfit = NS.NpcPrice, NS.Price, NS.RecipeProfit
local RecipesUsing, RecipeTipBody, RefreshAll = NS.RecipesUsing, NS.RecipeTipBody, NS.RefreshAll
local SalesRate, SalesText, Say = NS.SalesRate, NS.SalesText, NS.Say
local StartScanList, Theme = NS.StartScanList, NS.Theme
local CoverNames, MyProfessions, ProfCounts = NS.CoverNames, NS.MyProfessions, NS.ProfCounts
local ProfRead, ReadProfession = NS.ProfRead, NS.ReadProfession
local TogglePicker, RefreshPicker

---------------------------------------------------------------------------
-- Janela de receitas: escolher os favoritos, de qualquer profissao
---------------------------------------------------------------------------

local picker -- a janela (criada na primeira vez que abre)
local ShowPicker

local pickerChild, pickerScroll, pickerSearch, profBtn, showBtn, sortBtn, pickerInfo
local listBtn, favAllBtn, profLabel
local pickerRows, profButtons = {}, {}
local lastPickerRows = {} -- linhas que estao na lista agora (pro "Pesquisar lista")
local pickerUses = {}     -- itemID -> em quantas receitas da lista e material
local SHOW_MODES = { "todas", "favoritas", "aprendidas" }
local SORT_MODES = { "%", "ouro", "giro", "nome" }
local PICK_W = 600
local PICK_POOL = 22 -- linhas criadas: so as que cabem na tela (rolar troca o conteudo)
local MAX_LIST_QUERIES = 200
local MAX_MARK_ALL = 300 -- "Marcar todas" de uma vez (uma profissao inteira cabe)
local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
-- filtros da janela (ficam salvos entre sessoes):
-- prof = profissao (nil = todas), show/sort = indice em SHOW_MODES/SORT_MODES
local function PS() return DB.ui.picker end

-- "Pesquisar lista": precos de tudo que esta na lista (produtos e materiais)
local function ScanPickerList()
  local names, recipes = {}, {}
  for _, row in ipairs(lastPickerRows) do
    local r = row.r
    FillNames(r)
    if not r.gather then recipes[#recipes + 1] = r end -- item de coleta nao tem lucro de receita
    names[#names + 1] = ItemName(r.out) or r.n
    for _, m in ipairs(r.mats) do
      -- material de NPC nao precisa de busca
      if not NpcPrice(m.id) then names[#names + 1] = ItemName(m.id) or m.n end
    end
    if not r.gather then ChainNames(r, names) end -- materiais dos materiais (conta em cadeia)
  end
  local queries = CoverNames(names)
  if #queries == 0 then return end
  if #queries > MAX_LIST_QUERIES then
    Say(string.format("a lista tem itens demais (%d buscas, o maximo e %d). Filtre por profissao "
      .. "ou use a busca antes.", #queries, MAX_LIST_QUERIES))
    return
  end
  StartScanList(queries, "lista", recipes)
end

-- marcado na lista: receita favorita, ou item de coleta (erva, minerio,
-- couro, peixe) com o preco acompanhado na secao OUTROS
local function IsPicked(r)
  if r.gather then return DB.watch[r.out] ~= nil end
  return DB.favs[FavKey(r)] ~= nil
end

local function SetPicked(r, on)
  if r.gather then
    DB.watch[r.out] = on and (r.n or ItemName(r.out) or true) or nil
  else
    DB.favs[FavKey(r)] = on or nil
  end
end

-- o que esta na lista (com o filtro e a busca) ja esta todo marcado?
local function AllListFav()
  if #lastPickerRows == 0 then return false end
  for _, row in ipairs(lastPickerRows) do
    if not IsPicked(row.r) then return false end
  end
  return true
end

-- "Marcar todas": favorita as receitas da lista e acompanha o preco dos
-- itens de coleta; se ja esta tudo marcado, "Desmarcar todas" desmarca
local function ToggleAllFavs()
  if #lastPickerRows == 0 then return end
  local unmark, nr, ng = AllListFav(), 0, 0
  -- com o catalogo a lista "todas" passa de mil: tudo favorito deixaria a
  -- janela e o Pesquisar favoritos pesados. Marca uma profissao por vez.
  if not unmark and #lastPickerRows > MAX_MARK_ALL then
    Say(string.format("a lista tem %d itens; o Marcar todas vai ate %d de uma vez (pra janela e a pesquisa "
      .. "nao ficarem pesadas). Filtre por profissao (Prof:) ou use a busca antes.", #lastPickerRows, MAX_MARK_ALL))
    return
  end
  for _, row in ipairs(lastPickerRows) do
    if IsPicked(row.r) == unmark then
      SetPicked(row.r, not unmark)
      if row.r.gather then ng = ng + 1 else nr = nr + 1 end
    end
  end
  local parts = {}
  if nr > 0 then parts[1] = nr .. (unmark and " receitas sairam dos favoritos" or " receitas favoritadas") end
  if ng > 0 then
    parts[#parts + 1] = ng .. (unmark and " itens de coleta sairam de OUTROS"
      or " itens de coleta com o preco acompanhado (secao OUTROS)")
  end
  Say(table.concat(parts, ", ") .. ".")
  GameTooltip:Hide()
  RefreshAll()
end

local function ProfList()
  local seen, list = {}, {}
  local function Add(p)
    if not seen[p] then seen[p] = true list[#list + 1] = p end
  end
  for _, r in ipairs(AllRecipes()) do Add(r.prof or "?") end
  for _, r in ipairs(Catalog().gatherList) do Add(r.prof) end
  table.sort(list)
  return list
end

local function PickerMatches(r, search)
  if PS().prof and (r.prof or "?") ~= PS().prof then return false end
  local mode = SHOW_MODES[PS().show or 1]
  if mode == "favoritas" and not IsPicked(r) then return false end
  if mode == "aprendidas" and not r.learned then return false end
  if search ~= "" then
    local hay = { NameOf(r.out, r.n), r.prof or "" }
    for _, m in ipairs(r.mats) do hay[#hay + 1] = NameOf(m.id, m.n) end
    if not table.concat(hay, " "):lower():find(search, 1, true) then return false end
  end
  return true
end

-- item de coleta: preco, giro e as receitas que usam ele (melhores primeiro)
local function GatherTipBody(r)
  local p, _, t = Price(r.out)
  GameTooltip:AddLine(NameOf(r.out, r.n), 1, 1, 1)
  GameTooltip:AddLine((r.prof or "?") .. " - item de coleta (nao tem receita): so o preco", 0.6, 0.6, 0.6)
  GameTooltip:AddDoubleLine("Leilao (menor):", p and (Money(p) .. (t and (GRAY .. " (" .. Ago(t) .. ")" .. END) or ""))
    or (GRAY .. "sem preco" .. END), 1, 1, 1, 1, 1, 1)
  local mk = Market(r.out)
  if mk and mk.obs >= 2 then GameTooltip:AddDoubleLine("Media 7 dias:", mk.text, 1, 1, 1, 1, 1, 1) end
  if p then
    GameTooltip:AddDoubleLine("Voce recebe (taxa " .. (DB.fee or 0) .. "%):", Money(p * (1 - Fee())),
      1, 0.82, 0, 1, 1, 1)
  end
  AddSalesLine(GameTooltip, r.out)
  local uses = {}
  for _, u in ipairs(RecipesUsing(r.out)) do
    local pct, _, profit = RecipeProfit(u)
    uses[#uses + 1] = { r = u, pct = pct, profit = profit, name = NameOf(u.out, u.n) }
  end
  if #uses == 0 then return end
  table.sort(uses, function(a, b)
    if a.pct and b.pct then return a.pct > b.pct end
    if a.pct or b.pct then return a.pct ~= nil end
    return a.name < b.name
  end)
  GameTooltip:AddLine("Material de " .. #uses .. " receitas (lucro de fazer):", 1, 0.82, 0)
  for i = 1, math.min(6, #uses) do
    local u = uses[i]
    GameTooltip:AddDoubleLine("  " .. u.name .. GRAY .. " [" .. (u.r.prof or "?") .. "]" .. END,
      u.pct and string.format("%s%s (%.0f%%)|r", Color(u.pct), Money(u.profit), u.pct)
      or (GRAY .. "sem preco" .. END), 1, 1, 1, 1, 1, 1)
  end
  if #uses > 6 then GameTooltip:AddLine("  ... e mais " .. (#uses - 6), 0.6, 0.6, 0.6) end
end

local function PickerTooltip(owner, r)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if r.gather then
    GatherTipBody(r)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(IsPicked(r) and "Clique: parar de acompanhar o preco"
      or "Clique: acompanhar o preco (secao OUTROS da janela)", 0.2, 1, 0.6)
  else
    RecipeTipBody(GameTooltip, r)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(IsPicked(r) and "Clique: tirar dos favoritos" or "Clique: favoritar", 0.2, 1, 0.6)
  end
  GameTooltip:AddLine("Shift+clique: link no chat", 0.2, 1, 0.6)
  GameTooltip:Show()
end

-- linha da lista (o RenderPickerRows posiciona e preenche)
local function CreatePickerRow(i)
  local b = CreateFrame("Button", nil, pickerChild)
  b:SetHeight(ROW_H)
  Theme.AddStripe(b)
  Theme.AddHover(b)
  b.star = b:CreateTexture(nil, "ARTWORK")
  b.star:SetSize(14, 14)
  b.star:SetPoint("LEFT", 2, 0)
  b.star:SetTexture(STAR)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(16, 16)
  b.icon:SetPoint("LEFT", 20, 0)
  -- x = distancia da esquerda; sem x, encosta na direita (rightOfs)
  local function Col(x, w, justify, rightOfs)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if x then fs:SetPoint("LEFT", x, 0) else fs:SetPoint("RIGHT", -(rightOfs or 4), 0) end
    fs:SetWidth(w)
    fs:SetJustifyH(justify)
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    return fs
  end
  b.name = Col(40, 190, "LEFT")
  b.mats = Col(236, 120, "LEFT")
  b.mats:SetTextColor(0.6, 0.6, 0.6)
  b.giro = Col(nil, 60, "RIGHT", 138)
  b.profit = Col(nil, 130, "RIGHT")
  b:SetScript("OnClick", function(self)
    local r = self.recipe
    if not r then return end
    if IsShiftKeyDown() then LinkToChat(r.out) return end
    SetPicked(r, not IsPicked(r))
    RefreshAll()
    if self:IsShown() and self.recipe then PickerTooltip(self, self.recipe) else GameTooltip:Hide() end
  end)
  b:SetScript("OnEnter", function(self) if self.recipe then PickerTooltip(self, self.recipe) end end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  pickerRows[i] = b
  return b
end

local function FillPickerRow(b, row)
  local r = row.r
  b.recipe = r
  local on = IsPicked(r)
  b.star:SetDesaturated(not on)
  b.star:SetAlpha(on and 1 or 0.3)
  b.icon:SetTexture((GetIcon and GetIcon(r.out)) or "Interface\\Icons\\INV_Misc_QuestionMark")
  b.giro:SetText(SalesText(row.rate, row.hours))
  if r.gather then
    b.name:SetText(row.name)
    b.name:SetTextColor(1, 1, 1)
    local n = pickerUses[r.out]
    b.mats:SetText(n and ("coleta: usado em " .. n) or "item de coleta")
    b.profit:SetText(row.price and (GRAY .. "preco " .. END .. Money(row.price)) or (GRAY .. "sem preco" .. END))
    return
  end
  b.name:SetText(row.name .. (r.made ~= 1 and (" x" .. FmtQty(r.made)) or ""))
  -- receita importada que nenhum personagem seu aprendeu: nome mais apagado
  if r.src == "jogo" and not r.learned then b.name:SetTextColor(0.7, 0.7, 0.7)
  else b.name:SetTextColor(1, 1, 1) end
  local mats = {}
  for _, m in ipairs(r.mats) do mats[#mats + 1] = FmtQty(m.q) .. " " .. NameOf(m.id, m.n) end
  b.mats:SetText(table.concat(mats, " + "))
  if row.pct then
    b.profit:SetText(string.format("%s%.0f%%|r  %s", Color(row.pct), row.pct, Money(row.profit)))
  else
    b.profit:SetText(GRAY .. "sem preco" .. END)
  end
end

local function ShowProfTip(self)
  local p = self.prof
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine(p.name .. (p.rank and ("  (" .. p.rank .. "/" .. (p.maxRank or "?") .. ")") or ""), 1, 0.82, 0)
  if self.read then
    GameTooltip:AddLine((self.count or 0) .. " receitas lidas", 1, 1, 1)
    GameTooltip:AddLine("Clique: mostrar so " .. p.name, 0.2, 1, 0.6)
    GameTooltip:AddLine("Botao direito: abrir de novo pra ler as novas", 0.2, 1, 0.6)
  else
    GameTooltip:AddLine("Ainda nao lida: clique pra abrir a profissao e o addon le todas as receitas "
      .. "dela (inclusive as que voce ainda nao aprendeu).", 1, 1, 1, true)
  end
  GameTooltip:AddLine("As outras profissoes ja estao na lista (catalogo do addon, base do Classic). Pra ler "
    .. "a versao do Forever de uma que voce nao tem, clique no link dela no chat de outro jogador.",
    0.6, 0.6, 0.6, true)
  GameTooltip:Show()
end

-- faixa "Suas profissoes": as lidas filtram a lista, as que faltam abrem pra ler
local function RefreshProfStrip()
  local counts, profs = ProfCounts(), MyProfessions()
  local prev = profLabel
  for i, p in ipairs(profs) do
    local b = profButtons[i]
    if not b then
      b = Theme.Button(picker, nil, 70, 20)
      b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      b:SetScript("OnClick", function(self, button)
        if button == "RightButton" or not self.read then
          ReadProfession(self.prof)
        else
          PS().prof = self.prof.name
          RefreshPicker(true)
        end
      end)
      b:SetScript("OnEnter", ShowProfTip)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      profButtons[i] = b
    end
    b.prof, b.read, b.count = p, ProfRead(p.name, counts), counts[p.name] or 0
    local visible = b.read and (p.name .. ": " .. b.count) or ("Ler " .. p.name)
    b:SetText(b.read and visible or ("|cff00ff00" .. visible .. "|r"))
    local fs = b.GetFontString and b:GetFontString()
    local w = fs and fs.GetStringWidth and fs:GetStringWidth()
    b:SetWidth(math.max(70, ((w and w > 0) and w or #visible * 6.5) + 24))
    b:ClearAllPoints()
    b:SetPoint("LEFT", prev, "RIGHT", 6, 0)
    b:Show()
    prev = b
  end
  for i = #profs + 1, #profButtons do profButtons[i]:Hide() end
  profLabel:SetText(#profs > 0 and "Suas profissoes:" or "")
end

-- So existem as linhas que cabem na tela (PICK_POOL): rolar a lista troca o
-- conteudo delas. Com o catalogo sao mais de mil receitas, e criar uma
-- linha pra cada deixaria a janela pesada.
local function RenderPickerRows()
  if not pickerScroll then return end
  local rows = lastPickerRows
  local first = math.max(0, math.floor((tonumber(pickerScroll:GetVerticalScroll()) or 0) / ROW_H))
  for j = 1, PICK_POOL do
    local b = pickerRows[j] or CreatePickerRow(j)
    local idx = first + j
    local row = rows[idx]
    if row then
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", 0, -(idx - 1) * ROW_H)
      b:SetPoint("RIGHT", pickerChild, "RIGHT", 0, 0)
      FillPickerRow(b, row)
      Theme.SetStripe(b, idx)
      b:Show()
      -- o mouse ficou parado em cima e a linha mudou: tooltip da nova
      if GameTooltip:IsOwned(b) then PickerTooltip(b, row.r) end
    else
      b:Hide()
      b.recipe = nil
    end
  end
end

-- reset = true: volta pro topo da lista (filtro ou busca mudou)
RefreshPicker = function(reset)
  if not picker or not picker:IsShown() or not DB then return end
  local search = (pickerSearch:GetText() or ""):lower()
  local rows, nRec, nGather = {}, 0, 0
  pickerUses = {}
  for _, r in ipairs(AllRecipes()) do
    FillNames(r)
    for _, m in ipairs(r.mats) do pickerUses[m.id] = (pickerUses[m.id] or 0) + 1 end
    if PickerMatches(r, search) then
      local pct, _, profit = RecipeProfit(r)
      local rate, hours = SalesRate(r.out)
      rows[#rows + 1] = { r = r, pct = pct, profit = profit, rate = rate, hours = hours,
        name = NameOf(r.out, r.n) }
      nRec = nRec + 1
    end
  end
  for _, r in ipairs(Catalog().gatherList) do
    if PickerMatches(r, search) then
      local rate, hours = SalesRate(r.out)
      rows[#rows + 1] = { r = r, price = (Price(r.out)), rate = rate, hours = hours, name = NameOf(r.out, r.n) }
      nGather = nGather + 1
    end
  end
  -- receitas por lucro %, lucro em ouro ou giro (sem dado no fim) ou por
  -- nome; item de coleta (so preco) vem depois das receitas, pelo preco
  local sortMode = SORT_MODES[PS().sort or 1]
  table.sort(rows, function(a, b)
    if sortMode ~= "nome" then
      local ka, kb
      if sortMode == "giro" then
        ka, kb = a.rate, b.rate
      else
        local ga, gb = a.r.gather == true, b.r.gather == true
        if ga ~= gb then return gb end
        if ga then ka, kb = a.price, b.price
        elseif sortMode == "ouro" then ka, kb = a.profit, b.profit
        else ka, kb = a.pct, b.pct end
      end
      if ka and kb and ka ~= kb then return ka > kb end
      if ka and not kb then return true end
      if kb and not ka then return false end
    end
    return a.name < b.name
  end)
  lastPickerRows = rows
  pickerChild:SetHeight(math.max(ROW_H, #rows * ROW_H))
  -- lista ficou menor que a rolagem (ex.: desmarcou em "Mostrar: favoritas"): sobe
  local maxTop = math.max(0, #rows * ROW_H - (tonumber(pickerScroll:GetHeight()) or 0))
  if reset then
    pickerScroll:SetVerticalScroll(0)
  elseif (tonumber(pickerScroll:GetVerticalScroll()) or 0) > maxTop then
    pickerScroll:SetVerticalScroll(maxTop)
  end
  RenderPickerRows()
  RefreshProfStrip()
  if State.ahOpen and not State.scan and #rows > 0 then listBtn:Enable() else listBtn:Disable() end
  favAllBtn:SetText((AllListFav() and "Desmarcar todas" or "Marcar todas") .. " (" .. #rows .. ")")
  if #rows > 0 then favAllBtn:Enable() else favAllBtn:Disable() end
  profBtn:SetText("Prof: " .. (PS().prof or "todas"))
  showBtn:SetText("Mostrar: " .. SHOW_MODES[PS().show or 1])
  sortBtn:SetText("Ordem: " .. SORT_MODES[PS().sort or 1])
  local nFav, nWatch = 0, 0
  for key in pairs(DB.favs) do
    if GetRecipe(key) then nFav = nFav + 1 end
  end
  for _ in pairs(DB.watch) do nWatch = nWatch + 1 end
  if #rows == 0 then
    pickerInfo:SetText(GRAY .. "Nada aqui com esse filtro ou busca." .. END)
  else
    local what = nRec > 0 and (nRec .. " receitas") or ""
    if nGather > 0 then what = what .. (nRec > 0 and " + " or "") .. nGather .. " itens de coleta" end
    pickerInfo:SetText(GRAY .. what
      .. "  |  " .. nFav .. " favoritas" .. (nWatch > 0 and (", " .. nWatch .. " so preco") or "")
      .. "  |  clique: marcar   Shift+clique: link" .. END)
  end
end

local function CreatePicker()
  if picker then return end
  local f = Theme.CreateWindow({ name = "FlipFacilRecipesFrame", width = PICK_W, height = 490,
    title = "Receitas favoritas", escClose = true })
  picker = f
  f:Hide()
  f:SetPoint("CENTER")

  local okS, sb = pcall(CreateFrame, "EditBox", "FlipFacilRecipesSearch", f, "SearchBoxTemplate")
  if not okS then sb = CreateFrame("EditBox", "FlipFacilRecipesSearch", f, "InputBoxTemplate") end
  pickerSearch = sb
  sb:SetSize(170, 20)
  sb:SetPoint("TOPLEFT", 20, -38)
  sb:SetAutoFocus(false)
  sb:HookScript("OnTextChanged", function() RefreshPicker(true) end)

  -- botoes de filtro: clique esquerdo avanca, direito volta
  local function CycleButton(w, anchor, gap, onCycle, tipText)
    local btn = Theme.Button(f, nil, w)
    btn:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:SetScript("OnClick", function(_, button)
      onCycle(button == "RightButton" and -1 or 1)
      RefreshPicker(true)
    end)
    btn:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(tipText, 1, 1, 1)
      GameTooltip:AddLine("Clique: proximo  |  Botao direito: anterior", 0.2, 1, 0.6)
      GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return btn
  end
  local function Step(i, dir, n) return (i - 1 + dir) % n + 1 end

  profBtn = CycleButton(150, sb, 10, function(dir)
    local list, idx = ProfList(), 0
    for i, p in ipairs(list) do if p == PS().prof then idx = i end end
    idx = (idx + dir) % (#list + 1)
    PS().prof = list[idx] -- list[0] = nil = todas
  end, "Filtrar por profissao")
  showBtn = CycleButton(130, profBtn, 4, function(dir)
    PS().show = Step(PS().show or 1, dir, #SHOW_MODES)
  end, "Todas, so as favoritas ou so as que algum personagem seu aprendeu")
  sortBtn = CycleButton(100, showBtn, 4, function(dir)
    PS().sort = Step(PS().sort or 1, dir, #SORT_MODES)
  end, "Ordenar por lucro em %, lucro em ouro, giro (vendas/h) ou nome")

  -- contagem e dica, numa linha so acima da lista
  pickerInfo = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  pickerInfo:SetPoint("TOPLEFT", 16, -66)
  pickerInfo:SetPoint("RIGHT", f, "RIGHT", -14, 0)
  pickerInfo:SetJustifyH("LEFT")
  if pickerInfo.SetWordWrap then pickerInfo:SetWordWrap(false) end

  local scroll = CreateFrame("ScrollFrame", "FlipFacilRecipesScroll", f, "UIPanelScrollFrameTemplate")
  pickerScroll = scroll
  scroll:SetPoint("TOPLEFT", 12, -82)
  scroll:SetPoint("BOTTOMRIGHT", -30, 66)
  Theme.AddInset(f, scroll)
  pickerChild = CreateFrame("Frame", nil, scroll)
  pickerChild:SetSize(PICK_W - 42, ROW_H)
  scroll:SetScrollChild(pickerChild)
  -- rolar (roda do mouse ou barra) troca o conteudo das linhas
  scroll:HookScript("OnVerticalScroll", RenderPickerRows)
  local bar = scroll.ScrollBar
  if type(bar) ~= "table" then bar = _G["FlipFacilRecipesScrollScrollBar"] end
  if type(bar) == "table" and bar.HookScript then bar:HookScript("OnValueChanged", RenderPickerRows) end

  -- faixa "Suas profissoes" (botoes criados no RefreshProfStrip)
  profLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  profLabel:SetPoint("BOTTOMLEFT", 14, 44)

  -- pesquisa no leilao os precos de tudo que esta na lista
  listBtn = Theme.Button(f, "Pesquisar lista", 130, nil, true)
  listBtn:SetPoint("BOTTOMRIGHT", -14, 9)
  listBtn:SetScript("OnClick", function() ScanPickerList() end)
  listBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Pesquisar lista", 1, 0.82, 0)
    GameTooltip:AddLine("Pesquisa no leilao o preco de tudo que esta na lista (produtos e materiais), "
      .. "pra ver quais receitas dao lucro. Filtre antes (ex.: Prof: Cooking).", 1, 1, 1, true)
    if not State.ahOpen then GameTooltip:AddLine("Abra o leilao primeiro.", 1, 0.25, 0.25) end
    GameTooltip:Show()
  end)
  listBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- marca/desmarca de uma vez tudo que esta na lista
  favAllBtn = Theme.Button(f, nil, 170)
  favAllBtn:SetPoint("BOTTOMLEFT", 14, 9)
  favAllBtn:SetScript("OnClick", ToggleAllFavs)
  favAllBtn:SetScript("OnEnter", function(self)
    local unmark = AllListFav()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(unmark and "Desmarcar todas" or "Marcar todas", 1, 0.82, 0)
    GameTooltip:AddLine(unmark
      and ("Desmarca os " .. #lastPickerRows .. " itens da lista.")
      or ("Marca os " .. #lastPickerRows .. " itens da lista: receita vira favorita, item de coleta "
        .. "(erva, minerio, couro, peixe) tem o preco acompanhado em OUTROS."), 1, 1, 1, true)
    GameTooltip:AddLine("Vale so pro que esta na lista: use a busca e os filtros antes "
      .. "(ex.: Prof: Cooking, ou Mostrar: favoritas + Desmarcar todas pra limpar tudo).",
      0.8, 0.8, 0.8, true)
    if not unmark and #lastPickerRows > MAX_MARK_ALL then
      GameTooltip:AddLine("Lista grande demais: marca ate " .. MAX_MARK_ALL .. " de uma vez. Filtre por "
        .. "profissao (Prof:) ou use a busca.", 1, 0.25, 0.25, true)
    elseif not unmark and #lastPickerRows > 50 then
      GameTooltip:AddLine("Muitos favoritos deixam o Pesquisar favoritos mais demorado.", 1, 1, 0, true)
    end
    GameTooltip:Show()
  end)
  favAllBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  f:SetScript("OnShow", function()
    -- filtro salvo de uma profissao que nao existe mais: volta pra todas
    local saved, found = PS().prof, false
    for _, p in ipairs(ProfList()) do if p == saved then found = true end end
    if saved and not found then PS().prof = nil end
    RefreshPicker(true)
  end)
end

function ShowPicker()
  CreatePicker()
  picker:Show()
end

TogglePicker = function()
  CreatePicker()
  if picker:IsShown() then picker:Hide() else picker:Show() end
end

local function IsPickerShown()
  return picker ~= nil and picker:IsShown()
end

NS.TogglePicker = TogglePicker
NS.IsPickerShown = IsPickerShown
NS.RefreshPicker = RefreshPicker
NS.ShowPicker = ShowPicker
