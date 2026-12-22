/// Dossier d'anatomie et cytologie pathologiques (anapath) : biopsie, pièce opératoire ou cytologie reçue par le pathologiste pour un patient, du prélèvement au compte rendu. Suivi du délai de rendu et de la conclusion diagnostique (aussi appelé cas, examen anatomopathologique, histologie, cytologie, biopsie).
/// <p>Appartient à : application d'anatomie et cytologie pathologiques et de pathologie numérique (espace LABOANAPATH). Table SQL : Labo_Anapath.Dossier.</p>
Class Labo.Anapath.Dossier Extends %Persistent [ Final ]
{

/// Sécurité au niveau de la ligne : seuls les rôles de l'application (et LaboToutesDonnees, LaboAdmin) lisent les lignes.
Parameter ROWLEVELSECURITY = 1;

/// Rôles autorisés à lire une nouvelle ligne.
ClassMethod %SecurityPolicy() As %String
{
	Quit ##class(Labo.Common.Securite).Lecteurs("Anapath")
}

/// Numéro du dossier.
Property Numero As %String(MAXLEN=14) [ Required ];

/// Patient concerné.
Property Patient As Labo.Ref.Patient [ Required ];

/// Médecin préleveur ou chirurgien.
Property Prescripteur As Labo.Ref.Medecin;

/// Établissement préleveur.
Property Etablissement As Labo.Ref.Etablissement;

/// BIOPSIE, PIECE_OPERATOIRE, CYTOLOGIE (frottis, ponction), EXTEMPORANE (examen peropératoire).
Property TypeExamen As %String(VALUELIST=",BIOPSIE,PIECE_OPERATOIRE,CYTOLOGIE,EXTEMPORANE");

/// Organe prélevé : sein, poumon, côlon, prostate, peau, col de l'utérus, thyroïde, ganglion.
Property Organe As %String(MAXLEN=30);

/// Date et heure de réception du prélèvement.
Property DateReception As %TimeStamp;

/// Jour de réception.
Property JourReception As %Date;

/// Date et heure de signature du compte rendu.
Property DateCompteRendu As %TimeStamp;

/// Délai de rendu en jours.
Property DelaiJours As %SmallInt;

/// Étape : RECU, EN_COURS (macroscopie, inclusion, coupes), A_VALIDER, SIGNE (compte rendu rendu).
Property Statut As %String(VALUELIST=",RECU,EN_COURS,A_VALIDER,SIGNE");

/// Conclusion diagnostique.
Property Conclusion As %String(VALUELIST=",NORMAL,BENIN,LESION_PRECANCEREUSE,MALIN,NON_CONCLUANT");

Index UKNumero On Numero [ Unique ];

Index IdxPatient On Patient;

Index IdxJour On JourReception;

Index IdxOrgane On Organe;

Storage Default
{
<Data name="DossierDefaultData">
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
<Value>Etablissement</Value>
</Value>
<Value name="5">
<Value>TypeExamen</Value>
</Value>
<Value name="6">
<Value>Organe</Value>
</Value>
<Value name="7">
<Value>DateReception</Value>
</Value>
<Value name="8">
<Value>JourReception</Value>
</Value>
<Value name="9">
<Value>DateCompteRendu</Value>
</Value>
<Value name="10">
<Value>DelaiJours</Value>
</Value>
<Value name="11">
<Value>Statut</Value>
</Value>
<Value name="12">
<Value>Conclusion</Value>
</Value>
<Value name="13">
<Value>%READERLIST</Value>
</Value>
</Data>
<DataLocation>^B54Q.ERrJ.1</DataLocation>
<DefaultData>DossierDefaultData</DefaultData>
<ExtentLocation>^B54Q.ERrJ</ExtentLocation>
<IdLocation>^B54Q.ERrJ.1</IdLocation>
<Index name="IDKEY">
<Location>^B54Q.ERrJ.1</Location>
</Index>
<Index name="IdxJour">
<Location>^B54Q.ERrJ.2</Location>
</Index>
<Index name="IdxOrgane">
<Location>^B54Q.ERrJ.3</Location>
</Index>
<Index name="IdxPatient">
<Location>^B54Q.ERrJ.4</Location>
</Index>
<Index name="UKNumero">
<Location>^B54Q.ERrJ.5</Location>
</Index>
<IndexLocation>^B54Q.ERrJ.I</IndexLocation>
<StreamLocation>^B54Q.ERrJ.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
