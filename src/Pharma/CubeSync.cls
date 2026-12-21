/// Mise à jour en temps réel des cubes PharmaVentes et PharmaStocks (même principe que <class>Meteo.CubeSync</class>) : les triggers des classes de faits
/// appellent ces méthodes à chaque écriture. Une erreur du cube n'empêche jamais l'écriture : elle est consignée dans ^Pharma.CubeSyncError.
/// Pendant le chargement massif (<class>Pharma.Seed</class>), ^Pharma.Sim("NoSync")=1 désactive la synchronisation ; les cubes sont ensuite construits.
Class Pharma.CubeSync
{

ClassMethod Process(pCube As %String, pId As %String)
{
	If $GET(^Pharma.Sim("NoSync")) Quit
	Try {
		Set tSC=##class(%DeepSee.Utils).%ProcessFact(pCube,pId)
		If $$$ISERR(tSC) Set ^Pharma.CubeSyncError($ZDATETIME($NOW(),3,1,3),pCube,pId)=$SYSTEM.Status.GetErrorText(tSC)
		Do ..PurgeCache(pCube)
	} Catch ex {
		Set ^Pharma.CubeSyncError($ZDATETIME($NOW(),3,1,3),pCube,pId)=ex.DisplayString()
	}
}

/// Vide les caches de résultats, d'axes et de cellules du cube. Sans cela, %ProcessFact met bien les faits à jour mais les requêtes déjà exécutées
/// (surtout celles qui portent sur un membre relatif comme « NOW », ou sur un niveau dont un nouveau membre apparaît, comme une nouvelle heure) restent figées
/// sur leur ancien résultat : l'Analyzer et les tableaux de bord ne montreraient pas les commandes arrivées depuis.
/// Ce ne sont que des caches : ils se reconstruisent à la requête suivante (volume de la démonstration : un message toutes les 5 s au plus).
ClassMethod PurgeCache(pCube As %String)
{
	Set tCube=$ZCONVERT(pCube,"U")
	Kill ^DeepSee.Cache.Results(tCube),^DeepSee.Cache.Axis(tCube),^DeepSee.Cache.Cells(tCube)
}

ClassMethod Delete(pCube As %String, pId As %String)
{
	If $GET(^Pharma.Sim("NoSync")) Quit
	Try {
		Set tSC=##class(%DeepSee.Utils).%DeleteFact(pCube,pId)
		If $$$ISOK(tSC) Set tSC=##class(%DeepSee.Utils).%DeleteObsoleteCache($ZCONVERT(pCube,"U"))
		If $$$ISERR(tSC) Set ^Pharma.CubeSyncError($ZDATETIME($NOW(),3,1,3),pCube,pId)=$SYSTEM.Status.GetErrorText(tSC)
	} Catch ex {
		Set ^Pharma.CubeSyncError($ZDATETIME($NOW(),3,1,3),pCube,pId)=ex.DisplayString()
	}
}

/// Recalcule les faits de toutes les lignes d'une commande (changement de statut).
ClassMethod ProcessLignes(pCommande As %String)
{
	If $GET(^Pharma.Sim("NoSync")) Quit
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM Pharma.LigneCommande WHERE Commande = ?",pCommande)
	While tRS.%Next() {
		Do ..Process("PharmaVentes",tRS.%GetData(1))
	}
}

}
