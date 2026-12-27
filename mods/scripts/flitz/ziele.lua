-- Drei Tagesziele mit Belohnung. Ein Tag ist ein Tag im Spiel.
local D, W, S, K = require("daten"), require("wirtschaft"), require("spiel"), require("konto")
local A, U = require("karte"), require("sprache")
local T = {}
local NACH = {}
for _, z in ipairs(D.ZIELE) do NACH[z.id] = z end

function T.heute()
  local d = S.datum()
  local z = K.s.ziele
  if z.datum == d then return z.l end
  local topf = {}
  for _, o in ipairs(D.ZIELE) do
    if (o.id ~= "stamm" or #K.s.gaeste > 0) and (o.id ~= "essen" or K.schnitt() >= D.SCHLECHT) then topf[#topf + 1] = o.id end
  end
  local l = {}
  for i = 1, 3 do l[i] = {id = table.remove(topf, math.random(#topf)), ist = 0} end
  K.s.ziele = {datum = d, l = l}
  return l
end
function T.text(z)
  local o = NACH[z.id]
  local stand = U("%s von %s", o.geld and W.geld(z.ist) or o.weg and W.strecke(z.ist) or tostring(z.ist), o.geld and W.geld(o.soll) or o.weg and W.strecke(o.soll) or tostring(o.soll))
  return o.text, z.fertig and "Geschafft" or stand, o.lohn, math.min(1, z.ist / o.soll)
end
function T.geschafft()
  local n = 0
  for _, z in ipairs(T.heute()) do if z.fertig then n = n + 1 end end
  return n
end
function T.plus(id, n)
  for _, z in ipairs(T.heute()) do
    if z.id == id and not z.fertig and n > 0 then
      local o = NACH[id]
      z.ist = math.min(o.soll, z.ist + math.floor(n))
      if z.ist >= o.soll then
        z.fertig = true
        K.gutschrift("Tagesziel", o.lohn)
        local alle = T.geschafft() == 3
        if alle then K.gutschrift("Alle drei Tagesziele", D.ZIEL_BONUS) end
        A.melde(alle and U("Tagesziel geschafft: %s. Das bringt %s und %s Bonus für alle drei.", o.text, W.geld(o.lohn), W.geld(D.ZIEL_BONUS)) or U("Tagesziel geschafft: %s. Das bringt %s.", o.text, W.geld(o.lohn)))
      end
    end
  end
end
function T.nach_fahrt(f, r)
  T.plus("trink", r.trinkgeld)
  T.plus("km", f.gefahren or 0)
  if r.art ~= "ok" then return end
  T.plus("fahrten", 1)
  if not next(f.vergehen) then T.plus("sauber", 1) end
  if r.sterne == 5 then T.plus("fuenf", 1) end
  local h = S.stunde()
  if h >= 21 or h < 5 then T.plus("nacht", 1) end
  for _, k in ipairs(D.SCHWIERIG) do if k == f.typ then T.plus("schwierig", 1) end end
  if f.stamm then T.plus("stamm", 1) end
end
return T
