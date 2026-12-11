/// Exécution des tests unitaires du data model (Meteo.Test.Structure, Meteo.Test.Data, Meteo.Test.Sante) et synthèse des résultats.
/// Utilisé par la tâche planifiée horaire (<class>Meteo.Test.Task</class>), par scripts/run-tests.sh et par le notebook todo-tests-unitaires.
/// Les classes de test sont déjà compilées dans TODO : <code>%UnitTest.Manager</code> les exécute avec /noload, en s'appuyant sur le dossier
/// des sources monté dans le container (/src).
Class Meteo.Test.Runner
{

/// Dossier racine des tests pour %UnitTest.Manager : contient Meteo/Test/*.cls (sources montées dans le container).
Parameter ROOT = "/src";

/// Nombre d'exécutions conservées dans ^TodoMeteo.TestRun.
Parameter KEEP = 500;

ClassMethod Classes(pSuite As %String = "all") As %List
{
	Quit $CASE($ZCONVERT(pSuite,"L"),
		"structure":$LISTBUILD("Meteo.Test.Structure"),
		"data":$LISTBUILD("Meteo.Test.Data"),
		"sante":$LISTBUILD("Meteo.Test.Sante"),
		"scenario":$LISTBUILD("Meteo.Test.Scenario"),
		:$LISTBUILD("Meteo.Test.Structure","Meteo.Test.Data","Meteo.Test.Sante"))
}

/// Exécute une suite (<b>structure</b>, <b>data</b>, <b>sante</b> ou <b>all</b>) et renvoie la synthèse (%DynamicObject) :
/// {suite, debut, dureeSecondes, instance, assertions, reussies, echecs, methodesEnErreur, echecsDetail:[{test, description}], ok}.
/// La suite <b>scenario</b> (Meteo.Test.Scenario) provoque volontairement des erreurs : elle n'est jamais incluse dans <b>all</b> ni dans la tâche horaire.
/// <var>pDisplay</var> : 1 pour afficher le détail de %UnitTest sur le périphérique courant.
/// <var>pRecord</var> : 0 pour ne pas consigner la synthèse dans ^TodoMeteo.TestRun.
/// <var>pKeep</var> : 0 pour supprimer les instances de test de %UnitTest après synthèse (elles n'apparaissent alors pas dans le portail).
/// <var>pLabel</var> : libellé affiché dans la colonne ConfigurationName du portail %UnitTest, pour retrouver l'exécution.
ClassMethod Run(pSuite As %String = "all", pDisplay As %Boolean = 0, pRecord As %Boolean = 1, pKeep As %Boolean = 1, pLabel As %String = "") As %DynamicObject
{
	Set tStart=$ZHOROLOG,tBegin=$ZDATETIME($NOW(),3,1,3)
	Set tOldRoot=$GET(^UnitTestRoot)
	Set ^UnitTestRoot=..#ROOT
	Set tQSpec="/noload/nodelete/run"
	If 'pDisplay Set tQSpec=tQSpec_"/displaylog=0"
	Set tSC=$$$OK,tPtr=0,tIds=""
	Set:(pSuite="scenario")&&(pLabel="") pLabel="SCENARIO complet (Meteo.Test.Scenario)"
	Set tIO=$IO
	Try {
		If 'pDisplay { Open "/dev/null":"W":0  Use "/dev/null" }
		While $LISTNEXT(..Classes(pSuite),tPtr,tClass) {
			Set tBefore=$ORDER(^UnitTest.Result(""),-1)
			Set tSC=##class(%UnitTest.Manager).RunTest("Meteo/Test:"_tClass,tQSpec)
			// l'instance de CET appel est la première créée après tBefore (les appels imbriqués d'un scénario en créent d'autres, plus tard)
			Set tId=$ORDER(^UnitTest.Result(tBefore))
			Set:tId'="" tIds=tIds_$LISTBUILD(tId)
			If $$$ISERR(tSC) Quit
		}
	} Catch ex {
		Set tSC=ex.AsStatus()
	}
	Use tIO
	Close:'pDisplay "/dev/null"
	If tOldRoot'="" { Set ^UnitTestRoot=tOldRoot } Else { Kill ^UnitTestRoot }
	Set tResult=..Summary(tIds)
	Do tResult.%Set("suite",pSuite)
	Do tResult.%Set("debut",tBegin)
	Do tResult.%Set("dureeSecondes",$ZHOROLOG-tStart)
	If $$$ISERR(tSC) {
		Do tResult.%Set("erreurExecution",$SYSTEM.Status.GetErrorText(tSC))
		Do tResult.%Set("ok",0,"boolean")
	}
	Do tResult.%Set("portail","http://localhost:8480/csp/sys/%25UnitTest.Portal.Indices.cls?$NAMESPACE=TODO&Index="_tResult.instance)
	Do:pRecord ..Record(tResult)
	Set tPtr=0
	While $LISTNEXT(tIds,tPtr,tId) {
		If 'pKeep {
			Do ##class(%UnitTest.Result.TestInstance).%DeleteId(tId)
		} ElseIf pLabel'="" {
			Set tInstance=##class(%UnitTest.Result.TestInstance).%OpenId(tId)
			If $ISOBJECT(tInstance) { Set tInstance.ConfigurationName=pLabel Do tInstance.%Save() }
		}
	}
	Quit tResult
}

