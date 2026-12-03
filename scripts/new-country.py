#!/usr/bin/env python3
"""Génère pyprod/Todo<Prefix>.py (classes pyprod minces) d'un pays déclaré dans pyprod/countries.py.

Usage : python3 scripts/new-country.py [CODE ...]     (défaut : tous les pays de COUNTRIES)
Le fichier généré est idempotent : relancer le script le régénère à l'identique."""
import pathlib
import sys

PYPROD = pathlib.Path(__file__).resolve().parent.parent / "pyprod"
sys.path.insert(0, str(PYPROD))
from countries import COUNTRIES  # noqa: E402


def main(codes):
    template = (PYPROD / "country_template.py.txt").read_text(encoding="utf-8")
    for code in codes or COUNTRIES:
        if code not in COUNTRIES:
            sys.exit(f"Pays inconnu {code} : à déclarer d'abord dans pyprod/countries.py (connus : {', '.join(COUNTRIES)})")
        c = COUNTRIES[code]
        values = {"NAME": c.name, "CODE": c.code, "PREFIX": c.prefix, "PACKAGE": c.package, "CITIES": c.default_cities,
                  "API_URL": c.api_url, "ARCHIVE_DIR": c.archive_dir, "HISTORY_DAYS": str(c.history_days)}
        text = template
        for key, value in values.items():
            text = text.replace(f"__{key}__", value)
        (PYPROD / c.module_file).write_text(text, encoding="utf-8")
        print(f"écrit pyprod/{c.module_file}")


if __name__ == "__main__":
    main(sys.argv[1:])
