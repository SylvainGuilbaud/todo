/// Ligne d'antibiogramme : sensibilité d'un germe cultivé à un antibiotique (sensible, intermédiaire, résistant) avec la concentration minimale inhibitrice (CMI). Sert à guider le traitement et à surveiller les résistances (aussi appelé sensibilité aux antibiotiques, résistance, ATB). Stockage COLONNE.
/// <p>Appartient à : application de microbiologie (espace LABOMICRO). Table SQL : Labo_Micro.Antibiogramme.</p>
Class Labo.Micro.Antibiogramme Extends %Persistent [ Final ]
{


/// Stockage colonne pour toutes les propriétés (compression et lecture analytique rapides, pas d'index bitmap).
Parameter STORAGEDEFAULT = "columnar";

/// Culture testée.
Property Culture As Labo.Micro.Culture [ Required ];

/// Antibiotique testé.
Property Antibiotique As %String(MAXLEN=40) [ Required ];

/// Classe de l'antibiotique.
Property ClasseAntibiotique As %String(VALUELIST=",BETALACTAMINE,FLUOROQUINOLONE,AMINOSIDE,GLYCOPEPTIDE,CARBAPENEME,AUTRE");

/// Concentration minimale inhibitrice, en mg/L.
Property CMI As %Numeric(SCALE=3);

/// S (sensible), I (intermédiaire), R (résistant).
Property Interpretation As %String(VALUELIST=",S,I,R");

/// Germe (copie pour regroupement rapide).
Property Germe As %String(MAXLEN=60);

/// Jour de mise en culture (copie).
Property JourEnsemencement As %Date;

Storage Default
{
<Data name="_CDM_Antibiotique">
<Attribute>Antibiotique</Attribute>
<ColumnarGlobal>^CgAi.DJkn.1.V1</ColumnarGlobal>
<SmallChunkSize>16000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_CMI">
<Attribute>CMI</Attribute>
<ColumnarGlobal>^CgAi.DJkn.1.V2</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_ClasseAntibiotique">
<Attribute>ClasseAntibiotique</Attribute>
<ColumnarGlobal>^CgAi.DJkn.1.V3</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Culture">
<Attribute>Culture</Attribute>
<ColumnarGlobal>^CgAi.DJkn.1.V4</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Germe">
<Attribute>Germe</Attribute>
<ColumnarGlobal>^CgAi.DJkn.1.V5</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Interpretation">
<Attribute>Interpretation</Attribute>
<ColumnarGlobal>^CgAi.DJkn.1.V6</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_JourEnsemencement">
<Attribute>JourEnsemencement</Attribute>
<ColumnarGlobal>^CgAi.DJkn.1.V7</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<DataLocation>^CgAi.DJkn.1</DataLocation>
<ExtentLocation>^CgAi.DJkn</ExtentLocation>
<IdLocation>^CgAi.DJkn.1</IdLocation>
<Index name="$Antibiogramme">
<Location>^CgAi.DJkn.2</Location>
</Index>
<Index name="IDKEY">
<Location>^CgAi.DJkn.1</Location>
</Index>
<IndexLocation>^CgAi.DJkn.I</IndexLocation>
<StreamLocation>^CgAi.DJkn.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
