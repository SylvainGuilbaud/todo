/// Médecin ou professionnel de santé prescripteur d'analyses, ou biologiste / pathologiste responsable d'une validation. Identité fictive (jeu de données de démonstration). Référentiel partagé (aussi appelé praticien, docteur, prescripteur, demandeur).
/// <p>Appartient à : référentiel commun (bases LABO_REF_DATA / LABO_COMMON_CODE). Table SQL : Labo_Ref.Medecin.</p>
Class Labo.Ref.Medecin Extends %Persistent [ Final ]
{

/// Identifiant professionnel fictif de 11 chiffres (équivalent du RPPS).
Property Identifiant As %String(MAXLEN=11) [ Required ];

/// Nom de famille.
Property Nom As %String(MAXLEN=40) [ Required ];

/// Prénom.
Property Prenom As %String(MAXLEN=40);

/// Spécialité : médecine générale, cardiologie, oncologie, pédiatrie, urgences, biologie médicale, anatomopathologie, génétique médicale, etc.
Property Specialite As %String(MAXLEN=40);

/// Établissement d'exercice.
Property Etablissement As Labo.Ref.Etablissement;

Index UKIdentifiant On Identifiant [ Unique ];

Index IdxNom On Nom;

Index IdxEtab On Etablissement;


Storage Default
{
<Data name="MedecinDefaultData">
<Value name="1">
<Value>Identifiant</Value>
</Value>
<Value name="2">
<Value>Nom</Value>
</Value>
<Value name="3">
<Value>Prenom</Value>
</Value>
<Value name="4">
<Value>Specialite</Value>
</Value>
<Value name="5">
<Value>Etablissement</Value>
</Value>
</Data>
<DataLocation>^Labo.Ref.MedecinD</DataLocation>
<DefaultData>MedecinDefaultData</DefaultData>
<IdLocation>^Labo.Ref.MedecinD</IdLocation>
<IndexLocation>^Labo.Ref.MedecinI</IndexLocation>
<StreamLocation>^Labo.Ref.MedecinS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
