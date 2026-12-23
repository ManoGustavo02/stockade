-- a mesa de guerra para o guia do GitHub (LANG = en ou pt pela variável de ambiente STK_LANG)
SERVER_NAME = "Stockade"
assert(loadstring((PYCENA:gsub("xXx_Cavaleiro_2013_xXx", "Rowan"):gsub("Fulano da Silva Sauro Pereira", "Wendel"):gsub("Mano Fulano", "Gustavo"))))()
LOBBY()
SK.LobbyUI.Open()
Settle(8)
Shot("table_" .. (LANG or "pt"))
