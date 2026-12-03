/// Référentiel : commune dont la production TodoMeteo relève les températures.
Class Meteo.City Extends %Persistent
{

/// Code INSEE de la commune.
Property CityCode As %String(MAXLEN = 5) [ Required ];

Property Name As %String(MAXLEN = 100) [ Required ];

Property Department As Meteo.Department [ Required ];

Property Population As %Integer;

Property Latitude As %Numeric(SCALE = 5);

Property Longitude As %Numeric(SCALE = 5);

Property Elevation As %Numeric(SCALE = 1);

Property Timezone As %String(MAXLEN = 40);

Index PKCity On CityCode [ IdKey, PrimaryKey, Unique ];

ForeignKey FKCityDepartment(Department) References Meteo.Department();

/// Audit applicatif des modifications (événements utilisateur TODO, voir <class>Meteo.Audit</class>).
Trigger AuditInsert [ Event = INSERT, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Insert("Meteo.City",{ID})
}

Trigger AuditSnapshot [ Event = UPDATE, Foreach = row/object, Time = BEFORE ]
{
	Do ##class(Meteo.Audit).Snapshot("Meteo.City",{ID})
}

Trigger AuditUpdate [ Event = UPDATE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Update("Meteo.City",{ID})
}

Trigger AuditDelete [ Event = DELETE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Delete("Meteo.City",{ID})
}

Storage Default
{
<Data name="CityDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Name</Value>
</Value>
<Value name="3">
<Value>Department</Value>
</Value>
<Value name="4">
<Value>Population</Value>
</Value>
<Value name="5">
<Value>Latitude</Value>
</Value>
<Value name="6">
<Value>Longitude</Value>
</Value>
<Value name="7">
<Value>Elevation</Value>
</Value>
<Value name="8">
<Value>Timezone</Value>
</Value>
</Data>
<DataLocation>^Meteo.CityD</DataLocation>
<DefaultData>CityDefaultData</DefaultData>
<IdLocation>^Meteo.CityD</IdLocation>
<IndexLocation>^Meteo.CityI</IndexLocation>
<StreamLocation>^Meteo.CityS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
