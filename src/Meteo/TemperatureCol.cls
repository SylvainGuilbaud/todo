/// Jumeau à stockage COLONNE de <class>Meteo.Temperature</class> (voir <class>Meteo.ObservationCol</class>) : chaque propriété est
/// stockée en colonne (<code>STORAGEDEFAULT = "columnar"</code>), sans index bitmap, trigger ni clé étrangère.
/// Alimentée au fil de l'eau par les business operations du flux (pyprod/meteo_columnar.py) ; chargement initial : scripts/load-columnar.sh.
Class Meteo.TemperatureCol Extends %Persistent [ Final ]
{

/// Stockage colonne pour toutes les propriétés de la table.
Parameter STORAGEDEFAULT = "columnar";

Property RunAt As %TimeStamp [ Required ];

/// FORECAST (production Open-Meteo) ou OBSERVATION (fichiers historiques).
Property Origin As %String(VALUELIST = ",FORECAST,OBSERVATION") [ InitialExpression = "FORECAST", Required ];

Property City As Meteo.City [ Required ];

Property ForecastDate As %Date [ Required ];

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

Storage Default
{
<Data name="_CDM_City">
<Attribute>City</Attribute>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Created">
<Attribute>Created</Attribute>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_CurrentTemp">
<Attribute>CurrentTemp</Attribute>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_CurrentTime">
<Attribute>CurrentTime</Attribute>
<SmallChunkSize>32000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_ForecastDate">
<Attribute>ForecastDate</Attribute>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Origin">
<Attribute>Origin</Attribute>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_RunAt">
<Attribute>RunAt</Attribute>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempMax">
<Attribute>TempMax</Attribute>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempMean">
<Attribute>TempMean</Attribute>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempMin">
<Attribute>TempMin</Attribute>
<Structure>vector</Structure>
</Data>
<DataLocation>^Meteo.TemperatureColD</DataLocation>
<IdLocation>^Meteo.TemperatureColD</IdLocation>
<IndexLocation>^Meteo.TemperatureColI</IndexLocation>
<StreamLocation>^Meteo.TemperatureColS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
