/// Bloc de paraffine contenant un fragment de tissu inclus, à partir duquel sont réalisées les lames (aussi appelé cassette, bloc d'inclusion, bloc FFPE). Stockage COLONNE.
/// <p>Appartient à : application d'anatomie et cytologie pathologiques et de pathologie numérique (espace LABOANAPATH). Table SQL : Labo_Anapath.Bloc.</p>
Class Labo.Anapath.Bloc Extends %Persistent [ Final ]
{


/// Stockage colonne pour toutes les propriétés (compression et lecture analytique rapides, pas d'index bitmap).
Parameter STORAGEDEFAULT = "columnar";

/// Dossier d'origine.
Property Dossier As Labo.Anapath.Dossier [ Required ];

/// Code-barres du bloc.
Property Code As %String(MAXLEN=16) [ Required ];

/// Fixateur utilisé.
Property Fixation As %String(VALUELIST=",FORMOL,AUTRE,FRAIS");

/// Date et heure de l'inclusion en paraffine.
Property DateInclusion As %TimeStamp;

/// Nombre de lames produites à partir du bloc.
Property NbLames As %TinyInt;

Storage Default
{
<Data name="_CDM_Code">
<Attribute>Code</Attribute>
<ColumnarGlobal>^B54Q.BtH9.1.V1</ColumnarGlobal>
<SmallChunkSize>32000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_DateInclusion">
<Attribute>DateInclusion</Attribute>
<ColumnarGlobal>^B54Q.BtH9.1.V2</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Dossier">
<Attribute>Dossier</Attribute>
<ColumnarGlobal>^B54Q.BtH9.1.V3</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Fixation">
<Attribute>Fixation</Attribute>
<ColumnarGlobal>^B54Q.BtH9.1.V4</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_NbLames">
<Attribute>NbLames</Attribute>
<ColumnarGlobal>^B54Q.BtH9.1.V5</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<DataLocation>^B54Q.BtH9.1</DataLocation>
<ExtentLocation>^B54Q.BtH9</ExtentLocation>
<IdLocation>^B54Q.BtH9.1</IdLocation>
<Index name="$Bloc">
<Location>^B54Q.BtH9.2</Location>
</Index>
<Index name="IDKEY">
<Location>^B54Q.BtH9.1</Location>
</Index>
<IndexLocation>^B54Q.BtH9.I</IndexLocation>
<StreamLocation>^B54Q.BtH9.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
