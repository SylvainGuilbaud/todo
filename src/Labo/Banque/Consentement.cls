/// Consentement ou opposition d'un patient à l'utilisation de ses échantillons pour la recherche ou pour des analyses génétiques. Obligatoire avant tout stockage (aussi appelé consentement éclairé, opposition, autorisation).
/// <p>Appartient à : application de biobanque (espace LABOBANK). Table SQL : Labo_Banque.Consentement.</p>
Class Labo.Banque.Consentement Extends %Persistent [ Final ]
{

/// Sécurité au niveau de la ligne : seuls les rôles de l'application (et LaboToutesDonnees, LaboAdmin) lisent les lignes.
Parameter ROWLEVELSECURITY = 1;

/// Rôles autorisés à lire une nouvelle ligne.
ClassMethod %SecurityPolicy() As %String
{
	Quit ##class(Labo.Common.Securite).Lecteurs("Banque")
}

/// Patient concerné.
Property Patient As Labo.Ref.Patient [ Required ];

/// Collection concernée.
Property Collection As Labo.Banque.Collection;

/// Objet du consentement.
Property Type As %String(VALUELIST=",RECHERCHE,GENETIQUE");

/// CONSENTEMENT (accordé), OPPOSITION (refusé), RETRAIT (retiré ultérieurement).
Property Statut As %String(VALUELIST=",CONSENTEMENT,OPPOSITION,RETRAIT");

/// Date de recueil.
Property DateConsentement As %Date;

Index IdxPatient On Patient;

Index IdxCollection On Collection;

Storage Default
{
<Data name="ConsentementDefaultData">
<Value name="1">
<Value>Patient</Value>
</Value>
<Value name="2">
<Value>Collection</Value>
</Value>
<Value name="3">
<Value>Type</Value>
</Value>
<Value name="4">
<Value>Statut</Value>
</Value>
<Value name="5">
<Value>DateConsentement</Value>
</Value>
<Value name="6">
<Value>%READERLIST</Value>
</Value>
</Data>
<DataLocation>^Bx9W.BTYA.1</DataLocation>
<DefaultData>ConsentementDefaultData</DefaultData>
<ExtentLocation>^Bx9W.BTYA</ExtentLocation>
<IdLocation>^Bx9W.BTYA.1</IdLocation>
<Index name="IDKEY">
<Location>^Bx9W.BTYA.1</Location>
</Index>
<Index name="IdxCollection">
<Location>^Bx9W.BTYA.2</Location>
</Index>
<Index name="IdxPatient">
<Location>^Bx9W.BTYA.3</Location>
</Index>
<IndexLocation>^Bx9W.BTYA.I</IndexLocation>
<StreamLocation>^Bx9W.BTYA.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
