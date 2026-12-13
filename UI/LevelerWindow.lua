-- FlipFacil: janela Upar profissao
local ADDON_NAME, NS = ...
local State = NS.State
local DB
NS.OnDBReady(function(db) DB = db end)
local END, GRAY, LEVEL_NAMES, LEVEL_ROUTES = NS.END, NS.GRAY, NS.LEVEL_NAMES, NS.LEVEL_ROUTES
local LS, MAX_SKILL, ROW_H, VENDOR_ITEMS = NS.LS, NS.MAX_SKILL, NS.ROW_H, NS.VENDOR_ITEMS
local BuildPlan, CoverNames, CurrentSkill = NS.BuildPlan, NS.CoverNames, NS.CurrentSkill
local FmtQty, GetIcon, IsVendorItem = NS.FmtQty, NS.GetIcon, NS.IsVendorItem
local LevelProfs, LinkToChat, MakerOf, Money = NS.LevelProfs, NS.LinkToChat, NS.MakerOf, NS.Money
local MyProf, NameOf, ReadProfession, Say = NS.MyProf, NS.NameOf, NS.ReadProfession, NS.Say
local StartScanList, UnitCost = NS.StartScanList, NS.UnitCost
local Theme = NS.Theme
local ToggleLeveler, RefreshLeveler

local LEV_W = 560
local ICON_Q = "Interface\\Icons\\INV_Misc_QuestionMark"
local NO_PRICE = GRAY .. "sem preco" .. END
local lev, levChild, levProfBtn, levFrom, levTo, levInfo, levLeft, levScanBtn, levReadBtn
local levRows, levHeads = {}, {}
local lastPlan -- ultimo plano calculado (o botao Pesquisar materiais usa)

