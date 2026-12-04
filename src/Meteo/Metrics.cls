/// Métriques applicatives exposées à Prometheus par l'API de métriques d'IRIS (<code>/api/monitor/metrics</code>), en plus des métriques
/// système et d'interopérabilité (<code>iris_interop_*</code>, activées par <method>Install</method>) :
/// <ul>
/// <li><b>flux</b> (<code>todo_flow_*</code>) : messages de la production TodoMeteo des dernières 24 h par composant et statut, date du
/// dernier message, erreurs/avertissements du journal d'événements (Ens_Util.Log) sur 1 h ;</li>
/// <li><b>données</b> (<code>todo_temperature_*</code>, <code>todo_observation_*</code>, <code>todo_reference_*</code>) : volumes et
/// fraîcheur de Meteo.Temperature (par origine OBSERVATION/FORECAST) et Meteo.Observation, dernière collecte FORECAST (villes,
/// températures min / moyenne / max), tailles des référentiels.</li>
/// </ul>
/// L'API de métriques s'exécute sans authentification et n'a accès qu'à %SYS (on ne modifie pas ses droits) : les mesures sont donc
/// calculées dans le namespace TODO par la tâche planifiée <class>Meteo.MetricsTask</class> (<method>Refresh</method>), consignées dans
/// ^IRIS.Temp.MeteoMetrics (IRISTEMP, visible de tous les namespaces), puis publiées par la classe SAM <class>TodoSAM.Metrics</class>
/// (importée dans %SYS). Enregistrement : <method>Install</method> (appelé par scripts/bootstrap-iris.sh).
Class Meteo.Metrics
{

/// Active les métriques d'interopérabilité du namespace, installe la classe SAM dans %SYS, l'enregistre auprès de l'API de métriques,
/// crée la tâche de rafraîchissement (toutes les minutes) et fait une première mesure. À appeler dans TODO (idempotent).
ClassMethod Install(pForce As %Boolean = 0, pSamSource As %String = "/src/TodoSAM/Metrics.cls") As %Status
{
	Set tSC=$$$OK
	Try {
		Set tNS=$NAMESPACE
		Do ##class(Ens.Util.Statistics).EnableSAMForNamespace(.tPrev,1)
		Set tSC=##class(Meteo.MetricsTask).Install() Quit:$$$ISERR(tSC)
		Do ..Refresh()
		New $NAMESPACE
		Set $NAMESPACE="%SYS"
		If pForce||'##class(%Dictionary.ClassDefinition).%ExistsId("TodoSAM.Metrics") {
			Set tSC=$SYSTEM.OBJ.Load(pSamSource,"ck") Quit:$$$ISERR(tSC)
		}
		Set tSC=##class(SYS.Monitor.SAM.Config).AddApplicationClass("TodoSAM.Metrics","%SYS")
	} Catch ex { Set tSC=ex.AsStatus() }
	Quit tSC
}

/// Recalcule les mesures et les consigne dans le cache lu par <class>TodoSAM.Metrics</class>.
ClassMethod Refresh()
{
	Kill tM
	Set tStart=$ZHOROLOG
	Do ..Collect(.tM)
	Set tM("collect_seconds")=$ZHOROLOG-tStart
	Kill ^IRIS.Temp.MeteoMetrics
	Merge ^IRIS.Temp.MeteoMetrics("m")=tM
}

