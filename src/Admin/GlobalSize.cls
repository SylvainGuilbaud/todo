/// Historique de la taille exacte des globales de la base de données du namespace (un cliché par exécution de
/// <class>Admin.GlobalSizeTask</class>). Lu par le notebook todo-globales-classes.ipynb pour éviter de tout recalculer.
Class Admin.GlobalSize Extends %Persistent
{

/// Les modifications (dont l'indicateur Latest) alimentent le cube AdminGlobalSize via %SynchronizeCube (appelé par la tâche).
Parameter DSTIME = "AUTO";

/// Horodatage du cliché (identique pour toutes les globales d'une même exécution).
Property RunAt As %TimeStamp [ Required ];

/// Répertoire de la base de données mesurée (une globale peut exister dans plusieurs bases).
Property DatabaseDir As %String(MAXLEN = 255);

/// Nom de la globale, sans « ^ ».
Property GlobalName As %String(MAXLEN = 255) [ Required ];

/// Mo utilisés (mesure exacte : tous les blocs sont parcourus).
Property UsedMB As %Double;

/// Mo alloués.
Property AllocatedMB As %Double;

/// Famille de la globale : Application, BI / cubes (DeepSee), Interopérabilité (Ens, messages de flux), Autres.
Property Family As %String(MAXLEN = 60);

/// Classe propriétaire de la globale (stockage compilé, y compris les index d'extent set) ; vide pour une globale technique.
Property Owner As %String(MAXLEN = 255);

/// 1 pour le cliché le plus récent (dimension « Cliché » du cube), 0 pour l'historique.
Property Latest As %Boolean [ InitialExpression = 0 ];

Index RunIdx On (RunAt, DatabaseDir, GlobalName) [ Unique ];

Index GlobalIdx On GlobalName;

/// Dernier cliché complet : <code>SELECT GlobalName, UsedMB FROM Admin.GlobalSize WHERE RunAt = (SELECT MAX(RunAt) FROM Admin.GlobalSize)</code>
ClassMethod LastRun() As %TimeStamp
{
	&sql(SELECT MAX(RunAt) INTO :tRun FROM Admin.GlobalSize)
	Quit $Get(tRun)
}

Storage Default
{
<Data name="GlobalSizeDefaultData">
<Value name="1">
<Value>RunAt</Value>
</Value>
<Value name="2">
<Value>DatabaseDir</Value>
</Value>
<Value name="3">
<Value>GlobalName</Value>
</Value>
<Value name="4">
<Value>UsedMB</Value>
</Value>
<Value name="5">
<Value>AllocatedMB</Value>
</Value>
<Value name="6">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="7">
<Value>Owner</Value>
</Value>
<Value name="8">
<Value>Latest</Value>
</Value>
<Value name="9">
<Value>Family</Value>
</Value>
</Data>
<DataLocation>^Admin.GlobalSizeD</DataLocation>
<DefaultData>GlobalSizeDefaultData</DefaultData>
<IdLocation>^Admin.GlobalSizeD</IdLocation>
<IndexLocation>^Admin.GlobalSizeI</IndexLocation>
<StreamLocation>^Admin.GlobalSizeS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
