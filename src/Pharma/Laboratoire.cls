/// Laboratoire pharmaceutique fournisseur du distributeur (noms fictifs : jeu de démonstration).
Class Pharma.Laboratoire Extends %Persistent
{

Property Nom As %String(MAXLEN = 80) [ Required ];

Property Pays As %String(MAXLEN = 40) [ InitialExpression = "France" ];

Index NomIdx On Nom [ Unique ];

Storage Default
{
<Data name="LaboratoireDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Nom</Value>
</Value>
<Value name="3">
<Value>Pays</Value>
</Value>
</Data>
<DataLocation>^Pharma.LaboratoireD</DataLocation>
<DefaultData>LaboratoireDefaultData</DefaultData>
<IdLocation>^Pharma.LaboratoireD</IdLocation>
<IndexLocation>^Pharma.LaboratoireI</IndexLocation>
<StreamLocation>^Pharma.LaboratoireS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
