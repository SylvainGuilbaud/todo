/// Jumeau à stockage COLONNE de <class>Meteo.Temperature</class> (voir <class>Meteo.ObservationCol</class>) : chaque propriété est
/// stockée en colonne (<code>STORAGEDEFAULT = "columnar"</code>), sans index bitmap, trigger ni clé étrangère.
/// Alimentée au fil de l'eau par les business operations du flux (pyprod/meteo_columnar.py) ; chargement initial : scripts/load-columnar.sh.
Class Meteo.TemperatureCol Extends %Persistent [ Final ]
{

Parameter USEEXTENTSET = 1;

/// Stockage colonne pour toutes les propriétés de la table.
Parameter STORAGEDEFAULT = "columnar";

Property RunAt As %TimeStamp [ Required ];

/// FORECAST (production Open-Meteo) ou OBSERVATION (fichiers historiques).
Property Origin As %String(VALUELIST = ",FORECAST,OBSERVATION") [ InitialExpression = "FORECAST", Required ];

Property City As Meteo.City [ Required ];

Property ForecastDate As %Date [ Required ];

/// Année de ForecastDate, matérialisée : <code>GROUP BY ForecastYear</code> est bien plus rapide que <code>GROUP BY YEAR(ForecastDate)</code>
/// (la fonction est évaluée ligne par ligne). Renseignée par pyprod/meteo_columnar.py.
Property ForecastYear As %Integer;

Property TempMax As %Numeric(SCALE = 1);

Property TempMin As %Numeric(SCALE = 1);

/// (max + min) / 2
Property TempMean As %Numeric(SCALE = 2);

/// Température à l'instant de la collecte (ligne du jour seulement).
Property CurrentTemp As %Numeric(SCALE = 1);

Property CurrentTime As %String(MAXLEN = 16);

/// Création de la ligne source (copiée de la table d'origine).
Property Created As %TimeStamp;

Index UKTemperatureCol On (RunAt, City, ForecastDate) [ Unique ];

/// Cube MeteoTemperatureCol tenu à jour en temps réel (voir <class>Meteo.CubeSync</class>). Inactifs pour un chargement massif (INSERT %NOTRIGGER) : reconstruire alors le cube (scripts/build-cubes.sh).
Trigger CubeInsert [ Event = INSERT, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.CubeSync).Process("MeteoTemperatureCol",{ID})
}

Trigger CubeUpdate [ Event = UPDATE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.CubeSync).Process("MeteoTemperatureCol",{ID})
}

Trigger CubeDelete [ Event = DELETE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.CubeSync).Delete("MeteoTemperatureCol",{ID})
}

Storage Default
{
<Data name="_CDM_City">
<Attribute>City</Attribute>
<ColumnarGlobal>^Ed0C.BdS2.1.V1</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Created">
<Attribute>Created</Attribute>
<ColumnarGlobal>^Ed0C.BdS2.1.V2</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_CurrentTemp">
<Attribute>CurrentTemp</Attribute>
<ColumnarGlobal>^Ed0C.BdS2.1.V3</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_CurrentTime">
<Attribute>CurrentTime</Attribute>
<ColumnarGlobal>^Ed0C.BdS2.1.V4</ColumnarGlobal>
<SmallChunkSize>32000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_ForecastDate">
<Attribute>ForecastDate</Attribute>
<ColumnarGlobal>^Ed0C.BdS2.1.V5</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_ForecastYear">
<Attribute>ForecastYear</Attribute>
<ColumnarGlobal>^Ed0C.BdS2.1.V11</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Origin">
<Attribute>Origin</Attribute>
<ColumnarGlobal>^Ed0C.BdS2.1.V6</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_RunAt">
<Attribute>RunAt</Attribute>
<ColumnarGlobal>^Ed0C.BdS2.1.V7</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempMax">
<Attribute>TempMax</Attribute>
<ColumnarGlobal>^Ed0C.BdS2.1.V8</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempMean">
<Attribute>TempMean</Attribute>
<ColumnarGlobal>^Ed0C.BdS2.1.V9</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempMin">
<Attribute>TempMin</Attribute>
<ColumnarGlobal>^Ed0C.BdS2.1.V10</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<DataLocation>^Ed0C.BdS2.1</DataLocation>
<ExtentLocation>^Ed0C.BdS2</ExtentLocation>
<IdLocation>^Ed0C.BdS2.1</IdLocation>
<Index name="$TemperatureCol">
<Location>^Ed0C.BdS2.2</Location>
</Index>
<Index name="IDKEY">
<Location>^Ed0C.BdS2.1</Location>
</Index>
<Index name="UKTemperatureCol">
<Location>^Ed0C.BdS2.3</Location>
</Index>
<IndexLocation>^Ed0C.BdS2.I</IndexLocation>
<StreamLocation>^Ed0C.BdS2.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
