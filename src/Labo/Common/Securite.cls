/// Sécurité au niveau de la ligne (ROWLEVELSECURITY) : liste des rôles autorisés à lire les lignes de chaque application. Une ligne n'est visible que pour les utilisateurs détenant l'un de ces rôles. Le rôle LaboToutesDonnees, l'administrateur LaboAdmin et le rôle système %All (donc %SYS, irisowner, _SYSTEM) lisent toutes les lignes de toutes les applications (aussi appelé filtrage par profil, habilitation, confidentialité des données patient).
Class Labo.Common.Securite Extends %RegisteredObject [ Abstract ]
{

/// Rôles lecteurs communs à toutes les lignes protégées.
Parameter COMMUNS = "LaboToutesDonnees,LaboAdmin,%All";

/// Retourne la liste (séparée par des virgules) des rôles autorisés à lire les lignes d'une application : SIL, Micro, Anapath, Genet, Banque, ou Ref (dossier patient partagé, lisible par toutes les applications).
ClassMethod Lecteurs(pApp As %String) As %String
{
	Set tApp = $CASE(pApp,
		"SIL":"LaboSIL", "Micro":"LaboMicro", "Anapath":"LaboAnapath",
		"Genet":"LaboGenet", "Banque":"LaboBanque",
		"Ref":"LaboSIL,LaboMicro,LaboAnapath,LaboGenet,LaboBanque,LaboReferentiel",
		:"")
	Quit $SELECT(tApp="":..#COMMUNS, 1:tApp_","_..#COMMUNS)
}

}
