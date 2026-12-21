/// Installation des éléments de sécurité et de workflow de la démonstration PHARMA (idempotente, rejouée par le bootstrap).
/// <example>Do ##class(Pharma.Setup).Workflow()</example>
Class Pharma.Setup
{

/// Rôle de workflow des valideurs : nom de l'opération EnsLib.Workflow.Operation de la production (pyprod/pharma_names.py, WORKFLOW_VALIDATION).
Parameter ROLEWORKFLOW = "Validation commandes";

/// Second rôle de workflow, pour le processus BPL à deux niveaux (<class>Pharma.BPL.ValidationDeuxNiveaux</class>) : validation de la direction commerciale.
Parameter ROLEDIRECTION = "Direction commerciale";

/// Rôle de sécurité IRIS des professionnels qui valident (accès aux bases PHARMA et aux pages d'interopérabilité en lecture / exploitation).
Parameter ROLESECURITE = "PharmaValideur";

/// Ressources du rôle de sécurité : bases PHARMA, contenu des messages (%Ens_MessageContent : corps et traces dans Visual Trace / Message Viewer), analyses BI (%DeepSee_Portal, %DeepSee_Analyzer ; %DB_TODO_CODE:R et %DB_TODO_DATA:R en lecture : l'application web /MDX2JSON de DSW s'exécute dans le namespace TODO et ses classes sont mappées depuis TODO_CODE) et Embedded Python (les hôtes pyprod appelés par l'API s'exécutent dans le process de l'utilisateur).
Parameter RESSOURCES = "%DB_PHARMA_DATA:RW,%DB_PHARMA_CODE:RW,%Service_EmbeddedPython:U,%Ens_MessageContent:U,%DeepSee_Portal:U,%DeepSee_Analyzer:U,%Ens_BPL:R,%Ens_Code:R,%DB_TODO_CODE:R,%DB_TODO_DATA:R";

/// Mot de passe de démonstration commun à tous les comptes valideurs (à changer hors démo). Réappliqué à chaque exécution : un compte existant le retrouve.
Parameter MOTDEPASSE = "IRIS4Good/";

/// Crée l'application web de l'API REST (<code>/pharma/api</code>) si elle n'existe pas. Normalement créée par le CPF merge (iris-merge.cpf) :
/// ce rattrapage couvre une instance dont le CPF est antérieur.
ClassMethod Application() As %Status
{
	Set tSC=$$$OK,tNS=$NAMESPACE
	Try {
		ZNSPACE "%SYS"
		If '##class(Security.Applications).Exists("/pharma/api") {
			Kill tProps
			Set tProps("NameSpace")="PHARMA",tProps("DispatchClass")="Pharma.API.REST",tProps("AutheEnabled")=32,tProps("Enabled")=1,tProps("CookiePath")="/pharma/"
			Set tProps("Description")="API REST du distributeur pharmaceutique (portails)"
			Set tSC=##class(Security.Applications).Create("/pharma/api",.tProps)
			Write "/pharma/api : ",$SELECT(tSC:"créée",1:$SYSTEM.Status.GetErrorText(tSC)),!
		}
	} Catch ex {
		Set tSC=ex.AsStatus()
	}
	ZNSPACE tNS
	Quit tSC
}

/// Nom de la tâche planifiée de purge des messages d'interopérabilité de PHARMA.
Parameter PURGETASK = "Purge PHARMA";

