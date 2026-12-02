Class ZT.Cty Extends %Persistent
{

Property Code As %String(MAXLEN = 2) [ Required ];

Property Name As %String(MAXLEN = 100);

Index PKCty On Code [ IdKey, PrimaryKey, Unique ];

Storage Default
{
<Data name="CtyDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Name</Value>
</Value>
</Data>
<DataLocation>^ZT.CtyD</DataLocation>
<DefaultData>CtyDefaultData</DefaultData>
<IdLocation>^ZT.CtyD</IdLocation>
<IndexLocation>^ZT.CtyI</IndexLocation>
<StreamLocation>^ZT.CtyS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