/// Calcule toutes les mesures (SQL). Chaque bloc est isolé : une requête en échec n'empêche pas les autres.
ClassMethod Collect(Output pM)
{
	Set tUtcNow=$ZDATETIME($ZTIMESTAMP,3,1,0)
	// ---- flux : messages de la production sur 24 h, par composant cible et statut
	Try {
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT TargetConfigName cfg, Status st, COUNT(*) n, MAX(TimeCreated) lastm FROM Ens.MessageHeader WHERE TimeCreated >= DATEADD(hh,-24,GETUTCDATE()) GROUP BY TargetConfigName, Status")
		While tRS.%Next() {
			Set pM("flow_messages_day","id="_tRS.cfg_";status="_##class(Ens.MessageHeader).StatusLogicalToDisplay(tRS.st))=tRS.n
			Set tE=..Epoch(tRS.lastm,0)
			If tE>$GET(tLast(tRS.cfg)) { Set tLast(tRS.cfg)=tE }
		}
		Set tC=""
		For { Set tC=$ORDER(tLast(tC),1,tE) Quit:tC=""
			Set pM("flow_last_message_timestamp_seconds","id="_tC)=tE
		}
	} Catch ex { Set pM("metrics_errors","id=flow_messages")=1 }
	// ---- flux : événements du journal (Ens_Util.Log) sur 1 h : 2 = Error, 3 = Warning
	Try {
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT ConfigName cfg, Type t, COUNT(*) n FROM Ens_Util.Log WHERE Type IN (2,3) AND TimeLogged >= DATEADD(hh,-1,GETUTCDATE()) GROUP BY ConfigName, Type")
		While tRS.%Next() {
			Set pM("flow_log_events_hour","id="_tRS.cfg_";level="_$CASE(tRS.t,2:"error",:"warning"))=tRS.n
		}
	} Catch ex { Set pM("metrics_errors","id=flow_log")=1 }
	// ---- données : Meteo.Temperature par origine
	Try {
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT Origin o, COUNT(*) n, MAX(RunAt) run, MAX(ForecastDate) d FROM Meteo.Temperature GROUP BY Origin")
		While tRS.%Next() {
			Set pM("temperature_rows","id="_tRS.o)=tRS.n
			Set pM("temperature_last_run_timestamp_seconds","id="_tRS.o)=..Epoch(tRS.run,1)
			Set pM("temperature_last_date_timestamp_seconds","id="_tRS.o)=(tRS.d-47117)*86400
			If tRS.o="FORECAST" { Set tForecastRun=tRS.run }
		}
		// collecte FORECAST la plus récente : villes couvertes et températures
		If $GET(tForecastRun)'="" {
			Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(DISTINCT City) cities, COUNT(*) n, MIN(TempMax) tmin, AVG(TempMean) tavg, MAX(TempMax) tmax FROM Meteo.Temperature WHERE Origin = 'FORECAST' AND RunAt = ? AND ForecastDate = (SELECT MIN(ForecastDate) FROM Meteo.Temperature WHERE Origin = 'FORECAST' AND RunAt = ?)",tForecastRun,tForecastRun)
			If tRS.%Next() {
				Set pM("temperature_last_forecast_cities")=+tRS.cities
				Set pM("temperature_last_forecast_rows")=+tRS.n
				Set pM("temperature_last_forecast_celsius","id=min_of_max")=+tRS.tmin
				Set pM("temperature_last_forecast_celsius","id=mean")=+tRS.tavg
				Set pM("temperature_last_forecast_celsius","id=max_of_max")=+tRS.tmax
			}
		}
		// lignes écrites par les collectes des 24 dernières heures (RunAt : index bitmap)
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT Origin o, COUNT(*) n FROM Meteo.Temperature WHERE RunAt >= DATEADD(hh,-24,NOW()) GROUP BY Origin")
		While tRS.%Next() { Set pM("temperature_rows_written_day","id="_tRS.o)=tRS.n }
	} Catch ex { Set pM("metrics_errors","id=temperature")=1 }
	// ---- données : Meteo.Observation
	Try {
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) n, MAX(ObsDate) d FROM Meteo.Observation")
		If tRS.%Next() {
			Set pM("observation_rows")=tRS.n
			Set pM("observation_last_date_timestamp_seconds")=(tRS.d-47117)*86400
		}
	} Catch ex { Set pM("metrics_errors","id=observation")=1 }
	// ---- écritures cumulées (compteurs ^Meteo.Stats alimentés par les triggers d'audit : hors chargements %NOTRIGGER)
	Try {
		For tT="Meteo.Temperature","Meteo.Observation" {
			For tOp="Insert","Update","Delete" {
				Set pM("table_writes_total","id="_tT_";op="_tOp)=+$GET(^Meteo.Stats(tT,tOp))
			}
		}
	} Catch ex { Set pM("metrics_errors","id=writes")=1 }
	// ---- données : référentiels
	Try {
		For tT="Country","Region","Department","City","Station","DataSource" {
			Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) n FROM Meteo."_tT)
			If tRS.%Next() { Set pM("reference_rows","id="_tT)=tRS.n }
		}
	} Catch ex { Set pM("metrics_errors","id=reference")=1 }
	Set pM("metrics_collect_timestamp_seconds")=..Epoch(tUtcNow,0)
}

/// Secondes depuis 1970 d'un horodatage « AAAA-MM-JJ HH:MM:SS[.fff] » ; pLocal=1 : heure locale du container (convertie en UTC).
ClassMethod Epoch(pTS As %String, pLocal As %Boolean = 0) As %Integer
{
	If pTS="" Quit 0
	Set tStr=$PIECE(pTS,".")
	If $LENGTH(tStr," ")=1 { Set tStr=tStr_" 00:00:00" }
	Try { Set h=$ZDATETIMEH(tStr,3) } Catch { Set h="" }
	If h="" Quit 0
	Set e=($PIECE(h,",")-47117)*86400+$PIECE(h,",",2)
	If pLocal {
		Set z=$ZTIMESTAMP,l=$HOROLOG
		Set off=(($PIECE(l,",")-$PIECE(z,","))*86400)+($PIECE(l,",",2)-$PIECE(z,",",2))
		Set e=e-(off\60*60)
	}
	Quit e
}

}
