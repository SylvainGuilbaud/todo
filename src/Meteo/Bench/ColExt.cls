/// Banc d'essai temporaire (stockage colonne, USEEXTENTSET = 1).
Class Meteo.Bench.ColExt Extends %Persistent [ Final ]
{

Parameter USEEXTENTSET = 1;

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
<ColumnarGlobal>^BZIg.CiL5.1.V1</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_ObsDate">
<Attribute>ObsDate</Attribute>
<ColumnarGlobal>^BZIg.CiL5.1.V2</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_PrecipMm">
<Attribute>PrecipMm</Attribute>
<ColumnarGlobal>^BZIg.CiL5.1.V3</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Station">
<Attribute>Station</Attribute>
<ColumnarGlobal>^BZIg.CiL5.1.V4</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempAvg">
<Attribute>TempAvg</Attribute>
<ColumnarGlobal>^BZIg.CiL5.1.V5</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempMax">
<Attribute>TempMax</Attribute>
<ColumnarGlobal>^BZIg.CiL5.1.V6</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TempMin">
<Attribute>TempMin</Attribute>
<ColumnarGlobal>^BZIg.CiL5.1.V7</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_WindAvg">
<Attribute>WindAvg</Attribute>
<ColumnarGlobal>^BZIg.CiL5.1.V8</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<DataLocation>^BZIg.CiL5.1</DataLocation>
<ExtentLocation>^BZIg.CiL5</ExtentLocation>
<IdLocation>^BZIg.CiL5.1</IdLocation>
<Index name="$ColExt">
<Location>^BZIg.CiL5.2</Location>
</Index>
<Index name="IDKEY">
<Location>^BZIg.CiL5.1</Location>
</Index>
<Index name="UK">
<Location>^BZIg.CiL5.3</Location>
</Index>
<IndexLocation>^BZIg.CiL5.I</IndexLocation>
<StreamLocation>^BZIg.CiL5.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
