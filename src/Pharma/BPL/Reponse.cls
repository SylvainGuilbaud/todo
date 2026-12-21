/// Résultat du processus BPL <class>Pharma.BPL.ValidationDeuxNiveaux</class>.
Class Pharma.BPL.Reponse Extends Ens.Response
{

/// Validée et enregistrée, ou refusée (avec le niveau qui a refusé).
Property Decision As %String(MAXLEN = 100);

/// Commande enregistrée (0 si refusée).
Property Commande As %Integer;

Property Valideur1 As %String(MAXLEN = 60);

Property Valideur2 As %String(MAXLEN = 60);

Storage Default
{
<Data name="ReponseDefaultData">
<Subscript>"Reponse"</Subscript>
<Value name="1">
<Value>Decision</Value>
</Value>
<Value name="2">
<Value>Commande</Value>
</Value>
<Value name="3">
<Value>Valideur1</Value>
</Value>
<Value name="4">
<Value>Valideur2</Value>
</Value>
</Data>
<DefaultData>ReponseDefaultData</DefaultData>
<Type>%Storage.Persistent</Type>
}

}
