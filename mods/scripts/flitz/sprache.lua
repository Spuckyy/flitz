-- Deutsch und Englisch. Im Code steht überall der deutsche Text, englisch.lua kennt zu jedem den englischen.
-- U("Fahrt mit %s", name) übersetzt den Satz und auch jeden Teil, der selbst ein bekannter Text ist.
-- Ein Text darf auch eine Liste sein, {"Fahrt mit %s", name}: so wird er gespeichert und erst beim Anzeigen übersetzt.
local EN = {}  -- englisch.lua ist groß und wird erst geladen, wenn jemand Englisch braucht
local U = {en = false, wahl = "auto", spiel = nil}  -- wahl: "auto", "de" oder "en". spiel: was das Spiel gerade zeigt, nil vor der ersten Frage

-- Englisch schreibt 21% ohne Lücke
local function ende(t) return U.en and type(t) == "string" and t:find("%d %%") and t:gsub("(%d) %%", "%1%%") or t end

function U.text(t, ...)
  if type(t) == "table" then return U.text(table.unpack(t)) end
  if U.en then t = EN[t] or t end
  local n = select("#", ...)
  if n == 0 then return (ende(t)) end
  local a = {...}
  for i = 1, n do
    local v = a[i]
    if type(v) == "table" or type(v) == "string" and U.en then a[i] = U.text(v) end
  end
  return (ende(t:format(table.unpack(a, 1, n))))
end
setmetatable(U, {__call = function(_, ...) return U.text(...) end})

function U.setze(wahl)
  U.wahl = (wahl == "de" or wahl == "en") and wahl or "auto"
  U.en = (U.wahl == "auto" and U.spiel or U.wahl) == "en"
  if U.en and not next(EN) then EN = require("englisch") end
end

-- Fragt das Spiel nach seiner Sprache. Das Spiel meldet den Hash des Kürzels, Deutsch ist joaat("de"). Die 2 gilt für
-- Builds, die wie früher durchzählen. Alles andere bekommt Englisch
local DEUTSCH = {[2] = true, [vh.joaat("de") & 0xFFFFFFFF] = true}
local nummer
function U.pruefe()
  local ok, n = pcall(vh.native, "LOCALIZATION::GET_CURRENT_LANGUAGE")
  n = ok and type(n) == "number" and n // 1 | 0 or -1
  if n == nummer then return end
  nummer = n
  U.spiel = DEUTSCH[n & 0xFFFFFFFF] and "de" or "en"
  U.setze(U.wahl)
  vh.log(("Language: game %d, app %s"):format(n, U.en and "English" or "Deutsch"))
end
return U
