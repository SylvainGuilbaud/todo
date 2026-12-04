#!/usr/bin/env python3
"""Génère les tableaux de bord Grafana (JSON provisionnés) de monitoring/grafana/dashboards/.

    python3 monitoring/grafana/gen_dashboards.py

Les JSON sont versionnés : ce script sert à les régénérer après une modification (Grafana relit le dossier toutes les 30 s).
  iris-overview.json  IRIS : santé système, CPU/mémoire/disques, globals, journal, SQL, web
  iris-interop.json   Flux : production TodoMeteo (iris_interop_*) + métriques applicatives des flux (todo_flow_*)
  meteo-data.json     Données : tables Meteo.Temperature / Meteo.Observation / référentiels (todo_temperature_*, todo_observation_*)
  iris-logs.json      Journaux : messages.log d'IRIS (Loki)
Sources : Prometheus (uid « prometheus »), Loki (uid « loki »), voir provisioning/datasources/.
"""
import json
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "dashboards")
PROM = {"type": "prometheus", "uid": "prometheus"}
LOKI = {"type": "loki", "uid": "loki"}

# gravité des logs : couleurs fixes
LEVEL_COLORS = {"info": "blue", "warning": "orange", "severe": "red", "fatal": "dark-red"}

_id = 0


def _next():
    global _id
    _id += 1
    return _id


def target(expr, legend="", ref="A", instant=False, fmt=None, ds=PROM):
    t = {"datasource": ds, "expr": expr, "legendFormat": legend, "refId": ref}
    if instant:
        t["instant"] = True
        t["range"] = False
    if fmt:
        t["format"] = fmt
    return t


def panel(kind, title, targets, x, y, w, h, unit=None, desc=None, ds=PROM, options=None, defaults=None, overrides=None,
          transformations=None):
    d = {"unit": unit} if unit else {}
    d.update(defaults or {})
    p = {
        "id": _next(), "type": kind, "title": title, "datasource": ds, "targets": targets,
        "gridPos": {"x": x, "y": y, "w": w, "h": h},
        "fieldConfig": {"defaults": d, "overrides": overrides or []},
        "options": options or {},
    }
    if desc:
        p["description"] = desc
    if transformations:
        p["transformations"] = transformations
    return p


def row(title, y):
    return {"id": _next(), "type": "row", "title": title, "collapsed": False, "gridPos": {"x": 0, "y": y, "w": 24, "h": 1}, "panels": []}


def thresholds(*steps):
    """thresholds(("green", None), ("orange", 80), ("red", 90))"""
    return {"mode": "absolute", "steps": [{"color": c, "value": v} for c, v in steps]}


def stat(title, expr, x, y, w=4, h=4, unit=None, desc=None, steps=None, mappings=None, decimals=None, color_mode="background", legend=""):
    defaults = {"thresholds": thresholds(*(steps or [("green", None)])), "color": {"mode": "thresholds"}}
    if mappings:
        defaults["mappings"] = mappings
    if decimals is not None:
        defaults["decimals"] = decimals
    return panel("stat", title, [target(expr, legend, instant=False)], x, y, w, h, unit=unit, desc=desc, defaults=defaults,
                 options={"colorMode": color_mode, "graphMode": "area", "reduceOptions": {"calcs": ["lastNotNull"], "fields": "", "values": False},
                          "textMode": "auto", "justifyMode": "center"})


def ts(title, targets, x, y, w=12, h=8, unit=None, desc=None, stack=False, fill=15, ds=PROM, overrides=None, minimum=None, maximum=None):
    defaults = {"custom": {"drawStyle": "line", "lineWidth": 1, "fillOpacity": fill, "showPoints": "never", "spanNulls": True,
                           "stacking": {"mode": "normal" if stack else "none", "group": "A"}}}
    if minimum is not None:
        defaults["min"] = minimum
    if maximum is not None:
        defaults["max"] = maximum
    return panel("timeseries", title, targets, x, y, w, h, unit=unit, desc=desc, ds=ds, defaults=defaults, overrides=overrides,
                 options={"legend": {"displayMode": "table", "placement": "bottom", "calcs": ["lastNotNull", "max"]},
                          "tooltip": {"mode": "multi", "sort": "desc"}})


