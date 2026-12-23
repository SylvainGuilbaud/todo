/// Cube des variants génétiques (table Labo_Genet.Variant).
/// Cube du laboratoire (espace de noms LABO) : lit les tables des applications par les mappings de packages et de globales ; chaque dimension, niveau et mesure porte une description (recherche en langage naturel).
Class Labo.BI.Genetique Extends %DeepSee.CubeDefinition [ DependsOn = Labo.Genet.Variant, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" defaultListing="Detail" name="LaboGenetique" displayName="Labo - Variants génétiques" description="Variants détectés lors des analyses de génétique : un fait = un variant. Gène, classe de pathogénicité (1 bénin à 5 pathogène), zygotie, indication clinique, technique. Axes : date, gène, classe, indication, technique, zygotie." sourceClass="Labo.Genet.Variant">
  <dimension name="Date" displayName="Date" description="Jour de prélèvement de l'analyse." sourceExpression="%source.Analyse.JourPrelevement" type="time" calendar="gregorian" hasAll="true" allCaption="Toutes les dates">
    <hierarchy name="H1">
      <level name="Annee" displayName="Année" description="Année civile." timeFunction="Year"/>
      <level name="Mois" displayName="Mois" description="Mois de l'année." timeFunction="MonthYear"/>
      <level name="Jour" displayName="Jour" description="Jour calendaire." timeFunction="DayMonthYear"/>
    </hierarchy>
  </dimension>
  <dimension name="Gene" displayName="Gène" description="Symbole du gène porteur du variant (BRCA1, CFTR, TP53...)." type="data" hasAll="true" allCaption="Tous les gènes">
    <hierarchy name="H1">
      <level name="Gene" displayName="Gène" description="Symbole du gène porteur du variant (BRCA1, CFTR, TP53...)." sourceExpression="%source.Gene"/>
    </hierarchy>
  </dimension>
  <dimension name="Classe" displayName="Classe de pathogénicité" description="Classe 1 (bénin) à 5 (pathogène) ; 3 = signification inconnue." type="data" hasAll="true" allCaption="Toutes les classes">
    <hierarchy name="H1">
      <level name="Classe" displayName="Classe de pathogénicité" description="Classe 1 (bénin) à 5 (pathogène) ; 3 = signification inconnue." sourceExpression='"Classe "_%source.Classe'/>
    </hierarchy>
  </dimension>
  <dimension name="Zygotie" displayName="Zygotie" description="Hétérozygote, homozygote ou hémizygote." type="data" hasAll="true" allCaption="Toutes">
    <hierarchy name="H1">
      <level name="Zygotie" displayName="Zygotie" description="Hétérozygote, homozygote ou hémizygote." sourceExpression="%source.Zygotie"/>
    </hierarchy>
  </dimension>
  <dimension name="Indication" displayName="Indication clinique" description="Maladie rare, cancer héréditaire, prénatal, pharmacogénétique, déficience." type="data" hasAll="true" allCaption="Toutes les indications">
    <hierarchy name="H1">
      <level name="Indication" displayName="Indication clinique" description="Maladie rare, cancer héréditaire, prénatal, pharmacogénétique, déficience." sourceExpression="%source.Analyse.Indication"/>
    </hierarchy>
  </dimension>
  <dimension name="Technique" displayName="Technique" description="Caryotype, FISH, PCR, panel NGS, exome." type="data" hasAll="true" allCaption="Toutes les techniques">
    <hierarchy name="H1">
      <level name="Technique" displayName="Technique" description="Caryotype, FISH, PCR, panel NGS, exome." sourceExpression="%source.Analyse.Technique"/>
    </hierarchy>
  </dimension>
  <measure name="Nb" displayName="Nombre de variants" description="Nombre de variants détectés." sourceExpression="1" aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="Pathogenes" displayName="Variants pathogènes" description="Variants de classe 4 ou 5 (probablement pathogènes ou pathogènes)." sourceExpression="$SELECT(%source.Classe&gt;3:1,1:0)" aggregate="SUM" type="integer" formatString="#,##0"/>
  <listing name="Detail" displayName="Détail" fieldList="%ID AS &quot;N° variant&quot;,Gene AS &quot;Gène&quot;,Chromosome AS &quot;Chromosome&quot;,Position AS &quot;Position&quot;,HGVS AS &quot;HGVS&quot;,Classe AS &quot;Classe&quot;,Zygotie AS &quot;Zygotie&quot;"/>
</cube>
}

}
