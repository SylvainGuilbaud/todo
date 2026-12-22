/// Alerte épidémiologique déclenchée par une culture : bactérie multirésistante (BMR) ou à risque épidémique (BLSE, SARM, EPC, ERV, Clostridioides difficile). Signalée au service et à l'équipe d'hygiène (aussi appelé alerte hygiène, BMR, surveillance des infections).
/// <p>Appartient à : application de microbiologie (espace LABOMICRO). Table SQL : Labo_Micro.AlerteEpi.</p>
Class Labo.Micro.AlerteEpi Extends %Persistent [ Final ]
{

/// Culture à l'origine de l'alerte.
Property Culture As Labo.Micro.Culture [ Required ];

/// Date et heure de l'alerte.
Property DateAlerte As %TimeStamp;

/// BLSE (bêta-lactamase à spectre étendu), SARM (staphylocoque doré résistant à la méticilline), EPC (entérobactérie productrice de carbapénèmase), ERV (entérocoque résistant à la vancomycine), CDIFF (Clostridioides difficile).
Property Mecanisme As %String(VALUELIST=",BLSE,SARM,EPC,ERV,CDIFF");

/// Établissement concerné.
Property Etablissement As Labo.Ref.Etablissement;

/// Gravité : INFO, ALERTE, EPIDEMIE (cas groupés).
Property Niveau As %String(VALUELIST=",INFO,ALERTE,EPIDEMIE");

/// 1 si l'équipe d'hygiène a pris en charge l'alerte.
Property Traitee As %Boolean;

Index IdxDate On DateAlerte;

Index IdxMecanisme On Mecanisme;

Storage Default
{
<Data name="AlerteEpiDefaultData">
<Value name="1">
<Value>Culture</Value>
</Value>
<Value name="2">
<Value>DateAlerte</Value>
</Value>
<Value name="3">
<Value>Mecanisme</Value>
</Value>
<Value name="4">
<Value>Etablissement</Value>
</Value>
<Value name="5">
<Value>Niveau</Value>
</Value>
<Value name="6">
<Value>Traitee</Value>
</Value>
</Data>
<DataLocation>^CgAi.Beey.1</DataLocation>
<DefaultData>AlerteEpiDefaultData</DefaultData>
<ExtentLocation>^CgAi.Beey</ExtentLocation>
<IdLocation>^CgAi.Beey.1</IdLocation>
<Index name="IDKEY">
<Location>^CgAi.Beey.1</Location>
</Index>
<Index name="IdxDate">
<Location>^CgAi.Beey.2</Location>
</Index>
<Index name="IdxMecanisme">
<Location>^CgAi.Beey.3</Location>
</Index>
<IndexLocation>^CgAi.Beey.I</IndexLocation>
<StreamLocation>^CgAi.Beey.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
