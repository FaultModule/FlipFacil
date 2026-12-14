-- FlipFacil: kit de graficos: cartao com titulo, legenda, eixos, barras, linhas, pontos, dica do mouse e tabela
local ADDON_NAME, NS = ...
local MoneyShort, Theme = NS.MoneyShort, NS.Theme
local COLORS, FONT, Fill, Paint, Text, Toggle = Theme.COLORS, Theme.FONT, Theme.Fill, Theme.Paint, Theme.Text,
  Theme.Toggle

---------------------------------------------------------------------------
-- Kit de graficos
---------------------------------------------------------------------------
-- Cada grafico e um cartao com titulo, subtitulo, legenda, botao Tabela e
-- a area de desenho. Tudo e feito com texturas lisas e linhas (CreateLine),
-- reaproveitadas de um desenho pro outro. Visual: barras finas (ate 24 px,
-- 2 px entre elas) com a ponta suavizada, linhas de 2 px, marcador de 8 px
-- com anel da cor do fundo, grade fina, linhas de referencia tracejadas com
-- nome e valor, um eixo y so. Toda marca tem dica do mouse (a area do mouse
-- e maior que a marca) e a tabela mostra os numeros exatos.
-- Coordenadas: x e y em pixels a partir do canto de baixo da area de desenho.
local PAD = 10          -- margem interna do cartao
local HEAD_H = 40       -- titulo e subtitulo
local AXIS_W = 44       -- rotulos do eixo y
local AXIS_H = 16       -- rotulos do eixo x
local HBAR_LABEL_W = 130 -- nomes das barras deitadas
local TOGGLE_W = 56     -- botao Tabela
local BAR_MAX = 24      -- barra mais larga
local HBAR_MAX = 16     -- barra deitada mais grossa
local BAR_GAP = 2       -- espaco entre barras
local LINE_W = 2
local MARK = 8          -- marcador de ponto
local HOVER_MARK = 10   -- marcador do ponto com o mouse em cima
local RING = 2          -- anel da cor do fundo em volta do marcador
local GRID_N = 4        -- linhas de grade (aprox.)
local DASH, DASH_GAP = 6, 4
local HIT_R = 24        -- distancia maxima do mouse pra achar um ponto
local LABEL_GAP = 4
local X_LABEL_W = 36    -- espaco de um rotulo do eixo x (pula rotulos quando nao cabem)
local REF_LABEL_H = 13  -- altura do nome de uma linha de referencia
local TAG_H = 14        -- etiqueta com fundo na ponta de uma linha
local TIME_TICKS = 6    -- rotulos de tempo (no maximo)
local Y_PAD = 0.08      -- folga em cima e embaixo das linhas
local AREA_ALPHA = 0.10 -- fundo clarinho embaixo da linha
local TIP_GAP = 14
local TABLE_ROW_H = 16
local TABLE_COL_GAP = 6
local LOG_MIN = 0.001   -- menor valor no eixo log (0 nao tem log)
local POINT_LABEL_W = 120
local VALUE_LABEL = { font = "small" } -- rotulo de valor: texto secundario
local TIME_STEPS = { 3600, 2 * 3600, 3 * 3600, 6 * 3600, 12 * 3600, 86400, 2 * 86400, 7 * 86400, 14 * 86400 }
local log10 = math.log10 or function(v) return math.log(v) / math.log(10) end

-- passo "redondo" (1, 2, 2.5 ou 5 vezes uma potencia de 10) pra dividir span em ~n
local function NiceStep(span, n)
  local raw = span / n
  local mag = 10 ^ math.floor(log10(raw))
  local norm = raw / mag
  local step = (norm <= 1 and 1) or (norm <= 2 and 2) or (norm <= 2.5 and 2.5) or (norm <= 5 and 5) or 10
  return step * mag
end

-- eixo redondo que cobre lo..hi: inicio, fim, passo
local function NiceRange(lo, hi)
  if hi <= lo then hi = lo + ((lo == 0) and 1 or math.abs(lo) * 0.1) end
  local step = NiceStep(hi - lo, GRID_N)
  return math.floor(lo / step) * step, math.ceil(hi / step) * step, step
end

-- posicao do mouse dentro de um frame (pixels a partir do canto de baixo)
local function Cursor(frame)
  local x, y = GetCursorPosition()
  local s = frame:GetEffectiveScale()
  return x / s - (frame:GetLeft() or 0), y / s - (frame:GetBottom() or 0)
end

local Chart = {}
Chart.__index = Chart

-- pega o proximo objeto livre do tipo (cria se faltar)
local function Acquire(c, kind, make)
  local n = c.used[kind] + 1
  c.used[kind] = n
  local obj = c.pools[kind][n]
  if not obj then
    obj = make()
    c.pools[kind][n] = obj
  end
  obj:Show()
  return obj
