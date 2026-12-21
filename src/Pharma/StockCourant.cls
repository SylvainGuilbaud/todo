/// Stock courant par produit et entrepôt (instantané tenu à jour par les mouvements). Sert au simulateur de réapprovisionnement, au portail et aux alertes.
Class Pharma.StockCourant Extends %Persistent
{

Property Produit As Pharma.Produit [ Required ];

Property Entrepot As Pharma.Entrepot [ Required ];

Property Quantite As %Integer [ InitialExpression = 0 ];

/// Point de commande : en dessous, un réapprovisionnement est déclenché.
Property Seuil As %Integer;

/// Niveau cible après réapprovisionnement.
Property Cible As %Integer;

Index UK On (Produit, Entrepot) [ Unique ];

Index BasIdx On Quantite;

/// Enregistre un mouvement (quantité signée) et met le stock courant à jour. Retourne l'ID du mouvement.
ClassMethod Mouvement(pProduit As %Integer, pEntrepot As %Integer, pType As %String, pQte As %Integer, pDateHeure As %TimeStamp = "", pLot As %String = "", pPeremption As %Date = "", pSession As %Integer = 0) As %Integer
{
	If pQte=0 Quit ""
	If pDateHeure="" Set pDateHeure=$ZDATETIME($NOW(),3,1,3)
	Lock +^Pharma.StockCourantD(pProduit,pEntrepot):10
	Set tStock=..UKOpen(pProduit,pEntrepot)
	If '$IsObject(tStock) {
		Set tStock=..%New()
		Set tStock.Produit=##class(Pharma.Produit).%OpenId(pProduit)
		Set tStock.Entrepot=##class(Pharma.Entrepot).%OpenId(pEntrepot)
		Set tStock.Cible=500,tStock.Seuil=150
	}
	Set tStock.Quantite=tStock.Quantite+pQte
	Do tStock.%Save()
	Lock -^Pharma.StockCourantD(pProduit,pEntrepot)
	Set tM=##class(Pharma.MouvementStock).%New()
	Set tM.Produit=##class(Pharma.Produit).%OpenId(pProduit)
	Set tM.Entrepot=##class(Pharma.Entrepot).%OpenId(pEntrepot)
	Set tM.DateHeure=pDateHeure,tM.DateMvt=$ZDATEH($EXTRACT(pDateHeure,1,10),3)
	Set tM.Type=pType,tM.Quantite=pQte
	Set tM.QteEntree=$SELECT(pQte>0:pQte,1:0),tM.QteSortie=$SELECT(pQte<0:-pQte,1:0)
	Set tM.Valeur=pQte*tM.Produit.PrixFabricant
	Set tM.Lot=pLot,tM.Peremption=pPeremption,tM.Session=+pSession
	Do tM.%Save()
	Quit tM.%Id()
}

/// Quantité en stock d'un produit dans un entrepôt.
ClassMethod Disponible(pProduit As %Integer, pEntrepot As %Integer) As %Integer
{
	Set tStock=..UKOpen(pProduit,pEntrepot)
	Quit $SELECT($IsObject(tStock):tStock.Quantite,1:0)
}

Storage Default
{
<Data name="StockCourantDefaultData">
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
<Value>Quantite</Value>
</Value>
<Value name="5">
<Value>Seuil</Value>
</Value>
<Value name="6">
<Value>Cible</Value>
</Value>
</Data>
<DataLocation>^Pharma.StockCourantD</DataLocation>
<DefaultData>StockCourantDefaultData</DefaultData>
<IdLocation>^Pharma.StockCourantD</IdLocation>
<IndexLocation>^Pharma.StockCourantI</IndexLocation>
<StreamLocation>^Pharma.StockCourantS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