def bars(title, targets, x, y, w=12, h=8, unit=None, desc=None, stack="normal", orientation="horizontal", transformations=None, overrides=None):
    return panel("barchart", title, targets, x, y, w, h, unit=unit, desc=desc, overrides=overrides, transformations=transformations,
                 defaults={"custom": {"fillOpacity": 80, "lineWidth": 0, "stacking": {"mode": stack, "group": "A"}}},
                 options={"orientation": orientation, "xTickLabelRotation": 0, "legend": {"displayMode": "list", "placement": "bottom"},
                          "tooltip": {"mode": "multi"}, "showValue": "auto", "barWidth": 0.8})


def table(title, targets, x, y, w=24, h=8, desc=None, transformations=None, overrides=None, unit=None):
    return panel("table", title, targets, x, y, w, h, unit=unit, desc=desc, transformations=transformations, overrides=overrides,
                 options={"showHeader": True, "cellHeight": "sm", "footer": {"show": False}},
                 defaults={"custom": {"align": "auto", "cellOptions": {"type": "auto"}}})


def logs(title, expr, x, y, w=24, h=12):
    return panel("logs", title, [target(expr, ref="A", ds=LOKI)], x, y, w, h, ds=LOKI,
                 options={"showTime": True, "wrapLogMessage": True, "sortOrder": "Descending", "enableLogDetails": True,
                          "prettifyLogMessage": False, "dedupStrategy": "none"})


def level_overrides():
    return [{"matcher": {"id": "byName", "options": lv}, "properties": [{"id": "color", "value": {"mode": "fixed", "fixedColor": c}}]}
            for lv, c in LEVEL_COLORS.items()]


def dashboard(uid, title, panels, tags, desc, variables=None, time_from="now-6h", links=True):
    return {
        "uid": uid, "title": title, "description": desc, "tags": ["todo"] + tags, "timezone": "browser", "schemaVersion": 39, "version": 1,
        "editable": True, "graphTooltip": 1, "refresh": "30s", "time": {"from": time_from, "to": "now"},
        "templating": {"list": variables or []}, "annotations": {"list": []},
        "links": [{"title": t, "type": "link", "url": f"/d/{u}", "icon": "dashboard", "targetBlank": False}
                  for u, t in (("iris-overview", "Système"), ("iris-interop", "Flux"), ("meteo-data", "Données"), ("iris-logs", "Journaux"))
                  if u != uid] if links else [],
        "panels": panels,
    }


def write(name, d):
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, name), "w", encoding="utf-8") as f:
        json.dump(d, f, indent=2, ensure_ascii=False)
        f.write("\n")