end

-- area de desenho: left/bottom = espaco dos rotulos dos eixos
function Chart:SetMargins(left, bottom)
  self.left = left
  self.pw = self.w - 2 * PAD - left
  self.ph = self.h - HEAD_H - PAD - bottom
  self.plot:ClearAllPoints()
  self.plot:SetPoint("TOPLEFT", self.frame, "TOPLEFT", PAD + left, -HEAD_H)
  self.plot:SetSize(self.pw, self.ph)
end

function Chart:SetTitle(title, sub)
  self.titleFs:SetText(title or "")
  self.subFs:SetText(sub or "")
end

-- retangulo liso (sub = subcamada, pra empilhar marcas na mesma camada)
function Chart:Rect(x, y, w, h, color, alpha, layer, sub)
  local t = Acquire(self, "tex", function() return self.plot:CreateTexture(nil, "ARTWORK") end)
  t:SetDrawLayer(layer or "ARTWORK", sub or 0)
  Paint(t, color, alpha)
  t:ClearAllPoints()
  t:SetPoint("BOTTOMLEFT", self.plot, "BOTTOMLEFT", x, y)
  t:SetSize(math.max(1, w), math.max(1, h))
  return t
end

-- linha reta; sem CreateLine no cliente, so horizontal e vertical saem
-- inteiras (o resto vira um ponto no fim)
function Chart:Seg(x1, y1, x2, y2, color)
  if self.plot.CreateLine then
    local l = Acquire(self, "line", function()
      local ln = self.plot:CreateLine(nil, "ARTWORK")
      ln:SetThickness(LINE_W)
      return ln
    end)
    l:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    l:SetStartPoint("BOTTOMLEFT", self.plot, x1, y1)
    l:SetEndPoint("BOTTOMLEFT", self.plot, x2, y2)
    return l
  end
  if y1 == y2 then return self:Rect(math.min(x1, x2), y1 - 1, math.abs(x2 - x1), LINE_W, color) end
  if x1 == x2 then return self:Rect(x1 - 1, math.min(y1, y2), LINE_W, math.abs(y2 - y1), color) end
  return self:Rect(x2 - 1, y2 - 1, LINE_W, LINE_W, color)
end

-- barra com a ponta (lado do valor) 1 px mais estreita: canto suavizado.
-- vertical = coluna; positive = valor pra cima (ou pra direita)
function Chart:Bar(x, y, w, h, color, positive, vertical)
  if vertical then
    if h < 3 or w < 4 then return self:Rect(x, y, w, h, color) end
    if positive then
      self:Rect(x, y, w, h - 1, color)
      self:Rect(x + 1, y + h - 1, w - 2, 1, color)
    else
      self:Rect(x, y + 1, w, h - 1, color)
      self:Rect(x + 1, y, w - 2, 1, color)
    end
  else
    if w < 3 or h < 4 then return self:Rect(x, y, w, h, color) end
    if positive then
      self:Rect(x, y, w - 1, h, color)
      self:Rect(x + w - 1, y + 1, 1, h - 2, color)
    else
      self:Rect(x + 1, y, w - 1, h, color)
      self:Rect(x, y + 1, 1, h - 2, color)
    end
  end
end

-- marcador de ponto com anel da cor do fundo (separa pontos encostados).
-- color[4] < 1 = ponto apagado (preco antigo)
function Chart:Dot(x, y, color)
  local r = MARK / 2 + RING
  self:Rect(x - r, y - r, 2 * r, 2 * r, COLORS.surface, 1, "OVERLAY", 1)
  self:Rect(x - MARK / 2, y - MARK / 2, MARK, MARK, color, nil, "OVERLAY", 2)
end

-- texto no grafico. o = { font, color, width, justify }
function Chart:Label(text, x, y, point, o)
  o = o or {}
  local fs = Acquire(self, "text", function() return Text(self.labels, "label") end)
  local font = o.font or "label"
  fs:SetFontObject(FONT[font])
  fs:SetWidth(o.width or 0)
  fs:SetJustifyH(o.justify or "CENTER")
  Theme.TextColor(fs, o.color or (font == "label" and COLORS.muted) or COLORS.text2)
  fs:ClearAllPoints()
  fs:SetPoint(point or "CENTER", self.plot, "BOTTOMLEFT", x, y)
  fs:SetText(text)
  return fs
end

