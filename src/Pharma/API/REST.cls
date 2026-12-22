/// API REST du distributeur, consommée par les portails (pharmaciens, mobile, service client) : application web <code>/pharma/api</code> du namespace PHARMA.
/// Les lectures interrogent les tables (stockage relationnel et colonne) ; les écritures (<code>POST /commandes</code>) ne touchent pas les tables directement :
/// elles déclenchent un flux d'interopérabilité (<code>PharmaFlux.ApiBS</code> puis CommandeBP puis CommandeStoreBO, écrits avec pyprod), tracé dans la production.
Include Ensemble

Class Pharma.API.REST Extends %CSP.REST
{

Parameter CONTENTTYPE = "application/json";

Parameter CHARSET = "utf-8";

Parameter HandleCorsRequest = 1;

Parameter UseSession = 0;

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
  <Route Url="/catalogue" Method="GET" Call="Catalogue"/>
  <Route Url="/pharmacies" Method="GET" Call="Pharmacies"/>
  <Route Url="/pharmacies/:id" Method="GET" Call="Pharmacie"/>
  <Route Url="/pharmacies/:id/disponibilites" Method="GET" Call="Disponibilites"/>
  <Route Url="/pharmacies/:id/tarifs" Method="GET" Call="Tarifs"/>
  <Route Url="/pharmacies/:id/commandes" Method="GET" Call="Commandes"/>
  <Route Url="/pharmacies/:id/suggestions" Method="GET" Call="Suggestions"/>
  <Route Url="/dernieres-commandes" Method="GET" Call="DernieresCommandes"/>
  <Route Url="/explorer" Method="GET" Call="Explorer"/>
  <Route Url="/explorer-listing" Method="GET" Call="ExplorerListing"/>
  <Route Url="/commandes/:id" Method="GET" Call="Commande"/>
  <Route Url="/commandes" Method="POST" Call="PasserCommande"/>
  <Route Url="/validations" Method="GET" Call="Validations"/>
  <Route Url="/validations/:id" Method="GET" Call="Validation"/>
  <Route Url="/validations/:id" Method="POST" Call="Decider"/>
  <Route Url="/supervision" Method="GET" Call="Supervision"/>
  <Route Url="/analytics/:requete" Method="GET" Call="Analytique"/>
  <Route Url="/pivot-mdx" Method="POST" Call="PivotMdx"/>
  <Route Url="/mdx-sql" Method="POST" Call="MdxSql"/>
  <Route Url="/simulation" Method="GET" Call="Simulation"/>
  <Route Url="/simulation" Method="POST" Call="PiloterSimulation"/>
  <Route Url="/openapi" Method="GET" Call="OpenAPI"/>
</Routes>
}

