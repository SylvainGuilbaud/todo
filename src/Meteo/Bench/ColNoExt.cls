/// Banc d'essai temporaire (stockage colonne, USEEXTENTSET = 0).
Class Meteo.Bench.ColNoExt Extends %Persistent [ Final ]
{

Parameter USEEXTENTSET = 0;

Parameter STORAGEDEFAULT = "columnar";

Property Station As Meteo.Station [ Required ];

Property ObsDate As %Date [ Required ];

Property PrecipMm As %Numeric(SCALE = 1);

Property TempMin As %Numeric(SCALE = 1);

Property TempMax As %Numeric(SCALE = 1);

Property TempAvg As %Numeric(SCALE = 1);

Property WindAvg As %Numeric(SCALE = 1);

Property Created As %TimeStamp;

Index UK On (Station, ObsDate) [ Unique ];

Storage Default
{
<Data name="_CDM_Created">
<Attribute>Created</Attribute>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_ObsDate">
<Attribute>ObsDate</Attribute>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_PrecipMm">
<Attribute>PrecipMm</Attribute>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Station">
<Attribute>Station</Attribute>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempAvg">
<Attribute>TempAvg</Attribute>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempMax">
<Attribute>TempMax</Attribute>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempMin">
<Attribute>TempMin</Attribute>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_WindAvg">
<Attribute>WindAvg</Attribute>
<Structure>vector</Structure>
</Data>
<DataLocation>^Meteo.Bench.ColNoExtD</DataLocation>
<IdLocation>^Meteo.Bench.ColNoExtD</IdLocation>
<IndexLocation>^Meteo.Bench.ColNoExtI</IndexLocation>
<StreamLocation>^Meteo.Bench.ColNoExtS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
