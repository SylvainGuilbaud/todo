"""Noms des éléments de la production TodoMeteo : source unique partagée par les classes d'hôtes (cibles, pyprod/TodoMeteo.py)
et par la définition de la production (pyprod/TodoProduction.py). Module ordinaire, sans dépendance à intersystems_pyprod."""

# Flux 1 : températures Open-Meteo -> Meteo.Temperature
BS_CITIES, BP_WEATHER = "TodoMeteo.CityBS", "TodoMeteo.CityWeatherBP"
BO_GEOCODING, BO_FORECAST, BO_STORE = "TodoMeteo.GeocodingBO", "TodoMeteo.ForecastBO", "TodoMeteo.TemperatureStoreBO"
# Flux 2 : observations quotidiennes Météo-France -> Meteo.Observation
BS_MF, BP_OBS, BO_OBS = "TodoMeteo.MeteoFranceBS", "TodoMeteo.ObservationBP", "TodoMeteo.ObservationStoreBO"
# Flux pays (un par entrée de pyprod/countries.py, ex. India) : noms dérivés de la CountrySpec, voir COUNTRIES[code].bs / .bp / .bo
