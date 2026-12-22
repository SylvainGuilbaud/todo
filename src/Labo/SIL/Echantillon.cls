/// Échantillon biologique (tube) prélevé pour une demande : type de tube, date de prélèvement, réception au laboratoire et conformité. Un échantillon non conforme (hémolysé, coagulé, volume insuffisant) doit être re-prélevé (aussi appelé tube, prélèvement, spécimen). Stockage COLONNE (table volumineuse, lecture analytique).
/// <p>Appartient à : application de biologie générale (espace LABOSIL). Table SQL : Labo_SIL.Echantillon.</p>
Class Labo.SIL.Echantillon Extends %Persistent [ Final ]
{


/// Stockage colonne pour toutes les propriétés (compression et lecture analytique rapides, pas d'index bitmap).
Parameter STORAGEDEFAULT = "columnar";

/// Demande à laquelle l'échantillon appartient.
Property Demande As Labo.SIL.Demande [ Required ];

/// Numéro de tube (code-barres) unique.
Property Barcode As %String(MAXLEN=16) [ Required ];

/// Type de tube.
Property Tube As %String(VALUELIST=",EDTA,HEPARINE,SEC,FLUORURE,CITRATE,URINE,AUTRE");

/// Date et heure du prélèvement au lit du patient.
Property DatePrelevement As %TimeStamp;

/// Date et heure de réception au laboratoire.
Property DateReception As %TimeStamp;

/// 1 si l'échantillon est conforme, 0 sinon.
Property Conforme As %Boolean;

/// Motif de non-conformité : HEMOLYSE, COAGULE, VOLUME (insuffisant), IDENTIFICATION (erreur d'étiquette), TRANSPORT (délai ou température).
Property MotifNonConformite As %String(VALUELIST=",HEMOLYSE,COAGULE,VOLUME,IDENTIFICATION,TRANSPORT");

/// Délai entre prélèvement et réception, en minutes.
Property DelaiAcheminementMin As %SmallInt;

Storage Default
{
<Data name="_CDM_Barcode">
<Attribute>Barcode</Attribute>
<ColumnarGlobal>^RZkn.D87R.1.V1</ColumnarGlobal>
<SmallChunkSize>32000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Conforme">
<Attribute>Conforme</Attribute>
<ColumnarGlobal>^RZkn.D87R.1.V2</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_DatePrelevement">
<Attribute>DatePrelevement</Attribute>
<ColumnarGlobal>^RZkn.D87R.1.V3</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_DateReception">
<Attribute>DateReception</Attribute>
<ColumnarGlobal>^RZkn.D87R.1.V4</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_DelaiAcheminementMin">
<Attribute>DelaiAcheminementMin</Attribute>
<ColumnarGlobal>^RZkn.D87R.1.V5</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Demande">
<Attribute>Demande</Attribute>
<ColumnarGlobal>^RZkn.D87R.1.V6</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_MotifNonConformite">
<Attribute>MotifNonConformite</Attribute>
<ColumnarGlobal>^RZkn.D87R.1.V7</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Tube">
<Attribute>Tube</Attribute>
<ColumnarGlobal>^RZkn.D87R.1.V8</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<DataLocation>^RZkn.D87R.1</DataLocation>
<ExtentLocation>^RZkn.D87R</ExtentLocation>
<IdLocation>^RZkn.D87R.1</IdLocation>
<Index name="$Echantillon">
<Location>^RZkn.D87R.2</Location>
</Index>
<Index name="IDKEY">
<Location>^RZkn.D87R.1</Location>
</Index>
<IndexLocation>^RZkn.D87R.I</IndexLocation>
<StreamLocation>^RZkn.D87R.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
