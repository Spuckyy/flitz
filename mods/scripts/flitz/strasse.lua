-- Auf welcher Straße du fährst und was dort erlaubt ist. Für Tempoanzeige und Tempomat.
-- Das Spiel kennt Namen und Limit nur je Straßenpunkt, und an Kreuzungen ist der nächste Punkt oft der von der Querstraße.
-- Darum fragt Flitz reihum an drei Stellen (unter dem Auto, davor, dahinter) und nimmt, was mindestens zwei davon sagen.
local S, B, O = require("spiel"), require("fahrstil"), require("plaetze")
local G = {name = nil, limit = nil}
local STELLEN = {0, 26, -26}
local ALT, HALTEN = 3000, 6000  -- so lange zählt eine Antwort, so lange bleibt der letzte Wert ohne neue Antwort stehen
local proben, dran, naechste, auto, gesehen = {}, 0, 0, nil, {}

-- Was die meisten Stellen sagen. Bei Gleichstand bleibt es beim alten Wert, sonst gilt die Stelle unter dem Auto
local function mehrheit(feld, alt)
  local n, best = {}, nil
  for i = 1, #STELLEN do
    local w = proben[i] and proben[i][feld]
    if w then n[w] = (n[w] or 0) + 1 end
  end
  for i = 1, #STELLEN do
    local w = proben[i] and proben[i][feld]
    if w and (not best or n[w] > n[best]) then best = w end
  end
  if best and alt and n[alt] and n[alt] >= n[best] then return alt end
  return best
end
local function nimm(feld, t)
  local w = mehrheit(feld, G[feld])
  if w then
    gesehen[feld] = t
    G[feld] = w
  elseif G[feld] and t - (gesehen[feld] or 0) > HALTEN then
    G[feld] = nil
  end
  return w
end

-- Zehnmal in der Sekunde, solange jemand es wissen will. Fragt höchstens alle 300 ms, und jedes Mal nur eine Stelle
function G.tick(a)
  local t = S.zeit()
  if a ~= auto or t - naechste > 3000 or naechste - t > 1000 then
    auto, proben, dran, naechste, gesehen = a, {}, 0, 0, {}
    G.name, G.limit, G.ersatz = nil, nil, nil
  end
  if t < naechste then return end
  naechste = t + 300
  dran = dran % #STELLEN + 1
  local p = STELLEN[dran] == 0 and S.ort(a) or S.neben(a, 0.0, STELLEN[dran] + 0.0, 0.0)
  local limit, bekannt = B.limit(p)
  proben[dran] = {t = t, name = S.strassenname(p), limit = bekannt and limit or nil}
  for i = 1, #STELLEN do if proben[i] and t - proben[i].t > ALT then proben[i] = nil end end
  nimm("limit", t)
  nimm("name", t)
  -- Wege ohne Namen: dann steht dort das Viertel, das ist mehr wert als „Unbekannte Straße“
  if G.name then G.ersatz = nil
  elseif dran == 1 then
    local o = O.naechster(p, 900)
    G.ersatz = o and o[2] or nil
  end
end
return G
