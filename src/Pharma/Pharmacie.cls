/// Pharmacie d'officine cliente du distributeur (noms fictifs : jeu de démonstration).
Class Pharma.Pharmacie Extends %Persistent
{

Property Nom As %String(MAXLEN = 80) [ Required ];

Property Ville As %String(MAXLEN = 60);

Property Departement As %String(MAXLEN = 3);

Property Region As %String(MAXLEN = 60);

/// Groupement ou enseigne.
Property Groupement As %String(MAXLEN = 40);

/// Agence qui livre cette pharmacie.
Property Entrepot As Pharma.Entrepot;

/// Volume d'achat relatif (1 = pharmacie moyenne) : pilote le nombre de commandes simulées.
Property Poids As %Numeric(SCALE = 2) [ InitialExpression = 1 ];

/// Remise commerciale négociée, en pourcentage.
Property RemiseNegociee As %Numeric(SCALE = 1) [ InitialExpression = 0 ];

Storage Default
{
<Data name="PharmacieDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Nom</Value>
</Value>
<Value name="3">
<Value>Ville</Value>
</Value>
<Value name="4">
<Value>Departement</Value>
</Value>
<Value name="5">
<Value>Region</Value>
</Value>
<Value name="6">
<Value>Groupement</Value>
</Value>
<Value name="7">
<Value>Entrepot</Value>
</Value>
<Value name="8">
<Value>Poids</Value>
</Value>
<Value name="9">
<Value>RemiseNegociee</Value>
</Value>
</Data>
<DataLocation>^Pharma.PharmacieD</DataLocation>
<DefaultData>PharmacieDefaultData</DefaultData>
<IdLocation>^Pharma.PharmacieD</IdLocation>
<IndexLocation>^Pharma.PharmacieI</IndexLocation>
<StreamLocation>^Pharma.PharmacieS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
