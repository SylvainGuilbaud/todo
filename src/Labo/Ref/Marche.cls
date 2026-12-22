/// Marché géographique regroupant des pays : France, pays frontaliers (Allemagne, Belgique, Espagne, Italie, Suisse), autres marchés européens (Chypre, Grèce, Islande, Pays-Bas, Portugal, Royaume-Uni), marchés hors Europe (aussi appelé zone géographique, international, export). Référentiel partagé.
/// <p>Appartient à : référentiel commun (bases LABO_REF_DATA / LABO_COMMON_CODE). Table SQL : Labo_Ref.Marche.</p>
Class Labo.Ref.Marche Extends %Persistent [ Final ]
{

/// Libellé du marché (France, Pays frontaliers, Autres marchés européens, Marchés hors Europe).
Property Libelle As %String(MAXLEN=40) [ Required ];

Index UKLibelle On Libelle [ Unique ];

Storage Default
{
<Data name="MarcheDefaultData">
<Value name="1">
<Value>Libelle</Value>
</Value>
</Data>
<DataLocation>^Labo.Ref.MarcheD</DataLocation>
<DefaultData>MarcheDefaultData</DefaultData>
<IdLocation>^Labo.Ref.MarcheD</IdLocation>
<IndexLocation>^Labo.Ref.MarcheI</IndexLocation>
<StreamLocation>^Labo.Ref.MarcheS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
