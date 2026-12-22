/// Utilitaires de code partagés par toutes les applications du laboratoire (package Labo.Common, base LABO_COMMON_CODE, mappé dans tous les espaces de noms LABO*).
/// Contient un générateur pseudo-aléatoire reproductible (mêmes données à chaque génération), des fonctions de date et le contrôle de la configuration (mappings, bases).
Class Labo.Common.Util Extends %RegisteredObject [ Abstract ]
{

/// Initialise le générateur pseudo-aléatoire reproductible (graine par défaut 42).
ClassMethod Init(pSeed As %Integer = 42)
{
	Set %lab=pSeed
}

/// Entier pseudo-aléatoire entre 0 et pN-1 (générateur MINSTD, sans perte de précision).
ClassMethod Rnd(pN As %Integer) As %Integer
{
	If '$Data(%lab) Set %lab=42
	Set %lab=(%lab*48271)#2147483647
	Quit %lab#pN
}

/// Vrai (1) avec la probabilité pPct (en pourcentage).
ClassMethod Chance(pPct As %Numeric) As %Boolean
{
	Quit ..Rnd(10000)<(pPct*100)
}

/// Élément pseudo-aléatoire d'une liste séparée par des virgules.
ClassMethod Pick(pCsv As %String) As %String
{
	Quit $PIECE(pCsv,",",..Rnd($LENGTH(pCsv,","))+1)
}

/// Horodatage (AAAA-MM-JJ hh:mm:ss) d'il y a pJours jours, à pSecondes secondes après minuit.
ClassMethod Horo(pJours As %Integer, pSecondes As %Integer = 0) As %String
{
	Quit $ZDATETIME(($HOROLOG-pJours)_","_pSecondes,3)
}

/// Date interne (jour) d'il y a pJours jours.
ClassMethod Jour(pJours As %Integer) As %Date
{
	Quit $HOROLOG-pJours
}

/// Horodatage + pMinutes minutes.
ClassMethod PlusMinutes(pHoro As %String, pMinutes As %Integer) As %String
{
	Set h=$ZDATETIMEH(pHoro,3),s=$PIECE(h,",",2)+(pMinutes*60),j=+h
	Set j=j+(s\86400),s=s#86400
	Quit $ZDATETIME(j_","_s,3)
}

/// Vide toutes les tables persistantes (extents) d'un package (ex. Labo.SIL) : régénération propre d'un jeu de données.
ClassMethod ViderPackage(pPackage As %String) As %Status
{
	Set sc=$$$OK
	Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM %Dictionary.ClassDefinition WHERE ID %STARTSWITH ? AND ID NOT LIKE '%.Seed'",pPackage_".")
	While rs.%Next() {
		Set cls=rs.%Get("ID")
		If $CLASSMETHOD(cls,"%Extends","%Library.Persistent") Set sc=$CLASSMETHOD(cls,"%KillExtent") Quit:$$$ISERR(sc)
	}
	Quit sc
}

/// Contrôle de la configuration : bases d'appartenance du code et des données partagés, vues depuis l'espace de noms courant. Retourne un tableau de lignes de texte.
ClassMethod Verifier() As %String
{
	Set out="Espace de noms : "_$NAMESPACE
	For cls="Labo.Common.Util","Labo.Ref.Patient","Labo.Ref.Examen" {
		Set out=out_$CHAR(10)_cls_" : "_$SELECT(##class(%Dictionary.CompiledClass).%ExistsId(cls):"visible",1:"ABSENTE")
	}
	Set n=0 Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM Labo_Ref.Patient")
	If rs.%Next() Set n=rs.%GetData(1)
	Set out=out_$CHAR(10)_"Patients (base commune) : "_n
	Quit out
}

}