/// Description OpenAPI 3 de cette API (servie par <code>GET /openapi</code>, lue par Swagger UI) : paramètres et schémas que la spécification
/// générée automatiquement par IRIS à partir de la table d'URL ne détaille pas.
XData Spec [ MimeType = application/json ]
{
{
  "openapi": "3.0.3",
  "info": {
    "title": "API Distributeur pharmaceutique (démo)",
    "version": "1.0.0",
    "description": "API consommée par les portails (pharmaciens, mobile, service client). Les lectures interrogent les tables IRIS (relationnel et colonne) ; **POST /commandes** déclenche un flux d'interopérabilité écrit avec pyprod (PharmaFlux.ApiBS puis CommandeBP puis CommandeStoreBO), visible dans la trace de la production PharmaFlux.PharmaProduction. Données entièrement fictives."
  },
  "servers": [ { "url": "/pharma/api" } ],
  "security": [ { "basicAuth": [] } ],
  "tags": [
    { "name": "Catalogue" }, { "name": "Pharmacies" }, { "name": "Commandes" }, { "name": "Validation" }, { "name": "Supervision" }
  ],
  "paths": {
    "/catalogue": { "get": { "tags": ["Catalogue"], "summary": "Recherche dans le catalogue (nom, DCI ou code CIP)",
      "parameters": [
        { "name": "q", "in": "query", "schema": { "type": "string" }, "example": "paracétamol" },
        { "name": "limit", "in": "query", "schema": { "type": "integer", "default": 20, "maximum": 100 } } ],
      "responses": { "200": { "description": "Produits", "content": { "application/json": { "schema": { "type": "array", "items": { "$ref": "#/components/schemas/Produit" } } } } } } } },
    "/pharmacies": { "get": { "tags": ["Pharmacies"], "summary": "Pharmacies clientes",
      "responses": { "200": { "description": "Pharmacies", "content": { "application/json": { "schema": { "type": "array", "items": { "$ref": "#/components/schemas/Pharmacie" } } } } } } } },
    "/pharmacies/{id}": { "get": { "tags": ["Pharmacies"], "summary": "Une pharmacie",
      "parameters": [ { "$ref": "#/components/parameters/PharmacieId" } ],
      "responses": { "200": { "description": "Pharmacie", "content": { "application/json": { "schema": { "$ref": "#/components/schemas/Pharmacie" } } } }, "404": { "$ref": "#/components/responses/Erreur" } } } },
    "/pharmacies/{id}/disponibilites": { "get": { "tags": ["Pharmacies"], "summary": "Disponibilité des produits à l'agence qui livre la pharmacie",
      "description": "Etat : Disponible, Tendu (sous le seuil de réapprovisionnement) ou Rupture.",
      "parameters": [ { "$ref": "#/components/parameters/PharmacieId" },
        { "name": "q", "in": "query", "schema": { "type": "string" }, "example": "amox" },
        { "name": "limit", "in": "query", "schema": { "type": "integer", "default": 50, "maximum": 200 } } ],
      "responses": { "200": { "description": "Disponibilités", "content": { "application/json": { "schema": { "type": "array", "items": { "$ref": "#/components/schemas/Disponibilite" } } } } }, "404": { "$ref": "#/components/responses/Erreur" } } } },
    "/pharmacies/{id}/tarifs": { "get": { "tags": ["Pharmacies"], "summary": "Prix nets de la pharmacie (remise négociée appliquée)",
      "parameters": [ { "$ref": "#/components/parameters/PharmacieId" },
        { "name": "q", "in": "query", "schema": { "type": "string" } },
        { "name": "limit", "in": "query", "schema": { "type": "integer", "default": 50, "maximum": 200 } } ],
      "responses": { "200": { "description": "Tarifs" }, "404": { "$ref": "#/components/responses/Erreur" } } } },
    "/pharmacies/{id}/commandes": { "get": { "tags": ["Commandes"], "summary": "Commandes de la pharmacie (50 dernières)",
      "parameters": [ { "$ref": "#/components/parameters/PharmacieId" },
        { "name": "enCours", "in": "query", "description": "1 : commandes non livrées seulement", "schema": { "type": "string", "enum": ["1"] } },
        { "name": "statut", "in": "query", "schema": { "$ref": "#/components/schemas/Statut" } } ],
      "responses": { "200": { "description": "Commandes", "content": { "application/json": { "schema": { "type": "array", "items": { "$ref": "#/components/schemas/CommandeResume" } } } } } } } },
    "/pharmacies/{id}/suggestions": { "get": { "tags": ["Pharmacies"], "summary": "Panier de réapprovisionnement suggéré",
      "description": "Références achetées au moins 3 fois sur 90 jours, pas depuis 14 jours, disponibles ; quantité = quantité habituelle. Agrégat calculé sur la table de faits en stockage colonne.",
      "parameters": [ { "$ref": "#/components/parameters/PharmacieId" } ],
      "responses": { "200": { "description": "Suggestions" }, "404": { "$ref": "#/components/responses/Erreur" } } } },
    "/commandes/{id}": { "get": { "tags": ["Commandes"], "summary": "Détail d'une commande et de ses lignes",
      "parameters": [ { "name": "id", "in": "path", "required": true, "schema": { "type": "integer" } } ],
      "responses": { "200": { "description": "Commande" }, "404": { "$ref": "#/components/responses/Erreur" } } } },
    "/commandes": { "post": { "tags": ["Commandes"], "summary": "Passer une commande (déclenche le flux d'interopérabilité)",
      "description": "La commande n'est pas écrite par l'API : elle est confiée au service PharmaFlux.ApiBS de la production, comme les commandes des autres canaux. Les quantités sont plafonnées au stock de l'agence ; les références en rupture sont ignorées. La commande apparaît aussitôt dans le cube PharmaVentes.",
      "requestBody": { "required": true, "content": { "application/json": { "schema": { "$ref": "#/components/schemas/NouvelleCommande" },
        "example": { "pharmacie": 1, "canal": "Portail", "lignes": [ { "produit": 4, "quantite": 3 }, { "produit": 5, "quantite": 2 } ] } } } },
      "responses": { "202": { "description": "Commande complexe : en attente de validation humaine (workflow). La réponse donne les motifs, le numéro de session et le lien vers la trace visuelle." },
        "201": { "description": "Commande créée", "content": { "application/json": { "schema": { "type": "object", "properties": { "commande": { "type": "integer" }, "lignes": { "type": "integer" }, "statut": { "type": "string", "example": "Reçue" } } } } } },
        "400": { "$ref": "#/components/responses/Erreur" }, "422": { "$ref": "#/components/responses/Erreur" }, "503": { "$ref": "#/components/responses/Erreur" } } } },
    "/validations": { "get": { "tags": ["Validation"], "summary": "Liste de travail des commandes à valider (workflow humain)",
      "description": "Tâches du rôle « Validation commandes » (EnsLib.Workflow). Chaque tâche porte le détail de la commande, les motifs de validation et le lien vers la trace visuelle de la session.",
      "parameters": [ { "name": "etat", "in": "query", "schema": { "type": "string", "enum": ["actives", "terminees"], "default": "actives" } } ],
      "responses": { "200": { "description": "Tâches" } } } },
    "/validations/{id}": {
      "get": { "tags": ["Validation"], "summary": "Une tâche de validation",
        "parameters": [ { "name": "id", "in": "path", "required": true, "schema": { "type": "integer" } } ],
        "responses": { "200": { "description": "Tâche" }, "404": { "$ref": "#/components/responses/Erreur" } } },
      "post": { "tags": ["Validation"], "summary": "Décision du valideur (Valider ou Refuser)",
        "description": "Le valideur est l'utilisateur authentifié (utilisateur de workflow du rôle). La décision relance le processus ValidationBP : si la commande est validée, elle est enregistrée dans la même session de trace et apparaît dans le cube PharmaVentes.",
        "parameters": [ { "name": "id", "in": "path", "required": true, "schema": { "type": "integer" } } ],
        "requestBody": { "required": true, "content": { "application/json": { "schema": { "type": "object", "required": ["action"], "properties": { "action": { "type": "string", "enum": ["Valider", "Refuser"] }, "commentaire": { "type": "string" } } }, "example": { "action": "Valider", "commentaire": "Client à jour de ses règlements" } } } },
        "responses": { "200": { "description": "Décision enregistrée" }, "403": { "$ref": "#/components/responses/Erreur" }, "404": { "$ref": "#/components/responses/Erreur" }, "409": { "$ref": "#/components/responses/Erreur" } } } },
    "/analytics/{requete}": { "get": { "tags": ["Analytics"], "summary": "Requête MDX nommée sur les cubes PharmaVentes / PharmaStocks (dashboards)",
      "parameters": [ { "name": "requete", "in": "path", "required": true, "schema": { "type": "string", "enum": ["statuts","stocks-bas","taches","produits","heures","conservation","kpi","mois","jours","classes","canaux","agences","laboratoires","regions","stocks-agences","stocks-types"] } } ],
      "responses": { "200": { "description": "Colonnes et lignes du résultat MDX" } } } },
    "/explorer": { "get": { "tags": ["Analytics"], "summary": "Exploration des cubes : mesures par niveau d'une dimension, avec filtres (drill-down et filtres croisés des dashboards)",
      "parameters": [ { "name": "cube", "in": "query", "schema": { "type": "string", "enum": ["ventes","stocks"] } }, { "name": "dim", "in": "query", "schema": { "type": "string" } },
        { "name": "hier", "in": "query", "schema": { "type": "string", "default": "H1" } }, { "name": "niveau", "in": "query", "schema": { "type": "string" } },
        { "name": "mesures", "in": "query", "schema": { "type": "string", "example": "CA,Quantite" } }, { "name": "filtres", "in": "query", "description": "JSON : [{dim,hier,niveau,cle}]", "schema": { "type": "string" } },
        { "name": "top", "in": "query", "schema": { "type": "integer" } }, { "name": "queue", "in": "query", "description": "Derniers membres (axe temporel)", "schema": { "type": "integer" } }, { "name": "tri", "in": "query", "schema": { "type": "string", "enum": ["valeur","naturel"] } } ],
      "responses": { "200": { "description": "Lignes {libelle, cle, valeurs}" } } } },
    "/explorer-listing": { "get": { "tags": ["Analytics"], "summary": "Lignes des tables sources (listing du cube) correspondant aux filtres",
      "parameters": [ { "name": "cube", "in": "query", "schema": { "type": "string", "enum": ["ventes","stocks"] } }, { "name": "filtres", "in": "query", "schema": { "type": "string" } }, { "name": "max", "in": "query", "schema": { "type": "integer", "default": 100 } } ],
      "responses": { "200": { "description": "Colonnes et lignes du listing" } } } },
    "/dernieres-commandes": { "get": { "tags": ["Commandes"], "summary": "Dernières commandes passées, avec le lien vers la trace visuelle de leur création",
      "parameters": [ { "name": "limit", "in": "query", "schema": { "type": "integer", "default": 15 } } ], "responses": { "200": { "description": "Liste" } } } },
    "/simulation": {
      "get": { "tags": ["Supervision"], "summary": "Etat du simulateur de messages aléatoires", "responses": { "200": { "description": "Etat" } } },
      "post": { "tags": ["Supervision"], "summary": "Active ou arrête la génération des messages simulés (max 1 message / 5 s, 1 workflow / 15 min)",
        "requestBody": { "content": { "application/json": { "schema": { "type": "object", "properties": { "actif": { "type": "boolean" } } } } } },
        "responses": { "200": { "description": "Nouvel état" } } }
    },
    "/supervision": { "get": { "tags": ["Supervision"], "summary": "Etat de la production et indicateurs d'activité",
      "responses": { "200": { "description": "Supervision" } } } }
  },
  "components": {
    "securitySchemes": { "basicAuth": { "type": "http", "scheme": "basic" } },
    "parameters": { "PharmacieId": { "name": "id", "in": "path", "required": true, "description": "Identifiant de la pharmacie", "schema": { "type": "integer" }, "example": 1 } },
    "responses": { "Erreur": { "description": "Erreur", "content": { "application/json": { "schema": { "type": "object", "properties": { "erreur": { "type": "string" } } } } } } },
    "schemas": {
      "Statut": { "type": "string", "enum": ["Reçue", "Préparée", "Expédiée", "Livrée"] },
      "Produit": { "type": "object", "properties": { "id": { "type": "integer" }, "cip13": { "type": "integer" }, "nom": { "type": "string" }, "dci": { "type": "string" }, "atc": { "type": "string" }, "laboratoire": { "type": "string" }, "prixFabricant": { "type": "number" }, "generique": { "type": "integer" }, "froid": { "type": "integer" } } },
      "Pharmacie": { "type": "object", "properties": { "id": { "type": "integer" }, "nom": { "type": "string" }, "ville": { "type": "string" }, "departement": { "type": "string" }, "region": { "type": "string" }, "groupement": { "type": "string" }, "agence": { "type": "string" } } },
      "Disponibilite": { "type": "object", "properties": { "produit": { "type": "integer" }, "cip13": { "type": "integer" }, "nom": { "type": "string" }, "laboratoire": { "type": "string" }, "stock": { "type": "integer" }, "etat": { "type": "string", "enum": ["Disponible", "Tendu", "Rupture"] } } },
      "CommandeResume": { "type": "object", "properties": { "id": { "type": "integer" }, "dateHeure": { "type": "string" }, "canal": { "type": "string" }, "statut": { "$ref": "#/components/schemas/Statut" }, "lignes": { "type": "integer" }, "montantHT": { "type": "number" } } },
      "NouvelleCommande": { "type": "object", "required": ["pharmacie", "lignes"], "properties": {
        "pharmacie": { "type": "integer" },
        "canal": { "type": "string", "enum": ["Portail", "Mobile", "EDI", "Téléphone"], "default": "Portail" },
        "circuit": { "type": "string", "enum": ["auto", "pyprod", "bpl"], "default": "auto", "description": "Processus de validation : auto (BPL à deux niveaux au-delà de 10 000 € HT, sinon processus pyprod à un niveau), pyprod ou bpl (forcé)" },
        "lignes": { "type": "array", "minItems": 1, "items": { "type": "object", "required": ["produit", "quantite"], "properties": { "produit": { "type": "integer" }, "quantite": { "type": "integer", "minimum": 1 } } } } } }
    }
  }
}
}

