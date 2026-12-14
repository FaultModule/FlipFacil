-- FlipFacil: visual das janelas: paleta, fontes, janela, botoes, abas, campos, rolagem, cartoes e selos
-- Todas as janelas do addon usam estas funcoes, pra terem a mesma cara de
-- app de corretora: fundo escuro liso, cartoes com borda fina, texto claro
-- com cinza nos rotulos, o verde do FlipFacil so na acao principal e na
-- aba escolhida, e as cores de resultado (verde-agua = lucro, ambar =
-- pouco, vermelho = prejuizo) sempre junto de um sinal ou texto.
local ADDON_NAME, NS = ...
local BAD, BRAND, GOOD, GRAY, MID = NS.BAD, NS.BRAND, NS.GOOD, NS.GRAY, NS.MID
local ProfitLevel = NS.ProfitLevel

local WHITE = "Interface\\Buttons\\WHITE8X8" -- textura branca pra pintar cor solida
local TITLE_H = 30       -- altura da barra de titulo
local TOP = TITLE_H + 10 -- onde comeca o conteudo, contando do topo da janela
local MARGIN = 12        -- margem dos lados do conteudo
local CLOSE_SIZE = 20    -- botao de fechar
local BUTTON_H = 22      -- altura padrao dos botoes
local INPUT_H = 22       -- campos de texto
local SEG_H = 24         -- grupo de botoes lado a lado (periodo, visao)
local SEG_PAD = 10       -- espaco dos lados do texto em cada botao do grupo
local SEG_MIN_W = 36
local NAV_PAD = 9        -- espaco dos lados do texto das abas
local TILE_H = 56        -- cartao de indicador
local TILE_PAD = 10
local BADGE_W, BADGE_H = 46, 16
local BADGE_ALPHA = 0.16 -- fundo do selo: a cor dele bem apagada
local SCROLL_W = 6       -- barra de rolagem fina
local SCROLL_GAP = 4     -- entre a lista e a barra
local SCROLL_SPACE = SCROLL_W + SCROLL_GAP -- o que a barra ocupa a direita da lista
local THUMB_MIN = 24     -- menor altura do puxador da barra
local WHEEL_STEP = 40    -- pixels por clique da roda do mouse
local LIST_PAD = 4       -- entre o cartao e a lista dentro dele
local MARK_W, MARK_GAP = 2, 2 -- marca do FlipFacil: tres barrinhas subindo

-- fonte estreita (boa pra numeros e colunas). Cliente russo e asiatico:
-- a fonte padrao do jogo, que tem as letras deles
local FONT_FILE = "Fonts\\ARIALN.TTF"
do
  local loc = GetLocale and GetLocale() or "enUS"
  if (loc == "ruRU" or loc == "koKR" or loc == "zhCN" or loc == "zhTW") and STANDARD_TEXT_FONT then
    FONT_FILE = STANDARD_TEXT_FONT
  end
end

-- "|cff26a69a" ou "26a69a" -> { r, g, b, a }
local function RGB(hex, a)
  hex = hex:sub(-6)
  return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
    tonumber(hex:sub(5, 6), 16) / 255, a or 1 }
end

-- paleta. As cores de resultado e o cinza vem do Core (as mesmas do chat);
-- as series dos graficos passaram no teste de daltonismo contra o fundo
local COLORS = {
  window     = RGB("0d1117", 0.97), -- fundo da janela
  surface    = RGB("161b22"),       -- barra de titulo, cartoes, listas
  raised     = RGB("21262d"),       -- botoes, cabecalho de secao
  raisedHi   = RGB("30363d"),       -- botao escolhido no grupo
  border     = RGB("30363d"),       -- bordas de 1 pixel
  grid       = RGB("21262d"),       -- grade dos graficos
  inputBg    = RGB("010409"),       -- fundo dos campos de texto
  text       = RGB("e6edf3"),
  text2      = RGB(GRAY),           -- texto secundario
  muted      = RGB("7d8590"),       -- rotulos
  accent     = RGB(BRAND),          -- verde do FlipFacil
  onAccent   = RGB("0d1117"),       -- texto em cima do verde
  up         = RGB(GOOD),           -- lucro, alta
  warn       = RGB(MID),            -- pouco lucro, aviso
  down       = RGB(BAD),            -- prejuizo, queda
  blue       = RGB("338ced"),       -- serie 1 dos graficos
  orange     = RGB("e76624"),       -- serie 2 (seus anuncios)
  aqua       = RGB("00a888"),       -- serie 3
  stripe     = { 1, 1, 1, 0.025 },  -- linha sim, linha nao
  hover      = { 1, 1, 1, 0.06 },
  pressHi    = { 1, 1, 1, 0.18 },   -- botao principal com o mouse em cima
  track      = { 1, 1, 1, 0.04 },   -- trilho da barra de rolagem
  thumb      = RGB("484f58"),
  thumbHover = RGB("6e7681"),
  closeHover = RGB(BAD, 0.85),
}

