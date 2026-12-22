/// Ville ou commune de résidence ou d'implantation. Elle donne accès à la région, au pays et au marché (ville > région > pays > marché). Référentiel partagé.
/// <p>Appartient à : référentiel commun (bases LABO_REF_DATA / LABO_COMMON_CODE). Table SQL : Labo_Ref.Ville.</p>
Class Labo.Ref.Ville Extends %Persistent [ Final ]
{

/// Nom de la ville.
Property Nom As %String(MAXLEN=60) [ Required ];

/// Code du département français (ex. 38, 69, 2A) ou de la subdivision étrangère (ex. BY, ON).
Property Departement As %String(MAXLEN=6);

/// Région ou subdivision de la ville (qui donne le pays puis le marché).
Property Region As Labo.Ref.Region [ Required ];

Index IdxRegion On Region;

Index IdxNom On Nom;

Storage Default
{
<Data name="VilleDefaultData">
<Value name="1">
<Value>Nom</Value>
</Value>
<Value name="2">
<Value>Departement</Value>
</Value>
<Value name="3">
<Value>Region</Value>
</Value>
</Data>
<DataLocation>^Labo.Ref.VilleD</DataLocation>
<DefaultData>VilleDefaultData</DefaultData>
<IdLocation>^Labo.Ref.VilleD</IdLocation>
<IndexLocation>^Labo.Ref.VilleI</IndexLocation>
<StreamLocation>^Labo.Ref.VilleS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
