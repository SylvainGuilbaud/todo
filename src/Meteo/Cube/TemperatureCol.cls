/// Cube Analytics sur les températures par ville : <code>Meteo.Temperature</code> — jumeau à stockage colonne (<class>Meteo.TemperatureCol</class>), mêmes dimensions et mesures que le cube MeteoTemperature.
/// (historique des fichiers <code>OBSERVATION</code> et prévisions <code>FORECAST</code> de la production TodoMeteo).
/// Les dimensions géographiques remontent par les références du modèle (City -> Department -> Region -> Country).
/// Construction : <code>scripts/build-cubes.sh</code>, puis Analyseur : cube « MeteoTemperatureCol ».
Class Meteo.Cube.TemperatureCol Extends %DeepSee.CubeDefinition [ DependsOn = Meteo.TemperatureCol, ProcedureBlock ]
{

/// Cube definition from Architect.
XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="MeteoTemperatureCol" displayName="Météo - Températures par ville (stockage colonne)" description="Historique (OBSERVATION) et prévisions (FORECAST) de température par ville et par jour." disabled="false" abstract="false" sourceClass="Meteo.TemperatureCol" owner="_SYSTEM" namedFactNums="true" nullReplacement="Non renseigné" countMeasureName="Lignes" countMeasureCaption="Nombre de lignes ville × jour" bucketSize="8" bitmapChunkInMemory="false" defaultListing="Détail" precompute="0" disableListingGroups="false" enableSqlRestrict="false">
  <dimension name="Origine" displayName="Origine" disabled="false" hasAll="true" allCaption="Toutes les origines" sourceProperty="Origin" type="data" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Origine" displayName="Origine" disabled="false" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="2">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="Date" displayName="Date" disabled="false" hasAll="true" allCaption="Toutes les dates" sourceProperty="ForecastDate" type="time" calendar="gregorian" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Annee" displayName="Année" disabled="false" timeFunction="Year" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="3">
      </level>
      <level name="Mois" displayName="Mois" disabled="false" timeFunction="MonthYear" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="4">
      </level>
      <level name="Jour" displayName="Jour" disabled="false" timeFunction="DayMonthYear" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="5">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="MoisAnnee" displayName="Mois de l&apos;année" disabled="false" hasAll="true" allCaption="Tous les mois" sourceProperty="ForecastDate" type="time" calendar="gregorian" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="MoisDeLAnnee" displayName="Mois" disabled="false" timeFunction="MonthNumber" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="6">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="Collecte" displayName="Collecte" disabled="false" hasAll="true" allCaption="Toutes les collectes" sourceProperty="RunAt" type="time" calendar="gregorian" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="JourCollecte" displayName="Jour de collecte" disabled="false" timeFunction="DayMonthYear" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="7">
      </level>
      <level name="HeureCollecte" displayName="Heure de collecte" disabled="false" timeFunction="HourNumber" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="8">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="Geographie" displayName="Géographie" disabled="false" hasAll="true" allCaption="Tous les lieux" type="data" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Pays" displayName="Pays" disabled="false" sourceProperty="City.Department.Region.Country.Name" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="9">
      </level>
      <level name="Region" displayName="Région" disabled="false" sourceProperty="City.Department.Region.Name" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="10">
      </level>
      <level name="Departement" displayName="Département" disabled="false" sourceProperty="City.Department.Name" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="11">
      </level>
      <level name="Ville" displayName="Ville" disabled="false" sourceProperty="City.Name" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="12">
      </level>
    </hierarchy>
  </dimension>
  <measure name="TempMax" displayName="Température max moyenne (°C)" disabled="false" sourceProperty="TempMax" aggregate="AVG" type="number" scale="1" hidden="false" searchable="false" factNumber="1">
  </measure>
  <measure name="TempMin" displayName="Température min moyenne (°C)" disabled="false" sourceProperty="TempMin" aggregate="AVG" type="number" scale="1" hidden="false" searchable="false" factNumber="2">
  </measure>
  <measure name="TempMoy" displayName="Température moyenne (°C)" disabled="false" sourceProperty="TempMean" aggregate="AVG" type="number" scale="2" hidden="false" searchable="false" factNumber="3">
  </measure>
  <measure name="TempMaxRecord" displayName="Température max record (°C)" disabled="false" sourceProperty="TempMax" aggregate="MAX" type="number" scale="1" hidden="false" searchable="false" factNumber="1">
  </measure>
  <measure name="TempMinRecord" displayName="Température min record (°C)" disabled="false" sourceProperty="TempMin" aggregate="MIN" type="number" scale="1" hidden="false" searchable="false" factNumber="2">
  </measure>
  <measure name="TempCourante" displayName="Température à la collecte (°C)" disabled="false" sourceProperty="CurrentTemp" aggregate="AVG" type="number" scale="1" hidden="false" searchable="false" factNumber="4">
  </measure>
  <measure name="Population" displayName="Population de la ville" disabled="false" sourceProperty="City.Population" aggregate="AVG" type="integer" hidden="false" searchable="false" factNumber="5">
  </measure>
  <measure name="Latitude" displayName="Latitude de la ville" disabled="false" sourceProperty="City.Latitude" aggregate="AVG" type="number" scale="5" hidden="false" searchable="false" factNumber="6">
  </measure>
  <measure name="Longitude" displayName="Longitude de la ville" disabled="false" sourceProperty="City.Longitude" aggregate="AVG" type="number" scale="5" hidden="false" searchable="false" factNumber="7">
  </measure>
  <listing name="Détail" displayName="Détail des températures" disabled="false" listingType="table" fieldList="City-&gt;Name AS Ville,%EXTERNAL(ForecastDate) AS Jour,Origin AS Origine,TempMax,TempMin,TempMean AS TempMoy,CurrentTemp AS TempCourante,RunAt AS Collecte,Created" orderBy="ForecastDate DESC" selectMode="2">
  </listing>
</cube>
}

Parameter DOMAIN;

}
