/// Culture microbiologique d'un prélèvement (urine, sang, expectoration, plaie, liquide céphalo-rachidien, selles) : positive ou négative, germe identifié, délai d'identification. Équivalent du résultat d'un examen bactériologique (aussi appelé ECBU, hémoculture, bactériologie, mise en culture). Stockage COLONNE.
/// <p>Appartient à : application de microbiologie (espace LABOMICRO). Table SQL : Labo_Micro.Culture.</p>
Class Labo.Micro.Culture Extends %Persistent [ Final ]
{


/// Stockage colonne pour toutes les propriétés (compression et lecture analytique rapides, pas d'index bitmap).
Parameter STORAGEDEFAULT = "columnar";

/// Numéro de la culture.
Property Numero As %String(MAXLEN=14) [ Required ];

/// Numéro de tube de l'échantillon d'origine (application de biologie générale).
Property EchantillonSIL As %String(MAXLEN=16);

/// Patient concerné.
Property Patient As Labo.Ref.Patient [ Required ];

/// Médecin prescripteur.
Property Prescripteur As Labo.Ref.Medecin;

/// Établissement prescripteur.
Property Etablissement As Labo.Ref.Etablissement;

/// Nature du prélèvement : URINE (ECBU), SANG (hémoculture), EXPECTORATION, PLAIE, LCR (liquide céphalo-rachidien), SELLES (coproculture).
Property TypePrelevement As %String(VALUELIST=",URINE,SANG,EXPECTORATION,PLAIE,LCR,SELLES");

/// Date et heure de mise en culture.
Property DateEnsemencement As %TimeStamp;

/// Jour de mise en culture.
Property JourEnsemencement As %Date;

/// 1 si la culture est positive (croissance de micro-organismes).
Property Positive As %Boolean;

/// Micro-organisme identifié (ex. Escherichia coli).
Property Germe As %String(MAXLEN=60);

/// Grande famille du germe.
Property FamilleGerme As %String(VALUELIST=",ENTEROBACTERIE,COCCI_GRAM_POSITIF,BACILLE_NON_FERMENTANT,LEVURE,AUTRE");

/// Délai entre mise en culture et identification, en heures.
Property DelaiIdentificationH As %SmallInt;

Storage Default
{
<Data name="_CDM_DateEnsemencement">
<Attribute>DateEnsemencement</Attribute>
<ColumnarGlobal>^CgAi.CDTW.1.V1</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_DelaiIdentificationH">
<Attribute>DelaiIdentificationH</Attribute>
<ColumnarGlobal>^CgAi.CDTW.1.V2</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_EchantillonSIL">
<Attribute>EchantillonSIL</Attribute>
<ColumnarGlobal>^CgAi.CDTW.1.V3</ColumnarGlobal>
<SmallChunkSize>32000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Etablissement">
<Attribute>Etablissement</Attribute>
<ColumnarGlobal>^CgAi.CDTW.1.V4</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_FamilleGerme">
<Attribute>FamilleGerme</Attribute>
<ColumnarGlobal>^CgAi.CDTW.1.V5</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Germe">
<Attribute>Germe</Attribute>
<ColumnarGlobal>^CgAi.CDTW.1.V6</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_JourEnsemencement">
<Attribute>JourEnsemencement</Attribute>
<ColumnarGlobal>^CgAi.CDTW.1.V7</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Numero">
<Attribute>Numero</Attribute>
<ColumnarGlobal>^CgAi.CDTW.1.V8</ColumnarGlobal>
<SmallChunkSize>32000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Patient">
<Attribute>Patient</Attribute>
<ColumnarGlobal>^CgAi.CDTW.1.V9</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Positive">
<Attribute>Positive</Attribute>
<ColumnarGlobal>^CgAi.CDTW.1.V10</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Prescripteur">
<Attribute>Prescripteur</Attribute>
<ColumnarGlobal>^CgAi.CDTW.1.V11</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_TypePrelevement">
<Attribute>TypePrelevement</Attribute>
<ColumnarGlobal>^CgAi.CDTW.1.V12</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<DataLocation>^CgAi.CDTW.1</DataLocation>
<ExtentLocation>^CgAi.CDTW</ExtentLocation>
<IdLocation>^CgAi.CDTW.1</IdLocation>
<Index name="$Culture">
<Location>^CgAi.CDTW.2</Location>
</Index>
<Index name="IDKEY">
<Location>^CgAi.CDTW.1</Location>
</Index>
<IndexLocation>^CgAi.CDTW.I</IndexLocation>
<StreamLocation>^CgAi.CDTW.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
