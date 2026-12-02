/// Mise à jour en temps réel des cubes Analytics : les triggers de <class>Meteo.Observation</class> et <class>Meteo.Temperature</class>
/// appellent ces méthodes à chaque INSERT / UPDATE / DELETE, ce qui met à jour le fait correspondant du cube (%ProcessFact / %DeleteFact, suivi d'une purge du cache des résultats pour les suppressions).
/// Une erreur du cube n'empêche jamais l'écriture de la donnée : elle est consignée dans ^TodoMeteo.CubeSyncError.
/// Pour un chargement massif, utiliser <code>INSERT %NOTRIGGER …</code> puis reconstruire le cube (scripts/build-cubes.sh).
Class Meteo.CubeSync
{

ClassMethod Process(pCube As %String, pId As %String)
{
	Try {
		Set tSC=##class(%DeepSee.Utils).%ProcessFact(pCube,pId)
		If $$$ISERR(tSC) Set ^TodoMeteo.CubeSyncError($ZDATETIME($NOW(),3,1,3),pCube,pId)=$SYSTEM.Status.GetErrorText(tSC)
	} Catch ex {
		Set ^TodoMeteo.CubeSyncError($ZDATETIME($NOW(),3,1,3),pCube,pId)=ex.DisplayString()
	}
}

ClassMethod Delete(pCube As %String, pId As %String)
{
	Try {
		Set tSC=##class(%DeepSee.Utils).%DeleteFact(pCube,pId)
		// %DeleteFact (contrairement à %ProcessFact) ne purge pas le cache des résultats : sans cela, les requêtes déjà
		// calculées continueraient d'afficher la valeur supprimée.
		If $$$ISOK(tSC) Set tSC=##class(%DeepSee.Utils).%DeleteObsoleteCache($ZCONVERT(pCube,"U"))
		If $$$ISERR(tSC) Set ^TodoMeteo.CubeSyncError($ZDATETIME($NOW(),3,1,3),pCube,pId)=$SYSTEM.Status.GetErrorText(tSC)
	} Catch ex {
		Set ^TodoMeteo.CubeSyncError($ZDATETIME($NOW(),3,1,3),pCube,pId)=ex.DisplayString()
	}
}

}
