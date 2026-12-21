/// Mouvement de stock (réception, expédition, inventaire) : fait du cube PharmaStocks. Le stock net est la somme des quantités signées.
/// Écrire toujours par <method>Pharma.StockCourant.Mouvement</method>, qui tient aussi le stock courant à jour.
///
/// Stockage COLONNE (<code>STORAGEDEFAULT = "columnar"</code>) : journal en insertion seule, lu par agrégats (entrées, sorties, valeur par produit, entrepôt, période) ;
/// aucun index nécessaire.
Class Pharma.MouvementStock Extends %Persistent [ Final ]
{

Parameter USEEXTENTSET = 1;

Parameter STORAGEDEFAULT = "columnar";

Property Produit As Pharma.Produit [ Required ];

Property Entrepot As Pharma.Entrepot [ Required ];

Property DateHeure As %TimeStamp [ Required ];

Property DateMvt As %Date [ Required ];

Property Type As %String(VALUELIST = ",Réception,Expédition,Inventaire") [ Required ];

/// Quantité signée : positive en entrée, négative en sortie.
Property Quantite As %Integer [ Required ];

Property QteEntree As %Integer [ InitialExpression = 0 ];

Property QteSortie As %Integer [ InitialExpression = 0 ];

/// Valeur signée au prix fabricant, en euros.
Property Valeur As %Numeric(SCALE = 2);

Property Lot As %String(MAXLEN = 20);

Property Peremption As %Date;

/// Session de la trace visuelle (interopérabilité) à l'origine du mouvement : réception (message de réception) ou expédition (commande) ; 0 pour l'historique généré par Seed.
Property Session As %Integer;

Trigger CubeInsert [ Event = INSERT, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Pharma.CubeSync).Process("PharmaStocks",{ID})
}

Trigger CubeDelete [ Event = DELETE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Pharma.CubeSync).Delete("PharmaStocks",{ID})
}

Storage Default
{
<Data name="MouvementStockDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Produit</Value>
</Value>
<Value name="3">
<Value>Entrepot</Value>
</Value>
<Value name="4">
<Value>DateHeure</Value>
</Value>
<Value name="5">
<Value>DateMvt</Value>
</Value>
<Value name="6">
<Value>Type</Value>
</Value>
<Value name="7">
<Value>Quantite</Value>
</Value>
<Value name="8">
<Value>QteEntree</Value>
</Value>
<Value name="9">
<Value>QteSortie</Value>
</Value>
<Value name="10">
<Value>Valeur</Value>
</Value>
<Value name="11">
<Value>Lot</Value>
</Value>
<Value name="12">
<Value>Peremption</Value>
</Value>
<Value name="13">
<Value>Session</Value>
</Value>
</Data>
<DataLocation>^Pharma.MouvementStockD</DataLocation>
<DefaultData>MouvementStockDefaultData</DefaultData>
<ExtentLocation>^lio5.Cwoc</ExtentLocation>
<IdLocation>^Pharma.MouvementStockD</IdLocation>
<Index name="$MouvementStock">
<Location>^lio5.Cwoc.2</Location>
</Index>
<Index name="IDKEY">
<Location>^lio5.Cwoc.1</Location>
</Index>
<IndexLocation>^Pharma.MouvementStockI</IndexLocation>
<StreamLocation>^Pharma.MouvementStockS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
