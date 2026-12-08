/// Cube Analytics sur les températures par ville : <code>Meteo.Temperature</code>
/// (historique des fichiers <code>OBSERVATION</code> et prévisions <code>FORECAST</code> de la production TodoMeteo).
/// Les dimensions géographiques remontent par les références du modèle (City -> Department -> Region -> Country).
/// Construction : <code>scripts/build-cubes.sh</code>, puis Analyseur : cube « MeteoTemperature ».
Class Meteo.Cube.Temperature Extends %DeepSee.CubeDefinition [ DependsOn = Meteo.Temperature, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee"
  name="MeteoTemperature"
  displayName="Météo - Températures par ville"
  description="Historique (OBSERVATION) et prévisions (FORECAST) de température par ville et par jour."
  owner="_SYSTEM"
  sourceClass="Meteo.Temperature"
  nullReplacement="Non renseigné"
  countMeasureName="Lignes"
  countMeasureCaption="Nombre de lignes ville × jour"
  defaultListing="Détail">

  <measure name="TempMax" displayName="Température max moyenne (°C)" sourceProperty="TempMax" aggregate="AVG" type="number" scale="1"/>
  <measure name="TempMin" displayName="Température min moyenne (°C)" sourceProperty="TempMin" aggregate="AVG" type="number" scale="1"/>
  <measure name="TempMoy" displayName="Température moyenne (°C)" sourceProperty="TempMean" aggregate="AVG" type="number" scale="2"/>
  <measure name="TempMaxRecord" displayName="Température max record (°C)" sourceProperty="TempMax" aggregate="MAX" type="number" scale="1"/>
  <measure name="TempMinRecord" displayName="Température min record (°C)" sourceProperty="TempMin" aggregate="MIN" type="number" scale="1"/>
  <measure name="TempCourante" displayName="Température à la collecte (°C)" sourceProperty="CurrentTemp" aggregate="AVG" type="number" scale="1"/>
  <measure name="Population" displayName="Population de la ville" sourceProperty="City.Population" aggregate="AVG" type="integer"/>
  <!-- Coordonnées de la ville (moyenne sur une ville = sa valeur) : positionnement des villes sur la carte de l'application map-ui -->
  <measure name="Latitude" displayName="Latitude de la ville" sourceProperty="City.Latitude" aggregate="AVG" type="number" scale="5"/>
  <measure name="Longitude" displayName="Longitude de la ville" sourceProperty="City.Longitude" aggregate="AVG" type="number" scale="5"/>

  <!-- Origine : OBSERVATION (fichiers) ou FORECAST (production) -->
  <dimension name="Origine" displayName="Origine" sourceProperty="Origin" hasAll="true" allCaption="Toutes les origines">
    <hierarchy name="H1">
      <level name="Origine" displayName="Origine"/>
    </hierarchy>
  </dimension>

  <!-- Jour concerné : année > mois > jour, et mois de l'année -->
  <dimension name="Date" displayName="Date" sourceProperty="ForecastDate" type="time" calendar="gregorian" hasAll="true" allCaption="Toutes les dates">
    <hierarchy name="H1">
      <level name="Annee" displayName="Année" timeFunction="Year"/>
      <level name="Mois" displayName="Mois" timeFunction="MonthYear"/>
      <level name="Jour" displayName="Jour" timeFunction="DayMonthYear"/>
    </hierarchy>
  </dimension>
  <dimension name="MoisAnnee" displayName="Mois de l'année" sourceProperty="ForecastDate" type="time" calendar="gregorian" hasAll="true" allCaption="Tous les mois">
    <hierarchy name="H1">
      <level name="MoisDeLAnnee" displayName="Mois" timeFunction="MonthNumber"/>
    </hierarchy>
  </dimension>

  <!-- Collecte : jour puis heure (prévisions de la production ; l'historique porte l'instant de son chargement) -->
  <dimension name="Collecte" displayName="Collecte" sourceProperty="RunAt" type="time" calendar="gregorian" hasAll="true" allCaption="Toutes les collectes">
    <hierarchy name="H1">
      <level name="JourCollecte" displayName="Jour de collecte" timeFunction="DayMonthYear"/>
      <level name="HeureCollecte" displayName="Heure de collecte" timeFunction="HourNumber"/>
    </hierarchy>
  </dimension>

  <!-- Géographie : pays > région > département > ville (références City->...) -->
  <dimension name="Geographie" displayName="Géographie" hasAll="true" allCaption="Tous les lieux">
    <hierarchy name="H1">
      <level name="Pays" displayName="Pays" sourceProperty="City.Department.Region.Country.Name"/>
      <level name="Region" displayName="Région" sourceProperty="City.Department.Region.Name"/>
      <level name="Departement" displayName="Département" sourceProperty="City.Department.Name"/>
      <level name="Ville" displayName="Ville" sourceProperty="City.Name"/>
    </hierarchy>
  </dimension>

  <listing name="Détail" displayName="Détail des températures" disabled="false"
    fieldList="City-&gt;Name AS Ville,%EXTERNAL(ForecastDate) AS Jour,Origin AS Origine,TempMax,TempMin,TempMean AS TempMoy,CurrentTemp AS TempCourante,RunAt AS Collecte,Created"
    orderBy="ForecastDate DESC"/>

</cube>
}

}
