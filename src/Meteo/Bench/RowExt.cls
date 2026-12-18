/// Banc d'essai temporaire (stockage ligne, USEEXTENTSET = 1).
Class Meteo.Bench.RowExt Extends %Persistent
{

Parameter USEEXTENTSET = 1;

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
<Data name="RowExtDefaultData">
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
<DataLocation>^BZIg.E1aD.1</DataLocation>
<DefaultData>RowExtDefaultData</DefaultData>
<ExtentLocation>^BZIg.E1aD</ExtentLocation>
<IdLocation>^BZIg.E1aD.1</IdLocation>
<Index name="ExtentIdx">
<Location>^BZIg.E1aD.2</Location>
</Index>
<Index name="IDKEY">
<Location>^BZIg.E1aD.1</Location>
</Index>
<Index name="ObsDateIdx">
<Location>^BZIg.E1aD.3</Location>
</Index>
<Index name="StationBitmapIdx">
<Location>^BZIg.E1aD.4</Location>
</Index>
<Index name="UK">
<Location>^BZIg.E1aD.5</Location>
</Index>
<IndexLocation>^BZIg.E1aD.I</IndexLocation>
<StreamLocation>^BZIg.E1aD.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