# ───────────────────────────────────────────────────────────────────────── 1. IRIS : système
def overview():
    p = []
    state_map = [{"type": "value", "options": {"0": {"text": "OK", "color": "green"}, "1": {"text": "Warning", "color": "orange"},
                                               "2": {"text": "Alert", "color": "red"}, "-1": {"text": "Hung", "color": "dark-red"}}}]
    p.append(row("État", 0))
    p += [
        stat("État du système", "iris_system_state", 0, 1, 3, desc="0 OK · 1 Warning · 2 Alert · -1 Hung", mappings=state_map,
             steps=[("green", None), ("orange", 1), ("red", 2)]),
        stat("CPU", "iris_cpu_usage", 3, 1, 3, unit="percent", steps=[("green", None), ("orange", 70), ("red", 90)]),
        stat("Mémoire physique", "iris_phys_mem_percent_used", 6, 1, 3, unit="percent", steps=[("green", None), ("orange", 80), ("red", 92)]),
        stat("Disque (plein)", "max(iris_disk_percent_full)", 9, 1, 3, unit="percent", steps=[("green", None), ("orange", 80), ("red", 90)]),
        stat("Processus", "iris_process_count", 12, 1, 3, steps=[("blue", None)]),
        stat("Transactions ouvertes", "iris_trans_open_count", 15, 1, 3, steps=[("green", None), ("orange", 5)]),
        stat("Alertes depuis le démarrage", "iris_system_alerts", 18, 1, 3, steps=[("green", None), ("orange", 1), ("red", 10)],
             desc="Alertes consignées dans alerts.log depuis le démarrage"),
        stat("Licence : jours restants", "iris_license_days_remaining", 21, 1, 3, steps=[("red", None), ("orange", 10), ("green", 30)]),
    ]
    p.append(row("Charge", 5))
    p += [
        ts("CPU (%)", [target("iris_cpu_usage", "CPU système", "A"), target("iris_cpu_pct", "{{id}}", "B")], 0, 6, unit="percent", maximum=100, minimum=0,
           desc="Utilisation système et par type de processus IRIS"),
        ts("Globals : références et mises à jour (/s)", [target("iris_glo_ref_per_sec", "références", "A"), target("iris_glo_update_per_sec", "mises à jour (SET/KILL)", "B"),
                                                         target("iris_log_reads_per_sec", "lectures logiques", "C")], 12, 6, unit="ops"),
        ts("Disque : lectures / écritures physiques (/s)", [target("iris_phys_reads_per_sec", "lectures", "A"), target("iris_phys_writes_per_sec", "écritures", "B")], 0, 14, unit="ops"),
        ts("Efficacité du cache (%)", [target("iris_cache_efficiency", "efficacité", "A")], 12, 14, unit="percent", minimum=0),
        ts("Processus", [target("iris_process_count", "processus", "A"), target("iris_csp_sessions", "sessions web", "B")], 0, 22),
        ts("Objets (/s)", [target("iris_obj_new_per_sec", "créés", "A"), target("iris_obj_load_per_sec", "chargés depuis le disque", "B"),
                           target("iris_obj_del_per_sec", "supprimés", "C")], 12, 22, unit="ops"),
    ]
    p.append(row("Bases et journal", 30))
    p += [
        ts("Taille des bases (Mo)", [target("iris_db_size_mb", "{{id}}", "A")], 0, 31, unit="decmbytes"),
        ts("Espace libre dans les bases (Mo)", [target("iris_db_free_space", "{{id}}", "A")], 12, 31, unit="decmbytes"),
        ts("Journal : entrées et blocs (/s)", [target("iris_jrn_entry_per_sec", "entrées", "A"), target("iris_jrn_block_per_sec", "blocs écrits", "B")], 0, 39, unit="ops"),
        ts("Journal : taille et espace libre (Mo)", [target("iris_jrn_size", "taille des journaux", "A"), target("iris_jrn_free_space", "espace libre", "B")], 12, 39, unit="decmbytes"),
        ts("Write daemon : durée d'un cycle (ms)", [target("iris_wd_cycle_time", "cycle", "A"), target("iris_wd_write_time", "écriture", "B")], 0, 47, unit="ms"),
        ts("Latence de lecture des bases (ms)", [target("iris_db_latency", "{{id}}", "A")], 12, 47, unit="ms"),
        ts("Disque : occupation (%)", [target("iris_disk_percent_full", "{{id}}", "A")], 0, 55, unit="percent", minimum=0, maximum=100),
        ts("Mémoire partagée (%)", [target("iris_smh_percent_full", "{{id}}", "A"), target("iris_smh_total_percent_full", "total", "B")], 12, 55, unit="percent"),
    ]
    p.append(row("SQL et web", 63))
    p += [
        ts("SQL : requêtes et lignes (/s)", [target("iris_sql_queries_per_second", "requêtes", "A"), target("iris_sql_row_count_per_second", "lignes", "B")], 0, 64, unit="ops"),
        ts("SQL : durée moyenne d'une requête (s)", [target("iris_sql_queries_avg_runtime", "moyenne", "A")], 12, 64, unit="s"),
        ts("Passerelle web : activité", [target("rate(iris_csp_activity[2m])", "requêtes/s {{id}}", "A"), target("iris_csp_actual_connections", "connexions {{id}}", "B")], 0, 72),
        ts("Work queue manager", [target("iris_wqm_active_worker_jobs", "workers actifs", "A"), target("iris_wqm_waiting_worker_jobs", "workers en attente", "B"),
                                  target("iris_wqm_max_work_queue_depth", "profondeur max de la file", "C")], 12, 72),
    ]
    p.append(row("Journaux : gravité > info (messages.log)", 80))
    p += [
        ts("Messages par gravité", [target('sum by (level) (count_over_time({job="iris"}[$__interval]))', "{{level}}", "A", ds=LOKI)], 0, 81, 12, 8, ds=LOKI,
           stack=True, fill=60, overrides=level_overrides()),
        logs("Derniers avertissements et erreurs", '{job="iris", level=~"warning|severe|fatal"}', 12, 81, 12, 8),
    ]
    return dashboard("iris-overview", "IRIS – Système", p, ["iris"], "Santé et performance de l'instance IRIS (métriques système iris_*).")


