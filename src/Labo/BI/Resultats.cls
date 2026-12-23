/// Cube des résultats d'analyses de biologie générale (table Labo_SIL.Resultat).
/// Cube du laboratoire (espace de noms LABO) : lit les tables des applications par les mappings de packages et de globales ; chaque dimension, niveau et mesure porte une description (recherche en langage naturel).
Class Labo.BI.Resultats Extends %DeepSee.CubeDefinition [ DependsOn = Labo.SIL.Resultat, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" defaultListing="Detail" name="LaboResultats" displayName="Labo - Résultats d'analyses" description="Résultats d'examens de biologie médicale : un fait = un résultat d'examen d'une demande (nombre de résultats, valeur moyenne, résultats anormaux et critiques). Axes : date, examen et discipline, automate, laboratoire exécutant, établissement prescripteur, origine, priorité, interprétation, validation, patient." sourceClass="Labo.SIL.Resultat">
  <dimension name="Date" displayName="Date du résultat" description="Jour de réalisation du résultat (activité du laboratoire par jour, mois, année)." sourceProperty="JourResultat" type="time" calendar="gregorian" hasAll="true" allCaption="Toutes les dates">
    <hierarchy name="H1">
      <level name="Annee" displayName="Année" description="Année civile." timeFunction="Year"/>
      <level name="Mois" displayName="Mois" description="Mois de l'année." timeFunction="MonthYear"/>
      <level name="Jour" displayName="Jour" description="Jour calendaire." timeFunction="DayMonthYear"/>
    </hierarchy>
  </dimension>
  <dimension name="Examen" displayName="Examen" description="Examen réalisé : discipline (hématologie, biochimie, hormonologie, immunologie, coagulation) puis examen." type="data" hasAll="true" allCaption="Tous les examens">
    <hierarchy name="H1">
      <level name="Discipline" displayName="Discipline" description="Discipline de biologie médicale." sourceExpression="%source.Examen.Discipline"/>
      <level name="Examen" displayName="Examen" description="Libellé de l'examen (hémoglobine, glucose, créatinine, TSH...)." sourceExpression="%source.Examen.Libelle"/>
    </hierarchy>
  </dimension>
  <dimension name="Automate" displayName="Automate" description="Automate (analyseur) qui a mesuré la valeur." type="data" hasAll="true" allCaption="Tous les automates">
    <hierarchy name="H1">
      <level name="Automate" displayName="Automate" description="Automate (analyseur) qui a mesuré la valeur." sourceExpression='%source.Automate.Nom_" ("_%source.Automate.Code_")"'/>
    </hierarchy>
  </dimension>
  <dimension name="Laboratoire" displayName="Laboratoire exécutant" description="Laboratoire qui exécute les analyses : pays, région puis laboratoire." type="data" hasAll="true" allCaption="Tous les laboratoires">
    <hierarchy name="H1">
      <level name="Pays" displayName="Pays" description="Pays du laboratoire (France, pays frontaliers, autres marchés européens, hors Europe)." sourceExpression="%source.Demande.Laboratoire.Etablissement.Adresse.Ville.Region.Pays.Nom"/>
      <level name="Region" displayName="Région" description="Région ou subdivision du laboratoire." sourceExpression="%source.Demande.Laboratoire.Etablissement.Adresse.Ville.Region.Nom"/>
      <level name="Laboratoire" displayName="Laboratoire" description="Laboratoire exécutant." sourceExpression="%source.Demande.Laboratoire.Nom"/>
    </hierarchy>
  </dimension>
  <dimension name="Etablissement" displayName="Établissement prescripteur" description="Établissement de santé ou structure de soins (hôpital, clinique, laboratoire de ville) : type puis nom." type="data" hasAll="true" allCaption="Tous les établissements">
    <hierarchy name="H1">
      <level name="TypeEtab" displayName="Type d'établissement" description="CHU, CH, CLINIQUE, LABO_PRIVE, EHPAD." sourceExpression="%source.Demande.Etablissement.Type"/>
      <level name="Etablissement" displayName="Établissement" description="Nom de l'établissement." sourceExpression="%source.Demande.Etablissement.Nom"/>
    </hierarchy>
  </dimension>
  <dimension name="Origine" displayName="Origine de la demande" description="Contexte de la demande : consultation, hospitalisation, urgences, ville." type="data" hasAll="true" allCaption="Toutes les origines">
    <hierarchy name="H1">
      <level name="Origine" displayName="Origine de la demande" description="Contexte de la demande : consultation, hospitalisation, urgences, ville." sourceExpression="%source.Demande.Origine"/>
    </hierarchy>
  </dimension>
  <dimension name="Priorite" displayName="Priorité" description="Priorité de la demande : routine, urgent, STAT (extrême urgence)." type="data" hasAll="true" allCaption="Toutes les priorités">
    <hierarchy name="H1">
      <level name="Priorite" displayName="Priorité" description="Priorité de la demande : routine, urgent, STAT (extrême urgence)." sourceExpression="%source.Demande.Priorite"/>
    </hierarchy>
  </dimension>
  <dimension name="Interpretation" displayName="Interprétation du résultat" description="Position du résultat par rapport aux valeurs usuelles : normal, bas, haut, critique bas, critique haut." type="data" hasAll="true" allCaption="Toutes les interprétations">
    <hierarchy name="H1">
      <level name="Interpretation" displayName="Interprétation du résultat" description="Position du résultat par rapport aux valeurs usuelles : normal, bas, haut, critique bas, critique haut." sourceExpression='$CASE(%source.Interpretation,"N":"Normal","B":"Bas","H":"Haut","CB":"Critique bas","CH":"Critique haut",:"Non interprété")'/>
    </hierarchy>
  </dimension>
  <dimension name="Valide" displayName="Validation biologique" description="Résultat validé ou non validé par un biologiste." type="data" hasAll="true" allCaption="Tous">
    <hierarchy name="H1">
      <level name="Valide" displayName="Validation biologique" description="Résultat validé ou non validé par un biologiste." sourceExpression='$SELECT(%source.Valide:"Validé",1:"Non validé")'/>
    </hierarchy>
  </dimension>
  <dimension name="PatientPays" displayName="Pays du patient" description="Pays de résidence du patient, regroupé par marché : France, pays frontaliers (Allemagne, Belgique, Espagne, Italie, Suisse), autres marchés européens, marchés hors Europe (aussi appelé international, export, zone géographique)." type="data" hasAll="true" allCaption="Tous les pays">
    <hierarchy name="H1">
      <level name="Marche" displayName="Marché" description="France, pays frontaliers, autres marchés européens ou marchés hors Europe." sourceExpression="%source.Demande.Patient.Adresse.Ville.Region.Pays.Marche.Libelle"/>
      <level name="Pays" displayName="Pays" description="Pays de résidence du patient." sourceExpression="%source.Demande.Patient.Adresse.Ville.Region.Pays.Nom"/>
    </hierarchy>
  </dimension>
  <dimension name="PatientRegion" displayName="Région du patient" description="Région de résidence du patient (référentiel patient commun)." type="data" hasAll="true" allCaption="Toutes les régions">
    <hierarchy name="H1">
      <level name="Region" displayName="Région" description="Région de résidence du patient." sourceExpression="%source.Demande.Patient.Adresse.Ville.Region.Nom"/>
    </hierarchy>
  </dimension>
  <dimension name="PatientSexe" displayName="Sexe du patient" description="Sexe administratif du patient (codes HL7 table 0001 : M, F, O, U, A, N)." type="data" hasAll="true" allCaption="Tous">
    <hierarchy name="H1">
      <level name="Sexe" displayName="Sexe" description="Sexe administratif selon HL7 : masculin, féminin, autre, ambigu, non applicable, inconnu." sourceExpression='$CASE(%source.Demande.Patient.Sexe,"M":"Masculin (M)","F":"Féminin (F)","O":"Autre (O)","A":"Ambigu (A)","N":"Non applicable (N)",:"Inconnu (U)")'/>
    </hierarchy>
  </dimension>
  <dimension name="PatientAge" displayName="Tranche d'âge du patient" description="Tranche d'âge du patient à la date du jour : moins de 18 ans, 18-39, 40-64, 65-79, 80 et plus." type="data" hasAll="true" allCaption="Tous les âges">
    <hierarchy name="H1">
      <level name="Age" displayName="Tranche d'âge" description="Tranche d'âge." sourceExpression='$SELECT((($HOROLOG-%source.Demande.Patient.DateNaissance)\365)&lt;18:"Moins de 18 ans",(($HOROLOG-%source.Demande.Patient.DateNaissance)\365)&lt;40:"18-39 ans",(($HOROLOG-%source.Demande.Patient.DateNaissance)\365)&lt;65:"40-64 ans",(($HOROLOG-%source.Demande.Patient.DateNaissance)\365)&lt;80:"65-79 ans",1:"80 ans et plus")'/>
    </hierarchy>
  </dimension>
  <measure name="Nb" displayName="Nombre de résultats" description="Nombre de résultats d'examens réalisés (activité du laboratoire)." sourceExpression="1" aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="Valeur" displayName="Valeur moyenne" description="Valeur moyenne mesurée (à lire par examen : les unités diffèrent)." sourceProperty="Valeur" aggregate="AVG" type="number" formatString="#,##0.00"/>
  <measure name="Anormaux" displayName="Résultats anormaux" description="Nombre de résultats hors des valeurs usuelles (bas, haut ou critiques)." sourceExpression='$SELECT(%source.Interpretation="N":0,1:1)' aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="Critiques" displayName="Résultats critiques" description="Nombre de résultats critiques (critique bas ou critique haut) qui déclenchent un appel du prescripteur." sourceExpression='$SELECT((%source.Interpretation="CB")||(%source.Interpretation="CH"):1,1:0)' aggregate="SUM" type="integer" formatString="#,##0"/>
  <listing name="Detail" displayName="Détail" fieldList="%ID AS &quot;N° résultat&quot;,Demande->Numero AS &quot;Demande&quot;,Examen->Libelle AS &quot;Examen&quot;,Valeur AS &quot;Valeur&quot;,Interpretation AS &quot;Interprétation&quot;,DateResultat AS &quot;Date&quot;,Valide AS &quot;Validé&quot;,Automate->Code AS &quot;Automate&quot;"/>
</cube>
}

}
