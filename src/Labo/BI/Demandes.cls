/// Cube des demandes d'analyses (table Labo_SIL.Demande) : volumes et délais de rendu.
/// Cube du laboratoire (espace de noms LABO) : lit les tables des applications par les mappings de packages et de globales ; chaque dimension, niveau et mesure porte une description (recherche en langage naturel).
Class Labo.BI.Demandes Extends %DeepSee.CubeDefinition [ DependsOn = Labo.SIL.Demande, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" defaultListing="Detail" name="LaboDemandes" displayName="Labo - Demandes d'analyses" description="Demandes d'analyses (prescriptions) : un fait = une demande. Délai de rendu, priorité, origine, statut du circuit (prescrite, prélevée, reçue, en analyse, validée, rendue, annulée). Axes : date, laboratoire, établissement prescripteur, origine, priorité, statut, patient." sourceClass="Labo.SIL.Demande">
  <dimension name="Date" displayName="Date de la demande" description="Jour de la prescription." sourceProperty="JourDemande" type="time" calendar="gregorian" hasAll="true" allCaption="Toutes les dates">
    <hierarchy name="H1">
      <level name="Annee" displayName="Année" description="Année civile." timeFunction="Year"/>
      <level name="Mois" displayName="Mois" description="Mois de l'année." timeFunction="MonthYear"/>
      <level name="Jour" displayName="Jour" description="Jour calendaire." timeFunction="DayMonthYear"/>
    </hierarchy>
  </dimension>
  <dimension name="Heure" displayName="Heure de la demande" description="Heure de prescription (pics d'activité dans la journée)." type="data" hasAll="true" allCaption="Toutes les heures">
    <hierarchy name="H1">
      <level name="Heure" displayName="Heure" description="Heure de la journée." sourceExpression='$EXTRACT(%source.DateDemande,12,13)_"h"'/>
    </hierarchy>
  </dimension>
  <dimension name="Laboratoire" displayName="Laboratoire exécutant" description="Laboratoire qui exécute les analyses : pays, région puis laboratoire." type="data" hasAll="true" allCaption="Tous les laboratoires">
    <hierarchy name="H1">
      <level name="Pays" displayName="Pays" description="Pays du laboratoire (France, pays frontaliers, autres marchés européens, hors Europe)." sourceExpression="%source.Laboratoire.Etablissement.Adresse.Ville.Region.Pays.Nom"/>
      <level name="Region" displayName="Région" description="Région ou subdivision du laboratoire." sourceExpression="%source.Laboratoire.Etablissement.Adresse.Ville.Region.Nom"/>
      <level name="Laboratoire" displayName="Laboratoire" description="Laboratoire exécutant." sourceExpression="%source.Laboratoire.Nom"/>
    </hierarchy>
  </dimension>
  <dimension name="Etablissement" displayName="Établissement prescripteur" description="Établissement de santé ou structure de soins (hôpital, clinique, laboratoire de ville) : type puis nom." type="data" hasAll="true" allCaption="Tous les établissements">
    <hierarchy name="H1">
      <level name="TypeEtab" displayName="Type d'établissement" description="CHU, CH, CLINIQUE, LABO_PRIVE, EHPAD." sourceExpression="%source.Etablissement.Type"/>
      <level name="Etablissement" displayName="Établissement" description="Nom de l'établissement." sourceExpression="%source.Etablissement.Nom"/>
    </hierarchy>
  </dimension>
  <dimension name="Prescripteur" displayName="Médecin prescripteur" description="Spécialité du médecin prescripteur." type="data" hasAll="true" allCaption="Toutes les spécialités">
    <hierarchy name="H1">
      <level name="Prescripteur" displayName="Médecin prescripteur" description="Spécialité du médecin prescripteur." sourceExpression="%source.Prescripteur.Specialite"/>
    </hierarchy>
  </dimension>
  <dimension name="Origine" displayName="Origine de la demande" description="Consultation, hospitalisation, urgences ou ville." type="data" hasAll="true" allCaption="Toutes les origines">
    <hierarchy name="H1">
      <level name="Origine" displayName="Origine de la demande" description="Consultation, hospitalisation, urgences ou ville." sourceExpression="%source.Origine"/>
    </hierarchy>
  </dimension>
  <dimension name="Priorite" displayName="Priorité" description="Routine, urgent ou STAT." type="data" hasAll="true" allCaption="Toutes les priorités">
    <hierarchy name="H1">
      <level name="Priorite" displayName="Priorité" description="Routine, urgent ou STAT." sourceExpression="%source.Priorite"/>
    </hierarchy>
  </dimension>
  <dimension name="Statut" displayName="Statut de la demande" description="Étape du circuit biologique : prescrite, prélevée, reçue, en analyse, validée, rendue, annulée." type="data" hasAll="true" allCaption="Tous les statuts">
    <hierarchy name="H1">
      <level name="Statut" displayName="Statut de la demande" description="Étape du circuit biologique : prescrite, prélevée, reçue, en analyse, validée, rendue, annulée." sourceExpression="%source.Statut"/>
    </hierarchy>
  </dimension>
  <dimension name="PatientPays" displayName="Pays du patient" description="Pays de résidence du patient, regroupé par marché : France, pays frontaliers (Allemagne, Belgique, Espagne, Italie, Suisse), autres marchés européens, marchés hors Europe (aussi appelé international, export, zone géographique)." type="data" hasAll="true" allCaption="Tous les pays">
    <hierarchy name="H1">
      <level name="Marche" displayName="Marché" description="France, pays frontaliers, autres marchés européens ou marchés hors Europe." sourceExpression="%source.Patient.Adresse.Ville.Region.Pays.Marche.Libelle"/>
      <level name="Pays" displayName="Pays" description="Pays de résidence du patient." sourceExpression="%source.Patient.Adresse.Ville.Region.Pays.Nom"/>
    </hierarchy>
  </dimension>
  <dimension name="PatientRegion" displayName="Région du patient" description="Région de résidence du patient (référentiel patient commun)." type="data" hasAll="true" allCaption="Toutes les régions">
    <hierarchy name="H1">
      <level name="Region" displayName="Région" description="Région de résidence du patient." sourceExpression="%source.Patient.Adresse.Ville.Region.Nom"/>
    </hierarchy>
  </dimension>
  <dimension name="PatientSexe" displayName="Sexe du patient" description="Sexe administratif du patient (codes HL7 table 0001 : M, F, O, U, A, N)." type="data" hasAll="true" allCaption="Tous">
    <hierarchy name="H1">
      <level name="Sexe" displayName="Sexe" description="Sexe administratif selon HL7 : masculin, féminin, autre, ambigu, non applicable, inconnu." sourceExpression='$CASE(%source.Patient.Sexe,"M":"Masculin (M)","F":"Féminin (F)","O":"Autre (O)","A":"Ambigu (A)","N":"Non applicable (N)",:"Inconnu (U)")'/>
    </hierarchy>
  </dimension>
  <dimension name="PatientAge" displayName="Tranche d'âge du patient" description="Tranche d'âge du patient à la date du jour : moins de 18 ans, 18-39, 40-64, 65-79, 80 et plus." type="data" hasAll="true" allCaption="Tous les âges">
    <hierarchy name="H1">
      <level name="Age" displayName="Tranche d'âge" description="Tranche d'âge." sourceExpression='$SELECT((($HOROLOG-%source.Patient.DateNaissance)\365)&lt;18:"Moins de 18 ans",(($HOROLOG-%source.Patient.DateNaissance)\365)&lt;40:"18-39 ans",(($HOROLOG-%source.Patient.DateNaissance)\365)&lt;65:"40-64 ans",(($HOROLOG-%source.Patient.DateNaissance)\365)&lt;80:"65-79 ans",1:"80 ans et plus")'/>
    </hierarchy>
  </dimension>
  <measure name="Nb" displayName="Nombre de demandes" description="Nombre de demandes d'analyses." sourceExpression="1" aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="Delai" displayName="Délai de rendu moyen (min)" description="Délai moyen entre la prescription et le rendu des résultats, en minutes (turnaround time)." sourceProperty="DelaiRenduMinutes" aggregate="AVG" type="integer" formatString="#,##0"/>
  <measure name="Analyses" displayName="Nombre d'analyses demandées" description="Total des examens demandés (somme des analyses par demande)." sourceProperty="NbAnalyses" aggregate="SUM" type="integer" formatString="#,##0"/>
  <listing name="Detail" displayName="Détail" fieldList="Numero AS &quot;N° demande&quot;,Patient->IPP AS &quot;Patient&quot;,Prescripteur->Nom AS &quot;Prescripteur&quot;,Origine AS &quot;Origine&quot;,Priorite AS &quot;Priorité&quot;,Statut AS &quot;Statut&quot;,DateDemande AS &quot;Date&quot;,NbAnalyses AS &quot;Analyses&quot;,DelaiRenduMinutes AS &quot;Délai de rendu (min)&quot;"/>
</cube>
}

}
