/// Catalogue des examens (analyses) de biologie médicale proposés par le laboratoire, codés LOINC : numération, biochimie, hormonologie, immunologie, coagulation, microbiologie, anatomie pathologique, génétique. Contient les unités et les valeurs usuelles de référence (aussi appelé analyse, test, paramètre, acte de biologie).
/// <p>Appartient à : référentiel commun (bases LABO_REF_DATA / LABO_COMMON_CODE). Table SQL : Labo_Ref.Examen.</p>
Class Labo.Ref.Examen Extends %Persistent [ Final ]
{

/// Code LOINC de l'examen (ex. 718-7 pour l'hémoglobine).
Property Code As %String(MAXLEN=12) [ Required ];

/// Libellé de l'examen.
Property Libelle As %String(MAXLEN=80) [ Required ];

/// Discipline de biologie médicale à laquelle l'examen appartient.
Property Discipline As %String(VALUELIST=",HEMATOLOGIE,BIOCHIMIE,HORMONOLOGIE,IMMUNOLOGIE,COAGULATION,MICROBIOLOGIE,ANAPATH,GENETIQUE");

/// Unité du résultat (g/dL, mmol/L, 10*3/uL, UI/L...).
Property Unite As %String(MAXLEN=16);

/// Borne basse de la valeur usuelle de référence (en dessous : résultat bas).
Property ValeurMin As %Numeric(SCALE=2);

/// Borne haute de la valeur usuelle de référence (au-dessus : résultat haut).
Property ValeurMax As %Numeric(SCALE=2);

/// Type de tube de prélèvement requis : EDTA (tube violet, numération), HEPARINE (tube vert), SEC (tube rouge ou jaune, sérum), FLUORURE (glycémie), CITRATE (coagulation), URINE, AUTRE.
Property Tube As %String(VALUELIST=",EDTA,HEPARINE,SEC,FLUORURE,CITRATE,URINE,AUTRE");

/// Délai habituel de rendu du résultat, en heures.
Property DelaiHeures As %Integer;

Index UKCode On Code [ Unique ];

Index IdxDiscipline On Discipline;

Storage Default
{
<Data name="ExamenDefaultData">
<Value name="1">
<Value>Code</Value>
</Value>
<Value name="2">
<Value>Libelle</Value>
</Value>
<Value name="3">
<Value>Discipline</Value>
</Value>
<Value name="4">
<Value>Unite</Value>
</Value>
<Value name="5">
<Value>ValeurMin</Value>
</Value>
<Value name="6">
<Value>ValeurMax</Value>
</Value>
<Value name="7">
<Value>Tube</Value>
</Value>
<Value name="8">
<Value>DelaiHeures</Value>
</Value>
</Data>
<DataLocation>^Eazf.Badk.1</DataLocation>
<DefaultData>ExamenDefaultData</DefaultData>
<ExtentLocation>^Eazf.Badk</ExtentLocation>
<IdLocation>^Eazf.Badk.1</IdLocation>
<Index name="IDKEY">
<Location>^Eazf.Badk.1</Location>
</Index>
<Index name="IdxDiscipline">
<Location>^Eazf.Badk.2</Location>
</Index>
<Index name="UKCode">
<Location>^Eazf.Badk.3</Location>
</Index>
<IndexLocation>^Eazf.Badk.I</IndexLocation>
<StreamLocation>^Eazf.Badk.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
