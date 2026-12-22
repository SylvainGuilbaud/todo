/// Jeu de données synthétique de l'application de biologie générale : automates, demandes d'analyses sur 12 mois, échantillons, résultats avec interprétation,
/// validation biologique et contrôles qualité. Reproductible ; à exécuter après Labo.Ref.Seed:Run.
Class Labo.SIL.Seed Extends %RegisteredObject [ Abstract ]
{

/// pJours : profondeur d'historique ; pParJour : nombre moyen de demandes par jour.
ClassMethod Run(pJours As %Integer = 365, pParJour As %Integer = 25) As %Status
{
	Set sc=$$$OK
	Try {
		$$$ThrowOnError(##class(Labo.Common.Util).ViderPackage("Labo.SIL"))
		Set U="Labo.Common.Util"
		Do $CLASSMETHOD(U,"Init",2)
		Set np=^Labo.Ref.Info("Patient"),nm=^Labo.Ref.Info("Medecin")
		// médecins : établissement ; laboratoires généralistes ; examens biologie générale par discipline
		Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID, Etablissement FROM Labo_Ref.Medecin WHERE Specialite NOT IN ('Biologie médicale','Anatomopathologie','Génétique médicale')")
		While rs.%Next() { Set mid=rs.%GetData(1),nmed=$GET(nmed)+1,med(nmed)=mid,medEt(nmed)=rs.%GetData(2) }
		Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM Labo_Ref.Medecin WHERE Specialite = 'Biologie médicale'")
		While rs.%Next() { Set nb=$GET(nb)+1,bio(nb)=rs.%GetData(1) }
		Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM Labo_Ref.Laboratoire WHERE Specialite = 'GENERALE'")
		While rs.%Next() { Set nlab=$GET(nlab)+1,lab(nlab)=rs.%GetData(1) }
		Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID, Discipline, Tube, DelaiHeures FROM Labo_Ref.Examen WHERE Discipline IN ('HEMATOLOGIE','BIOCHIMIE','HORMONOLOGIE','IMMUNOLOGIE','COAGULATION')")
		While rs.%Next() { Set nx=$GET(nx)+1,ex(nx)=rs.%GetData(1),exDis(nx)=rs.%GetData(2),exTube(nx)=rs.%GetData(3) }
		Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID, ValeurMin, ValeurMax FROM Labo_Ref.Examen") While rs.%Next() { Set mn(rs.%GetData(1))=rs.%GetData(2),mx(rs.%GetData(1))=rs.%GetData(3) }
		// automates : 2 par discipline et par laboratoire généraliste (les 6 premiers laboratoires)
		Set na=0
		For l=1:1:$SELECT(nlab>6:6,1:nlab) { For ty="HEMATO","BIOCHIMIE","IMMUNO","COAGULATION" { For k=1,2 {
			Set a=##class(Labo.SIL.Automate).%New(),na=na+1
			Set a.Code="AUT-"_$TRANSLATE($JUSTIFY(na,3)," ","0"),a.Type=ty,a.Nom="Analyseur "_$CASE(ty,"HEMATO":"d'hématologie","BIOCHIMIE":"de biochimie","IMMUNO":"d'immunologie",:"de coagulation")_" "_$CHAR(64+k)
			Set a.Laboratoire=##class(Labo.Ref.Laboratoire).%OpenId(lab(l)),a.Statut=$SELECT($CLASSMETHOD("Labo.Common.Util","Rnd",40)=0:"MAINTENANCE",1:"EN_SERVICE")
			Set sc=a.%Save() $$$ThrowOnError(sc)
			Set aut(ty,l,k)=a.%Id(),autAll(na)=a.%Id(),autTy(na)=ty
		} } }
		Set tubeN=0,demN=0
		For j=pJours:-1:0 {
			Set nd=pParJour+$CASE($ZDATE($HOROLOG-j,10),6:-12,0:-18,:0)+$CLASSMETHOD(U,"Rnd",9)-4
			If nd<3 Set nd=3
			For d=1:1:nd {
				Set dm=##class(Labo.SIL.Demande).%New(),demN=demN+1
				Set mi=$CLASSMETHOD(U,"Rnd",nmed)+1
				Set sec=6*3600+$CLASSMETHOD(U,"Rnd",13*3600)
				Set dm.Numero="D"_$TRANSLATE($JUSTIFY(demN,8)," ","0")
				Set dm.Patient=##class(Labo.Ref.Patient).%OpenId($CLASSMETHOD(U,"Rnd",np)+1)
				Set dm.Prescripteur=##class(Labo.Ref.Medecin).%OpenId(med(mi)),dm.Etablissement=##class(Labo.Ref.Etablissement).%OpenId(medEt(mi))
				Set li=$CLASSMETHOD(U,"Rnd",nlab)+1,dm.Laboratoire=##class(Labo.Ref.Laboratoire).%OpenId(lab(li))
				Set dm.DateDemande=$CLASSMETHOD(U,"Horo",j,sec),dm.JourDemande=$CLASSMETHOD(U,"Jour",j)
				Set dm.Origine=$CLASSMETHOD(U,"Pick","CONSULTATION,CONSULTATION,HOSPITALISATION,HOSPITALISATION,HOSPITALISATION,URGENCES,VILLE,VILLE")
				Set dm.Priorite=$SELECT(dm.Origine="URGENCES":$CLASSMETHOD(U,"Pick","URGENT,URGENT,STAT"),$CLASSMETHOD(U,"Chance",6):"URGENT",1:"ROUTINE")
				Set dm.NbAnalyses=1+$CLASSMETHOD(U,"Rnd",5)
				Set delai=$CASE(dm.Priorite,"STAT":45,"URGENT":120,:360)+$CLASSMETHOD(U,"Rnd",$CASE(dm.Priorite,"STAT":40,"URGENT":120,:600))
				If j=0 { Set dm.Statut=$CLASSMETHOD(U,"Pick","PRESCRITE,PRELEVEE,RECUE,EN_ANALYSE,VALIDEE,RENDUE,RENDUE") } Else { Set dm.Statut=$SELECT($CLASSMETHOD(U,"Chance",1.5):"ANNULEE",1:"RENDUE") }
				If dm.Statut="RENDUE"||(dm.Statut="VALIDEE") Set dm.DelaiRenduMinutes=delai,dm.DateRendu=$CLASSMETHOD(U,"PlusMinutes",dm.DateDemande,delai)
				Set sc=dm.%Save() $$$ThrowOnError(sc)
				If dm.Statut="ANNULEE"||(dm.Statut="PRESCRITE") Continue
				// examens distincts de la demande, un échantillon par type de tube
				Kill tubes,pris
				For e=1:1:dm.NbAnalyses {
					Set xi=$CLASSMETHOD(U,"Rnd",nx)+1 If $DATA(pris(xi)) Continue
					Set pris(xi)=1
					Set tb=exTube(xi)
					If '$DATA(tubes(tb)) {
						Set es=##class(Labo.SIL.Echantillon).%New(),tubeN=tubeN+1
						Set es.Demande=dm,es.Barcode="T"_$TRANSLATE($JUSTIFY(tubeN,10)," ","0"),es.Tube=tb
						Set dac=$CLASSMETHOD(U,"Rnd",90)+10,es.DatePrelevement=$CLASSMETHOD(U,"PlusMinutes",dm.DateDemande,dac)
						Set es.DelaiAcheminementMin=20+$CLASSMETHOD(U,"Rnd",120),es.DateReception=$CLASSMETHOD(U,"PlusMinutes",es.DatePrelevement,es.DelaiAcheminementMin)
						Set es.Conforme=$SELECT($CLASSMETHOD(U,"Chance",3):0,1:1)
						If 'es.Conforme Set es.MotifNonConformite=$CLASSMETHOD(U,"Pick","HEMOLYSE,HEMOLYSE,COAGULE,VOLUME,IDENTIFICATION,TRANSPORT")
						Set sc=es.%Save() $$$ThrowOnError(sc)
						Set tubes(tb)=es.%Id()
					}
					If dm.Statut="PRELEVEE"||(dm.Statut="RECUE") Continue
					Set rx=##class(Labo.SIL.Resultat).%New(),xid=ex(xi)
					Set rx.Demande=dm,rx.Echantillon=##class(Labo.SIL.Echantillon).%OpenId(tubes(tb)),rx.Examen=##class(Labo.Ref.Examen).%OpenId(xid),rx.Discipline=exDis(xi)
					Set ty=$CASE(exDis(xi),"HEMATOLOGIE":"HEMATO","COAGULATION":"COAGULATION","HORMONOLOGIE":"IMMUNO","IMMUNOLOGIE":"IMMUNO",:"BIOCHIMIE")
					Set rx.Automate=##class(Labo.SIL.Automate).%OpenId($GET(aut(ty,$SELECT(li>6:(li-1)#6+1,1:li),1+$CLASSMETHOD(U,"Rnd",2)),autAll(1)))
					Set lo=mn(xid),hi=mx(xid),w=hi-lo
					Set r=$CLASSMETHOD(U,"Rnd",1000)
					If w=0 { Set val=0 } Else {
						Set val=$CASE(1,r<80:lo-(w*0.1*($CLASSMETHOD(U,"Rnd",10)+1)/3),r<180:hi+(w*0.1*($CLASSMETHOD(U,"Rnd",10)+1)/3),r<190:lo-(w*0.6),r<200:hi+(w*0.6),:lo+(w*$CLASSMETHOD(U,"Rnd",1000)/1000))
						If val<0 Set val=0
					}
					Set rx.Valeur=val
					Set rx.Interpretation=$SELECT(w=0:"N",val<(lo-(w*0.4)):"CB",val<lo:"B",val>(hi+(w*0.4)):"CH",val>hi:"H",1:"N")
					Set rx.DateResultat=$CLASSMETHOD(U,"PlusMinutes",es.DateReception,30+$CLASSMETHOD(U,"Rnd",150)),rx.JourResultat=$CLASSMETHOD(U,"Jour",j)
					If dm.Statut="RENDUE"||(dm.Statut="VALIDEE") Set rx.Valide=1,rx.DateValidation=$CLASSMETHOD(U,"PlusMinutes",rx.DateResultat,10+$CLASSMETHOD(U,"Rnd",60)),rx.Biologiste=##class(Labo.Ref.Medecin).%OpenId(bio($CLASSMETHOD(U,"Rnd",nb)+1))
					Set sc=rx.%Save() $$$ThrowOnError(sc)
				}
			}
		}
		// contrôles qualité : 90 derniers jours, deux niveaux par automate
		For a=1:1:na {
			For j=90:-1:0 { For nv=1,2 {
				Set q=##class(Labo.SIL.ControleQualite).%New(),q.Automate=##class(Labo.SIL.Automate).%OpenId(autAll(a)),q.Niveau=nv
				Set q.DateControle=$CLASSMETHOD(U,"Horo",j,7*3600+(nv*1800)),q.JourControle=$CLASSMETHOD(U,"Jour",j)
				Set q.Cible=nv*10,q.EcartType=nv*0.5,q.ValeurMesuree=q.Cible+((($CLASSMETHOD(U,"Rnd",600)-300)/100)*q.EcartType)
				Set q.Conforme=$SELECT(($ZABS(q.ValeurMesuree-q.Cible))<(2*q.EcartType):1,1:0)
				Set sc=q.%Save() $$$ThrowOnError(sc)
			} }
		}
		Set ^Labo.SIL.Info("Demande")=demN
	} Catch ex { Set sc=ex.AsStatus() }
	Quit sc
}

}
