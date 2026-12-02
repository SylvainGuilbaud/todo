/// Référentiel : origine d'un jeu de données (Météo-France, NOAA GHCN…).
Class Meteo.DataSource Extends %Persistent
{

Property SourceCode As %String(MAXLEN = 12) [ Required ];

Property Name As %String(MAXLEN = 100) [ Required ];

Property Provider As %String(MAXLEN = 100);

Property License As %String(MAXLEN = 100);

Property Url As %String(MAXLEN = 300);

/// La clé naturelle est l'ID : une référence vers cette classe contient directement le code.
Index PKDataSource On SourceCode [ IdKey, PrimaryKey, Unique ];

Storage Default
{
<Data name="DataSourceDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Name</Value>
</Value>
<Value name="3">
<Value>Provider</Value>
</Value>
<Value name="4">
<Value>License</Value>
</Value>
<Value name="5">
<Value>Url</Value>
</Value>
</Data>
<DataLocation>^Meteo.DataSourceD</DataLocation>
<DefaultData>DataSourceDefaultData</DefaultData>
<IdLocation>^Meteo.DataSourceD</IdLocation>
<IndexLocation>^Meteo.DataSourceI</IndexLocation>
<StreamLocation>^Meteo.DataSourceS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
