-- FlipFacil: comandos /ff
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local NAMES, BuildReport, Catalog, FavKey = NS.NAMES, NS.BuildReport, NS.Catalog, NS.FavKey
local FindRecipeBySpell, GetRecipe, ItemName = NS.FindRecipeBySpell, NS.GetRecipe, NS.ItemName
local Money, NameOf, ParseBuyArgs = NS.Money, NS.NameOf, NS.ParseBuyArgs
local RecipesUsing, RefreshAll = NS.RecipesUsing, NS.RefreshAll
local RefreshSellHelper, RefreshWindow = NS.RefreshSellHelper, NS.RefreshWindow
local RegisterPurchase, ResetWindowPosition = NS.RegisterPurchase, NS.ResetWindowPosition
local Say, ShowExportWindow = NS.Say, NS.ShowExportWindow
local ShowPicker, ShowWindow, StartScan = NS.ShowPicker, NS.ShowWindow, NS.StartScan
local TargetSell, ToggleBuyHelper, ToggleCharts = NS.TargetSell, NS.ToggleBuyHelper, NS.ToggleCharts
local ToggleFav, ToggleLedger = NS.ToggleFav, NS.ToggleLedger
local ToggleLeveler, TogglePicker, ToggleWindow = NS.ToggleLeveler, NS.TogglePicker, NS.ToggleWindow
local UpdateMinimapButton = NS.UpdateMinimapButton

