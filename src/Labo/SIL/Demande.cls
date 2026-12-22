/// Demande d'analyses (prescription) : un patient, un prescripteur et un ensemble d'examens à réaliser. Suit tout le circuit biologique : prescrite, prélevée, reçue au laboratoire, en analyse, validée par le biologiste, rendue. Équivalent de la commande du circuit pharmaceutique (aussi appelé prescription, bon de demande, dossier, ordonnance).
/// <p>Appartient à : application de biologie générale (espace LABOSIL). Table SQL : Labo_SIL.Demande.</p>
Class Labo.SIL.Demande Extends %Persistent [ Final ]
{

/// Sécurité au niveau de la ligne : seuls les rôles de l'application (et LaboToutesDonnees, LaboAdmin) lisent les lignes.
Parameter ROWLEVELSECURITY = 1;

/// Rôles autorisés à lire une nouvelle ligne.
ClassMethod %SecurityPolicy() As %String
{
	Quit ##class(Labo.Common.Securite).Lecteurs("SIL")
}

/// Numéro unique de la demande.
Property Numero As %String(MAXLEN=14) [ Required ];

/// Patient concerné.
Property Patient As Labo.Ref.Patient [ Required ];

/// Médecin prescripteur.
Property Prescripteur As Labo.Ref.Medecin;

/// Établissement prescripteur (service de soins ou cabinet).
Property Etablissement As Labo.Ref.Etablissement;

/// Laboratoire qui exécute les analyses.
Property Laboratoire As Labo.Ref.Laboratoire;

/// Date et heure de la prescription.
Property DateDemande As %TimeStamp [ Required ];

/// Jour de la prescription (pour les regroupements par date).
Property JourDemande As %Date;

/// Origine de la demande : CONSULTATION externe, HOSPITALISATION (patient hospitalisé), URGENCES, VILLE (patient de ville).
Property Origine As %String(VALUELIST=",CONSULTATION,HOSPITALISATION,URGENCES,VILLE");

/// Priorité : ROUTINE, URGENT, STAT (extrême urgence, résultat immédiat).
Property Priorite As %String(VALUELIST=",ROUTINE,URGENT,STAT");

/// Étape du circuit : PRESCRITE, PRELEVEE, RECUE (reçue au laboratoire), EN_ANALYSE, VALIDEE (validation biologique), RENDUE (résultats diffusés), ANNULEE.
Property Statut As %String(VALUELIST=",PRESCRITE,PRELEVEE,RECUE,EN_ANALYSE,VALIDEE,RENDUE,ANNULEE");

/// Date et heure de diffusion des résultats au prescripteur.
Property DateRendu As %TimeStamp;

/// Délai total entre la prescription et le rendu, en minutes (turnaround time, TAT).
Property DelaiRenduMinutes As %Integer;

/// Nombre d'examens demandés.
Property NbAnalyses As %SmallInt;

Index UKNumero On Numero [ Unique ];

Index IdxPatient On Patient;

Index IdxJour On JourDemande;

Index IdxStatut On Statut;

Storage Default
{
<Data name="DemandeDefaultData">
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
<Value>Laboratoire</Value>
</Value>
<Value name="6">
<Value>DateDemande</Value>
</Value>
<Value name="7">
<Value>JourDemande</Value>
</Value>
<Value name="8">
<Value>Origine</Value>
</Value>
<Value name="9">
<Value>Priorite</Value>
</Value>
<Value name="10">
<Value>Statut</Value>
</Value>
<Value name="11">
<Value>DateRendu</Value>
</Value>
<Value name="12">
<Value>DelaiRenduMinutes</Value>
</Value>
<Value name="13">
<Value>NbAnalyses</Value>
</Value>
<Value name="14">
<Value>%READERLIST</Value>
</Value>
</Data>
<DataLocation>^RZkn.EGjg.1</DataLocation>
<DefaultData>DemandeDefaultData</DefaultData>
<ExtentLocation>^RZkn.EGjg</ExtentLocation>
<IdLocation>^RZkn.EGjg.1</IdLocation>
<Index name="IDKEY">
<Location>^RZkn.EGjg.1</Location>
</Index>
<Index name="IdxJour">
<Location>^RZkn.EGjg.2</Location>
</Index>
<Index name="IdxPatient">
<Location>^RZkn.EGjg.3</Location>
</Index>
<Index name="IdxStatut">
<Location>^RZkn.EGjg.4</Location>
</Index>
<Index name="UKNumero">
<Location>^RZkn.EGjg.5</Location>
</Index>
<IndexLocation>^RZkn.EGjg.I</IndexLocation>
<StreamLocation>^RZkn.EGjg.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
