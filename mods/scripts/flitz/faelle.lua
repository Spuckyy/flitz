-- Was nach der Fahrt noch kommt: Beschwerden und liegen gebliebene Sachen.
local D, W, S, K = require("daten"), require("wirtschaft"), require("spiel"), require("konto")
local A, O, G, U = require("karte"), require("plaetze"), require("gaeste"), require("sprache")
local X = {}

-- ---- Beschwerden ----
local function verloren(b, strafe)
  K.s.beschwerde = nil
  K.bussgeld({"Beschwerde von %s", b.n}, strafe)
  K.bewertet(2, b.n, "beschwerde")
  K.speichern()
end
function X.akzeptieren()
  local b = K.s.beschwerde
  if not b then return end
  verloren(b, D.BESCHWERDE.strafe)
  return U("Du hast %s gezahlt.", W.geld(D.BESCHWERDE.strafe))
end
-- Mit Dashcam zählt das Video, und das zeigt die Wahrheit. Ohne hilft nur Glück
function X.widersprechen()
  local b = K.s.beschwerde
  if not b then return end
  if b.video and b.wahr then
    verloren(b, D.BESCHWERDE.strafe * 2)
    return U("Das Video zeigt genau, dass %s recht hat. Das kostet doppelt: %s.", b.n, W.geld(D.BESCHWERDE.strafe * 2))
  end
  if b.video or math.random() < (b.wahr and .1 or D.BESCHWERDE.ohne_video) then
    K.s.beschwerde = nil
    K.gutschrift("Entschädigung", D.BESCHWERDE.ersatz)
    K.speichern()
    return b.video and U("Dein Video beweist: %s hat gelogen. %s Entschädigung.", b.n, W.geld(D.BESCHWERDE.ersatz)) or U("Flitz glaubt dir. %s Entschädigung.", W.geld(D.BESCHWERDE.ersatz))
  end
  verloren(b, D.BESCHWERDE.strafe)
  return U("Flitz glaubt %s. %s Strafe. Eine Dashcam hätte geholfen.", b.n, W.geld(D.BESCHWERDE.strafe))
end
local function beschwerde(f, r)
  if K.s.beschwerde or r.art ~= "ok" and r.art ~= "rauswurf" and r.art ~= "storno" then return end
  if math.random() >= (D.BESCHWERDE.chance[f.typ] or 0) then return end
  local k = S.wahl(D.BESCHWERDE.womit)
  K.s.beschwerde = {n = f.name, k = k, wahr = (f.vergehen[k] or 0) > 0, video = K.s.extras.kamera == true, rest = D.BESCHWERDE.frist}
  A.melde(U("%s beschwert sich über dich: %s. Antworte in der App unter Fahrten.", f.name, D.VERGEHEN[k].name))
  return true
end

-- ---- Fundsachen ----
local function vergessen(f, r)
  if r.art ~= "ok" or #K.s.funde >= D.FUND.max or math.random() >= D.FUND.chance then return end
  local o = O.zwischen(f.ziel, 400, 2000)
  if not o then return end
  local d = S.wahl(D.FUND.dinge)
  table.insert(K.s.funde, {was = d[1], wert = d[2], lohn = d[3], n = f.name, m = f.modell, typ = f.typ, x = o[3], y = o[4], ort = o[1], rest = D.FUND.frist})
  A.melde(U("%s hat %s bei dir im Auto vergessen. Zurückbringen oder behalten? Das entscheidest du in der App.", f.name, d[1]))
end
local function streiche(s) for i, o in ipairs(K.s.funde) do if o == s then table.remove(K.s.funde, i) return true end end end
function X.behalten(s)
  if not streiche(s) then return end
  K.gutschrift("Fundsache verkauft", s.wert)
  if math.random() < D.FUND.erwischt then K.s.schuld = {n = s.n, m = s.m} end
  K.speichern()
  return U("Verkauft für %s. Hoffentlich merkt das keiner.", W.geld(s.wert))
end
function X.zurueck(s)
  if not streiche(s) then return end
  K.gutschrift({"Finderlohn von %s", s.n}, s.lohn)
  K.bewertet(5, s.n, "fund_top")
  local neu = G.aufnehmen(s)
  K.speichern()
  return U("%s gibt dir %s Finderlohn und fünf Sterne.", s.n, W.geld(s.lohn)) .. (neu and " " .. U("Das ist jetzt ein Stammgast.") or "")
end

-- Nach jeder Fahrt und Lieferung laufen die Fristen weiter
function X.takt()
  local b = K.s.beschwerde
  if b then
    b.rest = b.rest - 1
    if b.rest < 0 then
      verloren(b, D.BESCHWERDE.strafe)
      A.melde(U("Du hast nicht auf die Beschwerde von %s geantwortet. Das kostet %s.", b.n, W.geld(D.BESCHWERDE.strafe)))
    end
  end
  if K.s.schuld then
    K.bewertet(1, K.s.schuld.n, "fund")
    for i, g in ipairs(K.s.gaeste) do if g.n == K.s.schuld.n and g.m == K.s.schuld.m then table.remove(K.s.gaeste, i) break end end
    A.melde(U("%s hat herausgefunden, dass du die Sachen behalten hast: ein Stern.", K.s.schuld.n))
    K.s.schuld = nil
  end
  for i = #K.s.funde, 1, -1 do
    local s = K.s.funde[i]
    s.rest = s.rest - 1
    if s.rest < 0 then
      table.remove(K.s.funde, i)
      K.bewertet(2, s.n, "fundweg")
      A.melde(U("%s wartet nicht länger auf die Sachen und gibt dir zwei Sterne.", s.n))
    end
  end
end
function X.nach_fahrt(f, r)
  X.takt()
  if not beschwerde(f, r) then vergessen(f, r) end
end
return X
