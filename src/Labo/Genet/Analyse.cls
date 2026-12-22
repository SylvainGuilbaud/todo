/// Analyse de génétique : caryotype, FISH, PCR, panel de gènes ou exome pour une indication clinique (maladie rare, cancer héréditaire, diagnostic prénatal). Le résultat est normal, une anomalie, un variant pathogène ou un variant de signification inconnue (VSI) (aussi appelé test génétique, séquençage, NGS, génomique).
/// <p>Appartient à : application de génétique (espace LABOGENET). Table SQL : Labo_Genet.Analyse.</p>
Class Labo.Genet.Analyse Extends %Persistent [ Final ]
{

/// Sécurité au niveau de la ligne : seuls les rôles de l'application (et LaboToutesDonnees, LaboAdmin) lisent les lignes.
Parameter ROWLEVELSECURITY = 1;

/// Rôles autorisés à lire une nouvelle ligne.
ClassMethod %SecurityPolicy() As %String
{
	Quit ##class(Labo.Common.Securite).Lecteurs("Genet")
}

/// Numéro de l'analyse.
Property Numero As %String(MAXLEN=14) [ Required ];

/// Patient concerné.
Property Patient As Labo.Ref.Patient [ Required ];

/// Généticien ou médecin prescripteur.
Property Prescripteur As Labo.Ref.Medecin;

/// Indication clinique.
Property Indication As %String(VALUELIST=",MALADIE_RARE,CANCER_HEREDITAIRE,PRENATAL,PHARMACOGENETIQUE,DEFICIENCE");

/// Technique : CARYOTYPE, FISH, PCR, PANEL_NGS (panel de gènes en séquençage haut débit), EXOME.
Property Technique As %String(VALUELIST=",CARYOTYPE,FISH,PCR,PANEL_NGS,EXOME");

/// Date du prélèvement.
Property DatePrelevement As %TimeStamp;

/// Date du résultat.
Property DateResultat As %TimeStamp;

/// Jour du prélèvement.
Property JourPrelevement As %Date;

/// Délai de rendu en jours.
Property DelaiJours As %SmallInt;

/// Résultat : NORMAL, ANOMALIE (chromosomique), VARIANT_PATHOGENE, VSI (variant de signification inconnue).
Property Resultat As %String(VALUELIST=",NORMAL,ANOMALIE,VARIANT_PATHOGENE,VSI");

Index UKNumero On Numero [ Unique ];

Index IdxPatient On Patient;

Index IdxJour On JourPrelevement;

Storage Default
{
<Data name="AnalyseDefaultData">
<Value name="1">
<Value>Numero</Value>
</Value>
<Value name="2">
<Value>Patient</Value>
</Value>
<Value name="3">
<Value>Prescripteur</Value>
</Value>
<Value name="4">
<Value>Indication</Value>
</Value>
<Value name="5">
<Value>Technique</Value>
</Value>
<Value name="6">
<Value>DatePrelevement</Value>
</Value>
<Value name="7">
<Value>DateResultat</Value>
</Value>
<Value name="8">
<Value>JourPrelevement</Value>
</Value>
<Value name="9">
<Value>DelaiJours</Value>
</Value>
<Value name="10">
<Value>Resultat</Value>
</Value>
<Value name="11">
<Value>%READERLIST</Value>
</Value>
</Data>
<DataLocation>^Nr2O.EaaZ.1</DataLocation>
<DefaultData>AnalyseDefaultData</DefaultData>
<ExtentLocation>^Nr2O.EaaZ</ExtentLocation>
<IdLocation>^Nr2O.EaaZ.1</IdLocation>
<Index name="IDKEY">
<Location>^Nr2O.EaaZ.1</Location>
</Index>
<Index name="IdxJour">
<Location>^Nr2O.EaaZ.2</Location>
</Index>
<Index name="IdxPatient">
<Location>^Nr2O.EaaZ.3</Location>
</Index>
<Index name="UKNumero">
<Location>^Nr2O.EaaZ.4</Location>
</Index>
<IndexLocation>^Nr2O.EaaZ.I</IndexLocation>
<StreamLocation>^Nr2O.EaaZ.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
