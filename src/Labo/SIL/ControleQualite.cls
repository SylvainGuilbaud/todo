/// Mesure de contrôle qualité interne d'un automate : valeur mesurée sur un échantillon de contrôle comparée à la cible et à l'écart-type (règles de Westgard). Un contrôle non conforme bloque le rendu des résultats de l'automate (aussi appelé CQ, contrôle interne, étalonnage). Stockage COLONNE.
/// <p>Appartient à : application de biologie générale (espace LABOSIL). Table SQL : Labo_SIL.ControleQualite.</p>
Class Labo.SIL.ControleQualite Extends %Persistent [ Final ]
{

/// Stockage colonne pour toutes les propriétés (compression et lecture analytique rapides, pas d'index bitmap).
Parameter STORAGEDEFAULT = "columnar";

/// Automate contrôlé.
Property Automate As Labo.SIL.Automate [ Required ];

/// Examen contrôlé.
Property Examen As Labo.Ref.Examen;

/// Date et heure du contrôle.
Property DateControle As %TimeStamp;

/// Jour du contrôle.
Property JourControle As %Date;

/// Niveau du matériau de contrôle : 1 (bas), 2 (normal), 3 (haut).
Property Niveau As %TinyInt;

/// Valeur mesurée.
Property ValeurMesuree As %Numeric(SCALE=3);

/// Valeur cible du matériau de contrôle.
Property Cible As %Numeric(SCALE=3);

/// Écart-type attendu.
Property EcartType As %Numeric(SCALE=3);

/// 1 si le contrôle respecte les règles (écart inférieur à 2 écarts-types).
Property Conforme As %Boolean;

Storage Default
{
<Data name="_CDM_Automate">
<Attribute>Automate</Attribute>
<ColumnarGlobal>^RZkn.Cqx8.1.V1</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Cible">
<Attribute>Cible</Attribute>
<ColumnarGlobal>^RZkn.Cqx8.1.V2</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Conforme">
<Attribute>Conforme</Attribute>
<ColumnarGlobal>^RZkn.Cqx8.1.V3</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_DateControle">
<Attribute>DateControle</Attribute>
<ColumnarGlobal>^RZkn.Cqx8.1.V4</ColumnarGlobal>
<SmallChunkSize>64000</SmallChunkSize>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_EcartType">
<Attribute>EcartType</Attribute>
<ColumnarGlobal>^RZkn.Cqx8.1.V5</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Examen">
<Attribute>Examen</Attribute>
<ColumnarGlobal>^RZkn.Cqx8.1.V6</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_JourControle">
<Attribute>JourControle</Attribute>
<ColumnarGlobal>^RZkn.Cqx8.1.V7</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_Niveau">
<Attribute>Niveau</Attribute>
<ColumnarGlobal>^RZkn.Cqx8.1.V8</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<Data name="_CDM_ValeurMesuree">
<Attribute>ValeurMesuree</Attribute>
<ColumnarGlobal>^RZkn.Cqx8.1.V9</ColumnarGlobal>
<Structure>vector</Structure>
</Data>
<DataLocation>^RZkn.Cqx8.1</DataLocation>
<ExtentLocation>^RZkn.Cqx8</ExtentLocation>
<IdLocation>^RZkn.Cqx8.1</IdLocation>
<Index name="$ControleQualite">
<Location>^RZkn.Cqx8.2</Location>
</Index>
<Index name="IDKEY">
<Location>^RZkn.Cqx8.1</Location>
</Index>
<IndexLocation>^RZkn.Cqx8.I</IndexLocation>
<StreamLocation>^RZkn.Cqx8.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
