/// Jeu de données de référence synthétique (aucune personne ni structure réelle) : établissements, laboratoires, médecins, patients et catalogue d'examens.
/// Données partagées par toutes les applications (base LABO_REF_DATA). Génération reproductible ; les effectifs sont conservés dans ^Labo.Ref.Info.
Class Labo.Ref.Seed Extends %RegisteredObject [ Abstract ]
{

/// Villes : nom, département (ou code de subdivision), région, pays (utilisées pour les établissements et les patients).
XData Villes
{
<v>Grenoble|38|Auvergne-Rhône-Alpes|France
Lyon|69|Auvergne-Rhône-Alpes|France
Annecy|74|Auvergne-Rhône-Alpes|France
Saint-Étienne|42|Auvergne-Rhône-Alpes|France
Clermont-Ferrand|63|Auvergne-Rhône-Alpes|France
Dijon|21|Bourgogne-Franche-Comté|France
Besançon|25|Bourgogne-Franche-Comté|France
Rennes|35|Bretagne|France
Brest|29|Bretagne|France
Tours|37|Centre-Val de Loire|France
Strasbourg|67|Grand Est|France
Reims|51|Grand Est|France
Lille|59|Hauts-de-France|France
Amiens|80|Hauts-de-France|France
Paris|75|Île-de-France|France
Créteil|94|Île-de-France|France
Rouen|76|Normandie|France
Caen|14|Normandie|France
Bordeaux|33|Nouvelle-Aquitaine|France
Poitiers|86|Nouvelle-Aquitaine|France
Toulouse|31|Occitanie|France
Montpellier|34|Occitanie|France
Nantes|44|Pays de la Loire|France
Marseille|13|Provence-Alpes-Côte d'Azur|France
Nice|06|Provence-Alpes-Côte d'Azur|France
Munich|BY|Bavière|Allemagne
Stuttgart|BW|Bade-Wurtemberg|Allemagne
Fribourg-en-Brisgau|BW|Bade-Wurtemberg|Allemagne
Berlin|BE|Berlin|Allemagne
Bruxelles|BRU|Bruxelles-Capitale|Belgique
Liège|LIE|Wallonie|Belgique
Gand|OVL|Flandre|Belgique
Anvers|ANT|Flandre|Belgique
Milan|MI|Lombardie|Italie
Turin|TO|Piémont|Italie
Rome|RM|Latium|Italie
Genève|GE|Genève|Suisse
Lausanne|VD|Vaud|Suisse
Zurich|ZH|Zurich|Suisse
Bâle|BS|Bâle-Ville|Suisse
Madrid|M|Communauté de Madrid|Espagne
Barcelone|B|Catalogne|Espagne
Valence|V|Communauté valencienne|Espagne
Nicosie|NIC|Nicosie|Chypre
Limassol|LIM|Limassol|Chypre
Athènes|ATT|Attique|Grèce
Thessalonique|MAC|Macédoine-Centrale|Grèce
Reykjavik|RVK|Capitale|Islande
Amsterdam|NH|Hollande-Septentrionale|Pays-Bas
Utrecht|UT|Utrecht|Pays-Bas
Rotterdam|ZH|Hollande-Méridionale|Pays-Bas
Londres|LND|Angleterre|Royaume-Uni
Manchester|MAN|Angleterre|Royaume-Uni
Édimbourg|EDH|Écosse|Royaume-Uni
Lisbonne|LIS|Lisbonne|Portugal
Porto|POR|Nord|Portugal
Sydney|NSW|Nouvelle-Galles du Sud|Australie
Melbourne|VIC|Victoria|Australie
Montréal|QC|Québec|Canada
Toronto|ON|Ontario|Canada
Vancouver|BC|Colombie-Britannique|Canada
Shanghai|SH|Shanghai|Chine
Pékin|BJ|Pékin|Chine
Canton|GD|Guangdong|Chine
Boston|MA|Massachusetts|États-Unis
New York|NY|New York|États-Unis
Houston|TX|Texas|États-Unis
San Francisco|CA|Californie|États-Unis
Hong Kong|HK|Hong Kong|Hong Kong
Jakarta|JK|Jakarta|Indonésie
Surabaya|JI|Java oriental|Indonésie
Koweït|KW|Al Asimah|Koweït
Kuala Lumpur|KL|Kuala Lumpur|Malaisie
George Town|PG|Penang|Malaisie
Manille|NCR|Métropole de Manille|Philippines
Cebu|CEB|Visayas centrales|Philippines
Singapour|SG|Singapour|Singapour
Taipei|TPE|Taipei|Taïwan
Kaohsiung|KHH|Kaohsiung|Taïwan
Bangkok|BKK|Bangkok|Thaïlande
Chiang Mai|CNX|Chiang Mai|Thaïlande
Casablanca|CAS|Casablanca-Settat|Maroc
Rabat|RAB|Rabat-Salé-Kénitra|Maroc
Marrakech|MRK|Marrakech-Safi|Maroc
Johannesburg|GP|Gauteng|Afrique du Sud
Le Cap|WC|Cap-Occidental|Afrique du Sud
São Paulo|SP|São Paulo|Brésil
Rio de Janeiro|RJ|Rio de Janeiro|Brésil
Brasilia|DF|District fédéral|Brésil
Santiago|RM|Région métropolitaine|Chili
Valparaíso|VS|Valparaíso|Chili
Concepción|BI|Biobío|Chili
Perth|WA|Australie-Occidentale|Australie
Brisbane|QLD|Queensland|Australie</v>
}

/// Examens du catalogue : code LOINC | libellé | discipline | unité | min | max | tube | délai en heures.
XData Examens
{
<e>718-7|Hémoglobine|HEMATOLOGIE|g/dL|12|17|EDTA|2
789-8|Érythrocytes|HEMATOLOGIE|10*6/uL|4|5.8|EDTA|2
6690-2|Leucocytes|HEMATOLOGIE|10*3/uL|4|10|EDTA|2
777-3|Plaquettes|HEMATOLOGIE|10*3/uL|150|400|EDTA|2
4544-3|Hématocrite|HEMATOLOGIE|%|37|52|EDTA|2
787-2|Volume globulaire moyen|HEMATOLOGIE|fL|80|100|EDTA|2
15074-8|Glucose|BIOCHIMIE|mmol/L|3.9|6.1|FLUORURE|4
2160-0|Créatinine|BIOCHIMIE|umol/L|45|110|HEPARINE|4
3094-0|Urée|BIOCHIMIE|mmol/L|2.5|7.8|HEPARINE|4
2951-2|Sodium|BIOCHIMIE|mmol/L|135|145|HEPARINE|4
2823-3|Potassium|BIOCHIMIE|mmol/L|3.5|5|HEPARINE|4
2075-0|Chlorure|BIOCHIMIE|mmol/L|98|107|HEPARINE|4
1920-8|ASAT|BIOCHIMIE|UI/L|10|40|HEPARINE|4
1742-6|ALAT|BIOCHIMIE|UI/L|7|56|HEPARINE|4
1975-2|Bilirubine totale|BIOCHIMIE|umol/L|2|21|HEPARINE|4
2093-3|Cholestérol total|BIOCHIMIE|mmol/L|3.5|5.2|HEPARINE|4
2571-8|Triglycérides|BIOCHIMIE|mmol/L|0.4|1.7|HEPARINE|4
1988-5|Protéine C réactive|IMMUNOLOGIE|mg/L|0|5|HEPARINE|4
4548-4|Hémoglobine glyquée|BIOCHIMIE|%|4|6|EDTA|24
3016-3|TSH|HORMONOLOGIE|mUI/L|0.4|4|SEC|24
3024-7|T4 libre|HORMONOLOGIE|pmol/L|9|23|SEC|24
2157-6|Créatine kinase|BIOCHIMIE|UI/L|30|200|HEPARINE|4
6598-7|Troponine|BIOCHIMIE|ng/L|0|14|HEPARINE|1
2132-9|Vitamine B12|HORMONOLOGIE|pmol/L|150|700|SEC|24
2276-4|Ferritine|BIOCHIMIE|ug/L|20|300|SEC|24
5902-2|Temps de Quick (TP)|COAGULATION|%|70|100|CITRATE|2
3173-2|TCA|COAGULATION|s|25|38|CITRATE|2
3255-7|Fibrinogène|COAGULATION|g/L|2|4|CITRATE|2
3184-9|INR|COAGULATION|ratio|0.8|1.2|CITRATE|2
600-7|Hémoculture|MICROBIOLOGIE|culture|0|0|AUTRE|72
630-4|Examen cytobactériologique des urines|MICROBIOLOGIE|culture|0|0|URINE|48
11529-5|Examen anatomopathologique|ANAPATH|compte rendu|0|0|AUTRE|120
10524-7|Examen cytologique|ANAPATH|compte rendu|0|0|AUTRE|72
48018-6|Séquençage de gènes (panel)|GENETIQUE|variant|0|0|EDTA|720
29770-5|Caryotype|GENETIQUE|compte rendu|0|0|HEPARINE|480
2085-9|Cholestérol HDL|BIOCHIMIE|mmol/L|1|2.2|HEPARINE|4
13457-7|Cholestérol LDL (calculé)|BIOCHIMIE|mmol/L|0|3.4|HEPARINE|4
14933-6|Acide urique|BIOCHIMIE|umol/L|200|420|HEPARINE|4
1751-7|Albumine|BIOCHIMIE|g/L|35|50|HEPARINE|4
2885-2|Protéines totales|BIOCHIMIE|g/L|60|80|HEPARINE|4
17861-6|Calcium|BIOCHIMIE|mmol/L|2.2|2.6|HEPARINE|4
2601-3|Magnésium|BIOCHIMIE|mmol/L|0.7|1|HEPARINE|4
2777-1|Phosphore|BIOCHIMIE|mmol/L|0.8|1.5|HEPARINE|4
6768-6|Phosphatases alcalines|BIOCHIMIE|UI/L|40|130|HEPARINE|4
2324-2|Gamma-glutamyl transférase|BIOCHIMIE|UI/L|8|61|HEPARINE|4
3040-3|Lipase|BIOCHIMIE|UI/L|13|60|HEPARINE|4
1798-8|Amylase|BIOCHIMIE|UI/L|28|100|HEPARINE|4
2532-0|Lactate déshydrogénase|BIOCHIMIE|UI/L|120|246|HEPARINE|4
33914-3|Débit de filtration glomérulaire estimé|BIOCHIMIE|mL/min|60|120|HEPARINE|4
2498-4|Fer sérique|BIOCHIMIE|umol/L|10|30|SEC|4
33762-6|NT-proBNP|BIOCHIMIE|ng/L|0|125|HEPARINE|4
785-6|Teneur corpusculaire moyenne en hémoglobine|HEMATOLOGIE|pg|27|33|EDTA|2
786-4|Concentration corpusculaire moyenne en hémoglobine|HEMATOLOGIE|g/dL|32|36|EDTA|2
788-0|Indice de distribution des érythrocytes|HEMATOLOGIE|%|11.5|14.5|EDTA|2
751-8|Polynucléaires neutrophiles|HEMATOLOGIE|10*3/uL|1.8|7.5|EDTA|2
731-0|Lymphocytes|HEMATOLOGIE|10*3/uL|1|4|EDTA|2
742-7|Monocytes|HEMATOLOGIE|10*3/uL|0.2|1|EDTA|2
711-2|Polynucléaires éosinophiles|HEMATOLOGIE|10*3/uL|0|0.5|EDTA|2
704-7|Polynucléaires basophiles|HEMATOLOGIE|10*3/uL|0|0.2|EDTA|2
4537-7|Vitesse de sédimentation|IMMUNOLOGIE|mm/h|0|20|CITRATE|4
2986-8|Testostérone|HORMONOLOGIE|nmol/L|10|35|SEC|24
2842-3|Prolactine|HORMONOLOGIE|mUI/L|50|500|SEC|24
2143-6|Cortisol|HORMONOLOGIE|nmol/L|140|690|SEC|24
2731-8|Parathormone (PTH)|HORMONOLOGIE|ng/L|15|65|EDTA|24
1989-3|Vitamine D (25-OH)|HORMONOLOGIE|nmol/L|75|250|SEC|48
2284-8|Folates|HORMONOLOGIE|nmol/L|7|45|SEC|24
48066-5|D-dimères|COAGULATION|ug/L|0|500|CITRATE|2
625-4|Coproculture|MICROBIOLOGIE|culture|0|0|AUTRE|72
664-3|Examen direct après coloration de Gram|MICROBIOLOGIE|culture|0|0|AUTRE|24</e>
}

/// Marché d'un pays : France, pays frontaliers, autres marchés européens, marchés hors Europe.
ClassMethod Marche(pPays As %String) As %String
{
	Quit $CASE(pPays,"France":"France","Allemagne":"Pays frontaliers","Belgique":"Pays frontaliers","Italie":"Pays frontaliers","Suisse":"Pays frontaliers","Espagne":"Pays frontaliers","Portugal":"Autres marchés européens","Chypre":"Autres marchés européens","Grèce":"Autres marchés européens","Islande":"Autres marchés européens","Pays-Bas":"Autres marchés européens","Royaume-Uni":"Autres marchés européens",:"Marchés hors Europe")
}

/// Crée une adresse synthétique (voie, code postal) liée à une ville du référentiel (identifiant pVilleId) ; pDep : code de département ou de subdivision.
ClassMethod NouvelleAdresse(pVilleId As %Integer, pDep As %String) As Labo.Ref.Adresse
{
	Set a=##class(Labo.Ref.Adresse).%New()
	Set voies="rue de la République,avenue Jean Jaurès,rue Victor Hugo,boulevard Pasteur,rue des Lilas,place de la Mairie,rue du Général de Gaulle,avenue de la Gare,chemin des Écoles,rue Voltaire,rue des Tilleuls,allée des Cèdres"
	Set a.Ligne=(1+##class(Labo.Common.Util).Rnd(120))_" "_##class(Labo.Common.Util).Pick(voies)
	Set a.CodePostal=pDep_$TRANSLATE($JUSTIFY(##class(Labo.Common.Util).Rnd(900)+100,3)," ","0")
	Set a.Ville=##class(Labo.Ref.Ville).%OpenId(pVilleId)
	Quit a
}

/// Génère le référentiel. pPatients : nombre de patients (3000 par défaut). Idempotent seulement sur base vide.
ClassMethod Run(pPatients As %Integer = 3000) As %Status
{
	Set sc=$$$OK
	Try {
		$$$ThrowOnError(##class(Labo.Common.Util).ViderPackage("Labo.Ref"))
		Kill ^Labo.Ref.Info
		Do ##class(Labo.Common.Util).Init(1)
		// villes
		Set st=##class(%Dictionary.CompiledXData).%OpenId("Labo.Ref.Seed||Villes").Data
		Set t=st.Read(100000),nv=0
		For i=1:1:$LENGTH(t,$CHAR(10)) { Set l=$ZSTRIP($TRANSLATE($PIECE(t,$CHAR(10),i),$CHAR(13)),"<>W") Set:$EXTRACT(l,1,3)="<v>" l=$EXTRACT(l,4,*) Set:$EXTRACT(l,*-3,*)="</v>" l=$EXTRACT(l,1,*-4) If l'="" { Set nv=nv+1,v(nv)=l } }
		Set nfr=0 For i=1:1:nv { If $PIECE(v(i),"|",4)="France" Set nfr=i }
		// référentiels géographiques : marché > pays > région > ville
		For i=1:1:nv {
			Set vn=$PIECE(v(i),"|"),vd=$PIECE(v(i),"|",2),vr=$PIECE(v(i),"|",3),vp=$PIECE(v(i),"|",4),vm=..Marche(vp)
			If '$DATA(mar(vm)) { Set o=##class(Labo.Ref.Marche).%New(),o.Libelle=vm,sc=o.%Save() $$$ThrowOnError(sc) Set mar(vm)=o.%Id() }
			If '$DATA(pay(vp)) { Set o=##class(Labo.Ref.Pays).%New(),o.Nom=vp,o.Marche=##class(Labo.Ref.Marche).%OpenId(mar(vm)),sc=o.%Save() $$$ThrowOnError(sc) Set pay(vp)=o.%Id() }
			If '$DATA(reg(vp,vr)) { Set o=##class(Labo.Ref.Region).%New(),o.Nom=vr,o.Pays=##class(Labo.Ref.Pays).%OpenId(pay(vp)),sc=o.%Save() $$$ThrowOnError(sc) Set reg(vp,vr)=o.%Id() }
			Set o=##class(Labo.Ref.Ville).%New(),o.Nom=vn,o.Departement=vd,o.Region=##class(Labo.Ref.Region).%OpenId(reg(vp,vr)),sc=o.%Save() $$$ThrowOnError(sc) Set vil(i)=o.%Id()
		}
		Set ^Labo.Ref.Info("Marche")=$ORDER(mar(""),-1)
		Set ^Labo.Ref.Info("Ville")=nv
		// établissements : un CHU par grande ville, un CH, une clinique, un laboratoire de ville
		Set ne=0
		For i=1:1:nv {
			Set vnom=$PIECE(v(i),"|"),pays=$PIECE(v(i),"|",4)
			For ty="CHU","CH","CLINIQUE","LABO_PRIVE" {
				If pays="France" {
					If ty="CHU",i>16 Continue
					If ty="CLINIQUE",i#2 Continue
					If ty="LABO_PRIVE",i#3 Continue
				} Else {
					If ty="CH"||(ty="CLINIQUE") Continue
					If ty="LABO_PRIVE",i#2 Continue
				}
				Set e=##class(Labo.Ref.Etablissement).%New(),ne=ne+1
				Set e.Code=$CASE(ty,"CHU":"CHU","CH":"CH","CLINIQUE":"CLI",:"LAB")_"-"_$TRANSLATE($JUSTIFY(ne,3)," ","0")
				Set e.Type=ty,e.Adresse=..NouvelleAdresse(vil(i),$PIECE(v(i),"|",2))
				Set e.Nom=$CASE(ty,"CHU":"Centre hospitalier universitaire de ","CH":"Centre hospitalier de ","CLINIQUE":"Clinique ",:"Laboratoire de biologie médicale ")_vnom
				Set sc=e.%Save() $$$ThrowOnError(sc)
				Set etab(ne)=e.%Id(),etabVille(ne)=i
			}
		}
		Set ^Labo.Ref.Info("Etablissement")=ne
		// laboratoires : un par CHU / CH + laboratoires de ville ; spécialités variées
		Set nl=0
		For i=1:1:ne {
			Set oe=##class(Labo.Ref.Etablissement).%OpenId(etab(i))
			If oe.Type="CLINIQUE" Continue
			Set nl=nl+1,lb=##class(Labo.Ref.Laboratoire).%New()
			Set lb.Code="LAB-"_$TRANSLATE($JUSTIFY(nl,2)," ","0"),lb.Etablissement=oe
			Set lb.Type=$CASE(oe.Type,"CHU":"CENTRAL","CH":"SITE",:"SITE")
			Set lb.Nom="Laboratoire "_$CASE(oe.Type,"CHU":"central","CH":"de site",:"de ville")_" "_oe.Adresse.Ville.Nom
			Set lb.Specialite="GENERALE"
			Set sc=lb.%Save() $$$ThrowOnError(sc)
			If oe.Type="CHU" {
				For sp="MICROBIOLOGIE","ANAPATH","GENETIQUE","BIOBANQUE" {
					If i#4=0&&(sp="BIOBANQUE") Continue
					Set nl=nl+1,lb=##class(Labo.Ref.Laboratoire).%New()
					Set lb.Code="LAB-"_$TRANSLATE($JUSTIFY(nl,2)," ","0"),lb.Etablissement=oe,lb.Type="PLATEAU",lb.Specialite=sp
					Set lb.Nom="Plateau "_$CASE(sp,"MICROBIOLOGIE":"de microbiologie","ANAPATH":"d'anatomie pathologique","GENETIQUE":"de génétique",:"de biobanque")_" "_oe.Adresse.Ville.Nom
			Set sc=lb.%Save() $$$ThrowOnError(sc)
				}
			}
		}
		Set ^Labo.Ref.Info("Laboratoire")=nl
		// examens
		Set st=##class(%Dictionary.CompiledXData).%OpenId("Labo.Ref.Seed||Examens").Data
		Set t=st.Read(100000),nx=0
		For i=1:1:$LENGTH(t,$CHAR(10)) {
			Set l=$ZSTRIP($TRANSLATE($PIECE(t,$CHAR(10),i),$CHAR(13)),"<>W") Set:$EXTRACT(l,1,3)="<e>" l=$EXTRACT(l,4,*) Set:$EXTRACT(l,*-3,*)="</e>" l=$EXTRACT(l,1,*-4)
			If l="" Continue
			Set x=##class(Labo.Ref.Examen).%New(),nx=nx+1
			Set x.Code=$PIECE(l,"|"),x.Libelle=$PIECE(l,"|",2),x.Discipline=$PIECE(l,"|",3),x.Unite=$PIECE(l,"|",4),x.ValeurMin=$PIECE(l,"|",5),x.ValeurMax=$PIECE(l,"|",6),x.Tube=$PIECE(l,"|",7),x.DelaiHeures=$PIECE(l,"|",8)
			Set sc=x.%Save() $$$ThrowOnError(sc)
		}
		Set ^Labo.Ref.Info("Examen")=nx
		// médecins
		Set pren="Camille,Louis,Léa,Hugo,Emma,Lucas,Chloé,Nathan,Inès,Jules,Sarah,Adam,Manon,Paul,Clara,Antoine,Julie,Thomas,Laura,Nicolas,Marie,Pierre,Anne,Julien,Claire,Mathieu,Sophie,Vincent,Elodie,Olivier"
		Set noms="Martin,Bernard,Dubois,Thomas,Robert,Richard,Petit,Durand,Leroy,Moreau,Simon,Laurent,Lefebvre,Michel,Garcia,David,Bertrand,Roux,Vincent,Fournier,Morel,Girard,André,Mercier,Dupont,Lambert,Bonnet,François,Martinez,Legrand,Garnier,Faure,Rousseau,Blanc,Guerin,Muller,Henry,Roussel,Nicolas,Perrin"
		Set spe="Médecine générale,Cardiologie,Oncologie,Pédiatrie,Urgences,Néphrologie,Endocrinologie,Gériatrie,Gynécologie,Maladies infectieuses,Hématologie,Gastro-entérologie"
		Set nm=320
		For i=1:1:nm {
			Set m=##class(Labo.Ref.Medecin).%New()
			Set m.Identifiant=$TRANSLATE($JUSTIFY(10000000000+(i*7919),11)," ","0"),m.Nom=##class(Labo.Common.Util).Pick(noms),m.Prenom=##class(Labo.Common.Util).Pick(pren)
			Set m.Specialite=##class(Labo.Common.Util).Pick(spe),m.Etablissement=##class(Labo.Ref.Etablissement).%OpenId(etab(##class(Labo.Common.Util).Rnd(ne)+1))
			Set sc=m.%Save() $$$ThrowOnError(sc)
		}
		// biologistes, pathologistes et généticiens (identifiants à la suite)
		For sp="Biologie médicale","Anatomopathologie","Génétique médicale" { For j=1:1:12 {
			Set nm=nm+1,m=##class(Labo.Ref.Medecin).%New()
			Set m.Identifiant=$TRANSLATE($JUSTIFY(10000000000+(nm*7919),11)," ","0"),m.Nom=##class(Labo.Common.Util).Pick(noms),m.Prenom=##class(Labo.Common.Util).Pick(pren),m.Specialite=sp
			Set m.Etablissement=##class(Labo.Ref.Etablissement).%OpenId(etab(##class(Labo.Common.Util).Rnd(ne)+1))
			Set sc=m.%Save() $$$ThrowOnError(sc)
		} }
		Set ^Labo.Ref.Info("Medecin")=nm
		// patients
		For i=1:1:pPatients {
			Set p=##class(Labo.Ref.Patient).%New(),vi=$SELECT(##class(Labo.Common.Util).Chance(60):##class(Labo.Common.Util).Rnd(nfr)+1,1:nfr+##class(Labo.Common.Util).Rnd(nv-nfr)+1)
			Set p.IPP="P"_$TRANSLATE($JUSTIFY(i,8)," ","0"),p.Nom=##class(Labo.Common.Util).Pick(noms),p.Prenom=##class(Labo.Common.Util).Pick(pren)
			Set p.DateNaissance=$HOROLOG-(365*(1+##class(Labo.Common.Util).Rnd(95)))-##class(Labo.Common.Util).Rnd(365),p.Sexe=$SELECT(##class(Labo.Common.Util).Chance(2):##class(Labo.Common.Util).Pick("O,U,A,N"),1:##class(Labo.Common.Util).Pick("M,F"))
			Set p.Adresse=..NouvelleAdresse(vil(vi),$PIECE(v(vi),"|",2))
			Set sc=p.%Save() $$$ThrowOnError(sc)
		}
		Set ^Labo.Ref.Info("Patient")=pPatients
	} Catch ex { Set sc=ex.AsStatus() }
	Quit sc
}

}
