/// Conteneur de stockage des échantillons : congélateur -80 °C, cuve d'azote liquide -196 °C ou chambre froide +4 °C (aussi appelé congélateur, cuve, enceinte, stockage).
/// <p>Appartient à : application de biobanque (espace LABOBANK). Table SQL : Labo_Banque.Conteneur.</p>
Class Labo.Banque.Conteneur Extends %Persistent [ Final ]
{

/// Code unique du conteneur.
Property Code As %String(MAXLEN=12) [ Required ];

/// CONGELATEUR (-80 °C), AZOTE (-196 °C), CHAMBRE_FROIDE (+4 °C).
Property Type As %String(VALUELIST=",CONGELATEUR,AZOTE,CHAMBRE_FROIDE");

/// Température de consigne en degrés Celsius.
Property TemperatureC As %SmallInt;

/// Site de stockage.
Property Laboratoire As Labo.Ref.Laboratoire;

/// Nombre d'emplacements de boîtes.
Property Capacite As %Integer;

Index UKCode On Code [ Unique ];

Storage Default
{
<Data name="ConteneurDefaultData">
<Value name="1">
<Value>Code</Value>
</Value>
<Value name="2">
<Value>Type</Value>
</Value>
<Value name="3">
<Value>TemperatureC</Value>
</Value>
<Value name="4">
<Value>Laboratoire</Value>
</Value>
<Value name="5">
<Value>Capacite</Value>
</Value>
</Data>
<DataLocation>^Bx9W.By8k.1</DataLocation>
<DefaultData>ConteneurDefaultData</DefaultData>
<ExtentLocation>^Bx9W.By8k</ExtentLocation>
<IdLocation>^Bx9W.By8k.1</IdLocation>
<Index name="IDKEY">
<Location>^Bx9W.By8k.1</Location>
</Index>
<Index name="UKCode">
<Location>^Bx9W.By8k.2</Location>
</Index>
<IndexLocation>^Bx9W.By8k.I</IndexLocation>
<StreamLocation>^Bx9W.By8k.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
