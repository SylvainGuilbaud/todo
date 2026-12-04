/// Audit applicatif des modifications des tables du modèle : événements utilisateur d'audit (source <b>TODO</b>) émis par les triggers de
/// <class>Meteo.DataSource</class>, <class>Meteo.Country</class>, <class>Meteo.Region</class>, <class>Meteo.Department</class>,
/// <class>Meteo.Station</class>, <class>Meteo.City</class> (type <b>Referentiel</b>) et de <class>Meteo.Observation</class>,
/// <class>Meteo.Temperature</class> (type <b>Mesure</b>) ; noms : <b>Insert</b>, <b>Update</b>, <b>Delete</b>.
/// Les événements sont créés et activés par iris-merge.cpf (CreateEvent). Les tables de messages d'interopérabilité (Ens.MessageHeader,
/// Ens.Request, Ens.Response…) ne sont volontairement pas auditées : elles sont déjà tracées par l'interopérabilité.
/// Les chargements massifs en <code>%NOTRIGGER</code> ne déclenchent pas d'audit.
/// Consultation : <code>SELECT * FROM %SYS.Audit WHERE EventSource = 'TODO'</code> (namespace %SYS).
Class Meteo.Audit
{

Parameter SOURCE = "TODO";

/// Longueur maximale du détail consigné dans l'événement.
Parameter MAXDATA = 2000;

ClassMethod Type(pClass As %String) As %String
{
	Quit $SELECT($LISTFIND($LISTBUILD("Meteo.Observation","Meteo.Temperature"),pClass):"Mesure",1:"Referentiel")
}

ClassMethod Emit(pClass As %String, pName As %String, pData As %String)
{
	// compteur cumulé des écritures par table et opération (^Meteo.Stats, persistant) : exposé en métrique todo_table_writes_total (Meteo.Metrics)
	Do $INCREMENT(^Meteo.Stats(pClass,pName))
	Try {
		Do $SYSTEM.Security.Audit(..#SOURCE,..Type(pClass),pName,$EXTRACT(pData,1,..#MAXDATA),pName_" "_pClass)
	} Catch ex {
		Set ^TodoMeteo.AuditError($ZDATETIME($NOW(),3,1,3),pClass,pName)=ex.DisplayString()
	}
}

ClassMethod Insert(pClass As %String, pId As %String)
{
	Do ..Read(pClass,pId,.tValues)
	Set tText="",tProp=""
	For {
		Set tProp=$ORDER(tValues(tProp)) Quit:tProp=""
		Set tText=tText_tProp_"="_tValues(tProp)_"; "
	}
	Do ..Emit(pClass,"Insert","Table="_pClass_" ID="_pId_" "_tText)
}

ClassMethod Delete(pClass As %String, pId As %String)
{
	Do ..Emit(pClass,"Delete","Table="_pClass_" ID="_pId)
}

/// Appelée par le trigger BEFORE UPDATE : mémorise les valeurs actuelles (global process-private).
ClassMethod Snapshot(pClass As %String, pId As %String)
{
	Kill ^||Meteo.Audit(pClass,pId)
	Try {
		Do ..Read(pClass,pId,.tValues)
		Merge ^||Meteo.Audit(pClass,pId)=tValues
	} Catch ex {
	}
}

/// Appelée par le trigger AFTER UPDATE : consigne les propriétés modifiées (ancienne -> nouvelle valeur).
ClassMethod Update(pClass As %String, pId As %String)
{
	Try {
		Do ..Read(pClass,pId,.tNew)
		Set tChanges="",tProp=""
		For {
			Set tProp=$ORDER(tNew(tProp)) Quit:tProp=""
			Set tOld=$GET(^||Meteo.Audit(pClass,pId,tProp)),tVal=tNew(tProp)
			Set:tOld'=tVal tChanges=tChanges_tProp_": "_tOld_" -> "_tVal_"; "
		}
		Kill ^||Meteo.Audit(pClass,pId)
		Do ..Emit(pClass,"Update","Table="_pClass_" ID="_pId_" "_$SELECT(tChanges="":"(aucune valeur modifiée)",1:tChanges))
	} Catch ex {
		Set ^TodoMeteo.AuditError($ZDATETIME($NOW(),3,1,3),pClass,"Update")=ex.DisplayString()
	}
}

/// Valeurs des propriétés simples et références (hors collections et propriétés calculées) d'une ligne : <var>pValues</var>(propriété) = valeur.
ClassMethod Read(pClass As %String, pId As %String, Output pValues)
{
	Kill pValues
	Set tObj=$CLASSMETHOD(pClass,"%OpenId",pId)
	Quit:'$ISOBJECT(tObj)
	Set tDef=##class(%Dictionary.CompiledClass).%OpenId(pClass)
	For i=1:1:tDef.Properties.Count() {
		Set tP=tDef.Properties.GetAt(i)
		Continue:tP.Private||tP.Calculated||tP.Transient||(tP.Collection'="")||($EXTRACT(tP.Name)="%")
		Set tValue=$PROPERTY(tObj,tP.Name)
		Set pValues(tP.Name)=$SELECT($ISOBJECT(tValue):tValue.%Id(),1:tValue)
	}
}

}
