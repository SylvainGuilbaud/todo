/// Cube Analytics qui croise la qualité de l'air et l'épidémiologie : <code>Sante.AirEpiWeek</code> (département × semaine × pathologie).
/// Construction : <code>scripts/build-cubes.sh</code> ; mise à jour incrémentale : <code>Sante.Cross:RefreshWeeks</code> (DSTIME).
Class Sante.Cube.AirEpi Extends %DeepSee.CubeDefinition [ DependsOn = Sante.AirEpiWeek, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee"
  name="SanteAirEpi"
  displayName="Santé - Air × épidémiologie"
  description="Qualité de l'air (indice ATMO, polluants Geod'air) croisée avec les passages aux urgences et actes SOS Médecins, par département, semaine et pathologie."
  owner="_SYSTEM"
  sourceClass="Sante.AirEpiWeek"
  nullReplacement="Non renseigné"
  countMeasureName="Lignes"
  countMeasureCaption="Nombre de lignes département × semaine × pathologie"
  defaultListing="Détail">

  <!-- Santé (tous âges) -->
  <measure name="TauxUrgences" displayName="Passages aux urgences (pour 100 000 passages)" sourceProperty="ErRate" aggregate="AVG" type="number" scale="1"/>
  <measure name="TauxHospit" displayName="Hospitalisations après urgences (pour 100 000 passages)" sourceProperty="AdmissionRate" aggregate="AVG" type="number" scale="1"/>
  <measure name="TauxSOS" displayName="Actes SOS Médecins (pour 100 000 actes)" sourceProperty="SosRate" aggregate="AVG" type="number" scale="1"/>
  <measure name="TauxUrgencesMax" displayName="Pic de passages aux urgences (pour 100 000)" sourceProperty="ErRate" aggregate="MAX" type="number" scale="1"/>

  <!-- Air : indice ATMO et concentrations -->
  <measure name="IndiceAtmo" displayName="Indice ATMO moyen (1 bon - 6 extrêmement mauvais)" sourceProperty="AtmoIndexAvg" aggregate="AVG" type="number" scale="2"/>
  <measure name="IndiceAtmoMax" displayName="Indice ATMO maximal" sourceProperty="AtmoIndexMax" aggregate="MAX" type="integer"/>
  <measure name="PartDegradee" displayName="Communes à l'air dégradé ou pire (%)" sourceProperty="AtmoDegradedPct" aggregate="AVG" type="number" scale="1"/>
  <measure name="NO2" displayName="NO2 moyen (µg/m3)" sourceProperty="NO2Avg" aggregate="AVG" type="number" scale="1"/>
  <measure name="O3" displayName="O3 moyen (µg/m3)" sourceProperty="O3Avg" aggregate="AVG" type="number" scale="1"/>
  <measure name="PM10" displayName="PM10 moyen (µg/m3)" sourceProperty="PM10Avg" aggregate="AVG" type="number" scale="1"/>
  <measure name="PM25" displayName="PM2.5 moyen (µg/m3)" sourceProperty="PM25Avg" aggregate="AVG" type="number" scale="1"/>
  <measure name="SO2" displayName="SO2 moyen (µg/m3)" sourceProperty="SO2Avg" aggregate="AVG" type="number" scale="1"/>

  <!-- Temps : année > mois > semaine (lundi) -->
  <dimension name="Date" displayName="Date" sourceProperty="WeekStart" type="time" calendar="gregorian" hasAll="true" allCaption="Toutes les dates">
    <hierarchy name="H1">
      <level name="Annee" displayName="Année" timeFunction="Year"/>
      <level name="Mois" displayName="Mois" timeFunction="MonthYear"/>
      <level name="Semaine" displayName="Semaine (lundi)" timeFunction="DayMonthYear"/>
    </hierarchy>
  </dimension>
  <dimension name="MoisAnnee" displayName="Mois de l'année" sourceProperty="WeekStart" type="time" calendar="gregorian" hasAll="true" allCaption="Tous les mois">
    <hierarchy name="H1">
      <level name="MoisDeLAnnee" displayName="Mois" timeFunction="MonthNumber"/>
    </hierarchy>
  </dimension>

  <!-- Pathologie : respiratoires ou non -->
  <dimension name="Pathologie" displayName="Pathologie" hasAll="true" allCaption="Toutes les pathologies">
    <hierarchy name="H1">
      <level name="Pathologie" displayName="Pathologie" sourceProperty="Pathology.Name"/>
    </hierarchy>
  </dimension>

  <!-- Géographie : région > département -->
  <dimension name="Geographie" displayName="Géographie" hasAll="true" allCaption="Toute la France">
    <hierarchy name="H1">
      <level name="Region" displayName="Région" sourceProperty="Department.Region.Name"/>
      <level name="Departement" displayName="Département" sourceProperty="Department.Name"/>
    </hierarchy>
  </dimension>

  <listing name="Détail" displayName="Détail département × semaine" disabled="false"
    fieldList="Department-&gt;Name AS Departement,%EXTERNAL(WeekStart) AS Semaine,Pathology-&gt;Name AS Pathologie,ErRate AS Urgences,AdmissionRate AS Hospit,SosRate AS SOS,AtmoIndexAvg AS IndiceAtmo,PM10Avg AS PM10,PM25Avg AS PM25,NO2Avg AS NO2,O3Avg AS O3"
    orderBy="WeekStart DESC"/>

</cube>
}

}
