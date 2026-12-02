Class ZT.Stn Extends %Persistent
{

Property StationId As %String(MAXLEN = 20) [ Required ];

Property Name As %String(MAXLEN = 100);

Property Country As ZT.Cty [ Required ];

Index PKStn On StationId [ IdKey, PrimaryKey, Unique ];

ForeignKey FKStnCountry(Country) References ZT.Cty();

Storage Default
{
<Data name="StnDefaultData">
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
<DataLocation>^ZT.StnD</DataLocation>
<DefaultData>StnDefaultData</DefaultData>
<IdLocation>^ZT.StnD</IdLocation>
<IndexLocation>^ZT.StnI</IndexLocation>
<StreamLocation>^ZT.StnS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