# ───────────────────────────────────────────────────────────────────────── 2. Flux d'interopérabilité
def interop():
    p = []
    ok = 'status="OK"'
    p.append(row("Production TodoMeteo", 0))
    p += [
        stat("Composants OK", f'sum(iris_interop_hosts{{{ok}}})', 0, 1, 3, steps=[("green", None)]),
        stat("Composants en défaut", f'sum(iris_interop_hosts{{status!="OK"}}) or vector(0)', 3, 1, 3,
             steps=[("green", None), ("red", 1)], desc="Composants dont le statut n'est pas OK (Error, Inactive, Retry…)"),
        stat("Messages en erreur", "sum(iris_interop_messages_errored) or vector(0)", 6, 1, 3, steps=[("green", None), ("red", 1)],
             desc="Depuis le démarrage de la production"),
        stat("Messages suspendus", "sum(iris_interop_messages_suspended) or vector(0)", 9, 1, 3, steps=[("green", None), ("orange", 1)]),
        stat("Messages en file", "sum(iris_interop_queued) or vector(0)", 12, 1, 3, steps=[("green", None), ("orange", 10), ("red", 100)]),
        stat("Débit (msg/s)", "sum(iris_interop_messages_per_sec)", 15, 1, 3, unit="ops", steps=[("blue", None)]),
        stat("Alertes de délai", "sum(iris_interop_alert_delay) or vector(0)", 18, 1, 3, steps=[("green", None), ("orange", 1)]),
        stat("Avertissements/erreurs (1 h)", "sum(todo_flow_log_events_hour) or vector(0)", 21, 1, 3, steps=[("green", None), ("orange", 1), ("red", 20)],
             desc="Entrées Warning/Error du journal d'événements (Ens_Util.Log) sur la dernière heure"),
    ]
    p.append(row("Messages", 5))
    p += [
        ts("Débit par composant (msg/s)", [target("sum by (host) (iris_interop_messages_per_sec)", "{{host}}", "A")], 0, 6, unit="ops", stack=True),
        ts("Messages traités depuis le démarrage", [target("sum by (host) (iris_interop_messages)", "{{host}}", "A")], 12, 6),
        ts("Erreurs, suspendus, abandonnés, écartés", [target("sum(iris_interop_messages_errored)", "en erreur", "A"), target("sum(iris_interop_messages_suspended)", "suspendus", "B"),
                                                      target("sum(iris_interop_messages_aborted)", "abandonnés", "C"), target("sum(iris_interop_messages_discarded)", "écartés", "D")],
           0, 14, desc="Cumuls depuis le démarrage de la production"),
        ts("Messages en file d'attente", [target("sum by (host) (iris_interop_queued)", "{{host}}", "A")], 12, 14,
           desc="Hôtes dont la file dépasse le seuil d'alerte (Queue Count Alert)"),
        ts("Inactivité par composant (s depuis la dernière activité)", [target("iris_interop_last_activity", "{{host}}", "A")], 0, 22, unit="s",
           desc="Un service planifié (flux pays, Météo-France) reste inactif entre deux collectes."),
        ts("Composants par statut", [target("sum by (status) (iris_interop_hosts)", "{{status}}", "A")], 12, 22, stack=True, fill=60),
    ]
    p.append(row("Composants", 30))
    join = [
        {"id": "joinByField", "options": {"byField": "host", "mode": "outer"}},
        {"id": "filterFieldsByName", "options": {"include": {"pattern": "^(host|Value.*)$"}}},
        {"id": "organize", "options": {"renameByName": {"Value #A": "Messages", "Value #B": "En erreur", "Value #C": "Suspendus", "Value #D": "Inactif (s)",
                                                         "Value #E": "Statut OK"}}},
    ]
    p.append(table("État des composants", [
        target("sum by (host) (iris_interop_messages)", "", "A", instant=True, fmt="table"),
        target("sum by (host) (iris_interop_messages_errored)", "", "B", instant=True, fmt="table"),
        target("sum by (host) (iris_interop_messages_suspended)", "", "C", instant=True, fmt="table"),
        target("max by (host) (iris_interop_last_activity)", "", "D", instant=True, fmt="table"),
        target(f"sum by (host) (iris_interop_hosts{{{ok}}})", "", "E", instant=True, fmt="table"),
    ], 0, 31, 24, 10, transformations=join, overrides=[
        {"matcher": {"id": "byName", "options": "En erreur"}, "properties": [{"id": "custom.cellOptions", "value": {"type": "color-background"}},
                                                                             {"id": "thresholds", "value": thresholds(("transparent", None), ("red", 1))}]},
        {"matcher": {"id": "byName", "options": "Inactif (s)"}, "properties": [{"id": "unit", "value": "s"}]},
        {"matcher": {"id": "byName", "options": "Statut OK"}, "properties": [{"id": "custom.cellOptions", "value": {"type": "color-background"}},
                                                                             {"id": "thresholds", "value": thresholds(("red", None), ("green", 1))},
                                                                             {"id": "mappings", "value": [{"type": "value", "options": {"0": {"text": "défaut"}, "1": {"text": "OK"}}}]}]},
    ]))
    p.append(row("Flux applicatifs (métriques todo_flow_*)", 41))
    age = "time() - todo_flow_last_message_timestamp_seconds"
    p += [
        bars("Messages des dernières 24 h par composant et statut", [target("sum by (id, status) (todo_flow_messages_day)", "{{id}} {{status}}", "A", instant=True, fmt="table")],
             0, 42, 12, 10, desc="Ens.MessageHeader, cible de chaque message, 24 h glissantes (rafraîchi chaque minute)",
             transformations=[{"id": "groupingToMatrix", "options": {"columnField": "status", "rowField": "id", "valueField": "Value"}}]),
        ts("Messages (24 h) par composant", [target("sum by (id) (todo_flow_messages_day)", "{{id}}", "A")], 12, 42, 12, 10, stack=True),
        table("Dernier message par composant", [target(age, "", "A", instant=True, fmt="table")], 0, 52, 12, 10,
              desc="Âge du dernier message reçu par chaque composant (Ens.MessageHeader.TimeCreated, 24 h glissantes)",
              transformations=[{"id": "organize", "options": {"excludeByName": {"Time": True, "__name__": True, "job": True, "instance": True},
                                                              "renameByName": {"id": "Composant", "Value": "Dernier message il y a"}}},
                              {"id": "sortBy", "options": {"sort": [{"field": "Dernier message il y a", "desc": False}]}}],
              overrides=[{"matcher": {"id": "byName", "options": "Dernier message il y a"}, "properties": [{"id": "unit", "value": "s"},
                         {"id": "custom.cellOptions", "value": {"type": "color-background"}},
                         {"id": "thresholds", "value": thresholds(("green", None), ("orange", 7200), ("red", 90000))}]}]),
        ts("Avertissements / erreurs du journal d'événements (1 h glissante)", [target("sum by (id, level) (todo_flow_log_events_hour)", "{{id}} {{level}}", "A")], 12, 52, 12, 10,
           desc="Ens_Util.Log, types Warning et Error"),
    ]
    return dashboard("iris-interop", "IRIS – Flux d'interopérabilité", p, ["iris", "interop"],
                     "Production TodoMeteo : composants, débit, erreurs, files d'attente (iris_interop_*) et métriques applicatives des flux (todo_flow_*).")


