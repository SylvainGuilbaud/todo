/// Compte rendu structuré du pathologiste : description macroscopique et microscopique, conclusion et codage (CIM-O, ADICAP). Un compte rendu par dossier, signé par un pathologiste (aussi appelé CR, rapport, conclusion d'anatomopathologie).
/// <p>Appartient à : application d'anatomie et cytologie pathologiques et de pathologie numérique (espace LABOANAPATH). Table SQL : Labo_Anapath.CompteRendu.</p>
Class Labo.Anapath.CompteRendu Extends %Persistent [ Final ]
{

/// Sécurité au niveau de la ligne : seuls les rôles de l'application (et LaboToutesDonnees, LaboAdmin) lisent les lignes.
Parameter ROWLEVELSECURITY = 1;

/// Rôles autorisés à lire une nouvelle ligne.
ClassMethod %SecurityPolicy() As %String
{
	Quit ##class(Labo.Common.Securite).Lecteurs("Anapath")
}

/// Dossier concerné.
Property Dossier As Labo.Anapath.Dossier [ Required ];

/// Pathologiste signataire.
Property Pathologiste As Labo.Ref.Medecin;

/// Date et heure de signature.
Property DateSignature As %TimeStamp;

/// Description macroscopique de la pièce.
Property Macroscopie As %String(MAXLEN=500);

/// Description microscopique.
Property Microscopie As %String(MAXLEN=500);

/// Conclusion diagnostique rédigée.
Property Conclusion As %String(MAXLEN=300);

/// Code de classification internationale des maladies pour l'oncologie (CIM-O).
Property CodeCIMO As %String(MAXLEN=12);

Index UKDossier On Dossier [ Unique ];

Storage Default
{
<Data name="CompteRenduDefaultData">
<Value name="1">
<Value>Dossier</Value>
</Value>
<Value name="2">
<Value>Pathologiste</Value>
</Value>
<Value name="3">
<Value>DateSignature</Value>
</Value>
<Value name="4">
<Value>Macroscopie</Value>
</Value>
<Value name="5">
<Value>Microscopie</Value>
</Value>
<Value name="6">
<Value>Conclusion</Value>
</Value>
<Value name="7">
<Value>CodeCIMO</Value>
</Value>
<Value name="8">
<Value>%READERLIST</Value>
</Value>
</Data>
<DataLocation>^B54Q.BuMY.1</DataLocation>
<DefaultData>CompteRenduDefaultData</DefaultData>
<ExtentLocation>^B54Q.BuMY</ExtentLocation>
<IdLocation>^B54Q.BuMY.1</IdLocation>
<Index name="IDKEY">
<Location>^B54Q.BuMY.1</Location>
</Index>
<Index name="UKDossier">
<Location>^B54Q.BuMY.2</Location>
</Index>
<IndexLocation>^B54Q.BuMY.I</IndexLocation>
<StreamLocation>^B54Q.BuMY.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