/// Synthèse des instances de test %UnitTest données (liste d'identifiants).
ClassMethod Summary(pIds As %List = "") As %DynamicObject
{
	Set tResult={}
	Set tPassed=0,tFailed=0,tBadMethods=0,tDetails=[]
	Set tInList="",tPtr=0
	While $LISTNEXT(pIds,tPtr,tId) { Set tInList=tInList_$SELECT(tInList="":"",1:",")_(+tId) }
	Set:tInList="" tInList="0"
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT a.Status st, a.Description d, a.TestMethod->Name mname, a.TestMethod->TestCase->Name cname FROM %UnitTest_Result.TestAssert a WHERE a.TestMethod->TestCase->TestSuite->TestInstance IN ("_tInList_")")
	While tRS.%Next() {
		If tRS.%Get("st") { Set tPassed=tPassed+1 }
		Else { Set tFailed=tFailed+1 Do tDetails.%Push({"test":(tRS.%Get("cname")_":"_tRS.%Get("mname")),"description":(tRS.%Get("d"))}) }
	}
	// méthodes de test en erreur sans assertion échouée : exception ObjectScript, erreur d'initialisation…
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT m.Name mname, m.TestCase->Name cname, m.ErrorDescription e FROM %UnitTest_Result.TestMethod m WHERE m.TestCase->TestSuite->TestInstance IN ("_tInList_") AND m.Status = 0 AND m.ErrorDescription IS NOT NULL AND m.ErrorDescription <> '' AND NOT EXISTS (SELECT 1 FROM %UnitTest_Result.TestAssert a2 WHERE a2.TestMethod = m.ID AND a2.Status = 0)")
	While tRS.%Next() { Set tBadMethods=tBadMethods+1 Do tDetails.%Push({"test":(tRS.%Get("cname")_":"_tRS.%Get("mname")),"description":(tRS.%Get("e"))}) }
	Do tResult.%Set("instance",+$LISTGET(pIds,1))
	Do tResult.%Set("assertions",tPassed+tFailed)
	Do tResult.%Set("reussies",tPassed)
	Do tResult.%Set("echecs",tFailed)
	Do tResult.%Set("methodesEnErreur",tBadMethods)
	Do tResult.%Set("echecsDetail",tDetails)
	Do tResult.%Set("ok",((tFailed=0)&&(tBadMethods=0)&&(tPassed>0)),"boolean")
	Quit tResult
}

/// Historique : ^TodoMeteo.TestRun(horodatage) = JSON de la synthèse ; ^TodoMeteo.TestRun = dernier horodatage.
ClassMethod Record(pResult As %DynamicObject)
{
	Set tKey=$ZDATETIME($NOW(),3,1,3)
	Set ^TodoMeteo.TestRun(tKey)=pResult.%ToJSON()
	Set ^TodoMeteo.TestRun("last")=tKey
	Set tCount=0,tK="" For { Set tK=$ORDER(^TodoMeteo.TestRun(tK)) Quit:tK=""  Set:tK'="last" tCount=tCount+1 }
	Set tK=""
	While tCount>..#KEEP { Set tK=$ORDER(^TodoMeteo.TestRun(tK)) Quit:tK=""  If tK'="last" { Kill ^TodoMeteo.TestRun(tK) Set tCount=tCount-1 } }
}

/// Affiche une synthèse lisible de la dernière exécution (ou de <var>pResult</var>).
ClassMethod Print(pResult As %DynamicObject = "")
{
	If '$ISOBJECT(pResult) Set pResult={}.%FromJSON(^TodoMeteo.TestRun(^TodoMeteo.TestRun("last")))
	Write:pResult.%IsDefined("portail") "Portail %UnitTest : ",pResult.portail,!
	Write pResult.suite," : ",$SELECT(pResult.ok:"OK",1:"ECHEC")," - ",pResult.assertions," assertions, ",pResult.reussies," réussies, ",pResult.echecs," en échec, ",pResult.methodesEnErreur," méthode(s) en erreur (",$FNUMBER(pResult.dureeSecondes,"",1)," s)",!
	Set tIter=pResult.echecsDetail.%GetIterator()
	While tIter.%GetNext(,.tItem) { Write "  - ",tItem.test," : ",tItem.description,! }
}

}
