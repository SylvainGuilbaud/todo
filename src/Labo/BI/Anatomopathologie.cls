/// Cube d'anatomie pathologique et de pathologie numérique (table Labo_Anapath.Lame).
/// Cube du laboratoire (espace de noms LABO) : lit les tables des applications par les mappings de packages et de globales ; chaque dimension, niveau et mesure porte une description (recherche en langage naturel).
Class Labo.BI.Anatomopathologie Extends %DeepSee.CubeDefinition [ DependsOn = Labo.Anapath.Lame, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" defaultListing="Detail" name="LaboAnapath" displayName="Labo - Anatomie et cytologie pathologiques" description="Lames d'anatomie et cytologie pathologiques : un fait = une lame. Coloration, numérisation (pathologie numérique), taille d'image, organe, type d'examen, conclusion du dossier. Axes : date de coloration, coloration, organe, type d'examen, conclusion, numérisation." sourceClass="Labo.Anapath.Lame">
  <dimension name="Date" displayName="Date de coloration" description="Jour de coloration de la lame (conversion par jour, mois, année)." sourceExpression="$ZDATEH($EXTRACT(%source.DateColoration,1,10),3)" type="time" calendar="gregorian" hasAll="true" allCaption="Toutes les dates">
    <hierarchy name="H1">
      <level name="Annee" displayName="Année" description="Année civile." timeFunction="Year"/>
      <level name="Mois" displayName="Mois" description="Mois de l'année." timeFunction="MonthYear"/>
      <level name="Jour" displayName="Jour" description="Jour calendaire." timeFunction="DayMonthYear"/>
    </hierarchy>
  </dimension>
  <dimension name="Coloration" displayName="Coloration" description="Coloration de la lame : HES (standard), immunohistochimie, PAS, Giemsa, Papanicolaou." type="data" hasAll="true" allCaption="Toutes les colorations">
    <hierarchy name="H1">
      <level name="Coloration" displayName="Coloration" description="Coloration de la lame : HES (standard), immunohistochimie, PAS, Giemsa, Papanicolaou." sourceExpression="%source.Coloration"/>
    </hierarchy>
  </dimension>
  <dimension name="Numerisation" displayName="Numérisation" description="Lame numérisée (pathologie numérique) ou non." type="data" hasAll="true" allCaption="Toutes">
    <hierarchy name="H1">
      <level name="Numerisation" displayName="Numérisation" description="Lame numérisée (pathologie numérique) ou non." sourceExpression='$SELECT(%source.Numerisee:"Numérisée",1:"Non numérisée")'/>
    </hierarchy>
  </dimension>
  <dimension name="Organe" displayName="Organe" description="Organe prélevé : sein, poumon, côlon, prostate, peau, col de l'utérus, thyroïde, ganglion..." type="data" hasAll="true" allCaption="Tous les organes">
    <hierarchy name="H1">
      <level name="Organe" displayName="Organe" description="Organe prélevé : sein, poumon, côlon, prostate, peau, col de l'utérus, thyroïde, ganglion..." sourceExpression="%source.Bloc.Dossier.Organe"/>
    </hierarchy>
  </dimension>
  <dimension name="TypeExamen" displayName="Type d'examen" description="Biopsie, pièce opératoire, cytologie, examen extemporané." type="data" hasAll="true" allCaption="Tous les types">
    <hierarchy name="H1">
      <level name="TypeExamen" displayName="Type d'examen" description="Biopsie, pièce opératoire, cytologie, examen extemporané." sourceExpression="%source.Bloc.Dossier.TypeExamen"/>
    </hierarchy>
  </dimension>
  <dimension name="Conclusion" displayName="Conclusion" description="Conclusion diagnostique du dossier : normal, bénin, lésion précancéreuse, malin, non concluant." type="data" hasAll="true" allCaption="Toutes les conclusions">
    <hierarchy name="H1">
      <level name="Conclusion" displayName="Conclusion" description="Conclusion diagnostique du dossier : normal, bénin, lésion précancéreuse, malin, non concluant." sourceExpression='$SELECT(%source.Bloc.Dossier.Conclusion="":"(en cours)",1:%source.Bloc.Dossier.Conclusion)'/>
    </hierarchy>
  </dimension>
  <dimension name="Etablissement" displayName="Établissement préleveur" description="Établissement de santé ou structure de soins (hôpital, clinique, laboratoire de ville) : type puis nom." type="data" hasAll="true" allCaption="Tous les établissements">
    <hierarchy name="H1">
      <level name="TypeEtab" displayName="Type d'établissement" description="CHU, CH, CLINIQUE, LABO_PRIVE, EHPAD." sourceExpression="%source.Bloc.Dossier.Etablissement.Type"/>
      <level name="Etablissement" displayName="Établissement" description="Nom de l'établissement." sourceExpression="%source.Bloc.Dossier.Etablissement.Nom"/>
    </hierarchy>
  </dimension>
  <measure name="Nb" displayName="Nombre de lames" description="Nombre de lames préparées." sourceExpression="1" aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="Numerisees" displayName="Lames numérisées" description="Nombre de lames numérisées (images consultables à l'écran)." sourceExpression="$SELECT(%source.Numerisee:1,1:0)" aggregate="SUM" type="integer" formatString="#,##0"/>
  <measure name="TailleMo" displayName="Taille d'image moyenne (Mo)" description="Taille moyenne des images numériques en mégaoctets." sourceProperty="TailleMo" aggregate="AVG" type="integer" formatString="#,##0"/>
  <listing name="Detail" displayName="Détail" fieldList="Code AS &quot;Lame&quot;,Coloration AS &quot;Coloration&quot;,Numerisee AS &quot;Numérisée&quot;,ResolutionMicrons AS &quot;Résolution (µm)&quot;,TailleMo AS &quot;Taille (Mo)&quot;,DateColoration AS &quot;Coloration (date)&quot;"/>
</cube>
}

}
