/// Cube de la biobanque (table Labo_Banque.EchantillonBio).
/// Cube du laboratoire (espace de noms LABO) : lit les tables des applications par les mappings de packages et de globales ; chaque dimension, niveau et mesure porte une description (recherche en langage naturel).
Class Labo.BI.Biobanque Extends %DeepSee.CubeDefinition [ DependsOn = Labo.Banque.EchantillonBio, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" defaultListing="Detail" name="LaboBiobanque" displayName="Labo - Biobanque" description="Échantillons conservés en biobanque : un fait = un échantillon stocké. Collection, matériel, conteneur, statut (stocké, cédé, épuisé, détruit), volume disponible et nombre de décongélations. Axes : date de collecte, collection, matériel, conteneur, statut." sourceClass="Labo.Banque.EchantillonBio">
  <dimension name="Date" displayName="Date de collecte" description="Jour de collecte de l'échantillon." sourceProperty="DateCollecte" type="time" calendar="gregorian" hasAll="true" allCaption="Toutes les dates">
    <hierarchy name="H1">
      <level name="Annee" displayName="Année" description="Année civile." timeFunction="Year"/>
      <level name="Mois" displayName="Mois" description="Mois de l'année." timeFunction="MonthYear"/>
      <level name="Jour" displayName="Jour" description="Jour calendaire." timeFunction="DayMonthYear"/>
    </hierarchy>
  </dimension>
  <dimension name="Collection" displayName="Collection" description="Collection de la biobanque : oncologie, maladies rares, maladies infectieuses, cardiovasculaire, neurologie." type="data" hasAll="true" allCaption="Toutes les collections">
    <hierarchy name="H1">
      <level name="Collection" displayName="Collection" description="Collection de la biobanque : oncologie, maladies rares, maladies infectieuses, cardiovasculaire, neurologie." sourceExpression="%source.Collection.Nom"/>
    </hierarchy>
  </dimension>
  <dimension name="Materiel" displayName="Matériel biologique" description="Sérum, plasma, ADN, tissu ou urine." type="data" hasAll="true" allCaption="Tous les matériels">
    <hierarchy name="H1">
      <level name="Materiel" displayName="Matériel biologique" description="Sérum, plasma, ADN, tissu ou urine." sourceExpression="%source.Materiel"/>
    </hierarchy>
  </dimension>
  <dimension name="Conteneur" displayName="Conteneur de stockage" description="Congélateur, cuve d'azote ou chambre froide." type="data" hasAll="true" allCaption="Tous les conteneurs">
    <hierarchy name="H1">
      <level name="Conteneur" displayName="Conteneur de stockage" description="Congélateur, cuve d'azote ou chambre froide." sourceExpression='%source.Conteneur.Code_" ("_%source.Conteneur.Type_")"'/>
    </hierarchy>
  </dimension>
  <dimension name="Statut" displayName="Statut" description="Stocké, cédé, épuisé ou détruit." type="data" hasAll="true" allCaption="Tous les statuts">
    <hierarchy name="H1">
      <level name="Statut" displayName="Statut" description="Stocké, cédé, épuisé ou détruit." sourceExpression="%source.Statut"/>
    </hierarchy>
  </dimension>
  <measure name="Nb" displayName="Nombre d'échantillons" description="Nombre d'échantillons conservés ou cédés." sourceExpression="1" aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="Volume" displayName="Volume disponible (µL)" description="Volume total disponible en microlitres." sourceProperty="VolumeUL" aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="Decongelations" displayName="Décongélations moyennes" description="Nombre moyen de cycles de décongélation (qualité)." sourceProperty="NbDecongelations" aggregate="AVG" type="number" formatString="#,##0.00"/>
  <listing name="Detail" displayName="Détail" fieldList="Numero AS &quot;N° échantillon&quot;,Materiel AS &quot;Matériel&quot;,Boite AS &quot;Boîte&quot;,Position AS &quot;Position&quot;,VolumeUL AS &quot;Volume (µL)&quot;,DateCollecte AS &quot;Collecte&quot;,Statut AS &quot;Statut&quot;,NbDecongelations AS &quot;Décongélations&quot;"/>
</cube>
}

}
