/// Cube des stocks du distributeur (un mouvement de stock = un fait) : entrées, sorties et stock net par produit, laboratoire, agence et période.
/// Le stock net est la somme des quantités signées (l'inventaire initial est le premier mouvement). Tenu à jour en temps réel par les triggers (<class>Pharma.CubeSync</class>).
Class Pharma.Cube.Stocks Extends %DeepSee.CubeDefinition [ DependsOn = Pharma.MouvementStock, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="PharmaStocks" displayName="Pharma - Stocks" description="Mouvements de stock par entrepôt : réceptions, expéditions, stock net et valorisation." sourceClass="Pharma.MouvementStock" nullReplacement="Non renseigné" countMeasureName="Mouvements" countMeasureCaption="Mouvements de stock" defaultListing="Détail">
  <dimension name="Date" displayName="Date du mouvement" sourceProperty="DateMvt" type="time" calendar="gregorian" hasAll="true" allCaption="Toutes les dates">
    <hierarchy name="H1">
      <level name="Annee" displayName="Année" timeFunction="Year"/>
      <level name="Mois" displayName="Mois" timeFunction="MonthYear"/>
      <level name="Jour" displayName="Jour" timeFunction="DayMonthYear"/>
    </hierarchy>
  </dimension>
  <dimension name="Heure" displayName="Heure du mouvement" type="data" hasAll="true" allCaption="Toutes les heures">
    <hierarchy name="H1">
      <level name="Heure" displayName="Heure" sourceExpression="$EXTRACT(%source.DateHeure,12,13)_&quot;h&quot;"/>
      <level name="HeureMinute" displayName="Heure:minute" sourceExpression="$EXTRACT(%source.DateHeure,12,16)"/>
    </hierarchy>
  </dimension>
  <dimension name="Produit" displayName="Produit" type="data" hasAll="true" allCaption="Tous les produits">
    <hierarchy name="H1">
      <level name="ATC1" displayName="Classe thérapeutique (ATC)" sourceExpression="%source.Produit.ATC1Libelle"/>
      <level name="Molecule" displayName="Molécule (DCI)" sourceExpression="%source.Produit.DCI"/>
      <level name="Produit" displayName="Produit" sourceExpression="%source.Produit.Nom"/>
    </hierarchy>
  </dimension>
  <dimension name="Laboratoire" displayName="Laboratoire" type="data" hasAll="true" allCaption="Tous les laboratoires">
    <hierarchy name="H1">
      <level name="Laboratoire" displayName="Laboratoire" sourceExpression="%source.Produit.Laboratoire.Nom"/>
    </hierarchy>
  </dimension>
  <dimension name="Entrepot" displayName="Agence" type="data" hasAll="true" allCaption="Toutes les agences">
    <hierarchy name="H1">
      <level name="Region" displayName="Région" sourceExpression="%source.Entrepot.Region"/>
      <level name="Entrepot" displayName="Agence" sourceExpression="%source.Entrepot.Nom"/>
    </hierarchy>
  </dimension>
  <dimension name="TypeMvt" displayName="Type de mouvement" type="data" hasAll="true" allCaption="Tous les types">
    <hierarchy name="H1">
      <level name="Type" displayName="Type" sourceProperty="Type"/>
    </hierarchy>
  </dimension>
  <dimension name="Froid" displayName="Conservation" type="data" hasAll="true" allCaption="Toutes les conservations">
    <hierarchy name="H1">
      <level name="Froid" displayName="Conservation" sourceExpression="$SELECT(%source.Produit.Froid:&quot;Chaîne du froid&quot;,1:&quot;Ambiante&quot;)"/>
    </hierarchy>
  </dimension>
  <measure name="StockNet" displayName="Stock net (boîtes)" sourceProperty="Quantite" aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="Entrees" displayName="Entrées (boîtes)" sourceProperty="QteEntree" aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="Sorties" displayName="Sorties (boîtes)" sourceProperty="QteSortie" aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="Valeur" displayName="Valeur nette (€)" sourceProperty="Valeur" aggregate="SUM" type="number" formatString="#,##0"/>
  <listing name="Détail" displayName="Détail" fieldList="%ID AS &quot;N° mouvement&quot;,DateHeure AS &quot;Date et heure&quot;,Type AS &quot;Type&quot;,Session AS &quot;Session trace&quot;,Entrepot AS &quot;N° agence&quot;,Entrepot-&gt;Code AS &quot;Code agence&quot;,Entrepot-&gt;Nom AS &quot;Agence&quot;,Entrepot-&gt;Region AS &quot;Région&quot;,Produit AS &quot;N° produit&quot;,Produit-&gt;CIP13 AS &quot;CIP13&quot;,Produit-&gt;Nom AS &quot;Produit&quot;,Produit-&gt;DCI AS &quot;DCI&quot;,Produit-&gt;ATC1Libelle AS &quot;Classe thérapeutique&quot;,Produit-&gt;Forme AS &quot;Forme&quot;,Produit-&gt;Laboratoire-&gt;Nom AS &quot;Laboratoire&quot;,Produit-&gt;Froid AS &quot;Chaîne du froid&quot;,Quantite AS &quot;Quantité&quot;,QteEntree AS &quot;Qté entrée&quot;,QteSortie AS &quot;Qté sortie&quot;,Valeur AS &quot;Valeur €&quot;,Lot AS &quot;Lot&quot;,Peremption AS &quot;Péremption&quot;" orderBy="DateHeure DESC"/>
</cube>
}

}
