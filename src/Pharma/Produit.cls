/// Spécialité pharmaceutique du catalogue (noms de molécules réels, laboratoires et prix fictifs : jeu de démonstration).
Class Pharma.Produit Extends %Persistent
{

/// Code CIP13 (fictif).
Property CIP13 As %String(MAXLEN = 13) [ Required ];

/// Dénomination complète : molécule, dosage et forme.
Property Nom As %String(MAXLEN = 160) [ Required ];

/// Dénomination commune internationale.
Property DCI As %String(MAXLEN = 100);

/// Code ATC (niveau 5).
Property ATC As %String(MAXLEN = 7);

/// Libellé du groupe anatomique ATC (niveau 1).
Property ATC1Libelle As %String(MAXLEN = 60);

Property Forme As %String(MAXLEN = 40);

Property Laboratoire As Pharma.Laboratoire [ Required ];

/// Prix fabricant hors taxes, en euros.
Property PrixFabricant As %Numeric(SCALE = 2) [ Required ];

Property Generique As %Boolean [ InitialExpression = 0 ];

Property Rembourse As %Boolean [ InitialExpression = 1 ];

/// Produit à conserver au froid (chaîne du froid, 2-8 °C).
Property Froid As %Boolean [ InitialExpression = 0 ];

Index CIPIdx On CIP13 [ Unique ];

Index LabIdx On Laboratoire [ Type = bitmap ];

Storage Default
{
<Data name="ProduitDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>CIP13</Value>
</Value>
<Value name="3">
<Value>Nom</Value>
</Value>
<Value name="4">
<Value>DCI</Value>
</Value>
<Value name="5">
<Value>ATC</Value>
</Value>
<Value name="6">
<Value>ATC1Libelle</Value>
</Value>
<Value name="7">
<Value>Forme</Value>
</Value>
<Value name="8">
<Value>Laboratoire</Value>
</Value>
<Value name="9">
<Value>PrixFabricant</Value>
</Value>
<Value name="10">
<Value>Generique</Value>
</Value>
<Value name="11">
<Value>Rembourse</Value>
</Value>
<Value name="12">
<Value>Froid</Value>
</Value>
</Data>
<DataLocation>^Pharma.ProduitD</DataLocation>
<DefaultData>ProduitDefaultData</DefaultData>
<IdLocation>^Pharma.ProduitD</IdLocation>
<IndexLocation>^Pharma.ProduitI</IndexLocation>
<StreamLocation>^Pharma.ProduitS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
