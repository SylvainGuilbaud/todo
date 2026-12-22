/// Écritures de l'application SIL (biologie générale) : le SEUL point d'entrée en écriture sur les demandes, échantillons et résultats.
/// Appelé par les opérations de la production <class>LaboSilFlux.LaboSilProduction</class> (pyprod) : rien d'autre n'écrit dans ces tables en dehors du jeu de données initial.
/// Entrées et sorties en JSON (texte) pour traverser sans friction la frontière Python / ObjectScript.
/// <p>Circuit d'une demande : PRESCRITE > PRELEVEE > RECUE > EN_ANALYSE > (résultats des automates) > VALIDEE > RENDUE.
/// Un résultat critique (interprétation CB / CH) ou venant d'un sous-traitant attend la validation d'un biologiste (tâche de workflow).</p>
Class Labo.SIL.Service [ Abstract ]
{

/// Création d'une demande. pJson : {"patient":"IPP","prescripteur":"identifiant","laboratoire":code,"origine":"URGENCES","priorite":"URGENT","examens":["2345-7",...],"session":n,"source":"DPI"}.
/// Renvoie {"ok":1,"demande":id,"numero":"D00000001","examens":n} ou {"ok":0,"erreur":"..."}.
ClassMethod CreerDemande(pJson As %String) As %String
{
	Set tRet={"ok":0}
	Try {
		Set p={}.%FromJSON(pJson)
		Set tPat=..IdPar("Labo_Ref.Patient","IPP",p.patient)
		If tPat="" Set tRet.erreur="Patient inconnu : "_p.patient Quit
		Set tMed=..IdPar("Labo_Ref.Medecin","Identifiant",p.prescripteur)
		If tMed="" Set tRet.erreur="Prescripteur inconnu : "_p.prescripteur Quit
		Kill tX Set tN=0
		Set tIt=p.examens.%GetIterator()
		While tIt.%GetNext(,.tCode) {
			Set tId=..IdPar("Labo_Ref.Examen","Code",tCode)
			If tId="" Set tRet.erreur="Examen inconnu : "_tCode Quit
			If '$DATA(tX(tId)) Set tX(tId)=1,tN=tN+1
		}
		If tRet.%IsDefined("erreur") Quit
		If tN=0 Set tRet.erreur="Aucun examen" Quit
		Set dm=##class(Labo.SIL.Demande).%New()
		Set tNum=$INCREMENT(^Labo.SIL.Info("Demande"))
		Set dm.Numero="D"_$TRANSLATE($JUSTIFY(tNum,8)," ","0")
		Set dm.Patient=##class(Labo.Ref.Patient).%OpenId(tPat),dm.Prescripteur=##class(Labo.Ref.Medecin).%OpenId(tMed)
		Set dm.Etablissement=dm.Prescripteur.Etablissement
		Set tLab=$SELECT(p.laboratoire'="":..IdPar("Labo_Ref.Laboratoire","Code",p.laboratoire),1:"")
		If tLab="" { Set tR=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 1 ID FROM Labo_Ref.Laboratoire ORDER BY ID") Do tR.%Next() Set tLab=tR.%GetData(1) }
		Set dm.Laboratoire=##class(Labo.Ref.Laboratoire).%OpenId(tLab)
		Set tH=$HOROLOG,dm.DateDemande=$ZDATETIME(tH,3),dm.JourDemande=+tH
		Set dm.Origine=$SELECT(p.origine'="":p.origine,1:"CONSULTATION"),dm.Priorite=$SELECT(p.priorite'="":p.priorite,1:"ROUTINE")
		Set dm.Statut="PRESCRITE",dm.NbAnalyses=tN
		Set sc=dm.%Save() If $$$ISERR(sc) Set tRet.erreur=$SYSTEM.Status.GetErrorText(sc) Quit
		Set tD=dm.%Id() Set tId=""
		For { Set tId=$ORDER(tX(tId)) Quit:tId=""  Set ^Labo.SIL.Attente(tD,tId)="" }
		Set ^Labo.SIL.Trace(tD)=$LISTBUILD(+p.session,p.source,p.origineFlux,$ZDATETIME($HOROLOG,3))
		Do ##class(Labo.Common.Sim).Inc("SIL","Demandes")
		Set tRet={"ok":1,"demande":(tD),"numero":(dm.Numero),"examens":(tN),"priorite":(dm.Priorite)}
	} Catch ex {
		Set tRet={"ok":0,"erreur":(ex.DisplayString())}
	}
	Quit tRet.%ToJSON()
}

/// Résultat d'un examen attendu. pJson : {"demande":id|"numero":"D...", "examen":"code","valeur":n,"automate":"code","origine":"AUTOMATE|SOUS_TRAITANT"}.
/// Renvoie {"ok":1,"resultat":id,"interpretation":"N|B|H|CB|CH","critique":0|1,"valide":0|1,"demande":id,"numero":"...","examen":"libellé","valeur":v,"unite":"..."}.
ClassMethod AjouterResultat(pJson As %String) As %String
{
	Set tRet={"ok":0}
	Try {
		Set p={}.%FromJSON(pJson)
		Set tD=$SELECT(p.demande'="":p.demande,1:..IdPar("Labo_SIL.Demande","Numero",p.numero))
		If tD=""||'##class(Labo.SIL.Demande).%ExistsId(tD) Set tRet.erreur="Demande inconnue" Quit
		Set tX=..IdPar("Labo_Ref.Examen","Code",p.examen)
		If tX="" Set tRet.erreur="Examen inconnu : "_p.examen Quit
		If '$DATA(^Labo.SIL.Attente(tD,tX)) Set tRet.erreur="Examen non attendu pour cette demande" Quit
		Set dm=##class(Labo.SIL.Demande).%OpenId(tD),ex=##class(Labo.Ref.Examen).%OpenId(tX)
		Set lo=ex.ValeurMin,hi=ex.ValeurMax,w=hi-lo,val=+p.valeur
		Set tInt=$SELECT(w=0:"N",val<(lo-(w*0.4)):"CB",val<lo:"B",val>(hi+(w*0.4)):"CH",val>hi:"H",1:"N")
		Set tCrit=$SELECT(tInt="CB"||(tInt="CH"):1,1:0)
		Set tSousTrait=(p.origine="SOUS_TRAITANT")
		Set rx=##class(Labo.SIL.Resultat).%New()
		Set rx.Demande=dm,rx.Examen=ex,rx.Valeur=val,rx.Interpretation=tInt,rx.Discipline=ex.Discipline
		Set rx.Echantillon=##class(Labo.SIL.Echantillon).%OpenId(..EchantillonDe(tD,ex.Tube))
		If p.automate'="" { Set tA=..IdPar("Labo_SIL.Automate","Code",p.automate) If tA'="" Set rx.Automate=##class(Labo.SIL.Automate).%OpenId(tA) }
		Set tH=$HOROLOG,rx.DateResultat=$ZDATETIME(tH,3),rx.JourResultat=+tH
		// validation automatique si ni critique ni sous-traitant ; sinon tâche de validation biologique
		Set tValide=$SELECT(tCrit||tSousTrait:0,1:1)
		If tValide Set rx.Valide=1,rx.DateValidation=rx.DateResultat
		Set sc=rx.%Save() If $$$ISERR(sc) Set tRet.erreur=$SYSTEM.Status.GetErrorText(sc) Quit
		Kill ^Labo.SIL.Attente(tD,tX)
		If 'tValide Set ^Labo.SIL.AValider(rx.%Id())=""
		If dm.Statut'="EN_ANALYSE" Set dm.Statut="EN_ANALYSE" Do dm.%Save()
		Do ##class(Labo.Common.Sim).Inc("SIL","Resultats")
		Set tRet={"ok":1,"resultat":(rx.%Id()),"interpretation":(tInt),"critique":(tCrit),"valide":(tValide),"demande":(tD),"numero":(dm.Numero),"examen":(ex.Libelle),"code":(ex.Code),"valeur":(val),"unite":(ex.Unite),"min":(lo),"max":(hi),"sousTraitant":(tSousTrait)}
	} Catch ex2 {
		Set tRet={"ok":0,"erreur":(ex2.DisplayString())}
	}
	Quit tRet.%ToJSON()
}

/// Décision du biologiste sur un résultat en attente. pAction : Valider | Refaire | Rejeter.
ClassMethod DecisionResultat(pResultat As %Integer, pAction As %String, pUtilisateur As %String = "") As %String
{
	Set tRet={"ok":0}
	Try {
		Set rx=##class(Labo.SIL.Resultat).%OpenId(pResultat)
		If '$ISOBJECT(rx) Set tRet.erreur="Résultat inconnu" Quit
		Kill ^Labo.SIL.AValider(pResultat)
		If pAction="Valider" {
			Set rx.Valide=1,rx.DateValidation=$ZDATETIME($HOROLOG,3)
			Set tBio=..Biologiste() If tBio'="" Set rx.Biologiste=##class(Labo.Ref.Medecin).%OpenId(tBio)
			Set sc=rx.%Save()
		} ElseIf pAction="Refaire" {
			// l'examen redevient attendu : l'automate le repassera
			Set tD=rx.Demande.%Id(),tX=rx.Examen.%Id()
			Set sc=##class(Labo.SIL.Resultat).%DeleteId(pResultat)
			Set ^Labo.SIL.Attente(tD,tX)=""
		} Else {
			Set sc=##class(Labo.SIL.Resultat).%DeleteId(pResultat)
		}
		If $$$ISERR(sc) Set tRet.erreur=$SYSTEM.Status.GetErrorText(sc) Quit
		Do ##class(Labo.Common.Sim).Inc("SIL","Validations")
		Set tRet={"ok":1,"resultat":(pResultat),"decision":(pAction),"utilisateur":(pUtilisateur)}
	} Catch ex {
		Set tRet={"ok":0,"erreur":(ex.DisplayString())}
	}
	Quit tRet.%ToJSON()
}

/// Fait avancer une demande d'une étape. Renvoie {"ok":1,"demande":id,"numero":"..","de":"..","vers":"..","avance":0|1}.
ClassMethod AvancerDemande(pDemande As %Integer) As %String
{
	Set tRet={"ok":0}
	Try {
		Set dm=##class(Labo.SIL.Demande).%OpenId(pDemande)
		If '$ISOBJECT(dm) Set tRet.erreur="Demande inconnue" Quit
		Set tDe=dm.Statut,tVers=""
		If tDe="PRESCRITE" {
			Set tVers="PRELEVEE" Do ..CreerEchantillons(dm)
		} ElseIf tDe="PRELEVEE" {
			Set tVers="RECUE" Do ..ReceptionnerEchantillons(dm)
		} ElseIf tDe="RECUE" {
			Set tVers="EN_ANALYSE"
		} ElseIf tDe="EN_ANALYSE" {
			// tous les résultats reçus et validés ?
			If '$DATA(^Labo.SIL.Attente(pDemande)),..NbEnAttenteValidation(pDemande)=0 Set tVers="VALIDEE"
		} ElseIf tDe="VALIDEE" {
			Set tVers="RENDUE"
			Set tH=$HOROLOG,dm.DateRendu=$ZDATETIME(tH,3)
			Set t1=$ZDATETIMEH(dm.DateDemande,3),t2=$ZDATETIMEH(dm.DateRendu,3)
			Set dm.DelaiRenduMinutes=((($PIECE(t2,",",1)-$PIECE(t1,",",1))*86400)+($PIECE(t2,",",2)-$PIECE(t1,",",2)))\60
			If dm.DelaiRenduMinutes<0 Set dm.DelaiRenduMinutes=0
		}
		If tVers="" Set tRet={"ok":1,"demande":(pDemande),"numero":(dm.Numero),"de":(tDe),"vers":(tDe),"avance":0} Quit
		Set dm.Statut=tVers
		Set sc=dm.%Save() If $$$ISERR(sc) Set tRet.erreur=$SYSTEM.Status.GetErrorText(sc) Quit
		Do ##class(Labo.Common.Sim).Inc("SIL","Statuts")
		Set tRet={"ok":1,"demande":(pDemande),"numero":(dm.Numero),"de":(tDe),"vers":(tVers),"avance":1}
	} Catch ex {
		Set tRet={"ok":0,"erreur":(ex.DisplayString())}
	}
	Quit tRet.%ToJSON()
}

/// Demandes à faire avancer maintenant (au plus pMax), plus anciennes d'abord : [{"demande":id,"de":"..","session":n}].
/// Une demande EN_ANALYSE n'est proposée que lorsque tous ses résultats sont là et validés.
ClassMethod DemandesAAvancer(pMax As %Integer = 3) As %String
{
	Set tArr=[],tN=0
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 200 ID, Statut FROM Labo_SIL.Demande WHERE Statut IN ('PRESCRITE','PRELEVEE','RECUE','EN_ANALYSE','VALIDEE') ORDER BY ID")
	While tRS.%Next() {
		Set tId=tRS.%GetData(1),tSt=tRS.%GetData(2)
		If tSt="EN_ANALYSE",$DATA(^Labo.SIL.Attente(tId))||(..NbEnAttenteValidation(tId)>0) Continue
		If tSt="EN_ANALYSE",'$DATA(^Labo.SIL.Trace(tId)) Continue
		If '$DATA(^Labo.SIL.Trace(tId)) Continue
		Do tArr.%Push({"demande":(tId),"de":(tSt),"session":($LIST(^Labo.SIL.Trace(tId),1))})
		Set tN=tN+1 If tN>=pMax Quit
	}
	Quit tArr.%ToJSON()
}

/// Examens attendus sur des demandes EN_ANALYSE (pour les automates simulés) : [{"demande":id,"numero":"..","examen":"code","type":"HEMATO|BIOCHIMIE|IMMUNO|..."}].
ClassMethod ExamensAttendus(pType As %String, pMax As %Integer = 3) As %String
{
	Set tArr=[],tN=0,tD=""
	For {
		Set tD=$ORDER(^Labo.SIL.Attente(tD)) Quit:tD=""
		If '$DATA(^Labo.SIL.Trace(tD)) Continue
		Set dm=##class(Labo.SIL.Demande).%OpenId(tD)
		If '$ISOBJECT(dm)||(dm.Statut'="EN_ANALYSE") Continue
		Set tX=""
		For {
			Set tX=$ORDER(^Labo.SIL.Attente(tD,tX)) Quit:tX=""
			Set ex=##class(Labo.Ref.Examen).%OpenId(tX)
			If ..TypeAutomate(ex.Discipline)'=pType Continue
			Do tArr.%Push({"demande":(tD),"numero":(dm.Numero),"examen":(ex.Code),"libelle":(ex.Libelle),"min":(ex.ValeurMin),"max":(ex.ValeurMax),"unite":(ex.Unite),"session":($LIST(^Labo.SIL.Trace(tD),1))})
			Set tN=tN+1 If tN>=pMax Quit
		}
		If tN>=pMax Quit
	}
	Quit tArr.%ToJSON()
}

ClassMethod TypeAutomate(pDiscipline As %String) As %String
{
	Quit $CASE(pDiscipline,"HEMATOLOGIE":"HEMATO","COAGULATION":"COAGULATION","HORMONOLOGIE":"IMMUNO","IMMUNOLOGIE":"IMMUNO",:"BIOCHIMIE")
}

/// Disciplines traitées par le SIL (les autres relèvent de la microbiologie, de l'anatomopathologie ou de la génétique).
ClassMethod ExamensSIL() As %String
{
	Set tArr=[]
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT Code FROM Labo_Ref.Examen WHERE Discipline IN ('HEMATOLOGIE','BIOCHIMIE','HORMONOLOGIE','IMMUNOLOGIE','COAGULATION')")
	While tRS.%Next() { Do tArr.%Push(tRS.%GetData(1)) }
	Quit tArr.%ToJSON()
}

ClassMethod NbEnAttenteValidation(pDemande As %Integer) As %Integer [ Private ]
{
	Set tN=0,tR=""
	For {
		Set tR=$ORDER(^Labo.SIL.AValider(tR)) Quit:tR=""
		Set rx=##class(Labo.SIL.Resultat).%OpenId(tR)
		If $ISOBJECT(rx),rx.Demande.%Id()=pDemande Set tN=tN+1
	}
	Quit tN
}

ClassMethod CreerEchantillons(dm As Labo.SIL.Demande) [ Private ]
{
	Set tX="",tDej=""
	For {
		Set tX=$ORDER(^Labo.SIL.Attente(dm.%Id(),tX)) Quit:tX=""
		Set tTube=##class(Labo.Ref.Examen).%OpenId(tX).Tube
		If $DATA(tDej(tTube)) Continue
		Set tDej(tTube)=1
		Set es=##class(Labo.SIL.Echantillon).%New()
		Set es.Demande=dm,es.Tube=tTube,es.Barcode="T"_$TRANSLATE($JUSTIFY($INCREMENT(^Labo.SIL.Info("Tube")),10)," ","0")
		Set es.DatePrelevement=$ZDATETIME($HOROLOG,3)
		Do es.%Save()
	}
}

ClassMethod ReceptionnerEchantillons(dm As Labo.SIL.Demande) [ Private ]
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM Labo_SIL.Echantillon WHERE Demande = ? AND DateReception IS NULL",dm.%Id())
	While tRS.%Next() {
		Set es=##class(Labo.SIL.Echantillon).%OpenId(tRS.%GetData(1))
		Set es.DateReception=$ZDATETIME($HOROLOG,3),es.Conforme=1
		Set es.DelaiAcheminementMin=5+$RANDOM(40)
		Do es.%Save()
	}
}

ClassMethod EchantillonDe(pDemande As %Integer, pTube As %String) As %Integer [ Private ]
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 1 ID FROM Labo_SIL.Echantillon WHERE Demande = ? AND Tube = ?",pDemande,pTube)
	If tRS.%Next() Quit tRS.%GetData(1)
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 1 ID FROM Labo_SIL.Echantillon WHERE Demande = ?",pDemande)
	If tRS.%Next() Quit tRS.%GetData(1)
	Quit ""
}

ClassMethod Biologiste() As %Integer [ Private ]
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 1 ID FROM Labo_Ref.Medecin WHERE Specialite = 'Biologie médicale' ORDER BY ID")
	If tRS.%Next() Quit tRS.%GetData(1)
	Quit ""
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
