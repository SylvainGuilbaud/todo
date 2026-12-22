/// Lien de parenté entre deux patients pour l'arbre familial (généalogie) d'une maladie génétique : père, mère, fratrie, enfant, avec le statut atteint ou non (aussi appelé pedigree, famille, apparenté).
/// <p>Appartient à : application de génétique (espace LABOGENET). Table SQL : Labo_Genet.LienFamilial.</p>
Class Labo.Genet.LienFamilial Extends %Persistent [ Final ]
{

/// Sécurité au niveau de la ligne : seuls les rôles de l'application (et LaboToutesDonnees, LaboAdmin) lisent les lignes.
Parameter ROWLEVELSECURITY = 1;

/// Rôles autorisés à lire une nouvelle ligne.
ClassMethod %SecurityPolicy() As %String
{
	Quit ##class(Labo.Common.Securite).Lecteurs("Genet")
}

/// Patient index.
Property Patient As Labo.Ref.Patient [ Required ];

/// Apparenté.
Property Apparente As Labo.Ref.Patient [ Required ];

/// Lien de parenté de l'apparenté avec le patient.
Property Lien As %String(VALUELIST=",PERE,MERE,FRATRIE,ENFANT");

/// 1 si l'apparenté est atteint de la maladie.
Property Atteint As %Boolean;

Index IdxPatient On Patient;

Storage Default
{
<Data name="LienFamilialDefaultData">
<Value name="1">
<Value>Patient</Value>
</Value>
<Value name="2">
<Value>Apparente</Value>
</Value>
<Value name="3">
<Value>Lien</Value>
</Value>
<Value name="4">
<Value>Atteint</Value>
</Value>
<Value name="5">
<Value>%READERLIST</Value>
</Value>
</Data>
<DataLocation>^Nr2O.lqrh.1</DataLocation>
<DefaultData>LienFamilialDefaultData</DefaultData>
<ExtentLocation>^Nr2O.lqrh</ExtentLocation>
<IdLocation>^Nr2O.lqrh.1</IdLocation>
<Index name="IDKEY">
<Location>^Nr2O.lqrh.1</Location>
</Index>
<Index name="IdxPatient">
<Location>^Nr2O.lqrh.2</Location>
</Index>
<IndexLocation>^Nr2O.lqrh.I</IndexLocation>
<StreamLocation>^Nr2O.lqrh.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
