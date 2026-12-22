/// Jeu de données synthétique de génétique : analyses, variants détectés et liens familiaux. À exécuter après Labo.Ref.Seed:Run.
Class Labo.Genet.Seed Extends %RegisteredObject [ Abstract ]
{

ClassMethod Run(pJours As %Integer = 365, pParJour As %Integer = 2) As %Status
{
	Set sc=$$$OK
	Try {
		$$$ThrowOnError(##class(Labo.Common.Util).ViderPackage("Labo.Genet"))
		Set U="Labo.Common.Util" Do $CLASSMETHOD(U,"Init",5)
		Set np=^Labo.Ref.Info("Patient")
		Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM Labo_Ref.Medecin WHERE Specialite = 'Génétique médicale'")
		While rs.%Next() { Set ngn=$GET(ngn)+1,gen(ngn)=rs.%GetData(1) }
		Set genes="BRCA1,BRCA2,CFTR,TP53,MLH1,MSH2,APC,LDLR,FBN1,DMD,HBB,PTEN,RET,ATM,CHEK2,MYBPC3"
		Set an=0
		For j=pJours:-1:0 {
			For d=1:1:pParJour+$CLASSMETHOD(U,"Rnd",2) {
				Set a=##class(Labo.Genet.Analyse).%New(),an=an+1
				Set a.Numero="G"_$TRANSLATE($JUSTIFY(an,8)," ","0"),a.Patient=##class(Labo.Ref.Patient).%OpenId($CLASSMETHOD(U,"Rnd",np)+1),a.Prescripteur=##class(Labo.Ref.Medecin).%OpenId(gen($CLASSMETHOD(U,"Rnd",ngn)+1))
				Set a.Indication=$CLASSMETHOD(U,"Pick","MALADIE_RARE,MALADIE_RARE,CANCER_HEREDITAIRE,CANCER_HEREDITAIRE,PRENATAL,PHARMACOGENETIQUE,DEFICIENCE")
				Set a.Technique=$CASE(a.Indication,"PRENATAL":$CLASSMETHOD(U,"Pick","CARYOTYPE,FISH"),"PHARMACOGENETIQUE":"PCR","CANCER_HEREDITAIRE":"PANEL_NGS",:$CLASSMETHOD(U,"Pick","PANEL_NGS,EXOME,EXOME"))
				Set a.DatePrelevement=$CLASSMETHOD(U,"Horo",j,9*3600),a.JourPrelevement=$CLASSMETHOD(U,"Jour",j)
				Set delai=$CASE(a.Technique,"PCR":3,"FISH":5,"CARYOTYPE":14,"PANEL_NGS":28,:60)+$CLASSMETHOD(U,"Rnd",10)
				If j>delai {
					Set a.DelaiJours=delai,a.DateResultat=$CLASSMETHOD(U,"Horo",j-delai,16*3600)
					Set a.Resultat=$CLASSMETHOD(U,"Pick","NORMAL,NORMAL,NORMAL,VSI,VARIANT_PATHOGENE,VARIANT_PATHOGENE,ANOMALIE")
					If a.Technique="CARYOTYPE"||(a.Technique="FISH") Set:a.Resultat["VARIANT"||(a.Resultat="VSI") a.Resultat="ANOMALIE"
				}
				Set sc=a.%Save() $$$ThrowOnError(sc)
				If a.Resultat="VARIANT_PATHOGENE"||(a.Resultat="VSI") {
					For k=1:1:1+$CLASSMETHOD(U,"Rnd",3) {
						Set v=##class(Labo.Genet.Variant).%New(),v.Analyse=a,v.Gene=$CLASSMETHOD(U,"Pick",genes),v.Chromosome=$CLASSMETHOD(U,"Pick","1,2,3,5,7,11,13,15,17,19,X")
						Set v.Position=1000000+$CLASSMETHOD(U,"Rnd",90000000),v.HGVS="c."_(100+$CLASSMETHOD(U,"Rnd",4000))_$CLASSMETHOD(U,"Pick","A>G,C>T,G>A,T>C,del,dup")
						Set v.Classe=$SELECT(a.Resultat="VSI":3,1:$CLASSMETHOD(U,"Pick","4,5,5")),v.Zygotie=$CLASSMETHOD(U,"Pick","HETEROZYGOTE,HETEROZYGOTE,HETEROZYGOTE,HOMOZYGOTE")
						Set sc=v.%Save() $$$ThrowOnError(sc)
					}
					For k=1:1:$CLASSMETHOD(U,"Rnd",4) {
						Set l=##class(Labo.Genet.LienFamilial).%New(),l.Patient=a.Patient,l.Apparente=##class(Labo.Ref.Patient).%OpenId($CLASSMETHOD(U,"Rnd",np)+1)
						Set l.Lien=$CLASSMETHOD(U,"Pick","PERE,MERE,FRATRIE,ENFANT"),l.Atteint=$CLASSMETHOD(U,"Chance",40)
						Set sc=l.%Save() $$$ThrowOnError(sc)
					}
				}
			}
		}
	} Catch ex { Set sc=ex.AsStatus() }
	Quit sc
}

}