-- fontes do tema: FONT.body etc. = nome do objeto de fonte, pra
-- CreateFontString(nil, camada, FONT.x) e SetFontObject
local FONT = {}
local FONT_SPECS = { -- tamanho, cor, sem sombra
  body = { 12, "text" }, small = { 11, "text2" }, label = { 10, "muted" }, head = { 12, "text" },
  title = { 13, "text" }, kpi = { 17, "text" }, hero = { 22, "text" }, badge = { 11, "text" },
  button = { 12, "text" }, buttonGhost = { 12, "text2" }, buttonDark = { 12, "onAccent", true },
  buttonDanger = { 12, "down" }, buttonOff = { 12, "muted" },
}
for key, spec in pairs(FONT_SPECS) do
  local name = "FlipFacilFont_" .. key
  local f = CreateFont(name)
  f:SetFont(FONT_FILE, spec[1], "")
  local c = COLORS[spec[2]]
  f:SetTextColor(c[1], c[2], c[3], 1)
  if spec[3] then
    f:SetShadowOffset(0, 0)
  else
    f:SetShadowColor(0, 0, 0, 0.6)
    f:SetShadowOffset(1, -1)
  end
  FONT[key] = name
end

-- a = transparencia no lugar da da cor (opcional)
local function Paint(tex, c, a)
  if tex.SetColorTexture then
    tex:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
  else
    tex:SetTexture(WHITE)
    tex:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1)
  end
end

-- textura de cor solida (sub = subcamada, pra empilhar na mesma camada)
local function Fill(frame, layer, c, sub)
  local t = frame:CreateTexture(nil, layer, nil, sub)
  Paint(t, c)
  return t
end

local function Toggle(region, on)
  if on then region:Show() else region:Hide() end
end

local function TextColor(fs, c)
  fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
end

-- texto que nao quebra linha (corta no fim), com a fonte do tema
local function Text(parent, font, justify, width, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY", FONT[font or "body"])
  if justify then fs:SetJustifyH(justify) end
  if width then fs:SetWidth(width) end
  if fs.SetWordWrap then fs:SetWordWrap(false) end
  return fs
end

-- frame com BackdropTemplate quando o cliente tem (senao, sem)
local function NewFrame(kind, name, parent)
  local ok, f = pcall(CreateFrame, kind, name, parent, "BackdropTemplate")
  if not ok then f = CreateFrame(kind, name, parent) end
  return f
end

local FLAT = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 }

-- fundo liso com borda de 1 pixel
local function SetFlatBackdrop(frame, bg, edge)
  edge = edge or COLORS.border
  if frame.SetBackdrop then
    frame:SetBackdrop(FLAT)
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
    frame:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4])
  elseif frame.flatBg then
    Paint(frame.flatBg, bg)
  else
    frame.flatBg = Fill(frame, "BACKGROUND", bg)
    frame.flatBg:SetAllPoints()
  end
end

local function SetBorder(frame, c)
  if frame.SetBackdropBorderColor then frame:SetBackdropBorderColor(c[1], c[2], c[3], c[4]) end
end

-- dica do mouse: titulo e texto (o texto quebra linha)
local function ShowTip(owner, title, text, anchor)
  GameTooltip:SetOwner(owner, anchor or "ANCHOR_TOP")
  GameTooltip:AddLine(title, 1, 0.82, 0)
  if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
  GameTooltip:Show()
