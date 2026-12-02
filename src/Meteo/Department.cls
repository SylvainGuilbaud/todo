/// Référentiel : départements français (01..95, 2A, 2B, 971..976).
Class Meteo.Department Extends %Persistent
{

Property DepartmentCode As %String(MAXLEN = 3) [ Required ];

Property Name As %String(MAXLEN = 100) [ Required ];

/// Région du département : <code>Department-&gt;Region-&gt;Name</code> en SQL.
Property Region As Meteo.Region;

Index PKDepartment On DepartmentCode [ IdKey, PrimaryKey, Unique ];

ForeignKey FKDepartmentRegion(Region) References Meteo.Region();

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