# ───────────────────────────────────────────────────────────────────────── 3. Données météo
def meteo():
    p = []
    p.append(row("Tables", 0))
    p += [
        stat("Temperature — FORECAST", 'todo_temperature_rows{id="FORECAST"}', 0, 1, 4, steps=[("blue", None)], desc="Lignes Meteo.Temperature d'origine FORECAST"),
        stat("Temperature — OBSERVATION", 'todo_temperature_rows{id="OBSERVATION"}', 4, 1, 4, steps=[("blue", None)], desc="Lignes Meteo.Temperature d'origine OBSERVATION"),
        stat("Observation", "todo_observation_rows", 8, 1, 4, steps=[("blue", None)], desc="Lignes Meteo.Observation"),
        stat("Villes de la dernière collecte", "todo_temperature_last_forecast_cities", 12, 1, 4, steps=[("red", None), ("orange", 50), ("green", 90)],
             desc="Villes prévues par la dernière collecte FORECAST (objectif : 100 plus grandes villes)"),
        stat("Dernière collecte FORECAST", 'time() - todo_temperature_last_run_timestamp_seconds{id="FORECAST"}', 16, 1, 4, unit="s",
             steps=[("green", None), ("orange", 7200), ("red", 14400)], desc="Âge de la dernière collecte de prévisions (RunAt)"),
        stat("Calcul des métriques", "todo_collect_seconds", 20, 1, 4, unit="s", steps=[("green", None), ("orange", 5), ("red", 20)], decimals=2,
             desc="Durée du dernier calcul des métriques applicatives (tâche planifiée, chaque minute)"),
    ]
    p.append(row("Meteo.Temperature", 5))
    p += [
        ts("Lignes par origine", [target("todo_temperature_rows", "{{id}}", "A")], 0, 6, desc="Croissance de la table"),
        ts("Lignes écrites sur 24 h glissantes", [target("todo_temperature_rows_written_day", "{{id}}", "A")], 12, 6,
           desc="Lignes dont RunAt est dans les dernières 24 h (collectes FORECAST et chargements OBSERVATION)"),
        ts("Âge de la dernière collecte (s)", [target("time() - todo_temperature_last_run_timestamp_seconds", "{{id}}", "A")], 0, 14, unit="s",
           desc="Maximum de RunAt par origine : monte jusqu'à la collecte suivante puis retombe"),
        ts("Dernier jour couvert (jours par rapport à aujourd'hui)", [target("(todo_temperature_last_date_timestamp_seconds - time()) / 86400", "{{id}}", "A")], 12, 14, unit="none",
           desc="Maximum de ForecastDate : > 0 = jours de prévision d'avance ; < 0 = retard des observations"),
        ts("Dernière collecte FORECAST : températures (°C)", [target('todo_temperature_last_forecast_celsius{id="max_of_max"}', "maximum des TempMax", "A"),
                                                                target('todo_temperature_last_forecast_celsius{id="mean"}', "moyenne des TempMean", "B"),
                                                                target('todo_temperature_last_forecast_celsius{id="min_of_max"}', "minimum des TempMax", "C")],
           0, 22, unit="celsius", desc="Premier jour prévu de la dernière collecte, toutes villes confondues"),
        ts("Dernière collecte FORECAST : villes et lignes", [target("todo_temperature_last_forecast_cities", "villes", "A"), target("todo_temperature_last_forecast_rows", "lignes", "B")], 12, 22),
    ]
    p.append(row("Écritures : insertions et mises à jour", 30))
    wr = "increase(todo_table_writes_total{id=\"%s\",op=~\"Insert|Update\"}[$__rate_interval])"
    p += [
        ts("Meteo.Temperature : insertions et mises à jour", [target(wr % "Meteo.Temperature", "{{op}}", "A")], 0, 31, 12, 8, stack=True, fill=40,
           desc="Écritures par intervalle (triggers d'audit, hors chargements %NOTRIGGER). Les insertions viennent des collectes FORECAST et OBSERVATION."),
        ts("Meteo.Observation : insertions et mises à jour", [target(wr % "Meteo.Observation", "{{op}}", "A")], 12, 31, 12, 8, stack=True, fill=40,
           desc="Écritures par intervalle (triggers d'audit, hors chargements %NOTRIGGER). Les insertions viennent des flux pays et Météo-France."),
        ts("Écritures cumulées depuis la création du compteur", [target('todo_table_writes_total{op=~"Insert|Update"}', "{{id}} {{op}}", "A")], 0, 39, 24, 7),
    ]
    p.append(row("Meteo.Observation et référentiels", 46))
    p += [
        ts("Meteo.Observation : lignes", [target("todo_observation_rows", "observations", "A")], 0, 47),
        ts("Meteo.Observation : dernier jour observé (jours par rapport à aujourd'hui)", [target("(todo_observation_last_date_timestamp_seconds - time()) / 86400", "retard", "A")], 12, 47, unit="none"),
        bars("Référentiels (lignes)", [target("todo_reference_rows", "{{id}}", "A", instant=True, fmt="table")], 0, 55, 12, 8, stack="none",
             transformations=[{"id": "organize", "options": {"excludeByName": {"Time": True, "__name__": True, "job": True, "instance": True}}}]),
        ts("Référentiels : évolution", [target("todo_reference_rows", "{{id}}", "A")], 12, 55),
        ts("Erreurs de calcul des métriques", [target("sum(todo_metrics_errors) or vector(0)", "blocs en échec", "A"),
                                               target("time() - todo_metrics_collect_timestamp_seconds", "âge des mesures (s)", "B")], 0, 63, 24, 6,
           desc="L'âge des mesures dépasse 2 minutes si la tâche « Meteo - métriques Prometheus » ne tourne plus"),
    ]
    return dashboard("meteo-data", "Météo – Tables Temperature et Observation", p, ["meteo"],
                     "Volumes et fraîcheur des tables Meteo.Temperature / Meteo.Observation / référentiels (métriques applicatives todo_*).")


