/// Cube pré-analytique : conformité et délais d'acheminement des échantillons.
/// Cube du laboratoire (espace de noms LABO) : lit les tables des applications par les mappings de packages et de globales ; chaque dimension, niveau et mesure porte une description (recherche en langage naturel).
Class Labo.BI.Echantillons Extends %DeepSee.CubeDefinition [ DependsOn = Labo.SIL.Echantillon, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" defaultListing="Detail" name="LaboEchantillons" displayName="Labo - Échantillons et pré-analytique" description="Échantillons (tubes) prélevés : un fait = un tube. Non-conformités (hémolyse, coagulation, volume, identification, transport) et délai d'acheminement. Axes : date de prélèvement, type de tube, motif de non-conformité, établissement prescripteur." sourceClass="Labo.SIL.Echantillon">
  <dimension name="Tube" displayName="Type de tube" description="Type de tube de prélèvement : EDTA, héparine, sec, fluorure, citrate, urine." type="data" hasAll="true" allCaption="Tous les tubes">
    <hierarchy name="H1">
      <level name="Tube" displayName="Tube" description="Type de tube." sourceExpression="%source.Tube"/>
    </hierarchy>
  </dimension>
  <dimension name="Conformite" displayName="Conformité" description="Échantillon conforme ou non conforme." type="data" hasAll="true" allCaption="Tous">
    <hierarchy name="H1">
      <level name="Conformite" displayName="Conformité" description="Échantillon conforme ou non conforme." sourceExpression='$SELECT(%source.Conforme:"Conforme",1:"Non conforme")'/>
    </hierarchy>
  </dimension>
  <dimension name="Motif" displayName="Motif de non-conformité" description="Cause d'un échantillon non conforme : hémolyse, coagulé, volume insuffisant, erreur d'identification, transport." type="data" hasAll="true" allCaption="Tous les motifs">
    <hierarchy name="H1">
      <level name="Motif" displayName="Motif de non-conformité" description="Cause d'un échantillon non conforme : hémolyse, coagulé, volume insuffisant, erreur d'identification, transport." sourceExpression='$SELECT(%source.MotifNonConformite="":"(conforme)",1:%source.MotifNonConformite)'/>
    </hierarchy>
  </dimension>
  <dimension name="Jour" displayName="Jour de prélèvement" description="Jour du prélèvement." type="data" hasAll="true" allCaption="Toutes les dates">
    <hierarchy name="H1">
      <level name="Mois" displayName="Mois" description="Mois de prélèvement (AAAA-MM)." sourceExpression="$EXTRACT(%source.DatePrelevement,1,7)"/>
      <level name="Jour" displayName="Jour" description="Jour de prélèvement (AAAA-MM-JJ)." sourceExpression="$EXTRACT(%source.DatePrelevement,1,10)"/>
    </hierarchy>
  </dimension>
  <dimension name="Etablissement" displayName="Établissement prescripteur" description="Établissement de santé ou structure de soins (hôpital, clinique, laboratoire de ville) : type puis nom." type="data" hasAll="true" allCaption="Tous les établissements">
    <hierarchy name="H1">
      <level name="TypeEtab" displayName="Type d'établissement" description="CHU, CH, CLINIQUE, LABO_PRIVE, EHPAD." sourceExpression="%source.Demande.Etablissement.Type"/>
      <level name="Etablissement" displayName="Établissement" description="Nom de l'établissement." sourceExpression="%source.Demande.Etablissement.Nom"/>
    </hierarchy>
  </dimension>
  <measure name="Nb" displayName="Nombre d'échantillons" description="Nombre de tubes reçus." sourceExpression="1" aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="Acheminement" displayName="Délai d'acheminement moyen (min)" description="Délai moyen entre le prélèvement et la réception au laboratoire." sourceProperty="DelaiAcheminementMin" aggregate="AVG" type="integer" formatString="#,##0"/>
  <measure name="NonConformes" displayName="Échantillons non conformes" description="Nombre de tubes non conformes à re-prélever." sourceExpression="$SELECT(%source.Conforme:0,1:1)" aggregate="SUM" type="integer" formatString="#,##0"/>
  <listing name="Detail" displayName="Détail" fieldList="Barcode AS &quot;Code-barres&quot;,Demande->Numero AS &quot;Demande&quot;,Tube AS &quot;Tube&quot;,DatePrelevement AS &quot;Prélèvement&quot;,DateReception AS &quot;Réception&quot;,Conforme AS &quot;Conforme&quot;,MotifNonConformite AS &quot;Motif&quot;,DelaiAcheminementMin AS &quot;Acheminement (min)&quot;"/>
</cube>
}

}
