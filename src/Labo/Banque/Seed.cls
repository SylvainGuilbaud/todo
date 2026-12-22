/// Jeu de données synthétique de biobanque : collections, conteneurs, consentements, échantillons stockés et cessions. À exécuter après Labo.Ref.Seed:Run.
Class Labo.Banque.Seed Extends %RegisteredObject [ Abstract ]
{

ClassMethod Run(pEchantillons As %Integer = 8000) As %Status
{
	Set sc=$$$OK
	Try {
		$$$ThrowOnError(##class(Labo.Common.Util).ViderPackage("Labo.Banque"))
		Set U="Labo.Common.Util" Do $CLASSMETHOD(U,"Init",6)
		Set np=^Labo.Ref.Info("Patient")
		Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM Labo_Ref.Medecin WHERE Specialite IN ('Oncologie','Maladies infectieuses','Hématologie','Génétique médicale')")
		While rs.%Next() { Set nr=$GET(nr)+1,resp(nr)=rs.%GetData(1) }
		Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM Labo_Ref.Laboratoire WHERE Specialite = 'BIOBANQUE'")
		While rs.%Next() { Set nl=$GET(nl)+1,lab(nl)=rs.%GetData(1) }
		If '$GET(nl) Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 3 ID FROM Labo_Ref.Laboratoire") While rs.%Next() { Set nl=$GET(nl)+1,lab(nl)=rs.%GetData(1) }
		Set th="ONCOLOGIE,MALADIES_RARES,INFECTIEUX,CARDIOVASCULAIRE,NEUROLOGIE"
		For i=1:1:5 {
			Set c=##class(Labo.Banque.Collection).%New(),c.Code="COL-"_i,c.Thematique=$PIECE(th,",",i),c.Nom="Collection "_$CASE(i,1:"d'oncologie",2:"de maladies rares",3:"de maladies infectieuses",4:"cardiovasculaire",:"de neurologie")
			Set c.Responsable=##class(Labo.Ref.Medecin).%OpenId(resp($CLASSMETHOD(U,"Rnd",nr)+1))
			Set sc=c.%Save() $$$ThrowOnError(sc)
			Set col(i)=c.%Id()
		}
		For i=1:1:8 {
			Set k=##class(Labo.Banque.Conteneur).%New(),k.Code="CNT-"_i,k.Type=$CASE(i#3,0:"CHAMBRE_FROIDE",1:"CONGELATEUR",:"AZOTE"),k.TemperatureC=$CASE(k.Type,"CHAMBRE_FROIDE":4,"CONGELATEUR":-80,:-196)
			Set k.Laboratoire=##class(Labo.Ref.Laboratoire).%OpenId(lab($CLASSMETHOD(U,"Rnd",nl)+1)),k.Capacite=200+$CLASSMETHOD(U,"Rnd",300)
			Set sc=k.%Save() $$$ThrowOnError(sc)
			Set cnt(i)=k.%Id()
		}
		// consentements : 1 patient sur 2 environ ; opposition ou retrait minoritaires
		For i=1:1:np\2 {
			Set s=##class(Labo.Banque.Consentement).%New(),s.Patient=##class(Labo.Ref.Patient).%OpenId(i*2),s.Collection=##class(Labo.Banque.Collection).%OpenId(col($CLASSMETHOD(U,"Rnd",5)+1))
			Set s.Type=$CLASSMETHOD(U,"Pick","RECHERCHE,RECHERCHE,RECHERCHE,GENETIQUE"),s.Statut=$SELECT($CLASSMETHOD(U,"Chance",6):"OPPOSITION",$CLASSMETHOD(U,"Chance",2):"RETRAIT",1:"CONSENTEMENT"),s.DateConsentement=$CLASSMETHOD(U,"Jour",$CLASSMETHOD(U,"Rnd",700))
			Set sc=s.%Save() $$$ThrowOnError(sc)
			If s.Statut="CONSENTEMENT" Set ok(i*2)=1
		}
		Set n=0,mat="SERUM,SERUM,PLASMA,PLASMA,ADN,TISSU,URINE"
		For i=1:1:pEchantillons {
			Set pi=($CLASSMETHOD(U,"Rnd",np\2)+1)*2 If '$DATA(ok(pi)) Continue
			Set e=##class(Labo.Banque.EchantillonBio).%New(),n=n+1
			Set e.Numero="BB"_$TRANSLATE($JUSTIFY(n,9)," ","0"),e.Patient=##class(Labo.Ref.Patient).%OpenId(pi),e.Collection=##class(Labo.Banque.Collection).%OpenId(col($CLASSMETHOD(U,"Rnd",5)+1))
			Set ci=$CLASSMETHOD(U,"Rnd",8)+1,e.Conteneur=##class(Labo.Banque.Conteneur).%OpenId(cnt(ci))
			Set e.Boite="BX"_(1+$CLASSMETHOD(U,"Rnd",40)),e.Position=$CHAR(65+$CLASSMETHOD(U,"Rnd",9))_$TRANSLATE($JUSTIFY(1+$CLASSMETHOD(U,"Rnd",9),2)," ","0")
			Set e.Materiel=$CLASSMETHOD(U,"Pick",mat),e.VolumeUL=$SELECT(e.Materiel="TISSU":0,1:100+$CLASSMETHOD(U,"Rnd",900)),e.DateCollecte=$CLASSMETHOD(U,"Jour",$CLASSMETHOD(U,"Rnd",1500))
			Set e.NbDecongelations=$CLASSMETHOD(U,"Rnd",4),e.Statut=$CLASSMETHOD(U,"Pick","STOCKE,STOCKE,STOCKE,STOCKE,STOCKE,CEDE,EPUISE,DETRUIT")
			Set sc=e.%Save() $$$ThrowOnError(sc)
			If e.Statut="CEDE" {
				Set ce=##class(Labo.Banque.Cession).%New(),ce.Echantillon=e,ce.Demandeur="Équipe de recherche "_(1+$CLASSMETHOD(U,"Rnd",20)),ce.Projet="Projet "_$CLASSMETHOD(U,"Pick","biomarqueurs,cohorte,séquençage,immunologie,pharmacogénétique")_" "_(1+$CLASSMETHOD(U,"Rnd",9))
				Set ce.DateCession=$CLASSMETHOD(U,"Jour",$CLASSMETHOD(U,"Rnd",300)),ce.QuantiteUL=50+$CLASSMETHOD(U,"Rnd",300)
				Set sc=ce.%Save() $$$ThrowOnError(sc)
			}
		}
	} Catch ex { Set sc=ex.AsStatus() }
	Quit sc
}

}
