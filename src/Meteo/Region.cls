/// Référentiel : régions (françaises : geo.api.gouv.fr).
Class Meteo.Region Extends %Persistent
{

Property RegionCode As %String(MAXLEN = 3) [ Required ];

Property Name As %String(MAXLEN = 100) [ Required ];

/// Pays de la région : <code>Region-&gt;Country-&gt;Name</code> en SQL.
Property Country As Meteo.Country [ Required ];

Index PKRegion On RegionCode [ IdKey, PrimaryKey, Unique ];

ForeignKey FKRegionCountry(Country) References Meteo.Country();

/// Audit applicatif des modifications (événements utilisateur TODO, voir <class>Meteo.Audit</class>).
Trigger AuditInsert [ Event = INSERT, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Insert("Meteo.Region",{ID})
}

Trigger AuditSnapshot [ Event = UPDATE, Foreach = row/object, Time = BEFORE ]
{
	Do ##class(Meteo.Audit).Snapshot("Meteo.Region",{ID})
}

Trigger AuditUpdate [ Event = UPDATE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Update("Meteo.Region",{ID})
}

Trigger AuditDelete [ Event = DELETE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Delete("Meteo.Region",{ID})
}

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
