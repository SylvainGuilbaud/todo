/// Entrepôt (agence) du distributeur.
Class Pharma.Entrepot Extends %Persistent
{

Property Code As %String(MAXLEN = 10) [ Required ];

Property Nom As %String(MAXLEN = 60) [ Required ];

Property Region As %String(MAXLEN = 60);

Index CodeIdx On Code [ Unique ];

Storage Default
{
<Data name="EntrepotDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Code</Value>
</Value>
<Value name="3">
<Value>Nom</Value>
</Value>
<Value name="4">
<Value>Region</Value>
</Value>
</Data>
<DataLocation>^Pharma.EntrepotD</DataLocation>
<DefaultData>EntrepotDefaultData</DefaultData>
<IdLocation>^Pharma.EntrepotD</IdLocation>
<IndexLocation>^Pharma.EntrepotI</IndexLocation>
<StreamLocation>^Pharma.EntrepotS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
