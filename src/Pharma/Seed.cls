/// Jeu de données synthétique du distributeur pharmaceutique (démonstration) : référentiels, puis historique de commandes et de stocks.
/// Tout est fictif (laboratoires, pharmacies, prix, volumes) ; seules les molécules et les codes ATC sont réels.
/// <example>Do ##class(Pharma.Seed).Run(24)    // 24 mois d'historique ; efface et recrée tout</example>
Class Pharma.Seed
{

/// Efface les données puis génère les référentiels et pMois mois d'historique. Les cubes sont construits à la fin.
ClassMethod Run(pMois As %Integer = 24, pBuildCubes As %Boolean = 1) As %Status
{
	Set tSC=$$$OK
	Try {
		Set tDebut=$ZHOROLOG
		Kill ^Pharma.Sim
		Set ^Pharma.Sim("NoSync")=1
		Do ..Clear()
		Do ..Referentiels()
		Do ..Historique(pMois)
		Kill ^Pharma.Sim("NoSync")
		If pBuildCubes {
			For tCube="PharmaVentes","PharmaStocks" {
				Set tSC=##class(%DeepSee.Utils).%BuildCube(tCube,1,0)
				If $$$ISERR(tSC) Quit
			}
		}
		Write "Jeu de données PHARMA généré en ",$FNUMBER($ZHOROLOG-tDebut,"",1)," s",!
	} Catch ex {
		Kill ^Pharma.Sim("NoSync")
		Set tSC=ex.AsStatus()
	}
	Quit tSC
}

ClassMethod Clear()
{
	For tClass="LigneCommande","Commande","MouvementStock","StockCourant","Produit","Pharmacie","Entrepot","Laboratoire" {
		Do $CLASSMETHOD("Pharma."_tClass,"%KillExtent")
	}
}

/// Laboratoires, entrepôts, pharmacies, catalogue et stock initial.
ClassMethod Referentiels()
{
	Set tNomsLabo=$LISTBUILD("Laboratoires Aubrac","Pharmavex","Bellecour Santé","Nordia Pharma","Helvène","Cordaris","Medinova","Solaris Healthcare","Genéval","Armorique Pharma","Vitalis Labo","Oriel Pharma")
	For i=1:1:$LISTLENGTH(tNomsLabo) {
		Set tL=##class(Pharma.Laboratoire).%New(),tL.Nom=$LIST(tNomsLabo,i)
		Set tL.Pays=$SELECT(i=5:"Suisse",i=3:"France",i=8:"Allemagne",1:"France")
		Do tL.%Save()
	}
	// Entrepôts (code, nom, région)
	Set tEnt=$LISTBUILD($LISTBUILD("LYO","Agence de Lyon","Auvergne-Rhône-Alpes"),$LISTBUILD("LIL","Agence de Lille","Hauts-de-France"),$LISTBUILD("BDX","Agence de Bordeaux","Nouvelle-Aquitaine"),$LISTBUILD("MRS","Agence de Marseille","Provence-Alpes-Côte d'Azur"),$LISTBUILD("EVR","Agence d'Évry","Île-de-France"),
		$LISTBUILD("ROU","Agence de Rouen","Normandie"),$LISTBUILD("NTE","Agence de Nantes","Pays de la Loire"),$LISTBUILD("STR","Agence de Strasbourg","Grand Est"),$LISTBUILD("TLS","Agence de Toulouse","Occitanie"),
		$LISTBUILD("NCE","Agence de Nice","Provence-Alpes-Côte d'Azur"),$LISTBUILD("RNS","Agence de Rennes","Bretagne"),$LISTBUILD("MPL","Agence de Montpellier","Occitanie"),
		$LISTBUILD("TRS","Agence de Tours","Centre-Val de Loire"),$LISTBUILD("DJN","Agence de Dijon","Bourgogne-Franche-Comté"),$LISTBUILD("AMN","Agence d'Amiens","Hauts-de-France"),$LISTBUILD("CFD","Agence de Clermont-Ferrand","Auvergne-Rhône-Alpes"),$LISTBUILD("RMS","Agence de Reims","Grand Est"),$LISTBUILD("AJA","Agence d'Ajaccio","Corse"))
	For i=1:1:$LISTLENGTH(tEnt) {
		Set e=$LIST(tEnt,i),tE=##class(Pharma.Entrepot).%New()
		Set tE.Code=$LIST(e,1),tE.Nom=$LIST(e,2),tE.Region=$LIST(e,3)
		Do tE.%Save()
	}
	Do ..Pharmacies()
	Do ..Catalogue()
	// Stock initial : cible et seuil par produit et entrepôt
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT p.ID, p.Froid, p.PrixFabricant, e.ID FROM Pharma.Produit p, Pharma.Entrepot e")
	While tRS.%Next() {
		Set tPopularite=1+$RANDOM(4)
		If tRS.%Get("PrixFabricant")>40 Set tPopularite=1
		Set tCible=(60+$RANDOM(120))*tPopularite*$SELECT(tRS.%Get("Froid"):1,1:3)
		Set tS=##class(Pharma.StockCourant).%New()
		Set tS.Produit=##class(Pharma.Produit).%OpenId(tRS.%GetData(1)),tS.Entrepot=##class(Pharma.Entrepot).%OpenId(tRS.%GetData(4))
		Set tS.Cible=tCible,tS.Seuil=tCible\3,tS.Quantite=0
		Do tS.%Save()
	}
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT Produit, Entrepot, Cible FROM Pharma.StockCourant")
	Set tDate=$ZDATETIME((+$HOROLOG-740)_",0",3)
	While tRS.%Next() {
		Do ##class(Pharma.StockCourant).Mouvement(tRS.%GetData(1),tRS.%GetData(2),"Inventaire",tRS.%GetData(3),tDate,"INV-INIT",+$HOROLOG-740+365)
	}
}

ClassMethod Pharmacies()
{
	// ville, département, région, entrepôt
	Set tVilles=$LISTBUILD(
		$LISTBUILD("Lyon","69","Auvergne-Rhône-Alpes","LYO"),$LISTBUILD("Grenoble","38","Auvergne-Rhône-Alpes","LYO"),$LISTBUILD("Saint-Étienne","42","Auvergne-Rhône-Alpes","LYO"),$LISTBUILD("Annecy","74","Auvergne-Rhône-Alpes","LYO"),
		$LISTBUILD("Lille","59","Hauts-de-France","LIL"),$LISTBUILD("Amiens","80","Hauts-de-France","AMN"),$LISTBUILD("Roubaix","59","Hauts-de-France","LIL"),$LISTBUILD("Arras","62","Hauts-de-France","LIL"),
		$LISTBUILD("Bordeaux","33","Nouvelle-Aquitaine","BDX"),$LISTBUILD("Limoges","87","Nouvelle-Aquitaine","BDX"),$LISTBUILD("Poitiers","86","Nouvelle-Aquitaine","BDX"),$LISTBUILD("Pau","64","Nouvelle-Aquitaine","BDX"),
		$LISTBUILD("Marseille","13","Provence-Alpes-Côte d'Azur","MRS"),$LISTBUILD("Nice","06","Provence-Alpes-Côte d'Azur","NCE"),$LISTBUILD("Toulon","83","Provence-Alpes-Côte d'Azur","MRS"),$LISTBUILD("Avignon","84","Provence-Alpes-Côte d'Azur","MRS"),
		$LISTBUILD("Paris","75","Île-de-France","EVR"),$LISTBUILD("Versailles","78","Île-de-France","EVR"),$LISTBUILD("Évry","91","Île-de-France","EVR"),$LISTBUILD("Créteil","94","Île-de-France","EVR"),
		$LISTBUILD("Toulouse","31","Occitanie","TLS"),$LISTBUILD("Montpellier","34","Occitanie","MPL"),$LISTBUILD("Nantes","44","Pays de la Loire","NTE"),$LISTBUILD("Strasbourg","67","Grand Est","STR"),
		$LISTBUILD("Rouen","76","Normandie","ROU"),$LISTBUILD("Caen","14","Normandie","ROU"),$LISTBUILD("Rennes","35","Bretagne","RNS"),$LISTBUILD("Brest","29","Bretagne","RNS"),
		$LISTBUILD("Tours","37","Centre-Val de Loire","TRS"),$LISTBUILD("Dijon","21","Bourgogne-Franche-Comté","DJN"),$LISTBUILD("Clermont-Ferrand","63","Auvergne-Rhône-Alpes","CFD"),$LISTBUILD("Reims","51","Grand Est","RMS"),$LISTBUILD("Ajaccio","2A","Corse","AJA"))
	Set tNoms=$LISTBUILD("Pharmacie du Centre","Pharmacie de la Gare","Pharmacie de la Mairie","Pharmacie des Halles","Grande Pharmacie","Pharmacie du Marché","Pharmacie de la Poste","Pharmacie Saint-Michel","Pharmacie de l'Église","Pharmacie des Écoles")
	Set tGroupements=$LISTBUILD("Indépendante","Officinalis","Pharmaciel","Santélia","Indépendante","Indépendante")
	Set tN=0
	For i=1:1:$LISTLENGTH(tVilles) {
		Set v=$LIST(tVilles,i)
		For j=1:1:2+$RANDOM(2) {
			Set tN=tN+1
			Set tP=##class(Pharma.Pharmacie).%New()
			Set tP.Nom=$LIST(tNoms,1+$RANDOM($LISTLENGTH(tNoms)))
			Set tP.Ville=$LIST(v,1),tP.Departement=$LIST(v,2),tP.Region=$LIST(v,3)
			Set tP.Groupement=$LIST(tGroupements,1+$RANDOM($LISTLENGTH(tGroupements)))
			Set tCode=$LIST(v,4)
			&sql(SELECT ID INTO :tEid FROM Pharma.Entrepot WHERE Code = :tCode)
			Set tP.Entrepot=##class(Pharma.Entrepot).%OpenId(tEid)
			Set tP.Poids=0.4+($RANDOM(18)/10),tP.RemiseNegociee=$RANDOM(8)
			Do tP.%Save()
		}
	}
}

/// Migration d'un jeu de données existant : ajoute les agences de Rouen, Nantes, Strasbourg, Toulouse, Nice, Rennes, Montpellier, Tours, Dijon, Amiens, Clermont-Ferrand, Reims et Ajaccio (idempotent).
/// Les pharmacies de Toulouse, Montpellier, Nantes, Strasbourg et Nice sont rattachées à leur agence (historique de commandes compris) ; des pharmacies sont créées à Rouen, Caen,
/// Rennes et Brest avec pMois mois d'historique. Les cubes sont reconstruits à la fin.
ClassMethod AjouterAgences(pMois As %Integer = 24) As %Status
{
	Set tSC=$$$OK
	Try {
		Set ^Pharma.Sim("NoSync")=1
		Set tEnt=$LISTBUILD($LISTBUILD("ROU","Agence de Rouen","Normandie"),$LISTBUILD("NTE","Agence de Nantes","Pays de la Loire"),$LISTBUILD("STR","Agence de Strasbourg","Grand Est"),$LISTBUILD("TLS","Agence de Toulouse","Occitanie"),
			$LISTBUILD("NCE","Agence de Nice","Provence-Alpes-Côte d'Azur"),$LISTBUILD("RNS","Agence de Rennes","Bretagne"),$LISTBUILD("MPL","Agence de Montpellier","Occitanie"),
		$LISTBUILD("TRS","Agence de Tours","Centre-Val de Loire"),$LISTBUILD("DJN","Agence de Dijon","Bourgogne-Franche-Comté"),$LISTBUILD("AMN","Agence d'Amiens","Hauts-de-France"),$LISTBUILD("CFD","Agence de Clermont-Ferrand","Auvergne-Rhône-Alpes"),$LISTBUILD("RMS","Agence de Reims","Grand Est"),$LISTBUILD("AJA","Agence d'Ajaccio","Corse"))
		Set tNouveaux=""
		For i=1:1:$LISTLENGTH(tEnt) {
			Set e=$LIST(tEnt,i),tCode=$LIST(e,1)
			If ##class(Pharma.Entrepot).CodeIdxExists(tCode) Continue
			Set tE=##class(Pharma.Entrepot).%New(),tE.Code=tCode,tE.Nom=$LIST(e,2),tE.Region=$LIST(e,3)
			Do tE.%Save()
			Set tNouveaux=tNouveaux_$LISTBUILD(tE.%Id())
			// stock initial (cible et seuil par produit), puis inventaire daté d'il y a 740 jours, comme les autres agences
			Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT ID, Froid, PrixFabricant FROM Pharma.Produit")
			While tRS.%Next() {
				Set tPop=1+$RANDOM(4) If tRS.%Get("PrixFabricant")>40 Set tPop=1
				Set tCible=(60+$RANDOM(120))*tPop*$SELECT(tRS.%Get("Froid"):1,1:3)
				Set tS=##class(Pharma.StockCourant).%New()
				Set tS.Produit=##class(Pharma.Produit).%OpenId(tRS.%GetData(1)),tS.Entrepot=tE
				Set tS.Cible=tCible,tS.Seuil=tCible\3,tS.Quantite=0
				Do tS.%Save()
				Do ##class(Pharma.StockCourant).Mouvement(tRS.%GetData(1),tE.%Id(),"Inventaire",tCible,$ZDATETIME((+$HOROLOG-740)_",0",3),"INV-INIT",+$HOROLOG-740+365)
			}
		}
		// pharmacies existantes rattachées à leur agence (la commande garde l'agence de sa pharmacie)
		Set tMap=$LISTBUILD($LISTBUILD("Toulouse","TLS"),$LISTBUILD("Montpellier","MPL"),$LISTBUILD("Nantes","NTE"),$LISTBUILD("Strasbourg","STR"),$LISTBUILD("Nice","NCE"),$LISTBUILD("Amiens","AMN"))
		For i=1:1:$LISTLENGTH(tMap) {
			Set tVille=$LIST($LIST(tMap,i),1),tCode=$LIST($LIST(tMap,i),2)
			&sql(SELECT ID INTO :tEid FROM Pharma.Entrepot WHERE Code = :tCode)
			&sql(UPDATE Pharma.Pharmacie SET Entrepot = :tEid WHERE Ville = :tVille)
			&sql(UPDATE Pharma.Commande SET Entrepot = :tEid WHERE Pharmacie IN (SELECT ID FROM Pharma.Pharmacie WHERE Ville = :tVille))
		}
		// nouvelles pharmacies : Normandie et Bretagne, avec leur historique
		Set tNoms=$LISTBUILD("Pharmacie du Centre","Pharmacie de la Gare","Pharmacie de la Mairie","Pharmacie des Halles","Grande Pharmacie","Pharmacie du Marché","Pharmacie de la Poste","Pharmacie Saint-Michel","Pharmacie de l'Église","Pharmacie des Écoles")
		Set tGroupements=$LISTBUILD("Indépendante","Officinalis","Pharmaciel","Santélia","Indépendante","Indépendante")
		Set tVilles=$LISTBUILD($LISTBUILD("Rouen","76","Normandie","ROU"),$LISTBUILD("Caen","14","Normandie","ROU"),$LISTBUILD("Rennes","35","Bretagne","RNS"),$LISTBUILD("Brest","29","Bretagne","RNS"),
			$LISTBUILD("Tours","37","Centre-Val de Loire","TRS"),$LISTBUILD("Blois","41","Centre-Val de Loire","TRS"),$LISTBUILD("Dijon","21","Bourgogne-Franche-Comté","DJN"),$LISTBUILD("Besançon","25","Bourgogne-Franche-Comté","DJN"),
			$LISTBUILD("Clermont-Ferrand","63","Auvergne-Rhône-Alpes","CFD"),$LISTBUILD("Reims","51","Grand Est","RMS"),$LISTBUILD("Châlons-en-Champagne","51","Grand Est","RMS"),$LISTBUILD("Ajaccio","2A","Corse","AJA"),$LISTBUILD("Bastia","2B","Corse","AJA"))
		Set tNouvPh=""
		For i=1:1:$LISTLENGTH(tVilles) {
			Set v=$LIST(tVilles,i),tVille=$LIST(v,1)
			&sql(SELECT COUNT(*) INTO :tNb FROM Pharma.Pharmacie WHERE Ville = :tVille)
			If tNb>0 Continue
			Set tCode=$LIST(v,4)
			&sql(SELECT ID INTO :tEid FROM Pharma.Entrepot WHERE Code = :tCode)
			For j=1:1:2+$RANDOM(2) {
				Set tP=##class(Pharma.Pharmacie).%New(),tP.Nom=$LIST(tNoms,1+$RANDOM($LISTLENGTH(tNoms)))
				Set tP.Ville=tVille,tP.Departement=$LIST(v,2),tP.Region=$LIST(v,3),tP.Groupement=$LIST(tGroupements,1+$RANDOM($LISTLENGTH(tGroupements)))
				Set tP.Entrepot=##class(Pharma.Entrepot).%OpenId(tEid),tP.Poids=0.4+($RANDOM(18)/10),tP.RemiseNegociee=$RANDOM(8)
				Do tP.%Save()
				Set tNouvPh=tNouvPh_$LISTBUILD(tP.%Id()_"^"_tP.Poids)
			}
		}
		If tNouvPh'="" {
			Do ##class(Pharma.Service).ChargerCache()
			Set tAujourdhui=+$HOROLOG
			For tJ=pMois*30:-1:1 {
				Set tDate=tAujourdhui-tJ
				If $ZDATE(tDate,10)=0 Continue
				For i=1:1:$LISTLENGTH(tNouvPh) {
					Set tPh=$LIST(tNouvPh,i),tAttendu=$PIECE(tPh,"^",2)*0.6,tNb=tAttendu\1+($RANDOM(1000)/1000<(tAttendu-(tAttendu\1)))
					For k=1:1:tNb {
						Do ##class(Pharma.Service).CreerCommande($PIECE(tPh,"^",1),tDate_","_(8*3600+$RANDOM(10*3600)),##class(Pharma.Service).TirerCanal(1-(tJ/(pMois*30))),1)
					}
				}
				Do ##class(Pharma.Service).Reappro(100000,tDate_",3600")
			}
		}
		Kill ^Pharma.Sim("NoSync")
		For tCube="PharmaVentes","PharmaStocks" {
			Set tSC=##class(%DeepSee.Utils).%BuildCube(tCube,1,0)
			If $$$ISERR(tSC) Quit
		}
		Write "Agences ajoutées, cubes reconstruits",!
	} Catch ex {
		Kill ^Pharma.Sim("NoSync")
		Set tSC=ex.AsStatus()
	}
	Quit tSC
}

