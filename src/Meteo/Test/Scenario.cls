/// Scénario de tests unitaires %UnitTest : PROVOQUE volontairement des erreurs de structure et de données, vérifie que les suites
/// <class>Meteo.Test.Structure</class> et <class>Meteo.Test.Data</class> les DÉTECTENT, puis RESTAURE et vérifie le retour au vert.
/// Chaque défaut détecté est tracé dans les résultats (<code>$$$LogMessage</code>) : le portail %UnitTest affiche, scénario par scénario, les assertions
/// qui sont passées au rouge. Les exécutions internes des suites sont conservées dans le portail sous le libellé « SCENARIO <code> - … » : celles qui détectent l'erreur y sont en échec (rouge).
/// 
/// À lancer à la demande (jamais par la tâche horaire) : <code>scripts/run-tests.sh scenario</code> ou le notebook todo-unittest-portail.
/// Les modifications de structure ne portent que sur de petites tables (DataSource, Country, Region, GlobalAnomaly) ; les erreurs de données
/// utilisent des lignes de test supprimées ensuite. Garde-fou : le scénario ne démarre que si le data model est sain.
Class Meteo.Test.Scenario Extends %UnitTest.TestCase
{

Property OldLatitude As %String;

/// Dossier des sources (montées dans le container) : sert à restaurer les classes modifiées.
Parameter SRC = "/src/Meteo/";

// ===== Outils =====

/// Les exécutions internes des suites SONT conservées dans le portail %UnitTest, sous un libellé explicite (colonne ConfigurationName) :
/// celles qui détectent l'erreur provoquée y apparaissent en échec, avec le détail des assertions rouges.
Method Inner(pSuite As %String, pLabel As %String) As %DynamicObject [ Private ]
{
	Quit ##class(Meteo.Test.Runner).Run(pSuite,0,0,1,pLabel)
}

/// Les suites doivent signaler l'erreur provoquée : trace chaque défaut détecté, puis vérifie qu'un défaut précis figure parmi eux.
Method Expect(pId As %String, pSuite As %String, pText As %String) [ Private ]
{
	Set tRes=..Inner(pSuite,"SCENARIO "_pId_" - erreur provoquée, suite "_pSuite_" (échecs attendus)")
	Do $$$LogMessage(pId_" : suite "_pSuite_" -> "_tRes.echecs_" assertion(s) en échec, "_tRes.methodesEnErreur_" méthode(s) en erreur")
	Set tFound=0,tIter=tRes.echecsDetail.%GetIterator()
	While tIter.%GetNext(,.tItem) {
		Do $$$LogMessage(pId_" DÉTECTÉ : "_tItem.test_" : "_tItem.description)
		If tItem.description[pText Set tFound=1
	}
	Do $$$AssertTrue('tRes.ok,pId_" : l'erreur provoquée est détectée par la suite "_pSuite)
	Do $$$AssertTrue(tFound,pId_" : le défaut attendu ("_pText_") figure parmi les échecs")
}

Method ExpectGreen(pId As %String, pSuite As %String) [ Private ]
{
	Set tRes=..Inner(pSuite,"SCENARIO "_pId_" - après restauration, suite "_pSuite_" (vert)")
	Do $$$AssertTrue(tRes.ok,pId_" : après restauration, la suite "_pSuite_" est de nouveau verte ("_tRes.assertions_" assertions, "_tRes.echecs_" en échec)")
}

/// Restaure une classe depuis sa source versionnée (annule toute modification de structure).
Method Restore(pClass As %String) [ Private ]
{
	Set tSC=$SYSTEM.OBJ.Load(..#SRC_pClass_".cls","ck-d")
	Do $$$AssertStatusOK(tSC,"restauration de Meteo."_pClass_" depuis les sources")
}

Method Compile(pClass As %String) [ Private ]
{
	Set tSC=$SYSTEM.OBJ.Compile("Meteo."_pClass,"ck-d")
	$$$ThrowOnError(tSC)
}

Method SQL(pSQL As %String, pArgs...) As %Integer [ Private ]
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,pSQL,pArgs...)
	If tRS.%SQLCODE<0 $$$ThrowStatus($$$ERROR($$$GeneralError,"SQL : "_tRS.%Message_" ("_pSQL_")"))
	Quit tRS.%SQLCODE
}

// ===== Garde-fou et nettoyage =====

Method OnBeforeAllTests() As %Status
{
	Set tRes=..Inner("all","SCENARIO - état de référence avant les erreurs (vert)")
	If 'tRes.ok {
		Do $$$LogMessage("Le data model n'est pas sain : scénario annulé ("_tRes.echecs_" assertion(s) en échec). Corriger d'abord.")
		Quit $$$ERROR($$$GeneralError,"data model non sain avant le scénario")
	}
	Do $$$LogMessage("État de référence : "_tRes.assertions_" assertions, tout est vert")
	Quit $$$OK
}

/// Filet de sécurité : quoi qu'il arrive, remet les classes et supprime les lignes de test.
Method OnAfterAllTests() As %Status
{
	Try {
		For tClass="DataSource","Country","Region","GlobalAnomaly" { Do ..Restore(tClass) }
		Do ..SQL("DELETE FROM Meteo.Observation WHERE ObsDate = ?",$ZDATEH("1900-01-02",3))
		Do ..SQL("DELETE %NOCHECK %NOTRIGGER FROM Meteo.Temperature WHERE City = '99999'")
		Kill ^TodoMeteo.CubeSyncError
	} Catch ex {
		Do $$$LogMessage("Nettoyage final : "_ex.DisplayString())
	}
	Quit $$$OK
}

// ===== A. Erreurs de STRUCTURE =====

/// A1 : colonne ajoutée hors modèle (propriété créée dans la base, absente des sources versionnées).
Method TestA1ColonneAjoutee()
{
	Try {
		Set tCls=##class(%Dictionary.ClassDefinition).%OpenId("Meteo.DataSource")
		Set tProp=##class(%Dictionary.PropertyDefinition).%New()
		Set tProp.parent=tCls,tProp.Name="Commentaire",tProp.Type="%String"
		Do tProp.Parameters.SetAt("50","MAXLEN")
		$$$ThrowOnError(tProp.%Save())
		Kill tProp,tCls
		Do ..Compile("DataSource")
		Do ..Expect("A1","structure","Commentaire")
	} Catch ex { Do $$$AssertFailure("A1 : "_ex.DisplayString()) }
	Do ..Restore("DataSource")
	Do ..ExpectGreen("A1","structure")
}

/// A2 : type de colonne modifié (Country.Name : VARCHAR(100) -> VARCHAR(10)).
Method TestA2TypeModifie()
{
	Try {
		Set tProp=##class(%Dictionary.PropertyDefinition).%OpenId("Meteo.Country||Name")
		Do tProp.Parameters.SetAt("10","MAXLEN")
		$$$ThrowOnError(tProp.%Save())
		Kill tProp
		Do ..Compile("Country")
		Do ..Expect("A2","structure","Country|Name")
	} Catch ex { Do $$$AssertFailure("A2 : "_ex.DisplayString()) }
	Do ..Restore("Country")
	Do ..ExpectGreen("A2","structure")
}

/// A3 : clé étrangère Region.Country supprimée.
Method TestA3CleEtrangereSupprimee()
{
	Try {
		$$$ThrowOnError(##class(%Dictionary.ForeignKeyDefinition).%DeleteId("Meteo.Region||FKRegionCountry"))
		Do ..Compile("Region")
		Do ..Expect("A3","structure","FKRegionCountry")
	} Catch ex { Do $$$AssertFailure("A3 : "_ex.DisplayString()) }
	Do ..Restore("Region")
	Do ..ExpectGreen("A3","structure")
}

/// A4 : contrainte d'unicité GlobalAnomaly(Year, Month) supprimée.
Method TestA4UniciteSupprimee()
{
	Try {
		$$$ThrowOnError(##class(%Dictionary.IndexDefinition).%DeleteId("Meteo.GlobalAnomaly||UKYearMonth"))
		Do ..Compile("GlobalAnomaly")
		Do ..Expect("A4","structure","UKYearMonth")
	} Catch ex { Do $$$AssertFailure("A4 : "_ex.DisplayString()) }
	Do ..Restore("GlobalAnomaly")
	Do ..ExpectGreen("A4","structure")
}

/// A5 : trigger d'audit supprimé de Meteo.Country.
Method TestA5TriggerSupprime()
{
	Try {
		$$$ThrowOnError(##class(%Dictionary.TriggerDefinition).%DeleteId("Meteo.Country||AuditInsert"))
		Do ..Compile("Country")
		Do ..Expect("A5","structure","AuditInsert")
	} Catch ex { Do $$$AssertFailure("A5 : "_ex.DisplayString()) }
	Do ..Restore("Country")
	Do ..ExpectGreen("A5","structure")
}

// ===== B. Erreurs APPLICATIVES (données) =====

/// B1 : observation de Paris aux valeurs aberrantes (+99,9 / -60 °C, -5 mm), date fictive 2 janvier 1900.
Method TestB1ValeursAberrantes()
{
	Set tDate=$ZDATEH("1900-01-02",3)
	Try {
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 1 StationId FROM Meteo.Station WHERE City = '75056' AND Source = 'METEOFRANCE' ORDER BY StationId")
		Do tRS.%Next() Set tStation=tRS.%GetData(1)
		Do ..SQL("INSERT INTO Meteo.Observation (Station, ObsDate, PrecipMm, TempMin, TempMax, TempAvg, WindAvg) VALUES (?, ?, -5, -60, 99.9, 20, 10)",tStation,tDate)
		Do ..Expect("B1","data","TempMax")
	} Catch ex { Do $$$AssertFailure("B1 : "_ex.DisplayString()) }
	Try { Do ..SQL("DELETE FROM Meteo.Observation WHERE ObsDate = ?",tDate) } Catch ex { Do $$$AssertFailure("B1 nettoyage : "_ex.DisplayString()) }
	Do ..ExpectGreen("B1","data")
}

/// B2 : latitude de Paris modifiée à 123 degrés (hors du globe) ; l'UPDATE laisse une trace d'audit TODO.
Method TestB2ReferentielInvalide()
{
	Try {
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT Latitude FROM Meteo.City WHERE CityCode = '75056'")
		Do tRS.%Next() Set ..OldLatitude=tRS.%GetData(1)
		Do ..SQL("UPDATE Meteo.City SET Latitude = 123 WHERE CityCode = '75056'")
		Do ..Expect("B2","data","coordonnées")
	} Catch ex { Do $$$AssertFailure("B2 : "_ex.DisplayString()) }
	Try { Do ..SQL("UPDATE Meteo.City SET Latitude = ? WHERE CityCode = '75056'",..OldLatitude) } Catch ex { Do $$$AssertFailure("B2 restauration : "_ex.DisplayString()) }
	Do ..ExpectGreen("B2","data")
}

/// B3 : température orpheline (ville 99999 inexistante) insérée en contournant contrôles et triggers : le cube n'est plus synchronisé.
Method TestB3OrphelineEtCubeDesynchronise()
{
	Try {
		Do ..SQL("INSERT %NOCHECK %NOTRIGGER INTO Meteo.Temperature (RunAt, Origin, City, ForecastDate, TempMax, TempMin, TempMean) VALUES ('2000-01-01 00:00:00', 'OBSERVATION', '99999', ?, 10, 5, 7)",$ZDATEH("2000-01-01",3))
		Do ..Expect("B3","data","Temperature.City")
		Do ..Expect("B3","data","cube MeteoTemperature")
	} Catch ex { Do $$$AssertFailure("B3 : "_ex.DisplayString()) }
	Try { Do ..SQL("DELETE %NOCHECK %NOTRIGGER FROM Meteo.Temperature WHERE City = '99999'") } Catch ex { Do $$$AssertFailure("B3 nettoyage : "_ex.DisplayString()) }
	Do ..ExpectGreen("B3","data")
}

/// B4 : erreur de synchronisation consignée dans ^TodoMeteo.CubeSyncError.
Method TestB4ErreurDeSynchro()
{
	Try {
		Set ^TodoMeteo.CubeSyncError("2026-01-01 00:00:00","MeteoTemperature","1")="erreur simulée pour le scénario de test"
		Do ..Expect("B4","data","CubeSyncError")
	} Catch ex { Do $$$AssertFailure("B4 : "_ex.DisplayString()) }
	Kill ^TodoMeteo.CubeSyncError
	Do ..ExpectGreen("B4","data")
}

}
