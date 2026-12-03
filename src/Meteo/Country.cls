/// Référentiel : pays (code GHCN / FIPS 10-4 sur 2 lettres ; FR = France).
Class Meteo.Country Extends %Persistent
{

Property CountryCode As %String(MAXLEN = 2) [ Required ];

Property Name As %String(MAXLEN = 100) [ Required ];

Index PKCountry On CountryCode [ IdKey, PrimaryKey, Unique ];

/// Audit applicatif des modifications (événements utilisateur TODO, voir <class>Meteo.Audit</class>).
Trigger AuditInsert [ Event = INSERT, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Insert("Meteo.Country",{ID})
}

Trigger AuditSnapshot [ Event = UPDATE, Foreach = row/object, Time = BEFORE ]
{
	Do ##class(Meteo.Audit).Snapshot("Meteo.Country",{ID})
}

Trigger AuditUpdate [ Event = UPDATE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Update("Meteo.Country",{ID})
}

Trigger AuditDelete [ Event = DELETE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Delete("Meteo.Country",{ID})
}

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
