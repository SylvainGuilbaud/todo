/// Cube Analytics sur l'historique de taille des globales (<class>Admin.GlobalSize</class>, alimenté chaque jour à midi par
/// <class>Admin.GlobalSizeTask</class>) : taille par famille, classe propriétaire et globale, avec l'évolution dans le temps.
/// La dimension « Cliché » distingue le dernier cliché (« Dernier cliché ») de l'historique : les pivots y filtrent pour ne pas
/// additionner plusieurs jours. Construction : <code>scripts/build-cubes.sh AdminGlobalSize</code> ; ensuite la tâche le synchronise (DSTIME).
Class Admin.Cube.GlobalSize Extends %DeepSee.CubeDefinition [ DependsOn = Admin.GlobalSize, ProcedureBlock ]
{

/// Cube definition from Architect.
XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="AdminGlobalSize" displayName="Admin - Taille des globales" description="Taille exacte des globales de toutes les bases du namespace par jour : base, famille, classe propriétaire, globale." disabled="false" abstract="false" sourceClass="Admin.GlobalSize" owner="_SYSTEM" namedFactNums="true" nullReplacement="Sans classe" countMeasureName="Globales" countMeasureCaption="Nombre de globales" bucketSize="8" bitmapChunkInMemory="false" defaultListing="Détail" precompute="0" disableListingGroups="false" enableSqlRestrict="false">
  <dimension name="Date" displayName="Date du cliché" disabled="false" hasAll="true" allCaption="Toutes les dates" sourceProperty="RunAt" type="time" calendar="gregorian" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Annee" displayName="Année" disabled="false" timeFunction="Year" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="2">
      </level>
      <level name="Mois" displayName="Mois" disabled="false" timeFunction="MonthYear" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="3">
      </level>
      <level name="Jour" displayName="Jour" disabled="false" timeFunction="DayMonthYear" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="4">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="Heure" displayName="Heure du cliché" disabled="false" hasAll="true" allCaption="Toutes les heures" type="data" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Heure" displayName="Heure" disabled="false" sourceExpression="$EXTRACT(%source.RunAt,12,13)_&quot;h&quot;" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="5">
      </level>
      <level name="HeureMinute" displayName="Heure:minute" disabled="false" sourceExpression="$EXTRACT(%source.RunAt,12,16)" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="6">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="Capture" displayName="Capture (date et heure)" disabled="false" hasAll="true" allCaption="Toutes les captures" type="data" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Capture" displayName="Capture" disabled="false" sourceExpression="$EXTRACT(%source.RunAt,1,19)" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="12">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="Cliche" displayName="Cliché" disabled="false" hasAll="true" allCaption="Tous les clichés" type="data" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Cliche" displayName="Cliché" disabled="false" sourceExpression="$SELECT(%source.Latest:&quot;Dernier cliché&quot;,1:&quot;Historique&quot;)" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="7">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="Famille" displayName="Famille" disabled="false" hasAll="true" allCaption="Toutes les familles" type="data" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Famille" displayName="Famille" disabled="false" sourceProperty="Family" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="8">
      </level>
      <level name="Owner" disabled="false" sourceProperty="Owner" list="false" useDisplayValue="true" useAsFilter="true" hidden="false" factNumber="9">
      </level>
      <level name="GlobalName" disabled="false" sourceProperty="GlobalName" list="false" useDisplayValue="true" useAsFilter="true" hidden="false" factNumber="10">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="Classe" displayName="Classe / table" disabled="false" hasAll="true" allCaption="Toutes les classes" type="data" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Classe" displayName="Classe" disabled="false" sourceExpression="%source.Owner" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="13">
      </level>
      <level name="GlobalName" disabled="false" sourceExpression="%source.GlobalName" list="false" useDisplayValue="true" useAsFilter="true" hidden="false" factNumber="14">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="Globale" displayName="Globale" disabled="false" hasAll="true" allCaption="Toutes les globales" type="data" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Globale" displayName="Globale" disabled="false" sourceProperty="GlobalName" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="10">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="Base" displayName="Base de données" disabled="false" hasAll="true" allCaption="Toutes les bases" type="data" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Base" displayName="Base de données" disabled="false" sourceProperty="DatabaseDir" list="false" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="15">
      </level>
    </hierarchy>
  </dimension>
  <dimension name="Taille" displayName="Tranche de taille" disabled="false" hasAll="true" allCaption="Toutes les tailles" type="data" hidden="false" showHierarchies="default">
    <hierarchy name="H1" disabled="false" hidden="false">
      <level name="Tranche" displayName="Tranche de taille" disabled="false" sourceProperty="UsedMB" list="false" rangeExpression="(,0.1]:&lt; 0,1 Mo;(0.1,1]:0,1 à 1 Mo;(1,10]:1 à 10 Mo;(10,100]:10 à 100 Mo;(100,1000]:100 Mo à 1 Go;(1000,]:&gt; 1 Go;" useDisplayValue="false" useAsFilter="true" hidden="false" factNumber="11">
      </level>
    </hierarchy>
  </dimension>
  <measure name="MoUtilises" displayName="Mo utilisés" disabled="false" sourceProperty="UsedMB" aggregate="SUM" type="number" scale="1" hidden="false" searchable="false" factNumber="1">
  </measure>
  <measure name="MoAlloues" displayName="Mo alloués" disabled="false" sourceProperty="AllocatedMB" aggregate="SUM" type="number" scale="1" hidden="false" searchable="false" factNumber="2">
  </measure>
  <measure name="PlusGrosse" displayName="Plus grosse globale (Mo)" disabled="false" sourceProperty="UsedMB" aggregate="MAX" type="number" scale="1" hidden="false" searchable="false" factNumber="1">
  </measure>
  <listing name="Détail" displayName="Détail des globales" disabled="false" listingType="table" fieldList="RunAt AS Cliche,GlobalName AS Globale,Owner AS Classe,Family AS Famille,DatabaseDir AS Base,UsedMB AS MoUtilises,AllocatedMB AS MoAlloues" orderBy="UsedMB DESC" selectMode="2">
  </listing>
</cube>
}

Parameter DOMAIN;

}
