/// Jumeau à stockage COLONNE de <class>Meteo.Observation</class>, pour démontrer l'intérêt du stockage orienté colonne
/// (notebook <code>todo-stockage-colonne.ipynb</code>). Toutes les propriétés sont stockées en colonne (<code>STORAGEDEFAULT = "columnar"</code>) :
/// un agrégat (AVG, MAX, COUNT…) ne lit que les colonnes citées, par blocs de valeurs contiguës, sans parcourir les lignes entières.
/// Mêmes colonnes que Meteo.Observation, mais volontairement sans index bitmap, sans trigger (cube, audit) ni clé étrangère : on compare
/// le stockage colonne seul à la table ligne indexée. Alimentée au fil de l'eau par les business operations du flux
/// (voir pyprod/meteo_columnar.py) ; chargement initial : scripts/load-columnar.sh.
Class Meteo.ObservationCol Extends %Persistent [ Final ]
{

/// Stockage colonne pour toutes les propriétés de la table.
Parameter STORAGEDEFAULT = "columnar";

Property Station As Meteo.Station [ Required ];

Property ObsDate As %Date [ Required ];

/// Précipitations, en mm.
Property PrecipMm As %Numeric(SCALE = 1);

Property TempMin As %Numeric(SCALE = 1);

Property TempMax As %Numeric(SCALE = 1);

Property TempAvg As %Numeric(SCALE = 1);

/// Vent moyen en m/s (Météo-France seulement).
Property WindAvg As %Numeric(SCALE = 1);

/// Création de la ligne source (copiée de la table d'origine).
Property Created As %TimeStamp;

Index UKObservationCol On (Station, ObsDate) [ Unique ];

}
