/// Pays (nation, country) rattaché à un marché géographique. Référentiel partagé par patients, établissements, laboratoires et médecins.
/// <p>Appartient à : référentiel commun (bases LABO_REF_DATA / LABO_COMMON_CODE). Table SQL : Labo_Ref.Pays.</p>
Class Labo.Ref.Pays Extends %Persistent [ Final ]
{

/// Nom du pays.
Property Nom As %String(MAXLEN=40) [ Required ];

/// Marché auquel appartient le pays.
Property Marche As Labo.Ref.Marche [ Required ];

Index UKNom On Nom [ Unique ];

Index IdxMarche On Marche;

Storage Default
{
<Data name="PaysDefaultData">
<Value name="1">
<Value>Nom</Value>
</Value>
<Value name="2">
<Value>Marche</Value>
</Value>
</Data>
<DataLocation>^Labo.Ref.PaysD</DataLocation>
<DefaultData>PaysDefaultData</DefaultData>
<IdLocation>^Labo.Ref.PaysD</IdLocation>
<IndexLocation>^Labo.Ref.PaysI</IndexLocation>
<StreamLocation>^Labo.Ref.PaysS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
