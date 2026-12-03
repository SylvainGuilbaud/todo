/// Référentiel : départements français (01..95, 2A, 2B, 971..976).
Class Meteo.Department Extends %Persistent
{

Property DepartmentCode As %String(MAXLEN = 3) [ Required ];

Property Name As %String(MAXLEN = 100) [ Required ];

/// Région du département : <code>Department-&gt;Region-&gt;Name</code> en SQL.
Property Region As Meteo.Region;

Index PKDepartment On DepartmentCode [ IdKey, PrimaryKey, Unique ];

ForeignKey FKDepartmentRegion(Region) References Meteo.Region();

/// Audit applicatif des modifications (événements utilisateur TODO, voir <class>Meteo.Audit</class>).
Trigger AuditInsert [ Event = INSERT, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Insert("Meteo.Department",{ID})
}

Trigger AuditSnapshot [ Event = UPDATE, Foreach = row/object, Time = BEFORE ]
{
	Do ##class(Meteo.Audit).Snapshot("Meteo.Department",{ID})
}

Trigger AuditUpdate [ Event = UPDATE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Update("Meteo.Department",{ID})
}

Trigger AuditDelete [ Event = DELETE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Delete("Meteo.Department",{ID})
}

Storage Default
{
<Data name="DepartmentDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Name</Value>
</Value>
<Value name="3">
<Value>Region</Value>
</Value>
</Data>
<DataLocation>^Meteo.DepartmentD</DataLocation>
<DefaultData>DepartmentDefaultData</DefaultData>
<IdLocation>^Meteo.DepartmentD</IdLocation>
<IndexLocation>^Meteo.DepartmentI</IndexLocation>
<StreamLocation>^Meteo.DepartmentS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
