/// Référentiel : régions (françaises : geo.api.gouv.fr).
Class Meteo.Region Extends %Persistent
{

Property RegionCode As %String(MAXLEN = 3) [ Required ];

Property Name As %String(MAXLEN = 100) [ Required ];

/// Pays de la région : <code>Region-&gt;Country-&gt;Name</code> en SQL.
Property Country As Meteo.Country [ Required ];

Index PKRegion On RegionCode [ IdKey, PrimaryKey, Unique ];

ForeignKey FKRegionCountry(Country) References Meteo.Country();

Storage Default
{
<Data name="RegionDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Name</Value>
</Value>
<Value name="3">
<Value>Country</Value>
</Value>
</Data>
<DataLocation>^Meteo.RegionD</DataLocation>
<DefaultData>RegionDefaultData</DefaultData>
<IdLocation>^Meteo.RegionD</IdLocation>
<IndexLocation>^Meteo.RegionI</IndexLocation>
<StreamLocation>^Meteo.RegionS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