local function MatNames(r, list)
  for _, m in ipairs(r.mats) do
    if not IsVendorItem(m.id) then list[#list + 1] = NameOf(m.id, m.n) end
  end
end

-- icone da receita: o do item; encantamento (sem item) usa o do feitico
local function RecipeTex(r)
  if not r then return ICON_Q end
  if r.out then return (GetIcon and GetIcon(r.out)) or ICON_Q end
  local t
  if r.spell then
    t = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(r.spell)
    if not t and GetSpellTexture then t = GetSpellTexture(r.spell) end
  end
  return t or "Interface\\Icons\\Trade_Engraving"
end

-- custo em texto: "1g 20s", com "+ sem preco" / "+ vendedor" quando falta
local function CostText(cost, missing, npcMissing)
  if not missing and not npcMissing then return Money(cost) end
  local t = cost > 0 and Money(cost) or ""
  if missing then t = t .. (t ~= "" and " + " or "") .. NO_PRICE end
  if npcMissing then t = t .. (t ~= "" and " + " or "") .. "|cffffff00vendedor|r" end
  return t
end

-- linha de um passo da rota
local function StepRow(s, prof)
  local r = s.r
  local row = { range = s.lo .. "-" .. s.hi, tex = RecipeTex(r), link = r and r.out }
  local name = s.name .. GRAY .. "  x" .. s.crafts .. END
  if s.grey then name = name .. "  |cffff4040(cinza pra voce)|r" end
  if r and r.src == "jogo" and not r.learned then name = name .. GRAY .. "  (aprender)" .. END end
  row.name = name
  row.value = "|cffff4040receita nao lida|r" -- trocado pelo custo abaixo se a receita foi lida
  local q = {}
  if r then
    MatNames(r, q)
    for _, e in ipairs(s.extra) do MatNames(e.r, q) end
  end
  row.queries = CoverNames(q)
  local costText = CostText(s.cost, s.missing, s.npcMissing)
  if r then row.value = costText end
  row.tip = function(tt)
    tt:AddLine(s.name, 1, 1, 1)
    tt:AddLine(string.format("Nivel %d ate %d: ", s.lo, s.hi)
      .. (s.crafts == 1 and "fazer 1 vez" or ("fazer umas " .. s.crafts .. " vezes")), 0.8, 0.8, 0.8)
    if not r then
      tt:AddLine("O addon ainda nao leu esta receita. Abra a janela de " .. prof
        .. " uma vez (botao Ler embaixo) pra ele ler os materiais.", 1, 0.25, 0.25, true)
      return
    end
    for _, m in ipairs(r.mats) do
      local p, how = UnitCost(m, prof, 0)
      tt:AddDoubleLine(FmtQty(m.q * s.crafts) .. "x " .. NameOf(m.id, m.n),
        p and (Money(p) .. " cada" .. GRAY .. " (" .. how .. ")" .. END)
        or (VENDOR_ITEMS[m.id] and "|cffffff00vendedor|r" or NO_PRICE), 1, 1, 1, 1, 1, 1)
    end
    for _, u in ipairs(s.reuse) do
      tt:AddLine("  " .. FmtQty(u.q) .. "x " .. NameOf(u.m.id, u.m.n) .. " ja feitos num passo anterior",
        0.2, 1, 0.6)
    end
    for _, e in ipairs(s.extra) do
      tt:AddLine("  faz tambem " .. e.n .. "x " .. NameOf(e.r.out, e.r.n)
        .. " (mais barato que comprar)", 0.2, 1, 0.6)
    end
    tt:AddDoubleLine("Custo deste passo:", costText, 1, 0.82, 0, 1, 1, 1)
    if s.grey then
      tt:AddLine("O jogo mostrou esta receita cinza (nao da ponto) no seu nivel.", 1, 0.25, 0.25, true)
    end
    if r.src == "jogo" and not r.learned then
      tt:AddLine("Voce ainda nao aprendeu esta receita (treinador ou receita).", 0.6, 0.6, 0.6, true)
    end
    if r.src == "rota" then
      tt:AddLine("Materiais da tabela do addon (a profissao nao foi lida neste jogo).", 0.6, 0.6, 0.6, true)
    end
    tt:AddLine(" ")
    tt:AddLine(State.ahOpen and "Clique: pesquisar os materiais deste passo no leilao"
      or "Clique: pesquisar os materiais (com o leilao aberto)", 0.2, 1, 0.6)
    if r.out then tt:AddLine("Shift+clique: link no chat", 0.2, 1, 0.6) end
  end
  return row
end

-- linha da lista de compras: "Copper Bar  -  50 un" ... custo das 50
local function BuyRow(b)
  local name = NameOf(b.id, b.n)
  local q = math.ceil(b.q)
  local npc = IsVendorItem(b.id)
  local row = { tex = (GetIcon and GetIcon(b.id)) or ICON_Q, link = b.id,
    name = name .. GRAY .. "  -  " .. END .. q .. " un",
    value = b.unit and Money(b.unit * q) or (npc and "|cffffff00vendedor|r" or NO_PRICE) }
  if not npc then row.queries = { '"' .. name .. '"' } end
  row.tip = function(tt)
    tt:AddLine(name, 1, 1, 1)
    tt:AddDoubleLine("Quantidade (media):", q .. " un", 1, 1, 1, 1, 1, 1)
    tt:AddDoubleLine("Preco unitario:", b.unit and (Money(b.unit) .. GRAY .. " (" .. b.how .. ")" .. END)
      or NO_PRICE, 1, 1, 1, 1, 1, 1)
    if b.unit then tt:AddDoubleLine("Total:", Money(b.unit * q), 1, 0.82, 0, 1, 1, 1) end
    if npc and not b.unit then
      tt:AddLine("Vendido por NPC (nao aparece no leilao). Abra um vendedor que venda isso uma vez "
        .. "e o addon guarda o preco.", 1, 1, 0, true)
    elseif b.how == "NPC ~" then
      tt:AddLine("Preco aproximado do catalogo do addon. Abra um vendedor que venda isso uma vez "
        .. "e fica o preco certo.", 0.6, 0.6, 0.6, true)
    end
    tt:AddLine(" ")
    if row.queries then tt:AddLine("Clique: ver no leilao", 0.2, 1, 0.6) end
    tt:AddLine("Shift+clique: link no chat", 0.2, 1, 0.6)
  end
  return row
end

-- linha das sobras (o que da pra vender no fim)
local function LeftRow(l)
  local name = NameOf(l.id, LEVEL_NAMES[l.id])
  local row = { tex = (GetIcon and GetIcon(l.id)) or ICON_Q, link = l.id,
    name = name .. GRAY .. "  x" .. l.q .. END,
    value = l.value and ("~" .. Money(l.value)) or NO_PRICE, queries = { '"' .. name .. '"' } }
  row.tip = function(tt)
    tt:AddLine(name, 1, 1, 1)
    tt:AddLine("Sobra no fim da rota: da pra vender pra recuperar parte do custo.", 0.8, 0.8, 0.8, true)
    tt:AddDoubleLine("Vale no leilao (menos a taxa):", l.value and Money(l.value) or NO_PRICE,
      1, 0.82, 0, 1, 1, 1)
  end
  return row
end

local function LevRowClick(self)
  local row = self.row
  if not row then return end
  if IsShiftKeyDown() and row.link then LinkToChat(row.link) return end
  if row.queries and #row.queries > 0 then StartScanList(row.queries, "linha") end
end

local function LevRowTip(self)
  local row = self.row
  if not row or not row.tip then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  row.tip(GameTooltip)
  GameTooltip:Show()
end

local function LevRow(i)
  if levRows[i] then return levRows[i] end
  local b = CreateFrame("Button", nil, levChild)
  b:SetHeight(ROW_H)
  Theme.AddStripe(b)
  Theme.AddHover(b)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(16, 16)
  b.icon:SetPoint("LEFT", 4, 0)
  local function Col(x, w, justify)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if x then fs:SetPoint("LEFT", x, 0) else fs:SetPoint("RIGHT", -4, 0) end
    fs:SetWidth(w)
    fs:SetJustifyH(justify)
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    return fs
  end
  b.range = Col(24, 54, "LEFT")
  b.range:SetTextColor(0.6, 0.6, 0.6)
  b.name = Col(80, LEV_W - 42 - 80 - 150 - 8, "LEFT")
  b.value = Col(nil, 150, "RIGHT")
  b:SetScript("OnClick", LevRowClick)
  b:SetScript("OnEnter", LevRowTip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  levRows[i] = b
  return b
end

local function LevHead(i)
  if not levHeads[i] then levHeads[i] = Theme.SectionHeader(levChild, 20) end
  return levHeads[i]
end

local function LevPlace(f, y)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", levChild, "TOPLEFT", 0, -y)
  f:SetPoint("RIGHT", levChild, "RIGHT", 0, 0)
  f:Show()
end

-- secoes { title, right, rows } na lista com rolagem
local function LevRender(sections)
  local y, nr, nh = 0, 0, 0
  for _, s in ipairs(sections) do
    nh = nh + 1
    local h = LevHead(nh)
    h.title:SetText(s.title)
    h.right:SetText(s.right or "")
    LevPlace(h, y)
    y = y + 20
    for k, row in ipairs(s.rows) do
      nr = nr + 1
      local b = LevRow(nr)
      b.row = row
      Theme.SetStripe(b, k)
      if row.tex then b.icon:SetTexture(row.tex) b.icon:Show() else b.icon:Hide() end
      b.range:SetText(row.range or "")
      b.name:SetText(row.name or "")
      b.value:SetText(row.value or "")
      LevPlace(b, y)
      y = y + ROW_H
    end
    y = y + 6
  end
  for i = nr + 1, #levRows do levRows[i]:Hide() levRows[i].row = nil end
  for i = nh + 1, #levHeads do levHeads[i]:Hide() end
  levChild:SetHeight(math.max(10, y))
end

-- profissao escolhida (a salva, ou a primeira com rota)
local function LevProf()
  local prof = LS().prof
  if not (prof and LEVEL_ROUTES[prof]) then
    prof = LevelProfs()[1]
    LS().prof, LS().from = prof, nil
  end
  return prof
end

RefreshLeveler = function()
  if not lev or not lev:IsShown() or not DB then return end
  local prof = LevProf()
  local from = LS().from or CurrentSkill(prof) or 1
  local to = LS().to or MAX_SKILL
  levProfBtn:SetText("Prof: " .. prof)
  if not levFrom:HasFocus() then levFrom:SetText(tostring(from)) end
  if not levTo:HasFocus() then levTo:SetText(tostring(to)) end

  local plan = BuildPlan(prof, from, to)
  lastPlan = plan
  plan.prof, plan.from, plan.to = prof, from, to
  local steps = {}
  for _, s in ipairs(plan.steps) do steps[#steps + 1] = StepRow(s, prof) end
  if #steps == 0 then
    steps[1] = { name = GRAY .. "nada pra upar entre esses niveis" .. END }
  end
  -- primeiro o que comprar (o que mais importa), depois a rota e as sobras
  local sections = {}
  if #plan.buy > 0 then
    local rows = {}
    for _, b in ipairs(plan.buy) do rows[#rows + 1] = BuyRow(b) end
    sections[1] = { title = "MATERIAIS  (quantidade media)", right = CostText(plan.total,
      plan.missing > 0, plan.npcMissing > 0), rows = rows }
  end
  sections[#sections + 1] = { title = string.format("ROTA  %d -> %d", from, to),
    right = GRAY .. "custo" .. END, rows = steps }
  if #plan.left > 0 then
    local rows = {}
    for _, l in ipairs(plan.left) do rows[#rows + 1] = LeftRow(l) end
    sections[#sections + 1] = { title = "SOBRAS (da pra vender)", right = "~" .. Money(plan.leftValue),
      rows = rows }
  end
  LevRender(sections)

  local parts = { "Custo: |cffffd100" .. Money(plan.total) .. "|r" }
  if plan.missing > 0 then parts[#parts + 1] = "|cffff4040" .. plan.missing .. " sem preco|r" end
  if plan.npcMissing > 0 then parts[#parts + 1] = "|cffffff00" .. plan.npcMissing .. " de vendedor|r" end
  if plan.notRead > 0 then parts[#parts + 1] = "|cffff4040" .. plan.notRead .. " receitas nao lidas|r" end
  levInfo:SetText(table.concat(parts, "  |  "))
  levLeft:SetText(plan.leftValue > 0 and ("Sobras: ~" .. Money(plan.leftValue)
    .. GRAY .. "  (o que sobra no fim e da pra vender no leilao)" .. END) or "")
  if State.ahOpen and not State.scan and #plan.steps > 0 then levScanBtn:Enable() else levScanBtn:Disable() end
  if plan.notRead > 0 and MyProf(prof) then
    levReadBtn:SetText("Ler " .. prof)
    levReadBtn:Show()
  else
    levReadBtn:Hide()
  end
end

-- "Pesquisar materiais": precos de tudo que a rota usa, dos produtos (pras
-- sobras) e dos materiais que a profissao pode fazer (fazer x comprar)
local function ScanPlan()
  local plan = lastPlan
  if not plan or #plan.steps == 0 then return end
  local names, seen = {}, {}
  local function addRecipe(r, depth)
    if seen[r] then return end
    seen[r] = true
    if r.out then names[#names + 1] = NameOf(r.out, r.n) end
    for _, m in ipairs(r.mats) do
      if not IsVendorItem(m.id) then names[#names + 1] = NameOf(m.id, m.n) end
      local sub = depth < 2 and MakerOf(m.id, r.prof)
      if sub then addRecipe(sub, depth + 1) end
    end
  end
  for _, s in ipairs(plan.steps) do
    if s.r then addRecipe(s.r, 0) end
  end
  local queries = CoverNames(names)
  if #queries == 0 then return end
  local prof, from, to = plan.prof, plan.from, plan.to
  StartScanList(queries, "secao", nil, { key = "upar", title = "UPAR " .. prof:upper(), done = function()
    local p = BuildPlan(prof, from, to) -- de novo, com os precos novos
    local extra = ""
    if p.missing > 0 then extra = extra .. ", " .. p.missing .. " sem preco no leilao" end
    if p.npcMissing > 0 then extra = extra .. ", " .. p.npcMissing .. " de vendedor sem preco" end
    Say(string.format("%s %d-%d: custo pra upar ~%s em %d materiais%s. Sobras valem ~%s.", prof,
      from, to, Money(p.total), #p.buy, extra, Money(p.leftValue)))
  end })
end

-- caixinha de numero (nivel atual / ate)
local function LevelBox(name, anchor, gap, key, tipText)
  local eb = CreateFrame("EditBox", name, lev, "InputBoxTemplate")
  eb:SetSize(36, 20)
  eb:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
  eb:SetAutoFocus(false)
  eb:SetMaxLetters(3)
  eb:SetJustifyH("CENTER")
  eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  eb:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
  eb:SetScript("OnEditFocusLost", function(self)
    local v = tonumber(self:GetText() or "")
    if v then LS()[key] = math.max(1, math.min(MAX_SKILL, math.floor(v))) end
    RefreshLeveler()
  end)
  eb:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(tipText, 1, 1, 1)
    GameTooltip:AddLine("Digite e aperte Enter", 0.2, 1, 0.6)
    GameTooltip:Show()
  end)
  eb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return eb
end

local function LevLabel(text, anchor, gap)
  local fs = lev:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  fs:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
  fs:SetText(text)
  return fs
end

local function CreateLeveler()
  if lev then return end
  local f = Theme.CreateWindow({ name = "FlipFacilLevelFrame", width = LEV_W, height = 500,
    title = "Upar profissao", escClose = true })
  lev = f
  f:Hide()
  f:SetPoint("CENTER")
  local close = f.close
  local note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  note:SetPoint("RIGHT", close, "LEFT", -6, 0)
  note:SetText(GRAY .. "rota dos guias de Classic; vezes = estimativa" .. END)

  -- profissao: clique avanca, botao direito volta
  levProfBtn = Theme.Button(f, nil, 170)
  levProfBtn:SetPoint("TOPLEFT", 14, -38)
  levProfBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  levProfBtn:SetScript("OnClick", function(_, button)
    local list, idx = LevelProfs(), 1
    for i, p in ipairs(list) do if p == LevProf() then idx = i end end
    idx = (idx - 1 + (button == "RightButton" and -1 or 1)) % #list + 1
    LS().prof, LS().from = list[idx], nil -- nivel volta pro seu nessa profissao
    RefreshLeveler()
  end)
  levProfBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Profissao", 1, 0.82, 0)
    GameTooltip:AddLine("As suas aparecem primeiro. Ao trocar, o nivel volta pro seu nessa profissao.",
      1, 1, 1, true)
    GameTooltip:AddLine("Clique: proxima  |  Botao direito: anterior", 0.2, 1, 0.6)
    GameTooltip:Show()
  end)
  levProfBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  local fromLabel = LevLabel("Nivel", levProfBtn, 12)
  levFrom = LevelBox("FlipFacilLevelFrom", fromLabel, 8, "from", "Seu nivel atual na profissao")
  local toLabel = LevLabel("ate", levFrom, 8)
  levTo = LevelBox("FlipFacilLevelTo", toLabel, 8, "to", "Ate que nivel upar (maximo " .. MAX_SKILL .. ")")

  local mine = Theme.Button(f, "Meu nivel", 90)
  mine:SetPoint("LEFT", levTo, "RIGHT", 10, 0)
  Theme.SimpleTip(mine, "Meu nivel", "Poe no campo Nivel o seu nivel atual nessa profissao.")
  mine:SetScript("OnClick", function()
    local s = CurrentSkill(LevProf())
    if s then
      LS().from = s
    else
      Say("nao sei seu nivel em " .. LevProf() .. ": digite no campo Nivel.")
    end
    RefreshLeveler()
  end)

  local scroll = CreateFrame("ScrollFrame", "FlipFacilLevelScroll", f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 12, -68)
  scroll:SetPoint("BOTTOMRIGHT", -30, 76)
  Theme.AddInset(f, scroll)
  levChild = CreateFrame("Frame", nil, scroll)
  levChild:SetSize(LEV_W - 42, 10)
  scroll:SetScrollChild(levChild)

  levScanBtn = Theme.Button(f, nil, 150, nil, true)
  -- rodape, de cima pra baixo: botoes, custo, sobras (cada um na largura toda)
  levScanBtn:SetPoint("BOTTOMRIGHT", -14, 46)
  levScanBtn:SetText("Pesquisar materiais")
  levScanBtn:SetScript("OnClick", ScanPlan)
  levScanBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Pesquisar materiais", 1, 0.82, 0)
    GameTooltip:AddLine("Pesquisa no leilao o preco de todos os materiais e produtos da rota. "
      .. "O custo e a lista de compras se atualizam no fim.", 1, 1, 1, true)
    if not State.ahOpen then GameTooltip:AddLine("Abra o leilao primeiro.", 1, 0.25, 0.25) end
    GameTooltip:Show()
  end)
  levScanBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- aparece quando falta ler receitas de uma profissao sua
  levReadBtn = Theme.Button(f, nil, 130)
  levReadBtn:SetPoint("RIGHT", levScanBtn, "LEFT", -6, 0)
  levReadBtn:SetScript("OnClick", function()
    local p = MyProf(LevProf())
    if p then ReadProfession(p, false) end
  end)
  Theme.SimpleTip(levReadBtn, "Ler a profissao",
    "Abre a janela da profissao pra o addon ler as receitas que voce tem (com os materiais da versao do "
    .. "Forever). Receita nao lida entra na conta pelo catalogo do Classic, que pode estar diferente.")

  local function FooterLine(y)
    local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("BOTTOMLEFT", 14, y)
    fs:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    return fs
  end
  levInfo = FooterLine(29)
  levLeft = FooterLine(13)

  f:SetScript("OnShow", RefreshLeveler)
end

ToggleLeveler = function()
  CreateLeveler()
  if lev:IsShown() then lev:Hide() else lev:Show() end
end

NS.ToggleLeveler = ToggleLeveler
NS.RefreshLeveler = RefreshLeveler
