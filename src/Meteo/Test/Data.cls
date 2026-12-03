/// Tests unitaires de VALIDITÉ APPLICATIVE des données Meteo : intégrité référentielle réelle (aucune ligne orpheline), clés naturelles,
/// domaines de valeurs plausibles (températures, précipitations, vent, coordonnées, dates), cohérence min/max, horodatages de création,
/// et cohérence des cubes (temps réel) avec les tables sources.
/// Les gros volumes (Observation : millions de lignes) sont contrôlés en UN SEUL passage par table (OnBeforeAllTests).
/// Lancement : scripts/run-tests.sh data   (ou toutes les heures par la tâche planifiée Meteo.Test.Task).
Class Meteo.Test.Data Extends %UnitTest.TestCase
{

/// Violations comptées lors du passage unique : ^||MeteoTest(règle) = nombre de lignes en défaut.
Method OnBeforeAllTests() As %Status
{
	Kill ^||MeteoTest
	Set tToday=+$HOROLOG,tMin=$ZDATEH("1850-01-01",3)
	// Observation : un seul balayage de la table
	Set tSQL="SELECT COUNT(*) n,"
		_"SUM(CASE WHEN TempMax<-90 OR TempMax>60 THEN 1 ELSE 0 END) tmax,"
		_"SUM(CASE WHEN TempMin<-90 OR TempMin>60 THEN 1 ELSE 0 END) tmin,"
		_"SUM(CASE WHEN TempAvg<-90 OR TempAvg>60 THEN 1 ELSE 0 END) tavg,"
		_"SUM(CASE WHEN TempMin>TempMax THEN 1 ELSE 0 END) minmax,"
		_"SUM(CASE WHEN PrecipMm<0 OR PrecipMm>2000 THEN 1 ELSE 0 END) precip,"
		_"SUM(CASE WHEN WindAvg<0 OR WindAvg>120 THEN 1 ELSE 0 END) wind,"
		_"SUM(CASE WHEN ObsDate<? OR ObsDate>?+1 THEN 1 ELSE 0 END) dates,"
		_"SUM(CASE WHEN Created IS NULL THEN 1 ELSE 0 END) nocreated,"
		_"SUM(CASE WHEN Created>DATEADD('mi',5,NOW()) THEN 1 ELSE 0 END) futurecreated "
		_"FROM Meteo.Observation"
	Set tRS=##class(%SQL.Statement).%ExecDirect(,tSQL,tMin,tToday)
	If tRS.%SQLCODE<0 Quit $$$ERROR($$$GeneralError,"Observation : "_tRS.%Message)
	Do tRS.%Next()
	For tRule="n","tmax","tmin","tavg","minmax","precip","wind","dates","nocreated","futurecreated" {
		Set ^||MeteoTest("Observation",tRule)=+tRS.%Get(tRule)
	}
	// Temperature : un seul balayage de la table
	Set tSQL="SELECT COUNT(*) n,"
		_"SUM(CASE WHEN Origin NOT IN ('FORECAST','OBSERVATION') THEN 1 ELSE 0 END) origin,"
		_"SUM(CASE WHEN TempMax<-90 OR TempMax>60 THEN 1 ELSE 0 END) tmax,"
		_"SUM(CASE WHEN TempMin<-90 OR TempMin>60 THEN 1 ELSE 0 END) tmin,"
		_"SUM(CASE WHEN TempMean<-90 OR TempMean>60 THEN 1 ELSE 0 END) tmean,"
		_"SUM(CASE WHEN TempMin>TempMax THEN 1 ELSE 0 END) minmax,"
		_"SUM(CASE WHEN TempMax IS NOT NULL AND TempMin IS NOT NULL AND TempMean IS NOT NULL AND (TempMean<TempMin-3 OR TempMean>TempMax+3) THEN 1 ELSE 0 END) mean,"
		_"SUM(CASE WHEN CurrentTemp<-90 OR CurrentTemp>60 THEN 1 ELSE 0 END) curtemp,"
		_"SUM(CASE WHEN Origin='FORECAST' AND (ForecastDate<?-2 OR ForecastDate>?+16) THEN 1 ELSE 0 END) forecastdates,"
		_"SUM(CASE WHEN Origin='OBSERVATION' AND (ForecastDate<? OR ForecastDate>?+1) THEN 1 ELSE 0 END) obsdates,"
		_"SUM(CASE WHEN RunAt>DATEADD('mi',5,NOW()) THEN 1 ELSE 0 END) futurerun,"
		_"SUM(CASE WHEN Created IS NULL THEN 1 ELSE 0 END) nocreated,"
		_"SUM(CASE WHEN Created>DATEADD('mi',5,NOW()) THEN 1 ELSE 0 END) futurecreated "
		_"FROM Meteo.Temperature"
	Set tRS=##class(%SQL.Statement).%ExecDirect(,tSQL,tToday,tToday,tMin,tToday)
	If tRS.%SQLCODE<0 Quit $$$ERROR($$$GeneralError,"Temperature : "_tRS.%Message)
	Do tRS.%Next()
	For tRule="n","origin","tmax","tmin","tmean","minmax","mean","curtemp","forecastdates","obsdates","futurerun","nocreated","futurecreated" {
		Set ^||MeteoTest("Temperature",tRule)=+tRS.%Get(tRule)
	}
	Quit $$$OK
}

Method OnAfterAllTests() As %Status
{
	Kill ^||MeteoTest
	Quit $$$OK
}

/// Vérifie qu'une règle n'est violée qu'au plus <var>pTolerance</var> fois : anomalies connues de la source, pas de dérive.
Method AssertWithin(pTable As %String, pRule As %String, pTolerance As %Integer, pMessage As %String) [ Private ]
{
	Set tCount=..Rule(pTable,pRule)
	Do $$$AssertTrue(tCount<=pTolerance,pMessage_" : "_tCount_" ligne(s), tolérance "_pTolerance)
}

Method Rule(pTable As %String, pRule As %String) As %Integer [ Private ]
{
	Quit +$GET(^||MeteoTest(pTable,pRule))
}

/// Nombre de valeurs de <var>pColumn</var> (table <var>pTable</var>) qui n'existent pas dans la table <var>pTarget</var> (clé = ID).
/// Utilise DISTINCT : rapide même sur Observation (index bitmap sur Station).
Method Orphans(pTable As %String, pColumn As %String, pTarget As %String) As %Integer [ Private ]
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) n FROM (SELECT DISTINCT "_pColumn_" v FROM "_pTable_" WHERE "_pColumn_" IS NOT NULL) d WHERE NOT EXISTS (SELECT 1 FROM "_pTarget_" t WHERE t.ID = d.v)")
	If tRS.%SQLCODE<0 Quit -1
	Do tRS.%Next()
	Quit tRS.%Get("n")
}

