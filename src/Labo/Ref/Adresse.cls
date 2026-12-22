/// Adresse postale sérialisée (incorporée dans la ligne de l'objet qui la porte) : numéro et voie, complément, code postal, et surtout un LIEN vers la ville du référentiel commun, qui donne la région, le pays et le marché (Ville > Région > Pays > Marché). Utilisée pour toutes les adresses du modèle : patient, établissement, etc. (aussi appelé adresse, domicile, localisation, coordonnées postales).
/// <p>Appartient à : référentiel commun (bases LABO_REF_DATA / LABO_COMMON_CODE). Classe sérielle : pas de table propre ; colonnes Adresse_Ligne, Adresse_CodePostal, Adresse_Ville dans la table qui l'incorpore.</p>
Class Labo.Ref.Adresse Extends %SerialObject [ Final ]
{

/// Numéro et libellé de la voie (ex. 12 rue de la République).
Property Ligne As %String(MAXLEN = 80);

/// Complément d'adresse (bâtiment, étage, service, boîte postale).
Property Complement As %String(MAXLEN = 80);

/// Code postal (ou équivalent étranger : ZIP code, postcode).
Property CodePostal As %String(MAXLEN = 10);

/// Ville du référentiel commun ; la région, le pays et le marché s'en déduisent.
Property Ville As Labo.Ref.Ville;

/// Nom de la ville (champ calculé, non stocké).
Property NomVille As %String(MAXLEN = 60) [ Calculated, SqlComputeCode = { Set {*}=##class(Labo.Ref.Ville).NomGetStored({Ville}) }, SqlComputed ];

/// Nom de la région ou subdivision (champ calculé : ville > région).
Property NomRegion As %String(MAXLEN = 60) [ Calculated, SqlComputeCode = { Set {*}=##class(Labo.Ref.Region).NomGetStored(##class(Labo.Ref.Ville).RegionGetStored({Ville})) }, SqlComputed ];

/// Nom du pays (champ calculé : ville > région > pays).
Property NomPays As %String(MAXLEN = 40) [ Calculated, SqlComputeCode = { Set {*}=##class(Labo.Ref.Pays).NomGetStored(##class(Labo.Ref.Region).PaysGetStored(##class(Labo.Ref.Ville).RegionGetStored({Ville}))) }, SqlComputed ];

/// Libellé du marché : France, Pays frontaliers, Autres marchés européens, Marchés hors Europe (champ calculé : ville > région > pays > marché).
Property NomMarche As %String(MAXLEN = 40) [ Calculated, SqlComputeCode = { Set {*}=##class(Labo.Ref.Marche).LibelleGetStored(##class(Labo.Ref.Pays).MarcheGetStored(##class(Labo.Ref.Region).PaysGetStored(##class(Labo.Ref.Ville).RegionGetStored({Ville})))) }, SqlComputed ];

/// Adresse sur une ligne (voie, code postal, ville, pays) pour l'affichage et les courriers (champ calculé).
Property Libelle As %String(MAXLEN = 300) [ Calculated, SqlComputeCode = { Set {*}={Ligne}_", "_{CodePostal}_" "_##class(Labo.Ref.Ville).NomGetStored({Ville})_", "_##class(Labo.Ref.Pays).NomGetStored(##class(Labo.Ref.Region).PaysGetStored(##class(Labo.Ref.Ville).RegionGetStored({Ville}))) }, SqlComputed ];

Method NomVilleGet() As %String
{
	Quit $SELECT($ISOBJECT(..Ville):..Ville.Nom, 1:"")
}

Method NomRegionGet() As %String
{
	Quit $SELECT($ISOBJECT(..Ville):..Ville.Region.Nom, 1:"")
}

Method NomPaysGet() As %String
{
	Quit $SELECT($ISOBJECT(..Ville):..Ville.Region.Pays.Nom, 1:"")
}

Method NomMarcheGet() As %String
{
	Quit $SELECT($ISOBJECT(..Ville):..Ville.Region.Pays.Marche.Libelle, 1:"")
}

Method LibelleGet() As %String
{
	Quit ..Ligne_", "_..CodePostal_" "_..NomVille_", "_..NomPays
}

/// Région ou subdivision de l'adresse (déduite de la ville).
Method Region() As Labo.Ref.Region
{
	Quit $SELECT($ISOBJECT(..Ville):..Ville.Region, 1:"")
}

/// Pays de l'adresse (déduit de la ville).
Method Pays() As Labo.Ref.Pays
{
	Quit $SELECT($ISOBJECT(..Ville):..Ville.Region.Pays, 1:"")
}

/// Marché de l'adresse : France, pays frontaliers, autres marchés européens, hors Europe (déduit de la ville).
Method Marche() As Labo.Ref.Marche
{
	Quit $SELECT($ISOBJECT(..Ville):..Ville.Region.Pays.Marche, 1:"")
}

Storage Default
{
<Data name="AdresseState">
<Value name="1">
<Value>Ligne</Value>
</Value>
<Value name="2">
<Value>Complement</Value>
</Value>
<Value name="3">
<Value>CodePostal</Value>
</Value>
<Value name="4">
<Value>Ville</Value>
</Value>
</Data>
<State>AdresseState</State>
<StreamLocation>^Labo.Ref.AdresseS</StreamLocation>
<Type>%Storage.Serial</Type>
}

}
