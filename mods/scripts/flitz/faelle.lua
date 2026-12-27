-- Was nach der Fahrt noch kommt: Beschwerden und liegen gebliebene Sachen.
local D, W, S, K = require("daten"), require("wirtschaft"), require("spiel"), require("konto")
local A, O, G = require("karte"), require("plaetze"), require("gaeste")
local X = {}

-- ---- Beschwerden ----
local function verloren(b, strafe)
  K.s.beschwerde = nil
  K.bussgeld("Beschwerde von " .. b.n, strafe)
  K.bewertet(2, b.n, "beschwerde")
  K.speichern()
end
function X.akzeptieren()
  local b = K.s.beschwerde
  if not b then return end
  verloren(b, D.BESCHWERDE.strafe)
  return "Du hast " .. W.geld(D.BESCHWERDE.strafe) .. " gezahlt."
end
-- Mit Dashcam zählt das Video, und das zeigt die Wahrheit. Ohne hilft nur Glück
function X.widersprechen()
  local b = K.s.beschwerde
  if not b then return end
  if b.video and b.wahr then
    verloren(b, D.BESCHWERDE.strafe * 2)
    return "Das Video zeigt genau, dass " .. b.n .. " recht hat. Das kostet doppelt: " .. W.geld(D.BESCHWERDE.strafe * 2) .. "."
  end
  if b.video or math.random() < (b.wahr and .1 or D.BESCHWERDE.ohne_video) then
    K.s.beschwerde = nil
    K.gutschrift("Entschädigung", D.BESCHWERDE.ersatz)
    K.speichern()
    return (b.video and "Dein Video beweist: " .. b.n .. " hat gelogen. " or "Flitz glaubt dir. ") .. W.geld(D.BESCHWERDE.ersatz) .. " Entschädigung."
  end
  verloren(b, D.BESCHWERDE.strafe)
  return "Flitz glaubt " .. b.n .. ". " .. W.geld(D.BESCHWERDE.strafe) .. " Strafe. Eine Dashcam hätte geholfen."
end
local function beschwerde(f, r)
  if K.s.beschwerde or r.art ~= "ok" and r.art ~= "rauswurf" and r.art ~= "storno" then return end
  if math.random() >= (D.BESCHWERDE.chance[f.typ] or 0) then return end
  local k = S.wahl(D.BESCHWERDE.womit)
  K.s.beschwerde = {n = f.name, k = k, wahr = (f.vergehen[k] or 0) > 0, video = K.s.extras.kamera == true, rest = D.BESCHWERDE.frist}
  A.melde(f.name .. " beschwert sich über dich: " .. D.VERGEHEN[k].name .. ". Antworte in der App unter Fahrten.")
  return true
end

-- ---- Fundsachen ----
local function vergessen(f, r)
  if r.art ~= "ok" or #K.s.funde >= D.FUND.max or math.random() >= D.FUND.chance then return end
  local o = O.zwischen(f.ziel, 400, 2000)
  if not o then return end
  local d = S.wahl(D.FUND.dinge)
  table.insert(K.s.funde, {was = d[1], wert = d[2], lohn = d[3], n = f.name, m = f.modell, typ = f.typ, x = o[3], y = o[4], ort = o[1], rest = D.FUND.frist})
  A.melde(f.name .. " hat " .. d[1] .. " bei dir im Auto vergessen. Zurückbringen oder behalten? Das entscheidest du in der App.")
end
local function streiche(s) for i, o in ipairs(K.s.funde) do if o == s then table.remove(K.s.funde, i) return true end end end
function X.behalten(s)
  if not streiche(s) then return end
  K.gutschrift("Fundsache verkauft", s.wert)
  if math.random() < D.FUND.erwischt then K.s.schuld = {n = s.n, m = s.m} end
  K.speichern()
  return "Verkauft für " .. W.geld(s.wert) .. ". Hoffentlich merkt das keiner."
end
function X.zurueck(s)
  if not streiche(s) then return end
  K.gutschrift("Finderlohn von " .. s.n, s.lohn)
  K.bewertet(5, s.n, "fund_top")
  local neu = G.aufnehmen(s)
  K.speichern()
  return s.n .. " gibt dir " .. W.geld(s.lohn) .. " Finderlohn und fünf Sterne." .. (neu and " Das ist jetzt ein Stammgast." or "")
end

-- Nach jeder Fahrt und Lieferung laufen die Fristen weiter
function X.takt()
  local b = K.s.beschwerde
  if b then
    b.rest = b.rest - 1
    if b.rest < 0 then
      verloren(b, D.BESCHWERDE.strafe)
      A.melde("Du hast nicht auf die Beschwerde von " .. b.n .. " geantwortet. Das kostet " .. W.geld(D.BESCHWERDE.strafe) .. ".")
    end
  end
  if K.s.schuld then
    K.bewertet(1, K.s.schuld.n, "fund")
    for i, g in ipairs(K.s.gaeste) do if g.n == K.s.schuld.n and g.m == K.s.schuld.m then table.remove(K.s.gaeste, i) break end end
    A.melde(K.s.schuld.n .. " hat herausgefunden, dass du die Sachen behalten hast: ein Stern.")
    K.s.schuld = nil
  end
  for i = #K.s.funde, 1, -1 do
    local s = K.s.funde[i]
    s.rest = s.rest - 1
    if s.rest < 0 then
      table.remove(K.s.funde, i)
      K.bewertet(2, s.n, "fundweg")
      A.melde(s.n .. " wartet nicht länger auf die Sachen und gibt dir zwei Sterne.")
    end
  end
end
function X.nach_fahrt(f, r)
  X.takt()
  if not beschwerde(f, r) then vergessen(f, r) end
end
return X
