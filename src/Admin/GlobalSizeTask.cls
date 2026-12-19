/// Tâche planifiée (tous les jours à midi) : mesure la taille <b>exacte</b> de toutes les globales de la base de données du namespace
/// (<method>%GlobalEdit.GetGlobalSize</method> en mode non estimé, l'équivalent de <code>^%GSIZE</code> exact) et consigne un cliché
/// dans <class>Admin.GlobalSize</class>. Dure ~2 min pour la base TODO_DATA. Installation : <method>Install</method>.
Class Admin.GlobalSizeTask Extends %SYS.Task.Definition
{

Parameter TaskName = "Admin - taille des globales";

/// Nombre de jours d'historique conservés.
Property KeepDays As %Integer [ InitialExpression = 30 ];

Method OnTask() As %Status
{
	Quit ##class(Admin.GlobalSizeTask).Measure(..KeepDays)
}

/// Mesure toutes les globales de la base qui porte les données du namespace courant, ajoute un cliché, purge l'historique.
ClassMethod Measure(pKeepDays As %Integer = 30) As %Status
{
	Set tSC=$$$OK
	Try {
		Set tNS=$NAMESPACE
		// base de données du namespace : celle qui porte une globale applicative connue (^Meteo.StationD)
		Set tDir=""
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT Name, Location FROM %SYS.GlobalQuery_NameSpaceList(?,'Meteo.StationD',0,0,0)",tNS)
		If tRS.%Next() Set tDir=tRS.%GetData(2)
		If tDir="" Set tSC=$$$ERROR($$$GeneralError,"Base de données du namespace "_tNS_" introuvable") Quit
		Set tRun=$ZDATETIME($HOROLOG,3)
		Set tList=##class(%SQL.Statement).%ExecDirect(,"SELECT Name, Location FROM %SYS.GlobalQuery_NameSpaceList(?,'*',0,0,0)",tNS)
		Do ..LoadOwners(.tStore,.tExt)
		Set tN=0
		TSTART  // le cliché n'est visible qu'une fois complet
		While tList.%Next() {
			If tList.%GetData(2)'=tDir Continue
			Set tName=tList.%GetData(1)
			Do ##class(%GlobalEdit).GetGlobalSize("^^"_tDir,tName,.tAlloc,.tUsed,0)
			Set tRow=##class(Admin.GlobalSize).%New()
			Set tRow.RunAt=tRun,tRow.DatabaseDir=tDir,tRow.GlobalName=tName,tRow.UsedMB=tUsed,tRow.AllocatedMB=tAlloc
			Set tOwn=..OwnerOf(tName,.tStore,.tExt),tRow.Family=..FamilyOf(tName,tOwn),tRow.Owner=$Select(tOwn="":..#NOCLASS,1:tOwn),tRow.Latest=1
			Set tSC=tRow.%Save() Quit:$$$ISERR(tSC)
			Set tN=tN+1
		}
		If $$$ISERR(tSC) { TROLLBACK  Quit }
		TCOMMIT
		// un seul cliché par jour (le plus récent) : l'évolution du cube est par jour
		Set tDayStart=$ZDATE($HOROLOG,3)_" 00:00:00"
		&sql(DELETE FROM Admin.GlobalSize WHERE RunAt >= :tDayStart AND RunAt < :tRun)
		// ce cliché devient « le dernier » ; le cube AdminGlobalSize (s'il est construit) est synchronisé
		&sql(UPDATE Admin.GlobalSize SET Latest = 0 WHERE Latest = 1 AND RunAt <> :tRun)
		If ##class(%DeepSee.Utils).%CubeExists("AdminGlobalSize") Do ##class(%DeepSee.Utils).%SynchronizeCube("AdminGlobalSize")
		// purge de l'historique
		Set tLimit=$ZDATETIME($HOROLOG-pKeepDays,3)
		&sql(DELETE FROM Admin.GlobalSize WHERE RunAt < :tLimit)
	} Catch ex { Set tSC=ex.AsStatus() }
	Quit tSC
}

/// Libellé de la classe propriétaire d'une globale partagée par plusieurs classes (^DeepSee.Fact, ^Ens.BusinessProcessD...) : aucune classe n'en est propriétaire.
/// Propriétaire affiché pour une globale sans classe (stockée explicitement : un Owner NULL est éclaté en un membre par famille dans le cube).
Parameter NOCLASS = "Sans classe";

Parameter SHARED = "Partagée (plusieurs classes)";

/// Globales de stockage des classes compilées : pStore(globale)=première classe, pStore(globale,"n")=nombre de classes ; pExt(préfixe d'extent set « XXXX.YYYY »)=classe.
ClassMethod LoadOwners(Output pStore, Output pExt)
{
	Kill pStore,pExt,tSeen
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT parent, DataLocation, IndexLocation, StreamLocation FROM %Dictionary.CompiledStorage")
	While tRS.%Next() {
		For i=2:1:4 {
			Set tLoc=tRS.%GetData(i)
			Set tBase=$Piece($Piece(tLoc,"(",1),"^",2)
			Continue:tBase=""
			If '$Data(pStore(tBase)) Set pStore(tBase)=tRS.%GetData(1)
			If '$Data(tSeen(tBase,tRS.%GetData(1))) { Set tSeen(tBase,tRS.%GetData(1))=1,pStore(tBase,"n")=$Get(pStore(tBase,"n"))+1 }
			If ($Length(tBase,".")=3)&&($Length($Piece(tBase,".",1))=4)&&($Length($Piece(tBase,".",2))=4) {
				If '$Data(pExt($Piece(tBase,".",1,2))) Set pExt($Piece(tBase,".",1,2))=tRS.%GetData(1)
			}
		}
	}
}

/// Classe propriétaire d'une globale : plus longue globale de stockage qui en est le préfixe, sinon préfixe d'extent set.
ClassMethod OwnerOf(pGlobal As %String, ByRef pStore, ByRef pExt) As %String
{
	Set tBest="",tB=""
	For { Set tB=$Order(pStore(tB)) Quit:tB=""
		If (pGlobal=tB)||($Extract(pGlobal,1,$Length(tB)+1)=(tB_".")) { If $Length(tB)>$Length(tBest) Set tBest=tB }
	}
	If tBest'="" Quit $Select($Get(pStore(tBest,"n"))>1:..#SHARED,1:pStore(tBest))
	Set tPre=$Piece(pGlobal,".",1,2)
	If ($Length(pGlobal,".")>2)&&$Data(pExt(tPre)) Quit pExt(tPre)
	Quit ""
}

/// Classe de message d'interopérabilité : descend de Ens.Request / Ens.Response / Ens.MessageBody.
ClassMethod IsMessage(pClass As %String, ByRef pSeen) As %Boolean
{
	If pClass="" Quit 0
	If (pClass="Ens.Request")||(pClass="Ens.Response")||(pClass="Ens.MessageBody")||(pClass="Ens.Util.MessageBodyMethods") Quit 1
	If $Data(pSeen(pClass)) Quit 0
	Set pSeen(pClass)=1
	Set tObj=##class(%Dictionary.CompiledClass).%OpenId(pClass)
	If '$IsObject(tObj) Quit 0
	Set tSup=tObj.Super
	Set tFound=0
	For i=1:1:$Length(tSup,",") { If ..IsMessage($Piece(tSup,",",i),.pSeen) Set tFound=1 Quit }
	Quit tFound
}

/// Famille d'une globale (mêmes libellés que le notebook todo-globales-classes).
ClassMethod FamilyOf(pGlobal As %String, pOwner As %String) As %String
{
	Kill tSeen
	If (pOwner'="")&&..IsMessage(pOwner,.tSeen) Quit "Interopérabilité (Ens, messages de flux)"
	If ($Extract(pGlobal,1,3)="Ens")||($Extract(pOwner,1,3)="Ens")||($Extract(pOwner,1,6)="%Ens") Quit "Interopérabilité (Ens, messages de flux)"
	If ($Extract(pGlobal,1,7)="DeepSee")||(pGlobal["DeepSee")||(pOwner[".Cube.")||(pOwner["DeepSee") Quit "BI / cubes (DeepSee)"
	If pOwner'="" Quit "Application"
	Quit "Autres"
}

/// Recalcule Owner et Family de tous les clichés existants (sans nouvelle mesure), p. ex. après un changement des règles de rattachement.
ClassMethod Reclassify() As %Status
{
	Set tSC=$$$OK
	Try {
		Do ..LoadOwners(.tStore,.tExt)
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT ID, GlobalName FROM Admin.GlobalSize")
		While tRS.%Next() {
			Set tRow=##class(Admin.GlobalSize).%OpenId(tRS.%GetData(1))
			Set tOwn=..OwnerOf(tRS.%GetData(2),.tStore,.tExt),tRow.Family=..FamilyOf(tRS.%GetData(2),tOwn),tRow.Owner=$Select(tOwn="":..#NOCLASS,1:tOwn)
			Set tSC=tRow.%Save() Quit:$$$ISERR(tSC)
		}
		If $$$ISOK(tSC),##class(%DeepSee.Utils).%CubeExists("AdminGlobalSize") Do ##class(%DeepSee.Utils).%SynchronizeCube("AdminGlobalSize")
	} Catch ex { Set tSC=ex.AsStatus() }
	Quit tSC
}

/// Crée (ou remplace) la tâche : une fois par jour à pHour h (heure locale du serveur), dans le namespace courant.
ClassMethod Install(pHour As %Integer = 12) As %Status
{
	Set tNS=$NAMESPACE
	New $NAMESPACE
	Set $NAMESPACE="%SYS"
	Set tName=..#TaskName
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM %SYS.Task WHERE Name = ?",tName)
	While tRS.%Next() { Do ##class(%SYS.Task).%DeleteId(tRS.%Get("ID")) }
	Set tTask=##class(%SYS.Task).%New()
	Set tTask.Name=tName
	Set tTask.Description="Taille exacte des globales de la base TODO_DATA (historique dans Admin.GlobalSize), tous les jours à "_pHour_"h"
	Set tTask.NameSpace=tNS
	Set tTask.TaskClass="Admin.GlobalSizeTask"
	Set tTask.TimePeriod=0
	Set tTask.TimePeriodEvery=1
	Set tTask.DailyFrequency=0
	Set tTask.DailyStartTime=pHour*3600
	// la date + heure de départ doit être dans le futur : demain si l'heure du jour est déjà passée
	Set tTask.StartDate=+$HOROLOG+($PIECE($HOROLOG,",",2)>=(pHour*3600))
	Set tTask.RunAsUser="_SYSTEM"
	Quit tTask.%Save()
}

}
