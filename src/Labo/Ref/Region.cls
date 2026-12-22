/// Région administrative ou subdivision d'un pays (région française, land, province, état, canton, etc.). Référentiel partagé.
/// <p>Appartient à : référentiel commun (bases LABO_REF_DATA / LABO_COMMON_CODE). Table SQL : Labo_Ref.Region.</p>
Class Labo.Ref.Region Extends %Persistent [ Final ]
{

/// Nom de la région ou de la subdivision.
Property Nom As %String(MAXLEN=60) [ Required ];

/// Pays de la région.
Property Pays As Labo.Ref.Pays [ Required ];

Index IdxPays On Pays;

Index IdxNom On (Pays, Nom);

Storage Default
{
<Data name="RegionDefaultData">
<Value name="1">
<Value>Nom</Value>
</Value>
<Value name="2">
<Value>Pays</Value>
</Value>
</Data>
<DataLocation>^Labo.Ref.RegionD</DataLocation>
<DefaultData>RegionDefaultData</DefaultData>
<IdLocation>^Labo.Ref.RegionD</IdLocation>
<IndexLocation>^Labo.Ref.RegionI</IndexLocation>
<StreamLocation>^Labo.Ref.RegionS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
