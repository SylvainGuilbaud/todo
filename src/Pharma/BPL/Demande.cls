/// Demande de validation d'une commande sensible, reçue par le processus BPL <class>Pharma.BPL.ValidationDeuxNiveaux</class>.
Class Pharma.BPL.Demande Extends Ens.Request
{

Property Pharmacie As %Integer;

Property PharmacieNom As %String(MAXLEN = 120);

Property Canal As %String(MAXLEN = 20);

/// Montant estimé de la commande, en euros HT (décide si la direction commerciale doit aussi valider).
Property Montant As %Numeric(SCALE = 2);

/// Libellé court, affiché dans la liste de travail des valideurs.
Property Resume As %String(MAXLEN = 200);

/// Motifs de validation, séparés par des points-virgules.
Property Motifs As %String(MAXLEN = 1000);

/// Détail de la commande (JSON), affiché par les UI des professionnels.
Property Detail As %String(MAXLEN = "");

/// Panier à enregistrer si la commande est validée : <code>[{"produit":ID,"quantite":N},...]</code>.
Property PanierJSON As %String(MAXLEN = "");

Storage Default
{
<Data name="DemandeDefaultData">
<Subscript>"Demande"</Subscript>
<Value name="1">
<Value>Pharmacie</Value>
</Value>
<Value name="2">
<Value>PharmacieNom</Value>
</Value>
<Value name="3">
<Value>Canal</Value>
</Value>
<Value name="4">
<Value>Montant</Value>
</Value>
<Value name="5">
<Value>Resume</Value>
</Value>
<Value name="6">
<Value>Motifs</Value>
</Value>
<Value name="7">
<Value>Detail</Value>
</Value>
<Value name="8">
<Value>PanierJSON</Value>
</Value>
</Data>
<DefaultData>DemandeDefaultData</DefaultData>
<Type>%Storage.Persistent</Type>
}

}
