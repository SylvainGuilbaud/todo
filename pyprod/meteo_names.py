"""Noms des éléments de la production TodoMeteo : source unique partagée par les classes d'hôtes (cibles, pyprod/TodoMeteo.py)
et par la définition de la production (pyprod/TodoProduction.py). Module ordinaire, sans dépendance à intersystems_pyprod."""

# Flux 1 : températures Open-Meteo -> Meteo.Temperature
BS_CITIES, BP_WEATHER = "TodoMeteo.CityBS", "TodoMeteo.CityWeatherBP"
BO_GEOCODING, BO_FORECAST, BO_STORE = "TodoMeteo.GeocodingBO", "TodoMeteo.ForecastBO", "TodoMeteo.TemperatureStoreBO"
# Flux 2 : observations quotidiennes Météo-France -> Meteo.Observation
BS_MF, BP_OBS, BO_OBS = "TodoMeteo.MeteoFranceBS", "TodoMeteo.ObservationBP", "TodoMeteo.ObservationStoreBO"
# Flux pays (un par entrée de pyprod/countries.py, ex. India) : noms dérivés de la CountrySpec, voir COUNTRIES[code].bs / .bp / .bo
# Flux qualité de l'air et épidémiologie (pyprod/TodoSante.py, logique dans pyprod/sante_flow.py)
BS_GEODAIR, BP_GEODAIR, BO_GEODAIR = "TodoSante.GeodairBS", "TodoSante.GeodairBP", "TodoSante.GeodairStoreBO"     # Geod'air -> Air.DailyMeasure
BS_ATMO, BP_ATMO, BO_ATMO = "TodoSante.AtmoBS", "TodoSante.AtmoBP", "TodoSante.AtmoStoreBO"                       # indice ATMO -> Air.AtmoDaily
BS_SPF, BP_SPF, BO_SPF = "TodoSante.SpfBS", "TodoSante.SpfBP", "TodoSante.SpfStoreBO"                             # SPF (Odissé) -> Epi.WeeklyActivity
