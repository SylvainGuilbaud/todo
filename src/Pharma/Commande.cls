/// Commande d'une pharmacie. Le statut avance Reçue -> Préparée -> Expédiée -> Livrée ; chaque changement met à jour le cube PharmaVentes.
Class Pharma.Commande Extends %Persistent
{

Property Pharmacie As Pharma.Pharmacie [ Required ];

Property Entrepot As Pharma.Entrepot [ Required ];

Property DateHeure As %TimeStamp [ Required ];

/// Portail, Mobile, EDI ou Téléphone.
Property Canal As %String(MAXLEN = 20);

/// Session de la trace visuelle (interopérabilité) qui a créé la commande ; 0 pour l'historique généré par Seed.
Property Session As %Integer;

Property Statut As %String(VALUELIST = ",Reçue,Préparée,Expédiée,Livrée") [ InitialExpression = "Reçue" ];

/// Dernier changement de statut (sert au simulateur pour faire avancer les commandes).
Property MajStatut As %TimeStamp;

Index PharmacieIdx On Pharmacie [ Type = bitmap ];

Index StatutIdx On Statut [ Type = bitmap ];

/// Un changement de statut recalcule les faits des lignes dans le cube.
Trigger CubeUpdate [ Event = UPDATE, Foreach = row/object, Time = AFTER ]
{
	If {Statut*C} Do ##class(Pharma.CubeSync).ProcessLignes({ID})
}

Storage Default
{
<Data name="CommandeDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Pharmacie</Value>
</Value>
<Value name="3">
<Value>Entrepot</Value>
</Value>
<Value name="4">
<Value>DateHeure</Value>
</Value>
<Value name="5">
<Value>Canal</Value>
</Value>
<Value name="6">
<Value>Statut</Value>
</Value>
<Value name="7">
<Value>MajStatut</Value>
</Value>
<Value name="8">
<Value>Session</Value>
</Value>
</Data>
<DataLocation>^Pharma.CommandeD</DataLocation>
<DefaultData>CommandeDefaultData</DefaultData>
<IdLocation>^Pharma.CommandeD</IdLocation>
<IndexLocation>^Pharma.CommandeI</IndexLocation>
<StreamLocation>^Pharma.CommandeS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
