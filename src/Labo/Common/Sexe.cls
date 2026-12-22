Include %occMessages

/// Type de données « sexe administratif » selon la table HL7 0001 (PID-8) : M masculin, F féminin, O autre, U inconnu, A ambigu, N non applicable. Les libellés affichés (DISPLAYLIST) sont traduits en français, anglais et espagnol par le dictionnaire de messages du domaine LABO (fichier Labo-messages.xml), selon la langue de la session ; le français est la langue par défaut. Source : table HL7 v2 0001 « Administrative Sex » https://terminology.hl7.org/CodeSystem-v2-0001.html ; équivalent FHIR R4 (Patient.gender, valeurs male / female / other / unknown) https://hl7.org/fhir/R4/valueset-administrative-gender.html.
Class Labo.Common.Sexe Extends %String
{

Parameter VALUELIST = ",M,F,O,U,A,N";

/// Libellés par défaut (français) ; la traduction passe par LogicalToDisplay.
Parameter DISPLAYLIST = ",Masculin,Féminin,Autre,Inconnu,Ambigu,Non applicable";

Parameter DOMAIN = "LABO";

Parameter MAXLEN = 1;

/// Libellé traduit dans la langue de la session (fr, en, es).
ClassMethod LogicalToDisplay(%val As %String) As %String
{
	Quit $CASE(%val,
		"M":$$$Text("@Sexe_M@Masculin","LABO"),
		"F":$$$Text("@Sexe_F@Féminin","LABO"),
		"O":$$$Text("@Sexe_O@Autre","LABO"),
		"U":$$$Text("@Sexe_U@Inconnu","LABO"),
		"A":$$$Text("@Sexe_A@Ambigu","LABO"),
		"N":$$$Text("@Sexe_N@Non applicable","LABO"),
		:%val)
}

/// Valeur logique depuis le libellé affiché (dans n'importe laquelle des trois langues).
ClassMethod DisplayToLogical(%val As %String) As %String
{
	Set tV=$ZCONVERT(%val,"L")
	Quit $CASE(tV,"masculin":"M","masculino":"M","male":"M","féminin":"F","feminin":"F","femenino":"F","female":"F","autre":"O","otro":"O","other":"O","inconnu":"U","desconocido":"U","unknown":"U","ambigu":"A","ambiguo":"A","ambiguous":"A","non applicable":"N","no aplicable":"N","not applicable":"N",:%val)
}

}
