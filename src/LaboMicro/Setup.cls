/// Installation de l'application microbiologie côté interopérabilité : rôle de workflow « Validation microbiologiste » et droits SQL de lecture des messages et des tâches.
/// <example>Do ##class(LaboMicro.Setup).Workflow()</example>
Class LaboMicro.Setup [ Abstract ]
{

/// Nom du rôle de workflow = nom de l'opération de la production (pyprod/labo_micro_names.py, WORKFLOW_VALIDATION).
Parameter ROLEWORKFLOW = "Validation microbiologiste";

ClassMethod Workflow() As %Status
{
	Set tSC=$$$OK
	Set tComptes=$LISTBUILD($LISTBUILD("labo.biologiste","Biologiste médical (démo)","Microbiologiste",1),$LISTBUILD("labo.admin","Administrateur LABO (démo)","Administrateur",5),$LISTBUILD("_SYSTEM","Administrateur (démo)","Administrateur",9))
	Try {
		If '##class(EnsLib.Workflow.RoleDefinition).%ExistsId(..#ROLEWORKFLOW) {
			Set tSC=##class(EnsLib.Workflow.RoleDefinition).CreateRole(..#ROLEWORKFLOW)
			If $$$ISERR(tSC) Throw ##class(%Exception.StatusException).CreateFromStatus(tSC)
		}
		For i=1:1:$LISTLENGTH(tComptes) {
			Set c=$LIST(tComptes,i),tNom=$LIST(c,1)
			If '##class(EnsLib.Workflow.UserDefinition).%ExistsId(tNom) {
				Set tSC=##class(EnsLib.Workflow.UserDefinition).CreateUser(tNom,$LIST(c,2))
				If $$$ISERR(tSC) Throw ##class(%Exception.StatusException).CreateFromStatus(tSC)
			}
			Set tSC=##class(EnsLib.Workflow.RoleDefinition).AddUserToRole(..#ROLEWORKFLOW,tNom,$LIST(c,4),$LIST(c,3))
			If $$$ISERR(tSC),$SYSTEM.Status.GetErrorText(tSC)'["not unique" Write "Rôle ",tNom,": ",$SYSTEM.Status.GetErrorText(tSC),!
			Set tSC=$$$OK
		}
		Write "Workflow : ",$LISTLENGTH(tComptes)," valideurs dans le rôle ",..#ROLEWORKFLOW,!
		// droits SQL : lecture des messages (trace), des tâches de workflow, des tables de la microbiologie ; écriture par les valideurs
		For tGrant="GRANT SELECT ON SCHEMA Ens TO LaboMicro","GRANT SELECT ON SCHEMA Ens TO LaboValidation","GRANT SELECT ON SCHEMA EnsLib_Workflow TO LaboMicro","GRANT SELECT ON SCHEMA EnsLib_Workflow TO LaboValidation",
			"GRANT SELECT ON SCHEMA Labo_Micro TO LaboMicro","GRANT SELECT,INSERT,UPDATE,DELETE ON SCHEMA Labo_Micro TO LaboValidation","GRANT SELECT ON SCHEMA Labo_Ref TO LaboValidation" {
			Set tRS=##class(%SQL.Statement).%ExecDirect(,tGrant)
			If tRS.%SQLCODE<0 Write tGrant,": ",tRS.%Message,!
		}
	} Catch ex {
		Set tSC=ex.AsStatus()
	}
	Quit tSC
}

}
