/// Lame histologique ou cytologique colorée, éventuellement numérisée (pathologie numérique : image haute résolution consultable à l'écran). Coloration standard HES ou immunohistochimie (IHC) (aussi appelé préparation microscopique, slide, image numérique, WSI). Stockage COLONNE.
/// <p>Appartient à : application d'anatomie et cytologie pathologiques et de pathologie numérique (espace LABOANAPATH). Table SQL : Labo_Anapath.Lame.</p>
Class Labo.Anapath.Lame Extends %Persistent [ Final ]
{


/// Stockage colonne pour toutes les propriétés (compression et lecture analytique rapides, pas d'index bitmap).
Parameter STORAGEDEFAULT = "columnar";

/// Bloc d'origine.
Property Bloc As Labo.Anapath.Bloc [ Required ];

/// Code-barres de la lame.
Property Code As %String(MAXLEN=18) [ Required ];

/// Coloration : HES (hématéine-éosine-safran, standard), IHC (immunohistochimie), PAS, GIEMSA, PAPANICOLAOU (cytologie cervicale).
Property Coloration As %String(VALUELIST=",HES,IHC,PAS,GIEMSA,PAPANICOLAOU");

/// 1 si la lame a été numérisée (pathologie numérique).
Property Numerisee As %Boolean;

/// Résolution de numérisation, en microns par pixel (0.25 = x40).
Property ResolutionMicrons As %Numeric(SCALE=2);

/// Taille de l'image numérique, en mégaoctets.
Property TailleMo As %Integer;

/// Date et heure de la coloration.
Property DateColoration As %TimeStamp;

Storage Default
{
<Data name="_CDM_Bloc">
<Attribute>Bloc</Attribute>
<ColumnarGlobal>^B54Q.BXTq.1.V1</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Code">
<Attribute>Code</Attribute>
<ColumnarGlobal>^B54Q.BXTq.1.V2</ColumnarGlobal>
<SmallChunkSize>32000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Coloration">
<Attribute>Coloration</Attribute>
<ColumnarGlobal>^B54Q.BXTq.1.V3</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_DateColoration">
<Attribute>DateColoration</Attribute>
<ColumnarGlobal>^B54Q.BXTq.1.V4</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Numerisee">
<Attribute>Numerisee</Attribute>
<ColumnarGlobal>^B54Q.BXTq.1.V5</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_ResolutionMicrons">
<Attribute>ResolutionMicrons</Attribute>
<ColumnarGlobal>^B54Q.BXTq.1.V6</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TailleMo">
<Attribute>TailleMo</Attribute>
<ColumnarGlobal>^B54Q.BXTq.1.V7</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<DataLocation>^B54Q.BXTq.1</DataLocation>
<ExtentLocation>^B54Q.BXTq</ExtentLocation>
<IdLocation>^B54Q.BXTq.1</IdLocation>
<Index name="$Lame">
<Location>^B54Q.BXTq.2</Location>
</Index>
<Index name="IDKEY">
<Location>^B54Q.BXTq.1</Location>
</Index>
<IndexLocation>^B54Q.BXTq.I</IndexLocation>
<StreamLocation>^B54Q.BXTq.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
