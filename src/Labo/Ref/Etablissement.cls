/// Établissement de santé ou structure de soins qui prescrit des analyses ou héberge un laboratoire : centre hospitalier universitaire (CHU), centre hospitalier (CH), clinique, laboratoire de ville (privé), EHPAD. Référentiel partagé par toutes les applications du laboratoire (aussi appelé hôpital, structure, site de soins, client).
/// <p>Appartient à : référentiel commun (bases LABO_REF_DATA / LABO_COMMON_CODE). Table SQL : Labo_Ref.Etablissement.</p>
Class Labo.Ref.Etablissement Extends %Persistent [ Final ]
{

/// Code court unique de l'établissement (ex. CHU-01).
Property Code As %String(MAXLEN=12) [ Required ];

/// Nom de l'établissement.
Property Nom As %String(MAXLEN=80) [ Required ];

/// Catégorie : CHU (centre hospitalier universitaire), CH (centre hospitalier), CLINIQUE, LABO_PRIVE (laboratoire de ville), EHPAD.
Property Type As %String(VALUELIST=",CHU,CH,CLINIQUE,LABO_PRIVE,EHPAD");

/// Adresse de l'établissement (rue, code postal, lien vers la ville, donc la région, le pays et le marché).
Property Adresse As Labo.Ref.Adresse;

Index UKCode On Code [ Unique ];

Index IdxType On Type;

Index IdxVille On Adresse.Ville;



Storage Default
{
<Data name="EtablissementDefaultData">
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
<Value>Adresse</Value>
</Value>
</Data>
<DataLocation>^Labo.Ref.EtablissementD</DataLocation>
<DefaultData>EtablissementDefaultData</DefaultData>
<IdLocation>^Labo.Ref.EtablissementD</IdLocation>
<IndexLocation>^Labo.Ref.EtablissementI</IndexLocation>
<StreamLocation>^Labo.Ref.EtablissementS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
