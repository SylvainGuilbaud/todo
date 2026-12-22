/// Collection d'échantillons de la biobanque (centre de ressources biologiques) constituée pour une thématique de recherche : oncologie, maladies rares, maladies infectieuses, maladies cardiovasculaires, neurologie (aussi appelé cohorte, collection biologique, biothèque).
/// <p>Appartient à : application de biobanque (espace LABOBANK). Table SQL : Labo_Banque.Collection.</p>
Class Labo.Banque.Collection Extends %Persistent [ Final ]
{

/// Code unique de la collection.
Property Code As %String(MAXLEN=12) [ Required ];

/// Nom de la collection.
Property Nom As %String(MAXLEN=80);

/// Thématique de recherche.
Property Thematique As %String(VALUELIST=",ONCOLOGIE,MALADIES_RARES,INFECTIEUX,CARDIOVASCULAIRE,NEUROLOGIE");

/// Responsable scientifique.
Property Responsable As Labo.Ref.Medecin;

Index UKCode On Code [ Unique ];

Storage Default
{
<Data name="CollectionDefaultData">
<Value name="1">
<Value>Code</Value>
</Value>
<Value name="2">
<Value>Nom</Value>
</Value>
<Value name="3">
<Value>Thematique</Value>
</Value>
<Value name="4">
<Value>Responsable</Value>
</Value>
</Data>
<DataLocation>^Bx9W.DHJI.1</DataLocation>
<DefaultData>CollectionDefaultData</DefaultData>
<ExtentLocation>^Bx9W.DHJI</ExtentLocation>
<IdLocation>^Bx9W.DHJI.1</IdLocation>
<Index name="IDKEY">
<Location>^Bx9W.DHJI.1</Location>
</Index>
<Index name="UKCode">
<Location>^Bx9W.DHJI.2</Location>
</Index>
<IndexLocation>^Bx9W.DHJI.I</IndexLocation>
<StreamLocation>^Bx9W.DHJI.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
