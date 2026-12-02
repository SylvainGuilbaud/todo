/// Aide pour la page « Production Configuration » : trace les liens BS -> BP -> BO.
/// Le portail ne dessine un lien que si la classe de l'hôte redéfinit <code>OnGetConnections</code> ; les classes générées
/// par pyprod ne le font pas. <code>scripts/pyprod-load.sh</code> ajoute donc à chaque hôte une méthode qui appelle
/// <method>Add</method>, laquelle lit les paramètres « cible » de l'élément de production.
Class Todo.Prod.Connections
{

/// Ajoute à <var>pArray</var> les éléments de production désignés par les paramètres de <var>pItem</var> dont le nom
/// contient « Target » (TargetConfigNames, GeocodingTarget, StoreTarget…) : une valeur peut lister plusieurs noms séparés par des virgules.
ClassMethod Add(ByRef pArray As %String, pItem As Ens.Config.Item)
{
	For i=1:1:pItem.Settings.Count() {
		Set tSetting=pItem.Settings.GetAt(i)
		Continue:tSetting.Target'="Host"
		Continue:$ZCONVERT(tSetting.Name,"U")'["TARGET"
		For j=1:1:$LENGTH(tSetting.Value,",") {
			Set tName=$ZSTRIP($PIECE(tSetting.Value,",",j),"<>W")
			Set:tName'="" pArray(tName)=""
		}
	}
}

/// Ajoute (ou met à jour) la méthode <code>OnGetConnections</code> des classes d'hôtes (service, processus, opération) d'un package,
/// puis les recompile. Renvoie le nombre de classes modifiées.
ClassMethod InstallInPackage(pPackage As %String) As %Integer
{
	Set tCount=0
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT Name FROM %Dictionary.ClassDefinition WHERE Name %STARTSWITH ? AND Super IN ('Ens.BusinessService','Ens.BusinessProcess','Ens.BusinessOperation')",pPackage_".")
	While tRS.%Next() {
		Set tName=tRS.%Get("Name")
		Set tClass=##class(%Dictionary.ClassDefinition).%OpenId(tName)
		Continue:'$ISOBJECT(tClass)
		Set tId=tName_"||OnGetConnections"
		Set tMethod=$SELECT(##class(%Dictionary.MethodDefinition).%ExistsId(tId):##class(%Dictionary.MethodDefinition).%OpenId(tId),1:##class(%Dictionary.MethodDefinition).%New())
		Set tMethod.parent=tClass,tMethod.Name="OnGetConnections",tMethod.ClassMethod=1
		Set tMethod.FormalSpec="*pArray:%String,pItem:Ens.Config.Item"
		Set tMethod.Description="Liens affichés par le portail (ajouté par scripts/pyprod-load.sh) : voir Todo.Prod.Connections."
		Do tMethod.Implementation.Clear()
		Do tMethod.Implementation.WriteLine(" Do ##super(.pArray,pItem)")
		Do tMethod.Implementation.WriteLine(" Do ##class(Todo.Prod.Connections).Add(.pArray,pItem)")
		Set tSC=tMethod.%Save()
		Set:tSC tSC=$SYSTEM.OBJ.Compile(tName,"ck-d")
		Set:tSC tCount=tCount+1
		Write:'tSC tName,": ",$SYSTEM.Status.GetErrorText(tSC),!
	}
	Quit tCount
}

}
