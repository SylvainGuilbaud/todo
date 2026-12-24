/// API REST de l'application microbiologie, consommée par son interface : /labo-micro/api (namespace LABOMICRO).
/// Lectures : SQL sous l'identité de l'appelant (droits SQL). Écritures : jamais directes, toujours par le service d'entrée
/// <class>LaboMicroFlux.ApiBS</class> de la production (réponse 202 avec la session de la trace).
/// Contrat : XData Spec (OpenAPI 3), servi par GET /openapi.
Include Ensemble

Class LaboMicro.API.REST Extends %CSP.REST
{

Parameter CONTENTTYPE = "application/json";

Parameter CHARSET = "utf-8";

Parameter HandleCorsRequest = 1;

Parameter UseSession = 0;

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
  <Route Url="/" Method="GET" Call="Racine"/>
  <Route Url="/cultures" Method="GET" Call="Cultures"/>
  <Route Url="/cultures" Method="POST" Call="NouvelleCulture"/>
  <Route Url="/cultures/:numero" Method="GET" Call="Culture"/>
  <Route Url="/alertes" Method="GET" Call="Alertes"/>
  <Route Url="/validations" Method="GET" Call="Validations"/>
  <Route Url="/validations/:id" Method="GET" Call="Validation"/>
  <Route Url="/validations/:id" Method="POST" Call="Decider"/>
  <Route Url="/flux/messages" Method="POST" Call="MessageHL7"/>
  <Route Url="/flux/trace/:session" Method="GET" Call="Trace"/>
  <Route Url="/flux/messages-recents" Method="GET" Call="MessagesRecents"/>
  <Route Url="/simulation" Method="GET" Call="Simulation"/>
  <Route Url="/simulation" Method="POST" Call="PiloterSimulation"/>
  <Route Url="/supervision" Method="GET" Call="Supervision"/>
  <Route Url="/openapi" Method="GET" Call="OpenAPI"/>
</Routes>
}

/// Rôle de workflow des valideurs (liste SQL).
Parameter ROLES = "'Validation microbiologiste'";

XData Spec [ MimeType = application/json ]
{
{"openapi":"3.0.3","info":{"title":"LABO — Microbiologie","version":"1.0.0","description":"API de l'application microbiologie : cultures, antibiogrammes, alertes de résistance. Les écritures passent par la production LaboMicroFlux.LaboMicroProduction (Visual Trace)."},
 "servers":[{"url":"/labo-micro/api"}],
 "components":{"securitySchemes":{"basic":{"type":"http","scheme":"basic"}}},"security":[{"basic":[]}],
 "paths":{
  "/supervision":{"get":{"summary":"État de la production, volumes par état de culture, alertes en attente","responses":{"200":{"description":"État"}}}},
  "/cultures":{"get":{"summary":"Cultures récentes (?statut=EN_CULTURE&limite=50)","responses":{"200":{"description":"Liste"}}},
               "post":{"summary":"Soumet un prélèvement au flux (202)","requestBody":{"content":{"application/json":{"schema":{"type":"object","required":["patient","prescripteur"],"properties":{"patient":{"type":"string"},"prescripteur":{"type":"string"},"type":{"type":"string","enum":["URINE","SANG","EXPECTORATION","PLAIE","LCR","SELLES"]}}}}}},"responses":{"202":{"description":"Accepté"}}}},
  "/cultures/{numero}":{"get":{"summary":"Une culture et son antibiogramme","parameters":[{"name":"numero","in":"path","required":true,"schema":{"type":"string"}}],"responses":{"200":{"description":"Culture"}}}},
  "/alertes":{"get":{"summary":"Alertes épidémiologiques récentes (?traitee=true|false)","responses":{"200":{"description":"Liste"}}}},
  "/validations":{"get":{"summary":"Tâches de validation microbiologique (?terminee=true)","responses":{"200":{"description":"Liste"}}}},
  "/validations/{id}":{"get":{"summary":"Une tâche","parameters":[{"name":"id","in":"path","required":true,"schema":{"type":"integer"}}],"responses":{"200":{"description":"Tâche"}}},
                       "post":{"summary":"Décision : Valider, Refaire ou Rejeter","parameters":[{"name":"id","in":"path","required":true,"schema":{"type":"integer"}}],"requestBody":{"content":{"application/json":{"schema":{"type":"object","required":["action"],"properties":{"action":{"type":"string","enum":["Valider","Refaire","Rejeter"]},"commentaire":{"type":"string"}}}}}},"responses":{"202":{"description":"Accepté"}}}},
  "/flux/messages":{"post":{"summary":"Message HL7 v2 (OML^O21 ou ORU^R01) ; ACK renvoyé","requestBody":{"content":{"application/json":{"schema":{"type":"object","required":["message"],"properties":{"message":{"type":"string"}}}}}},"responses":{"202":{"description":"Accepté"}}}},
  "/flux/trace/{session}":{"get":{"summary":"Messages d'une session (Visual Trace)","parameters":[{"name":"session","in":"path","required":true,"schema":{"type":"integer"}}],"responses":{"200":{"description":"Messages"}}}},
  "/flux/messages-recents":{"get":{"summary":"Derniers messages entrants de la production","responses":{"200":{"description":"Messages"}}}},
  "/simulation":{"get":{"summary":"État de la simulation d'activité","responses":{"200":{"description":"État"}}},
                 "post":{"summary":"Démarre ou arrête la simulation, règle la charge","requestBody":{"content":{"application/json":{"schema":{"type":"object","properties":{"actif":{"type":"boolean"},"charge":{"type":"number"}}}}}},"responses":{"200":{"description":"État"}}}}
 }}
}