Method Count(pQuery As %String) As %Integer [ Private ]
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,pQuery)
	If tRS.%SQLCODE<0 Quit -1
	Do tRS.%Next()
	Quit tRS.%GetData(1)
}

// ===== Intégrité référentielle (aucune ligne orpheline) =====

Method TestNoOrphanRegionCountry()
{
	Do $$$AssertEquals(..Orphans("Meteo.Region","Country","Meteo.Country"),0,"Region.Country -> Country")
}

Method TestNoOrphanDepartmentRegion()
{
	Do $$$AssertEquals(..Orphans("Meteo.Department","Region","Meteo.Region"),0,"Department.Region -> Region")
}

Method TestNoOrphanCityDepartment()
{
	Do $$$AssertEquals(..Orphans("Meteo.City","Department","Meteo.Department"),0,"City.Department -> Department")
}

Method TestNoOrphanStationReferences()
{
	Do $$$AssertEquals(..Orphans("Meteo.Station","Source","Meteo.DataSource"),0,"Station.Source -> DataSource")
	Do $$$AssertEquals(..Orphans("Meteo.Station","Country","Meteo.Country"),0,"Station.Country -> Country")
	Do $$$AssertEquals(..Orphans("Meteo.Station","Department","Meteo.Department"),0,"Station.Department -> Department")
	Do $$$AssertEquals(..Orphans("Meteo.Station","City","Meteo.City"),0,"Station.City -> City")
}