-- area do mouse de uma barra (maior que a barra: a faixa toda). d.tip(tt)
-- monta a dica; o clique chama o onClick do grafico
function Chart:Hit(x, y, w, h, d)
  local b = Acquire(self, "hit", function()
    local hb = CreateFrame("Button", nil, self.plot)
    hb:SetFrameLevel(self.plot:GetFrameLevel() + 1)
    Fill(hb, "HIGHLIGHT", COLORS.hover):SetAllPoints()
    hb:SetScript("OnEnter", function(s)
      if not (s.d and s.d.tip) then return end
      GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
      s.d.tip(GameTooltip)
      GameTooltip:Show()
    end)
    hb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hb:SetScript("OnClick", function(s) if s.d and self.onClick then self.onClick(s.d) end end)
    return hb
  end)
  b:ClearAllPoints()
  b:SetPoint("BOTTOMLEFT", self.plot, "BOTTOMLEFT", x, y)
  b:SetSize(math.max(1, w), math.max(1, h))
  b.d = d
  return b
end

-- grade horizontal e rotulos do eixo y; devolve a escala (valor -> pixel)
function Chart:YAxis(lo, hi, fmt)
  local a, b, step = NiceRange(lo, hi)
  local ph = self.ph
  self.ya, self.yb = a, b
  local function Y(v) return (v - a) / (b - a) * ph end
  for i = 0, math.floor((b - a) / step + 0.5) do
    local v = a + i * step
    local zero = math.abs(v) < step * 1e-6
    local y = Y(v)
    self:Rect(0, y, self.pw, 1, zero and COLORS.border or COLORS.grid, nil, "BACKGROUND")
    self:Label(fmt(zero and 0 or v), -LABEL_GAP, y, "RIGHT")
  end
  return Y
end

-- o mesmo, deitado (barras deitadas): grade vertical e rotulos embaixo
function Chart:XAxis(lo, hi, fmt)
  local a, b, step = NiceRange(lo, hi)
  local pw = self.pw
  local function X(v) return (v - a) / (b - a) * pw end
  for i = 0, math.floor((b - a) / step + 0.5) do
    local v = a + i * step
    local zero = math.abs(v) < step * 1e-6
    local x = X(v)
    self:Rect(x, 0, 1, self.ph, zero and COLORS.border or COLORS.grid, nil, "BACKGROUND")
    self:Label(fmt(zero and 0 or v), x, -LABEL_GAP, "TOP")
  end
  return X
end

