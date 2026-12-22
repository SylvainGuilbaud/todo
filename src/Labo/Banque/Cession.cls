/// Cession d'un échantillon de la biobanque à une équipe de recherche pour un projet : quantité cédée et date (aussi appelé transfert, mise à disposition, distribution d'échantillons).
/// <p>Appartient à : application de biobanque (espace LABOBANK). Table SQL : Labo_Banque.Cession.</p>
Class Labo.Banque.Cession Extends %Persistent [ Final ]
{

/// Échantillon cédé.
Property Echantillon As Labo.Banque.EchantillonBio [ Required ];

/// Équipe ou chercheur demandeur.
Property Demandeur As %String(MAXLEN=60);

/// Projet de recherche.
Property Projet As %String(MAXLEN=60);

/// Date de la cession.
Property DateCession As %Date;

/// Quantité cédée en microlitres.
Property QuantiteUL As %Integer;

Index IdxEchantillon On Echantillon;

Storage Default
{
<Data name="CessionDefaultData">
<Value name="1">
<Value>Echantillon</Value>
</Value>
<Value name="2">
<Value>Demandeur</Value>
</Value>
<Value name="3">
<Value>Projet</Value>
</Value>
<Value name="4">
<Value>DateCession</Value>
</Value>
<Value name="5">
<Value>QuantiteUL</Value>
</Value>
</Data>
<DataLocation>^Bx9W.CCQI.1</DataLocation>
<DefaultData>CessionDefaultData</DefaultData>
<ExtentLocation>^Bx9W.CCQI</ExtentLocation>
<IdLocation>^Bx9W.CCQI.1</IdLocation>
<Index name="IDKEY">
<Location>^Bx9W.CCQI.1</Location>
</Index>
<Index name="IdxEchantillon">
<Location>^Bx9W.CCQI.2</Location>
</Index>
<IndexLocation>^Bx9W.CCQI.I</IndexLocation>
<StreamLocation>^Bx9W.CCQI.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
