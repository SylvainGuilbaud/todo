/// Reconstruction de <class>Sante.AirEpiWeek</class> (croisement air × santé, par département et semaine) et synchronisation du cube
/// <code>SanteAirEpi</code>. Appelée par les opérations d'enregistrement de la production après chaque flux, et à la fin d'un chargement massif.
/// Une erreur est consignée dans <code>^TodoSante.CrossError</code>.
Class Sante.Cross
{

/// Recalcule les semaines dont le lundi est compris entre <var>pFrom</var> et <var>pTo</var> (dates $HOROLOG ; vide : toutes les semaines),
/// puis synchronise le cube. Une transaction protège le remplacement : en cas d'erreur, l'état précédent est conservé.
ClassMethod RefreshWeeks(pFrom As %Integer = "", pTo As %Integer = "", pSync As %Boolean = 1) As %Status
{
	Set tSC=$$$OK
	Set tFrom=$SELECT(pFrom="":0,1:pFrom), tTo=$SELECT(pTo="":2900000,1:pTo)
	// les flux Geod'air, ATMO et SPF peuvent terminer en même temps : un seul recalcul à la fois
	Lock +^TodoSante.Cross:120
	If '$TEST Quit $$$ERROR($$$GeneralError,"Sante.Cross : verrou occupé depuis plus de 120 s")
	Try {
		Kill ^||SanteAir
		// 1. agrégats de l'air par (département, semaine), calculés UNE fois : indice ATMO puis concentrations des stations de fond
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT Department, WeekStart, AVG(IndexAvg), MAX(IndexMax), AVG(DegradedPct), COUNT(*) FROM Air.AtmoDaily WHERE WeekStart >= ? AND WeekStart <= ? GROUP BY Department, WeekStart",tFrom,tTo)
		If tRS.%SQLCODE<0 $$$ThrowStatus($$$ERROR($$$GeneralError,"agrégat ATMO : SQLCODE "_tRS.%SQLCODE_" "_tRS.%Message))
		While tRS.%Next() {
			Set ^||SanteAir(tRS.%GetData(1),tRS.%GetData(2),"A")=$LISTBUILD(tRS.%GetData(3),tRS.%GetData(4),tRS.%GetData(5),tRS.%GetData(6))
		}
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT s.Department, m.WeekStart, m.Pollutant, AVG(m.AvgValue) FROM Air.DailyMeasure m JOIN Air.Station s ON s.ID = m.Station "
			_"WHERE m.WeekStart >= ? AND m.WeekStart <= ? AND s.InfluenceType = 'Fond' AND s.Department IS NOT NULL AND m.Pollutant IN ('NO2','O3','PM10','PM2.5','SO2') "
			_"GROUP BY s.Department, m.WeekStart, m.Pollutant",tFrom,tTo)
		If tRS.%SQLCODE<0 $$$ThrowStatus($$$ERROR($$$GeneralError,"agrégat polluants : SQLCODE "_tRS.%SQLCODE_" "_tRS.%Message))
		While tRS.%Next() {
			Set ^||SanteAir(tRS.%GetData(1),tRS.%GetData(2),"P",tRS.%GetData(3))=tRS.%GetData(4)
		}
		// 2. remplacement des semaines concernées : un DELETE puis des objets (pas d'INSERT par ligne : audit SQL, voir Sante.Loader)
		TSTART
		&sql(DELETE FROM Sante.AirEpiWeek WHERE WeekStart >= :tFrom AND WeekStart <= :tTo)
		If (SQLCODE'=0)&&(SQLCODE'=100) $$$ThrowStatus($$$ERROR($$$GeneralError,"DELETE Sante.AirEpiWeek : SQLCODE "_SQLCODE_" "_$GET(%msg)))
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT Pathology, Department, WeekStart, IsoWeek, ErRate, AdmissionRate, SosRate FROM Epi.WeeklyActivity WHERE AgeClass = 'Tous âges' AND WeekStart >= ? AND WeekStart <= ?",tFrom,tTo)
		If tRS.%SQLCODE<0 $$$ThrowStatus($$$ERROR($$$GeneralError,"lecture Epi.WeeklyActivity : SQLCODE "_tRS.%SQLCODE_" "_tRS.%Message))
		While tRS.%Next() {
			Set tDep=tRS.%GetData(2),tWeek=tRS.%GetData(3)
			Set tObj=##class(Sante.AirEpiWeek).%New()
			Do tObj.PathologySetObjectId(tRS.%GetData(1))
			Do tObj.DepartmentSetObjectId(tDep)
			Set tObj.WeekStart=tWeek
			Set tObj.IsoWeek=tRS.%GetData(4)
			Set tObj.ErRate=tRS.%GetData(5)
			Set tObj.AdmissionRate=tRS.%GetData(6)
			Set tObj.SosRate=tRS.%GetData(7)
			If $DATA(^||SanteAir(tDep,tWeek,"A"),tAtmo) {
				Set tObj.AtmoIndexAvg=$LISTGET(tAtmo,1),tObj.AtmoIndexMax=$LISTGET(tAtmo,2),tObj.AtmoDegradedPct=$LISTGET(tAtmo,3),tObj.AtmoDays=$LISTGET(tAtmo,4)
			}
			Set tObj.NO2Avg=$GET(^||SanteAir(tDep,tWeek,"P","NO2"))
			Set tObj.O3Avg=$GET(^||SanteAir(tDep,tWeek,"P","O3"))
			Set tObj.PM10Avg=$GET(^||SanteAir(tDep,tWeek,"P","PM10"))
			Set tObj.PM25Avg=$GET(^||SanteAir(tDep,tWeek,"P","PM2.5"))
			Set tObj.SO2Avg=$GET(^||SanteAir(tDep,tWeek,"P","SO2"))
			$$$ThrowOnError(tObj.%Save())
		}
		TCOMMIT
	} Catch ex {
		If $TLEVEL>0 TROLLBACK
		Set tSC=ex.AsStatus()
		Set ^TodoSante.CrossError($ZDATETIME($NOW(),3,1,3))=$SYSTEM.Status.GetErrorText(tSC)
	}
	Kill ^||SanteAir
	If $$$ISOK(tSC)&&pSync Set tSC=..SyncCube()
	Lock -^TodoSante.Cross
	Quit tSC
}

/// Synchronise le cube <code>SanteAirEpi</code> avec les modifications de <class>Sante.AirEpiWeek</class> (DSTIME) ; sans effet tant que le cube n'est pas construit.
ClassMethod SyncCube() As %Status
{
	Set tSC=$$$OK
	Try {
		Set tFact=##class(%DeepSee.Utils).%GetCubeFactClass("SanteAirEpi")
		If tFact="" Return $$$OK
		If '##class(%Dictionary.CompiledClass).%ExistsId(tFact) Return $$$OK
		// le verrou du cube peut être pris un instant par une construction ou une autre synchronisation : 4 essais espacés de 15 s
		For tTry=1:1:4 {
			Set tSC=##class(%DeepSee.Utils).%SynchronizeCube("SanteAirEpi")
			If $$$ISOK(tSC) Quit
			If $SYSTEM.Status.GetErrorText(tSC)'["Unable to obtain the lock" Quit
			Hang 15
		}
		If $$$ISOK(tSC) Set tSC=##class(%DeepSee.Utils).%DeleteObsoleteCache("SANTEAIREPI")
	} Catch ex {
		Set tSC=ex.AsStatus()
	}
	If $$$ISERR(tSC) Set ^TodoSante.CrossError($ZDATETIME($NOW(),3,1,3))=$SYSTEM.Status.GetErrorText(tSC)
	Quit tSC
}

}