/// Molécules réelles (code ATC) déclinées en dosages, princeps et génériques ; laboratoires et prix fictifs.
ClassMethod Catalogue()
{
	Set tATC1=$LISTBUILD("A","Voies digestives et métabolisme","B","Sang et organes hématopoïétiques","C","Système cardiovasculaire","D","Dermatologie","G","Système génito-urinaire","H","Hormones systémiques","J","Anti-infectieux","L","Antinéoplasiques et immunomodulateurs","M","Système musculo-squelettique","N","Système nerveux","R","Système respiratoire","S","Organes sensoriels")
	// DCI ; ATC ; forme ; dosages (séparés par /) ; prix de base ; froid
	Set tMol=$LISTBUILD(
		$LISTBUILD("Paracétamol","N02BE01","comprimé","500 mg/1 g",1.2,0),$LISTBUILD("Ibuprofène","M01AE01","comprimé","200 mg/400 mg",1.8,0),
		$LISTBUILD("Amoxicilline","J01CA04","gélule","500 mg/1 g",3.1,0),$LISTBUILD("Amoxicilline-acide clavulanique","J01CR02","comprimé","500 mg/1 g",4.5,0),
		$LISTBUILD("Azithromycine","J01FA10","comprimé","250 mg/500 mg",5.2,0),$LISTBUILD("Oméprazole","A02BC01","gélule","20 mg/40 mg",2.9,0),
		$LISTBUILD("Ésoméprazole","A02BC05","comprimé","20 mg/40 mg",3.4,0),$LISTBUILD("Pantoprazole","A02BC02","comprimé","20 mg/40 mg",3.0,0),
		$LISTBUILD("Metformine","A10BA02","comprimé","500 mg/850 mg",1.9,0),$LISTBUILD("Gliclazide","A10BB09","comprimé","30 mg/60 mg",2.2,0),
		$LISTBUILD("Insuline glargine","A10AE04","solution injectable en stylo","100 UI/mL/300 UI/mL",28,1),$LISTBUILD("Atorvastatine","C10AA05","comprimé","10 mg/20 mg/40 mg",2.6,0),
		$LISTBUILD("Rosuvastatine","C10AA07","comprimé","10 mg/20 mg",3.1,0),$LISTBUILD("Amlodipine","C08CA01","comprimé","5 mg/10 mg",1.7,0),
		$LISTBUILD("Ramipril","C09AA05","comprimé","5 mg/10 mg",2.0,0),$LISTBUILD("Losartan","C09CA01","comprimé","50 mg/100 mg",2.4,0),
		$LISTBUILD("Bisoprolol","C07AB07","comprimé","2,5 mg/5 mg/10 mg",1.6,0),$LISTBUILD("Furosémide","C03CA01","comprimé","40 mg",1.1,0),
		$LISTBUILD("Apixaban","B01AF02","comprimé","2,5 mg/5 mg",36,0),$LISTBUILD("Énoxaparine","B01AB05","solution injectable en seringue","4000 UI/6000 UI",15,1),
		$LISTBUILD("Lévothyroxine","H03AA01","comprimé","50 µg/100 µg",1.4,0),$LISTBUILD("Prednisone","H02AB07","comprimé","5 mg/20 mg",1.9,0),
		$LISTBUILD("Salbutamol","R03AC02","suspension pour inhalation","100 µg",2.5,0),$LISTBUILD("Budésonide-formotérol","R03AK07","poudre pour inhalation","160/4,5 µg/320/9 µg",22,0),
		$LISTBUILD("Cétirizine","R06AE07","comprimé","10 mg",1.3,0),$LISTBUILD("Montélukast","R03DC03","comprimé","5 mg/10 mg",4.2,0),
		$LISTBUILD("Sertraline","N06AB06","gélule","50 mg/100 mg",3.3,0),$LISTBUILD("Escitalopram","N06AB10","comprimé","10 mg/20 mg",3.0,0),
		$LISTBUILD("Alprazolam","N05BA12","comprimé","0,25 mg/0,5 mg",1.5,0),$LISTBUILD("Zolpidem","N05CF02","comprimé","10 mg",1.8,0),
		$LISTBUILD("Lévétiracétam","N03AX14","comprimé","500 mg/1 g",7.5,0),$LISTBUILD("Tramadol","N02AX02","comprimé","50 mg/100 mg",2.7,0),
		$LISTBUILD("Vaccin grippal","J07BB02","suspension injectable en seringue","dose unique",9.5,1),$LISTBUILD("Adalimumab","L04AB04","solution injectable en stylo","40 mg",380,1),
		$LISTBUILD("Diclofénac","M01AB05","gel","1 %/2 %",3.4,0),$LISTBUILD("Lopéramide","A07DA03","gélule","2 mg",1.4,0),
		$LISTBUILD("Hydrocortisone","D07AA02","crème","0,5 %/1 %",2.1,0),$LISTBUILD("Latanoprost","S01EE01","collyre","50 µg/mL",8.9,1),
		$LISTBUILD("Sildénafil","G04BE03","comprimé","50 mg/100 mg",6.8,0))
	Set tLabs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM Pharma.Laboratoire")
	Kill tLabIds Set tNbLab=0
	While tLabs.%Next() {
		Set tNbLab=tNbLab+1,tLabIds(tNbLab)=tLabs.%GetData(1)
	}
	Set tSeq=0
	For i=1:1:$LISTLENGTH(tMol) {
		Set m=$LIST(tMol,i)
		Set tAtc1=$EXTRACT($LIST(m,2)),tLib=""
		For k=1:2:$LISTLENGTH(tATC1) If $LIST(tATC1,k)=tAtc1 Set tLib=$LIST(tATC1,k+1)
		Set tDosages=$LISTFROMSTRING($LIST(m,4),"/")
		For d=1:1:$LISTLENGTH(tDosages) {
			// un princeps et deux génériques par dosage
			For v=0:1:2 {
				Set tSeq=tSeq+1
				Set tP=##class(Pharma.Produit).%New()
				Set tP.CIP13="34009"_$TRANSLATE($JUSTIFY(tSeq,8)," ","0")
				Set tP.DCI=$LIST(m,1),tP.ATC=$LIST(m,2),tP.ATC1Libelle=tLib,tP.Forme=$LIST(m,3)
				Set tP.Generique=(v>0),tP.Froid=$LIST(m,6)
				Set tP.Laboratoire=##class(Pharma.Laboratoire).%OpenId(tLabIds(1+$RANDOM(tNbLab)))
				Set tP.Nom=$LIST(m,1)_" "_$LIST(tDosages,d)_", "_$LIST(m,3)_$SELECT(v>0:" (générique)",1:"")
				Set tP.PrixFabricant=$FNUMBER($LIST(m,5)*(1+((d-1)*0.35))*$SELECT(v=0:1,1:0.55+($RANDOM(20)/100)),"",2)
				Set tP.Rembourse=$SELECT($LIST(m,1)["Vaccin":0,$LIST(m,1)="Sildénafil":0,1:1)
				Do tP.%Save()
			}
		}
	}
}

/// Historique jour par jour : commandes livrées, expéditions, et réceptions déclenchées quand le stock passe sous le seuil.
ClassMethod Historique(pMois As %Integer)
{
	Set tAujourdhui=+$HOROLOG
	Do ##class(Pharma.Service).ChargerCache()
	Set tN=0
	For tJ=pMois*30:-1:1 {
		Set tDate=tAujourdhui-tJ
		If $ZDATE(tDate,10)=0 Continue // dimanche : pas de commande
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT ID, Poids FROM Pharma.Pharmacie")
		While tRS.%Next() {
			// nombre de commandes du jour : 0,6 par unité de poids, avec tirage de la partie fractionnaire
			Set tAttendu=tRS.%Get("Poids")*0.6,tNb=tAttendu\1+($RANDOM(1000)/1000<(tAttendu-(tAttendu\1)))
			For k=1:1:tNb {
				Set tSec=8*3600+$RANDOM(10*3600)
				// le portail et le mobile gagnent des parts au fil des mois
				Set tCanal=##class(Pharma.Service).TirerCanal(1-(tJ/(pMois*30)))
				Do ##class(Pharma.Service).CreerCommande(tRS.%GetData(1),tDate_","_tSec,tCanal,1)
				Set tN=tN+1
			}
		}
		Do ##class(Pharma.Service).Reappro(100000,tDate_",3600")
		If tJ#60=0 Write "  ",$ZDATE(tDate,3)," : ",tN," commandes",!
	}
}

}