end

local function SimpleTip(frame, title, text)
  frame:SetScript("OnEnter", function(self) ShowTip(self, title, text) end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- clarear ao passar o mouse (linhas, cabecalhos)
local function AddHover(frame)
  local hl = Fill(frame, "HIGHLIGHT", COLORS.hover)
  hl:SetAllPoints()
  return hl
end

---------------------------------------------------------------------------
-- Botoes
---------------------------------------------------------------------------
-- tipos: secondary (padrao: cinza com borda), primary (acao principal da
-- janela: verde cheio com texto escuro), ghost (so o texto, pra acoes
-- leves) e danger (parar uma acao em andamento)
local KINDS = {
  secondary = { bg = "raised", edge = "border", font = "button" },
  primary   = { bg = "accent", edge = "accent", font = "buttonDark", hl = "pressHi" },
  ghost     = { font = "buttonGhost", hlFont = "button" },
  danger    = { bg = "raised", edge = "down", font = "buttonDanger" },
}

local function SetButtonKind(b, kind)
  local k = KINDS[kind] or KINDS.secondary
  b.kind = kind
  if b.SetBackdrop then
    if k.bg then
      SetFlatBackdrop(b, COLORS[k.bg], COLORS[k.edge])
    else
      b:SetBackdrop(nil)
    end
  end
  b:SetNormalFontObject(FONT[k.font])
  b:SetHighlightFontObject(FONT[k.hlFont or k.font])
  b:SetDisabledFontObject(FONT.buttonOff)
  Paint(b.hl, COLORS[k.hl or "hover"])
end

-- botao liso com o texto no meio. kind: true = "primary" (como antes),
-- ou o nome do tipo ("ghost", "danger")
local function Button(parent, text, width, height, kind)
  local b = NewFrame("Button", nil, parent)
  b:SetSize(width or 100, height or BUTTON_H)
  local fs = b:CreateFontString(nil, "OVERLAY", FONT.button)
  fs:SetPoint("CENTER")
  if fs.SetWordWrap then fs:SetWordWrap(false) end
  b:SetFontString(fs)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT")
  b.hl:SetPoint("TOPLEFT", 1, -1)
  b.hl:SetPoint("BOTTOMRIGHT", -1, 1)
  SetButtonKind(b, kind == true and "primary" or kind or "secondary")
  if b.SetPushedTextOffset then b:SetPushedTextOffset(1, -1) end
  b:SetScript("OnDisable", function(self) self:SetAlpha(0.55) end)
  b:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
  if text then b:SetText(text) end
  return b
end

-- "x" que fica vermelho no mouse; por padrao esconde a janela
local function CloseButton(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(CLOSE_SIZE, CLOSE_SIZE)
  Fill(b, "HIGHLIGHT", COLORS.closeHover):SetAllPoints()
  local x = Text(b, "title", "CENTER")
  x:SetPoint("CENTER", 0, 1)
  x:SetText("x")
  TextColor(x, COLORS.text2)
  b:SetScript("OnClick", function() parent:Hide() end)
  SimpleTip(b, "Fechar", "Esc tambem fecha.")
  return b
end

---------------------------------------------------------------------------
-- Janela e paineis
---------------------------------------------------------------------------
-- marca do FlipFacil: tres barrinhas verdes subindo (um grafico de alta).
-- Devolve onde o texto pode comecar (distancia da esquerda da barra)
local MARK_X = 11
local MARK_H = { 5, 8, 11 }
local function BrandMark(f, bar)
  for i, h in ipairs(MARK_H) do
    local t = Fill(f, "ARTWORK", COLORS.accent)
    t:SetSize(MARK_W, h)
    t:SetPoint("BOTTOMLEFT", bar, "LEFT", MARK_X + (i - 1) * (MARK_W + MARK_GAP), -6)
    t:SetAlpha(0.55 + i * 0.15)
  end
  return MARK_X + #MARK_H * (MARK_W + MARK_GAP) + 5
end

-- janela com fundo, barra de titulo arrastavel, marca, titulo e fechar.
-- opts = { name, parent, width, height, title, strata, escClose }
-- devolve a janela; janela.close = fechar, janela.titleBar = barra,
-- janela.brand = texto "FlipFacil", janela.titleText = titulo (ou nil)
local function CreateWindow(opts)
  local f = NewFrame("Frame", opts.name, opts.parent or UIParent)
  f:SetSize(opts.width, opts.height)
  f:SetFrameStrata(opts.strata or "DIALOG")
  f:SetClampedToScreen(true)
  SetFlatBackdrop(f, COLORS.window)

  local bar = Fill(f, "BORDER", COLORS.surface)
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(TITLE_H)
  local line = Fill(f, "ARTWORK", COLORS.border)
  line:SetPoint("TOPLEFT", bar, "BOTTOMLEFT")
  line:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT")
  line:SetHeight(1)
  f.titleBar = bar

  f.brand = Text(f, "title", "LEFT")
  f.brand:SetPoint("LEFT", bar, "LEFT", BrandMark(f, bar), 0)
  f.brand:SetText("FlipFacil")
  if opts.title then
    local div = Fill(f, "ARTWORK", COLORS.border)
    div:SetSize(1, 14)
    div:SetPoint("LEFT", f.brand, "RIGHT", 10, 0)
    f.titleText = Text(f, "title", "LEFT")
    f.titleText:SetPoint("LEFT", div, "RIGHT", 10, 0)
    TextColor(f.titleText, COLORS.text2)
    f.titleText:SetText(opts.title)
  end

  f.close = CloseButton(f)
  f.close:SetPoint("RIGHT", bar, "RIGHT", -5, 0)

  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if opts.escClose and opts.name and UISpecialFrames then table.insert(UISpecialFrames, opts.name) end
  return f
end

-- painel preso em outra janela (ajuda na hora de anunciar e de comprar):
-- fundo liso e linha verde em cima
local function StylePanel(p)
  SetFlatBackdrop(p, COLORS.window)
  local line = Fill(p, "ARTWORK", COLORS.accent)
  line:SetPoint("TOPLEFT", 1, -1)
  line:SetPoint("TOPRIGHT", -1, -1)
  line:SetHeight(2)
  line:SetAlpha(0.8)
end

-- cartao: fundo um pouco mais claro que a janela e borda fina
local function Card(parent, w, h)
  local c = NewFrame("Frame", nil, parent)
  if w and h then c:SetSize(w, h) end
  SetFlatBackdrop(c, COLORS.surface)
  return c
end

-- cartao atras de uma lista com rolagem (inclui a barra fina): texturas
-- na janela, por baixo da lista. Devolve o fundo
local function AddInset(parent, scroll)
  local edge = Fill(parent, "BACKGROUND", COLORS.border, 1)
  edge:SetPoint("TOPLEFT", scroll, "TOPLEFT", -LIST_PAD, LIST_PAD)
  edge:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", SCROLL_SPACE + LIST_PAD, -LIST_PAD)
  local bg = Fill(parent, "BACKGROUND", COLORS.surface, 2)
  bg:SetPoint("TOPLEFT", edge, "TOPLEFT", 1, -1)
  bg:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -1, 1)
  return bg
end

---------------------------------------------------------------------------
-- Rolagem
---------------------------------------------------------------------------
-- area com rolagem e barra fina que so aparece quando a lista nao cabe.
-- scroll.ScrollBar = a barra (Slider). Rolar sempre passa pelo
-- SetVerticalScroll, entao HookScript("OnVerticalScroll") pega tudo
-- (roda do mouse e barra)
local function ScrollFrame(parent, name)
  local scroll = CreateFrame("ScrollFrame", name, parent)
  local bar = CreateFrame("Slider", name and (name .. "ScrollBar") or nil, parent)
  bar:SetWidth(SCROLL_W)
  bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", SCROLL_GAP, 0)
  bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", SCROLL_GAP, 0)
  bar:SetOrientation("VERTICAL")
  bar:SetMinMaxValues(0, 0)
  bar:SetValue(0)
  if bar.SetObeyStepOnDrag then bar:SetObeyStepOnDrag(false) end
  Fill(bar, "BACKGROUND", COLORS.track):SetAllPoints()
  local thumb = bar:CreateTexture(nil, "OVERLAY")
  Paint(thumb, COLORS.thumb)
  thumb:SetSize(SCROLL_W, THUMB_MIN)
  bar:SetThumbTexture(thumb)
  bar:Hide()
  scroll.ScrollBar = bar

  -- tamanho do puxador e limites da barra pelo tamanho da lista
  local function Sync()
    local range = scroll:GetVerticalScrollRange() or 0
    local cur = scroll:GetVerticalScroll() or 0
    if range < 1 then
      bar:SetMinMaxValues(0, 0)
      bar:Hide()
      if cur > 0 then scroll:SetVerticalScroll(0) end
      return
    end
    local viewH = scroll:GetHeight() or 0
    bar:SetMinMaxValues(0, range)
    thumb:SetHeight(math.max(THUMB_MIN, viewH * viewH / (viewH + range)))
    bar:Show()
    if cur > range then scroll:SetVerticalScroll(range) else bar:SetValue(cur) end
  end
  scroll:SetScript("OnScrollRangeChanged", Sync)
  scroll:SetScript("OnSizeChanged", Sync)
  scroll:SetScript("OnVerticalScroll", function(_, offset) bar:SetValue(offset) end)
  bar:SetScript("OnValueChanged", function(_, v)
    if math.abs((scroll:GetVerticalScroll() or 0) - v) >= 0.5 then scroll:SetVerticalScroll(v) end
  end)
  local function Wheel(_, delta)
    local range = scroll:GetVerticalScrollRange() or 0
    local v = (scroll:GetVerticalScroll() or 0) - delta * WHEEL_STEP
    scroll:SetVerticalScroll(math.max(0, math.min(range, v)))
  end
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", Wheel)
  bar:EnableMouseWheel(true)
  bar:SetScript("OnMouseWheel", Wheel)
  bar:SetScript("OnEnter", function() Paint(thumb, COLORS.thumbHover) end)
  bar:SetScript("OnLeave", function() Paint(thumb, COLORS.thumb) end)
  scroll.Sync = Sync -- quem esconde e mostra a rolagem acerta a barra de novo
  return scroll
end

-- largura das linhas de uma lista feita com ListArea numa janela de largura w
local function ListWidth(w)
  return w - 2 * (MARGIN + LIST_PAD) - SCROLL_SPACE
end

-- lista com rolagem num cartao, na largura da janela. top e bottom =
-- distancia do topo e do pe da janela ate o cartao. makeChild(scroll,
-- largura) cria o filho da rolagem (nil = um frame vazio na largura da
-- lista). Devolve scroll, filho
local function ListArea(parent, name, top, bottom, makeChild)
  local scroll = ScrollFrame(parent, name)
  scroll:SetPoint("TOPLEFT", MARGIN + LIST_PAD, -(top + LIST_PAD))
  scroll:SetPoint("BOTTOMRIGHT", -(MARGIN + LIST_PAD + SCROLL_SPACE), bottom + LIST_PAD)
  AddInset(parent, scroll)
  local w = ListWidth(parent:GetWidth())
  local child
  if makeChild then
    child = makeChild(scroll, w)
  else
    child = CreateFrame("Frame", nil, scroll)
    child:SetSize(w, 10)
  end
  scroll:SetScrollChild(child)
  return scroll, child
end

---------------------------------------------------------------------------
-- Listas
---------------------------------------------------------------------------
-- linha horizontal de 1 pixel
local function Separator(parent)
  local t = Fill(parent, "ARTWORK", COLORS.border)
  t:SetHeight(1)
  return t
end

-- linhas alternadas: AddStripe cria o fundo; SetStripe(row, n) mostra nas pares
local function AddStripe(row)
  row.stripe = Fill(row, "BACKGROUND", COLORS.stripe)
  row.stripe:SetAllPoints()
  row.stripe:Hide()
end

local function SetStripe(row, n)
  if row.stripe then Toggle(row.stripe, n % 2 == 0) end
end

-- titulo de secao de uma lista: fundo um tom acima e barrinha verde na esquerda
local function StyleSection(h)
  Fill(h, "BACKGROUND", COLORS.raised):SetAllPoints()
  local mark = Fill(h, "ARTWORK", COLORS.accent)
  mark:SetPoint("TOPLEFT")
  mark:SetPoint("BOTTOMLEFT")
  mark:SetWidth(2)
end

-- cabecalho de secao simples (titulo na esquerda, texto na direita)
local function SectionHeader(parent, height)
  local h = CreateFrame("Frame", nil, parent)
  h:SetHeight(height or 20)
  StyleSection(h)
  h.title = Text(h, "head", "LEFT")
  h.title:SetPoint("LEFT", 10, 0)
  h.right = Text(h, "small", "RIGHT")
  h.right:SetPoint("RIGHT", -6, 0)
  return h
end

-- barra de progresso fina e lisa
local function StyleStatusBar(bar)
  bar:SetStatusBarTexture(WHITE)
  local c = COLORS.accent
  bar:SetStatusBarColor(c[1], c[2], c[3], 0.85)
  Fill(bar, "BACKGROUND", COLORS.raised):SetAllPoints()
end

---------------------------------------------------------------------------
-- Grupos de botoes e abas
---------------------------------------------------------------------------
-- botoes lado a lado, um escolhido (como o periodo nos apps de corretora).
-- items = { { key, text, tip } }; opts = { height, width (de cada botao;
-- nil = pelo texto), onSelect(key) }. g:Select(key) escolhe sem avisar
local function Segmented(parent, items, opts)
  opts = opts or {}
  local g = NewFrame("Frame", nil, parent)
  SetFlatBackdrop(g, COLORS.surface)
  local h = opts.height or SEG_H
  local x = 2
  g.buttons = {}
  for i, it in ipairs(items) do
    local b = CreateFrame("Button", nil, g)
    b.key = it.key
    b.bg = Fill(b, "BACKGROUND", COLORS.raisedHi)
    b.bg:SetAllPoints()
    b.bg:Hide()
    AddHover(b)
    b.label = Text(b, "small", "CENTER")
    b.label:SetPoint("CENTER")
    b.label:SetText(it.text)
    local w = opts.width or math.max(SEG_MIN_W, math.floor((b.label:GetStringWidth() or 30) + 2 * SEG_PAD + 0.5))
    b:SetSize(w, h - 4)
    b:SetPoint("LEFT", g, "LEFT", x, 0)
    x = x + w
    b:SetScript("OnClick", function(self)
      g:Select(self.key)
      if opts.onSelect then opts.onSelect(self.key) end
    end)
    if it.tip then SimpleTip(b, it.text, it.tip) end
    g.buttons[i] = b
  end
  g:SetSize(x + 2, h)
  function g:Select(key)
    self.selected = key
    for _, b in ipairs(self.buttons) do
      local on = b.key == key
      Toggle(b.bg, on)
      TextColor(b.label, on and COLORS.text or COLORS.text2)
    end
  end
  return g
end

-- abas de navegacao com sublinhado verde na ativa (ficam na barra de
-- titulo). items = { { key, text, tipTitle, tip, onClick } }; opts =
-- { height }. nav:SetActive(key). Devolve o frame (largura = abas juntas)
local function NavTabs(parent, items, opts)
  opts = opts or {}
  local nav = CreateFrame("Frame", nil, parent)
  local h = opts.height or TITLE_H
  local x = 0
  nav.tabs = {}
  for i, it in ipairs(items) do
    local b = CreateFrame("Button", nil, nav)
    b.key, b.item = it.key, it
    b.label = Text(b, "body", "CENTER")
    b.label:SetPoint("CENTER", 0, 0)
    b.label:SetText(it.text)
    TextColor(b.label, COLORS.text2)
    local w = math.floor((b.label:GetStringWidth() or 40) + 2 * NAV_PAD + 0.5)
    b:SetSize(w, h)
    b:SetPoint("LEFT", nav, "LEFT", x, 0)
    x = x + w
    b.line = Fill(b, "ARTWORK", COLORS.accent)
    b.line:SetPoint("BOTTOMLEFT", NAV_PAD - 3, 0)
    b.line:SetPoint("BOTTOMRIGHT", -(NAV_PAD - 3), 0)
    b.line:SetHeight(2)
    b.line:Hide()
    b:SetScript("OnClick", function(self) if self.item.onClick then self.item.onClick() end end)
    b:SetScript("OnEnter", function(self)
      TextColor(self.label, COLORS.text)
      if self.item.tip then ShowTip(self, self.item.tipTitle or self.item.text, self.item.tip, "ANCHOR_BOTTOM") end
    end)
    b:SetScript("OnLeave", function(self)
      if not self.active then TextColor(self.label, COLORS.text2) end
      GameTooltip:Hide()
    end)
    nav.tabs[i] = b
  end
  nav:SetSize(x, h)
  function nav:SetActive(key)
    for _, b in ipairs(self.tabs) do
      b.active = b.key == key
      Toggle(b.line, b.active)
      TextColor(b.label, b.active and COLORS.text or COLORS.text2)
    end
  end
  return nav
end

---------------------------------------------------------------------------
-- Campos de texto
---------------------------------------------------------------------------
-- campo liso; a borda fica verde enquanto voce digita. opts = { name,
-- width, height, maxLetters, justify, onCommit(self) (ao sair do campo,
-- Enter tambem), onCancel(self) (Esc, antes de sair), tipTitle, tip }
local function EditBox(parent, opts)
  opts = opts or {}
  local eb = NewFrame("EditBox", opts.name, parent)
  eb:SetSize(opts.width or 60, opts.height or INPUT_H)
  SetFlatBackdrop(eb, COLORS.inputBg)
  eb:SetFontObject(FONT.body)
  eb:SetTextInsets(6, 6, 0, 0)
  eb:SetAutoFocus(false)
  if opts.maxLetters then eb:SetMaxLetters(opts.maxLetters) end
  if opts.justify then eb:SetJustifyH(opts.justify) end
  eb:SetScript("OnEscapePressed", function(self)
    if opts.onCancel then opts.onCancel(self) end
    self:ClearFocus()
  end)
  eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  eb:SetScript("OnEditFocusGained", function(self)
    SetBorder(self, COLORS.accent)
    self:HighlightText()
  end)
  eb:SetScript("OnEditFocusLost", function(self)
    SetBorder(self, COLORS.border)
    self:HighlightText(0, 0)
    if opts.onCommit then opts.onCommit(self) end
  end)
  if opts.tipTitle then SimpleTip(eb, opts.tipTitle, opts.tip) end
  return eb
end

-- campo de busca: texto de exemplo apagado quando vazio e "x" pra limpar.
-- opts = { name, width, height, placeholder, onChange(texto), tipTitle, tip }
local function SearchBox(parent, opts)
  opts = opts or {}
  local eb = EditBox(parent, { name = opts.name, width = opts.width or 160, height = opts.height,
    tipTitle = opts.tipTitle, tip = opts.tip })
  eb:SetTextInsets(8, 20, 0, 0)
  local hint = Text(eb, "body", "LEFT")
  hint:SetPoint("LEFT", 8, 0)
  hint:SetPoint("RIGHT", -20, 0)
  TextColor(hint, COLORS.muted)
  hint:SetText(opts.placeholder or "Buscar")
  local clear = CreateFrame("Button", nil, eb)
  clear:SetSize(18, 18)
  clear:SetPoint("RIGHT", -2, 0)
  AddHover(clear)
  local x = Text(clear, "small", "CENTER")
  x:SetPoint("CENTER", 0, 1)
  x:SetText("x")
  clear:SetScript("OnClick", function() eb:SetText("") eb:ClearFocus() end)
  SimpleTip(clear, "Limpar a busca")
  local function Update(self)
    local empty = (self:GetText() or "") == ""
    Toggle(hint, empty and not self:HasFocus())
    Toggle(clear, not empty)
  end
  eb:HookScript("OnTextChanged", function(self)
    Update(self)
    if opts.onChange then opts.onChange(self:GetText() or "") end
  end)
  eb:HookScript("OnEditFocusGained", Update)
  eb:HookScript("OnEditFocusLost", Update)
  Update(eb)
  return eb
end

---------------------------------------------------------------------------
-- Indicadores
---------------------------------------------------------------------------
-- cor de um resultado em % (mesmo criterio do Color(pct) do chat)
local LEVEL_COLOR = { good = COLORS.up, mid = COLORS.warn, bad = COLORS.down }
local function LevelColor(pct)
  return LEVEL_COLOR[ProfitLevel(pct)]
end

-- cartao de indicador: rotulo pequeno em cima, numero grande, detalhe
-- embaixo. tile:Set(rotulo, valor, detalhe). E um botao (OnClick de quem usa)
local function StatTile(parent, w, h)
  local t = NewFrame("Button", nil, parent)
  t:SetSize(w, h or TILE_H)
  SetFlatBackdrop(t, COLORS.surface)
  AddHover(t)
  t.label = Text(t, "label", "LEFT")
  t.label:SetPoint("TOPLEFT", TILE_PAD, -8)
  t.label:SetPoint("RIGHT", -TILE_PAD, 0)
  t.value = Text(t, "kpi", "LEFT")
  t.value:SetPoint("TOPLEFT", t.label, "BOTTOMLEFT", 0, -4)
  t.value:SetPoint("RIGHT", -TILE_PAD, 0)
  t.sub = Text(t, "small", "LEFT")
  t.sub:SetPoint("TOPLEFT", t.value, "BOTTOMLEFT", 0, -3)
  t.sub:SetPoint("RIGHT", -TILE_PAD, 0)
  function t:Set(label, value, sub)
    self.label:SetText(label and label:upper() or "")
    self.value:SetText(value or "")
    self.sub:SetText(sub or "")
  end
  return t
end

-- selo: fundo da cor bem apagado e o texto na cor. b:Set(texto, cor);
-- texto nil esconde
local function Badge(parent, w, h)
  local b = CreateFrame("Frame", nil, parent)
  b:SetSize(w or BADGE_W, h or BADGE_H)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.text = Text(b, "badge", "CENTER")
  b.text:SetPoint("CENTER", 0, 0)
  function b:Set(text, c)
    if not text then self:Hide() return end
    self.text:SetText(text)
    TextColor(self.text, c)
    Paint(self.bg, c, BADGE_ALPHA)
    self:Show()
  end
  return b
end

-- selo de resultado em %: "+12%" na cor do nivel
local function SetPctBadge(b, pct)
  if not pct then b:Hide() return end
  b:Set(string.format("%+.0f%%", pct), LevelColor(pct))
end

NS.Theme = {
  COLORS = COLORS,
  FONT = FONT,
  TITLE_H = TITLE_H,
  TOP = TOP,
  MARGIN = MARGIN,
  LIST_PAD = LIST_PAD,
  SCROLL_SPACE = SCROLL_SPACE,
  TILE_H = TILE_H,
  BADGE_W = BADGE_W,
  Paint = Paint,
  Fill = Fill,
  Toggle = Toggle,
  Text = Text,
  TextColor = TextColor,
  ShowTip = ShowTip,
  SimpleTip = SimpleTip,
  AddHover = AddHover,
  Button = Button,
  SetButtonKind = SetButtonKind,
  CloseButton = CloseButton,
  CreateWindow = CreateWindow,
  StylePanel = StylePanel,
  Card = Card,
  AddInset = AddInset,
  ScrollFrame = ScrollFrame,
  ListWidth = ListWidth,
  ListArea = ListArea,
  Separator = Separator,
  AddStripe = AddStripe,
  SetStripe = SetStripe,
  StyleSection = StyleSection,
  SectionHeader = SectionHeader,
  StyleStatusBar = StyleStatusBar,
  Segmented = Segmented,
  NavTabs = NavTabs,
  EditBox = EditBox,
  SearchBox = SearchBox,
  LevelColor = LevelColor,
  StatTile = StatTile,
  Badge = Badge,
  SetPctBadge = SetPctBadge,
}
