"""Registre des pays alimentés par le flux générique ``country_flow`` (module ordinaire, sans dépendance à intersystems_pyprod).

Pour ajouter un pays :
  1. ajouter une ``CountrySpec`` à ``COUNTRIES`` ci-dessous (villes, fenêtre horaire quotidienne 10:00-10:30) ;
  2. ``python3 scripts/new-country.py <CODE>`` génère ``pyprod/Todo<Prefix>.py`` (classes IRIS minces) ;
  3. ``scripts/pyprod-load.sh`` puis ``scripts/pyprod-director.sh update``.
La production, les noms d'éléments et le chargement s'adaptent seuls.
"""
from country_flow import CountrySpec

INDIA = CountrySpec(
    code="IN", name="India", prefix="India",
    schedule="START:*-*-*T10:00:00,STOP:*-*-*T10:30:00",
    description="Observations quotidiennes de 12 grandes villes indiennes (NASA POWER) -> Meteo.Observation",
    cities={    # code court -> (nom, latitude, longitude, altitude m)
        "DEL": ("Delhi", 28.6139, 77.2090, 216),
        "BOM": ("Mumbai", 19.0760, 72.8777, 14),
        "CCU": ("Kolkata", 22.5726, 88.3639, 9),
        "BLR": ("Bengaluru", 12.9716, 77.5946, 920),
        "MAA": ("Chennai", 13.0827, 80.2707, 6),
        "HYD": ("Hyderabad", 17.3850, 78.4867, 542),
        "AMD": ("Ahmedabad", 23.0225, 72.5714, 53),
        "PNQ": ("Pune", 18.5204, 73.8567, 560),
        "JAI": ("Jaipur", 26.9124, 75.7873, 431),
        "LKO": ("Lucknow", 26.8467, 80.9462, 123),
        "NAG": ("Nagpur", 21.1458, 79.0882, 310),
        "PAT": ("Patna", 25.5941, 85.1376, 53),
    },
)

BRAZIL = CountrySpec(
    code="BR", name="Brazil", prefix="Brazil",
    schedule="START:*-*-*T10:00:00,STOP:*-*-*T10:30:00",
    description="Observations quotidiennes de 10 grandes villes brésiliennes (NASA POWER) -> Meteo.Observation",
    cities={
        "SAO": ("São Paulo", -23.5505, -46.6333, 760),
        "RIO": ("Rio de Janeiro", -22.9068, -43.1729, 11),
        "BSB": ("Brasília", -15.7939, -47.8828, 1172),
        "SSA": ("Salvador", -12.9777, -38.5016, 8),
        "FOR": ("Fortaleza", -3.7319, -38.5267, 21),
        "BHZ": ("Belo Horizonte", -19.9167, -43.9345, 852),
        "MAO": ("Manaus", -3.1190, -60.0217, 92),
        "CWB": ("Curitiba", -25.4284, -49.2733, 934),
        "REC": ("Recife", -8.0476, -34.8770, 4),
        "POA": ("Porto Alegre", -30.0346, -51.2177, 10),
    },
)

JAPAN = CountrySpec(
    code="JP", name="Japan", prefix="Japan",
    schedule="START:*-*-*T10:00:00,STOP:*-*-*T10:30:00",
    description="Observations quotidiennes de 10 grandes villes japonaises (NASA POWER) -> Meteo.Observation",
    cities={
        "TYO": ("Tokyo", 35.6762, 139.6503, 40),
        "OSA": ("Osaka", 34.6937, 135.5023, 12),
        "NGO": ("Nagoya", 35.1815, 136.9066, 10),
        "SPK": ("Sapporo", 43.0618, 141.3545, 17),
        "FUK": ("Fukuoka", 33.5904, 130.4017, 5),
        "KYO": ("Kyoto", 35.0116, 135.7681, 50),
        "HIJ": ("Hiroshima", 34.3853, 132.4553, 10),
        "SDJ": ("Sendai", 38.2682, 140.8694, 45),
        "OKA": ("Naha", 26.2124, 127.6809, 12),
        "KIJ": ("Niigata", 37.9162, 139.0364, 4),
    },
)

AUSTRALIA = CountrySpec(
    code="AU", name="Australia", prefix="Australia",
    schedule="START:*-*-*T10:00:00,STOP:*-*-*T10:30:00",
    description="Observations quotidiennes de 8 grandes villes australiennes (NASA POWER) -> Meteo.Observation",
    cities={
        "SYD": ("Sydney", -33.8688, 151.2093, 58),
        "MEL": ("Melbourne", -37.8136, 144.9631, 31),
        "BNE": ("Brisbane", -27.4698, 153.0251, 28),
        "PER": ("Perth", -31.9505, 115.8605, 31),
        "ADL": ("Adelaide", -34.9285, 138.6007, 50),
        "CBR": ("Canberra", -35.2809, 149.1300, 578),
        "DRW": ("Darwin", -12.4634, 130.8456, 30),
        "HBA": ("Hobart", -42.8821, 147.3272, 17),
    },
)

USA = CountrySpec(
    code="US", name="United States", prefix="Usa",
    schedule="START:*-*-*T10:00:00,STOP:*-*-*T10:30:00",
    description="Observations quotidiennes de 10 grandes villes américaines (NASA POWER) -> Meteo.Observation",
    cities={
        "NYC": ("New York", 40.7128, -74.0060, 10),
        "LAX": ("Los Angeles", 34.0522, -118.2437, 93),
        "CHI": ("Chicago", 41.8781, -87.6298, 182),
        "HOU": ("Houston", 29.7604, -95.3698, 15),
        "PHX": ("Phoenix", 33.4484, -112.0740, 331),
        "SEA": ("Seattle", 47.6062, -122.3321, 53),
        "DEN": ("Denver", 39.7392, -104.9903, 1609),
        "MIA": ("Miami", 25.7617, -80.1918, 2),
        "ATL": ("Atlanta", 33.7490, -84.3880, 320),
        "ANC": ("Anchorage", 61.2181, -149.9003, 31),
    },
)

COUNTRIES = {c.code: c for c in (INDIA, BRAZIL, JAPAN, AUSTRALIA, USA)}

# Les stations s'appellent <SOURCE>_<code ville> : un code de ville ne doit pas servir dans deux pays de la même source
_seen = {}
for _c in COUNTRIES.values():
    for _k in _c.cities:
        _id = _c.station_id(_k)
        assert _id not in _seen, f"Station {_id} en double ({_seen[_id]} / {_c.code}) : renommer le code ville"
        _seen[_id] = _c.code


if __name__ == "__main__":      # utilisé par scripts/pyprod-load.sh : python3 pyprod/countries.py files|packages
    import sys
    from capitals import CAPITAL_SETS      # les ensembles de capitales se chargent comme les pays
    what = sys.argv[1] if len(sys.argv) > 1 else "files"
    print(" ".join(c.module_file if what == "files" else c.package for c in [*COUNTRIES.values(), *CAPITAL_SETS.values()]))
