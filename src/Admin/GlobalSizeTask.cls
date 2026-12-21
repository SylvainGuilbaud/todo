/// Tâche planifiée (tous les jours à midi) : mesure la taille <b>exacte</b> de toutes les globales des bases de données de un ou plusieurs namespaces
/// (toutes les bases auxquelles ils sont mappés, ou seulement celles listées dans <property>Databases</property>)
/// (<method>%GlobalEdit.GetGlobalSize</method> en mode non estimé, l'équivalent de <code>^%GSIZE</code> exact) et consigne un cliché
/// dans <class>Admin.GlobalSize</class> (toujours dans le namespace où la tâche est installée : une seule interface d'administration).
/// Les classes propriétaires sont lues dans le dictionnaire de chaque namespace mesuré, ce qui exige que le package Admin y soit mappé
/// (voir <method>MapPackage</method>). Dure ~2 min pour la base TODO_DATA. Installation : <method>Install</method>.
Class Admin.GlobalSizeTask Extends %SYS.Task.Definition
{

Parameter TaskName = "Admin - taille des globales";

/// Nombre de jours d'historique conservés.
Property KeepDays As %Integer [ InitialExpression = 30 ];

/// Répertoires des bases à mesurer, séparés par « ; ». Vide : toutes les bases mappées par les namespaces mesurés.
Property Databases As %String(MAXLEN = 2000);

/// Namespaces à mesurer, séparés par « ; ». Vide : le namespace de la tâche.
Property Namespaces As %String(MAXLEN = 500) [ InitialExpression = "TODO;PHARMA" ];

Method OnTask() As %Status
{
	Quit ##class(Admin.GlobalSizeTask).Measure(..KeepDays,..Databases,..Namespaces)
}

/// Mesure toutes les globales des bases des namespaces pNamespaces (« ; » ; vide : le courant) ou de pDatabases (répertoires séparés par « ; »), ajoute un cliché, purge l'historique.
ClassMethod Measure(pKeepDays As %Integer = 30, pDatabases As %String = "", pNamespaces As %String = "") As %Status
{
	Set tSC=$$$OK
	Try {
		Set tHome=$NAMESPACE
		For i=1:1:$Length(pDatabases,";") { Set tD=$ZSTRIP($Piece(pDatabases,";",i),"<>W") If tD'="" Set tWanted(tD)="" }
		If pNamespaces="" Set pNamespaces=tHome
		Set tRun=$ZDATETIME($HOROLOG,3)
		// 1. collecte dans chaque namespace (les classes propriétaires dépendent de son dictionnaire)
		Set tN=0
		For i=1:1:$Length(pNamespaces,";") {
			Set tNS=$ZSTRIP($Piece(pNamespaces,";",i),"<>W")
			If tNS="" Continue
			Set tSC=..Collect(tNS,.tWanted,.tRows,.tN) Quit:$$$ISERR(tSC)
		}
		If $$$ISERR(tSC) Quit
		If tN=0 Set tSC=$$$ERROR($$$GeneralError,"Aucune globale à mesurer dans les namespaces "_pNamespaces) Quit
		// 2. enregistrement dans le namespace de la tâche
		TSTART  // le cliché n'est visible qu'une fois complet
		For k=1:1:tN {
			Set tR=tRows(k)
			Set tRow=##class(Admin.GlobalSize).%New()
			Set tRow.RunAt=tRun,tRow.DatabaseDir=$List(tR,1),tRow.GlobalName=$List(tR,2),tRow.AllocatedMB=$List(tR,3),tRow.UsedMB=$List(tR,4)
			Set tRow.Family=$List(tR,5),tRow.Owner=$List(tR,6),tRow.Latest=1
			Set tSC=tRow.%Save() Quit:$$$ISERR(tSC)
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

/// Bases exclues de la mesure (noms de bases, séparés par « ; »).
Parameter EXCLUDED = "ENSLIB;IRISLIB";

/// Vrai si le répertoire de base pDir est celui d'une base exclue (dernier élément du chemin, sans tenir compte de la casse).
ClassMethod IsExcluded(pDir As %String) As %Boolean
{
	Set tName=$ZCONVERT($Piece($ZSTRIP(pDir,">","/"),"/",*),"U")
	Quit (";"_..#EXCLUDED_";")[(";"_tName_";")
}

/// Mesure, dans le namespace pNS, les globales de ses bases : pRows(n)=$ListBuild(base, globale, Mo alloués, Mo utilisés, famille, classe) ; pN = nombre de lignes.
/// Une même globale d'une même base n'est retenue qu'une fois, même si plusieurs namespaces y accèdent.
ClassMethod Collect(pNS As %String, ByRef pWanted, ByRef pRows, ByRef pN As %Integer) As %Status
{
	Set tSC=$$$OK
	Try {
		New $NAMESPACE
		Set $NAMESPACE=pNS
		Set tList=##class(%SQL.Statement).%ExecDirect(,"SELECT Name, Location FROM %SYS.GlobalQuery_NameSpaceList(?,'*',0,0,0)",pNS)
		Do ..LoadOwners(.tStore,.tExt)
		While tList.%Next() {
			Set tDir=tList.%GetData(2),tName=tList.%GetData(1)
			If tDir="" Continue
			If ..IsExcluded(tDir) Continue
			If $Data(pWanted),'$Data(pWanted(tDir)) Continue
			If $Data(pSeen(tDir,tName)) Continue
			Set pSeen(tDir,tName)=""
			Set tAlloc=0,tUsed=0
			Do ##class(%GlobalEdit).GetGlobalSize("^^"_tDir,tName,.tAlloc,.tUsed,0)
			Set tOwn=..OwnerOf(tName,.tStore,.tExt)
			Set pN=pN+1,pRows(pN)=$ListBuild(tDir,tName,tAlloc,tUsed,..FamilyOf(tName,tOwn),$Select(tOwn="":..#NOCLASS,1:tOwn))
		}
	} Catch ex { Set tSC=ex.AsStatus() }
	Quit tSC
}

/// Namespaces mesurés par défaut (valeur initiale de la propriété Namespaces).
ClassMethod NamespacesDefault() As %String [ CodeMode = expression ]
{
"TODO;PHARMA"
}

/// Mappe le package Admin (base de code pDB) dans le namespace pNS, pour que la tâche puisse y exécuter son code et lire le dictionnaire de classes.
ClassMethod MapPackage(pNS As %String, pDB As %String = "TODO_CODE") As %Status
{
	New $NAMESPACE
	Set $NAMESPACE="%SYS"
	If ##class(Config.MapPackages).Exists(pNS,"Admin") Quit $$$OK
	Set tProp("Database")=pDB
	Quit ##class(Config.MapPackages).Create(pNS,"Admin",.tProp)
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
	// la tâche lit le dictionnaire de chaque namespace mesuré (par défaut PHARMA en plus de celui-ci) : le package Admin doit y être mappé
	If $Piece(..NamespacesDefault(),";",2)'="" { Set tSC=..MapPackage($Piece(..NamespacesDefault(),";",2)) If $$$ISERR(tSC) Quit tSC }
	New $NAMESPACE
	Set $NAMESPACE="%SYS"
	Set tName=..#TaskName
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM %SYS.Task WHERE Name = ?",tName)
	While tRS.%Next() { Do ##class(%SYS.Task).%DeleteId(tRS.%Get("ID")) }
	Set tTask=##class(%SYS.Task).%New()
	Set tTask.Name=tName
	Set tTask.Description="Taille exacte des globales des bases des namespaces TODO et PHARMA (historique dans Admin.GlobalSize), tous les jours à "_pHour_"h"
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
