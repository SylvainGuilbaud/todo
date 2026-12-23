/// Écritures de l'application microbiologie : le SEUL point d'entrée en écriture sur les cultures, antibiogrammes et alertes épidémiologiques (hors jeu de données initial).
/// Appelé par les opérations de la production <class>LaboMicroFlux.LaboMicroProduction</class> (pyprod). Entrées et sorties en JSON (texte).
/// <p>Circuit d'une culture (état dans ^Labo.Micro.Etat, session de trace dans ^Labo.Micro.Trace) :
/// ENSEMENCEE > EN_CULTURE > IDENTIFIEE > (si germe : ANTIBIOGRAMME, avec alerte de résistance à confirmer par un microbiologiste) > VALIDEE > RENDUE.
/// Les cultures du jeu de données initial n'ont pas d'état : elles sont réputées rendues.</p>
Class Labo.Micro.Service [ Abstract ]
{

/// Création d'une culture (réception d'un prélèvement). pJson : {"patient":"IPP","prescripteur":"identifiant","type":"URINE","session":n,"source":"SOINS","origineFlux":"SIMULATION"}.
/// Renvoie {"ok":1,"culture":id,"numero":"C00000001","type":"URINE"} ou {"ok":0,"erreur":"..."}.
ClassMethod CreerCulture(pJson As %String) As %String
{
	Set tRet={"ok":0}
	Try {
		Set p={}.%FromJSON(pJson)
		Set tPat=..IdPar("Labo_Ref.Patient","IPP",p.patient)
		If tPat="" Set tRet.erreur="Patient inconnu : "_p.patient Quit
		Set tMed=..IdPar("Labo_Ref.Medecin","Identifiant",p.prescripteur)
		If tMed="" Set tRet.erreur="Prescripteur inconnu : "_p.prescripteur Quit
		Set tType=$SELECT(p.type'="":$ZCONVERT(p.type,"U"),1:"URINE")
		If ",URINE,SANG,EXPECTORATION,PLAIE,LCR,SELLES,"'[(","_tType_",") Set tRet.erreur="Type de prélèvement inconnu : "_tType Quit
		If '$DATA(^Labo.Micro.Info("Culture")) {
			Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM Labo_Micro.Culture") Do tRS.%Next()
			Set ^Labo.Micro.Info("Culture")=tRS.%GetData(1)
		}
		Set c=##class(Labo.Micro.Culture).%New()
		Set tNum=$INCREMENT(^Labo.Micro.Info("Culture"))
		Set c.Numero="C"_$TRANSLATE($JUSTIFY(tNum,8)," ","0")
		Set c.EchantillonSIL="T"_$TRANSLATE($JUSTIFY($INCREMENT(^Labo.Micro.Info("Tube")),10)," ","0")
		Set c.Patient=##class(Labo.Ref.Patient).%OpenId(tPat),c.Prescripteur=##class(Labo.Ref.Medecin).%OpenId(tMed)
		Set c.Etablissement=c.Prescripteur.Etablissement,c.TypePrelevement=tType
		Set tH=$HOROLOG,c.DateEnsemencement=$ZDATETIME(tH,3),c.JourEnsemencement=+tH,c.Positive=0
		Set sc=c.%Save() If $$$ISERR(sc) Set tRet.erreur=$SYSTEM.Status.GetErrorText(sc) Quit
		Set tId=c.%Id()
		Set ^Labo.Micro.Etat(tId)="ENSEMENCEE",^Labo.Micro.Actif(tId)=""
		Set ^Labo.Micro.Trace(tId)=$LISTBUILD(+p.session,p.source,p.origineFlux,$ZDATETIME($HOROLOG,3))
		Do ##class(Labo.Common.Sim).Inc("MICRO","Cultures")
		Set tRet={"ok":1,"culture":(tId),"numero":(c.Numero),"type":(tType)}
	} Catch ex {
		Set tRet={"ok":0,"erreur":(ex.DisplayString())}
	}
	Quit tRet.%ToJSON()
}

/// Identification du germe d'une culture en cours. pJson : {"numero":"C...","germe":"Escherichia coli"|"" (culture négative),"automate":"..."}.
/// Renvoie {"ok":1,"culture":id,"numero":"..","positive":0|1,"germe":"..","famille":"..","delaiH":n}.
ClassMethod Identifier(pJson As %String) As %String
{
	Set tRet={"ok":0}
	Try {
		Set p={}.%FromJSON(pJson)
		Set tId=..IdPar("Labo_Micro.Culture","Numero",p.numero)
		If tId="" Set tRet.erreur="Culture inconnue : "_p.numero Quit
		If $GET(^Labo.Micro.Etat(tId))'="EN_CULTURE" Set tRet.erreur="Culture non attendue en identification (état "_$GET(^Labo.Micro.Etat(tId),"RENDUE")_")" Quit
		Set c=##class(Labo.Micro.Culture).%OpenId(tId)
		If p.germe="" {
			Set c.Positive=0,c.Germe="",c.FamilleGerme="",c.DelaiIdentificationH=24+$RANDOM(24)
		} Else {
			Set tFam=..FamilleDe(p.germe)
			Set c.Positive=1,c.Germe=p.germe,c.FamilleGerme=tFam
			Set c.DelaiIdentificationH=$CASE(tFam,"LEVURE":48,"BACILLE_NON_FERMENTANT":36,:20)+$RANDOM(20)
		}
		Set sc=c.%Save() If $$$ISERR(sc) Set tRet.erreur=$SYSTEM.Status.GetErrorText(sc) Quit
		Set ^Labo.Micro.Etat(tId)="IDENTIFIEE"
		Do ##class(Labo.Common.Sim).Inc("MICRO","Identifications")
		Set tRet={"ok":1,"culture":(tId),"numero":(c.Numero),"positive":(c.Positive+0),"germe":(c.Germe),"famille":(c.FamilleGerme),"delaiH":(c.DelaiIdentificationH+0)}
	} Catch ex {
		Set tRet={"ok":0,"erreur":(ex.DisplayString())}
	}
	Quit tRet.%ToJSON()
}

/// Antibiogramme d'une culture à germe identifié. pJson : {"numero":"C...","lignes":[{"antibiotique":"..","classe":"BETALACTAMINE","cmi":0.5,"interpretation":"S|I|R"},...]}.
/// Une résistance aux bêta-lactamines (ou aux carbapénèmes) déclenche une alerte épidémiologique, à confirmer par un microbiologiste (tâche de workflow).
/// Renvoie {"ok":1,"culture":id,"lignes":n,"alerte":id|0,"mecanisme":"..","niveau":"..","valide":0|1,"description":".."}.
ClassMethod AjouterAntibiogramme(pJson As %String) As %String
{
	Set tRet={"ok":0}
	Try {
		Set p={}.%FromJSON(pJson)
		Set tId=..IdPar("Labo_Micro.Culture","Numero",p.numero)
		If tId="" Set tRet.erreur="Culture inconnue : "_p.numero Quit
		If $GET(^Labo.Micro.Etat(tId))'="IDENTIFIEE" Set tRet.erreur="Culture non attendue en antibiogramme (état "_$GET(^Labo.Micro.Etat(tId),"RENDUE")_")" Quit
		Set c=##class(Labo.Micro.Culture).%OpenId(tId)
		If 'c.Positive||(c.FamilleGerme="LEVURE") Set tRet.erreur="Pas d'antibiogramme pour cette culture" Quit
		Set tN=0,tResiste=0,tIt=p.lignes.%GetIterator()
		While tIt.%GetNext(,.tL) {
			Set a=##class(Labo.Micro.Antibiogramme).%New()
			Set a.Culture=c,a.Antibiotique=tL.antibiotique,a.ClasseAntibiotique=$SELECT(tL.classe'="":tL.classe,1:"AUTRE")
			Set a.CMI=tL.cmi,a.Interpretation=tL.interpretation,a.Germe=c.Germe,a.JourEnsemencement=c.JourEnsemencement
			Set sc=a.%Save() If $$$ISERR(sc) Set tRet.erreur=$SYSTEM.Status.GetErrorText(sc) Quit
			Set tN=tN+1
			If tL.interpretation="R",(a.ClasseAntibiotique="BETALACTAMINE")||(a.ClasseAntibiotique="CARBAPENEME") Set tResiste=1
		}
		If tRet.%IsDefined("erreur") Quit
		If tN=0 Set tRet.erreur="Aucune ligne d'antibiogramme" Quit
		Set tAl=0,tMeca="",tNiv="",tValide=1
		If tResiste {
			Set tMeca=$CASE(c.Germe,"Staphylococcus aureus":"SARM","Enterococcus faecalis":"ERV","Escherichia coli":"BLSE","Klebsiella pneumoniae":$SELECT($RANDOM(100)<25:"EPC",1:"BLSE"),:"BLSE")
			Set tNiv=$SELECT(tMeca="EPC":"ALERTE",$RANDOM(100)<4:"EPIDEMIE",1:"INFO")
			Set al=##class(Labo.Micro.AlerteEpi).%New()
			Set al.Culture=c,al.DateAlerte=$ZDATETIME($HOROLOG,3),al.Mecanisme=tMeca,al.Etablissement=c.Etablissement,al.Niveau=tNiv,al.Traitee=0
			Set sc=al.%Save() If $$$ISERR(sc) Set tRet.erreur=$SYSTEM.Status.GetErrorText(sc) Quit
			Set tAl=al.%Id(),^Labo.Micro.AValider(tAl)=tId,tValide=0
		}
		Set ^Labo.Micro.Etat(tId)="ANTIBIOGRAMME"
		Do ##class(Labo.Common.Sim).Inc("MICRO","Antibiogrammes")
		Set tTxt=c.Germe_" : "_tN_" antibiotique(s)"_$SELECT(tResiste:", résistance "_tMeca_" (alerte "_tNiv_") à confirmer",1:", sensible")
		Set tRet={"ok":1,"culture":(tId),"numero":(c.Numero),"lignes":(tN),"alerte":(tAl),"mecanisme":(tMeca),"niveau":(tNiv),"valide":(tValide),"description":(tTxt)}
	} Catch ex {
		Set tRet={"ok":0,"erreur":(ex.DisplayString())}
	}
	Quit tRet.%ToJSON()
}

/// Décision du microbiologiste sur une alerte de résistance. pAction : Valider (alerte confirmée et traitée) | Refaire (antibiogramme à refaire) | Rejeter (fausse alerte).
ClassMethod DecisionAlerte(pAlerte As %Integer, pAction As %String, pUtilisateur As %String = "") As %String
{
	Set tRet={"ok":0}
	Try {
		Set al=##class(Labo.Micro.AlerteEpi).%OpenId(pAlerte)
		If '$ISOBJECT(al) Set tRet.erreur="Alerte inconnue" Quit
		Set tCulture=al.Culture.%Id()
		Kill ^Labo.Micro.AValider(pAlerte)
		If pAction="Valider" {
			Set al.Traitee=1
			Set sc=al.%Save()
		} ElseIf pAction="Refaire" {
			// l'antibiogramme est refait : lignes et alerte supprimées, la culture redevient « identifiée »
			Set tRS=##class(%SQL.Statement).%ExecDirect(,"DELETE FROM Labo_Micro.Antibiogramme WHERE Culture = ?",tCulture)
			Set sc=##class(Labo.Micro.AlerteEpi).%DeleteId(pAlerte)
			Set ^Labo.Micro.Etat(tCulture)="IDENTIFIEE"
		} Else {
			Set sc=##class(Labo.Micro.AlerteEpi).%DeleteId(pAlerte)
		}
		If $$$ISERR(sc) Set tRet.erreur=$SYSTEM.Status.GetErrorText(sc) Quit
		Do ##class(Labo.Common.Sim).Inc("MICRO","Validations")
		Set tRet={"ok":1,"alerte":(pAlerte),"decision":(pAction),"utilisateur":(pUtilisateur)}
	} Catch ex {
		Set tRet={"ok":0,"erreur":(ex.DisplayString())}
	}
	Quit tRet.%ToJSON()
}

/// Fait avancer une culture d'une étape (ENSEMENCEE > EN_CULTURE ; IDENTIFIEE sans antibiogramme ou ANTIBIOGRAMME confirmé > VALIDEE ; VALIDEE > RENDUE).
/// Renvoie {"ok":1,"culture":id,"numero":"..","de":"..","vers":"..","avance":0|1}.
ClassMethod AvancerCulture(pCulture As %Integer) As %String
{
	Set tRet={"ok":0}
	Try {
		Set c=##class(Labo.Micro.Culture).%OpenId(pCulture)
		If '$ISOBJECT(c) Set tRet.erreur="Culture inconnue" Quit
		Set tDe=$GET(^Labo.Micro.Etat(pCulture),"RENDUE"),tVers=""
		If tDe="ENSEMENCEE" {
			Set tVers="EN_CULTURE"
		} ElseIf tDe="IDENTIFIEE" {
			If 'c.Positive||(c.FamilleGerme="LEVURE") Set tVers="VALIDEE"
		} ElseIf tDe="ANTIBIOGRAMME" {
			If '..EnAttenteValidation(pCulture) Set tVers="VALIDEE"
		} ElseIf tDe="VALIDEE" {
			Set tVers="RENDUE"
		}
		If tVers="" Set tRet={"ok":1,"culture":(pCulture),"numero":(c.Numero),"de":(tDe),"vers":(tDe),"avance":0} Quit
		Set ^Labo.Micro.Etat(pCulture)=tVers
		If tVers="RENDUE" Kill ^Labo.Micro.Actif(pCulture)
		Do ##class(Labo.Common.Sim).Inc("MICRO","Statuts")
		Set tRet={"ok":1,"culture":(pCulture),"numero":(c.Numero),"de":(tDe),"vers":(tVers),"avance":1}
	} Catch ex {
		Set tRet={"ok":0,"erreur":(ex.DisplayString())}
	}
	Quit tRet.%ToJSON()
}

/// Cultures à faire avancer maintenant (au plus pMax), plus anciennes d'abord : [{"culture":id,"de":"..","session":n}].
ClassMethod CulturesAAvancer(pMax As %Integer = 3) As %String
{
	Set tArr=[],tN=0,tId=""
	For {
		Set tId=$ORDER(^Labo.Micro.Actif(tId)) Quit:tId=""
		Set tEt=$GET(^Labo.Micro.Etat(tId))
		If '$DATA(^Labo.Micro.Trace(tId)) Continue
		If tEt="IDENTIFIEE" {
			Set c=##class(Labo.Micro.Culture).%OpenId(tId)
			If $ISOBJECT(c),c.Positive,c.FamilleGerme'="LEVURE" Continue
		} ElseIf tEt="ANTIBIOGRAMME" {
			If ..EnAttenteValidation(tId) Continue
		} ElseIf (tEt'="ENSEMENCEE")&&(tEt'="VALIDEE") {
			Continue
		}
		Do tArr.%Push({"culture":(tId),"de":(tEt),"session":($LIST(^Labo.Micro.Trace(tId),1))})
		Set tN=tN+1 If tN>=pMax Quit
	}
	Quit tArr.%ToJSON()
}

/// Cultures en attente d'identification (pour le poste d'identification simulé) : [{"culture":id,"numero":"..","type":"URINE","session":n}].
ClassMethod CulturesAIdentifier(pMax As %Integer = 3) As %String
{
	Set tArr=[],tN=0,tId=""
	For {
		Set tId=$ORDER(^Labo.Micro.Actif(tId)) Quit:tId=""
		If $GET(^Labo.Micro.Etat(tId))'="EN_CULTURE"||'$DATA(^Labo.Micro.Trace(tId)) Continue
		Set c=##class(Labo.Micro.Culture).%OpenId(tId)
		Do tArr.%Push({"culture":(tId),"numero":(c.Numero),"type":(c.TypePrelevement),"session":($LIST(^Labo.Micro.Trace(tId),1))})
		Set tN=tN+1 If tN>=pMax Quit
	}
	Quit tArr.%ToJSON()
}

/// Cultures positives en attente d'antibiogramme (automate simulé) : [{"culture":id,"numero":"..","germe":"..","famille":"..","session":n}].
ClassMethod CulturesAAntibiogramme(pMax As %Integer = 3) As %String
{
	Set tArr=[],tN=0,tId=""
	For {
		Set tId=$ORDER(^Labo.Micro.Actif(tId)) Quit:tId=""
		If $GET(^Labo.Micro.Etat(tId))'="IDENTIFIEE"||'$DATA(^Labo.Micro.Trace(tId)) Continue
		Set c=##class(Labo.Micro.Culture).%OpenId(tId)
		If '$ISOBJECT(c)||'c.Positive||(c.FamilleGerme="LEVURE") Continue
		Do tArr.%Push({"culture":(tId),"numero":(c.Numero),"germe":(c.Germe),"famille":(c.FamilleGerme),"session":($LIST(^Labo.Micro.Trace(tId),1))})
		Set tN=tN+1 If tN>=pMax Quit
	}
	Quit tArr.%ToJSON()
}

/// 1 si une alerte de la culture attend la décision d'un microbiologiste.
ClassMethod EnAttenteValidation(pCulture As %Integer) As %Boolean
{
	Set tA="",tR=0
	For {
		Set tA=$ORDER(^Labo.Micro.AValider(tA)) Quit:tA=""
		If ^Labo.Micro.AValider(tA)=pCulture Set tR=1 Quit
	}
	Quit tR
}

/// Famille d'un germe (même nomenclature que le jeu de données initial).
ClassMethod FamilleDe(pGerme As %String) As %String
{
	Quit $CASE(pGerme,"Escherichia coli":"ENTEROBACTERIE","Klebsiella pneumoniae":"ENTEROBACTERIE","Proteus mirabilis":"ENTEROBACTERIE","Enterobacter cloacae":"ENTEROBACTERIE",
		"Staphylococcus aureus":"COCCI_GRAM_POSITIF","Streptococcus pneumoniae":"COCCI_GRAM_POSITIF","Enterococcus faecalis":"COCCI_GRAM_POSITIF",
		"Pseudomonas aeruginosa":"BACILLE_NON_FERMENTANT","Acinetobacter baumannii":"BACILLE_NON_FERMENTANT","Candida albicans":"LEVURE",:"AUTRE")
}

/// Identifiant d'une ligne par une clé métier (SQL paramétré ; table et colonne fixées par l'appelant).
ClassMethod IdPar(pTable As %String, pCol As %String, pValeur As %String) As %String [ Private ]
{
	If pValeur="" Quit ""
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 1 ID FROM "_pTable_" WHERE "_pCol_" = ?",pValeur)
	If tRS.%Next() Quit tRS.%GetData(1)
	Quit ""
}

}
