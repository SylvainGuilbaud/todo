/// Variant génétique détecté lors d'une analyse : gène, position, nomenclature HGVS, classe de pathogénicité de 1 (bénin) à 5 (pathogène) et zygotie (aussi appelé mutation, SNV, altération, anomalie moléculaire). Stockage COLONNE.
/// <p>Appartient à : application de génétique (espace LABOGENET). Table SQL : Labo_Genet.Variant.</p>
Class Labo.Genet.Variant Extends %Persistent [ Final ]
{


/// Stockage colonne pour toutes les propriétés (compression et lecture analytique rapides, pas d'index bitmap).
Parameter STORAGEDEFAULT = "columnar";

/// Analyse d'origine.
Property Analyse As Labo.Genet.Analyse [ Required ];

/// Symbole du gène (ex. BRCA1, CFTR).
Property Gene As %String(MAXLEN=12) [ Required ];

/// Chromosome (1 à 22, X, Y).
Property Chromosome As %String(MAXLEN=2);

/// Position génomique.
Property Position As %Integer;

/// Nomenclature HGVS du variant.
Property HGVS As %String(MAXLEN=40);

/// Classe de pathogénicité : 1 bénin, 2 probablement bénin, 3 signification inconnue, 4 probablement pathogène, 5 pathogène.
Property Classe As %TinyInt;

/// Zygotie du variant.
Property Zygotie As %String(VALUELIST=",HETEROZYGOTE,HOMOZYGOTE,HEMIZYGOTE");

Storage Default
{
<Data name="_CDM_Analyse">
<Attribute>Analyse</Attribute>
<ColumnarGlobal>^Nr2O.B9WV.1.V1</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Chromosome">
<Attribute>Chromosome</Attribute>
<ColumnarGlobal>^Nr2O.B9WV.1.V2</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Classe">
<Attribute>Classe</Attribute>
<ColumnarGlobal>^Nr2O.B9WV.1.V3</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Gene">
<Attribute>Gene</Attribute>
<ColumnarGlobal>^Nr2O.B9WV.1.V4</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_HGVS">
<Attribute>HGVS</Attribute>
<ColumnarGlobal>^Nr2O.B9WV.1.V5</ColumnarGlobal>
<SmallChunkSize>16000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Position">
<Attribute>Position</Attribute>
<ColumnarGlobal>^Nr2O.B9WV.1.V6</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Zygotie">
<Attribute>Zygotie</Attribute>
<ColumnarGlobal>^Nr2O.B9WV.1.V7</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<DataLocation>^Nr2O.B9WV.1</DataLocation>
<ExtentLocation>^Nr2O.B9WV</ExtentLocation>
<IdLocation>^Nr2O.B9WV.1</IdLocation>
<Index name="$Variant">
<Location>^Nr2O.B9WV.2</Location>
</Index>
<Index name="IDKEY">
<Location>^Nr2O.B9WV.1</Location>
</Index>
<IndexLocation>^Nr2O.B9WV.I</IndexLocation>
<StreamLocation>^Nr2O.B9WV.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
