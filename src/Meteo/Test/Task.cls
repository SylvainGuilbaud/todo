/// Tâche planifiée : exécute les tests unitaires du data model (structure + données) et consigne le résultat dans ^TodoMeteo.TestRun.
/// En cas d'échec, un avertissement est écrit dans le journal de la console (messages.log). Installation : <method>Install</method>
/// (scripts/install-tests.sh) ; planification : toutes les heures.
Class Meteo.Test.Task Extends %SYS.Task.Definition
{

Parameter TaskName = "Meteo - tests unitaires du data model";

/// Suite à exécuter : structure, data ou all.
Property Suite As %String(VALUELIST = ",all,structure,data") [ InitialExpression = "all" ];

Method OnTask() As %Status
{
	Set tResult=##class(Meteo.Test.Runner).Run(..Suite)
	If 'tResult.ok {
		Do ##class(%SYS.System).WriteToConsoleLog("Meteo tests unitaires ("_..Suite_") : "_tResult.echecs_" assertion(s) en échec, "_tResult.methodesEnErreur_" méthode(s) en erreur ; détail : ^TodoMeteo.TestRun("""_^TodoMeteo.TestRun("last")_""")",0,1)
	}
	Quit $$$OK
}

/// Crée (ou remplace) la tâche horaire dans le namespace TODO. À appeler depuis %SYS : <code>Do ##class(Meteo.Test.Task).Install()</code>.
ClassMethod Install(pEveryMinutes As %Integer = 60) As %Status
{
	New $NAMESPACE
	Set $NAMESPACE="%SYS"
	Set tName=..#TaskName
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM %SYS.Task WHERE Name = ?",tName)
	While tRS.%Next() { Do ##class(%SYS.Task).%DeleteId(tRS.%Get("ID")) }
	Set tTask=##class(%SYS.Task).%New()
	Set tTask.Name=tName
	Set tTask.Description="Tests unitaires (structure et validité des données) du modèle Meteo : résultat dans ^TodoMeteo.TestRun"
	Set tTask.NameSpace="TODO"
	Set tTask.TaskClass="Meteo.Test.Task"
	Set tTask.RunAsUser="_SYSTEM"
	Set tTask.TimePeriod=0                  // chaque jour
	Set tTask.TimePeriodEvery=1
	Set tTask.DailyFrequency=1              // plusieurs fois par jour
	Set tTask.DailyFrequencyTime=1          // ... toutes les N minutes
	Set tTask.DailyIncrement=pEveryMinutes
	Set tTask.DailyStartTime=0
	Set tTask.DailyEndTime=86399
	Set tTask.Priority=0
	Quit tTask.%Save()
}

}
