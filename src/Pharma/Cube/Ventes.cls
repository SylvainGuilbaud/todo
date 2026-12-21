/// Cube des ventes du distributeur (une ligne de commande = un fait). Tenu à jour en temps réel par les triggers (<class>Pharma.CubeSync</class>) :
/// chaque commande des simulateurs, et chaque changement de statut, apparaît immédiatement dans les tableaux de bord.
/// Construction : <code>scripts/build-cubes.sh</code> (adapter au namespace PHARMA) ou <code>Pharma.Seed:Run</code>.
Class Pharma.Cube.Ventes Extends %DeepSee.CubeDefinition [ DependsOn = Pharma.LigneCommande, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="PharmaVentes" displayName="Pharma - Ventes" description="Lignes de commande des pharmacies : chiffre d'affaires, quantités, produits, laboratoires, pharmacies, canaux." sourceClass="Pharma.LigneCommande" nullReplacement="Non renseigné" countMeasureName="Lignes" countMeasureCaption="Lignes de commande" defaultListing="Détail">
  <dimension name="Date" displayName="Date de commande" sourceProperty="DateCommande" type="time" calendar="gregorian" hasAll="true" allCaption="Toutes les dates">
    <hierarchy name="H1">
      <level name="Annee" displayName="Année" timeFunction="Year"/>
      <level name="Mois" displayName="Mois" timeFunction="MonthYear"/>
      <level name="Jour" displayName="Jour" timeFunction="DayMonthYear"/>
    </hierarchy>
  </dimension>
  <dimension name="Heure" displayName="Heure de commande" type="data" hasAll="true" allCaption="Toutes les heures">
    <hierarchy name="H1">
      <level name="Heure" displayName="Heure" sourceExpression="$EXTRACT(%source.Commande.DateHeure,12,13)_&quot;h&quot;"/>
      <level name="HeureMinute" displayName="Heure:minute" sourceExpression="$EXTRACT(%source.Commande.DateHeure,12,16)"/>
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
  <dimension name="Type" displayName="Type de produit" type="data" hasAll="true" allCaption="Tous les types">
    <hierarchy name="H1">
      <level name="Type" displayName="Type" sourceExpression="$SELECT(%source.Produit.Generique:&quot;Générique&quot;,1:&quot;Princeps&quot;)"/>
    </hierarchy>
    <hierarchy name="H2">
      <level name="Froid" displayName="Conservation" sourceExpression="$SELECT(%source.Produit.Froid:&quot;Chaîne du froid&quot;,1:&quot;Ambiante&quot;)"/>
    </hierarchy>
  </dimension>
  <dimension name="Pharmacie" displayName="Pharmacie" type="data" hasAll="true" allCaption="Toutes les pharmacies">
    <hierarchy name="H1">
      <level name="Region" displayName="Région" sourceExpression="%source.Commande.Pharmacie.Region"/>
      <level name="Departement" displayName="Département" sourceExpression="%source.Commande.Pharmacie.Departement"/>
      <level name="Pharmacie" displayName="Pharmacie" sourceExpression="%source.Commande.Pharmacie.Nom_&quot; (&quot;_%source.Commande.Pharmacie.Ville_&quot;)&quot;"/>
    </hierarchy>
  </dimension>
  <dimension name="Groupement" displayName="Groupement" type="data" hasAll="true" allCaption="Tous les groupements">
    <hierarchy name="H1">
      <level name="Groupement" displayName="Groupement" sourceExpression="%source.Commande.Pharmacie.Groupement"/>
    </hierarchy>
  </dimension>
  <dimension name="Entrepot" displayName="Agence" type="data" hasAll="true" allCaption="Toutes les agences">
    <hierarchy name="H1">
      <level name="Entrepot" displayName="Agence" sourceExpression="%source.Commande.Entrepot.Nom"/>
    </hierarchy>
  </dimension>
  <dimension name="Canal" displayName="Canal de commande" type="data" hasAll="true" allCaption="Tous les canaux">
    <hierarchy name="H1">
      <level name="Canal" displayName="Canal" sourceExpression="%source.Commande.Canal"/>
    </hierarchy>
  </dimension>
  <dimension name="Statut" displayName="Statut de la commande" type="data" hasAll="true" allCaption="Tous les statuts">
    <hierarchy name="H1">
      <level name="Statut" displayName="Statut" sourceExpression="%source.Commande.Statut"/>
    </hierarchy>
  </dimension>
  <measure name="CA" displayName="CA HT (€)" sourceProperty="MontantHT" aggregate="SUM" type="number" formatString="#,##0.00"/>
  <measure name="Quantite" displayName="Boîtes" sourceProperty="Quantite" aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="Remise" displayName="Remise moyenne (%)" sourceProperty="Remise" aggregate="AVG" type="number" formatString="0.0"/>
  <measure name="PrixMoyen" displayName="Prix unitaire moyen (€)" sourceProperty="PrixUnitaire" aggregate="AVG" type="number" formatString="#,##0.00"/>
  <listing name="Détail" displayName="Détail" fieldList="Commande AS &quot;N° commande&quot;,Commande-&gt;DateHeure AS &quot;Date et heure&quot;,Commande-&gt;Canal AS &quot;Canal&quot;,Commande-&gt;Statut AS &quot;Statut&quot;,Commande-&gt;MajStatut AS &quot;Maj statut&quot;,Commande-&gt;Session AS &quot;Session trace&quot;,Commande-&gt;Pharmacie AS &quot;N° pharmacie&quot;,Commande-&gt;Pharmacie-&gt;Nom AS &quot;Pharmacie&quot;,Commande-&gt;Pharmacie-&gt;Ville AS &quot;Ville&quot;,Commande-&gt;Pharmacie-&gt;Departement AS &quot;Département&quot;,Commande-&gt;Pharmacie-&gt;Region AS &quot;Région&quot;,Commande-&gt;Pharmacie-&gt;Groupement AS &quot;Groupement&quot;,Commande-&gt;Entrepot-&gt;Nom AS &quot;Agence&quot;,Produit AS &quot;N° produit&quot;,Produit-&gt;CIP13 AS &quot;CIP13&quot;,Produit-&gt;Nom AS &quot;Produit&quot;,Produit-&gt;DCI AS &quot;DCI&quot;,Produit-&gt;ATC AS &quot;ATC&quot;,Produit-&gt;ATC1Libelle AS &quot;Classe thérapeutique&quot;,Produit-&gt;Forme AS &quot;Forme&quot;,Produit-&gt;Laboratoire-&gt;Nom AS &quot;Laboratoire&quot;,Produit-&gt;Generique AS &quot;Générique&quot;,Produit-&gt;Rembourse AS &quot;Remboursé&quot;,Produit-&gt;Froid AS &quot;Chaîne du froid&quot;,Produit-&gt;PrixFabricant AS &quot;Prix fabricant&quot;,Quantite AS &quot;Boîtes&quot;,PrixUnitaire AS &quot;Prix unitaire&quot;,Remise AS &quot;Remise %&quot;,MontantHT AS &quot;CA HT&quot;" orderBy="Commande-&gt;DateHeure DESC,Commande DESC"/>
</cube>
}

}
