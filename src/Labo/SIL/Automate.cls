/// Automate (analyseur) du laboratoire qui réalise des analyses et renvoie des résultats au système d'information de laboratoire (SIL). Aussi appelé instrument, analyseur, machine.
/// <p>Appartient à : application de biologie générale (espace LABOSIL). Table SQL : Labo_SIL.Automate.</p>
Class Labo.SIL.Automate Extends %Persistent [ Final ]
{

/// Code unique de l'automate.
Property Code As %String(MAXLEN=12) [ Required ];

/// Nom commercial générique (ex. Analyseur de biochimie A).
Property Nom As %String(MAXLEN=60);

/// Famille d'analyses réalisées.
Property Type As %String(VALUELIST=",HEMATO,BIOCHIMIE,IMMUNO,COAGULATION,URINES");

/// Laboratoire où l'automate est installé.
Property Laboratoire As Labo.Ref.Laboratoire;

/// État de l'automate.
Property Statut As %String(VALUELIST=",EN_SERVICE,MAINTENANCE,HORS_SERVICE");

Index UKCode On Code [ Unique ];

Storage Default
{
<Data name="AutomateDefaultData">
<Value name="1">
<Value>Code</Value>
</Value>
<Value name="2">
<Value>Nom</Value>
</Value>
<Value name="3">
<Value>Type</Value>
</Value>
<Value name="4">
<Value>Laboratoire</Value>
</Value>
<Value name="5">
<Value>Statut</Value>
</Value>
</Data>
<DataLocation>^RZkn.BENz.1</DataLocation>
<DefaultData>AutomateDefaultData</DefaultData>
<ExtentLocation>^RZkn.BENz</ExtentLocation>
<IdLocation>^RZkn.BENz.1</IdLocation>
<Index name="IDKEY">
<Location>^RZkn.BENz.1</Location>
</Index>
<Index name="UKCode">
<Location>^RZkn.BENz.2</Location>
</Index>
<IndexLocation>^RZkn.BENz.I</IndexLocation>
<StreamLocation>^RZkn.BENz.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
