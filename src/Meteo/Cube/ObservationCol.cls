/// Cube Analytics sur les observations quotidiennes (Météo-France et NOAA GHCN) : <code>Meteo.Observation</code> — jumeau à stockage colonne (<class>Meteo.ObservationCol</class>), mêmes dimensions et mesures que le cube MeteoObservation.
/// Les dimensions géographiques remontent par les références du modèle (Station -> Department -> Region -> Country).
/// Construction : <code>scripts/build-cubes.sh</code>, puis Analyseur : cube « MeteoObservationCol ».
Class Meteo.Cube.ObservationCol Extends %DeepSee.CubeDefinition [ DependsOn = Meteo.ObservationCol, ProcedureBlock ]
{

/// Cube definition from Architect.
XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="MeteoObservationCol" displayName="Météo - Observations quotidiennes (stockage colonne)" description="Une observation par station et par jour : précipitations, températures minimale, maximale et moyenne, vent." disabled="false" abstract="false" sourceClass="Meteo.ObservationCol" owner="_SYSTEM" namedFactNums="true" nullReplacement="Non renseigné" countMeasureName="Observations" countMeasureCaption="Nombre d&apos;observations" bucketSize="8" bitmapChunkInMemory="false" defaultListing="Détail" precompute="0" disableListingGroups="false" enableSqlRestrict="false">
  <dimension name="Date" displayName="Date" disabled="false" hasAll="true" allCaption="Toutes les dates" sourceProperty="ObsDate" type="time" calendar="gregorian" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Annee" displayName="Année" disabled="false" timeFunction="Year" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="2">
      </level>
      <level name="Mois" displayName="Mois" disabled="false" timeFunction="MonthYear" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="3">
      </level>
      <level name="Jour" displayName="Jour" disabled="false" timeFunction="DayMonthYear" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="4">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="MoisAnnee" displayName="Mois de l&apos;année" disabled="false" hasAll="true" allCaption="Tous les mois" sourceProperty="ObsDate" type="time" calendar="gregorian" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="MoisDeLAnnee" displayName="Mois" disabled="false" timeFunction="MonthNumber" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="5">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="Geographie" displayName="Géographie" disabled="false" hasAll="true" allCaption="Monde" type="data" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Pays" displayName="Pays" disabled="false" sourceProperty="Station.Country.Name" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="6">
      </level>
      <level name="Region" displayName="Région" disabled="false" sourceProperty="Station.Department.Region.Name" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="7">
      </level>
      <level name="Departement" displayName="Département" disabled="false" sourceProperty="Station.Department.Name" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="8">
      </level>
      <level name="Ville" displayName="Ville" disabled="false" sourceProperty="Station.City.Name" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="9">
      </level>
      <level name="Station" displayName="Station" disabled="false" sourceExpression="%source.Station.Name_&quot; (&quot;_%source.Station.StationId_&quot;)&quot;" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="10">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="Source" displayName="Source des données" disabled="false" hasAll="true" allCaption="Toutes les sources" type="data" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Source" displayName="Source" disabled="false" sourceProperty="Station.Source.Name" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="11">
      </level>
    </hierarchy>
  </dimension>
  <measure name="TempMax" displayName="Température max moyenne (°C)" disabled="false" sourceProperty="TempMax" aggregate="AVG" type="number" scale="1" hidden="false" searchable="false" factNumber="1">
  </measure>
  <measure name="TempMin" displayName="Température min moyenne (°C)" disabled="false" sourceProperty="TempMin" aggregate="AVG" type="number" scale="1" hidden="false" searchable="false" factNumber="2">
  </measure>
  <measure name="TempMoy" displayName="Température moyenne (°C)" disabled="false" sourceProperty="TempAvg" aggregate="AVG" type="number" scale="1" hidden="false" searchable="false" factNumber="3">
  </measure>
  <measure name="TempMaxRecord" displayName="Température max record (°C)" disabled="false" sourceProperty="TempMax" aggregate="MAX" type="number" scale="1" hidden="false" searchable="false" factNumber="1">
  </measure>
  <measure name="TempMinRecord" displayName="Température min record (°C)" disabled="false" sourceProperty="TempMin" aggregate="MIN" type="number" scale="1" hidden="false" searchable="false" factNumber="2">
  </measure>
  <measure name="Precipitations" displayName="Précipitations cumulées (mm)" disabled="false" sourceProperty="PrecipMm" aggregate="SUM" type="number" scale="1" hidden="false" searchable="false" factNumber="4">
  </measure>
  <measure name="PrecipitationsMoy" displayName="Précipitations moyennes par jour (mm)" disabled="false" sourceProperty="PrecipMm" aggregate="AVG" type="number" scale="1" hidden="false" searchable="false" factNumber="4">
  </measure>
  <measure name="Vent" displayName="Vent moyen (m/s)" disabled="false" sourceProperty="WindAvg" aggregate="AVG" type="number" scale="1" hidden="false" searchable="false" factNumber="5">
  </measure>
  <measure name="Population" displayName="Population de la ville" disabled="false" sourceProperty="Station.City.Population" aggregate="AVG" type="integer" hidden="false" searchable="false" factNumber="6">
  </measure>
  <measure name="Latitude" displayName="Latitude de la ville" disabled="false" sourceProperty="Station.City.Latitude" aggregate="AVG" type="number" scale="5" hidden="false" searchable="false" factNumber="7">
  </measure>
  <measure name="Longitude" displayName="Longitude de la ville" disabled="false" sourceProperty="Station.City.Longitude" aggregate="AVG" type="number" scale="5" hidden="false" searchable="false" factNumber="8">
  </measure>
  <listing name="Détail" displayName="Détail des observations" disabled="false" listingType="table" fieldList="Station-&gt;Name AS Station,%EXTERNAL(ObsDate) AS Jour,PrecipMm AS Precipitations,TempMin,TempMax,TempAvg AS TempMoy,WindAvg AS Vent,Created" orderBy="ObsDate DESC" selectMode="2">
  </listing>
</cube>
}

Parameter DOMAIN;

}
