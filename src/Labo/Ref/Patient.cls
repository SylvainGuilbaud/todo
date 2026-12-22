/// Patient dont des analyses, prélèvements, dossiers ou consentements sont gérés par le laboratoire. Données entièrement synthétiques (aucune personne réelle). Référentiel patient unique partagé par toutes les applications : biologie générale, microbiologie, anatomie pathologique, génétique, biobanque (aussi appelé personne, malade, identité patient, IPP).
/// <p>Appartient à : référentiel commun (bases LABO_REF_DATA / LABO_COMMON_CODE). Table SQL : Labo_Ref.Patient.</p>
Class Labo.Ref.Patient Extends %Persistent [ Final ]
{

/// Sécurité au niveau de la ligne : seuls les rôles de l'application (et LaboToutesDonnees, LaboAdmin) lisent les lignes.
Parameter ROWLEVELSECURITY = 1;

/// Rôles autorisés à lire une nouvelle ligne.
ClassMethod %SecurityPolicy() As %String
{
	Quit ##class(Labo.Common.Securite).Lecteurs("Ref")
}

/// Identifiant permanent du patient (IPP), unique.
Property IPP As %String(MAXLEN=12) [ Required ];

/// Nom de famille.
Property Nom As %String(MAXLEN=40) [ Required ];

/// Prénom.
Property Prenom As %String(MAXLEN=40);

/// Date de naissance.
Property DateNaissance As %Date;

/// Sexe administratif, codes de la table HL7 0001 (PID-8) : M (Male, masculin), F (Female, féminin), O (Other, autre), U (Unknown, inconnu), A (Ambiguous, ambigu), N (Not applicable, non applicable). Aussi appelé genre, sexe du patient. Libellés traduits en français, anglais et espagnol (type Labo.Common.Sexe). Source : table HL7 v2 0001 « Administrative Sex » https://terminology.hl7.org/CodeSystem-v2-0001.html ; équivalent FHIR R4 (Patient.gender, valeurs male / female / other / unknown) https://hl7.org/fhir/R4/valueset-administrative-gender.html.
Property Sexe As Labo.Common.Sexe;

/// Adresse de résidence (rue, code postal, lien vers la ville, donc la région, le pays et le marché).
Property Adresse As Labo.Ref.Adresse;

/// Nom de la ville du patient (champ calculé à partir du lien Adresse.Ville, non stocké) : pratique pour les recherches et les listes sans jointure explicite.
Property NomVille As %String(MAXLEN = 60) [ Calculated, SqlComputeCode = { Set {*}=##class(Labo.Ref.Ville).NomGetStored({Adresse_Ville}) }, SqlComputed ];

Method NomVilleGet() As %String
{
	Quit $SELECT($ISOBJECT(..Adresse)&&$ISOBJECT(..Adresse.Ville):..Adresse.Ville.Nom, 1:"")
}

Index UKIPP On IPP [ Unique ];

Index IdxNom On Nom;

Index IdxNaissance On DateNaissance;



Storage Default
{
<Data name="PatientDefaultData">
<Value name="1">
<Value>%READERLIST</Value>
</Value>
<Value name="2">
<Value>IPP</Value>
</Value>
<Value name="3">
<Value>Nom</Value>
</Value>
<Value name="4">
<Value>Prenom</Value>
</Value>
<Value name="5">
<Value>DateNaissance</Value>
</Value>
<Value name="6">
<Value>Sexe</Value>
</Value>
<Value name="7">
<Value>Adresse</Value>
</Value>
</Data>
<DataLocation>^Labo.Ref.PatientD</DataLocation>
<DefaultData>PatientDefaultData</DefaultData>
<IdLocation>^Labo.Ref.PatientD</IdLocation>
<IndexLocation>^Labo.Ref.PatientI</IndexLocation>
<StreamLocation>^Labo.Ref.PatientS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
