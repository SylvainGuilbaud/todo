/// Opérations métier du distributeur, communes au générateur d'historique (<class>Pharma.Seed</class>) et au simulateur temps réel (<class>Pharma.Sim.Engine</class>) :
/// création d'une commande, avancement de son statut, réapprovisionnement des stocks bas.
Class Pharma.Service
{

/// Charge le catalogue en mémoire du process (^||Pharma.Prod) pour tirer des paniers sans requête.
ClassMethod ChargerCache()
{
	Kill ^||Pharma.Prod
	Set tN=0
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT ID, PrixFabricant, Froid, Laboratoire FROM Pharma.Produit ORDER BY ID")
	While tRS.%Next() {
		Set tN=tN+1,^||Pharma.Prod(tN)=$LISTBUILD(tRS.%GetData(1),tRS.%GetData(2),tRS.%GetData(3),tRS.%GetData(4))
	}
	Set ^||Pharma.Prod=tN
}

/// Canal d'une commande ; pProgres (0 à 1) fait monter la part du portail et du mobile.
ClassMethod TirerCanal(pProgres As %Numeric = 1) As %String
{
	Set r=$RANDOM(100)
	If r<10+(pProgres*35) Quit "Portail"
	If r<15+(pProgres*45) Quit "Mobile"
	If r<60+(pProgres*10) Quit "EDI"
	Quit "Téléphone"
}

/// Crée une commande avec son panier. pDateHeure au format $HOROLOG ("jour,secondes") ou "" pour maintenant.
/// pHistorique = 1 : commande déjà livrée, avec ses expéditions de stock (jeu d'historique). Sinon statut « Reçue » (le simulateur la fait avancer).
/// Retourne l'ID de la commande, ou "" si aucun produit n'était disponible.
ClassMethod CreerCommande(pPharmacie As %Integer, pDateHeure As %String = "", pCanal As %String = "", pHistorique As %Boolean = 0) As %Integer
{
	If '$DATA(^||Pharma.Prod) Do ..ChargerCache()
	Set tPh=##class(Pharma.Pharmacie).%OpenId(pPharmacie)
	Set tEntId=tPh.Entrepot.%Id()
	Set tNow=$SELECT(pDateHeure="":$ZDATETIME($NOW(),3,1,3),1:$ZDATETIME(pDateHeure,3))
	Set tDate=$ZDATEH($EXTRACT(tNow,1,10),3)
	Do ..TirerPanier(tPh,.tPanier)
	Quit ..Enregistrer(tPh,tNow,pCanal,pHistorique,.tPanier)
}

/// Tire un panier au hasard pour la pharmacie (3 à 12 lignes, produits tirés avec une popularité décroissante, quantités plafonnées au stock de son agence) :
/// pPanier(produit)=$LISTBUILD(quantité, prix fabricant).
ClassMethod TirerPanier(pPh As Pharma.Pharmacie, ByRef pPanier) [ Private ]
{
	If '$DATA(^||Pharma.Prod) Do ..ChargerCache()
	Set tEntId=pPh.Entrepot.%Id()
	Kill pPanier
	Set tNbLignes=3+$RANDOM(6)+$SELECT(pPh.Poids>1.5:$RANDOM(4),1:0),tNbMax=^||Pharma.Prod
	Kill pPanier
	For i=1:1:tNbLignes {
		Set tR=$RANDOM(1000)/1000,tIdx=1+((tNbMax*(tR*tR))\1)
		If tIdx>tNbMax Set tIdx=tNbMax
		Set p=^||Pharma.Prod(tIdx),tProd=$LIST(p,1)
		If $DATA(pPanier(tProd)) Continue
		Set tMax=$SELECT($LIST(p,2)>100:2,$LIST(p,3):6,1:20)
		Set tQte=1+$RANDOM(tMax)
		Set tDispo=##class(Pharma.StockCourant).Disponible(tProd,tEntId)
		If tDispo<=0 Continue
		If tQte>tDispo Set tQte=tDispo
		Set pPanier(tProd)=$LISTBUILD(tQte,$LIST(p,2))
	}
}

/// Panier aléatoire d'une pharmacie sous forme de tableau JSON <code>[{"produit","nom","quantite","prixUnitaire"},...]</code> : le service pyprod de commande
/// le met dans le message CommandeMsg, de sorte que le détail de la commande se lit dans la trace visuelle avant même son enregistrement.
ClassMethod ComposerPanier(pPharmacie As %Integer) As %DynamicArray
{
	Set tArr=[]
	Set tPh=##class(Pharma.Pharmacie).%OpenId(pPharmacie)
	If '$IsObject(tPh) Quit tArr
	Do ..TirerPanier(tPh,.tPanier)
	Set tProd=""
	For {
		Set tProd=$ORDER(tPanier(tProd))
		Quit:tProd=""
		Set tP=##class(Pharma.Produit).%OpenId(tProd)
		Do tArr.%Push({"produit":(+tProd),"nom":(tP.Nom),"quantite":($LIST(tPanier(tProd),1)),"prixUnitaire":(+$FNUMBER($LIST(tPanier(tProd),2)*1.08,"",2))})
	}
	Quit tArr
}

/// Crée une commande à partir d'un panier explicite (portail, mobile, EDI) : pLignes est un tableau JSON <code>[{"produit":ID,"quantite":N},...]</code>.
/// Les quantités sont plafonnées au stock de l'agence de la pharmacie ; les références en rupture sont ignorées.
/// Retourne l'ID de la commande, ou "" si aucune ligne n'a pu être servie.
ClassMethod CreerCommandeLignes(pPharmacie As %Integer, pCanal As %String, pLignes As %DynamicArray) As %Integer
{
	Set tPh=##class(Pharma.Pharmacie).%OpenId(pPharmacie)
	If '$IsObject(tPh) Quit ""
	Set tEntId=tPh.Entrepot.%Id()
	Kill tPanier
	Set tIter=pLignes.%GetIterator()
	While tIter.%GetNext(,.tLigne) {
		Set tProd=tLigne.produit,tQte=+tLigne.quantite
		Set tP=##class(Pharma.Produit).%OpenId(tProd)
		If '$IsObject(tP)||(tQte<=0) Continue
		Set tDispo=##class(Pharma.StockCourant).Disponible(tProd,tEntId)
		If tDispo<=0 Continue
		If tQte>tDispo Set tQte=tDispo
		Set tPanier(tProd)=$LISTBUILD(tQte,tP.PrixFabricant)
	}
	If '$DATA(tPanier) Quit ""
	Quit ..Enregistrer(tPh,$ZDATETIME($NOW(),3,1,3),pCanal,0,.tPanier)
}

/// Écrit la commande et ses lignes (panier : tPanier(produit)=$LISTBUILD(quantité, prix fabricant)). Les expéditions de stock sont enregistrées ici
/// seulement pour une commande d'historique ; sinon elles le sont à l'expédition (<method>Avancer</method>).
ClassMethod Enregistrer(pPh As Pharma.Pharmacie, pNow As %TimeStamp, pCanal As %String, pHistorique As %Boolean, ByRef pPanier) As %Integer [ Private ]
{
	Set tDate=$ZDATEH($EXTRACT(pNow,1,10),3),tEntId=pPh.Entrepot.%Id()
	Set tCmd=##class(Pharma.Commande).%New()
	Set tCmd.Pharmacie=pPh,tCmd.Entrepot=pPh.Entrepot,tCmd.DateHeure=pNow
	Set tCmd.Canal=$SELECT(pCanal'="":pCanal,1:..TirerCanal(1))
	Set tCmd.Statut=$SELECT(pHistorique:"Livrée",1:"Reçue"),tCmd.MajStatut=pNow
	Do tCmd.%Save()
	Set tProd=""
	For {
		Set tProd=$ORDER(pPanier(tProd))
		Quit:tProd=""
		Set tQte=$LIST(pPanier(tProd),1),tPrix=$LIST(pPanier(tProd),2)
		// prix distributeur = prix fabricant majoré de 8 % ; remise négociée + remise de volume
		Set tPU=$FNUMBER(tPrix*1.08,"",2),tRem=pPh.RemiseNegociee+$SELECT(tQte>=10:2,1:0)
		Set tL=##class(Pharma.LigneCommande).%New()
		Set tL.Commande=tCmd,tL.Produit=##class(Pharma.Produit).%OpenId(tProd),tL.DateCommande=tDate
		Set tL.Quantite=tQte,tL.PrixUnitaire=tPU,tL.Remise=tRem
		Set tL.MontantHT=$FNUMBER(tQte*tPU*(1-(tRem/100)),"",2)
		Do tL.%Save()
		If pHistorique Do ##class(Pharma.StockCourant).Mouvement(tProd,tEntId,"Expédition",-tQte,$ZDATETIME(tDate_",68400",3))
	}
	Quit tCmd.%Id()
}

/// Fait avancer une commande d'un statut : Reçue -> Préparée -> Expédiée (sortie de stock) -> Livrée.
ClassMethod Avancer(pCommande As %Integer) As %String
{
	Set tCmd=##class(Pharma.Commande).%OpenId(pCommande)
	If '$IsObject(tCmd) Quit ""
	Set tSuivant=$CASE(tCmd.Statut,"Reçue":"Préparée","Préparée":"Expédiée","Expédiée":"Livrée",:"")
	If tSuivant="" Quit tCmd.Statut
	If tSuivant="Expédiée" {
		Set tEnt=tCmd.Entrepot.%Id()
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT Produit, Quantite FROM Pharma.LigneCommande WHERE Commande = ?",pCommande)
		While tRS.%Next() {
			Set tQte=tRS.%GetData(2),tDispo=##class(Pharma.StockCourant).Disponible(tRS.%GetData(1),tEnt)
			If tQte>tDispo Set tQte=tDispo
			If tQte>0 Do ##class(Pharma.StockCourant).Mouvement(tRS.%GetData(1),tEnt,"Expédition",-tQte,"","","",+tCmd.Session)
		}
	}
	Set tCmd.Statut=tSuivant,tCmd.MajStatut=$ZDATETIME($NOW(),3,1,3)
	Do tCmd.%Save()
	Quit tSuivant
}

/// Stocks sous le seuil, du plus bas au moins bas : liste de $LISTBUILD(produit, entrepôt, quantité manquante pour atteindre la cible).
ClassMethod StocksBas(pMax As %Integer = 5) As %List
{
	Set tList=""
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP "_(+pMax)_" Produit, Entrepot, Cible-Quantite FROM Pharma.StockCourant WHERE Quantite < Seuil ORDER BY Quantite")
	While tRS.%Next() {
		Set tList=tList_$LISTBUILD($LISTBUILD(tRS.%GetData(1),tRS.%GetData(2),tRS.%GetData(3)))
	}
	Quit tList
}

/// Réception d'une livraison fournisseur (lot et péremption générés). pDateHeure au format $HOROLOG ou "" pour maintenant.
ClassMethod Receptionner(pProduit As %Integer, pEntrepot As %Integer, pQte As %Integer, pDateHeure As %String = "", pSession As %Integer = 0) As %Integer
{
	Set tNow=$SELECT(pDateHeure="":$ZDATETIME($NOW(),3,1,3),1:$ZDATETIME(pDateHeure,3))
	Set tDate=$ZDATEH($EXTRACT(tNow,1,10),3)
	Set tLot="L"_$TRANSLATE($EXTRACT(tNow,3,10),"-","")_$RANDOM(1000)
	Quit ##class(Pharma.StockCourant).Mouvement(pProduit,pEntrepot,"Réception",pQte,tNow,tLot,tDate+365+$RANDOM(730),+pSession)
}

/// Réceptionne (au plus pMax lignes) les références dont le stock est sous le seuil, pour revenir au niveau cible (génération de l'historique).
/// Retourne le nombre de réceptions.
ClassMethod Reappro(pMax As %Integer = 5, pDateHeure As %String = "") As %Integer
{
	Set tList=..StocksBas(pMax)
	For i=1:1:$LISTLENGTH(tList) {
		Set l=$LIST(tList,i)
		Do ..Receptionner($LIST(l,1),$LIST(l,2),$LIST(l,3),pDateHeure)
	}
	Quit $LISTLENGTH(tList)
}

}