---------------------------------------------------------------------------
-- Comandos
---------------------------------------------------------------------------
-- /ff fav [item]: (des)favorita a receita que faz o item. Se o item for
-- material de uma receita so (ex: minerio), favorita essa receita. Se
-- nenhuma receita conhecida usa o item, acompanha so o preco dele.
local function FavCommand(arg)
  if arg == "" then ShowPicker() return end
  local id = tonumber(arg:match("item:(%d+)"))
  local r = id and GetRecipe(id)
  if not r and not id then
    local spell = tonumber(arg:match("enchant:(%d+)") or arg:match("spell:(%d+)"))
    r = spell and FindRecipeBySpell(spell)
    if not r and spell then
      Say("receita ainda nao importada - abra a janela dessa profissao uma vez.")
      return
    end
  end
  local gather = id and Catalog().isGather[id]
  if not r and id then
    local uses = RecipesUsing(id)
    if #uses == 1 then
      r = uses[1]
    elseif #uses > 1 and not gather then -- erva, minerio...: acompanha o preco (abaixo)
      local names = {}
      for i = 1, math.min(6, #uses) do names[i] = NameOf(uses[i].out, uses[i].n) end
      Say("esse item e material de varias receitas: " .. table.concat(names, ", ")
        .. ". Escolha na janela Receitas ou use /ff fav [produto].")
      return
    end
  end
  if r then
    local on = ToggleFav(FavKey(r))
    Say(NameOf(r.out, r.n) .. (on and " adicionado aos favoritos." or " removido dos favoritos."))
  elseif id then
    -- item de coleta, ou nenhuma receita conhecida usa ou faz o item:
    -- acompanha so o preco
    if DB.watch[id] then
      DB.watch[id] = nil
      Say("parei de acompanhar o preco desse item.")
    else
      DB.watch[id] = arg:match("%[(.-)%]") or ItemName(id) or true
      Say(gather and "vou acompanhar o preco desse item de coleta (secao OUTROS)."
        or ("nenhuma receita conhecida usa ou faz esse item: vou acompanhar so o preco (secao OUTROS). "
        .. "Se ele e de alguma profissao, abra a janela dela uma vez pra importar as receitas."))
    end
  else
    Say("uso: /ff fav [item]  (shift-clique o item ou a receita no comando)")
    return
  end
  RefreshAll()
end

-- /ff receita [2] [Produto] = 5 [Material A] 2 [Material B]
-- numero antes de cada material = quantidade; antes do produto = quantos
-- a receita faz (opcional, padrao 1)
local RECIPE_USAGE = "uso: /ff receita [Produto] = 2 [Material] 1 [Outro material]"
  .. "  (shift-clique os itens; o numero antes de cada item e a quantidade)"

local function AddManualRecipe(arg)
  local items = {}
  local s = arg:gsub("|c[^|]*", ""):gsub("|r", "")
  s = s:gsub("|Hitem:(%d+)[^|]*|h%[(.-)%]|h", function(id, name)
    items[#items + 1] = { id = tonumber(id), n = name }
    return " @" .. #items .. " "
  end)
  local left, right = s:match("^(.-)=(.*)$")
  if not left then return RECIPE_USAGE end
  local made, pidx = left:match("(%d*)%s*[xX]?%s*@(%d+)")
  local prod = pidx and items[tonumber(pidx)]
  local mats, parts = {}, {}
  for q, idx in right:gmatch("(%d*)%s*[xX]?%s*@(%d+)") do
    local it = items[tonumber(idx)]
    if it then
      local qty = math.max(1, tonumber(q) or 1)
      mats[#mats + 1] = { id = it.id, n = it.n, q = qty }
      parts[#parts + 1] = qty .. "x " .. it.n
    end
  end
  if not prod or #mats == 0 then return RECIPE_USAGE end
  made = math.max(1, tonumber(made) or 1)
  DB.recipes[prod.id] = { prof = "Manual", out = prod.id, n = prod.n, made = made,
    mats = mats, src = "manual", t = time() }
  DB.favs[prod.id] = true
  return "receita criada e favoritada: " .. (made > 1 and (made .. "x ") or "") .. prod.n
    .. " = " .. table.concat(parts, " + ")
end

local function Help()
  Say("comandos:")
  Say("  /ff  - abre/fecha a janela")
  Say("  /ff pesquisar  - pesquisa todos os itens (com o leilao aberto)")
  Say("  /ff pesquisar fav  - pesquisa so os itens dos favoritos")
  Say("  /ff pesquisar essencias|tecidos|pos|compras|outros|barato  - atualiza so aquela secao "
    .. "(barato = MATERIAL BARATO)")
  Say("  /ff receitas  - receitas de todas as profissoes + ervas, minerios, couros e peixes "
    .. "(Pesquisar lista ve o lucro)")
  Say("  /ff fav [item]  - (des)favorita a receita do item (ex: um minerio); erva e afins: acompanha o preco")
  Say("  /ff receita [Produto] = 2 [Material] 1 [Outro]  - cria receita na mao")
  Say("  /ff upar  - quanto custa upar uma profissao ate 300 (rota, lista de compras)")
  Say("  /ff extrato  - quanto gastou, quanto voltou das vendas e o saldo (verde/vermelho)")
  Say("  /ff graficos  - graficos: resultado por dia, lucro por item, preco e livro de ofertas, lucro x giro, "
    .. "horarios de venda")
  Say("  /ff limparextrato  - apaga o extrato e conta do zero a partir de agora")
  Say("  /ff limparreceitas  - apaga as receitas importadas (favoritos ficam)")
  Say("  /ff chat  - mostra o relatorio no chat")
  Say("  /ff log  - abre o historico de pesquisas em CSV, pronto pra copiar")
  Say("  /ff taxa N  - taxa do leilao em % (agora: " .. (DB.fee or 0) .. ")")
  Say("  /ff margem N  - lucro minimo em % para 'compre ate' (agora: " .. (DB.margin or 15) .. ")")
  Say("  /ff reset  - volta a janela para o canto direito")
  Say("  /ff minimapa  - mostra/esconde o botao no minimapa")
  Say("  /ff venda  - liga/desliga a ajuda na aba Vender do leilao (custo, minimo, preco sugerido)")
  Say("  /ff compra  - liga/desliga a ajuda na aba Comprar do leilao (preco maximo, dias pra vender)")
  Say("  /ff limpar  - apaga os precos guardados, as medias de 7 dias e as medicoes de vendas (giro)")
  Say("  /ff limparlog  - apaga o historico de pesquisas")
  Say("  /ff comprei [item] preco [qtd]  - registra o preco que voce pagou")
  Say("  /ff vendi [item]  - remove o registro de compra desse item")
  Say("  /ff limparcompras  - apaga todos os registros de compra")
end

local PCT_MAX = 100 -- taxa e margem: abaixo disso

SLASH_FLIPFACIL1 = "/ff"
SLASH_FLIPFACIL2 = "/flipfacil"
SlashCmdList.FLIPFACIL = function(msg)
  if not DB then return end
  -- nao usa lower() no msg inteiro: o link do item (|H...|h) diferencia maiusculas/minusculas
  local cmdRaw, arg = (msg or ""):match("^(%S*)%s*(.-)$")
  local cmd = cmdRaw:lower()
  if cmd == "" then
    ToggleWindow()
  elseif cmd == "pesquisar" then
    -- "fav" = botao Pesquisar favoritos; o resto = uma secao so
    local what = ({
      [""] = "tudo", tudo = "tudo", fav = "favoritos", favoritos = "favoritos",
      essencias = "ess", essencia = "ess", tecidos = "bolt", tecido = "bolt", bolt = "bolt",
      pos = "dust", po = "dust", compras = "buy", outros = "watch", flip = "flip",
      barato = "flip", material = "flip", media = "flip", -- media: nome antigo da secao
    })[arg:lower():match("^%S*")]
    if what then
      ShowWindow() StartScan(what)
    else
      Say("uso: /ff pesquisar [fav | essencias | tecidos | pos | compras | outros | barato]")
    end
  elseif cmd == "receitas" then
    TogglePicker()
  elseif cmd == "fav" or cmd == "favorito" then
    FavCommand(arg)
  elseif cmd == "receita" then
    Say(AddManualRecipe(arg)) RefreshAll()
  elseif cmd == "minimapa" then
    DB.ui.minimapHide = (not DB.ui.minimapHide) or nil
    UpdateMinimapButton()
    Say(DB.ui.minimapHide and "botao do minimapa escondido (/ff minimapa mostra de novo)."
      or "botao do minimapa visivel.")
  elseif cmd == "upar" then
    ToggleLeveler()
  elseif cmd == "extrato" then
    ToggleLedger()
  elseif cmd == "graficos" or cmd == "grafico" or cmd == "charts" then
    ToggleCharts()
  elseif cmd == "limparextrato" then
    -- comeca do zero. Venda que ja tinha comprador (dinheiro a caminho) fica
    -- marcada: quando o dinheiro chegar, aparece mas nao conta no saldo (o
    -- custo dela foi apagado junto)
    local keep = {}
    for _, e in ipairs(DB.ledger) do
      if e.k == "receber" then
        e.pre = true
        keep[#keep + 1] = e
      end
    end
    DB.ledger = keep
    DB.ledgerFrom = time()
    Say("extrato apagado: conta do zero a partir de agora (vendas de antes nao entram no saldo).")
    RefreshAll()
  elseif cmd == "limparreceitas" then
    DB.recipes, DB.spells = {}, {}
    Say("receitas importadas apagadas (os favoritos ficam; abra a profissao de novo pra reimportar).")
    RefreshAll()
  elseif cmd == "chat" then
    for _, line in ipairs(BuildReport()) do Say(line) end
  elseif cmd == "log" then
    ShowExportWindow()
  elseif cmd == "taxa" or cmd == "margem" then
    -- mesmo limite das caixas da janela: 0 a 99 (taxa de 100% zera a venda
    -- e quebra as contas)
    local v = tonumber(((arg or ""):gsub(",", ".")))
    if not v or v < 0 or v >= PCT_MAX then
      Say("uso: /ff " .. cmd .. " N  (N de 0 a " .. (PCT_MAX - 1) .. ")")
    else
      if cmd == "taxa" then DB.fee = v else DB.margin = v end
      Say((cmd == "taxa" and "taxa do leilao" or "margem minima") .. " agora e " .. v .. "%")
      RefreshAll()
      RefreshSellHelper()
    end
  elseif cmd == "reset" then
    ResetWindowPosition()
  elseif cmd == "limpar" then
    DB.prices, DB.byName, DB.depth, DB.sales, DB.market = {}, {}, {}, {}, {}
    Say("precos, medias de 7 dias e medicoes de vendas (giro) apagados.")
    RefreshAll()
    RefreshSellHelper()
  elseif cmd == "venda" then
    DB.ui.sellHelpOff = (not DB.ui.sellHelpOff) or nil
    Say(DB.ui.sellHelpOff and "ajuda na hora de anunciar desligada (/ff venda liga de novo)."
      or "ajuda na hora de anunciar ligada: aparece embaixo do leilao, na aba Vender, com um item.")
    RefreshSellHelper()
  elseif cmd == "compra" then
    Say(ToggleBuyHelper() and "ajuda na hora de comprar ligada: aparece embaixo do leilao, com um item aberto "
      .. "na aba Comprar." or "ajuda na hora de comprar desligada (/ff compra liga de novo).")
  elseif cmd == "limparlog" then
    DB.history = {} Say("historico de pesquisas apagado.")
  elseif cmd == "comprei" then
    local id, name, price, qty = ParseBuyArgs(arg)
    if not id or not price or price <= 0 then
      Say("uso: /ff comprei [item] precoUnitario [quantidade]  (shift-clique o item no comando)")
    else
      name = name or ItemName(id) or NAMES[id]
      local p = RegisterPurchase(id, name, price, qty)
      Say(string.format("%s: custo medio %s x%d  ->  venda minima %s",
        name or tostring(id), Money(p.unit), p.qty, Money(TargetSell(p.unit))))
      RefreshWindow()
    end
  elseif cmd == "vendi" then
    local id = tonumber(arg:match("item:(%d+)"))
    if id and DB.purchases[id] then
      DB.purchases[id] = nil
      Say("registro de compra removido.")
      RefreshWindow()
    else
      Say("uso: /ff vendi [item]  (shift-clique o item; precisa ter um registro de compra)")
    end
  elseif cmd == "limparcompras" then
    DB.purchases = {} Say("registros de compra apagados.") RefreshWindow()
  else
    Help()
  end
end
