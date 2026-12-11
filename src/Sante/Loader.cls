/// Écriture en lot des tables Air.DailyMeasure, Air.AtmoDaily et Epi.WeeklyActivity pour le chargement massif et les flux de la production.
/// Les lignes sont enregistrées comme des OBJETS (%New / %Save) et non par des INSERT SQL : avec l'audit des instructions SQL activé (voir iris-merge.cpf), un INSERT par ligne
/// produirait une entrée d'audit par ligne (2,3 millions pour un chargement historique, de quoi saturer la base IRISAUDIT et la limite de taille de la licence).
/// Appelée par pyprod/sante_flow.py, qui garde la transaction (un jour remplacé = un DELETE, puis des lots d'INSERT par cette classe).
/// Chaque méthode reçoit un tableau JSON de lignes et renvoie le nombre de lignes enregistrées ; une erreur est levée en exception (la transaction appelante est annulée).
Class Sante.Loader
{

/// Lignes <code>[site, polluant, "AAAA-MM-JJ", "AAAA-MM-JJ" (lundi), moyenne, maximum, heures]</code> -> <class>Air.DailyMeasure</class>.
ClassMethod InsertMeasures(pRows As %String) As %Integer
{
	Set tRows=[].%FromJSON(pRows),tIter=tRows.%GetIterator(),tCount=0
	While tIter.%GetNext(.tKey,.tRow) {
		Set tObj=##class(Air.DailyMeasure).%New()
		Do tObj.StationSetObjectId(tRow.%Get(0))
		Do tObj.PollutantSetObjectId(tRow.%Get(1))
		Set tObj.MeasureDate=$ZDATEH(tRow.%Get(2),3)
		Set tObj.WeekStart=$ZDATEH(tRow.%Get(3),3)
		Set tObj.AvgValue=tRow.%Get(4)
		Set tObj.MaxValue=tRow.%Get(5)
		Set tObj.HoursCount=tRow.%Get(6)
		$$$ThrowOnError(tObj.%Save())
		Set tCount=tCount+1
	}
	Quit tCount
}

/// Lignes <code>[département, "AAAA-MM-JJ", "AAAA-MM-JJ" (lundi), communes, indice moyen, indice max, communes dégradées, % dégradées, NO2, O3, PM10, PM2.5, SO2]</code> -> <class>Air.AtmoDaily</class>.
ClassMethod InsertAtmo(pRows As %String) As %Integer
{
	Set tRows=[].%FromJSON(pRows),tIter=tRows.%GetIterator(),tCount=0
	While tIter.%GetNext(.tKey,.tRow) {
		Set tObj=##class(Air.AtmoDaily).%New()
		Do tObj.DepartmentSetObjectId(tRow.%Get(0))
		Set tObj.AtmoDate=$ZDATEH(tRow.%Get(1),3)
		Set tObj.WeekStart=$ZDATEH(tRow.%Get(2),3)
		Set tObj.CommuneCount=tRow.%Get(3)
		Set tObj.IndexAvg=tRow.%Get(4)
		Set tObj.IndexMax=tRow.%Get(5)
		Set tObj.DegradedCommunes=tRow.%Get(6)
		Set tObj.DegradedPct=tRow.%Get(7)
		Set tObj.NO2Index=tRow.%Get(8)
		Set tObj.O3Index=tRow.%Get(9)
		Set tObj.PM10Index=tRow.%Get(10)
		Set tObj.PM25Index=tRow.%Get(11)
		Set tObj.SO2Index=tRow.%Get(12)
		$$$ThrowOnError(tObj.%Save())
		Set tCount=tCount+1
	}
	Quit tCount
}

/// Lignes <code>[pathologie, département, "AAAA-MM-JJ" (lundi), semaine, classe d'âge, taux urgences, taux hospitalisations, taux SOS]</code> -> <class>Epi.WeeklyActivity</class>.
ClassMethod InsertWeekly(pRows As %String) As %Integer
{
	Set tRows=[].%FromJSON(pRows),tIter=tRows.%GetIterator(),tCount=0
	While tIter.%GetNext(.tKey,.tRow) {
		Set tObj=##class(Epi.WeeklyActivity).%New()
		Do tObj.PathologySetObjectId(tRow.%Get(0))
		Do tObj.DepartmentSetObjectId(tRow.%Get(1))
		Set tObj.WeekStart=$ZDATEH(tRow.%Get(2),3)
		Set tObj.IsoWeek=tRow.%Get(3)
		Set tObj.AgeClass=tRow.%Get(4)
		Set tObj.ErRate=tRow.%Get(5)
		Set tObj.AdmissionRate=tRow.%Get(6)
		Set tObj.SosRate=tRow.%Get(7)
		$$$ThrowOnError(tObj.%Save())
		Set tCount=tCount+1
	}
	Quit tCount
}

}