/// GET /openapi : description OpenAPI 3 de cette API.
ClassMethod OpenAPI() As %Status
{
	Set tXData=##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME()_"||Spec")
	Set %response.ContentType="application/json"
	Do tXData.Data.OutputToDevice()
	Quit $$$OK
}

/// Exécute une requête SQL et renvoie les lignes sous forme de tableau JSON d'objets (colonnes nommées par leurs alias).
ClassMethod Lignes(pSQL As %String, pArgs...) As %DynamicArray [ Private ]
{
	Set tArr=[]
	Set tRS=##class(%SQL.Statement).%ExecDirect(,pSQL,pArgs...)
	If tRS.%SQLCODE<0 Throw ##class(%Exception.General).%New("SQL",tRS.%SQLCODE,,tRS.%Message)
	Set tMeta=tRS.%GetMetadata(),tN=tMeta.columns.Count()
	While tRS.%Next() {
		Set tObj={}
		For i=1:1:tN {
			Set tName=tMeta.columns.GetAt(i).colName,tVal=tRS.%GetData(i)
			If $ISVALIDNUM(tVal)&&(tVal=+tVal)&&($LENGTH(tVal)<10) { Do tObj.%Set(tName,+tVal,"number") } Else { Do tObj.%Set(tName,tVal) }
		}
		Do tArr.%Push(tObj)
	}
	Quit tArr
}

