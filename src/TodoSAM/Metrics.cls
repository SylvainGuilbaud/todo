/// Source de métriques SAM (Prometheus) du projet : publie, sous le préfixe <code>todo_</code>, les mesures calculées dans le namespace
/// TODO par <class>Meteo.Metrics</class> et consignées dans ^IRIS.Temp.MeteoMetrics. Cette classe est compilée dans <b>%SYS</b> (scripts/bootstrap-iris.sh),
/// car l'API <code>/api/monitor/metrics</code> s'exécute sans authentification et n'a accès qu'à %SYS : elle ne lit qu'une global temporaire.
/// Cache : <code>^IRIS.Temp.MeteoMetrics("m",nom[,"id=x;clé=y"])=valeur</code>.
Class TodoSAM.Metrics Extends %SYS.Monitor.SAM.Abstract
{

Parameter PRODUCT = "todo";

Method GetSensors() As %Status
{
	Set tName=""
	For {
		Set tName=$ORDER(^IRIS.Temp.MeteoMetrics("m",tName)) Quit:tName=""
		If $DATA(^IRIS.Temp.MeteoMetrics("m",tName))#2 {
			Do ..SetSensor(tName,^IRIS.Temp.MeteoMetrics("m",tName))
		}
		Set tL=""
		For {
			Set tL=$ORDER(^IRIS.Temp.MeteoMetrics("m",tName,tL),1,tVal) Quit:tL=""
			Kill tLabels
			Set tLabels("id")=$PIECE($PIECE(tL,";"),"=",2)
			For i=2:1:$LENGTH(tL,";") { Set tLabels($PIECE($PIECE(tL,";",i),"=",1))=$PIECE($PIECE(tL,";",i),"=",2) }
			Do ..SetSensorLabels(tName,tVal,.tLabels)
		}
	}
	Quit $$$OK
}

}
