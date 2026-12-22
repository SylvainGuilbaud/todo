/// Catalogue documentaire du modèle de données du laboratoire, lu dans le dictionnaire de classes : une entrée par table (description, stockage ligne ou colonne)
/// et par colonne (type, description, valeurs permises). Il alimente la recherche en langage naturel (vocabulaire, synonymes, valeurs).
Class Labo.Common.Catalogue Extends %RegisteredObject [ Abstract ]
{

/// Documentation du modèle sous forme de tableau JSON : [{classe, table, application, stockage, description, colonnes:[{nom, type, description, valeurs}]}].
/// pPackage : restreint à un package (ex. Labo.SIL) ; vide = tout le modèle Labo.*.
ClassMethod Modele(pPackage As %String = "Labo.") As %DynamicArray
{
	Set res=[]
	Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID, Description FROM %Dictionary.ClassDefinition WHERE ID %STARTSWITH ? AND ID <> 'Labo.Common.Util' AND ID <> 'Labo.Common.Catalogue' ORDER BY ID",pPackage)
	While rs.%Next() {
		Set cls=rs.%Get("ID")
		Set cc=##class(%Dictionary.CompiledClass).%OpenId(cls) If '$ISOBJECT(cc) Continue
		Set e={}
		Set e.classe=cls,e.table=$TRANSLATE(cc.SqlQualifiedNameQ,"""",""),e.application=$PIECE(cls,".",2)
		Set pp=##class(%Dictionary.CompiledParameter).%OpenId(cls_"||STORAGEDEFAULT")
		Set e.stockage=$SELECT($ISOBJECT(pp)&&(pp.Default="columnar"):"colonne",1:"ligne")
		Set e.description=$ZSTRIP($PIECE(rs.%Get("Description"),$CHAR(13)),"<>W")
		Set cols=[]
		Set key="" For {
			Set p=cc.Properties.GetNext(.key) Quit:key=""
			If p.Private||($EXTRACT(p.Name,1)="%") Continue
			Set c={}
			Set c.nom=p.Name,c.type=p.Type
			Set c.description=$ZSTRIP($PIECE(p.Description,$CHAR(13)),"<>W")
			Set c.valeurs=$TRANSLATE(p.Parameters.GetAt("VALUELIST"),",","|")
			Do cols.%Push(c)
		}
		Set e.colonnes=cols
		Do res.%Push(e)
	}
	Quit res
}

/// Documentation du modèle en texte (une ligne par table et par colonne), pratique pour une recherche plein texte ou un contexte donné à un assistant.
ClassMethod ModeleTexte(pPackage As %String = "Labo.") As %String
{
	Set out=""
	Set it=..Modele(pPackage).%GetIterator()
	While it.%GetNext(.k,.e) {
		Set out=out_e.table_" ["_e.stockage_"] : "_e.description_$CHAR(10)
		Set it2=e.colonnes.%GetIterator()
		While it2.%GetNext(.k2,.c) { Set out=out_"  - "_c.nom_" ("_c.type_") : "_c.description_$SELECT(c.valeurs'="":" Valeurs : "_c.valeurs,1:"")_$CHAR(10) }
	}
	Quit out
}

}
