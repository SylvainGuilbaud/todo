"""Chargement massif (une seule fois) des données historiques « qualité de l'air » et « épidémiologie ».

Même code que les flux de la production (``sante_flow``) : la production reprend ensuite au fil de l'eau, à partir du dernier jour / de la dernière
semaine chargés. Idempotent et reprenable : les jours déjà chargés sont sautés (``--force`` pour les recharger).

    scripts/load-sante.sh [epi] [atmo] [geodair] | all  [--from AAAA-MM-JJ] [--to AAAA-MM-JJ] [--workers N] [--force] [--archive-dir DOSSIER]

    epi       10 pathologies SurSaUD par département et semaine (Santé publique France, Odissé) : un export complet par pathologie, ~1 min
    atmo      indice ATMO par commune, agrégé par département (Atmo France) : un jour = une requête WFS, depuis le 2023-12-31
    geodair   concentrations des stations (Geod'air) : un fichier de ~10 Mo par jour, depuis le 2021-01-01 (~2 200 fichiers)
    cross     recalcule seul le croisement air x santé (toutes les semaines) et synchronise le cube, sans rien télécharger
    all       les trois sources, dans cet ordre

À lancer dans le container (``scripts/load-sante.sh`` s'en charge) : ce module utilise le module ``iris`` d'Embedded Python.
"""
import argparse
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import date, timedelta

import sante_flow as flow


def _prefetch(items, fetch, workers):
    """Itère (item, résultat ou exception) dans l'ordre, en téléchargeant ``workers`` éléments d'avance (mémoire bornée)."""
    items = list(items)
    window = max(1, workers) * 2

    def safe(item):
        try:
            return fetch(item)
        except Exception as e:                  # noqa: BLE001 - l'erreur est remontée à l'appelant, qui décide
            return e

    with ThreadPoolExecutor(max_workers=max(1, workers)) as pool:
        futures = {}
        for i in range(min(window, len(items))):
            futures[i] = pool.submit(safe, items[i])
        for i, item in enumerate(items):
            result = futures.pop(i).result()
            nxt = i + window
            if nxt < len(items):
                futures[nxt] = pool.submit(safe, items[nxt])
            yield item, result


def _touch(args, day):
    """Retient la période réellement chargée : seules ces semaines sont recalculées dans le croisement à la fin."""
    day = flow.parse_day(day)
    args.touched_first = min(day, getattr(args, "touched_first", day))
    args.touched_last = max(day, getattr(args, "touched_last", day))


def _progress(done, total, started, label):
    elapsed = time.time() - started
    eta = elapsed / done * (total - done) if done else 0
    print(f"  {label} : {done}/{total}  ({elapsed / 60:.1f} min écoulées, ~{eta / 60:.1f} min restantes)", flush=True)


def _loaded_days(table, column):
    iris = flow._sql()
    return {r[0] for r in iris.sql.exec(f"SELECT DISTINCT TO_CHAR({column}, 'YYYY-MM-DD') FROM {table}")}


def load_epi(args):
    flow.require_model()
    flow.seed_references()
    total = 0
    for code in flow.PATHOLOGIES:
        t0 = time.time()
        content, rows = flow.odisse_fetch(code, since=args.first)
        if args.archive_dir:
            flow.archive_bytes(args.archive_dir, f"spf_{code}", content)
        inserted, skipped = flow.store_odisse(code, rows, refresh=False)
        if rows:
            _touch(args, min(r[1] for r in rows))
            _touch(args, max(r[1] for r in rows))
        total += inserted
        print(f"  SPF {code:<13} {inserted:>7} lignes ({skipped} ignorées) en {time.time() - t0:.0f} s", flush=True)
    return total


