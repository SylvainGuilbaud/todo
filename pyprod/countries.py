"""Registre des pays alimentés par le flux générique ``country_flow`` (module ordinaire, sans dépendance à intersystems_pyprod).

Pour ajouter un pays :
  1. ajouter une ``CountrySpec`` à ``COUNTRIES`` ci-dessous (villes, fenêtre horaire décalée des autres pays) ;
  2. ``python3 scripts/new-country.py <CODE>`` génère ``pyprod/Todo<Prefix>.py`` (classes IRIS minces) ;
  3. ``scripts/pyprod-load.sh`` puis ``scripts/pyprod-director.sh update``.
La production, les noms d'éléments et le chargement s'adaptent seuls.
"""
from country_flow import CountrySpec

INDIA = CountrySpec(
    code="IN", name="India", prefix="India",
    schedule="START:*-*-*T08:00:00,STOP:*-*-*T08:30:00",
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

COUNTRIES = {c.code: c for c in (INDIA,)}


if __name__ == "__main__":      # utilisé par scripts/pyprod-load.sh : python3 pyprod/countries.py files|packages
    import sys
    what = sys.argv[1] if len(sys.argv) > 1 else "files"
    print(" ".join(c.module_file if what == "files" else c.package for c in COUNTRIES.values()))
