/// Banc d'essai temporaire (stockage ligne, USEEXTENTSET = 0).
Class Meteo.Bench.RowNoExt Extends %Persistent
{

Parameter USEEXTENTSET = 0;

Property Station As Meteo.Station [ Required ];

Property ObsDate As %Date [ Required ];

Property PrecipMm As %Numeric(SCALE = 1);

Property TempMin As %Numeric(SCALE = 1);

Property TempMax As %Numeric(SCALE = 1);

Property TempAvg As %Numeric(SCALE = 1);

Property WindAvg As %Numeric(SCALE = 1);

Property Created As %TimeStamp;

Index UK On (Station, ObsDate) [ Unique ];

Index StationBitmapIdx On Station [ Type = bitmap ];

Index ObsDateIdx On ObsDate [ Type = bitmap ];

Index ExtentIdx [ Extent, Type = bitmap ];

Storage Default
{
<Data name="RowNoExtDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Station</Value>
</Value>
<Value name="3">
<Value>ObsDate</Value>
</Value>
<Value name="4">
<Value>PrecipMm</Value>
</Value>
<Value name="5">
<Value>TempMin</Value>
</Value>
<Value name="6">
<Value>TempMax</Value>
</Value>
<Value name="7">
<Value>TempAvg</Value>
</Value>
<Value name="8">
<Value>WindAvg</Value>
</Value>
<Value name="9">
<Value>Created</Value>
</Value>
</Data>
<DataLocation>^Meteo.Bench.RowNoExtD</DataLocation>
<DefaultData>RowNoExtDefaultData</DefaultData>
<IdLocation>^Meteo.Bench.RowNoExtD</IdLocation>
<IndexLocation>^Meteo.Bench.RowNoExtI</IndexLocation>
<StreamLocation>^Meteo.Bench.RowNoExtS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
