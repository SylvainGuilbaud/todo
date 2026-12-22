/// Jeu de données synthétique d'anatomie et cytologie pathologiques : dossiers, blocs, lames (dont lames numérisées) et comptes rendus sur 12 mois. À exécuter après Labo.Ref.Seed:Run.
Class Labo.Anapath.Seed Extends %RegisteredObject [ Abstract ]
{

ClassMethod Run(pJours As %Integer = 365, pParJour As %Integer = 6) As %Status
{
	Set sc=$$$OK
	Try {
		$$$ThrowOnError(##class(Labo.Common.Util).ViderPackage("Labo.Anapath"))
		Set U="Labo.Common.Util" Do $CLASSMETHOD(U,"Init",4)
		Set np=^Labo.Ref.Info("Patient")
		Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID, Etablissement FROM Labo_Ref.Medecin WHERE Specialite NOT IN ('Biologie médicale','Anatomopathologie','Génétique médicale')")
		While rs.%Next() { Set nmed=$GET(nmed)+1,med(nmed)=rs.%GetData(1),medEt(nmed)=rs.%GetData(2) }
		Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM Labo_Ref.Medecin WHERE Specialite = 'Anatomopathologie'")
		While rs.%Next() { Set npa=$GET(npa)+1,pat(npa)=rs.%GetData(1) }
		Set organes="sein,poumon,côlon,prostate,peau,col de l'utérus,thyroïde,ganglion,estomac,foie"
		Set dn=0,bn=0,ln=0
		For j=pJours:-1:0 {
			For d=1:1:pParJour+$CLASSMETHOD(U,"Rnd",4) {
				Set o=##class(Labo.Anapath.Dossier).%New(),dn=dn+1,mi=$CLASSMETHOD(U,"Rnd",nmed)+1
				Set o.Numero="A"_$TRANSLATE($JUSTIFY(dn,8)," ","0"),o.Patient=##class(Labo.Ref.Patient).%OpenId($CLASSMETHOD(U,"Rnd",np)+1)
				Set o.Prescripteur=##class(Labo.Ref.Medecin).%OpenId(med(mi)),o.Etablissement=##class(Labo.Ref.Etablissement).%OpenId(medEt(mi))
				Set o.TypeExamen=$CLASSMETHOD(U,"Pick","BIOPSIE,BIOPSIE,BIOPSIE,PIECE_OPERATOIRE,PIECE_OPERATOIRE,CYTOLOGIE,CYTOLOGIE,EXTEMPORANE")
				Set o.Organe=$CLASSMETHOD(U,"Pick",organes),o.JourReception=$CLASSMETHOD(U,"Jour",j),o.DateReception=$CLASSMETHOD(U,"Horo",j,9*3600+$CLASSMETHOD(U,"Rnd",6*3600))
				Set delai=$CASE(o.TypeExamen,"EXTEMPORANE":0,"CYTOLOGIE":3,"BIOPSIE":4,:7)+$CLASSMETHOD(U,"Rnd",5)
				If j>delai { Set o.Statut="SIGNE",o.DelaiJours=delai,o.DateCompteRendu=$CLASSMETHOD(U,"Horo",j-delai,15*3600) } Else { Set o.Statut=$CLASSMETHOD(U,"Pick","RECU,EN_COURS,EN_COURS,A_VALIDER") }
				Set o.Conclusion=$SELECT(o.Statut'="SIGNE":"",1:$CLASSMETHOD(U,"Pick","NORMAL,NORMAL,BENIN,BENIN,BENIN,LESION_PRECANCEREUSE,MALIN,MALIN,NON_CONCLUANT"))
				Set sc=o.%Save() $$$ThrowOnError(sc)
				If o.TypeExamen="EXTEMPORANE" Continue
				For b=1:1:1+$CLASSMETHOD(U,"Rnd",$SELECT(o.TypeExamen="PIECE_OPERATOIRE":4,1:2)) {
					Set bl=##class(Labo.Anapath.Bloc).%New(),bn=bn+1,bl.Dossier=o,bl.Code="B"_$TRANSLATE($JUSTIFY(bn,9)," ","0"),bl.Fixation=$SELECT(o.TypeExamen="CYTOLOGIE":"AUTRE",1:"FORMOL")
					Set bl.DateInclusion=$CLASSMETHOD(U,"PlusMinutes",o.DateReception,1440+$CLASSMETHOD(U,"Rnd",600)),bl.NbLames=2+$CLASSMETHOD(U,"Rnd",3)
					Set sc=bl.%Save() $$$ThrowOnError(sc)
					For l=1:1:bl.NbLames {
						Set la=##class(Labo.Anapath.Lame).%New(),ln=ln+1,la.Bloc=bl,la.Code="L"_$TRANSLATE($JUSTIFY(ln,10)," ","0")
						Set la.Coloration=$SELECT(l=1:"HES",o.TypeExamen="CYTOLOGIE":"PAPANICOLAOU",1:$CLASSMETHOD(U,"Pick","HES,IHC,IHC,PAS,GIEMSA"))
						Set la.DateColoration=$CLASSMETHOD(U,"PlusMinutes",bl.DateInclusion,720)
						Set la.Numerisee=$CLASSMETHOD(U,"Chance",65)
						If la.Numerisee Set la.ResolutionMicrons=$SELECT($CLASSMETHOD(U,"Chance",70):0.25,1:0.5),la.TailleMo=300+$CLASSMETHOD(U,"Rnd",1700)
						Set sc=la.%Save() $$$ThrowOnError(sc)
					}
				}
				If o.Statut="SIGNE" {
					Set cr=##class(Labo.Anapath.CompteRendu).%New(),cr.Dossier=o,cr.Pathologiste=##class(Labo.Ref.Medecin).%OpenId(pat($CLASSMETHOD(U,"Rnd",npa)+1)),cr.DateSignature=o.DateCompteRendu
					Set cr.Macroscopie="Prélèvement de "_o.Organe_" reçu fixé, mesurant "_(5+$CLASSMETHOD(U,"Rnd",30))_" mm.",cr.Microscopie="Examen microscopique après coloration HES."
					Set cr.Conclusion=$CASE(o.Conclusion,"NORMAL":"Tissu sans anomalie histologique.","BENIN":"Lésion bénigne.","LESION_PRECANCEREUSE":"Lésion précancéreuse (dysplasie).","MALIN":"Prolifération tumorale maligne.",:"Prélèvement non concluant, nouveau prélèvement conseillé.")
					Set cr.CodeCIMO=$SELECT(o.Conclusion="MALIN":"C"_(10+$CLASSMETHOD(U,"Rnd",80)),1:"")
					Set sc=cr.%Save() $$$ThrowOnError(sc)
				}
			}
		}
	} Catch ex { Set sc=ex.AsStatus() }
	Quit sc
}

}
