#!/usr/bin/env python3
"""Génère pyprod/Todo<Prefix>.py (classes pyprod minces) des pays déclarés dans pyprod/countries.py (COUNTRIES)
et des ensembles de capitales déclarés dans pyprod/capitals.py (CAPITAL_SETS).

Usage : python3 scripts/new-country.py [CODE ou CLÉ ...]     (défaut : tout)
Le fichier généré est idempotent : relancer le script le régénère à l'identique."""
import pathlib
import sys

PYPROD = pathlib.Path(__file__).resolve().parent.parent / "pyprod"
sys.path.insert(0, str(PYPROD))
from countries import COUNTRIES  # noqa: E402
from capitals import CAPITAL_SETS  # noqa: E402


def render(template_name, module_file, values):
    text = (PYPROD / template_name).read_text(encoding="utf-8")
    for key, value in values.items():
        text = text.replace(f"__{key}__", value)
    (PYPROD / module_file).write_text(text, encoding="utf-8")
    print(f"écrit pyprod/{module_file}")


def main(names):
    for name in names or [*COUNTRIES, *CAPITAL_SETS]:
        if name in COUNTRIES:
            c = COUNTRIES[name]
            render("country_template.py.txt", c.module_file, {
                "NAME": c.name, "CODE": c.code, "PREFIX": c.prefix, "PACKAGE": c.package, "CITIES": c.default_cities,
                "API_URL": c.api_url, "ARCHIVE_DIR": c.archive_dir, "HISTORY_DAYS": str(c.history_days)})
        elif name in CAPITAL_SETS:
            c = CAPITAL_SETS[name]
            render("capitals_template.py.txt", c.module_file, {
                "NAME": c.name, "KEY": c.key, "PREFIX": c.prefix, "PACKAGE": c.package, "CODES": c.default_codes, "URL": c.url})
        else:
            sys.exit(f"Inconnu : {name} (à déclarer dans pyprod/countries.py ou pyprod/capitals.py ; connus : {', '.join([*COUNTRIES, *CAPITAL_SETS])})")


if __name__ == "__main__":
    main(sys.argv[1:])
