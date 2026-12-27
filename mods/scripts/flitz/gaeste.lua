-- Stammgäste, deine Bewertung der Fahrgäste und die Sperrliste.
local D, S, K, U = require("daten"), require("spiel"), require("konto"), require("sprache")
local G = {offen = nil}  -- offen: der letzte Fahrgast, solange du ihn noch bewerten kannst

local function finde(liste, wer)
  for i, g in ipairs(liste) do if g.n == wer.n and g.m == wer.m then return g, i end end
end
local function weg(liste, wer)
  local _, i = finde(liste, wer)
  if i then table.remove(liste, i) end
  return i ~= nil
end
function G.ist_gesperrt(n, m) return finde(K.s.gesperrt, {n = n, m = m}) ~= nil end

-- Vielleicht bestellt einer, der dich schon kennt. pause: nicht gleich nach der letzten Fahrt wieder
function G.waehle()
  if math.random() >= D.GAST.anteil then return end
  local l = {}
  for _, g in ipairs(K.s.gaeste) do if K.s.fahrten - (g.zuletzt or 0) >= 2 then l[#l + 1] = g end end
  return #l > 0 and S.wahl(l) or nil
end
local function aufnehmen(wer)
  if finde(K.s.gaeste, wer) or G.ist_gesperrt(wer.n, wer.m) then return false end
  if wer.typ == "betrueger" or wer.typ == "aggressiv" or D.TYPEN[wer.typ].faktor then return false end
  table.insert(K.s.gaeste, 1, {n = wer.n, m = wer.m, typ = wer.typ, fahrten = 1, zuletzt = K.s.fahrten})
  while #K.s.gaeste > D.GAST.max do table.remove(K.s.gaeste) end
  return true
end
G.aufnehmen = aufnehmen

-- Nach jeder Fahrt. -> ein Satz für den Hinweis, oder nil
function G.nach_fahrt(f, r, eintrag)
  for k, v in pairs(K.s.filter) do K.s.filter[k] = v > .15 and v - .1 or nil end
  local wer = {n = f.name, m = f.modell, typ = f.typ}
  G.offen = {n = f.name, m = f.modell, typ = f.typ, sterne = r.sterne, eintrag = eintrag,
    aerger = f.aerger or f.nichtgehalten or r.geplatzt or r.art == "storno" or r.art == "polizei"}
  local g = finde(K.s.gaeste, wer)
  if g then
    g.fahrten, g.zuletzt = g.fahrten + 1, K.s.fahrten
    g.mangel = nil
    for _, k in ipairs(D.VERGEHEN_REIHE) do if (f.vergehen[k] or 0) > 0 then g.mangel = k break end end
    if (r.sterne or 5) <= 2 then
      weg(K.s.gaeste, wer)
      return U("%s kommt nicht wieder.", f.name)
    end
  elseif r.art == "ok" and not G.offen.aerger and (r.sterne == 5 or r.sterne == 4 and math.random() < .4) and math.random() < D.GAST.wird then
    if aufnehmen(wer) then return U("%s ist jetzt Stammgast.", f.name) end
  end
end

-- Du gibst n Sterne. -> was daraus folgt
function G.bewerte(n)
  local z = G.offen
  if not z then return end
  G.offen = nil
  local text = "Danke, deine Bewertung ist gespeichert."
  if n <= 2 then
    if z.aerger then
      K.s.filter[z.typ] = math.min(3, (K.s.filter[z.typ] or 0) + 1)
      text = "Flitz schickt dir jetzt seltener solche Fahrgäste."
    else
      if z.eintrag and z.eintrag.s > 1 then
        z.eintrag.s = z.eintrag.s - 1
        text = U("%s findet das unfair und zieht dir auch einen Stern ab.", z.n)
      end
      if weg(K.s.gaeste, z) then text = U("%s ist beleidigt und kommt nicht wieder.", z.n) end
    end
  elseif n == 5 and not z.aerger and (z.sterne or 0) >= 4 and math.random() < .5 and aufnehmen(z) then
    text = U("%s freut sich und ist jetzt Stammgast.", z.n)
  end
  K.speichern()
  return text
end
function G.sperre(wer)
  weg(K.s.gaeste, wer)
  if not finde(K.s.gesperrt, wer) then table.insert(K.s.gesperrt, 1, {n = wer.n, m = wer.m}) end
  while #K.s.gesperrt > D.GAST.sperren do table.remove(K.s.gesperrt) end
  if G.offen and G.offen.n == wer.n and G.offen.m == wer.m then G.offen = nil end
  K.speichern()
end
function G.entsperre(wer) weg(K.s.gesperrt, wer) K.speichern() end
return G
