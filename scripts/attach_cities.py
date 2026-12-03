"""Rattache à une ville toute station sans ville (et tout département sans région) : plus aucune observation ni température
« Non renseigné » dans les cubes. Idempotent. À lancer dans le container : scripts/attach-cities.sh.

* stations des flux pays (NASAPOWER_<ville>) : ville du flux, dans la région / le département « pays » du flux ;
* autres stations (GHCN...) : une ville à leur emplacement (code G + n°), dans une région / un département « G<pays> » ;
* départements sans région (ex. Nouvelle-Calédonie, 988) : région rattachée à leur pays.
Les faits des cubes concernés sont retraités."""
import sys
sys.path.insert(0, "/pyprod")
import iris
import meteo_model
from countries import COUNTRIES

num = lambda v: "" if v in (None, "") else v
flow_stations = {c.station_id(k): (c, k) for c in COUNTRIES.values() for k in c.cities}
touched = []

for sid, name, source, country, lat, lon, elev in list(iris.sql.exec(
        "SELECT StationId, Name, Source, Country, Latitude, Longitude, Elevation FROM Meteo.Station WHERE City IS NULL OR City = '' ORDER BY StationId")):
    if sid in flow_stations:
        spec, key = flow_stations[sid]
        right = meteo_model.resolve_country(spec.code, spec.name)
        meteo_model.ensure_area(spec.code, spec.code, spec.name, right)
        city = meteo_model.ensure_city(key, spec.cities[key][0], spec.code, num(lat), num(lon), num(elev))
    else:
        cname = list(iris.sql.exec("SELECT Name FROM Meteo.Country WHERE CountryCode = ?", country))[0][0]
        meteo_model.ensure_area("G" + country, "G" + country, cname, country)
        seq = 1 + int(list(iris.sql.exec("SELECT COUNT(*) FROM Meteo.City WHERE CityCode LIKE 'G____' AND Department LIKE 'G%'"))[0][0])
        city = f"G{seq:04d}"
        label = (name or sid).split(" (")[0]
        meteo_model.ensure_city(city, label, "G" + country, num(lat), num(lon), num(elev))
    iris.sql.exec("UPDATE Meteo.Station SET City = ? WHERE StationId = ?", city, sid)
    touched.append(sid)
    print(f"station {sid} ({source}) -> ville {city}")

# départements sans région : région propre rattachée à leur pays (Nouvelle-Calédonie : « New Caledonia [France] » si présent, sinon la France)
for code, name in list(iris.sql.exec("SELECT DepartmentCode, Name FROM Meteo.Department WHERE Region IS NULL")):
    country = "NC" if list(iris.sql.exec("SELECT 1 FROM Meteo.Country WHERE CountryCode = 'NC'")) and code == "988" else "FR"
    region = "NC" if code == "988" else "X" + code[:2]
    label = "Nouvelle-Calédonie" if code == "988" else name
    if not meteo_model.exists("Meteo.Region", "RegionCode", region):
        iris.sql.exec("INSERT INTO Meteo.Region (RegionCode, Name, Country) VALUES (?, ?, ?)", region, label, country)
    iris.sql.exec("UPDATE Meteo.Department SET Region = ?, Name = ? WHERE DepartmentCode = ?", region, label if code == "988" else name, code)
    print(f"département {code} -> région {region} ({country})")
    for (i,) in list(iris.sql.exec("SELECT t.ID FROM Meteo.Temperature t WHERE t.City->Department = ?", code)):
        iris.cls("%DeepSee.Utils")._ProcessFact("MeteoTemperature", i)

dsu = iris.cls("%DeepSee.Utils")
n = 0
for sid in touched:
    for (i,) in list(iris.sql.exec("SELECT ID FROM Meteo.Observation WHERE Station = ?", sid)):
        dsu._ProcessFact("MeteoObservation", i); n += 1
dsu._DeleteObsoleteCache("METEOTEMPERATURE"); dsu._DeleteObsoleteCache("METEOOBSERVATION")
print(f"{len(touched)} stations rattachées ; {n} faits d'observation retraités")