ClassMethod Reponse(pObj As %DynamicAbstractObject, pStatut As %String = {..#HTTP200OK}) As %Status [ Private ]
{
	Set %response.Status=pStatut
	Write pObj.%ToJSON()
	Quit $$$OK
}

ClassMethod Erreur(pStatut As %String, pMessage As %String) As %Status [ Private ]
{
	Quit ..Reponse({"erreur":(pMessage)},pStatut)
}

/// GET /catalogue?q=texte&limit=20 : recherche par nom, DCI ou code CIP.
ClassMethod Catalogue() As %Status
{
	Set tQ=$GET(%request.Data("q",1)),tLimit=+$GET(%request.Data("limit",1),20)
	If tLimit>100 Set tLimit=100
	Set tLike="%"_$ZCONVERT(tQ,"U")_"%"
	Quit ..Reponse(..Lignes("SELECT TOP "_tLimit_" ID AS id, CIP13 AS cip13, Nom AS nom, DCI AS dci, ATC AS atc, Laboratoire->Nom AS laboratoire, PrixFabricant AS prixFabricant, Generique AS generique, Froid AS froid FROM Pharma.Produit WHERE UPPER(Nom) LIKE ? OR UPPER(DCI) LIKE ? OR CIP13 LIKE ? ORDER BY Nom",tLike,tLike,tLike))
}

ClassMethod Pharmacies() As %Status
{
	Quit ..Reponse(..Lignes("SELECT ID AS id, Nom AS nom, Ville AS ville, Departement AS departement, Region AS region, Groupement AS groupement, Entrepot->Nom AS agence, RemiseNegociee AS remiseNegociee FROM Pharma.Pharmacie ORDER BY Region, Ville, Nom"))
}

ClassMethod Pharmacie(pId As %Integer) As %Status
{
	Set tL=..Lignes("SELECT ID AS id, Nom AS nom, Ville AS ville, Departement AS departement, Region AS region, Groupement AS groupement, Entrepot->Nom AS agence, RemiseNegociee AS remiseNegociee FROM Pharma.Pharmacie WHERE ID = ?",pId)
	If 'tL.%Size() Quit ..Erreur(..#HTTP404NOTFOUND,"Pharmacie inconnue")
	Quit ..Reponse(tL.%Get(0))
}

/// GET /pharmacies/:id/disponibilites?q=texte : disponibilité à l'agence qui livre la pharmacie (Disponible, Tendu, Rupture).
ClassMethod Disponibilites(pId As %Integer) As %Status
{
	Set tEnt=..Agence(pId) If tEnt="" Quit ..Erreur(..#HTTP404NOTFOUND,"Pharmacie inconnue")
	Set tQ=$GET(%request.Data("q",1)),tLimit=+$GET(%request.Data("limit",1),50)
	If tLimit>500 Set tLimit=500
	Set tLike="%"_$ZCONVERT(tQ,"U")_"%"
	Quit ..Reponse(..Lignes("SELECT TOP "_tLimit_" p.ID AS produit, p.CIP13 AS cip13, p.Nom AS nom, p.DCI AS dci, p.Forme AS forme, p.Laboratoire->Nom AS laboratoire, ROUND(p.PrixFabricant * 1.08, 2) AS prix, p.Froid AS froid, s.Quantite AS stock, CASE WHEN s.Quantite <= 0 THEN 'Rupture' WHEN s.Quantite < s.Seuil THEN 'Tendu' ELSE 'Disponible' END AS etat FROM Pharma.StockCourant s JOIN Pharma.Produit p ON s.Produit = p.ID WHERE s.Entrepot = ? AND (UPPER(p.Nom) LIKE ? OR UPPER(p.DCI) LIKE ?) ORDER BY p.Nom",tEnt,tLike,tLike))
}

/// GET /pharmacies/:id/tarifs : prix nets de la pharmacie (prix distributeur, remise négociée).
ClassMethod Tarifs(pId As %Integer) As %Status
{
	Set tRem=..Lignes("SELECT RemiseNegociee AS remise FROM Pharma.Pharmacie WHERE ID = ?",pId)
	If 'tRem.%Size() Quit ..Erreur(..#HTTP404NOTFOUND,"Pharmacie inconnue")
	Set tQ=$GET(%request.Data("q",1)),tLimit=+$GET(%request.Data("limit",1),50)
	If tLimit>200 Set tLimit=200
	Set tLike="%"_$ZCONVERT(tQ,"U")_"%"
	Set tR=tRem.%Get(0).remise
	Quit ..Reponse({"remiseNegociee":(tR),"produits":(..Lignes("SELECT TOP "_tLimit_" ID AS produit, CIP13 AS cip13, Nom AS nom, ROUND(PrixFabricant * 1.08, 2) AS prixCatalogue, ROUND(PrixFabricant * 1.08 * (1 - ?/100), 2) AS prixNet FROM Pharma.Produit WHERE UPPER(Nom) LIKE ? OR UPPER(DCI) LIKE ? ORDER BY Nom",tR,tLike,tLike))})
}

/// GET /pharmacies/:id/commandes?statut=Expédiée : commandes de la pharmacie, les plus récentes d'abord (en cours = tout sauf Livrée).
ClassMethod Commandes(pId As %Integer) As %Status
{
	Set tStatut=$GET(%request.Data("statut",1)),tCours=($GET(%request.Data("enCours",1))="1")
	Set tSQL="SELECT TOP 50 c.ID AS id, c.DateHeure AS dateHeure, c.Canal AS canal, c.Statut AS statut, (SELECT COUNT(*) FROM Pharma.LigneCommande l WHERE l.Commande = c.ID) AS lignes, (SELECT SUM(l.MontantHT) FROM Pharma.LigneCommande l WHERE l.Commande = c.ID) AS montantHT FROM Pharma.Commande c WHERE c.Pharmacie = ?"
	If tCours Set tSQL=tSQL_" AND c.Statut <> 'Livrée'"
	If tStatut'="" Set tSQL=tSQL_" AND c.Statut = '"_$REPLACE(tStatut,"'","''")_"'"
	Quit ..Reponse(..Lignes(tSQL_" ORDER BY c.ID DESC",pId))
}

ClassMethod Commande(pId As %Integer) As %Status
{
	Set tL=..Lignes("SELECT c.ID AS id, c.Pharmacie AS pharmacie, c.DateHeure AS dateHeure, c.Canal AS canal, c.Statut AS statut, c.MajStatut AS majStatut, c.Entrepot->Nom AS agence FROM Pharma.Commande c WHERE c.ID = ?",pId)
	If 'tL.%Size() Quit ..Erreur(..#HTTP404NOTFOUND,"Commande inconnue")
	Set tObj=tL.%Get(0)
	Set tObj.lignes=..Lignes("SELECT Produit AS produit, Produit->Nom AS nom, Quantite AS quantite, PrixUnitaire AS prixUnitaire, Remise AS remise, MontantHT AS montantHT FROM Pharma.LigneCommande WHERE Commande = ?",pId)
	Quit ..Reponse(tObj)
}

/// GET /pharmacies/:id/suggestions : panier de réapprovisionnement construit sur l'historique d'achat des 90 derniers jours
/// (lecture agrégée de la table de faits en stockage colonne) : références achetées souvent et pas depuis 14 jours, quantité habituelle, si disponibles.
ClassMethod Suggestions(pId As %Integer) As %Status
{
	Set tEnt=..Agence(pId) If tEnt="" Quit ..Erreur(..#HTTP404NOTFOUND,"Pharmacie inconnue")
	Set tDepuis=+$HOROLOG-90,tRecent=+$HOROLOG-14
	Set tSug=..Lignes("SELECT TOP 20 l.Produit AS produit, l.Produit->Nom AS nom, COUNT(*) AS commandes, ROUND(SUM(l.Quantite) / COUNT(*), 0) AS quantiteHabituelle, MAX(l.DateCommande) AS derniereCommande, MAX(s.Quantite) AS stock FROM Pharma.LigneCommande l JOIN Pharma.Commande c ON l.Commande = c.ID JOIN Pharma.StockCourant s ON s.Produit = l.Produit AND s.Entrepot = ? WHERE c.Pharmacie = ? AND l.DateCommande >= ? GROUP BY l.Produit HAVING MAX(l.DateCommande) < ? AND COUNT(*) >= 3 AND MAX(s.Quantite) > 0 ORDER BY COUNT(*) DESC",tEnt,pId,tDepuis,tRecent)
	Set tIter=tSug.%GetIterator()
	While tIter.%GetNext(,.tObj) {
		Do tObj.%Set("derniereCommande",$ZDATE(tObj.derniereCommande,3))
	}
	Quit ..Reponse({"pharmacie":(pId),"suggestions":(tSug)})
}

/// POST /commandes {"pharmacie":ID,"canal":"Portail","lignes":[{"produit":ID,"quantite":N}]} : passe une commande en déclenchant le flux d'interopérabilité.
/// Enregistre une question du portail comme pivot « Pharma/Questions/Q_<empreinte> » (structure Analyzer : lignes, colonnes, mesure, filtres) pour l'ouvrir dans l'Analyzer ; renvoie le chemin du pivot.
/// Corps : {cube, titre, mesure:"[Measures].[X]", mesureTexte, lignes:{spec, tete?, ordre?}, colonnes:spec, filtres:[{spec,key,text}]} ; le pivot est un clone de Pharma/Pivots/S_Top_Produits (styles).
ClassMethod PivotMdx() As %Status
{
	Set tBody=""
	Try {
		Set tBody={}.%FromJSON(%request.Content)
	} Catch {
		Set tBody=""
	}
	If tBody="" Quit ..Erreur(..#HTTP400BADREQUEST,"Corps JSON invalide")
	Set tCube=tBody.cube
	If '$LISTFIND($LISTBUILD("PharmaVentes","PharmaStocks"),tCube) Quit ..Erreur(..#HTTP400BADREQUEST,"Cube inconnu")
	If $EXTRACT(tBody.mesure,1,12)'="[Measures].[" Quit ..Erreur(..#HTTP400BADREQUEST,"Mesure invalide")
	Set tNom="Q_"_$ZCRC(tBody.%ToJSON(),7)
	Set tFull="Pharma/Questions/"_tNom_".pivot"
	// accès par l'API de la bibliothèque DeepSee (les utilisateurs du portail n'ont pas de droit SQL sur les tables DeepSee)
	If ##class(%DeepSee.UserLibrary.Utils).%FolderItemExists(tFull) Do ##class(%DeepSee.UserLibrary.Utils).%DeleteFolderItem(tFull)
	Set tBase=##class(%DeepSee.UserLibrary.Utils).%OpenFolderItem("Pharma/Pivots/S_Top_Produits.pivot",.tSC0)
	If '$ISOBJECT(tBase) Quit ..Erreur(..#HTTP500INTERNALSERVERERROR,"Pivot modèle introuvable")
	Set tPivot=tBase.%ConstructClone(1)
	Set tPivot.name=tNom,tPivot.folderName="Pharma/Questions",tPivot.title=$EXTRACT(tBody.titre,1,200),tPivot.cubeName=$ZCONVERT(tCube,"U")
	Set tPivot.shared=1,tPivot.mdx="",tPivot.userMDX="",tPivot.manualMode=0
	Do tPivot.rowLevels.Clear(),tPivot.columnLevels.Clear(),tPivot.measures.Clear(),tPivot.filters.Clear()
	If tBody.lignes'="" {
		Set tL=##class(%DeepSee.Dashboard.PivotLevel).%New(),tL.spec=tBody.lignes.spec
		If +tBody.lignes.tete { Set tL.headEnabled=1,tL.headCount=+tBody.lignes.tete }
		If tBody.lignes.ordre'="" { Set tL.orderEnabled=1,tL.orderExpression=tBody.mesure,tL.orderDirection=tBody.lignes.ordre }
		Do tPivot.rowLevels.Insert(tL)
	}
	If tBody.colonnes'="" {
		Set tC=##class(%DeepSee.Dashboard.PivotLevel).%New(),tC.spec=tBody.colonnes
		Do tPivot.columnLevels.Insert(tC)
	}
	If $ISOBJECT(tBody.mesures) {
		// plusieurs mesures : [{spec,text}]
		Set tIt=tBody.mesures.%GetIterator()
		While tIt.%GetNext(.tK,.tMe) {
			If $EXTRACT(tMe.spec,1,12)'="[Measures].[" Continue
			Set tM=##class(%DeepSee.Dashboard.PivotLevel).%New(),tM.spec=tMe.spec,tM.text=tMe.text
			Do tPivot.measures.Insert(tM)
		}
	} Else {
		Set tM=##class(%DeepSee.Dashboard.PivotLevel).%New(),tM.spec=tBody.mesure,tM.text=tBody.mesureTexte
		Do tPivot.measures.Insert(tM)
	}
	If $ISOBJECT(tBody.filtres) {
		Set tIt=tBody.filtres.%GetIterator()
		While tIt.%GetNext(.tK,.tF) {
			Set tFi=##class(%DeepSee.Dashboard.PivotLevel).%New(),tFi.spec=tF.spec,tFi.key=tF.key,tFi.text=tF.text,tFi.value=tF.text
			Do tPivot.filters.Insert(tFi)
		}
	}
	Set tSC=tPivot.%Save()
	If $$$ISERR(tSC) Quit ..Erreur(..#HTTP500INTERNALSERVERERROR,$SYSTEM.Status.GetErrorText(tSC))
	Quit ..Reponse({"pivot":("Pharma/Questions/"_(tNom))})
}

/// Requêtes SQL exécutées par le moteur DeepSee pour une requête MDX (question du portail) : les caches (résultats MDX, requêtes SQL préparées de la table de faits) sont vidés
/// pour ce cube, la requête est exécutée, puis les instructions SQL préparées pendant l'exécution sont relevées dans INFORMATION_SCHEMA.STATEMENTS (les paramètres restent des « ? »).
/// Corps : {cube, mdx, drill?} (drill : DRILLTHROUGH du même contexte, pour le SQL des lignes sources). Réponse : {sql:[{type, texte}]}.
ClassMethod MdxSql() As %Status
{
	Set tBody=""
	Try {
		Set tBody={}.%FromJSON(%request.Content)
	} Catch {
		Set tBody=""
	}
	If tBody="" Quit ..Erreur(..#HTTP400BADREQUEST,"Corps JSON invalide")
	Set tCube=tBody.cube,tMdx=tBody.mdx
	If '$LISTFIND($LISTBUILD("PharmaVentes","PharmaStocks"),tCube) Quit ..Erreur(..#HTTP400BADREQUEST,"Cube inconnu")
	If $ZCONVERT($EXTRACT($ZSTRIP(tMdx,"<W"),1,6),"U")'="SELECT" Quit ..Erreur(..#HTTP400BADREQUEST,"Seules les requêtes SELECT sont acceptées")
	Set tSchema="Pharma_Cube_"_$EXTRACT(tCube,6,*)
	Do $SYSTEM.SQL.PurgeForTable(tSchema_".Fact")
	Set tDebut=$ZDATETIME($NOW(),3,1,6)
	Set tRS=##class(%DeepSee.ResultSet).%New()
	Do tRS.%SwitchToLocalCache()   // cache de résultats propre à cette exécution : le moteur interroge réellement la table de faits
	Set tSC=tRS.%PrepareMDX(tMdx)
	If $$$ISOK(tSC) Set tSC=tRS.%Execute()
	If $$$ISERR(tSC) Quit ..Erreur(..#HTTP400BADREQUEST,$SYSTEM.Status.GetErrorText(tSC))
	Set tRes={"sql":[],"plan":[]}
	// plan DeepSee : requêtes sur les dimensions (membres)
	If $$$ISOK(tRS.%GetPlan(.tPlan)) {
		For i=1:1:+$GET(tPlan) {
			Set tN=$GET(tPlan(i))
			If $LISTGET(tN,1)="dim" Do tRes.sql.%Push({"type":"Dimension","texte":($LISTGET(tN,2))})
		}
	}
	// instructions préparées pendant l'exécution (requêtes sur la table de faits)
	Hang 0.3
	Set tSt=##class(%SQL.Statement).%New()
	Set tSC=tSt.%Prepare("SELECT Timestamp, Statement FROM INFORMATION_SCHEMA.STATEMENTS WHERE Timestamp >= ? ORDER BY Timestamp")
	If $$$ISOK(tSC) {
		Set tR=tSt.%Execute(tDebut)
		While tR.%Next() {
			Set tTexte=tR.%GetData(2)
			If $ZCONVERT(tTexte,"U")'[$ZCONVERT(tSchema,"U") Continue
			If $ZCONVERT(tTexte,"U")["INFORMATION_SCHEMA" Continue
			Set tTexte=$ZSTRIP($PIECE($PIECE(tTexte,"/*#OPTIONS",1),"DECLARE QRS CURSOR FOR ",2),"<>W")
			If tTexte="" Continue
			Set tType=$SELECT($FIND($ZCONVERT(tTexte,"U"),"FACT"):"Faits",1:"Dimension")
			Do tRes.sql.%Push({"type":(tType),"texte":(tTexte)})
		}
	}
	// SQL du détail : requête source du listing (DRILLTHROUGH) du même contexte
	If $ZCONVERT($EXTRACT($ZSTRIP(tBody.drill,"<W"),1,12),"U")="DRILLTHROUGH" {
		Set tD=##class(%DeepSee.ResultSet).%New()
		Set tSC=tD.%PrepareMDX(tBody.drill)
		If $$$ISOK(tSC) Set tSC=tD.%Execute()
		If $$$ISOK(tSC) Do tRes.sql.%Push({"type":"Lignes sources","texte":(tD.%GetListingSQL())})
	}
	Quit ..Reponse(tRes)
}

ClassMethod PasserCommande() As %Status
{
	Set tBody=""
	Try {
		Set tBody={}.%FromJSON(%request.Content)
	} Catch {
		Set tBody=""
	}
	If tBody="" Quit ..Erreur(..#HTTP400BADREQUEST,"Corps JSON invalide")
	If '##class(Pharma.Pharmacie).%ExistsId(+tBody.pharmacie) Quit ..Erreur(..#HTTP400BADREQUEST,"Pharmacie inconnue")
	If '$ISOBJECT(tBody.lignes)||'tBody.lignes.%Size() Quit ..Erreur(..#HTTP400BADREQUEST,"Aucune ligne de commande")
	Set tCanal=$SELECT(tBody.canal'="":tBody.canal,1:"Portail")
	Set tCorr=$SYSTEM.Util.CreateGUID()
	Set tDemande={"correlation":(tCorr),"action":"commande","pharmacie":(+tBody.pharmacie),"canal":(tCanal),"lignes":(tBody.lignes)}
	If tBody.circuit'="" Do tDemande.%Set("circuit",tBody.circuit)
	Set tSC=..AppelerFlux(tDemande)
	If $$$ISERR(tSC) Quit ..Erreur("503 Service Unavailable","Flux indisponible : "_$SYSTEM.Status.GetErrorText(tSC))
	Set tRes=$GET(^Pharma.Api("Resultat",tCorr)) Kill ^Pharma.Api("Resultat",tCorr)
	If tRes="" Quit ..Erreur(..#HTTP500INTERNALSERVERERROR,"Le flux n'a pas répondu")
	Set tObj={}.%FromJSON(tRes)
	If tObj.ok,tObj.enValidation {
		Quit ..Reponse({"statut":"En validation","circuit":(tObj.circuit),"niveaux":(tObj.niveaux),"montantEstime":(tObj.montant),"motifs":(tObj.motifs),"session":(tObj.session),"traceUrl":("/csp/healthshare/pharma/EnsPortal.VisualTrace.zen?SESSIONID="_tObj.session),"suivi":("/pharma/api/validations")},"202 Accepted")
	}
	If 'tObj.ok Quit ..Erreur("422 Unprocessable Entity",$SELECT(tObj.%IsDefined("erreur"):tObj.erreur,1:"Aucune ligne n'a pu être servie (ruptures)"))
	Quit ..Reponse({"commande":(tObj.commande),"lignes":(tObj.lignes),"statut":"Reçue"},..#HTTP201CREATED)
}

/// Appelle le service d'entrée <code>PharmaFlux.ApiBS</code> de la production, en synchrone, depuis le process de la requête.
/// Le service est un hôte pyprod : l'objet Python garde une référence vers l'hôte IRIS, qui n'est donc pas détruit à la sortie de la méthode et ne se désenregistre pas
/// tout seul. Sans nettoyage, la requête suivante servie par le même process échouerait (ErrJobRegistryNotClean) : on appelle donc <method>OnTearDown</method> explicitement,
/// et, si une inscription périmée subsiste pour ce job, on la supprime avant de réessayer une fois.
ClassMethod AppelerFlux(pDemande As %DynamicObject) As %Status [ Private ]
{
	Set tSC=##class(Ens.Director).CreateBusinessService("PharmaFlux.ApiBS",.tSvc)
	If $$$ISERR(tSC),$SYSTEM.Status.GetErrorText(tSC)["JobRegistryNotClean" {
		Kill $$$EnsJobStatus($$$SystemName,$JOB)
		Kill $$$EnsJobLocal("ConfigName")
		Set tSC=##class(Ens.Director).CreateBusinessService("PharmaFlux.ApiBS",.tSvc)
	}
	If $$$ISERR(tSC) Quit tSC
	Set tSC=tSvc.ProcessInput(pDemande.%ToJSON(),.tOut)
	Do tSvc.OnTearDown()
	Kill tSvc
	Quit tSC
}

/// Rôles de workflow dont l'API expose les tâches : validation des commandes (processus pyprod ValidationBP et premier niveau du BPL) et direction commerciale (second niveau du BPL).
Parameter ROLES = "'Validation commandes','Direction commerciale'";

/// Colonnes d'une tâche (table EnsLib_Workflow.TaskResponse : les propriétés %… gardent leur % ; l'état et la session sont dans l'objet TaskStatus).
Parameter COLONNES = "t.ID, t.""%Subject"" AS Resume, t.""%Message"" AS Detail, t.""%Actions"" AS Actions, t.""%Action"" AS Decision, t.""%UserName"" AS Valideur, t.""%Priority"" AS Priorite, t.""%RoleName"" AS RoleWf, t.TaskStatus_IsComplete AS Terminee, t.TaskStatus_AssignedTo AS Assignee, t.TaskStatus_SessionId AS Session, t.TaskStatus_TimeCreated AS Creee, t.TaskStatus_TimeCompleted AS TermineeLe";

/// GET /validations?etat=actives|terminees : liste de travail de l'utilisateur authentifié (tâches des rôles de workflow dont il est membre).
/// Actives : plus anciennes d'abord ; terminées : plus récentes d'abord. Une tâche non assignée est proposée à tous les membres du rôle ; une tâche acceptée l'est à son valideur seul.
ClassMethod Validations() As %Status
{
	Set tEtat=$GET(%request.Data("etat",1),"actives")
	Set tFiltre=$SELECT(tEtat="terminees":"t.TaskStatus_IsComplete = 1",1:"(t.TaskStatus_IsComplete = 0 OR t.TaskStatus_IsComplete IS NULL) AND (t.TaskStatus_AssignedTo IS NULL OR t.TaskStatus_AssignedTo = '' OR t.TaskStatus_AssignedTo = ?)")
	Set tArr=[]
	Set tSQL="SELECT TOP 100 "_..#COLONNES_" FROM EnsLib_Workflow.TaskResponse t WHERE t.""%RoleName"" IN ("_..#ROLES_") AND t.""%RoleName"" IN (SELECT RoleName FROM EnsLib_Workflow.RoleMembership WHERE UserName = ?) AND "_tFiltre_" ORDER BY t.ID"_$SELECT(tEtat="terminees":" DESC",1:"")
	If tEtat="terminees" { Set tRS=##class(%SQL.Statement).%ExecDirect(,tSQL,$USERNAME) } Else { Set tRS=##class(%SQL.Statement).%ExecDirect(,tSQL,$USERNAME,$USERNAME) }
	If tRS.%SQLCODE<0 Quit ..Erreur(..#HTTP500INTERNALSERVERERROR,tRS.%Message)
	While tRS.%Next() {
		Do tArr.%Push(..TacheJSON(tRS))
	}
	Quit ..Reponse(tArr)
}

/// GET /validations/:id : une tâche de validation avec le détail de la commande.
ClassMethod Validation(pId As %Integer) As %Status
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT "_..#COLONNES_" FROM EnsLib_Workflow.TaskResponse t WHERE t.ID = ? AND t.""%RoleName"" IN ("_..#ROLES_")",pId)
	If 'tRS.%Next() Quit ..Erreur(..#HTTP404NOTFOUND,"Tâche inconnue")
	Quit ..Reponse(..TacheJSON(tRS))
}

ClassMethod TacheJSON(pRS As %SQL.StatementResult) As %DynamicObject [ Private ]
{
	Set tEtat=$SELECT(pRS.%Get("Terminee"):"Terminée",pRS.%Get("Assignee")'="":"Assignée",1:"Non assignée")
	Set tObj={"id":(pRS.%Get("ID")),"resume":(pRS.%Get("Resume")),"role":(pRS.%Get("RoleWf")),"etat":(tEtat),"valideur":(pRS.%Get("Valideur")),"assigneeA":(pRS.%Get("Assignee")),"decision":(pRS.%Get("Decision")),"priorite":(pRS.%Get("Priorite")),"creee":(pRS.%Get("Creee")),"termineeLe":(pRS.%Get("TermineeLe"))}
	Set tObj.actions=[]
	For i=1:1:$LENGTH(pRS.%Get("Actions"),",") {
		If $PIECE(pRS.%Get("Actions"),",",i)'="" Do tObj.actions.%Push($PIECE(pRS.%Get("Actions"),",",i))
	}
	Try { Set tObj.commande={}.%FromJSON(pRS.%Get("Detail")) } Catch { Set tObj.commande={"texte":(pRS.%Get("Detail"))} }
	Set tSession=pRS.%Get("Session")
	If tSession'="" Set tObj.session=tSession,tObj.traceUrl="/csp/healthshare/pharma/EnsPortal.VisualTrace.zen?SESSIONID="_tSession
	Quit tObj
}

/// POST /validations/:id {"action":"Valider"|"Refuser","commentaire":"..."} : décision d'un valideur. Le valideur est l'utilisateur authentifié, qui doit être
/// un utilisateur de workflow du rôle. Le processus ValidationBP reprend alors : si la commande est validée, elle est enregistrée (cube PharmaVentes) dans la même session.
ClassMethod Decider(pId As %Integer) As %Status
{
	Set tBody=""
	Try {
		Set tBody={}.%FromJSON(%request.Content)
	} Catch {
		Set tBody=""
	}
	If tBody="" Quit ..Erreur(..#HTTP400BADREQUEST,"Corps JSON invalide")
	Set tAction=tBody.action
	If (tAction'="Valider")&&(tAction'="Refuser") Quit ..Erreur(..#HTTP400BADREQUEST,"action : Valider ou Refuser")
	Set tTask=##class(EnsLib.Workflow.TaskResponse).%OpenId(pId)
	If '$ISOBJECT(tTask)||(..#ROLES'[("'"_tTask.%RoleName_"'")) Quit ..Erreur(..#HTTP404NOTFOUND,"Tâche inconnue")
	If tTask.%TaskStatus.IsComplete Quit ..Erreur("409 Conflict","Tâche déjà traitée")
	Set tUser=$USERNAME
	If '..EstMembre(tTask.%RoleName,tUser) Quit ..Erreur(..#HTTP403FORBIDDEN,"L'utilisateur "_tUser_" n'est pas valideur du rôle "_tTask.%RoleName)
	If tTask.%TaskStatus.AssignedTo'="",tTask.%TaskStatus.AssignedTo'=tUser Quit ..Erreur("409 Conflict","Tâche déjà acceptée par "_tTask.%TaskStatus.AssignedTo)
	// cycle de vie documenté : la tâche non assignée est d'abord acceptée par le valideur, puis terminée par une action
	If tTask.%TaskStatus.AssignedTo="" {
		Set tSC=##class(EnsLib.Workflow.Engine).AssignTask(tTask,tUser)
		If $$$ISERR(tSC) Quit ..Erreur(..#HTTP500INTERNALSERVERERROR,$SYSTEM.Status.GetErrorText(tSC))
		Set tTask=##class(EnsLib.Workflow.TaskResponse).%OpenId(pId)
	}
	If tBody.commentaire'="" Do tTask.%FormValues.SetAt(tBody.commentaire,"commentaire")
	Set tSC=##class(EnsLib.Workflow.Engine).CompleteTask(tTask,tAction)
	If $$$ISERR(tSC) Quit ..Erreur(..#HTTP500INTERNALSERVERERROR,$SYSTEM.Status.GetErrorText(tSC))
	Quit ..Reponse({"id":(pId),"decision":(tAction),"valideur":(tUser)})
}

ClassMethod EstMembre(pRole As %String, pUser As %String) As %Boolean [ Private ]
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM EnsLib_Workflow.RoleMembership WHERE RoleName = ? AND UserName = ?",pRole,pUser)
	Do tRS.%Next()
	Quit +tRS.%GetData(1)>0
}

/// GET /supervision : état des flux et indicateurs d'activité (utilisé par les écrans de démonstration).
ClassMethod Supervision() As %Status
{
	Do ##class(Ens.Director).GetProductionStatus(.tProd,.tEtat)
	Set tObj={"production":($GET(tProd)),"etat":($CASE($GET(tEtat),1:"En marche",2:"Arrêtée",3:"Suspendue",4:"Problème",:"Inconnu"))}
	Set tObj.charge=##class(Pharma.Sim.Control).Charge()
	Set tObj.simulation=''##class(Pharma.Sim.Control).Actif()
	Set tObj.commandes=+$GET(^Pharma.Sim("Stats","Commandes"))
	Set tObj.statutsAvances=+$GET(^Pharma.Sim("Stats","Avances"))
	Set tObj.receptions=+$GET(^Pharma.Sim("Stats","Receptions"))
	Set tObj.parStatut=..Lignes("SELECT Statut AS statut, COUNT(*) AS n FROM Pharma.Commande WHERE DateHeure >= ? GROUP BY Statut",$ZDATETIME($NOW()-1,3,1,3))
	Quit ..Reponse(tObj)
}

/// GET /analytics/:requete : requêtes MDX nommées (cubes PharmaVentes et PharmaStocks) consommées par les dashboards des UI Angular.
ClassMethod Analytique(pRequete As %String) As %Status
{
	// chiffre d'affaires HT en attente de validation : tâches de workflow non terminées, valorisées comme à la création (prix fabricant + 8 %, remise négociée)
	If pRequete="attente" {
		Set tMontant=0,tNb=0
		Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT t.""%Message"" AS Detail FROM EnsLib_Workflow.TaskResponse t WHERE (t.TaskStatus_IsComplete = 0 OR t.TaskStatus_IsComplete IS NULL) AND t.""%RoleName"" IN ("_..#ROLES_")")
		While tRS.%Next() {
			Try {
				Set tD={}.%FromJSON(tRS.%Get("Detail"))
				Set tRemise=+##class(Pharma.Pharmacie).RemiseNegocieeGetStored(tD.pharmacie)
				Set tIt=tD.lignes.%GetIterator()
				While tIt.%GetNext(,.tL) {
					Set tPrix=+##class(Pharma.Produit).PrixFabricantGetStored(tL.produit)
					Set tMontant=tMontant+(tL.quantite*tPrix*1.08*(1-(tRemise/100)))
				}
				Set tNb=tNb+1
			} Catch {}
		}
		Quit ..Reponse({"colonnes":["Montant","Commandes"],"lignes":[{"libelle":"EN ATTENTE","valeurs":[($NUMBER(tMontant,0)),(tNb)]}]})
	}
	Set tMDX=$CASE(pRequete,
		"kpi":"SELECT {[Measures].[CA],[Measures].[Quantite],[Measures].[Lignes],[Measures].[Remise]} ON 0 FROM [PharmaVentes]",
		"mois":"SELECT {[Measures].[CA],[Measures].[Quantite]} ON 0, TAIL([Date].[H1].[Mois].Members,13) ON 1 FROM [PharmaVentes]",
		"jours":"SELECT {[Measures].[CA],[Measures].[Lignes]} ON 0, TAIL([Date].[H1].[Jour].Members,14) ON 1 FROM [PharmaVentes]",
		"classes":"SELECT {[Measures].[CA],[Measures].[Quantite]} ON 0, NON EMPTY [Produit].[H1].[ATC1].Members ON 1 FROM [PharmaVentes]",
		"canaux":"SELECT {[Measures].[CA],[Measures].[Lignes]} ON 0, NON EMPTY [Canal].[H1].[Canal].Members ON 1 FROM [PharmaVentes]",
		"agences":"SELECT {[Measures].[CA],[Measures].[Quantite]} ON 0, NON EMPTY [Entrepot].[H1].[Entrepot].Members ON 1 FROM [PharmaVentes]",
		"laboratoires":"SELECT {[Measures].[CA]} ON 0, TOPCOUNT([Laboratoire].[H1].[Laboratoire].Members,8,[Measures].[CA]) ON 1 FROM [PharmaVentes]",
		"regions":"SELECT {[Measures].[CA]} ON 0, NON EMPTY [Pharmacie].[H1].[Region].Members ON 1 FROM [PharmaVentes]",
		"stocks-agences":"SELECT {[Measures].[Entrees],[Measures].[Sorties],[Measures].[StockNet]} ON 0, NON EMPTY [Entrepot].[H1].[Entrepot].Members ON 1 FROM [PharmaStocks]",
		"produits":"SELECT {[Measures].[Quantite],[Measures].[CA]} ON 0, TOPCOUNT([Produit].[H1].[Produit].Members,10,[Measures].[Quantite]) ON 1 FROM [PharmaVentes]",
		"heures":"SELECT {[Measures].[Lignes]} ON 0, [Heure].[H1].[Heure].Members ON 1 FROM [PharmaVentes]",
		"conservation":"SELECT {[Measures].[CA],[Measures].[Quantite]} ON 0, [Type].[H2].[Froid].Members ON 1 FROM [PharmaVentes]",
		"stocks-types":"SELECT {[Measures].[StockNet],[Measures].[Valeur]} ON 0, NON EMPTY [Froid].[H1].[Froid].Members ON 1 FROM [PharmaStocks]",
		:"")
	If tMDX="" {
		// requêtes SQL (état opérationnel : pipeline des commandes, alertes de stock, tâches de workflow)
		Set tSQL=$CASE(pRequete,
			"statuts":"SELECT Statut AS libelle, COUNT(*) AS n FROM Pharma.Commande WHERE DateHeure >= ? GROUP BY Statut ORDER BY CASE Statut WHEN 'Reçue' THEN 1 WHEN 'Préparée' THEN 2 WHEN 'Expédiée' THEN 3 ELSE 4 END",
			"stocks-bas":"SELECT TOP 10 Produit->Nom || ' · ' || Entrepot->Nom AS libelle, Quantite AS stock, Seuil AS seuil FROM Pharma.StockCourant WHERE Quantite < Seuil ORDER BY Quantite - Seuil",
			"taches":"SELECT ""%RoleName"" AS libelle, SUM(CASE WHEN TaskStatus_IsComplete=1 THEN 0 ELSE 1 END) AS encours, SUM(CASE WHEN TaskStatus_IsComplete=1 THEN 1 ELSE 0 END) AS terminees FROM EnsLib_Workflow.TaskResponse GROUP BY ""%RoleName""",
			:"")
		If tSQL="" Quit ..Reponse({"erreur":("requête inconnue : "_pRequete)},..#HTTP404NOTFOUND)
		Set tRows=$SELECT(pRequete="statuts":..Lignes(tSQL,$ZDATETIME($NOW()-1,3,1,3)),1:..Lignes(tSQL)),tCols=[],tLignes=[]
		If tRows.%Size() {
			Set tIt=tRows.%Get(0).%GetIterator()
			While tIt.%GetNext(.tK) { If tK'="libelle" Do tCols.%Push(tK) }
			For i=0:1:tRows.%Size()-1 {
				Set tV=[],tR=tRows.%Get(i)
				For j=0:1:tCols.%Size()-1 Do tV.%Push(+tR.%Get(tCols.%Get(j)))
				Do tLignes.%Push({"libelle":(tR.libelle),"valeurs":(tV)})
			}
		}
		Quit ..Reponse({"colonnes":(tCols),"lignes":(tLignes)})
	}
	Set tRS=##class(%DeepSee.ResultSet).%New()
	Set tSC=tRS.%PrepareMDX(tMDX) If $$$ISERR(tSC) Quit tSC
	Set tSC=tRS.%Execute() If $$$ISERR(tSC) Quit tSC
	Set tNbC=tRS.%GetColumnCount(),tNbL=tRS.%GetRowCount()
	Set tCols=[],tLignes=[]
	For j=1:1:tNbC { Kill tL Do tRS.%GetOrdinalLabel(.tL,1,j) Do tCols.%Push($GET(tL(1),$GET(tL))) }
	If tNbL=0 Set tNbL=1
	For i=1:1:tNbL {
		Kill tL Do tRS.%GetOrdinalLabel(.tL,2,i)
		Set tV=[]
		For j=1:1:tNbC { Set tX=tRS.%GetOrdinalValue(j,i) Do tV.%Push($SELECT(tX="":0,1:+tX)) }
		Do tLignes.%Push({"libelle":($GET(tL(1),$GET(tL))),"valeurs":(tV)})
	}
	Quit ..Reponse({"colonnes":(tCols),"lignes":(tLignes)})
}

/// Identifiant MDX sûr (dimension, hiérarchie, niveau, mesure) : lettres, chiffres et _ seulement.
ClassMethod Ident(pS As %String) As %Boolean [ Private ]
{
	Quit (pS?1.(1A,1N,1"_"))
}

/// Tuple de filtres MDX (slicer) construit à partir du JSON [{dim,hier,niveau,cle}] ; "" si aucun. Les clés sont échappées (] devient ]]).
ClassMethod Slicer(pJSON As %String, Output pErr As %String) As %String [ Private ]
{
	Set pErr="",tOut=""
	If pJSON="" Quit ""
	Set tArr={}.%FromJSON(pJSON)
	Set tIt=tArr.%GetIterator()
	While tIt.%GetNext(.tK,.tF) {
		If '..Ident(tF.dim)||'..Ident(tF.hier)||'..Ident(tF.niveau) Set pErr="filtre invalide" Quit
		Set tCle=$REPLACE(tF.cle,"]","]]")
		Set tOut=tOut_$SELECT(tOut="":"",1:",")_"["_tF.dim_"].["_tF.hier_"].["_tF.niveau_"].&["_tCle_"]"
	}
	Quit $SELECT(tOut="":"",1:" WHERE ("_tOut_")")
}

/// GET /explorer : mesures par membres d'un niveau (dim vide : total), filtrées par les sélections des autres graphiques ; tri décroissant sur la première mesure sauf pour les axes temporels.
ClassMethod Explorer() As %Status
{
	Set tCube=$CASE($GET(%request.Data("cube",1),"ventes"),"stocks":"PharmaStocks",:"PharmaVentes")
	Set tDim=$GET(%request.Data("dim",1)),tHier=$GET(%request.Data("hier",1),"H1"),tNiv=$GET(%request.Data("niveau",1))
	Set tMes=$GET(%request.Data("mesures",1),"CA"),tTop=+$GET(%request.Data("top",1)),tTri=$GET(%request.Data("tri",1),"valeur"),tQueue=+$GET(%request.Data("queue",1))
	Set tM="",tOk=1
	For i=1:1:$LENGTH(tMes,",") {
		Set tX=$PIECE(tMes,",",i)
		If '..Ident(tX) { Set tOk=0 } Else { Set tM=tM_$SELECT(tM="":"",1:",")_"[Measures].["_tX_"]" }
	}
	If 'tOk||(tM="")||((tDim'="")&&('..Ident(tDim)||'..Ident(tHier)||'..Ident(tNiv))) Quit ..Reponse({"erreur":"paramètres invalides"},..#HTTP400BADREQUEST)
	Set tSl=..Slicer($GET(%request.Data("filtres",1)),.tErr)
	If tErr'="" Quit ..Reponse({"erreur":(tErr)},..#HTTP400BADREQUEST)
	If tDim="" { Set tMDX="SELECT {"_tM_"} ON 0 FROM ["_tCube_"]"_tSl }
	Else {
		Set tSet="["_tDim_"].["_tHier_"].["_tNiv_"].Members"
		If tQueue>0 Set tSet="TAIL("_tSet_","_tQueue_")"
		If tTri="valeur" Set tSet="ORDER("_tSet_","_$PIECE(tM,",",1)_",BDESC)"
		If tTop>0 Set tSet="HEAD("_tSet_","_tTop_")"
		Set tMDX="SELECT {"_tM_"} ON 0, NON EMPTY "_tSet_" ON 1 FROM ["_tCube_"]"_tSl
	}
	Set tRS=##class(%DeepSee.ResultSet).%New()
	Set tSC=tRS.%PrepareMDX(tMDX) If $$$ISERR(tSC) Quit tSC
	Set tSC=tRS.%Execute() If $$$ISERR(tSC) Quit tSC
	Set tNbC=tRS.%GetColumnCount(),tNbL=tRS.%GetRowCount(),tCols=[],tLignes=[]
	For j=1:1:tNbC { Kill tL Do tRS.%GetOrdinalLabel(.tL,1,j) Do tCols.%Push($GET(tL(1),$GET(tL))) }
	If tDim="" Set tNbL=1
	For i=1:1:tNbL {
		Set tLib="Total",tKey=""
		If tDim'="" { Kill tL,tKy Do tRS.%GetOrdinalLabel(.tL,2,i) Do tRS.%GetOrdinalKey(.tKy,2,i) Set tLib=$GET(tL(1),$GET(tL)),tKey=$GET(tKy(1),$GET(tKy)) }
		Set tV=[]
		For j=1:1:tNbC { Set tX=tRS.%GetOrdinalValue(j,i) Do tV.%Push($SELECT(tX="":0,1:+tX)) }
		Do tLignes.%Push({"libelle":(tLib),"cle":(tKey),"valeurs":(tV)})
	}
	Quit ..Reponse({"colonnes":(tCols),"lignes":(tLignes)})
}

/// GET /explorer-listing : lignes des tables sources (listing « Détail » du cube) pour les filtres courants, les plus récentes d'abord.
ClassMethod ExplorerListing() As %Status
{
	Set tCube=$CASE($GET(%request.Data("cube",1),"ventes"),"stocks":"PharmaStocks",:"PharmaVentes")
	Set tMax=+$GET(%request.Data("max",1),100) If (tMax<1)||(tMax>500) Set tMax=100
	Set tSl=..Slicer($GET(%request.Data("filtres",1)),.tErr)
	If tErr'="" Quit ..Reponse({"erreur":(tErr)},..#HTTP400BADREQUEST)
	Set tRS=##class(%DeepSee.ResultSet).%New()
	Set tSC=tRS.%PrepareMDX("DRILLTHROUGH MAXROWS "_tMax_" SELECT FROM ["_tCube_"]"_tSl) If $$$ISERR(tSC) Quit tSC
	Set tSC=tRS.%Execute() If $$$ISERR(tSC) Quit tSC
	Set tStmt=##class(%SQL.Statement).%New()
	Set tSC=tStmt.%Prepare(tRS.%GetListingSQL()) If $$$ISERR(tSC) Quit tSC
	Set tL=tStmt.%Execute(),tMeta=tL.%GetMetadata(),tNb=tMeta.columns.Count(),tCols=[],tLignes=[]
	For i=1:1:tNb Do tCols.%Push(tMeta.columns.GetAt(i).colName)
	While tL.%Next() {
		Set tV=[] For i=1:1:tNb Do tV.%Push(tL.%GetData(i))
		Do tLignes.%Push(tV)
		If tLignes.%Size()>=tMax Quit
	}
	Set tTot=""
	Set tMes=$SELECT(tCube="PharmaVentes":"Lignes",1:"%COUNT")
	Set tR2=##class(%DeepSee.ResultSet).%New()
	If $$$ISOK(tR2.%PrepareMDX("SELECT [Measures].["_tMes_"] ON 0 FROM ["_tCube_"]"_tSl)),$$$ISOK(tR2.%Execute()) Set tTot=+tR2.%GetOrdinalValue(1,1)
	Quit ..Reponse({"colonnes":(tCols),"lignes":(tLignes),"total":(tTot),"max":(tMax)})
}

/// GET /dernieres-commandes?limit=15 : les dernières commandes (tous canaux) et le lien vers la Visual Trace de la session qui les a créées.
ClassMethod DernieresCommandes() As %Status
{
	Set tN=+$GET(%request.Data("limit",1),15) If (tN<1)||(tN>100) Set tN=15
	Set tL=..Lignes("SELECT TOP "_tN_" c.ID AS id, c.DateHeure AS dateHeure, c.Pharmacie->Nom || ' (' || c.Pharmacie->Ville || ')' AS pharmacie, c.Canal AS canal, c.Statut AS statut, c.Session AS session, (SELECT SUM(l.MontantHT) FROM Pharma.LigneCommande l WHERE l.Commande = c.ID) AS montant FROM Pharma.Commande c ORDER BY c.ID DESC")
	Set tIt=tL.%GetIterator()
	While tIt.%GetNext(.tK,.tV) { If +tV.session { Do tV.%Set("traceUrl","/csp/healthshare/pharma/EnsPortal.VisualTrace.zen?SESSIONID="_tV.session_"&$NAMESPACE=PHARMA") } }
	Quit ..Reponse(tL)
}

/// GET /simulation : état du simulateur de messages aléatoires (interrupteur de l'UI de démo).
ClassMethod Simulation() As %Status
{
	Quit ..Reponse(..EtatSimulation())
}

/// POST /simulation {"actif": true|false} : active ou arrête la génération de tous les messages simulés (commandes, logistique, réceptions, workflow).
ClassMethod PiloterSimulation() As %Status
{
	Set tBody={}.%FromJSON(%request.Content)
	If tBody.actif { Do ##class(Pharma.Sim.Control).Demarrer() } Else { Do ##class(Pharma.Sim.Control).Arreter() }
	Quit ..Reponse(..EtatSimulation())
}

ClassMethod EtatSimulation() As %DynamicObject [ Private ]
{
	Set tObj={"actif":(''##class(Pharma.Sim.Control).Actif()),"intervalleMessageSecondes":(##class(Pharma.Sim.Control).#INTERVALLEMESSAGE),"intervalleWorkflowSecondes":(##class(Pharma.Sim.Control).#INTERVALLEWORKFLOW)}
	Set tObj.commandes=+$GET(^Pharma.Sim("Stats","Commandes"))
	Set tObj.workflows=+$GET(^Pharma.Sim("Stats","Workflows"))
	Set tD=+$GET(^Pharma.Sim("Dernier","workflow"))
	Set tReste=tD+##class(Pharma.Sim.Control).#INTERVALLEWORKFLOW-($PIECE($ZTIMESTAMP,",",1)*86400+$PIECE($ZTIMESTAMP,",",2))
	Set tObj.prochainWorkflowDans=$SELECT((tD=0)||(tReste<0):0,1:$NORMALIZE(tReste,0))
	Quit tObj
}

ClassMethod Agence(pPharmacie As %Integer) As %String [ Private ]
{
	Set tL=..Lignes("SELECT Entrepot AS e FROM Pharma.Pharmacie WHERE ID = ?",pPharmacie)
	Quit $SELECT(tL.%Size():tL.%Get(0).e,1:"")
}

}