/// Crée (ou remplace) la tâche quotidienne « Purge PHARMA » (<class>Ens.Util.Tasks.Purge</class>) : supprime, dans le namespace PHARMA, les messages
/// d'interopérabilité (en-têtes, corps, journaux, traces) de plus de pDays jours, à pHour h (heure du serveur). Idempotente.
ClassMethod PurgeTask(pDays As %Integer = 180, pHour As %Integer = 3) As %Status
{
	Set tSC=$$$OK,tNS=$NAMESPACE
	Try {
		ZNSPACE "%SYS"
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM %SYS.Task WHERE Name = ?",..#PURGETASK)
		While tRS.%Next() { Do ##class(%SYS.Task).%DeleteId(tRS.%Get("ID")) }
		Set tTask=##class(%SYS.Task).%New()
		Set tTask.Name=..#PURGETASK
		Set tTask.Description="Purge quotidienne des messages d'interopérabilité PHARMA de plus de "_pDays_" jours"
		Set tTask.NameSpace="PHARMA"
		Set tTask.TaskClass="Ens.Util.Tasks.Purge"
		// Settings : liste de paires (paramètre, valeur) de Ens.Util.Tasks.Purge
		Set tTask.Settings=$LISTBUILD("AdditionalNamespaceBitmapMaintenance",1,"BitMapPurgeMaxDuration",600,"BodiesToo",1,"KeepIntegrity",1,"NumberOfDaysToKeep",pDays,"TypesToPurge","all","UseSystemMessagesLog",1)
		Set tTask.TimePeriod=0,tTask.TimePeriodEvery=1,tTask.DailyFrequency=0
		Set tTask.DailyStartTime=pHour*3600
		Set tTask.StartDate=+$HOROLOG+($PIECE($HOROLOG,",",2)>=(pHour*3600))
		Set tTask.Priority=0
		Set tTask.RunAsUser="_SYSTEM"
		Set tSC=tTask.%Save()
	} Catch ex {
		Set tSC=ex.AsStatus()
	}
	ZNSPACE tNS
	Quit tSC
}

/// Crée le rôle de sécurité, les comptes IRIS des valideurs, puis les déclare utilisateurs de workflow du rôle « Validation commandes ».
/// Les comptes sont des utilisateurs IRIS ordinaires : ils s'authentifient sur l'API (/pharma/api) et sur le Management Portal.
ClassMethod Workflow() As %Status
{
	Set tSC=$$$OK
	// (compte, nom complet, titre dans le rôle de workflow, rang : 1 = le plus sollicité)
	Set tComptes=$LISTBUILD(
		$LISTBUILD("pharmacien.resp","Pharmacien responsable (démo)","Pharmacien responsable",1),
		$LISTBUILD("logistique.resp","Responsable logistique (démo)","Responsable logistique",2),
		$LISTBUILD("direction.co","Direction commerciale (démo)","Direction commerciale",3))
	Set tNS=$NAMESPACE
	Try {
		ZNSPACE "%SYS"
		If '##class(Security.Roles).Exists(..#ROLESECURITE) {
			Set tSC=##class(Security.Roles).Create(..#ROLESECURITE,"Valideurs de commandes de la démonstration PHARMA",..#RESSOURCES,"%EnsRole_Operator")
			If $$$ISERR(tSC) Throw ##class(%Exception.StatusException).CreateFromStatus(tSC)
			Write "Rôle ",..#ROLESECURITE," créé",!
		}
		// rôle déjà existant (installation antérieure) : mise à jour des ressources
		Kill tRole Set tRole("Resources")=..#RESSOURCES
		Set tSC=##class(Security.Roles).Modify(..#ROLESECURITE,.tRole)
		If $$$ISERR(tSC) Throw ##class(%Exception.StatusException).CreateFromStatus(tSC)
		For i=1:1:$LISTLENGTH(tComptes) {
			Set c=$LIST(tComptes,i),tNom=$LIST(c,1)
			If '##class(Security.Users).Exists(tNom) {
				Set tSC=##class(Security.Users).Create(tNom,..#ROLESECURITE,..#MOTDEPASSE,$LIST(c,2),"PHARMA","","",0,1,"Compte de démonstration PHARMA (workflow)")
				If $$$ISERR(tSC) Throw ##class(%Exception.StatusException).CreateFromStatus(tSC)
				Write "Utilisateur ",tNom," créé",!
			}
			Kill tProps Set tProps("Password")=..#MOTDEPASSE,tProps("PasswordNeverExpires")=1,tProps("ChangePassword")=0,tProps("Namespace")="PHARMA"
			Set tSC=##class(Security.Users).Modify(tNom,.tProps)
			If $$$ISERR(tSC) Throw ##class(%Exception.StatusException).CreateFromStatus(tSC)
		}
		ZNSPACE tNS
		// droits SQL du rôle de sécurité : les tables Pharma (lecture, écriture), les messages et les tâches de workflow (lecture)
		For tGrant="GRANT SELECT,INSERT,UPDATE,DELETE ON SCHEMA Pharma TO "_..#ROLESECURITE,"GRANT SELECT ON SCHEMA Ens TO "_..#ROLESECURITE,"GRANT SELECT ON SCHEMA EnsLib_Workflow TO "_..#ROLESECURITE,"GRANT SELECT ON SCHEMA Pharma_Cube_Ventes TO "_..#ROLESECURITE,"GRANT SELECT ON SCHEMA Pharma_Cube_Stocks TO "_..#ROLESECURITE {
			Set tRS=##class(%SQL.Statement).%ExecDirect(,tGrant)
			If tRS.%SQLCODE<0 Write tGrant,": ",tRS.%Message,!
		}
		// utilisateurs et rôle de workflow (définis par namespace)
		If '##class(EnsLib.Workflow.RoleDefinition).%ExistsId(..#ROLEWORKFLOW) {
			Set tSC=##class(EnsLib.Workflow.RoleDefinition).CreateRole(..#ROLEWORKFLOW)
			If $$$ISERR(tSC) Throw ##class(%Exception.StatusException).CreateFromStatus(tSC)
		}
		// _SYSTEM reste valideur (démo, tests de l'API)
		Set tTous=tComptes_$LISTBUILD($LISTBUILD("_SYSTEM","Administrateur (démo)","Administrateur",9))
		For i=1:1:$LISTLENGTH(tTous) {
			Set c=$LIST(tTous,i),tNom=$LIST(c,1)
			If '##class(EnsLib.Workflow.UserDefinition).%ExistsId(tNom) {
				Set tSC=##class(EnsLib.Workflow.UserDefinition).CreateUser(tNom,$LIST(c,2))
				If $$$ISERR(tSC) Throw ##class(%Exception.StatusException).CreateFromStatus(tSC)
			}
			Set tSC=##class(EnsLib.Workflow.RoleDefinition).AddUserToRole(..#ROLEWORKFLOW,tNom,$LIST(c,4),$LIST(c,3))
			// « déjà membre » n'est pas une erreur : le rejeu du bootstrap doit rester muet
			If $$$ISERR(tSC),$SYSTEM.Status.GetErrorText(tSC)'["not unique" Write "Rôle ",tNom,": ",$SYSTEM.Status.GetErrorText(tSC),!
			Set tSC=$$$OK
		}
		Write "Workflow : ",$LISTLENGTH(tTous)," valideurs dans le rôle ",..#ROLEWORKFLOW,!
		// rôle de la direction commerciale : le compte de direction et l'administrateur de démo
		If '##class(EnsLib.Workflow.RoleDefinition).%ExistsId(..#ROLEDIRECTION) {
			Set tSC=##class(EnsLib.Workflow.RoleDefinition).CreateRole(..#ROLEDIRECTION)
			If $$$ISERR(tSC) Throw ##class(%Exception.StatusException).CreateFromStatus(tSC)
		}
		For tNom="direction.co","_SYSTEM" {
			Set tSC=##class(EnsLib.Workflow.RoleDefinition).AddUserToRole(..#ROLEDIRECTION,tNom,$SELECT(tNom="_SYSTEM":9,1:1),"Direction commerciale")
			If $$$ISERR(tSC),$SYSTEM.Status.GetErrorText(tSC)'["not unique" Write "Rôle ",..#ROLEDIRECTION," ",tNom,": ",$SYSTEM.Status.GetErrorText(tSC),!
			Set tSC=$$$OK
		}
	} Catch ex {
		Set tSC=ex.AsStatus()
		If $NAMESPACE'=tNS ZNSPACE tNS
	}
	Quit tSC
}

}