# ───────────────────────────────────────────────────────────────────────── 4. Journaux
def journaux():
    var = [
        {"name": "level", "label": "Gravité", "type": "custom", "multi": True, "includeAll": True, "allValue": ".+", "current": {"text": "All", "value": "$__all"},
         "query": "info,warning,severe,fatal", "options": []},
        {"name": "category", "label": "Catégorie", "type": "query", "datasource": LOKI, "multi": True, "includeAll": True, "allValue": ".+",
         "current": {"text": "All", "value": "$__all"}, "refresh": 2, "sort": 1,
         "query": {"label": "category", "refId": "cat", "stream": '{job="iris"}', "type": 1}},
        {"name": "search", "label": "Texte (regex)", "type": "textbox", "query": "", "current": {"text": "", "value": ""}},
    ]
    sel = '{job="iris", level=~"$level", category=~"$category"} |~ "(?i)$search"'
    p = [
        stat("Messages", f'sum(count_over_time({sel} [$__range]))', 0, 0, 4, 4, steps=[("blue", None)]).copy(),
        stat("Avertissements", f'sum(count_over_time({{job="iris", level="warning", category=~"$category"}} |~ "(?i)$search" [$__range])) or vector(0)', 4, 0, 4, 4,
             steps=[("green", None), ("orange", 1)]),
        stat("Sévères", f'sum(count_over_time({{job="iris", level="severe", category=~"$category"}} |~ "(?i)$search" [$__range])) or vector(0)', 8, 0, 4, 4,
             steps=[("green", None), ("red", 1)]),
        stat("Fatals", f'sum(count_over_time({{job="iris", level="fatal", category=~"$category"}} |~ "(?i)$search" [$__range])) or vector(0)', 12, 0, 4, 4,
             steps=[("green", None), ("dark-red", 1)]),
    ]
    for pn in p:
        pn["datasource"] = LOKI
        for t in pn["targets"]:
            t["datasource"] = LOKI
    p += [
        ts("Messages par gravité", [target(f'sum by (level) (count_over_time({sel} [$__interval]))', "{{level}}", "A", ds=LOKI)], 16, 0, 8, 4, ds=LOKI,
           stack=True, fill=60, overrides=level_overrides()),
        ts("Messages par catégorie", [target(f'sum by (category) (count_over_time({sel} [$__interval]))', "{{category}}", "A", ds=LOKI)], 0, 4, 12, 8, ds=LOKI, stack=True, fill=60),
        bars("Catégories sur la période", [target(f'sum by (category) (count_over_time({sel} [$__range]))', "{{category}}", "A", ds=LOKI, instant=True, fmt="table")],
             12, 4, 12, 8, stack="none", transformations=[{"id": "organize", "options": {"excludeByName": {"Time": True}}}]),
        logs("messages.log", sel, 0, 12, 24, 18),
    ]
    p[-2]["datasource"] = LOKI
    return dashboard("iris-logs", "IRIS – Journaux (messages.log)", p, ["iris", "logs"],
                     "Console de l'instance IRIS (messages.log) collectée par Grafana Alloy dans Loki : gravité 0 info, 1 warning, 2 severe, 3 fatal.",
                     variables=var, time_from="now-24h")


if __name__ == "__main__":
    write("iris-overview.json", overview())
    write("iris-interop.json", interop())
    write("meteo-data.json", meteo())
    write("iris-logs.json", journaux())
    print("dashboards écrits dans", OUT)