Method TestNoOrphanObservationStation()
{
	Do $$$AssertEquals(..Orphans("Meteo.Observation","Station","Meteo.Station"),0,"Observation.Station -> Station")
}

Method TestNoOrphanTemperatureCity()
{
	Do $$$AssertEquals(..Orphans("Meteo.Temperature","City","Meteo.City"),0,"Temperature.City -> City")
}

// ===== Clés naturelles =====

Method TestNaturalKeysMatchIds()
{
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.Country WHERE ID<>CountryCode"),0,"Country : ID = CountryCode")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.Region WHERE ID<>RegionCode"),0,"Region : ID = RegionCode")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.Department WHERE ID<>DepartmentCode"),0,"Department : ID = DepartmentCode")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.City WHERE ID<>CityCode"),0,"City : ID = CityCode")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.Station WHERE ID<>StationId"),0,"Station : ID = StationId")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.DataSource WHERE ID<>SourceCode"),0,"DataSource : ID = SourceCode")
}

Method TestReferentialsAreNotEmpty()
{
	For tTable="DataSource","Country","Region","Department","Station","City" {
		Do $$$AssertTrue(..Count("SELECT COUNT(*) FROM Meteo."_tTable)>0,"Meteo."_tTable_" n'est pas vide")
	}
	Do $$$AssertTrue(..Rule("Observation","n")>0,"Meteo.Observation n'est pas vide")
	Do $$$AssertTrue(..Rule("Temperature","n")>0,"Meteo.Temperature n'est pas vide")
}

// ===== Validité des référentiels =====

Method TestCoordinatesAndPopulation()
{
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.City WHERE Latitude<-90 OR Latitude>90 OR Longitude<-180 OR Longitude>180"),0,"City : coordonnées dans le globe")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.Station WHERE Latitude<-90 OR Latitude>90 OR Longitude<-180 OR Longitude>180"),0,"Station : coordonnées dans le globe")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.City WHERE Population<0"),0,"City : population positive")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.City WHERE Elevation<-500 OR Elevation>9000"),0,"City : altitude plausible")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.Station WHERE Elevation<-500 OR Elevation>9000"),0,"Station : altitude plausible")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.Station WHERE CityDistanceKm<0"),0,"Station : distance à la ville positive")
}

Method TestReferentialLabels()
{
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.Country WHERE LENGTH(ID)<>2 OR ID<>UPPER(ID)"),0,"Country : code ISO sur 2 lettres majuscules")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.Country WHERE TRIM(Name)='' OR Name IS NULL"),0,"Country : libellé renseigné")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.City WHERE TRIM(Name)='' OR Name IS NULL"),0,"City : libellé renseigné")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.Station WHERE Source='METEOFRANCE' AND Country<>'FR'"),0,"les stations Météo-France sont françaises")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.Region WHERE Country='FR' AND ID NOT IN (SELECT Region FROM Meteo.Department WHERE Region IS NOT NULL)"),0,"chaque région française a des départements")
}

// ===== Validité des mesures : Observation =====

Method TestObservationTempRanges()
{
	Do $$$AssertEquals(..Rule("Observation","tmax"),0,"Observation.TempMax dans [-90 ; 60] °C")
	Do $$$AssertEquals(..Rule("Observation","tmin"),0,"Observation.TempMin dans [-90 ; 60] °C")
	Do $$$AssertEquals(..Rule("Observation","tavg"),0,"Observation.TempAvg dans [-90 ; 60] °C")
}

Method TestObservationMinNotAboveMax()
{
	Do ..AssertWithin("Observation","minmax",10,"Observation : TempMin <= TempMax (anomalies connues de la source NOAA GHCN, ex. USW00094728)")
}

