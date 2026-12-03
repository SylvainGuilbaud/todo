/// Tests unitaires de STRUCTURE du modèle Meteo : classes, colonnes et types, contraintes (clés, unicité, clés étrangères), index,
/// triggers (cubes temps réel, audit), cubes et événements d'audit. Détectent toute dérive du schéma par rapport à ce qui est attendu.
/// Lancement : scripts/run-tests.sh structure   (ou toutes les heures par la tâche planifiée Meteo.Test.Task).
Class Meteo.Test.Structure Extends %UnitTest.TestCase
{

/// Colonnes attendues : table | colonne | type SQL | longueur max | précision | échelle | nullable (« YES » : NULL autorisé)
XData Columns
{
<expected>
DataSource|ID|varchar|12|||NO
DataSource|License|varchar|100|||YES
DataSource|Name|varchar|100|||NO
DataSource|Provider|varchar|100|||YES
DataSource|SourceCode|varchar|12|||NO
DataSource|Url|varchar|300|||YES
Country|ID|varchar|2|||NO
Country|CountryCode|varchar|2|||NO
Country|Name|varchar|100|||NO
Region|ID|varchar|3|||NO
Region|Country|varchar|2|||NO
Region|Name|varchar|100|||NO
Region|RegionCode|varchar|3|||NO
Department|ID|varchar|3|||NO
Department|DepartmentCode|varchar|3|||NO
Department|Name|varchar|100|||NO
Department|Region|varchar|3|||YES
Station|ID|varchar|20|||NO
Station|City|varchar|5|||YES
Station|CityDistanceKm|numeric||15|1|YES
Station|Country|varchar|2|||NO
Station|Department|varchar|3|||YES
Station|Elevation|numeric||15|1|YES
Station|Latitude|numeric||15|5|YES
Station|Longitude|numeric||15|5|YES
Station|Name|varchar|100|||YES
Station|Source|varchar|12|||NO
Station|StationId|varchar|20|||NO
City|ID|varchar|5|||NO
City|CityCode|varchar|5|||NO
City|Department|varchar|3|||NO
City|Elevation|numeric||15|1|YES
City|Latitude|numeric||15|5|YES
City|Longitude|numeric||15|5|YES
City|Name|varchar|100|||NO
City|Population|integer||10|0|YES
City|Timezone|varchar|40|||YES
Observation|ID|bigint||19|0|NO
Observation|Created|timestamp||||YES
Observation|ObsDate|date||||NO
Observation|PrecipMm|numeric||15|1|YES
Observation|Station|varchar|20|||NO
Observation|TempAvg|numeric||15|1|YES
Observation|TempMax|numeric||15|1|YES
Observation|TempMin|numeric||15|1|YES
Observation|WindAvg|numeric||15|1|YES
Temperature|ID|bigint||19|0|NO
Temperature|City|varchar|5|||NO
Temperature|Created|timestamp||||YES
Temperature|CurrentTemp|numeric||15|1|YES
Temperature|CurrentTime|varchar|16|||YES
Temperature|ForecastDate|date||||NO
Temperature|Origin|varchar|50|||NO
Temperature|RunAt|timestamp||||NO
Temperature|TempMax|numeric||15|1|YES
Temperature|TempMean|numeric||15|2|YES
Temperature|TempMin|numeric||15|1|YES
GlobalAnomaly|ID|bigint||19|0|NO
GlobalAnomaly|AnomalyC|numeric||15|2|YES
GlobalAnomaly|Month|integer||2|0|NO
GlobalAnomaly|Year|integer||10|0|NO
</expected>
}

/// Contraintes attendues : table | nom | type
XData Constraints
{
<expected>
City|FKCityDepartment|FOREIGN KEY
City|PKCity|PRIMARY KEY
Country|PKCountry|PRIMARY KEY
DataSource|PKDataSource|PRIMARY KEY
Department|FKDepartmentRegion|FOREIGN KEY
Department|PKDepartment|PRIMARY KEY
GlobalAnomaly|RowIDField_As_PKey|PRIMARY KEY
GlobalAnomaly|UKYearMonth|UNIQUE
Observation|FKObservationStation|FOREIGN KEY
Observation|RowIDField_As_PKey|PRIMARY KEY
Observation|UKObservation|UNIQUE
Region|FKRegionCountry|FOREIGN KEY
Region|PKRegion|PRIMARY KEY
Station|FKStationCity|FOREIGN KEY
Station|FKStationCountry|FOREIGN KEY
Station|FKStationDepartment|FOREIGN KEY
Station|FKStationSource|FOREIGN KEY
Station|PKStation|PRIMARY KEY
Temperature|FKTemperatureCity|FOREIGN KEY
Temperature|RowIDField_As_PKey|PRIMARY KEY
Temperature|UKTemperature|UNIQUE
</expected>
}

/// Index attendus : classe | nom | type
XData Indexes
{
<expected>
Meteo.Observation|ExtentIdx|bitmap
Meteo.Observation|ObsDateIdx|bitmap
Meteo.Observation|StationBitmapIdx|bitmap
Meteo.Observation|UKObservation|index
Meteo.Station|CityIdx|index
Meteo.Temperature|CityBitmapIdx|bitmap
Meteo.Temperature|CityDateIdx|index
Meteo.Temperature|ExtentIdx|bitmap
Meteo.Temperature|ForecastDateIdx|bitmap
Meteo.Temperature|OriginIdx|bitmap
Meteo.Temperature|RunAtIdx|bitmap
Meteo.Temperature|UKTemperature|index
Meteo.GlobalAnomaly|UKYearMonth|index
</expected>
}

/// Lignes « a|b|c » d'un bloc XData de cette classe.
ClassMethod Lines(pXData As %String) As %List
{
	Set tList="",tStream=##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME()_"||"_pXData).Data
	While 'tStream.AtEnd {
		Set tLine=$ZSTRIP(tStream.ReadLine(),"<>W")
		Set:tLine["|" tList=tList_$LISTBUILD(tLine)
	}
	Quit tList
}

Method TestModelClassesCompiled()
{
	For tName="DataSource","Country","Region","Department","Station","City","Observation","Temperature","GlobalAnomaly","CubeSync","Audit" {
		Do $$$AssertTrue(##class(%Dictionary.CompiledClass).%ExistsId("Meteo."_tName),"classe Meteo."_tName_" compilée")
	}
}

/// Chaque colonne attendue existe avec le bon type, la bonne taille et la bonne nullabilité ; aucune colonne imprévue.
Method TestColumnsAndTypes()
{
	Set tExpected=..Lines("Columns"),tPtr=0,tOk=1
	While $LISTNEXT(tExpected,tPtr,tLine) {
		Set tKey=$PIECE(tLine,"|",1,2),tExp(tKey)=tLine
	}
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT TABLE_NAME,COLUMN_NAME,DATA_TYPE,CHARACTER_MAXIMUM_LENGTH,NUMERIC_PRECISION,NUMERIC_SCALE,IS_NULLABLE FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='Meteo'")
	While tRS.%Next() {
		Set tKey=tRS.%Get("TABLE_NAME")_"|"_tRS.%Get("COLUMN_NAME")
		Set tActual=tKey_"|"_tRS.%Get("DATA_TYPE")_"|"_tRS.%Get("CHARACTER_MAXIMUM_LENGTH")_"|"_tRS.%Get("NUMERIC_PRECISION")_"|"_tRS.%Get("NUMERIC_SCALE")_"|"_tRS.%Get("IS_NULLABLE")
		If '$DATA(tExp(tKey)) { Do $$$AssertFailure("colonne imprévue : "_tKey) Continue }
		Do $$$AssertEquals(tActual,tExp(tKey),"colonne "_tKey)
		Kill tExp(tKey)
	}
	Set tKey=""
	For { Set tKey=$ORDER(tExp(tKey)) Quit:tKey=""  Do $$$AssertFailure("colonne attendue absente : "_tKey) }
}

/// Clés primaires, contraintes d'unicité et clés étrangères attendues.
Method TestConstraints()
{
	Set tExpected=..Lines("Constraints"),tPtr=0
	While $LISTNEXT(tExpected,tPtr,tLine) { Set tExp(tLine)="" }
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT TABLE_NAME,CONSTRAINT_NAME,CONSTRAINT_TYPE FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS WHERE TABLE_SCHEMA='Meteo'")
	While tRS.%Next() {
		Set tLine=tRS.%Get("TABLE_NAME")_"|"_tRS.%Get("CONSTRAINT_NAME")_"|"_tRS.%Get("CONSTRAINT_TYPE")
		Do $$$AssertTrue($DATA(tExp(tLine)),"contrainte "_tLine)
		Kill tExp(tLine)
	}
	Set tLine=""
	For { Set tLine=$ORDER(tExp(tLine)) Quit:tLine=""  Do $$$AssertFailure("contrainte attendue absente : "_tLine) }
}

/// Règle de modélisation : toute propriété qui référence une autre table du modèle est protégée par une clé étrangère.
Method TestEveryReferenceHasForeignKey()
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT parent,Name,Type FROM %Dictionary.CompiledProperty WHERE parent IN ('Meteo.DataSource','Meteo.Country','Meteo.Region','Meteo.Department','Meteo.Station','Meteo.City','Meteo.Observation','Meteo.Temperature','Meteo.GlobalAnomaly') AND Type %STARTSWITH 'Meteo.'")
	Set tRefs=0
	While tRS.%Next() {
		Set tRefs=tRefs+1
		Set tClass=tRS.%Get("parent"),tProp=tRS.%Get("Name")
		Set tFound=0
		Set tFK=##class(%SQL.Statement).%ExecDirect(,"SELECT Properties,ReferencedClass FROM %Dictionary.CompiledForeignKey WHERE parent=?",tClass)
		While tFK.%Next() { If (tFK.%Get("Properties")=tProp)&&(tFK.%Get("ReferencedClass")=tRS.%Get("Type")) Set tFound=1 }
		Do $$$AssertTrue(tFound,tClass_"."_tProp_" -> "_tRS.%Get("Type")_" : clé étrangère déclarée")
	}
	Do $$$AssertEquals(tRefs,9,"nombre de propriétés de type référence dans le modèle")
}

Method TestIndexes()
{
	Set tExpected=..Lines("Indexes"),tPtr=0
	While $LISTNEXT(tExpected,tPtr,tLine) {
		Set tIdx=##class(%Dictionary.CompiledIndex).%OpenId($PIECE(tLine,"|",1)_"||"_$PIECE(tLine,"|",2))
		Do $$$AssertTrue($ISOBJECT(tIdx),"index "_$PIECE(tLine,"|",1,2)_" présent")
		If $ISOBJECT(tIdx) Do $$$AssertEquals(tIdx.Type,$PIECE(tLine,"|",3),"type de l'index "_$PIECE(tLine,"|",1,2))
	}
	// les index d'unicité portent bien sur les clés naturelles attendues
	Do $$$AssertEquals(##class(%Dictionary.CompiledIndex).%OpenId("Meteo.Observation||UKObservation").Properties,"Station,ObsDate","UKObservation (Station, ObsDate)")
	Do $$$AssertTrue(##class(%Dictionary.CompiledIndex).%OpenId("Meteo.Observation||UKObservation").Unique,"UKObservation est unique")
	Do $$$AssertTrue(##class(%Dictionary.CompiledIndex).%OpenId("Meteo.Temperature||UKTemperature").Unique,"UKTemperature est unique")
}

/// Triggers : mise à jour temps réel des cubes et audit applicatif.
Method TestTriggers()
{
	For tClass="Meteo.Observation","Meteo.Temperature" {
		For tName="CubeInsert","CubeUpdate","CubeDelete" {
			Do $$$AssertTrue(##class(%Dictionary.CompiledTrigger).%ExistsId(tClass_"||"_tName),tClass_" : trigger "_tName)
		}
	}
	For tClass="Meteo.DataSource","Meteo.Country","Meteo.Region","Meteo.Department","Meteo.Station","Meteo.City","Meteo.Observation","Meteo.Temperature" {
		For tName="AuditInsert","AuditSnapshot","AuditUpdate","AuditDelete" {
			Do $$$AssertTrue(##class(%Dictionary.CompiledTrigger).%ExistsId(tClass_"||"_tName),tClass_" : trigger "_tName)
		}
	}
	Do $$$AssertNotTrue(##class(%Dictionary.CompiledTrigger).%ExistsId("Ens.MessageHeader||AuditInsert"),"aucun audit applicatif sur les messages d'interopérabilité")
}

/// Production TodoMeteo.MeteoProduction : chaque élément déclaré a sa classe compilée et c'est bien un service, un processus ou une opération
/// (sinon le portail les affiche en rouge, tous rangés dans « Services »).
Method TestProductionClasses()
{
	Set tProd=##class(Ens.Config.Production).%OpenId("TodoMeteo.MeteoProduction")
	Do $$$AssertTrue($ISOBJECT(tProd),"production TodoMeteo.MeteoProduction définie")
	Quit:'$ISOBJECT(tProd)
	Do $$$AssertTrue(tProd.Items.Count()>0,"la production a des éléments ("_tProd.Items.Count()_")")
	For i=1:1:tProd.Items.Count() {
		Set tItem=tProd.Items.GetAt(i),tClass=tItem.ClassName
		Set tExists=##class(%Dictionary.CompiledClass).%ExistsId(tClass)
		Do $$$AssertTrue(tExists,"élément "_tItem.Name_" : classe "_tClass_" compilée")
		If tExists {
			Set tKind=$CASE(1,$CLASSMETHOD(tClass,"%IsA","Ens.BusinessService"):1,$CLASSMETHOD(tClass,"%IsA","Ens.BusinessProcess"):1,$CLASSMETHOD(tClass,"%IsA","Ens.BusinessOperation"):1,:0)
			Do $$$AssertTrue(tKind,"élément "_tItem.Name_" : "_tClass_" est un service, un processus ou une opération")
		}
	}
}

Method TestCubes()
{
	For tCube="MeteoObservation","MeteoTemperature" {
		Do $$$AssertTrue(##class(%DeepSee.Utils).%CubeExists(tCube),"cube "_tCube_" défini")
		Set tFact=$SELECT(tCube="MeteoObservation":"Meteo.Cube.Observation.Fact",1:"Meteo.Cube.Temperature.Fact")
		Do $$$AssertTrue(##class(%Dictionary.CompiledClass).%ExistsId(tFact),"table de faits de "_tCube_" compilée")
		Do $$$AssertTrue(##class(%DeepSee.Utils).%IsBaseCube(tCube),tCube_" est un cube de base")
	}
}

/// Événements d'audit : événements utilisateur de l'application et événements système (source %System) tous actifs.
Method TestAuditEvents()
{
	// la configuration de la sécurité (Security.Events) se lit dans %SYS
	New $NAMESPACE
	Set $NAMESPACE="%SYS"
	For tType="Referentiel","Mesure" {
		For tName="Insert","Update","Delete" {
			Set tOK=0
			Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT Enabled FROM Security.Events WHERE Source='TODO' AND Type=? AND Name=?",tType,tName)
			If tRS.%Next() Set tOK=tRS.%GetData(1)
			Do $$$AssertTrue(tOK,"événement d'audit TODO/"_tType_"/"_tName_" existant et actif")
		}
	}
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*), SUM(Enabled) FROM Security.Events WHERE Source='%System'")
	Do tRS.%Next()
	Do $$$AssertTrue(tRS.%GetData(1)>0,"événements d'audit système présents")
	Do $$$AssertEquals(tRS.%GetData(2),tRS.%GetData(1),"tous les événements d'audit système sont actifs")
}

}
