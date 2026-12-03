"""Répare les pays des données écrites par les flux pays / capitales avec un code ISO là où Meteo.Country est codé en FIPS
(ex. AU = Autriche : l'Australie atterrissait dans « Austria »). À lancer dans le container : scripts/fix-countries.sh.
Idempotent : sans erreur à corriger, ne change rien."""
import sys
sys.path.insert(0, "/pyprod")
import iris
import meteo_model
from capitals import CAPITAL_SETS
from countries import COUNTRIES

cities, stations = set(), set()
pairs = [(c.code, c.name) for c in COUNTRIES.values()]
for cap in CAPITAL_SETS.values():
    pairs += [(iso, e[1]) for iso, e in cap.capitals.items()]
for iso, name in dict(pairs).items():
    right = meteo_model.resolve_country(iso, name)
    # régions « pays » des capitales (RegionCode = code du flux)
    for (current,) in list(iris.sql.exec("SELECT Country FROM Meteo.Region WHERE RegionCode = ?", iso)):
        if current != right:
            iris.sql.exec("UPDATE Meteo.Region SET Country = ? WHERE RegionCode = ?", right, iso)
            cities.update(r[0] for r in iris.sql.exec("SELECT CityCode FROM Meteo.City WHERE Department->Region = ?", iso))
            print(f"région {iso} : {current} -> {right} ({name})")
    # stations OPENMETEO_<iso> et stations NASA POWER des villes du pays
    ids = [f"OPENMETEO_{iso}"] + [c.station_id(k) for c in COUNTRIES.values() if c.code == iso for k in c.cities]
    for sid in ids:
        for (current,) in list(iris.sql.exec("SELECT Country FROM Meteo.Station WHERE StationId = ?", sid)):
            if current != right:
                iris.sql.exec("UPDATE Meteo.Station SET Country = ? WHERE StationId = ?", right, sid)
                stations.add(sid)
                print(f"station {sid} : {current} -> {right}")

# Les faits des cubes portent l'ancien pays : on retraite ceux des villes et stations corrigées
dsu = iris.cls("%DeepSee.Utils")
n_t = n_o = 0
for city in cities:
    for (i,) in list(iris.sql.exec("SELECT ID FROM Meteo.Temperature WHERE City = ?", city)):
        dsu._ProcessFact("MeteoTemperature", i); n_t += 1
for sid in stations:
    for (i,) in list(iris.sql.exec("SELECT ID FROM Meteo.Observation WHERE Station = ?", sid)):
        dsu._ProcessFact("MeteoObservation", i); n_o += 1
dsu._DeleteObsoleteCache("METEOTEMPERATURE"); dsu._DeleteObsoleteCache("METEOOBSERVATION")
print(f"{len(cities)} villes et {len(stations)} stations corrigées ; faits retraités : {n_t} températures, {n_o} observations")