ClassMethod Racine() As %Status
{
	Set tObj={"api":"LABO — Microbiologie","version":"1.0.0","documentation":"/labo-micro/api/openapi","ressources":["supervision","cultures","alertes","validations","simulation","flux/messages-recents"]}
	Quit ..Reponse(tObj)
}

ClassMethod OpenAPI() As %Status
{
	Set tXData=##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME()_"||Spec")
	Set %response.ContentType="application/json"
	Do tXData.Data.OutputToDevice()
	Quit $$$OK
}

// ---------------------------------------------------------------- utilitaires

ClassMethod Param(pNom As %String, pDefaut As %String = "") As %String [ Private ]
{
	Quit $GET(%request.Data(pNom,1),pDefaut)
}

ClassMethod Limite() As %Integer [ Private ]
{
	Set tL=+..Param("limite",50) If tL<1 Set tL=50 If tL>500 Set tL=500
	Quit tL
}

ClassMethod Reponse(pObj As %DynamicAbstractObject, pStatut As %String = {..#HTTP200OK}) As %Status [ Private ]
{
	Set %response.Status=pStatut
	Write pObj.%ToJSON()
	Quit $$$OK
}

ClassMethod Erreur(pStatut As %String, pMessage As %String) As %Status [ Private ]
{
	Quit ..Reponse({"erreur":(pMessage)},pStatut)
}

/// Résultat d'une requête SQL en tableau JSON (colonnes nommées par leurs alias).
ClassMethod Lignes(pSQL As %String, pArgs...) As %DynamicArray [ Private ]
{
	Set tArr=[]
	Set tRS=##class(%SQL.Statement).%ExecDirect(,pSQL,pArgs...)
	If tRS.%SQLCODE<0 Throw ##class(%Exception.General).%New("SQL",tRS.%SQLCODE,,tRS.%Message)
	Set tMeta=tRS.%GetMetadata(),tN=tMeta.columns.Count()
	While tRS.%Next() {
		Set tO={}
		For i=1:1:tN Do tO.%Set(tMeta.columns.GetAt(i).colName,tRS.%GetData(i))
		Do tArr.%Push(tO)
	}
	Quit tArr
}

ClassMethod CorpsJSON() As %DynamicObject [ Private ]
{
	Try { Set tBody={}.%FromJSON(%request.Content) } Catch { Set tBody="" }
	Quit tBody
}

/// Appelle le service d'entrée de la production en synchrone depuis le process de la requête (hôte pyprod : nettoyage explicite, voir LaboSil.API.REST:AppelerFlux).
ClassMethod AppelerFlux(pDemande As %DynamicObject) As %Status [ Private ]
{
	Set tSC=##class(Ens.Director).CreateBusinessService("LaboMicroFlux.ApiBS",.tSvc)
	If $$$ISERR(tSC),$SYSTEM.Status.GetErrorText(tSC)["JobRegistryNotClean" {
		Kill $$$EnsJobStatus($$$SystemName,$JOB)
		Kill $$$EnsJobLocal("ConfigName")
		Set tSC=##class(Ens.Director).CreateBusinessService("LaboMicroFlux.ApiBS",.tSvc)
	}
	If $$$ISERR(tSC) Quit tSC
	Set tSC=tSvc.ProcessInput(pDemande.%ToJSON(),.tOut)
	Do tSvc.OnTearDown()
	Kill tSvc
	Quit tSC
}

/// Soumet une écriture au flux et fabrique la réponse 202 : {statut, session, trace, ...résultat du flux}.
ClassMethod Soumettre(pDemande As %DynamicObject) As %Status [ Private ]
{
	Set tCorr=$SYSTEM.Util.CreateGUID()
	Do pDemande.%Set("correlation",tCorr)
	Set tSC=..AppelerFlux(pDemande)
	If $$$ISERR(tSC) Return ..Erreur("503 Service Unavailable","Flux indisponible : "_$SYSTEM.Status.GetErrorText(tSC))
	Set tRes=$GET(^Labo.Micro.Api("Resultat",tCorr)) Kill ^Labo.Micro.Api("Resultat",tCorr)
	If tRes="" Return ..Erreur(..#HTTP500INTERNALSERVERERROR,"Le flux n'a pas répondu")
	Set tObj={}.%FromJSON(tRes)
	If 'tObj.ok Return ..Erreur("422 Unprocessable Entity",tObj.erreur)
	Set tObj.statut=$SELECT(tObj.%Get("a_valider"):"EN_VALIDATION",1:"ACCEPTE")
	Set tObj.application="MICRO"
	If tObj.session'="" Set tObj.trace="/csp/healthshare/labomicro/EnsPortal.VisualTrace.zen?SESSIONID="_tObj.session
	Quit ..Reponse(tObj,"202 Accepted")
}

// ---------------------------------------------------------------- cultures et alertes

/// GET /cultures?statut=&limite= : cultures récentes (statut = état dans le circuit ; RENDUE pour le jeu de données initial).
ClassMethod Cultures() As %Status
{
	Try {
		Set tStatut=..Param("statut"),tL=..Limite(),tIds=""
		If tStatut'="" {
			// état dans ^Labo.Micro.Etat : parcours des plus récentes d'abord
			Set tId="",tN=0
			For {
				Set tId=$ORDER(^Labo.Micro.Etat(tId),-1) Quit:tId=""
				If ^Labo.Micro.Etat(tId)=tStatut Set tIds=tIds_$LISTBUILD(tId),tN=tN+1 Quit:tN>=tL
			}
			If tIds="" Return ..Reponse([])
			Set tIn=$LISTTOSTRING(tIds,","),tSQL="SELECT c.ID AS id FROM Labo_Micro.Culture c WHERE c.ID IN ("_tIn_") ORDER BY c.ID DESC"
		} Else {
			Set tSQL="SELECT TOP "_tL_" c.ID AS id FROM Labo_Micro.Culture c ORDER BY c.ID DESC"
		}
		Set tArr=[],tRS=##class(%SQL.Statement).%ExecDirect(,tSQL)
		While tRS.%Next() { Do tArr.%Push(..CultureJSON(tRS.%Get("id"))) }
	} Catch ex {
		Return ..Erreur(..#HTTP500INTERNALSERVERERROR,ex.DisplayString())
	}
	Quit ..Reponse(tArr)
}

ClassMethod CultureJSON(pId As %Integer, pDetail As %Boolean = 0) As %DynamicObject [ Private ]
{
	Set c=##class(Labo.Micro.Culture).%OpenId(pId)
	Set tObj={"id":(pId),"numero":(c.Numero),"patient":(c.Patient.IPP),"nomPatient":(c.Patient.Nom),"prenomPatient":(c.Patient.Prenom),"prescripteur":(c.Prescripteur.Nom),"prenomPrescripteur":(c.Prescripteur.Prenom),"typePrelevement":(c.TypePrelevement),
		"date":(c.DateEnsemencement),"germe":(c.Germe),"famille":(c.FamilleGerme),"statut":($GET(^Labo.Micro.Etat(pId),"RENDUE"))}
	Do tObj.%Set("positive",c.Positive=1,"boolean")
	Set tSes=$LISTGET($GET(^Labo.Micro.Trace(pId)),1) If tSes'="" Set tObj.session=tSes,tObj.trace="/csp/healthshare/labomicro/EnsPortal.VisualTrace.zen?SESSIONID="_tSes
	If pDetail Set tObj.antibiogramme=..Lignes("SELECT Antibiotique AS antibiotique, ClasseAntibiotique AS classe, CMI AS cmi, Interpretation AS interpretation FROM Labo_Micro.Antibiogramme WHERE Culture = ? ORDER BY ID",pId)
	Quit tObj
}

/// GET /cultures/{numero} : une culture et son antibiogramme.
ClassMethod Culture(pNumero As %String) As %Status
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 1 ID FROM Labo_Micro.Culture WHERE Numero = ?",pNumero)
	If 'tRS.%Next() Return ..Erreur(..#HTTP404NOTFOUND,"Culture inconnue")
	Quit ..Reponse(..CultureJSON(tRS.%GetData(1),1))
}

ClassMethod NouvelleCulture() As %Status
{
	Set tB=..CorpsJSON()
	If tB="" Return ..Erreur(..#HTTP400BADREQUEST,"Corps JSON invalide")
	If tB.patient=""||(tB.prescripteur="") Return ..Erreur(..#HTTP400BADREQUEST,"patient et prescripteur sont obligatoires")
	Quit ..Soumettre({"action":"culture","patient":(tB.patient),"prescripteur":(tB.prescripteur),"type":(tB.type)})
}

/// GET /alertes?traitee=true|false&limite= : alertes épidémiologiques récentes.
ClassMethod Alertes() As %Status
{
	Try {
		Set tF=$CASE(..Param("traitee"),"true":"WHERE a.Traitee = 1","false":"WHERE a.Traitee = 0",:"")
		Set tArr=..Lignes("SELECT TOP "_..Limite()_" a.ID AS id, a.Culture->Numero AS culture, a.Culture->Germe AS germe, a.Mecanisme AS mecanisme, a.Niveau AS niveau, a.DateAlerte AS ""date"", a.Traitee AS traitee, a.Etablissement->Nom AS etablissement FROM Labo_Micro.AlerteEpi a "_tF_" ORDER BY a.ID DESC")
	} Catch ex {
		Return ..Erreur(..#HTTP500INTERNALSERVERERROR,ex.DisplayString())
	}
	Quit ..Reponse(tArr)
}

/// POST /flux/messages {"message":"MSH|..."} : message HL7 v2 (OML^O21 ou ORU^R01) soumis au flux.
ClassMethod MessageHL7() As %Status
{
	Set tB=..CorpsJSON()
	If tB="" Return ..Erreur(..#HTTP400BADREQUEST,"Corps JSON invalide")
	If tB.message="" Return ..Erreur(..#HTTP400BADREQUEST,"message obligatoire")
	Quit ..Soumettre({"action":"hl7","message":(tB.message)})
}

// ---------------------------------------------------------------- validations (workflow)

Parameter COLONNES = "t.ID, t.""%Subject"" AS Resume, t.""%Message"" AS Detail, t.""%Actions"" AS Actions, t.""%Action"" AS Decision, t.""%UserName"" AS Valideur, t.""%Priority"" AS Priorite, t.""%RoleName"" AS RoleWf, t.TaskStatus_IsComplete AS Terminee, t.TaskStatus_AssignedTo AS Assignee, t.TaskStatus_SessionId AS Session, t.TaskStatus_TimeCreated AS Creee";

/// GET /validations?terminee=true|false : tâches du microbiologiste authentifié (membre du rôle de workflow).
ClassMethod Validations() As %Status
{
	Set tTerm=(..Param("terminee")="true")
	Set tFiltre=$SELECT(tTerm:"t.TaskStatus_IsComplete = 1",1:"(t.TaskStatus_IsComplete = 0 OR t.TaskStatus_IsComplete IS NULL) AND (t.TaskStatus_AssignedTo IS NULL OR t.TaskStatus_AssignedTo = '' OR t.TaskStatus_AssignedTo = ?)")
	Set tSQL="SELECT TOP "_..Limite()_" "_..#COLONNES_" FROM EnsLib_Workflow.TaskResponse t WHERE t.""%RoleName"" IN ("_..#ROLES_") AND t.""%RoleName"" IN (SELECT RoleName FROM EnsLib_Workflow.RoleMembership WHERE UserName = ?) AND "_tFiltre_" ORDER BY t.ID "_$SELECT(tTerm:"DESC",1:"")
	Set tArr=[]
	If tTerm { Set tRS=##class(%SQL.Statement).%ExecDirect(,tSQL,$USERNAME) } Else { Set tRS=##class(%SQL.Statement).%ExecDirect(,tSQL,$USERNAME,$USERNAME) }
	If tRS.%SQLCODE<0 Return ..Erreur(..#HTTP500INTERNALSERVERERROR,tRS.%Message)
	While tRS.%Next() { Do tArr.%Push(..TacheJSON(tRS)) }
	Quit ..Reponse(tArr)
}

ClassMethod Validation(pId As %Integer) As %Status
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT "_..#COLONNES_" FROM EnsLib_Workflow.TaskResponse t WHERE t.ID = ? AND t.""%RoleName"" IN ("_..#ROLES_")",pId)
	If 'tRS.%Next() Return ..Erreur(..#HTTP404NOTFOUND,"Tâche inconnue")
	Quit ..Reponse(..TacheJSON(tRS))
}

ClassMethod TacheJSON(pRS As %SQL.StatementResult) As %DynamicObject [ Private ]
{
	Set tEtat=$SELECT(pRS.%Get("Terminee"):"Terminée",pRS.%Get("Assignee")'="":"Assignée",1:"Non assignée")
	Set tObj={"id":(pRS.%Get("ID")),"resume":(pRS.%Get("Resume")),"role":(pRS.%Get("RoleWf")),"etat":(tEtat),"valideur":(pRS.%Get("Valideur")),"decision":(pRS.%Get("Decision")),"priorite":(pRS.%Get("Priorite")),"creee":(pRS.%Get("Creee"))}
	Do tObj.%Set("terminee",pRS.%Get("Terminee")=1,"boolean")
	Set tObj.actions=[]
	For i=1:1:$LENGTH(pRS.%Get("Actions"),",") { If $PIECE(pRS.%Get("Actions"),",",i)'="" Do tObj.actions.%Push($PIECE(pRS.%Get("Actions"),",",i)) }
	Try { Set tObj.alerte={}.%FromJSON(pRS.%Get("Detail")) } Catch { Set tObj.alerte={"texte":(pRS.%Get("Detail"))} }
	Set tSession=pRS.%Get("Session")
	If tSession'="" Set tObj.session=tSession,tObj.trace="/csp/healthshare/labomicro/EnsPortal.VisualTrace.zen?SESSIONID="_tSession
	Quit tObj
}

/// POST /validations/{id} {"action":"Valider"|"Refaire"|"Rejeter","commentaire":".."} : décision ; ValidationBP reprend et AntibiogrammeStoreBO l'enregistre dans la même session.
ClassMethod Decider(pId As %Integer) As %Status
{
	Set tB=..CorpsJSON()
	If tB="" Return ..Erreur(..#HTTP400BADREQUEST,"Corps JSON invalide")
	Set tAction=tB.action
	If (tAction'="Valider")&&(tAction'="Refaire")&&(tAction'="Rejeter") Return ..Erreur(..#HTTP400BADREQUEST,"action : Valider, Refaire ou Rejeter")
	Set tTask=##class(EnsLib.Workflow.TaskResponse).%OpenId(pId)
	If '$ISOBJECT(tTask)||(..#ROLES'[("'"_tTask.%RoleName_"'")) Return ..Erreur(..#HTTP404NOTFOUND,"Tâche inconnue")
	If tTask.%TaskStatus.IsComplete Return ..Erreur("409 Conflict","Tâche déjà traitée")
	Set tUser=$USERNAME
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM EnsLib_Workflow.RoleMembership WHERE RoleName = ? AND UserName = ?",tTask.%RoleName,tUser)
	Do tRS.%Next()
	If 'tRS.%GetData(1) Return ..Erreur(..#HTTP403FORBIDDEN,"L'utilisateur "_tUser_" n'est pas valideur du rôle "_tTask.%RoleName)
	If tTask.%TaskStatus.AssignedTo'="",tTask.%TaskStatus.AssignedTo'=tUser Return ..Erreur("409 Conflict","Tâche déjà acceptée par "_tTask.%TaskStatus.AssignedTo)
	If tTask.%TaskStatus.AssignedTo="" {
		Set tSC=##class(EnsLib.Workflow.Engine).AssignTask(tTask,tUser)
		If $$$ISERR(tSC) Return ..Erreur(..#HTTP500INTERNALSERVERERROR,$SYSTEM.Status.GetErrorText(tSC))
		Set tTask=##class(EnsLib.Workflow.TaskResponse).%OpenId(pId)
	}
	If tB.commentaire'="" Do tTask.%FormValues.SetAt(tB.commentaire,"commentaire")
	Set tSC=##class(EnsLib.Workflow.Engine).CompleteTask(tTask,tAction)
	If $$$ISERR(tSC) Return ..Erreur(..#HTTP500INTERNALSERVERERROR,$SYSTEM.Status.GetErrorText(tSC))
	Quit ..Reponse({"statut":"ACCEPTE","id":(pId),"decision":(tAction),"valideur":(tUser),"application":"MICRO"},"202 Accepted")
}

// ---------------------------------------------------------------- flux, simulation, supervision

/// GET /flux/trace/{session} : messages de la session (équivalent du Visual Trace).
ClassMethod Trace(pSession As %Integer) As %Status
{
	Try {
		Set tArr=..Lignes("SELECT ID AS id, SessionId AS session, SourceConfigName AS source, TargetConfigName AS cible, MessageBodyClassName AS classe, Status AS statut, TimeCreated AS ""date"", Description AS resume FROM Ens.MessageHeader WHERE SessionId = ? ORDER BY ID",pSession)
	} Catch ex {
		Return ..Erreur(..#HTTP500INTERNALSERVERERROR,ex.DisplayString())
	}
	Quit ..Reponse(tArr)
}

/// GET /flux/messages-recents : derniers messages entrants de la production.
ClassMethod MessagesRecents() As %Status
{
	Try {
		Set tArr=..Lignes("SELECT TOP "_..Limite()_" ID AS id, SessionId AS session, SourceConfigName AS source, TargetConfigName AS cible, MessageBodyClassName AS classe, Status AS statut, TimeCreated AS ""date"", Description AS resume FROM Ens.MessageHeader WHERE MessageBodyClassName LIKE 'LaboMicroFlux.%' AND Type = 1 ORDER BY ID DESC")
	} Catch ex {
		Return ..Erreur(..#HTTP500INTERNALSERVERERROR,ex.DisplayString())
	}
	Quit ..Reponse(tArr)
}

ClassMethod Simulation() As %Status
{
	Quit ..Reponse(##class(Labo.Common.Sim).Etat())
}

ClassMethod PiloterSimulation() As %Status
{
	Set tB=..CorpsJSON()
	If tB="" Return ..Erreur(..#HTTP400BADREQUEST,"Corps JSON invalide")
	If tB.%IsDefined("actif") { If tB.actif { Do ##class(Labo.Common.Sim).Demarrer() } Else { Do ##class(Labo.Common.Sim).Arreter() } }
	If tB.%IsDefined("charge") Set ^Labo.Sim("Charge")=+tB.charge
	Quit ..Reponse(##class(Labo.Common.Sim).Etat())
}

/// GET /supervision : état de la production, cultures par état du circuit, alertes en attente, messages des dernières 24 h.
ClassMethod Supervision() As %Status
{
	Do ##class(Ens.Director).GetProductionStatus(.tProd,.tEtat)
	Set tLib=$CASE(tEtat,1:"En cours",2:"Arrêtée",3:"Suspendue",4:"À corriger",:"Inconnu")
	Set tObj={"production":(tProd),"etat":(tLib),"simulation":(##class(Labo.Common.Sim).Etat())}
	Try {
		Set tId="" Kill tCpt
		For { Set tId=$ORDER(^Labo.Micro.Etat(tId)) Quit:tId=""  Set tCpt(^Labo.Micro.Etat(tId))=$GET(tCpt(^Labo.Micro.Etat(tId)))+1 }
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM Labo_Micro.Culture") Do tRS.%Next() Set tTotal=tRS.%GetData(1)
		Set tNbFlux=0,tEt="",tArr=[]
		For { Set tEt=$ORDER(tCpt(tEt)) Quit:tEt=""  Do tArr.%Push({"statut":(tEt),"n":(tCpt(tEt))}) Set tNbFlux=tNbFlux+tCpt(tEt) }
		If tTotal>tNbFlux Do tArr.%Push({"statut":"RENDUE (jeu initial)","n":(tTotal-tNbFlux)})
		Set tObj.cultures=tArr
		Set tObj.alertesAValider=$ORDER(^Labo.Micro.AValider(""))'=""
		Set tN=0,tA="" For { Set tA=$ORDER(^Labo.Micro.AValider(tA)) Quit:tA=""  Set tN=tN+1 }
		Set tObj.alertesAValider=tN
		Set tObj.messages24h=..Lignes("SELECT TargetConfigName AS element, COUNT(*) AS n FROM Ens.MessageHeader WHERE TimeCreated > DATEADD('hh',-24,GETUTCDATE()) AND MessageBodyClassName LIKE 'LaboMicroFlux.%' GROUP BY TargetConfigName")
	} Catch ex { Set tObj.erreur=ex.DisplayString() }
	Quit ..Reponse(tObj)
}

}
