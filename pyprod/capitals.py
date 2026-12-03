"""Registre des ensembles de capitales alimentés par le flux générique ``capitals_flow`` (module ordinaire, sans pyprod).

Ajouter un ensemble (G20, Union européenne...) : une ``CapitalSetSpec`` ci-dessous, puis ``python3 scripts/new-country.py <CLÉ>``,
``scripts/pyprod-load.sh`` et ``scripts/pyprod-director.sh update``. Un pays peut figurer dans plusieurs ensembles : ses lignes
(ville ``<pays>CAP`` et station ``OPENMETEO_<pays>``) sont alors partagées et écrites par chacun, sans doublon.
"""
from capitals_flow import CapitalSetSpec

OECD = CapitalSetSpec(
    key="OECD", name="OCDE", prefix="Oecd",
    description="Météo quasi temps réel des capitales des 38 pays de l'OCDE (Open-Meteo) -> Meteo.Observation et Meteo.Temperature (Origin OBSERVATION)",
    capitals={    # pays ISO -> (capitale, pays, latitude, longitude[, ville existante, département existant])
        "AU": ("Canberra", "Australia", -35.2809, 149.1300),
        "AT": ("Vienna", "Austria", 48.2082, 16.3738),
        "BE": ("Brussels", "Belgium", 50.8503, 4.3517),
        "CA": ("Ottawa", "Canada", 45.4215, -75.6972),
        "CL": ("Santiago", "Chile", -33.4489, -70.6693),
        "CO": ("Bogotá", "Colombia", 4.7110, -74.0721),
        "CR": ("San José", "Costa Rica", 9.9281, -84.0907),
        "CZ": ("Prague", "Czechia", 50.0755, 14.4378),
        "DK": ("Copenhagen", "Denmark", 55.6761, 12.5683),
        "EE": ("Tallinn", "Estonia", 59.4370, 24.7536),
        "FI": ("Helsinki", "Finland", 60.1699, 24.9384),
        "FR": ("Paris", "France", 48.8566, 2.3522, "75056", "75"),
        "DE": ("Berlin", "Germany", 52.5200, 13.4050),
        "GR": ("Athens", "Greece", 37.9838, 23.7275),
        "HU": ("Budapest", "Hungary", 47.4979, 19.0402),
        "IS": ("Reykjavik", "Iceland", 64.1466, -21.9426),
        "IE": ("Dublin", "Ireland", 53.3498, -6.2603),
        "IL": ("Jerusalem", "Israel", 31.7683, 35.2137),
        "IT": ("Rome", "Italy", 41.9028, 12.4964),
        "JP": ("Tokyo", "Japan", 35.6762, 139.6503),
        "KR": ("Seoul", "South Korea", 37.5665, 126.9780),
        "LV": ("Riga", "Latvia", 56.9496, 24.1052),
        "LT": ("Vilnius", "Lithuania", 54.6872, 25.2797),
        "LU": ("Luxembourg", "Luxembourg", 49.6116, 6.1319),
        "MX": ("Mexico City", "Mexico", 19.4326, -99.1332),
        "NL": ("Amsterdam", "Netherlands", 52.3676, 4.9041),
        "NZ": ("Wellington", "New Zealand", -41.2866, 174.7756),
        "NO": ("Oslo", "Norway", 59.9139, 10.7522),
        "PL": ("Warsaw", "Poland", 52.2297, 21.0122),
        "PT": ("Lisbon", "Portugal", 38.7223, -9.1393),
        "SK": ("Bratislava", "Slovakia", 48.1486, 17.1077),
        "SI": ("Ljubljana", "Slovenia", 46.0569, 14.5058),
        "ES": ("Madrid", "Spain", 40.4168, -3.7038),
        "SE": ("Stockholm", "Sweden", 59.3293, 18.0686),
        "CH": ("Bern", "Switzerland", 46.9480, 7.4474),
        "TR": ("Ankara", "Türkiye", 39.9334, 32.8597),
        "GB": ("London", "United Kingdom", 51.5074, -0.1278),
        "US": ("Washington", "United States", 38.9072, -77.0369),
    },
)

CAPITAL_SETS = {s.key: s for s in (OECD,)}
