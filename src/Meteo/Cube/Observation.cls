/// Cube Analytics sur les observations quotidiennes (Météo-France et NOAA GHCN) : <code>Meteo.Observation</code>.
/// Les dimensions géographiques remontent par les références du modèle (Station -> Department -> Region -> Country).
/// Construction : <code>scripts/build-cubes.sh</code>, puis Analyseur : cube « MeteoObservation ».
Class Meteo.Cube.Observation Extends %DeepSee.CubeDefinition [ DependsOn = Meteo.Observation, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee"
  name="MeteoObservation"
  displayName="Météo - Observations quotidiennes"
  description="Une observation par station et par jour : précipitations, températures minimale, maximale et moyenne, vent."
  owner="_SYSTEM"
  sourceClass="Meteo.Observation"
  nullReplacement="Non renseigné"
  countMeasureName="Observations"
  countMeasureCaption="Nombre d'observations"
  defaultListing="Détail">

  <!-- Mesures : moyennes, extrêmes et cumuls -->
  <measure name="TempMax" displayName="Température max moyenne (°C)" sourceProperty="TempMax" aggregate="AVG" type="number" scale="1"/>
  <measure name="TempMin" displayName="Température min moyenne (°C)" sourceProperty="TempMin" aggregate="AVG" type="number" scale="1"/>
  <measure name="TempMoy" displayName="Température moyenne (°C)" sourceProperty="TempAvg" aggregate="AVG" type="number" scale="1"/>
  <measure name="TempMaxRecord" displayName="Température max record (°C)" sourceProperty="TempMax" aggregate="MAX" type="number" scale="1"/>
  <measure name="TempMinRecord" displayName="Température min record (°C)" sourceProperty="TempMin" aggregate="MIN" type="number" scale="1"/>
  <measure name="Precipitations" displayName="Précipitations cumulées (mm)" sourceProperty="PrecipMm" aggregate="SUM" type="number" scale="1"/>
  <measure name="PrecipitationsMoy" displayName="Précipitations moyennes par jour (mm)" sourceProperty="PrecipMm" aggregate="AVG" type="number" scale="1"/>
  <measure name="Vent" displayName="Vent moyen (m/s)" sourceProperty="WindAvg" aggregate="AVG" type="number" scale="1"/>
  <measure name="Population" displayName="Population de la ville" sourceProperty="Station.City.Population" aggregate="AVG" type="integer"/>
  <!-- Coordonnées de la ville de la station (moyenne sur une ville = sa valeur) : positionnement sur la carte de l'application map-ui -->
  <measure name="Latitude" displayName="Latitude de la ville" sourceProperty="Station.City.Latitude" aggregate="AVG" type="number" scale="5"/>
  <measure name="Longitude" displayName="Longitude de la ville" sourceProperty="Station.City.Longitude" aggregate="AVG" type="number" scale="5"/>

  <!-- Temps : année > mois > jour, et mois de l'année pour comparer les saisons d'une année à l'autre -->
  <dimension name="Date" displayName="Date" sourceProperty="ObsDate" type="time" calendar="gregorian" hasAll="true" allCaption="Toutes les dates">
    <hierarchy name="H1">
      <level name="Annee" displayName="Année" timeFunction="Year"/>
      <level name="Mois" displayName="Mois" timeFunction="MonthYear"/>
      <level name="Jour" displayName="Jour" timeFunction="DayMonthYear"/>
    </hierarchy>
  </dimension>
  <dimension name="MoisAnnee" displayName="Mois de l'année" sourceProperty="ObsDate" type="time" calendar="gregorian" hasAll="true" allCaption="Tous les mois">
    <hierarchy name="H1">
      <level name="MoisDeLAnnee" displayName="Mois" timeFunction="MonthNumber"/>
    </hierarchy>
  </dimension>

  <!-- Géographie : pays > région > département > ville > station (références Station->...) -->
  <dimension name="Geographie" displayName="Géographie" hasAll="true" allCaption="Monde">
    <hierarchy name="H1">
      <level name="Pays" displayName="Pays" sourceProperty="Station.Country.Name"/>
      <level name="Region" displayName="Région" sourceProperty="Station.Department.Region.Name"/>
      <level name="Departement" displayName="Département" sourceProperty="Station.Department.Name"/>
      <level name="Ville" displayName="Ville" sourceProperty="Station.City.Name"/>
      <level name="Station" displayName="Station" sourceExpression="%source.Station.Name_&quot; (&quot;_%source.Station.StationId_&quot;)&quot;"/>
    </hierarchy>
  </dimension>

  <dimension name="Source" displayName="Source des données" hasAll="true" allCaption="Toutes les sources">
    <hierarchy name="H1">
      <level name="Source" displayName="Source" sourceProperty="Station.Source.Name"/>
    </hierarchy>
  </dimension>

  <listing name="Détail" displayName="Détail des observations" disabled="false"
    fieldList="Station-&gt;Name AS Station,%EXTERNAL(ObsDate) AS Jour,PrecipMm AS Precipitations,TempMin,TempMax,TempAvg AS TempMoy,WindAvg AS Vent,Created"
    orderBy="ObsDate DESC"/>

</cube>
}

}
