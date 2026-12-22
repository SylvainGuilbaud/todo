/// Échantillon conservé en biobanque : sérum, plasma, ADN, tissu ou urine, rangé dans une boîte d'un conteneur, avec son volume, sa date de collecte et le nombre de décongélations subies (aussi appelé aliquot, ressource biologique, tube stocké). Stockage COLONNE.
/// <p>Appartient à : application de biobanque (espace LABOBANK). Table SQL : Labo_Banque.EchantillonBio.</p>
Class Labo.Banque.EchantillonBio Extends %Persistent [ Final ]
{


/// Stockage colonne pour toutes les propriétés (compression et lecture analytique rapides, pas d'index bitmap).
Parameter STORAGEDEFAULT = "columnar";

/// Numéro de l'échantillon.
Property Numero As %String(MAXLEN=16) [ Required ];

/// Patient donneur.
Property Patient As Labo.Ref.Patient;

/// Collection d'appartenance.
Property Collection As Labo.Banque.Collection;

/// Conteneur de stockage.
Property Conteneur As Labo.Banque.Conteneur;

/// Boîte de stockage.
Property Boite As %String(MAXLEN=8);

/// Position dans la boîte (ex. B07).
Property Position As %String(MAXLEN=4);

/// Nature du matériel biologique.
Property Materiel As %String(VALUELIST=",SERUM,PLASMA,ADN,TISSU,URINE");

/// Volume disponible en microlitres.
Property VolumeUL As %Integer;

/// Date de collecte.
Property DateCollecte As %Date;

/// STOCKE (disponible), CEDE (envoyé à un chercheur), EPUISE (volume épuisé), DETRUIT.
Property Statut As %String(VALUELIST=",STOCKE,CEDE,EPUISE,DETRUIT");

/// Nombre de cycles congélation-décongélation (qualité de l'échantillon).
Property NbDecongelations As %TinyInt;

Storage Default
{
<Data name="_CDM_Boite">
<Attribute>Boite</Attribute>
<ColumnarGlobal>^Bx9W.BhN8.1.V1</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Collection">
<Attribute>Collection</Attribute>
<ColumnarGlobal>^Bx9W.BhN8.1.V2</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Conteneur">
<Attribute>Conteneur</Attribute>
<ColumnarGlobal>^Bx9W.BhN8.1.V3</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_DateCollecte">
<Attribute>DateCollecte</Attribute>
<ColumnarGlobal>^Bx9W.BhN8.1.V4</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Materiel">
<Attribute>Materiel</Attribute>
<ColumnarGlobal>^Bx9W.BhN8.1.V5</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_NbDecongelations">
<Attribute>NbDecongelations</Attribute>
<ColumnarGlobal>^Bx9W.BhN8.1.V6</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Numero">
<Attribute>Numero</Attribute>
<ColumnarGlobal>^Bx9W.BhN8.1.V7</ColumnarGlobal>
<SmallChunkSize>32000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Patient">
<Attribute>Patient</Attribute>
<ColumnarGlobal>^Bx9W.BhN8.1.V8</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Position">
<Attribute>Position</Attribute>
<ColumnarGlobal>^Bx9W.BhN8.1.V9</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Statut">
<Attribute>Statut</Attribute>
<ColumnarGlobal>^Bx9W.BhN8.1.V10</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_VolumeUL">
<Attribute>VolumeUL</Attribute>
<ColumnarGlobal>^Bx9W.BhN8.1.V11</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<DataLocation>^Bx9W.BhN8.1</DataLocation>
<ExtentLocation>^Bx9W.BhN8</ExtentLocation>
<IdLocation>^Bx9W.BhN8.1</IdLocation>
<Index name="$EchantillonBio">
<Location>^Bx9W.BhN8.2</Location>
</Index>
<Index name="IDKEY">
<Location>^Bx9W.BhN8.1</Location>
</Index>
<IndexLocation>^Bx9W.BhN8.I</IndexLocation>
<StreamLocation>^Bx9W.BhN8.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
