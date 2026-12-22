/// Laboratoire ou plateau technique qui réalise les analyses : laboratoire central, laboratoire de site, plateau technique spécialisé, laboratoire sous-traitant. Rattaché à un établissement. Référentiel partagé (aussi appelé labo, site d'analyse, laboratoire exécutant).
/// <p>Appartient à : référentiel commun (bases LABO_REF_DATA / LABO_COMMON_CODE). Table SQL : Labo_Ref.Laboratoire.</p>
Class Labo.Ref.Laboratoire Extends %Persistent [ Final ]
{

/// Code court unique du laboratoire (ex. LAB-01).
Property Code As %String(MAXLEN=12) [ Required ];

/// Nom du laboratoire.
Property Nom As %String(MAXLEN=80) [ Required ];

/// Établissement d'appartenance.
Property Etablissement As Labo.Ref.Etablissement;

/// CENTRAL (laboratoire central), SITE (laboratoire de site), PLATEAU (plateau technique spécialisé), SOUS_TRAITANT (laboratoire partenaire qui exécute une analyse confiée).
Property Type As %String(VALUELIST=",CENTRAL,SITE,PLATEAU,SOUS_TRAITANT");

/// Spécialité principale du laboratoire.
Property Specialite As %String(VALUELIST=",GENERALE,MICROBIOLOGIE,ANAPATH,GENETIQUE,BIOBANQUE");

Index UKCode On Code [ Unique ];

Index IdxEtab On Etablissement;


Storage Default
{
<Data name="LaboratoireDefaultData">
<Value name="1">
<Value>Code</Value>
</Value>
<Value name="2">
<Value>Nom</Value>
</Value>
<Value name="3">
<Value>Etablissement</Value>
</Value>
<Value name="4">
<Value>Type</Value>
</Value>
<Value name="5">
<Value>Specialite</Value>
</Value>
</Data>
<DataLocation>^Labo.Ref.LaboratoireD</DataLocation>
<DefaultData>LaboratoireDefaultData</DefaultData>
<IdLocation>^Labo.Ref.LaboratoireD</IdLocation>
<IndexLocation>^Labo.Ref.LaboratoireI</IndexLocation>
<StreamLocation>^Labo.Ref.LaboratoireS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
