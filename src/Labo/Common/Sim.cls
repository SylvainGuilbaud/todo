/// Pilotage commun de la simulation d'activités LABO, lu par TOUTES les productions (une par application + hub + FHIR).
/// Les globales ^Labo.Sim sont mappées vers la base commune LABO_REF_DATA dans tous les namespaces : un seul interrupteur, une seule charge, un seul garde-fou.
/// <example>Do ##class(Labo.Common.Sim).Status()
/// Do ##class(Labo.Common.Sim).Configurer(2)   // deux fois la cadence réglée dans chaque production</example>
Class Labo.Common.Sim [ Abstract ]
{

/// Écart minimal, en secondes, entre deux messages simulés (toutes productions confondues).
Parameter INTERVALLEMESSAGE = 5;

/// Écart minimal, en secondes, entre deux messages de workflow simulés (validation humaine).
Parameter INTERVALLEWORKFLOW = 900;

ClassMethod Actif() As %Boolean
{
	Quit +$GET(^Labo.Sim("Actif"),1)
}

ClassMethod Demarrer()
{
	Set ^Labo.Sim("Actif")=1
}

ClassMethod Arreter()
{
	Set ^Labo.Sim("Actif")=0
}

/// Coefficient appliqué aux cadences des services simulés (1 = cadence réglée dans la production).
ClassMethod Charge() As %Numeric
{
	Quit +$GET(^Labo.Sim("Charge"),1)
}

ClassMethod Configurer(pCharge As %Numeric = 1)
{
	Set ^Labo.Sim("Charge")=pCharge
	Write "Charge x",pCharge,!
}

/// Garde-fou commun : 1 (et réserve le créneau) si la simulation est active et si le délai depuis le dernier message est écoulé.
/// pType "workflow" : au plus un message de validation humaine par quart d'heure (il compte aussi comme message).
/// pApp (SIL, MICRO...) : équité entre applications. Un service qui a obtenu un créneau repasse exactement un intervalle plus tard, au moment où le garde-fou se rouvre :
/// sans cette règle il le gagnerait toujours. Une application ne reprend donc pas le créneau suivant celui qu'elle vient d'obtenir tant qu'une autre n'a pas eu sa chance (un intervalle de grâce).
ClassMethod Autoriser(pType As %String = "message", pApp As %String = "") As %Boolean
{
	If '..Actif() Quit 0
	Set tNow=$PIECE($ZTIMESTAMP,",",1)*86400+$PIECE($ZTIMESTAMP,",",2)
	Lock +^Labo.Sim("Garde"):5
	If '$TEST Quit 0
	Set tOk=0
	Set tEcart=tNow-$GET(^Labo.Sim("Dernier","message"),0)
	If (tEcart>=..#INTERVALLEMESSAGE)&&((pApp="")||(pApp'=$GET(^Labo.Sim("Dernier","app")))||(tEcart>=(2*..#INTERVALLEMESSAGE))) {
		If (pType'="workflow")||((tNow-$GET(^Labo.Sim("Dernier","workflow"),0))>=..#INTERVALLEWORKFLOW) {
			Set ^Labo.Sim("Dernier","message")=tNow
			If pApp'="" Set ^Labo.Sim("Dernier","app")=pApp
			If pType="workflow" Set ^Labo.Sim("Dernier","workflow")=tNow
			Set tOk=1
		}
	}
	Lock -^Labo.Sim("Garde")
	Quit tOk
}

/// Compteur par application et par type d'activité (incrément atomique).
ClassMethod Inc(pApp As %String, pNom As %String, pN As %Integer = 1)
{
	Do $INCREMENT(^Labo.Sim("Stats",pApp,pNom),pN)
}

/// État sous forme JSON : interrupteur, charge, compteurs.
ClassMethod Etat() As %DynamicObject
{
	Set tObj={"charge":(..Charge()+0),"intervalleMessageSecondes":(..#INTERVALLEMESSAGE),"applications":{}}
	Do tObj.%Set("actif",..Actif()=1,"boolean")
	Set tApp=""
	For {
		Set tApp=$ORDER(^Labo.Sim("Stats",tApp)) Quit:tApp=""
		Set tC={},tN=""
		For {
			Set tN=$ORDER(^Labo.Sim("Stats",tApp,tN)) Quit:tN=""
			Do tC.%Set(tN,^Labo.Sim("Stats",tApp,tN))
		}
		Do tObj.applications.%Set(tApp,tC)
	}
	Quit tObj
}

ClassMethod Status()
{
	Write "Simulation : ",$SELECT(..Actif():"active",1:"arrêtée"),"  (au plus 1 message / ",..#INTERVALLEMESSAGE," s)  charge x",..Charge(),!
	Write ..Etat().%ToJSON(),!
}

}