-- rotulos de tempo embaixo: horas redondas (periodo curto) ou dias. O
-- primeiro e a hora (ou meia-noite) redonda a partir de x0
function Chart:TimeAxis(x0, x1, X)
  local span = x1 - x0
  local step = TIME_STEPS[#TIME_STEPS]
  for _, s in ipairs(TIME_STEPS) do
    if span / s <= TIME_TICKS then step = s break end
  end
  local d = date("*t", x0)
  local round = d.min == 0 and d.sec == 0 and (step < 86400 or d.hour == 0)
  d.min, d.sec = 0, 0
  if not round then
    if step >= 86400 then d.hour, d.day = 0, d.day + 1 else d.hour = d.hour + 1 end
  end
  local t = time(d)
  if step < 86400 then
    local hours = step / 3600
    while tonumber(date("%H", t)) % hours ~= 0 do t = t + 3600 end
  end
  local fmt = step < 86400 and "%Hh" or "%d/%m"
  for _ = 1, TIME_TICKS + 2 do
    if t > x1 then break end
    self:Label(date(fmt, t), X(t), -LABEL_GAP, "TOP")
    if step >= 86400 then
      local dt = date("*t", t)
      dt.day = dt.day + step / 86400
      t = time(dt)
    else
      t = t + step
    end
  end
end

-- linha tracejada de lado a lado na altura y
function Chart:Dash(y, color)
  local x = 0
  while x < self.pw do
    self:Rect(x, y, math.min(DASH, self.pw - x), 1, color, 0.9, "OVERLAY")
    x = x + DASH + DASH_GAP
  end
end

-- etiqueta na ponta direita de uma linha, com fundo da cor do cartao por
-- baixo (le em cima das barras, como nos apps de corretora)
function Chart:Tag(text, y)
  local fs = self:Label(text, self.pw - 4, y, "RIGHT", { font = "small" })
  local w = (fs:GetStringWidth() or 40) + 8
  self:Rect(self.pw - w, y - TAG_H / 2, w, TAG_H, COLORS.surface, 0.92, "OVERLAY", 3)
end

-- linhas de referencia tracejadas com nome e valor na ponta esquerda (a
-- direita e o preco mais novo: fica livre); nomes de linhas muito perto
-- descem um pouco pra nao encavalar. refs = { { y, label, color } }; fmt
-- formata o valor
function Chart:RefLines(refs, Y, fmt)
  local list = {}
  for _, r in ipairs(refs or {}) do
    if r.y then list[#list + 1] = r end
  end
  table.sort(list, function(a, b) return a.y > b.y end)
  local lastY
  for _, r in ipairs(list) do
    local y = Y(r.y)
    self:Dash(y, r.color or COLORS.text2)
    local ly = y + 2
    if lastY and lastY - ly < REF_LABEL_H then ly = lastY - REF_LABEL_H end
    ly = math.max(ly, 2)
    lastY = ly
    self:Label(r.label .. "  " .. fmt(r.y), 4, ly, "BOTTOMLEFT", { font = "small" })
  end
end

-- legenda (2 series ou mais): marca e nome, da direita pra esquerda antes
-- do botao Tabela. items = { { text, color, dash } } (dash = linha tracejada)
function Chart:SetLegend(items)
  for _, li in ipairs(self.legendItems) do li.mark:Hide() li.fs:Hide() end
  local anchor, used = self.toggle, 0
  for i = #items, 1, -1 do
    local it = items[i]
    local li = self.legendItems[i]
    if not li then
      li = { mark = self.frame:CreateTexture(nil, "ARTWORK"), fs = Text(self.frame, "small", "LEFT") }
      self.legendItems[i] = li
    end
    li.fs:SetText(it.text)
    li.fs:ClearAllPoints()
    li.fs:SetPoint("RIGHT", anchor, "LEFT", anchor == self.toggle and -6 or -12, 0)
    Paint(li.mark, it.color)
    li.mark:SetSize(it.dash and 10 or 8, it.dash and 2 or 8)
    li.mark:ClearAllPoints()
    li.mark:SetPoint("RIGHT", li.fs, "LEFT", -4, 0)
    li.mark:Show()
    li.fs:Show()
    anchor = li.mark
    used = used + (li.fs:GetStringWidth() or 40) + 24
  end
  self.titleFs:SetWidth(math.max(60, self.w - 2 * PAD - TOGGLE_W - used))
end

function Chart:SetEmpty(text)
  self.empty:SetText(text or "Sem dados no periodo")
  self.empty:Show()
end

---------------------------------------------------------------------------
-- Mouse dos graficos de linha e de pontos
---------------------------------------------------------------------------
function Chart:HideCross()
  self.vline:Hide()
  self.ring:Hide()
  self.dot:Hide()
end

-- marcador no ponto com o mouse (e a linha vertical, nos de linha)
function Chart:ShowCross(x, y, color, vertical)
  if vertical then
    self.vline:ClearAllPoints()
    self.vline:SetPoint("BOTTOMLEFT", self.plot, "BOTTOMLEFT", x, 0)
    self.vline:SetHeight(self.ph)
    self.vline:Show()
  else
    self.vline:Hide()
  end
  self.ring:ClearAllPoints()
  self.ring:SetPoint("CENTER", self.plot, "BOTTOMLEFT", x, y)
  self.ring:Show()
  Paint(self.dot, color)
  self.dot:ClearAllPoints()
  self.dot:SetPoint("CENTER", self.plot, "BOTTOMLEFT", x, y)
  self.dot:Show()
end

-- liga a camada do mouse: find(cx, cy) -> ponto, x, y, cor, linha vertical;
-- tip(tt, ponto) monta a dica; onClick(ponto) no clique
function Chart:Hover(find, tip, onClick)
  local o = self.overlay
  self.find, self.tipFn, self.clickFn, self.hot = find, tip, onClick, nil
  o:EnableMouse(true)
  o:SetScript("OnEnter", function() o:SetScript("OnUpdate", function() self:UpdateHover() end) end)
  o:SetScript("OnLeave", function()
    o:SetScript("OnUpdate", nil)
    self.hot = nil
    self:HideCross()
    GameTooltip:Hide()
  end)
  o:SetScript("OnMouseUp", function() if self.hot and self.clickFn then self.clickFn(self.hot) end end)
end

function Chart:StopHover()
  local o = self.overlay
  o:EnableMouse(false)
  o:SetScript("OnUpdate", nil)
  o:SetScript("OnEnter", nil)
  o:SetScript("OnLeave", nil)
  o:SetScript("OnMouseUp", nil)
  self.find, self.hot = nil, nil
  self:HideCross()
end

function Chart:UpdateHover()
  if not self.find then return end
  local p, px, py, color, vertical = self.find(Cursor(self.plot))
  if p == self.hot then return end
  self.hot = p
  if not p then
    self:HideCross()
    GameTooltip:Hide()
    return
  end
  self:ShowCross(px, py, color, vertical)
  GameTooltip:SetOwner(self.overlay, "ANCHOR_NONE")
  GameTooltip:ClearAllPoints()
  local right = px < self.pw / 2 -- a dica vai pro lado com mais espaco
  GameTooltip:SetPoint(right and "BOTTOMLEFT" or "BOTTOMRIGHT", self.plot, "BOTTOMLEFT",
    px + (right and TIP_GAP or -TIP_GAP), math.min(py + TIP_GAP, self.ph))
  self.tipFn(GameTooltip, p)
  GameTooltip:Show()
end

-- ponto mais perto do mouse no eixo x (todas as series)
function Chart:NearestX(series, X, Y, cx)
  local best, bestD, bestS
  for _, s in ipairs(series) do
    for _, p in ipairs(s.points) do
      if not p.skip then
        local d = math.abs(X(p.hx or p.x) - cx)
        if not bestD or d < bestD then best, bestD, bestS = p, d, s end
      end
    end
  end
  if not best then return nil end
  best.series = bestS
  return best, X(best.hx or best.x), Y(best.y), bestS.color, true
end

-- ponto mais perto do mouse (ate HIT_R pixels)
function Chart:NearestXY(points, cx, cy)
  local best, bestD
  for _, p in ipairs(points) do
    local dx, dy = p.px - cx, p.py - cy
    local d = dx * dx + dy * dy
    if d <= HIT_R * HIT_R and (not bestD or d < bestD) then best, bestD = p, d end
  end
  if not best then return nil end
  return best, best.px, best.py, best.color, false
end

---------------------------------------------------------------------------
-- Tipos de grafico
---------------------------------------------------------------------------
-- apaga o desenho anterior (o que for reaproveitado volta a aparecer)
function Chart:Clear()
  for kind, pool in pairs(self.pools) do
    for i = 1, #pool do
      pool[i]:Hide()
      if kind == "hit" then pool[i].d = nil end
    end
    self.used[kind] = 0
  end
  self.empty:Hide()
  self.onClick = nil
  self:StopHover()
end

-- colunas, na ordem dos dados. data[i] = { label, value, tip(tt), color }.
-- opts = { fmt (eixo e rotulos), signed (verde-agua pra cima, vermelho pra
-- baixo), color, empty (texto sem dados), onClick(d) }. Rotulo de valor so
-- no maior e no pior, nao em toda barra
function Chart:Columns(data, opts)
  opts = opts or {}
  self:Clear()
  self:SetMargins(AXIS_W, AXIS_H)
  local lo, hi, any = 0, 0, false
  for _, d in ipairs(data) do
    lo, hi = math.min(lo, d.value), math.max(hi, d.value)
    if d.value ~= 0 then any = true end
  end
  if not any then self:SetEmpty(opts.empty) return end
  local fmt = opts.fmt or MoneyShort
  local Y = self:YAxis(lo, hi, fmt)
  local n = #data
  local band = self.pw / n
  local bw = math.max(1, math.min(BAR_MAX, band - BAR_GAP))
  local y0 = Y(0)
  local every = math.max(1, math.ceil(n * X_LABEL_W / self.pw))
  local maxI, minI
  for i, d in ipairs(data) do
    local x = (i - 1) * band
    if d.value ~= 0 then
      local color = d.color or (opts.signed and (d.value > 0 and COLORS.up or COLORS.down)) or opts.color
        or COLORS.blue
      local y1 = Y(d.value)
      self:Bar(x + (band - bw) / 2, math.min(y0, y1), bw, math.abs(y1 - y0), color, d.value > 0, true)
      if d.value > 0 and (not maxI or d.value > data[maxI].value) then maxI = i end
      if d.value < 0 and (not minI or d.value < data[minI].value) then minI = i end
    end
    self:Hit(x, 0, band, self.ph, d)
    if (i - 1) % every == 0 then self:Label(d.label, x + band / 2, -LABEL_GAP, "TOP") end
  end
  if maxI then
    self:Label(fmt(data[maxI].value), (maxI - 0.5) * band, math.min(Y(data[maxI].value) + 2, self.ph - 10),
      "BOTTOM", VALUE_LABEL)
  end
  if minI then
    self:Label(fmt(data[minI].value), (minI - 0.5) * band, math.max(Y(data[minI].value) - 2, 10), "TOP", VALUE_LABEL)
  end
  self.onClick = opts.onClick
end

-- barra deitada em pedacos (valores positivos), 2 px entre eles; a ponta
-- suavizada fica no ultimo. parts = { { v, color } }
function Chart:StackBar(parts, X, y, h)
  local last
  for j, p in ipairs(parts) do
    if p.v > 0 then last = j end
  end
  local acc = 0
  for j, p in ipairs(parts) do
    if p.v > 0 then
      local xa, xb = X(acc), X(acc + p.v)
      if j == last then
        self:Bar(xa, y, xb - xa, h, p.color, true, false)
      else
        self:Rect(xa, y, math.max(1, xb - xa - BAR_GAP), h, p.color)
      end
      acc = acc + p.v
    end
  end
end

-- barras deitadas, de cima pra baixo na ordem dos dados. data[i] = {
-- label, value, tip(tt), color, parts (barra em pedacos, StackBar) }.
-- opts = { fmt, signed, color, labelW, empty, onClick, split = { after,
-- label } (linha tracejada depois da barra "after", com etiqueta) }. O
-- valor fica na ponta da barra (prejuizo: do lado do zero)
function Chart:HBars(data, opts)
  opts = opts or {}
  self:Clear()
  self:SetMargins(opts.labelW or HBAR_LABEL_W, AXIS_H)
  local lo, hi = 0, 0
  for _, d in ipairs(data) do lo, hi = math.min(lo, d.value), math.max(hi, d.value) end
  if lo == 0 and hi == 0 then self:SetEmpty(opts.empty) return end
  local fmt = opts.fmt or MoneyShort
  local X = self:XAxis(lo, hi + (hi > 0 and (hi - lo) * 0.2 or 0), fmt) -- folga pro valor na ponta
  local n = #data
  local band = self.ph / n
  local bh = math.max(4, math.min(HBAR_MAX, band - 4))
  local x0 = X(0)
  for i, d in ipairs(data) do
    local top = self.ph - (i - 1) * band
    local cy = top - band / 2
    local x1 = X(d.value)
    if d.parts then
      self:StackBar(d.parts, X, cy - bh / 2, bh)
    elseif d.value ~= 0 then
      local color = d.color or (opts.signed and (d.value > 0 and COLORS.up or COLORS.down)) or opts.color
        or COLORS.blue
      self:Bar(math.min(x0, x1), cy - bh / 2, math.abs(x1 - x0), bh, color, d.value > 0, false)
    end
    self:Label(d.label, -8, cy, "RIGHT", { font = "body", color = COLORS.text, width = self.left - 14,
      justify = "RIGHT" })
    self:Label(fmt(d.value), (d.value >= 0 and x1 or x0) + 4, cy, "LEFT", VALUE_LABEL)
    self:Hit(-(self.left - 4), top - band, self.pw + self.left - 4, band, d)
  end
  local split = opts.split
  if split and split.after >= 0 and split.after < n then
    local y = self.ph - split.after * band
    self:Dash(y, COLORS.up)
    self:Tag(split.label, y)
  end
  self.onClick = opts.onClick
end

-- desenha uma serie de linha (ou degraus, com o fundo clarinho ate a base)
function Chart:DrawSeries(s, X, Y, y0)
  local prevX, prevY, prevV
  for _, p in ipairs(s.points) do
    local px, py = X(p.x), Y(p.y)
    if prevX then
      local c = s.color
      if s.signed then c = prevV >= 0 and COLORS.up or COLORS.down end
      if s.step then
        if s.area then
          self:Rect(prevX, math.min(y0, prevY), px - prevX, math.abs(prevY - y0), c, AREA_ALPHA, "BORDER")
        end
        self:Seg(prevX, prevY, px, prevY, c)
        self:Seg(px, prevY, px, py, c)
      else
        self:Seg(prevX, prevY, px, py, c)
      end
    end
    if s.dots and not p.skip then self:Dot(px, py, s.color) end
    prevX, prevY, prevV = px, py, p.y
  end
end

-- linhas no tempo. series[i] = { name, color, points = { { x, y, hx, skip } },
-- step (degraus), area, signed (cor pelo sinal do valor), dots }. hx = onde
-- o mouse acha o ponto (padrao x); skip = ponto so pro desenho. opts = {
-- x0, x1 (periodo), fmt (eixo y), refs = { { y, label, color } }, refFmt,
-- zero (eixo inclui o zero), empty, tip(tt, ponto) }
function Chart:Lines(series, opts)
  opts = opts or {}
  self:Clear()
  self:SetMargins(AXIS_W, AXIS_H)
  local lo, hi, any = math.huge, -math.huge, false
  for _, s in ipairs(series) do
    for _, p in ipairs(s.points) do lo, hi, any = math.min(lo, p.y), math.max(hi, p.y), true end
  end
  if not any then self:SetEmpty(opts.empty) return end
  for _, r in ipairs(opts.refs or {}) do
    if r.y then lo, hi = math.min(lo, r.y), math.max(hi, r.y) end
  end
  if opts.zero then lo, hi = math.min(lo, 0), math.max(hi, 0) end
  local pad = (hi - lo) * Y_PAD
  if pad == 0 then pad = math.max(1, math.abs(hi) * 0.1) end
  local yLo = lo - pad
  if lo >= 0 and yLo < 0 then yLo = 0 end -- valor que nunca e negativo: o eixo para no zero
  local fmt = opts.fmt or MoneyShort
  local Y = self:YAxis(yLo, hi + pad, fmt)
  local x0, x1 = opts.x0, opts.x1
  if x1 <= x0 then x1 = x0 + 1 end
  local pw = self.pw
  local function X(x) return (x - x0) / (x1 - x0) * pw end
  self:TimeAxis(x0, x1, X)
  local y0 = Y(math.max(self.ya, math.min(self.yb, 0)))
  for _, s in ipairs(series) do self:DrawSeries(s, X, Y, y0) end
  self:RefLines(opts.refs, Y, opts.refFmt or fmt)
  if opts.tip then self:Hover(function(cx) return self:NearestX(series, X, Y, cx) end, opts.tip) end
end

-- pontos com o eixo x em escala log (giro vai de 0,01 a 100 por hora).
-- points[i] = { x, y, label, rank, color, tip(tt, p) }. opts = { xFmt,
-- yFmt, refs, refFmt, empty, labelTop (nome nos pontos de rank ate n),
-- tip(tt, p), onClick(p) }
function Chart:Scatter(points, opts)
  opts = opts or {}
  self:Clear()
  self:SetMargins(AXIS_W, AXIS_H)
  if #points == 0 then self:SetEmpty(opts.empty) return end
  local function LX(v) return log10(math.max(v, LOG_MIN)) end
  local xlo, xhi, ylo, yhi = math.huge, -math.huge, 0, 0
  for _, p in ipairs(points) do
    xlo, xhi = math.min(xlo, LX(p.x)), math.max(xhi, LX(p.x))
    ylo, yhi = math.min(ylo, p.y), math.max(yhi, p.y)
  end
  for _, r in ipairs(opts.refs or {}) do
    if r.y then ylo, yhi = math.min(ylo, r.y), math.max(yhi, r.y) end
  end
  local Y = self:YAxis(ylo, yhi + (yhi - ylo) * Y_PAD, opts.yFmt)
  local a, b = math.floor(xlo), math.ceil(xhi)
  if b <= a then b = a + 1 end
  local pw = self.pw
  local function X(v) return (LX(v) - a) / (b - a) * pw end
  for k = a, b do
    local x = (k - a) / (b - a) * pw
    self:Rect(x, 0, 1, self.ph, COLORS.grid, nil, "BACKGROUND")
    self:Label(opts.xFmt(10 ^ k), x, -LABEL_GAP, "TOP")
  end
  self:RefLines(opts.refs, Y, opts.refFmt or opts.yFmt)
  for _, p in ipairs(points) do
    p.px, p.py = X(p.x), Y(p.y)
    self:Dot(p.px, p.py, p.color)
    if p.label and p.rank and p.rank <= (opts.labelTop or 0) then
      self:Label(p.label, p.px + MARK, p.py, "LEFT", { font = "small", width = POINT_LABEL_W, justify = "LEFT" })
    end
  end
  self:Hover(function(cx, cy) return self:NearestXY(points, cx, cy) end, opts.tip, opts.onClick)
end

---------------------------------------------------------------------------
-- Tabela (os numeros do grafico)
---------------------------------------------------------------------------
function Chart:CreateTable()
  local f = self.frame
  local w = self.tableW
  self.tHead = CreateFrame("Frame", nil, f)
  self.tHead:SetPoint("TOPLEFT", PAD, -HEAD_H)
  self.tHead:SetSize(w, TABLE_ROW_H)
  self.tHeadCells = {}
  self.tScroll = Theme.ScrollFrame(f)
  self.tScroll:SetPoint("TOPLEFT", PAD, -(HEAD_H + TABLE_ROW_H + 2))
  self.tScroll:SetPoint("BOTTOMRIGHT", -(PAD + Theme.SCROLL_SPACE), PAD)
  self.tChild = CreateFrame("Frame", nil, self.tScroll)
  self.tChild:SetSize(w, 10)
  self.tScroll:SetScrollChild(self.tChild)
  self.tRowsUI = {}
end

-- celulas de uma linha da tabela, nas larguras das colunas
local function FillCells(cells, parent, cols, values, font)
  local x = 0
  for i, col in ipairs(cols) do
    local fs = cells[i]
    if not fs then
      fs = Text(parent, font)
      cells[i] = fs
    end
    fs:SetWidth(col.width)
    fs:SetJustifyH(col.justify or "LEFT")
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", parent, "LEFT", x, 0)
    fs:SetText(values[i] or "")
    fs:Show()
    x = x + col.width + TABLE_COL_GAP
  end
  for i = #cols + 1, #cells do cells[i]:Hide() end
end

function Chart:RenderTable()
  if not self.tScroll then self:CreateTable() end
  local cols, rows = self.tCols or {}, self.tRows or {}
  local titles = {}
  for i, col in ipairs(cols) do titles[i] = col.title:upper() end
  FillCells(self.tHeadCells, self.tHead, cols, titles, "label")
  for r, values in ipairs(rows) do
    local ui = self.tRowsUI[r]
    if not ui then
      ui = CreateFrame("Frame", nil, self.tChild)
      ui:SetHeight(TABLE_ROW_H)
      Theme.AddStripe(ui)
      ui.cells = {}
      self.tRowsUI[r] = ui
    end
    ui:ClearAllPoints()
    ui:SetPoint("TOPLEFT", 0, -(r - 1) * TABLE_ROW_H)
    ui:SetPoint("RIGHT", self.tChild, "RIGHT")
    Theme.SetStripe(ui, r)
    FillCells(ui.cells, ui, cols, values, "body")
    ui:Show()
  end
  for r = #rows + 1, #self.tRowsUI do self.tRowsUI[r]:Hide() end
  self.tChild:SetHeight(math.max(10, #rows * TABLE_ROW_H))
  self.tScroll.Sync()
end

-- cols = { { title, width, justify } } (somadas, com TABLE_COL_GAP entre
-- elas, cabem em chart.tableW); rows = { { texto, ... } }
function Chart:SetTable(cols, rows)
  self.tCols, self.tRows = cols, rows
  if self.tableMode then self:RenderTable() end
end

function Chart:ShowTable(on)
  self.tableMode = on
  self.toggle:SetText(on and "Grafico" or "Tabela")
  Toggle(self.plot, not on)
  Toggle(self.labels, not on)
  if on then
    self:RenderTable()
    self.tHead:Show()
    self.tScroll:Show()
    self.tScroll.Sync()
  elseif self.tScroll then
    self.tHead:Hide()
    self.tScroll:Hide()
    self.tScroll.ScrollBar:Hide()
  end
end

---------------------------------------------------------------------------
-- grafico novo num cartao w x h (posicione com chart.frame:SetPoint).
-- chart.tableW = largura das colunas da tabela
local function NewChart(parent, w, h, title, sub)
  local c = setmetatable({ w = w, h = h, legendItems = {}, tableW = w - 2 * PAD - Theme.SCROLL_SPACE,
    pools = { tex = {}, line = {}, text = {}, hit = {} }, used = { tex = 0, line = 0, text = 0, hit = 0 } }, Chart)
  local f = Theme.Card(parent, w, h)
  c.frame = f
  local base = f:GetFrameLevel()
  c.titleFs = Text(f, "head", "LEFT", w - 2 * PAD - TOGGLE_W)
  c.titleFs:SetPoint("TOPLEFT", PAD, -PAD)
  c.subFs = Text(f, "small", "LEFT", w - 2 * PAD)
  c.subFs:SetPoint("TOPLEFT", PAD, -(PAD + 15))
  c:SetTitle(title, sub)
  c.toggle = Theme.Button(f, "Tabela", TOGGLE_W, 20, "ghost")
  c.toggle:SetPoint("TOPRIGHT", -6, -6)
  c.toggle:SetScript("OnClick", function() c:ShowTable(not c.tableMode) end)
  Theme.SimpleTip(c.toggle, "Tabela", "Mostra os numeros do grafico numa tabela; clique de novo pra voltar ao "
    .. "grafico.")
  -- camadas: desenho, rotulos por cima das barras, mouse por cima de tudo
  c.plot = CreateFrame("Frame", nil, f)
  c.plot:SetFrameLevel(base + 1)
  c.labels = CreateFrame("Frame", nil, f)
  c.labels:SetAllPoints(f)
  c.labels:SetFrameLevel(base + 3)
  c.overlay = CreateFrame("Frame", nil, c.plot)
  c.overlay:SetAllPoints(c.plot)
  c.overlay:SetFrameLevel(base + 4)
  c.vline = Fill(c.overlay, "OVERLAY", COLORS.text2)
  c.vline:SetWidth(1)
  c.vline:SetAlpha(0.6)
  c.ring = Fill(c.overlay, "OVERLAY", COLORS.surface, 1)
  c.ring:SetSize(HOVER_MARK + 2 * RING, HOVER_MARK + 2 * RING)
  c.dot = Fill(c.overlay, "OVERLAY", COLORS.text, 2)
  c.dot:SetSize(HOVER_MARK, HOVER_MARK)
  c:HideCross()
  c.empty = Text(c.labels, "small", "CENTER")
  c.empty:SetPoint("CENTER", c.plot, "CENTER")
  c.empty:Hide()
  c:SetMargins(AXIS_W, AXIS_H)
  return c
end

NS.ChartKit = { New = NewChart }
