/// Résultat d'un examen pour une demande : valeur mesurée, unité, interprétation par rapport aux valeurs usuelles (normal, bas, haut, critique), automate utilisé et validation biologique. C'est la table de faits principale de l'analyse de l'activité du laboratoire (aussi appelé analyse réalisée, mesure, valeur biologique, paramètre). Stockage COLONNE.
/// <p>Appartient à : application de biologie générale (espace LABOSIL). Table SQL : Labo_SIL.Resultat.</p>
Class Labo.SIL.Resultat Extends %Persistent [ Final ]
{


/// Stockage colonne pour toutes les propriétés (compression et lecture analytique rapides, pas d'index bitmap).
Parameter STORAGEDEFAULT = "columnar";

/// Demande concernée.
Property Demande As Labo.SIL.Demande [ Required ];

/// Échantillon analysé.
Property Echantillon As Labo.SIL.Echantillon;

/// Examen réalisé (catalogue LOINC).
Property Examen As Labo.Ref.Examen [ Required ];

/// Automate qui a mesuré la valeur.
Property Automate As Labo.SIL.Automate;

/// Valeur mesurée.
Property Valeur As %Numeric(SCALE=3);

/// Interprétation : N (normal), B (bas), H (haut), CB (critique bas), CH (critique haut). Un résultat critique déclenche un appel du prescripteur.
Property Interpretation As %String(VALUELIST=",N,B,H,CB,CH");

/// Date et heure du résultat technique.
Property DateResultat As %TimeStamp;

/// Jour du résultat (regroupement par date).
Property JourResultat As %Date;

/// 1 si le résultat a été validé par un biologiste.
Property Valide As %Boolean;

/// Date et heure de la validation biologique.
Property DateValidation As %TimeStamp;

/// Biologiste médical qui a validé.
Property Biologiste As Labo.Ref.Medecin;

/// Discipline de l'examen (copie pour regroupement rapide).
Property Discipline As %String(MAXLEN=14);

Storage Default
{
<Data name="_CDM_Automate">
<Attribute>Automate</Attribute>
<ColumnarGlobal>^RZkn.YpVJ.1.V1</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Biologiste">
<Attribute>Biologiste</Attribute>
<ColumnarGlobal>^RZkn.YpVJ.1.V2</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_DateResultat">
<Attribute>DateResultat</Attribute>
<ColumnarGlobal>^RZkn.YpVJ.1.V3</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_DateValidation">
<Attribute>DateValidation</Attribute>
<ColumnarGlobal>^RZkn.YpVJ.1.V4</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Demande">
<Attribute>Demande</Attribute>
<ColumnarGlobal>^RZkn.YpVJ.1.V5</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Discipline">
<Attribute>Discipline</Attribute>
<ColumnarGlobal>^RZkn.YpVJ.1.V6</ColumnarGlobal>
<SmallChunkSize>32000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Echantillon">
<Attribute>Echantillon</Attribute>
<ColumnarGlobal>^RZkn.YpVJ.1.V7</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Examen">
<Attribute>Examen</Attribute>
<ColumnarGlobal>^RZkn.YpVJ.1.V8</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Interpretation">
<Attribute>Interpretation</Attribute>
<ColumnarGlobal>^RZkn.YpVJ.1.V9</ColumnarGlobal>
<SmallChunkSize>12800</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_JourResultat">
<Attribute>JourResultat</Attribute>
<ColumnarGlobal>^RZkn.YpVJ.1.V10</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Valeur">
<Attribute>Valeur</Attribute>
<ColumnarGlobal>^RZkn.YpVJ.1.V11</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Valide">
<Attribute>Valide</Attribute>
<ColumnarGlobal>^RZkn.YpVJ.1.V12</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<DataLocation>^RZkn.YpVJ.1</DataLocation>
<ExtentLocation>^RZkn.YpVJ</ExtentLocation>
<IdLocation>^RZkn.YpVJ.1</IdLocation>
<Index name="$Resultat">
<Location>^RZkn.YpVJ.2</Location>
</Index>
<Index name="IDKEY">
<Location>^RZkn.YpVJ.1</Location>
</Index>
<IndexLocation>^RZkn.YpVJ.I</IndexLocation>
<StreamLocation>^RZkn.YpVJ.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