Method TestObservationPrecipWind()
{
	Do $$$AssertEquals(..Rule("Observation","precip"),0,"Observation.PrecipMm dans [0 ; 2000] mm")
	Do $$$AssertEquals(..Rule("Observation","wind"),0,"Observation.WindAvg dans [0 ; 120] m/s")
}

Method TestObservationDates()
{
	Do $$$AssertEquals(..Rule("Observation","dates"),0,"Observation.ObsDate entre 1850 et demain")
	Do $$$AssertEquals(..Rule("Observation","nocreated"),0,"Observation.Created renseigné")
	Do $$$AssertEquals(..Rule("Observation","futurecreated"),0,"Observation.Created pas dans le futur")
}

// ===== Validité des mesures : Temperature =====

Method TestTemperatureOrigin()
{
	Do $$$AssertEquals(..Rule("Temperature","origin"),0,"Temperature.Origin ∈ {FORECAST, OBSERVATION}")
}

Method TestTemperatureRanges()
{
	Do $$$AssertEquals(..Rule("Temperature","tmax"),0,"Temperature.TempMax dans [-90 ; 60] °C")
	Do $$$AssertEquals(..Rule("Temperature","tmin"),0,"Temperature.TempMin dans [-90 ; 60] °C")
	Do $$$AssertEquals(..Rule("Temperature","tmean"),0,"Temperature.TempMean dans [-90 ; 60] °C")
	Do $$$AssertEquals(..Rule("Temperature","curtemp"),0,"Temperature.CurrentTemp dans [-90 ; 60] °C")
}

Method TestTemperatureCoherence()
{
	Do $$$AssertEquals(..Rule("Temperature","minmax"),0,"Temperature : TempMin <= TempMax")
	Do ..AssertWithin("Temperature","mean",10,"Temperature : TempMean entre TempMin-3 et TempMax+3 (moyennes de postes différents)")
}

Method TestTemperatureDates()
{
	Do $$$AssertEquals(..Rule("Temperature","forecastdates"),0,"prévisions : date entre J-2 et J+16")
	Do $$$AssertEquals(..Rule("Temperature","obsdates"),0,"historique : date entre 1850 et demain")
	Do $$$AssertEquals(..Rule("Temperature","futurerun"),0,"Temperature.RunAt pas dans le futur")
	Do $$$AssertEquals(..Rule("Temperature","nocreated"),0,"Temperature.Created renseigné")
	Do $$$AssertEquals(..Rule("Temperature","futurecreated"),0,"Temperature.Created pas dans le futur")
}

/// Une prévision et un historique ne peuvent pas porter sur la même ville et le même jour dans la même collecte (unicité métier).
Method TestTemperatureNoDuplicates()
{
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM (SELECT RunAt,City,ForecastDate,Origin FROM Meteo.Temperature WHERE Origin='FORECAST' GROUP BY RunAt,City,ForecastDate,Origin HAVING COUNT(*)>1) d"),0,"pas de doublon de prévision (collecte, ville, jour)")
}

// ===== Cohérence des cubes avec les tables (mise à jour temps réel) =====

Method TestCubesMatchTables()
{
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo_Cube_Observation.Fact"),..Rule("Observation","n"),"cube MeteoObservation : autant de faits que d'observations")
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo_Cube_Temperature.Fact"),..Rule("Temperature","n"),"cube MeteoTemperature : autant de faits que de températures")
}

/// Erreurs consignées par les triggers (cubes, audit) : doivent rester vides.
Method TestNoRecordedErrors()
{
	Do $$$AssertNotTrue($DATA(^TodoMeteo.CubeSyncError),"aucune erreur de mise à jour des cubes (^TodoMeteo.CubeSyncError)")
	Do $$$AssertNotTrue($DATA(^TodoMeteo.AuditError),"aucune erreur d'audit applicatif (^TodoMeteo.AuditError)")
}

}
