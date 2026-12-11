/// Tests unitaires de VALIDITÉ des données « qualité de l'air » (Air.*), « épidémiologie » (Epi.*) et de leur croisement (Sante.AirEpiWeek, cube SanteAirEpi) :
/// structure, intégrité référentielle réelle, domaines de valeurs, semaines commençant un lundi, cohérence du croisement et du cube avec les tables sources.
/// Chaque grosse table (Air.DailyMeasure : millions de lignes) est contrôlée en UN SEUL passage (OnBeforeAllTests).
/// Lancement : scripts/run-tests.sh sante   (ou toutes les heures avec la suite all, par la tâche planifiée Meteo.Test.Task).
Class Meteo.Test.Sante Extends %UnitTest.TestCase
{

/// Violations comptées lors du passage unique : ^||SanteTest(table,règle) = nombre de lignes en défaut.
Method OnBeforeAllTests() As %Status
{
	Kill ^||SanteTest
	// Un lundi est un jour dont le $HOROLOG vérifie (jour+4)#7 = 1 (le 31/12/1840, jour 0, était un jeudi)
	Set tSQL="SELECT COUNT(*) n,"
		_"SUM(CASE WHEN HoursCount<1 OR HoursCount>24 THEN 1 ELSE 0 END) hours,"
		_"SUM(CASE WHEN AvgValue<-50 OR AvgValue>5000 THEN 1 ELSE 0 END) avgv,"
		_"SUM(CASE WHEN MaxValue<AvgValue-0.01 THEN 1 ELSE 0 END) maxavg,"
		_"SUM(CASE WHEN MOD(WeekStart+4,7)<>1 OR MeasureDate-WeekStart<0 OR MeasureDate-WeekStart>6 THEN 1 ELSE 0 END) week,"
		_"SUM(CASE WHEN MeasureDate>? OR MeasureDate<? THEN 1 ELSE 0 END) dates,"
		_"SUM(CASE WHEN Created IS NULL THEN 1 ELSE 0 END) nocreated "
		_"FROM Air.DailyMeasure"
	Set tRS=##class(%SQL.Statement).%ExecDirect(,tSQL,+$HOROLOG,$ZDATEH("2021-01-01",3))
	If tRS.%SQLCODE<0 Quit $$$ERROR($$$GeneralError,"Air.DailyMeasure : "_tRS.%Message)
	Do tRS.%Next()
	For tRule="n","hours","avgv","maxavg","week","dates","nocreated" {
		Set ^||SanteTest("DailyMeasure",tRule)=+tRS.%Get(tRule)
	}
	Set tSQL="SELECT COUNT(*) n,"
		_"SUM(CASE WHEN CommuneCount<1 THEN 1 ELSE 0 END) communes,"
		_"SUM(CASE WHEN IndexAvg<1 OR IndexAvg>6 OR IndexMax<1 OR IndexMax>6 OR IndexAvg>IndexMax THEN 1 ELSE 0 END) idx,"
		_"SUM(CASE WHEN DegradedPct<0 OR DegradedPct>100 OR DegradedCommunes>CommuneCount THEN 1 ELSE 0 END) degraded,"
		_"SUM(CASE WHEN NO2Index<1 OR NO2Index>6 OR O3Index<1 OR O3Index>6 OR PM10Index<1 OR PM10Index>6 OR PM25Index<1 OR PM25Index>6 OR SO2Index<1 OR SO2Index>6 THEN 1 ELSE 0 END) subindex,"
		_"SUM(CASE WHEN MOD(WeekStart+4,7)<>1 OR AtmoDate-WeekStart<0 OR AtmoDate-WeekStart>6 THEN 1 ELSE 0 END) week,"
		_"SUM(CASE WHEN AtmoDate>?+1 OR AtmoDate<? THEN 1 ELSE 0 END) dates "
		_"FROM Air.AtmoDaily"
	Set tRS=##class(%SQL.Statement).%ExecDirect(,tSQL,+$HOROLOG,$ZDATEH("2023-12-31",3))
	If tRS.%SQLCODE<0 Quit $$$ERROR($$$GeneralError,"Air.AtmoDaily : "_tRS.%Message)
	Do tRS.%Next()
	For tRule="n","communes","idx","degraded","subindex","week","dates" {
		Set ^||SanteTest("AtmoDaily",tRule)=+tRS.%Get(tRule)
	}
	Set tSQL="SELECT COUNT(*) n,"
		_"SUM(CASE WHEN ErRate<0 OR ErRate>100000 OR AdmissionRate<0 OR AdmissionRate>100000 OR SosRate<0 OR SosRate>100000 THEN 1 ELSE 0 END) rates,"
		_"SUM(CASE WHEN MOD(WeekStart+4,7)<>1 THEN 1 ELSE 0 END) week,"
		_"SUM(CASE WHEN WeekStart>?+7 OR WeekStart<? THEN 1 ELSE 0 END) dates,"
		_"SUM(CASE WHEN AgeClass IS NULL OR AgeClass='' THEN 1 ELSE 0 END) noage,"
		_"SUM(CASE WHEN AgeClass='Tous âges' THEN 1 ELSE 0 END) allages "
		_"FROM Epi.WeeklyActivity"
	Set tRS=##class(%SQL.Statement).%ExecDirect(,tSQL,+$HOROLOG,$ZDATEH("2019-12-30",3))
	If tRS.%SQLCODE<0 Quit $$$ERROR($$$GeneralError,"Epi.WeeklyActivity : "_tRS.%Message)
	Do tRS.%Next()
	For tRule="n","rates","week","dates","noage","allages" {
		Set ^||SanteTest("Weekly",tRule)=+tRS.%Get(tRule)
	}
	Set tSQL="SELECT COUNT(*) n,"
		_"SUM(CASE WHEN AtmoDays<0 OR AtmoDays>7 THEN 1 ELSE 0 END) days,"
		_"SUM(CASE WHEN AtmoIndexAvg<1 OR AtmoIndexAvg>6 THEN 1 ELSE 0 END) idx,"
		_"SUM(CASE WHEN MOD(WeekStart+4,7)<>1 THEN 1 ELSE 0 END) week "
		_"FROM Sante.AirEpiWeek"
	Set tRS=##class(%SQL.Statement).%ExecDirect(,tSQL)
	If tRS.%SQLCODE<0 Quit $$$ERROR($$$GeneralError,"Sante.AirEpiWeek : "_tRS.%Message)
	Do tRS.%Next()
	For tRule="n","days","idx","week" {
		Set ^||SanteTest("Cross",tRule)=+tRS.%Get(tRule)
	}
	Quit $$$OK
}

Method OnAfterAllTests() As %Status
{
	Kill ^||SanteTest
	Quit $$$OK
}

Method Rule(pTable As %String, pRule As %String) As %Integer [ Private ]
{
	Quit +$GET(^||SanteTest(pTable,pRule))
}

/// Nombre de valeurs distinctes de <var>pColumn</var> (table <var>pTable</var>) absentes de la table <var>pTarget</var> (clé = ID).
Method Orphans(pTable As %String, pColumn As %String, pTarget As %String) As %Integer [ Private ]
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) n FROM (SELECT DISTINCT "_pColumn_" v FROM "_pTable_" WHERE "_pColumn_" IS NOT NULL) d WHERE NOT EXISTS (SELECT 1 FROM "_pTarget_" t WHERE t.ID = d.v)")
	If tRS.%SQLCODE<0 Quit -1
	Do tRS.%Next()
	Quit +tRS.%Get("n")
}

