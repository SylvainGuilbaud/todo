/// Cube de surveillance des résistances aux antibiotiques (table Labo_Micro.Antibiogramme).
/// Cube du laboratoire (espace de noms LABO) : lit les tables des applications par les mappings de packages et de globales ; chaque dimension, niveau et mesure porte une description (recherche en langage naturel).
Class Labo.BI.Microbiologie Extends %DeepSee.CubeDefinition [ DependsOn = Labo.Micro.Antibiogramme, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" defaultListing="Detail" name="LaboMicrobiologie" displayName="Labo - Antibiogrammes et résistances" description="Antibiogrammes de microbiologie : un fait = un antibiotique testé sur une culture. Sensibilité (sensible, intermédiaire, résistant), CMI, germes, classes d'antibiotiques, types de prélèvement. Sert à la surveillance des résistances aux antibiotiques." sourceClass="Labo.Micro.Antibiogramme">
  <dimension name="Date" displayName="Date de mise en culture" description="Jour de mise en culture du prélèvement." sourceProperty="JourEnsemencement" type="time" calendar="gregorian" hasAll="true" allCaption="Toutes les dates">
    <hierarchy name="H1">
      <level name="Annee" displayName="Année" description="Année civile." timeFunction="Year"/>
      <level name="Mois" displayName="Mois" description="Mois de l'année." timeFunction="MonthYear"/>
      <level name="Jour" displayName="Jour" description="Jour calendaire." timeFunction="DayMonthYear"/>
    </hierarchy>
  </dimension>
  <dimension name="Germe" displayName="Germe" description="Micro-organisme identifié (Escherichia coli, Staphylococcus aureus, Klebsiella pneumoniae...)." type="data" hasAll="true" allCaption="Tous les germes">
    <hierarchy name="H1">
      <level name="Germe" displayName="Germe" description="Micro-organisme identifié (Escherichia coli, Staphylococcus aureus, Klebsiella pneumoniae...)." sourceExpression="%source.Germe"/>
    </hierarchy>
  </dimension>
  <dimension name="Antibiotique" displayName="Antibiotique" description="Antibiotique testé, avec sa classe." type="data" hasAll="true" allCaption="Tous les antibiotiques">
    <hierarchy name="H1">
      <level name="Antibiotique" displayName="Antibiotique" description="Antibiotique testé, avec sa classe." sourceExpression='%source.ClasseAntibiotique_" / "_%source.Antibiotique'/>
    </hierarchy>
  </dimension>
  <dimension name="Sensibilite" displayName="Sensibilité" description="Résultat : sensible, intermédiaire ou résistant." type="data" hasAll="true" allCaption="Toutes">
    <hierarchy name="H1">
      <level name="Sensibilite" displayName="Sensibilité" description="Résultat : sensible, intermédiaire ou résistant." sourceExpression='$CASE(%source.Interpretation,"S":"Sensible","I":"Intermédiaire","R":"Résistant",:"Inconnu")'/>
    </hierarchy>
  </dimension>
  <dimension name="Prelevement" displayName="Type de prélèvement" description="Nature du prélèvement : urine (ECBU), sang (hémoculture), expectoration, plaie, LCR, selles." type="data" hasAll="true" allCaption="Tous les prélèvements">
    <hierarchy name="H1">
      <level name="Prelevement" displayName="Type de prélèvement" description="Nature du prélèvement : urine (ECBU), sang (hémoculture), expectoration, plaie, LCR, selles." sourceExpression="%source.Culture.TypePrelevement"/>
    </hierarchy>
  </dimension>
  <dimension name="Etablissement" displayName="Établissement" description="Établissement de santé ou structure de soins (hôpital, clinique, laboratoire de ville) : type puis nom." type="data" hasAll="true" allCaption="Tous les établissements">
    <hierarchy name="H1">
      <level name="TypeEtab" displayName="Type d'établissement" description="CHU, CH, CLINIQUE, LABO_PRIVE, EHPAD." sourceExpression="%source.Culture.Etablissement.Type"/>
      <level name="Etablissement" displayName="Établissement" description="Nom de l'établissement." sourceExpression="%source.Culture.Etablissement.Nom"/>
    </hierarchy>
  </dimension>
  <measure name="Nb" displayName="Nombre de tests" description="Nombre de lignes d'antibiogramme (antibiotique testé)." sourceExpression="1" aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="Resistants" displayName="Tests résistants" description="Nombre de tests avec résultat résistant (résistance aux antibiotiques)." sourceExpression='$SELECT(%source.Interpretation="R":1,1:0)' aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="CMI" displayName="CMI moyenne (mg/L)" description="Concentration minimale inhibitrice moyenne." sourceProperty="CMI" aggregate="AVG" type="number" formatString="#,##0.00"/>
  <listing name="Detail" displayName="Détail" fieldList="%ID AS &quot;N° ligne&quot;,Culture->Numero AS &quot;Culture&quot;,Germe AS &quot;Germe&quot;,Antibiotique AS &quot;Antibiotique&quot;,ClasseAntibiotique AS &quot;Classe&quot;,CMI AS &quot;CMI&quot;,Interpretation AS &quot;Interprétation&quot;"/>
</cube>
}

}
