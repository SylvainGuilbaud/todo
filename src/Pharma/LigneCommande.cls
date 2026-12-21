/// Ligne de commande : fait du cube PharmaVentes. La date est recopiée de la commande ; pharmacie, canal et statut sont lus par le cube à travers la référence Commande.
///
/// Stockage COLONNE (<code>STORAGEDEFAULT = "columnar"</code>) : table de faits volumineuse, en insertion seule (le statut vit sur <class>Pharma.Commande</class>),
/// lue surtout par agrégats (CA, quantités par produit, pharmacie, période) : une requête ne lit que les colonnes citées. Seul l'index sur la commande est conservé
/// (retrouver les lignes d'une commande) ; les index sur le produit et la date sont inutiles en colonne.
Class Pharma.LigneCommande Extends %Persistent [ Final ]
{

Parameter USEEXTENTSET = 1;

Parameter STORAGEDEFAULT = "columnar";

Property Commande As Pharma.Commande [ Required ];

Property Produit As Pharma.Produit [ Required ];

Property DateCommande As %Date [ Required ];

Property Quantite As %Integer [ Required ];

Property PrixUnitaire As %Numeric(SCALE = 2);

/// Remise en pourcentage.
Property Remise As %Numeric(SCALE = 1);

Property MontantHT As %Numeric(SCALE = 2);

Index CommandeIdx On Commande [ Type = bitmap ];

Trigger CubeInsert [ Event = INSERT, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Pharma.CubeSync).Process("PharmaVentes",{ID})
}

Trigger CubeUpdate [ Event = UPDATE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Pharma.CubeSync).Process("PharmaVentes",{ID})
}

Trigger CubeDelete [ Event = DELETE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Pharma.CubeSync).Delete("PharmaVentes",{ID})
}

Storage Default
{
<Data name="LigneCommandeDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Commande</Value>
</Value>
<Value name="3">
<Value>Produit</Value>
</Value>
<Value name="4">
<Value>DateCommande</Value>
</Value>
<Value name="5">
<Value>Quantite</Value>
</Value>
<Value name="6">
<Value>PrixUnitaire</Value>
</Value>
<Value name="7">
<Value>Remise</Value>
</Value>
<Value name="8">
<Value>MontantHT</Value>
</Value>
</Data>
<DataLocation>^Pharma.LigneCommandeD</DataLocation>
<DefaultData>LigneCommandeDefaultData</DefaultData>
<ExtentLocation>^lio5.DnFy</ExtentLocation>
<IdLocation>^Pharma.LigneCommandeD</IdLocation>
<Index name="$LigneCommande">
<Location>^lio5.DnFy.2</Location>
</Index>
<Index name="CommandeIdx">
<Location>^lio5.DnFy.3</Location>
</Index>
<Index name="IDKEY">
<Location>^lio5.DnFy.1</Location>
</Index>
<IndexLocation>^Pharma.LigneCommandeI</IndexLocation>
<StreamLocation>^Pharma.LigneCommandeS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