Method Count(pQuery As %String) As %Integer [ Private ]
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,pQuery)
	If tRS.%SQLCODE<0 Quit -1
	Do tRS.%Next()
	Quit +tRS.%GetData(1)
}

/// Les classes du modèle, les trois éléments de chaque flux et le cube sont compilés.
Method TestStructure()
{
	For tClass="Air.Pollutant","Air.Station","Air.DailyMeasure","Air.AtmoDaily","Epi.Pathology","Epi.WeeklyActivity","Sante.AirEpiWeek","Sante.Cross","Sante.Cube.AirEpi" {
		Do $$$AssertTrue(##class(%Dictionary.CompiledClass).%ExistsId(tClass),"classe compilée : "_tClass)
	}
	For tClass="TodoSante.GeodairBS","TodoSante.GeodairBP","TodoSante.GeodairStoreBO","TodoSante.AtmoBS","TodoSante.AtmoBP","TodoSante.AtmoStoreBO","TodoSante.SpfBS","TodoSante.SpfBP","TodoSante.SpfStoreBO" {
		Do $$$AssertTrue(##class(%Dictionary.CompiledClass).%ExistsId(tClass),"hôte de production compilé : "_tClass)
	}
	Do $$$AssertTrue(##class(%DeepSee.Utils).%CubeExists("SanteAirEpi"),"cube SanteAirEpi défini")
	For tSource="GEODAIR","ATMOFRANCE","SPFODISSE" {
		Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Meteo.DataSource WHERE SourceCode='"_tSource_"'"),1,"source de données référencée : "_tSource)
	}
	Do $$$AssertEquals(..Count("SELECT COUNT(*) FROM Epi.Pathology"),10,"10 pathologies suivies")
}

/// Aucune ligne orpheline (les chargements utilisent %NOCHECK : c'est ici qu'on s'assure que les références sont valides).
Method TestReferences()
{
	Do $$$AssertEquals(..Orphans("Air.DailyMeasure","Station","Air.Station"),0,"DailyMeasure.Station -> Air.Station")
	Do $$$AssertEquals(..Orphans("Air.DailyMeasure","Pollutant","Air.Pollutant"),0,"DailyMeasure.Pollutant -> Air.Pollutant")
	Do $$$AssertEquals(..Orphans("Air.AtmoDaily","Department","Meteo.Department"),0,"AtmoDaily.Department -> Meteo.Department")
	Do $$$AssertEquals(..Orphans("Air.Station","Department","Meteo.Department"),0,"Station.Department -> Meteo.Department")
	Do $$$AssertEquals(..Orphans("Epi.WeeklyActivity","Pathology","Epi.Pathology"),0,"WeeklyActivity.Pathology -> Epi.Pathology")
	Do $$$AssertEquals(..Orphans("Epi.WeeklyActivity","Department","Meteo.Department"),0,"WeeklyActivity.Department -> Meteo.Department")
	Do $$$AssertEquals(..Orphans("Sante.AirEpiWeek","Department","Meteo.Department"),0,"AirEpiWeek.Department -> Meteo.Department")
	Do $$$AssertEquals(..Orphans("Sante.AirEpiWeek","Pathology","Epi.Pathology"),0,"AirEpiWeek.Pathology -> Epi.Pathology")
}

/// Domaines de valeurs : heures, concentrations, indices ATMO (1 à 6), parts en %, taux de santé, dates plausibles, semaines qui commencent un lundi.
Method TestDomains()
{
	Do $$$AssertEquals(..Rule("DailyMeasure","hours"),0,"DailyMeasure : heures valides entre 1 et 24")
	Do $$$AssertEquals(..Rule("DailyMeasure","avgv"),0,"DailyMeasure : moyennes entre -50 et 5000")
	Do $$$AssertEquals(..Rule("DailyMeasure","maxavg"),0,"DailyMeasure : maximum >= moyenne")
	Do $$$AssertEquals(..Rule("DailyMeasure","week"),0,"DailyMeasure : WeekStart = lundi de MeasureDate")
	Do $$$AssertEquals(..Rule("DailyMeasure","dates"),0,"DailyMeasure : dates entre 2021-01-01 et aujourd'hui")
	Do $$$AssertEquals(..Rule("DailyMeasure","nocreated"),0,"DailyMeasure : Created renseigné")
	Do $$$AssertEquals(..Rule("AtmoDaily","communes"),0,"AtmoDaily : au moins une commune")
	Do $$$AssertEquals(..Rule("AtmoDaily","idx"),0,"AtmoDaily : indices moyen et maximal entre 1 et 6")
	Do $$$AssertEquals(..Rule("AtmoDaily","degraded"),0,"AtmoDaily : part dégradée entre 0 et 100 %")
	Do $$$AssertEquals(..Rule("AtmoDaily","subindex"),0,"AtmoDaily : sous-indices entre 1 et 6")
	Do $$$AssertEquals(..Rule("AtmoDaily","week"),0,"AtmoDaily : WeekStart = lundi de AtmoDate")
	Do $$$AssertEquals(..Rule("AtmoDaily","dates"),0,"AtmoDaily : dates entre 2023-12-31 et demain")
	Do $$$AssertEquals(..Rule("Weekly","rates"),0,"WeeklyActivity : taux entre 0 et 100 000")
	Do $$$AssertEquals(..Rule("Weekly","week"),0,"WeeklyActivity : WeekStart est un lundi")
	Do $$$AssertEquals(..Rule("Weekly","dates"),0,"WeeklyActivity : semaines entre 2019-12-30 et la semaine prochaine")
	Do $$$AssertEquals(..Rule("Weekly","noage"),0,"WeeklyActivity : classe d'âge renseignée")
}

/// Le croisement est cohérent avec ses sources : une ligne par (département, semaine, pathologie) « Tous âges », air jamais hors échelle.
Method TestCross()
{
	Do $$$AssertEquals(..Rule("Cross","n"),..Rule("Weekly","allages"),"AirEpiWeek : autant de lignes que d'activités hebdomadaires « Tous âges »")
	Do $$$AssertEquals(..Rule("Cross","days"),0,"AirEpiWeek : AtmoDays entre 0 et 7")
	Do $$$AssertEquals(..Rule("Cross","idx"),0,"AirEpiWeek : indice ATMO moyen entre 1 et 6")
	Do $$$AssertEquals(..Rule("Cross","week"),0,"AirEpiWeek : WeekStart est un lundi")
	// l'air d'une semaine du croisement = celui de la table source (contrôle par un département et une semaine ATMO existants)
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 1 Department, WeekStart, AVG(IndexAvg) a FROM Air.AtmoDaily GROUP BY Department, WeekStart ORDER BY WeekStart DESC")
	If (tRS.%SQLCODE=0)&&tRS.%Next() {
		Set tRS2=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) n, MIN(AtmoIndexAvg) lo, MAX(AtmoIndexAvg) hi FROM Sante.AirEpiWeek WHERE Department=? AND WeekStart=?",tRS.%Get("Department"),tRS.%Get("WeekStart"))
		Do tRS2.%Next()
		If +tRS2.%Get("n")>0 {
			Do $$$AssertTrue($ZABS(tRS2.%Get("lo")-tRS.%Get("a"))<0.01,"AirEpiWeek : indice ATMO de la dernière semaine = moyenne d'AtmoDaily")
		}
	}
}

/// Le cube SanteAirEpi contient autant de faits que la table (ignoré tant que le cube n'est pas construit).
Method TestCube()
{
	Set tFact=##class(%DeepSee.Utils).%GetCubeFactClass("SanteAirEpi")
	If tFact="" Do $$$LogMessage("cube SanteAirEpi non construit : contrôle ignoré") Quit
	Set tTable=$TRANSLATE($PIECE(tFact,".",1,*-1),".","_")_"."_$PIECE(tFact,".",*)
	Set tFacts=..Count("SELECT COUNT(*) FROM "_tTable)
	If tFacts=0 Do $$$LogMessage("cube SanteAirEpi non construit : contrôle ignoré") Quit
	Do $$$AssertEquals(tFacts,..Rule("Cross","n"),"cube SanteAirEpi : autant de faits que de lignes dans Sante.AirEpiWeek")
}

/// Aucune erreur de recalcul du croisement ou de synchronisation du cube dans les dernières 24 h (^TodoSante.CrossError).
Method TestNoCrossError()
{
	Set tLimit=$ZDATETIME($HOROLOG-1_","_$PIECE($HOROLOG,",",2),3,1,3),tCount=0,tKey=tLimit
	For {
		Set tKey=$ORDER(^TodoSante.CrossError(tKey))
		Quit:tKey=""
		Set tCount=tCount+1
	}
	Do $$$AssertEquals(tCount,0,"aucune erreur consignée dans ^TodoSante.CrossError depuis 24 h")
}

}