def load_atmo(args):
    flow.require_model()
    flow.seed_references()
    first = max(args.first or flow.ATMO_FIRST_DAY, flow.ATMO_FIRST_DAY)
    last = args.last or date.today()
    days = flow.days_between(first, last)
    if not args.force:
        done = _loaded_days("Air.AtmoDaily", "AtmoDate")
        days = [d for d in days if d.isoformat() not in done or d >= date.today() - timedelta(days=flow.REVISION_DAYS)]
    print(f"  ATMO : {len(days)} jours à charger ({first} -> {last})", flush=True)
    started, count, failures = time.time(), 0, []
    for n, (day, result) in enumerate(_prefetch(days, flow.atmo_fetch, args.workers), 1):
        if isinstance(result, Exception):
            failures.append((day, str(result)))
        else:
            content, rows = result
            if args.archive_dir:
                flow.archive_bytes(args.archive_dir, f"atmo_{day:%Y-%m-%d}", content)
            if rows:
                count += flow.store_atmo(day, rows, refresh=False)[0]
                _touch(args, day)
        if n % 50 == 0 or n == len(days):
            _progress(n, len(days), started, "ATMO")
    for day, error in failures:
        print(f"  ! ATMO {day} : {error}", flush=True)
    return count


def load_geodair(args):
    flow.require_model()
    flow.seed_references()
    first = max(args.first or flow.GEODAIR_FIRST_DAY, flow.GEODAIR_FIRST_DAY)
    last = args.last or (date.today() - timedelta(days=1))
    days = flow.days_between(first, last)
    if not args.force:
        done = _loaded_days("Air.DailyMeasure", "MeasureDate")
        days = [d for d in days if d.isoformat() not in done or d >= date.today() - timedelta(days=flow.REVISION_DAYS + 1)]
    print(f"  Geod'air : {len(days)} jours à charger ({first} -> {last})", flush=True)
    started, count, failures, missing = time.time(), 0, [], []
    for n, (day, result) in enumerate(_prefetch(days, flow.geodair_fetch, args.workers), 1):
        if isinstance(result, FileNotFoundError):
            missing.append(day)
        elif isinstance(result, Exception):
            failures.append((day, str(result)))
        else:
            content, rows, stations, units = result
            if args.archive_dir:
                flow.archive_bytes(args.archive_dir, f"geodair_{day:%Y-%m-%d}", content)
            if rows:
                count += flow.store_geodair(day, rows, stations, units, refresh=False)[0]
                _touch(args, day)
        if n % 25 == 0 or n == len(days):
            _progress(n, len(days), started, "Geod'air")
    if missing:
        print(f"  Geod'air : {len(missing)} jours sans fichier publié (ex. {missing[0]})", flush=True)
    for day, error in failures:
        print(f"  ! Geod'air {day} : {error}", flush=True)
    return count


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("source", nargs="*", default=["all"], choices=["epi", "atmo", "geodair", "cross", "all"],
                        help="une ou plusieurs sources (défaut : all) ; le croisement n'est recalculé qu'une fois, à la fin")
    parser.add_argument("--from", dest="first", type=flow.parse_day, help="premier jour (défaut : début de la source)")
    parser.add_argument("--to", dest="last", type=flow.parse_day, help="dernier jour (défaut : hier, ou aujourd'hui pour ATMO)")
    parser.add_argument("--workers", type=int, default=4, help="téléchargements en parallèle (défaut 4)")
    parser.add_argument("--force", action="store_true", help="recharge aussi les jours déjà présents")
    parser.add_argument("--archive-dir", default="", help="conserve les fichiers téléchargés (gzip) dans ce dossier (défaut : non)")
    args = parser.parse_args(argv)

    t0 = time.time()
    steps = {"epi": load_epi, "atmo": load_atmo, "geodair": load_geodair}
    wanted = ["epi", "atmo", "geodair"] if "all" in args.source else [n for n in ("epi", "atmo", "geodair") if n in args.source]
    for name in wanted:
        print(f"== {name}", flush=True)
        print(f"== {name} : {steps[name](args)} lignes", flush=True)
    first, last = getattr(args, "touched_first", None), getattr(args, "touched_last", None)
    if "cross" in args.source:                      # « cross » : recalcul de toutes les semaines, sans rien télécharger
        first = last = None
    print(f"== croisement air x santé (Sante.AirEpiWeek) + cube SanteAirEpi : semaines {first} -> {last}", flush=True)
    status = flow.refresh_cross(first, last, True) if (first or "cross" in args.source) else 1
    print(f"== terminé en {(time.time() - t0) / 60:.1f} min (statut du croisement : {status})", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
