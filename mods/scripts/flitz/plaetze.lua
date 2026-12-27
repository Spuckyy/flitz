-- Orte suchen: nächster Ort, Restaurants, Läden, Punkte auf dem Weg.
local D, S = require("daten"), require("spiel")
local ORTE = require("orte")
local O = {kueche = {}, laden = {}, werkstatt = {}, blitzer = {}, tanken = require("tankstellen")}
for i, o in ipairs(ORTE) do
  local n = o[1]:lower()
  if i % D.BLITZER.jeder == 0 then table.insert(O.blitzer, o) end
  for _, w in ipairs(D.WERKSTATT.muster) do if n:find(w, 1, true) and not n:find("computer") then table.insert(O.werkstatt, o) break end end
  for _, w in ipairs(D.KUECHE) do if n:find(w) and not n:find("hotel") and not n:find("market") and not n:find("game") then table.insert(O.kueche, o) break end end
  for _, w in ipairs(D.LADEN) do if n:find(w, 1, true) then table.insert(O.laden, o) break end end
end

function O.weit(o, p) return math.sqrt((o[3] - p.x) ^ 2 + (o[4] - p.y) ^ 2) end
function O.naechster(p, weit, liste)
  local best, d = nil, weit
  for _, o in ipairs(liste or ORTE) do
    local e = liste == O.tanken and math.sqrt((o[2] - p.x) ^ 2 + (o[3] - p.y) ^ 2) or O.weit(o, p)
    if e < d then best, d = o, e end
  end
  return best, d
end
-- Ein zufälliger Ort zwischen min und max Metern um p
function O.zwischen(p, min, max, liste)
  local l = {}
  for _, o in ipairs(liste or ORTE) do
    local d = O.weit(o, p)
    if d > min and d < max then l[#l + 1] = o end
  end
  return #l > 0 and S.wahl(l) or nil
end
-- Ein Ort, der höchstens ein bisschen Umweg macht. -> Ort, Länge der ganzen Strecke
function O.auf_dem_weg(a, b, liste)
  local direkt, l = S.abstand(a, b), {}
  for _, o in ipairs(liste or ORTE) do
    local d, e = O.weit(o, a), O.weit(o, b)
    if d > 250 and e > 250 and d + e < direkt * 1.45 then l[#l + 1] = {o, d + e} end
  end
  if #l == 0 then return end
  local w = S.wahl(l)
  return w[1], w[2]
end
-- Der Haltepunkt an der Straße bei h = {x, y}. Straßen sind erst in der Nähe geladen, vorher nil
function O.haltepunkt(h, p)
  if h.punkt or S.abstand(p, h) >= 180 then return h.punkt end
  local r = S.strasse({x = h.x, y = h.y, z = p.z}, 90)
  h.punkt = r and r.pos or {x = h.x, y = h.y, z = p.z}
  S.ziel(h.punkt)
  return h.punkt
end
return O
