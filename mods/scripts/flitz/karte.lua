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

-- Der Hinweistext, höchstens zwei bis drei Zeilen. Er hält nichts an und nimmt keine Eingaben
local function hinweis()
  local n = S.text
  if not n then return end
  if S.zeit() > n.bis then S.text = nil return end
  local w, h = vh.screen()
  local f = w and h / w or 9 / 16
  zeige("hinweis", n.t .. "|" .. f, function()
    local max, zeilen, breit = .74 * f, {""}, 0
    for wort in n.t:gmatch("%S+") do
      local neu = zeilen[#zeilen] == "" and wort or zeilen[#zeilen] .. " " .. wort
      if zeilen[#zeilen] ~= "" and vh.text_width(neu, .024, 0) > max then zeilen[#zeilen + 1] = wort else zeilen[#zeilen] = neu end
    end
    for _, z in ipairs(zeilen) do breit = math.max(breit, vh.text_width(z, .024, 0)) end
    breit = breit + .034 * f
    vh.draw.gradient(.5 - breit / 2, .104, breit, .016 + #zeilen * .031, 0x1B2333B8, 0x1B2333B8, false, .010)
    for i, z in ipairs(zeilen) do vh.draw.text(z, .5, .110 + (i - 1) * .031, .024, WEISS, 1) end
  end)
end

function A.bild(app_offen)
  hinweis()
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
