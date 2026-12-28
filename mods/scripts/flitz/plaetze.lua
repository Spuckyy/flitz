-- Orte suchen: nächster Ort, Restaurants, Läden, Punkte auf dem Weg.
local S = require("spiel")
local ORTE = require("orte")
local LISTEN = require("ortslisten")  -- vorsortiert von quelle/orte_ordnen.lua, damit das Spiel es nicht beim Laden tun muss
local function hol(name)
  local l = {}
  for i, n in ipairs(LISTEN[name]) do l[i] = ORTE[n] end
  return l
end
local O = {kueche = hol("kueche"), laden = hol("laden"), werkstatt = hol("werkstatt"), blitzer = hol("blitzer"), tanken = require("tankstellen"),
  klinik = hol("klinik"), stadion = hol("stadion"), konzert = hol("konzert"), club = hol("club")}
local VIERTEL = hol("viertel")
for i, o in ipairs(VIERTEL) do VIERTEL[i] = {n = o[2], x = o[3], y = o[4]} end

-- Viertel zwischen min und max Metern um p, das nächste zuerst
function O.viertel_um(p, min, max)
  local l = {}
  for _, v in ipairs(VIERTEL) do
    local d = S.abstand(v, p)
    if d > min and d < max then l[#l + 1] = {n = v.n, x = v.x, y = v.y, d = d} end
  end
  table.sort(l, function(a, b) return a.d < b.d end)
  return l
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
-- Ein Ort, der von p aus deutlich näher an r liegt
function O.richtung(p, r)
  local l, da = {}, S.abstand(p, r)
  for _, o in ipairs(ORTE) do
    local d = O.weit(o, p)
    if d > 500 and d < 6500 and O.weit(o, r) < da - d * .6 then l[#l + 1] = o end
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
