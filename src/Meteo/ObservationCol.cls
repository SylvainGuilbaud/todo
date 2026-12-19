/// Jumeau à stockage COLONNE de <class>Meteo.Observation</class>, pour démontrer l'intérêt du stockage orienté colonne
/// (notebook <code>todo-stockage-colonne.ipynb</code>). Toutes les propriétés sont stockées en colonne (<code>STORAGEDEFAULT = "columnar"</code>) :
/// un agrégat (AVG, MAX, COUNT…) ne lit que les colonnes citées, par blocs de valeurs contiguës, sans parcourir les lignes entières.
/// Mêmes colonnes que Meteo.Observation (plus ObsYear), mais volontairement sans index bitmap, sans trigger (cube, audit) ni clé étrangère : on compare
/// le stockage colonne seul à la table ligne indexée. Alimentée au fil de l'eau par les business operations du flux
/// (voir pyprod/meteo_columnar.py) ; chargement initial : scripts/load-columnar.sh.
Class Meteo.ObservationCol Extends %Persistent [ Final ]
{

Parameter USEEXTENTSET = 1;

/// Stockage colonne pour toutes les propriétés de la table.
Parameter STORAGEDEFAULT = "columnar";

Property Station As Meteo.Station [ Required ];

Property ObsDate As %Date [ Required ];

/// Année de ObsDate, matérialisée : <code>GROUP BY ObsYear</code> est ~10 à 20 fois plus rapide que <code>GROUP BY YEAR(ObsDate)</code>
/// (la fonction est évaluée ligne par ligne), et ne dépend pas de l'extent set. Renseignée par pyprod/meteo_columnar.py.
Property ObsYear As %Integer;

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

/// Cube MeteoObservationCol tenu à jour en temps réel (voir <class>Meteo.CubeSync</class>). Inactifs pour un chargement massif (INSERT %NOTRIGGER) : reconstruire alors le cube (scripts/build-cubes.sh).
Trigger CubeInsert [ Event = INSERT, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.CubeSync).Process("MeteoObservationCol",{ID})
}

Trigger CubeUpdate [ Event = UPDATE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.CubeSync).Process("MeteoObservationCol",{ID})
}

Trigger CubeDelete [ Event = DELETE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.CubeSync).Delete("MeteoObservationCol",{ID})
}

Storage Default
{
<Data name="_CDM_Created">
<Attribute>Created</Attribute>
<ColumnarGlobal>^Ed0C.Cixx.1.V1</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_ObsDate">
<Attribute>ObsDate</Attribute>
<ColumnarGlobal>^Ed0C.Cixx.1.V2</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_ObsYear">
<Attribute>ObsYear</Attribute>
<ColumnarGlobal>^Ed0C.Cixx.1.V9</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_PrecipMm">
<Attribute>PrecipMm</Attribute>
<ColumnarGlobal>^Ed0C.Cixx.1.V3</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Station">
<Attribute>Station</Attribute>
<ColumnarGlobal>^Ed0C.Cixx.1.V4</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempAvg">
<Attribute>TempAvg</Attribute>
<ColumnarGlobal>^Ed0C.Cixx.1.V5</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempMax">
<Attribute>TempMax</Attribute>
<ColumnarGlobal>^Ed0C.Cixx.1.V6</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempMin">
<Attribute>TempMin</Attribute>
<ColumnarGlobal>^Ed0C.Cixx.1.V7</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_WindAvg">
<Attribute>WindAvg</Attribute>
<ColumnarGlobal>^Ed0C.Cixx.1.V8</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<DataLocation>^Ed0C.Cixx.1</DataLocation>
<ExtentLocation>^Ed0C.Cixx</ExtentLocation>
<IdLocation>^Ed0C.Cixx.1</IdLocation>
<Index name="$ObservationCol">
<Location>^Ed0C.Cixx.2</Location>
</Index>
<Index name="IDKEY">
<Location>^Ed0C.Cixx.1</Location>
</Index>
<Index name="UKObservationCol">
<Location>^Ed0C.Cixx.3</Location>
</Index>
<IndexLocation>^Ed0C.Cixx.I</IndexLocation>
<StreamLocation>^Ed0C.Cixx.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
