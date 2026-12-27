-- Was beim Fahren auf dem Bildschirm steht: oben die Zeile zur Fahrt, unten ein Hinweis, wenn die App eine Antwort braucht.
-- Hier gibt es keine Tasten. Geantwortet wird immer in der App.
local S, U = require("spiel"), require("sprache")
local A = {karte = nil, zeile = nil, melde = nil}
local TINTE, GELB, WEISS, GRAU = 0x1B2333F0, 0xF7B91EFF, 0xFFFFFFFF, 0xB9C2D3FF

-- o: {titel =, text =, optionen = {"...", ...}, dauer = Sekunden oder nil, fn = function(i oder nil), still = keine Nachricht}
function A.zeige(o)
  o.bis = o.dauer and S.zeit() + o.dauer * 1000
  A.karte = o
  if A.melde and not o.still then A.melde(U(o.titel) .. ". " .. U(o.text)) end
end
function A.weg(o) if not o or A.karte == o then A.karte = nil end end
function A.waehle(i)
  local k = A.karte
  A.karte = nil
  if k then k.fn(i) end
end

-- Beides wird nur neu gezeichnet, wenn sich etwas ändert, und sonst als fertiges Bild gezeigt
local ebene, inhalt = {}, {}
local function zeige(was, schluessel, fn)
  if inhalt[was] ~= schluessel then
    local l = vh.layer_begin(ebene[was])
    if not l then return fn() end
    ebene[was], inhalt[was] = l, schluessel
    fn()
    vh.layer_end()
  end
  vh.draw.layer(ebene[was])
end

function A.bild(app_offen)
  local k = A.karte
  if k and k.bis and S.zeit() > k.bis then
    A.waehle(nil)
    k = A.karte
  end
  local z = A.zeile
  if app_offen or not (z or k) then return end
  local w, h = vh.screen()
  local f = w and h / w or 9 / 16
  local b = .56 * f
  local x = .5 - b / 2
  if z then
    zeige("zeile", tostring(U.en) .. z[1] .. "|" .. z[2] .. "|" .. (z[3] or 0) .. "|" .. f, function()
      vh.draw.gradient(x, .028, b, .062, TINTE, TINTE, false, .010)
      vh.draw.text(U(z[1]), .5, .034, .024, WEISS, 1)
      vh.draw.text(U(z[2]), .5, .061, .020, z[3] or GELB, 1)
    end)
  end
  if k then
    local y, hoehe = .765, .096
    zeige("karte", tostring(U.en) .. k.titel .. "|" .. k.text .. "|" .. f, function()
      vh.draw.gradient(x, y, b, hoehe, TINTE, TINTE, false, .012)
      vh.draw.rect(x + .016 * f, y + .018, .006 * f, .058, GELB)
      vh.draw.text(U(k.titel), x + .034 * f, y + .012, .025, WEISS)
      vh.draw.text(U(k.text), x + .034 * f, y + .040, .019, GRAU)
      vh.draw.text(U("Antworte in der Flitz-App auf dem Handy"), x + .034 * f, y + .064, .019, GELB)
    end)
    if k.bis then
      vh.draw.rect(x, y + hoehe - .004, b * math.max(0, math.min(1, (k.bis - S.zeit()) / (k.dauer * 1000))), .004, GELB)
    end
  end
end
return A
