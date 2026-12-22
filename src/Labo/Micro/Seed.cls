/// Jeu de données synthétique de microbiologie : cultures sur 12 mois, antibiogrammes, alertes épidémiologiques (bactéries multirésistantes). À exécuter après Labo.Ref.Seed:Run.
Class Labo.Micro.Seed Extends %RegisteredObject [ Abstract ]
{

ClassMethod Run(pJours As %Integer = 365, pParJour As %Integer = 8) As %Status
{
	Set sc=$$$OK
	Try {
		$$$ThrowOnError(##class(Labo.Common.Util).ViderPackage("Labo.Micro"))
		Set U="Labo.Common.Util" Do $CLASSMETHOD(U,"Init",3)
		Set np=^Labo.Ref.Info("Patient")
		Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID, Etablissement FROM Labo_Ref.Medecin WHERE Specialite NOT IN ('Biologie médicale','Anatomopathologie','Génétique médicale')")
		While rs.%Next() { Set nmed=$GET(nmed)+1,med(nmed)=rs.%GetData(1),medEt(nmed)=rs.%GetData(2) }
		// germes : nom | famille | profil de résistance (% de souches résistantes aux bêta-lactamines)
		Set g(1)="Escherichia coli|ENTEROBACTERIE|18",g(2)="Klebsiella pneumoniae|ENTEROBACTERIE|25",g(3)="Proteus mirabilis|ENTEROBACTERIE|12",g(4)="Enterobacter cloacae|ENTEROBACTERIE|30"
		Set g(5)="Staphylococcus aureus|COCCI_GRAM_POSITIF|20",g(6)="Streptococcus pneumoniae|COCCI_GRAM_POSITIF|10",g(7)="Enterococcus faecalis|COCCI_GRAM_POSITIF|8"
		Set g(8)="Pseudomonas aeruginosa|BACILLE_NON_FERMENTANT|28",g(9)="Acinetobacter baumannii|BACILLE_NON_FERMENTANT|35",g(10)="Candida albicans|LEVURE|5"
		Set ng=10
		Set ab(1)="Amoxicilline|BETALACTAMINE",ab(2)="Amoxicilline-acide clavulanique|BETALACTAMINE",ab(3)="Ceftriaxone|BETALACTAMINE",ab(4)="Ciprofloxacine|FLUOROQUINOLONE"
		Set ab(5)="Gentamicine|AMINOSIDE",ab(6)="Imipénème|CARBAPENEME",ab(7)="Vancomycine|GLYCOPEPTIDE",ab(8)="Cotrimoxazole|AUTRE"
		Set nab=8
		Set types="URINE,URINE,URINE,URINE,SANG,SANG,EXPECTORATION,PLAIE,PLAIE,SELLES,LCR"
		Set cn=0
		For j=pJours:-1:0 {
			For d=1:1:pParJour+$CLASSMETHOD(U,"Rnd",5) {
				Set c=##class(Labo.Micro.Culture).%New(),cn=cn+1,mi=$CLASSMETHOD(U,"Rnd",nmed)+1
				Set c.Numero="C"_$TRANSLATE($JUSTIFY(cn,8)," ","0"),c.EchantillonSIL="T"_$TRANSLATE($JUSTIFY($CLASSMETHOD(U,"Rnd",90000)+1,10)," ","0")
				Set c.Patient=##class(Labo.Ref.Patient).%OpenId($CLASSMETHOD(U,"Rnd",np)+1),c.Prescripteur=##class(Labo.Ref.Medecin).%OpenId(med(mi)),c.Etablissement=##class(Labo.Ref.Etablissement).%OpenId(medEt(mi))
				Set c.TypePrelevement=$CLASSMETHOD(U,"Pick",types)
				Set c.DateEnsemencement=$CLASSMETHOD(U,"Horo",j,8*3600+$CLASSMETHOD(U,"Rnd",8*3600)),c.JourEnsemencement=$CLASSMETHOD(U,"Jour",j)
				Set c.Positive=$CLASSMETHOD(U,"Chance",$CASE(c.TypePrelevement,"URINE":30,"SANG":12,"LCR":4,"SELLES":15,:45))
				If c.Positive {
					Set gi=$CLASSMETHOD(U,"Rnd",ng)+1
					If c.TypePrelevement="URINE",$CLASSMETHOD(U,"Chance",60) Set gi=1
					Set c.Germe=$PIECE(g(gi),"|"),c.FamilleGerme=$PIECE(g(gi),"|",2),c.DelaiIdentificationH=$CASE(c.FamilleGerme,"LEVURE":48,"BACILLE_NON_FERMENTANT":36,:20)+$CLASSMETHOD(U,"Rnd",20)
				}
				Set sc=c.%Save() $$$ThrowOnError(sc)
				If 'c.Positive||(c.FamilleGerme="LEVURE") Continue
				// antibiogramme : résistance aux bêta-lactamines selon le germe ; mécanisme de résistance
				Set res=$CLASSMETHOD(U,"Chance",$PIECE(g(gi),"|",3)),meca=""
				For k=1:1:nab {
					Set a=##class(Labo.Micro.Antibiogramme).%New(),a.Culture=c,a.Antibiotique=$PIECE(ab(k),"|"),a.ClasseAntibiotique=$PIECE(ab(k),"|",2),a.Germe=c.Germe,a.JourEnsemencement=c.JourEnsemencement
					If a.ClasseAntibiotique="GLYCOPEPTIDE",c.FamilleGerme'="COCCI_GRAM_POSITIF" Continue
					Set r=$CASE(a.ClasseAntibiotique,"BETALACTAMINE":res,"CARBAPENEME":res&&$CLASSMETHOD(U,"Chance",10),:$CLASSMETHOD(U,"Chance",12))
					Set a.Interpretation=$SELECT(r:"R",$CLASSMETHOD(U,"Chance",6):"I",1:"S"),a.CMI=$SELECT(a.Interpretation="R":16+$CLASSMETHOD(U,"Rnd",48),a.Interpretation="I":4+$CLASSMETHOD(U,"Rnd",4),1:0.25+($CLASSMETHOD(U,"Rnd",20)/10))
					Set sc=a.%Save() $$$ThrowOnError(sc)
				}
				If res {
					Set meca=$CASE(c.Germe,"Staphylococcus aureus":"SARM","Enterococcus faecalis":"ERV","Escherichia coli":"BLSE","Klebsiella pneumoniae":$SELECT($CLASSMETHOD(U,"Chance",25):"EPC",1:"BLSE"),:"BLSE")
					Set al=##class(Labo.Micro.AlerteEpi).%New(),al.Culture=c,al.DateAlerte=$CLASSMETHOD(U,"PlusMinutes",c.DateEnsemencement,c.DelaiIdentificationH*60),al.Mecanisme=meca,al.Etablissement=c.Etablissement
					Set al.Niveau=$SELECT(meca="EPC":"ALERTE",$CLASSMETHOD(U,"Chance",4):"EPIDEMIE",1:"INFO"),al.Traitee=$SELECT(j>2:1,1:0)
					Set sc=al.%Save() $$$ThrowOnError(sc)
				}
			}
		}
	} Catch ex { Set sc=ex.AsStatus() }
	Quit sc
}

}
