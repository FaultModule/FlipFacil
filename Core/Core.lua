-- FlipFacil: ajuda a lucrar no leilao do WoW Forever
-- Aprende os precos enquanto voce navega no leilao e mostra:
--   * valor de desencanto no tooltip de itens verdes e azuis
--   * comparacao Lesser x Greater das essencias  (/ff)
--   * conta tecido -> Bolt                        (/ff)
--   * lucro das receitas favoritas de qualquer profissao, ex: minerio ->
--     barra (/ff receitas)
--
-- Organizacao: cada arquivo cuida de uma coisa (veja a ordem no .toc) e
-- todos dividem a tabela NS (o "..." que o WoW passa pra cada arquivo do
-- addon). Cada arquivo publica no fim o que os outros usam (NS.Nome = Nome)
-- e pega no comeco o que vem de arquivos carregados antes
-- (local Nome = NS.Nome). O que vem de arquivo carregado depois e chamado
-- como NS.Nome(...), so na hora de usar.
local ADDON_NAME, NS = ...

-- cores do texto (chat e janelas; UI/Theme.lua monta a paleta a partir delas)
NS.BRAND = "|cff2ee6a6" -- verde do FlipFacil
NS.GOOD = "|cff26a69a"  -- resultado bom (10% ou mais), lucro, alta
NS.MID = "|cffe3b341"   -- resultado fraco (3% ou mais), aviso
NS.BAD = "|cffef5350"   -- resultado ruim (abaixo de 3%), prejuizo, queda
NS.GRAY = "|cff8b949e"  -- texto cinza
NS.END = "|r"           -- fim da cor
NS.PREFIX = NS.BRAND .. "FlipFacil|r: "
NS.STALE = 60 * 60 -- preco com mais de 1 hora = antigo
NS.CLOCK = "|TInterface\\Icons\\INV_Misc_PocketWatch_01:12:12|t "

-- estado da sessao que mais de um arquivo le ou muda
NS.State = {
  ahOpen = false, -- leilao aberto
  scan = nil,     -- pesquisa automatica em andamento (Scan.lua)
  pendingFocus = nil, -- profissao aberta pelo botao "Ler" da janela Receitas
}

-- FlipFacilDB so existe depois do ADDON_LOADED. Cada arquivo que usa o
-- banco guarda uma copia local da referencia:
--   local DB
--   NS.OnDBReady(function(db) DB = db end)
local dbListeners = {}

function NS.OnDBReady(fn)
  dbListeners[#dbListeners + 1] = fn
  if NS.db then fn(NS.db) end
end

function NS.SetDB(db)
  NS.db = db
  for _, fn in ipairs(dbListeners) do fn(db) end
end

function NS.Say(msg) print(NS.PREFIX .. msg) end
