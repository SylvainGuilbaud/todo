/// Tâche planifiée (toutes les minutes) : recalcule les métriques applicatives (<method>Meteo.Metrics.Refresh</method>) lues par
/// <class>TodoSAM.Metrics</class>. Installation : <method>Install</method> (appelée par <method>Meteo.Metrics.Install</method>).
Class Meteo.MetricsTask Extends %SYS.Task.Definition
{

Parameter TaskName = "Meteo - métriques Prometheus";

Method OnTask() As %Status
{
	Do ##class(Meteo.Metrics).Refresh()
	Quit $$$OK
}

/// Crée (ou remplace) la tâche, toutes les minutes, dans le namespace courant.
ClassMethod Install(pEveryMinutes As %Integer = 1) As %Status
{
	Set tNS=$NAMESPACE
	New $NAMESPACE
	Set $NAMESPACE="%SYS"
	Set tName=..#TaskName
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM %SYS.Task WHERE Name = ?",tName)
	While tRS.%Next() { Do ##class(%SYS.Task).%DeleteId(tRS.%Get("ID")) }
	Set tTask=##class(%SYS.Task).%New()
	Set tTask.Name=tName
	Set tTask.Description="Mesures applicatives (flux, tables Temperature/Observation) pour Prometheus"
	Set tTask.NameSpace=tNS
	Set tTask.TaskClass="Meteo.MetricsTask"
	Set tTask.TimePeriod=0
	Set tTask.TimePeriodEvery=1
	Set tTask.DailyFrequency=1
	Set tTask.DailyFrequencyTime=0
	Set tTask.DailyIncrement=pEveryMinutes
	Set tTask.DailyStartTime=0
	Set tTask.DailyEndTime=86399
	Set tTask.StartDate=+$HOROLOG
	Set tTask.RunAsUser="_SYSTEM"
	Quit tTask.%Save()
}

}
