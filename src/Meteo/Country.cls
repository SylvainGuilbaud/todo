/// Référentiel : pays (code GHCN / FIPS 10-4 sur 2 lettres ; FR = France).
Class Meteo.Country Extends %Persistent
{

Property CountryCode As %String(MAXLEN = 2) [ Required ];

Property Name As %String(MAXLEN = 100) [ Required ];

Index PKCountry On CountryCode [ IdKey, PrimaryKey, Unique ];

Storage Default
{
<Data name="CountryDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Name</Value>
</Value>
</Data>
<DataLocation>^Meteo.CountryD</DataLocation>
<DefaultData>CountryDefaultData</DefaultData>
<IdLocation>^Meteo.CountryD</IdLocation>
<IndexLocation>^Meteo.CountryI</IndexLocation>
<StreamLocation>^Meteo.CountryS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
