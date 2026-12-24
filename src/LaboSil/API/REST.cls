/// API REST de l'application SIL (biologie générale), consommée par son interface : /labo-sil/api (namespace LABOSIL).
/// Lectures : SQL sous l'identité de l'appelant (droits SQL + ROWLEVELSECURITY). Écritures : jamais directes, toujours par le service d'entrée
/// <class>LaboSilFlux.ApiBS</class> de la production (réponse 202 avec la session de la trace).
/// Contrat : XData Spec (OpenAPI 3), servi par GET /openapi et lu par le Swagger UI.
Include Ensemble

Class LaboSil.API.REST Extends %CSP.REST
{

Parameter CONTENTTYPE = "application/json";

Parameter CHARSET = "utf-8";

Parameter HandleCorsRequest = 1;

Parameter UseSession = 0;

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
  <Route Url="/" Method="GET" Call="Racine"/>
  <Route Url="/referentiels/:type" Method="GET" Call="Referentiel"/>
  <Route Url="/patients" Method="GET" Call="Patients"/>
  <Route Url="/patients/:id" Method="GET" Call="Patient"/>
  <Route Url="/demandes" Method="GET" Call="Demandes"/>
  <Route Url="/demandes" Method="POST" Call="NouvelleDemande"/>
  <Route Url="/demandes/:id" Method="GET" Call="Demande"/>
  <Route Url="/resultats" Method="GET" Call="Resultats"/>
  <Route Url="/resultats" Method="POST" Call="NouveauResultat"/>
  <Route Url="/validations" Method="GET" Call="Validations"/>
  <Route Url="/validations/:id" Method="GET" Call="Validation"/>
  <Route Url="/validations/:id" Method="POST" Call="Decider"/>
  <Route Url="/flux/messages" Method="POST" Call="MessageHL7"/>
  <Route Url="/flux/trace/:session" Method="GET" Call="Trace"/>
  <Route Url="/flux/messages-recents" Method="GET" Call="MessagesRecents"/>
  <Route Url="/simulation" Method="GET" Call="Simulation"/>
  <Route Url="/simulation" Method="POST" Call="PiloterSimulation"/>
  <Route Url="/supervision" Method="GET" Call="Supervision"/>
  <Route Url="/openapi" Method="GET" Call="OpenAPI"/>
</Routes>
}

/// Rôle de workflow dont l'API expose les tâches (nom de l'opération de la production).
Parameter ROLES = "'Validation biologique'";

XData Spec [ MimeType = application/json ]
{
{
 "openapi": "3.0.3",
 "info": {
  "title": "API LABO · SIL",
  "version": "1.0.0",
  "description": "API de l'application (namespace LABOSIL) : consommée par son interface. Les écritures passent par ApiBS de la production de l'application ; lectures filtrées par rôle."
 },
 "servers": [
  {
   "url": "/labo-sil/api"
  }
 ],
 "security": [
  {
   "basicAuth": []
  }
 ],
 "tags": [
  {
   "name": "Référentiels"
  },
  {
   "name": "SIL"
  },
  {
   "name": "Validation biologique"
  },
  {
   "name": "Microbiologie"
  },
  {
   "name": "Anatomopathologie"
  },
  {
   "name": "Génétique"
  },
  {
   "name": "Biobanque"
  },
  {
   "name": "Interopérabilité"
  },
  {
   "name": "FHIR"
  },
  {
   "name": "Simulation"
  },
  {
   "name": "Analytique"
  },
  {
   "name": "Documentation"
  }
 ],
 "paths": {
  "/patients": {
   "get": {
    "tags": [
     "SIL"
    ],
    "summary": "Patients (filtré par rôle)",
    "responses": {
     "200": {
      "description": "Patients",
      "content": {
       "application/json": {
        "schema": {
         "type": "array",
         "items": {
          "$ref": "#/components/schemas/Patient"
         }
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "parameters": [
     {
      "name": "q",
      "in": "query",
      "description": "Nom, prénom ou identifiant",
      "schema": {
       "type": "string"
      }
     },
     {
      "name": "limite",
      "in": "query",
      "description": "Nombre maximal de lignes (défaut 50)",
      "schema": {
       "type": "integer"
      }
     },
     {
      "name": "debut",
      "in": "query",
      "description": "Décalage",
      "schema": {
       "type": "integer"
      }
     }
    ]
   }
  },
  "/patients/{id}": {
   "get": {
    "tags": [
     "SIL"
    ],
    "summary": "Fiche patient avec adresse calculée",
    "responses": {
     "200": {
      "description": "Patient",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Patient"
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "parameters": [
     {
      "name": "id",
      "in": "path",
      "required": true,
      "schema": {
       "type": "string"
      }
     }
    ]
   }
  },
  "/demandes": {
   "get": {
    "tags": [
     "SIL"
    ],
    "summary": "Demandes d'analyses",
    "responses": {
     "200": {
      "description": "Demandes",
      "content": {
       "application/json": {
        "schema": {
         "type": "array",
         "items": {
          "$ref": "#/components/schemas/Demande"
         }
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "parameters": [
     {
      "name": "patient",
      "in": "query",
      "description": "Identifiant patient",
      "schema": {
       "type": "string"
      }
     },
     {
      "name": "statut",
      "in": "query",
      "description": "Statut",
      "schema": {
       "type": "string"
      }
     },
     {
      "name": "urgence",
      "in": "query",
      "description": "true : urgences seulement",
      "schema": {
       "type": "boolean"
      }
     },
     {
      "name": "limite",
      "in": "query",
      "description": "Nombre maximal de lignes (défaut 50)",
      "schema": {
       "type": "integer"
      }
     },
     {
      "name": "debut",
      "in": "query",
      "description": "Décalage",
      "schema": {
       "type": "integer"
      }
     }
    ]
   },
   "post": {
    "tags": [
     "SIL"
    ],
    "summary": "Nouvelle demande (prescription) : entre dans le flux DemandeBS → DemandeBP → DemandeStoreBO",
    "responses": {
     "202": {
      "description": "Demande acceptée, trace disponible",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Accuse"
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "requestBody": {
     "required": true,
     "content": {
      "application/json": {
       "schema": {
        "$ref": "#/components/schemas/DemandeNouvelle"
       }
      }
     }
    }
   }
  },
  "/demandes/{id}": {
   "get": {
    "tags": [
     "SIL"
    ],
    "summary": "Demande, ses examens et ses résultats",
    "responses": {
     "200": {
      "description": "Demande",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Demande"
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "parameters": [
     {
      "name": "id",
      "in": "path",
      "required": true,
      "schema": {
       "type": "string"
      }
     }
    ]
   }
  },
  "/resultats": {
   "get": {
    "tags": [
     "SIL"
    ],
    "summary": "Résultats",
    "responses": {
     "200": {
      "description": "Résultats",
      "content": {
       "application/json": {
        "schema": {
         "type": "array",
         "items": {
          "$ref": "#/components/schemas/Resultat"
         }
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "parameters": [
     {
      "name": "demande",
      "in": "query",
      "description": "Identifiant de demande",
      "schema": {
       "type": "string"
      }
     },
     {
      "name": "critique",
      "in": "query",
      "description": "true : valeurs critiques",
      "schema": {
       "type": "boolean"
      }
     },
     {
      "name": "limite",
      "in": "query",
      "description": "Nombre maximal de lignes (défaut 50)",
      "schema": {
       "type": "integer"
      }
     },
     {
      "name": "debut",
      "in": "query",
      "description": "Décalage",
      "schema": {
       "type": "integer"
      }
     }
    ]
   },
   "post": {
    "tags": [
     "SIL"
    ],
    "summary": "Résultat d'un automate ou d'un sous-traitant (équivalent ORU^R01) : entre dans ResultatBS → ResultatBP → ResultatStoreBO",
    "responses": {
     "202": {
      "description": "Résultat accepté",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Accuse"
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "requestBody": {
     "required": true,
     "content": {
      "application/json": {
       "schema": {
        "$ref": "#/components/schemas/ResultatNouveau"
       }
      }
     }
    }
   }
  },
  "/validations": {
   "get": {
    "tags": [
     "Validation biologique"
    ],
    "summary": "Liste de travail du biologiste (résultats critiques ou hors normes)",
    "responses": {
     "200": {
      "description": "Tâches",
      "content": {
       "application/json": {
        "schema": {
         "type": "array",
         "items": {
          "$ref": "#/components/schemas/Validation"
         }
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "parameters": [
     {
      "name": "terminee",
      "in": "query",
      "description": "true : tâches closes",
      "schema": {
       "type": "boolean"
      }
     },
     {
      "name": "limite",
      "in": "query",
      "description": "Nombre maximal de lignes (défaut 50)",
      "schema": {
       "type": "integer"
      }
     },
     {
      "name": "debut",
      "in": "query",
      "description": "Décalage",
      "schema": {
       "type": "integer"
      }
     }
    ]
   }
  },
  "/validations/{id}": {
   "get": {
    "tags": [
     "Validation biologique"
    ],
    "summary": "Détail d'une tâche",
    "responses": {
     "200": {
      "description": "Tâche",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Validation"
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "parameters": [
     {
      "name": "id",
      "in": "path",
      "required": true,
      "schema": {
       "type": "string"
      }
     }
    ]
   },
   "post": {
    "tags": [
     "Validation biologique"
    ],
    "summary": "Décision : valider, refaire ou rejeter",
    "responses": {
     "200": {
      "description": "Décision enregistrée",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Accuse"
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "parameters": [
     {
      "name": "id",
      "in": "path",
      "required": true,
      "schema": {
       "type": "string"
      }
     }
    ],
    "requestBody": {
     "required": true,
     "content": {
      "application/json": {
       "schema": {
        "$ref": "#/components/schemas/Decision"
       }
      }
     }
    }
   }
  },
  "/referentiels/{type}": {
   "get": {
    "tags": [
     "Référentiels"
    ],
    "summary": "Liste d'un référentiel (examens, medecins, etablissements, laboratoires, pays, regions, villes, marches)",
    "responses": {
     "200": {
      "description": "OK"
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "parameters": [
     {
      "name": "type",
      "in": "path",
      "required": true,
      "schema": {
       "type": "string",
       "enum": [
        "examens",
        "medecins",
        "etablissements",
        "laboratoires",
        "marches",
        "pays",
        "regions",
        "villes"
       ]
      }
     },
     {
      "name": "q",
      "in": "query",
      "description": "Recherche texte",
      "schema": {
       "type": "string"
      }
     },
     {
      "name": "limite",
      "in": "query",
      "description": "Nombre maximal de lignes (défaut 50)",
      "schema": {
       "type": "integer"
      }
     },
     {
      "name": "debut",
      "in": "query",
      "description": "Décalage",
      "schema": {
       "type": "integer"
      }
     }
    ]
   }
  },
  "/flux/messages": {
   "post": {
    "tags": [
     "Interopérabilité"
    ],
    "summary": "Message HL7 v2 brut (ORM^O01, OML^O21, ORU^R01, ADT^A28) : HL7BS → routage vers le flux concerné",
    "responses": {
     "202": {
      "description": "ACK",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Accuse"
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "requestBody": {
     "required": true,
     "content": {
      "application/json": {
       "schema": {
        "type": "object",
        "properties": {
         "message": {
          "type": "string",
          "description": "Segments séparés par \\r"
         }
        },
        "required": [
         "message"
        ]
       }
      }
     }
    }
   }
  },
  "/flux/trace/{session}": {
   "get": {
    "tags": [
     "Interopérabilité"
    ],
    "summary": "Trace d'une session (messages de bout en bout, équivalent du Visual Trace)",
    "responses": {
     "200": {
      "description": "Messages de la session",
      "content": {
       "application/json": {
        "schema": {
         "type": "array",
         "items": {
          "$ref": "#/components/schemas/TraceMessage"
         }
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "parameters": [
     {
      "name": "session",
      "in": "path",
      "required": true,
      "schema": {
       "type": "integer"
      }
     }
    ]
   }
  },
  "/flux/messages-recents": {
   "get": {
    "tags": [
     "Interopérabilité"
    ],
    "summary": "Derniers messages de la production, par application",
    "responses": {
     "200": {
      "description": "Messages",
      "content": {
       "application/json": {
        "schema": {
         "type": "array",
         "items": {
          "$ref": "#/components/schemas/TraceMessage"
         }
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "parameters": [
     {
      "name": "application",
      "in": "query",
      "description": "SIL, MICRO, ANAPATH, GENET, BANQUE",
      "schema": {
       "type": "string"
      }
     },
     {
      "name": "origine",
      "in": "query",
      "description": "SIMULATION ou API ou AUTOMATE",
      "schema": {
       "type": "string"
      }
     },
     {
      "name": "limite",
      "in": "query",
      "description": "Nombre maximal de lignes (défaut 50)",
      "schema": {
       "type": "integer"
      }
     },
     {
      "name": "debut",
      "in": "query",
      "description": "Décalage",
      "schema": {
       "type": "integer"
      }
     }
    ]
   }
  },
  "/simulation": {
   "get": {
    "tags": [
     "Simulation"
    ],
    "summary": "Simulation de cette application",
    "responses": {
     "200": {
      "description": "État",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Simulation"
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    }
   },
   "post": {
    "tags": [
     "Simulation"
    ],
    "summary": "Démarrer, arrêter, régler la charge",
    "responses": {
     "200": {
      "description": "État",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Simulation"
        }
       }
      }
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    },
    "requestBody": {
     "required": true,
     "content": {
      "application/json": {
       "schema": {
        "$ref": "#/components/schemas/SimulationCommande"
       }
      }
     }
    }
   }
  },
  "/supervision": {
   "get": {
    "tags": [
     "Interopérabilité"
    ],
    "summary": "État de la production de l'application",
    "responses": {
     "200": {
      "description": "Supervision"
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    }
   }
  },
  "/openapi": {
   "get": {
    "tags": [
     "Documentation"
    ],
    "summary": "Cette spécification",
    "responses": {
     "200": {
      "description": "OpenAPI 3.0"
     },
     "400": {
      "description": "Requête invalide",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     },
     "401": {
      "description": "Non authentifié"
     },
     "403": {
      "description": "Rôle insuffisant"
     },
     "404": {
      "description": "Introuvable",
      "content": {
       "application/json": {
        "schema": {
         "$ref": "#/components/schemas/Erreur"
        }
       }
      }
     }
    }
   }
  }
 },
 "components": {
  "securitySchemes": {
   "basicAuth": {
    "type": "http",
    "scheme": "basic"
   }
  },
  "schemas": {
   "Erreur": {
    "type": "object",
    "properties": {
     "erreur": {
      "type": "string"
     },
     "detail": {
      "type": "string"
     }
    }
   },
   "Accuse": {
    "type": "object",
    "properties": {
     "statut": {
      "type": "string",
      "enum": [
       "ACCEPTE",
       "EN_VALIDATION",
       "REJETE"
      ]
     },
     "session": {
      "type": "integer"
     },
     "id": {
      "type": "string"
     },
     "application": {
      "type": "string"
     },
     "trace": {
      "type": "string"
     }
    }
   },
   "Adresse": {
    "type": "object",
    "properties": {
     "ligne": {
      "type": "string"
     },
     "complement": {
      "type": "string"
     },
     "codePostal": {
      "type": "string"
     },
     "ville": {
      "type": "string"
     },
     "region": {
      "type": "string"
     },
     "pays": {
      "type": "string"
     },
     "marche": {
      "type": "string"
     },
     "libelle": {
      "type": "string"
     }
    }
   },
   "Patient": {
    "type": "object",
    "properties": {
     "id": {
      "type": "string"
     },
     "nom": {
      "type": "string"
     },
     "prenom": {
      "type": "string"
     },
     "dateNaissance": {
      "type": "string",
      "format": "date"
     },
     "sexe": {
      "type": "string",
      "enum": [
       "M",
       "F",
       "O",
       "U",
       "A",
       "N"
      ]
     },
     "adresse": {
      "$ref": "#/components/schemas/Adresse"
     },
     "nomVille": {
      "type": "string"
     }
    }
   },
   "Demande": {
    "type": "object",
    "properties": {
     "id": {
      "type": "string"
     },
     "patient": {
      "type": "string"
     },
     "prescripteur": {
      "type": "string"
     },
     "laboratoire": {
      "type": "string"
     },
     "date": {
      "type": "string",
      "format": "date-time"
     },
     "statut": {
      "type": "string"
     },
     "urgent": {
      "type": "boolean"
     },
     "examens": {
      "type": "array",
      "items": {
       "type": "string"
      }
     }
    }
   },
   "DemandeNouvelle": {
    "type": "object",
    "required": [
     "patient",
     "examens"
    ],
    "properties": {
     "patient": {
      "type": "string"
     },
     "prescripteur": {
      "type": "string"
     },
     "laboratoire": {
      "type": "string"
     },
     "urgent": {
      "type": "boolean"
     },
     "examens": {
      "type": "array",
      "items": {
       "type": "string"
      },
      "description": "Codes LOINC du catalogue Labo.Ref.Examen"
     }
    }
   },
   "Resultat": {
    "type": "object",
    "properties": {
     "id": {
      "type": "string"
     },
     "demande": {
      "type": "string"
     },
     "examen": {
      "type": "string"
     },
     "valeur": {
      "type": "number"
     },
     "unite": {
      "type": "string"
     },
     "normal": {
      "type": "boolean"
     },
     "critique": {
      "type": "boolean"
     },
     "date": {
      "type": "string",
      "format": "date-time"
     },
     "statut": {
      "type": "string"
     }
    }
   },
   "ResultatNouveau": {
    "type": "object",
    "required": [
     "demande",
     "examen",
     "valeur"
    ],
    "properties": {
     "demande": {
      "type": "string"
     },
     "examen": {
      "type": "string"
     },
     "valeur": {
      "type": "number"
     },
     "unite": {
      "type": "string"
     },
     "origine": {
      "type": "string",
      "enum": [
       "AUTOMATE",
       "SOUS_TRAITANT",
       "MANUEL"
      ]
     },
     "automate": {
      "type": "string"
     }
    }
   },
   "Validation": {
    "type": "object",
    "properties": {
     "id": {
      "type": "string"
     },
     "resume": {
      "type": "string"
     },
     "detail": {
      "type": "string"
     },
     "role": {
      "type": "string"
     },
     "priorite": {
      "type": "integer"
     },
     "terminee": {
      "type": "boolean"
     },
     "decision": {
      "type": "string"
     },
     "valideur": {
      "type": "string"
     },
     "session": {
      "type": "integer"
     },
     "creee": {
      "type": "string",
      "format": "date-time"
     }
    }
   },
   "Decision": {
    "type": "object",
    "required": [
     "action"
    ],
    "properties": {
     "action": {
      "type": "string",
      "enum": [
       "Valider",
       "Refaire",
       "Rejeter"
      ]
     },
     "commentaire": {
      "type": "string"
     }
    }
   },
   "Echantillon": {
    "type": "object",
    "properties": {
     "id": {
      "type": "string"
     },
     "demande": {
      "type": "string"
     },
     "nature": {
      "type": "string"
     },
     "statut": {
      "type": "string"
     },
     "recuLe": {
      "type": "string",
      "format": "date-time"
     },
     "germes": {
      "type": "array",
      "items": {
       "type": "string"
      }
     }
    }
   },
   "EchantillonNouveau": {
    "type": "object",
    "required": [
     "demande",
     "nature"
    ],
    "properties": {
     "demande": {
      "type": "string"
     },
     "nature": {
      "type": "string"
     }
    }
   },
   "Dossier": {
    "type": "object",
    "properties": {
     "id": {
      "type": "string"
     },
     "patient": {
      "type": "string"
     },
     "organe": {
      "type": "string"
     },
     "statut": {
      "type": "string"
     },
     "date": {
      "type": "string",
      "format": "date-time"
     }
    }
   },
   "DossierNouveau": {
    "type": "object",
    "required": [
     "patient",
     "organe"
    ],
    "properties": {
     "patient": {
      "type": "string"
     },
     "organe": {
      "type": "string"
     },
     "blocs": {
      "type": "integer"
     }
    }
   },
   "Analyse": {
    "type": "object",
    "properties": {
     "id": {
      "type": "string"
     },
     "patient": {
      "type": "string"
     },
     "gene": {
      "type": "string"
     },
     "type": {
      "type": "string"
     },
     "statut": {
      "type": "string"
     }
    }
   },
   "AnalyseNouvelle": {
    "type": "object",
    "required": [
     "patient",
     "gene"
    ],
    "properties": {
     "patient": {
      "type": "string"
     },
     "gene": {
      "type": "string"
     },
     "type": {
      "type": "string"
     }
    }
   },
   "EchantillonBio": {
    "type": "object",
    "properties": {
     "id": {
      "type": "string"
     },
     "patient": {
      "type": "string"
     },
     "nature": {
      "type": "string"
     },
     "site": {
      "type": "string"
     },
     "congelateur": {
      "type": "string"
     },
     "statut": {
      "type": "string"
     }
    }
   },
   "MouvementBiobanque": {
    "type": "object",
    "required": [
     "patient",
     "type"
    ],
    "properties": {
     "patient": {
      "type": "string"
     },
     "type": {
      "type": "string",
      "enum": [
       "ENTREE",
       "SORTIE"
      ]
     },
     "nature": {
      "type": "string"
     },
     "echantillon": {
      "type": "string"
     }
    }
   },
   "TraceMessage": {
    "type": "object",
    "properties": {
     "id": {
      "type": "integer"
     },
     "session": {
      "type": "integer"
     },
     "source": {
      "type": "string"
     },
     "cible": {
      "type": "string"
     },
     "classe": {
      "type": "string"
     },
     "statut": {
      "type": "string"
     },
     "date": {
      "type": "string",
      "format": "date-time"
     },
     "resume": {
      "type": "string"
     }
    }
   },
   "Simulation": {
    "type": "object",
    "properties": {
     "actif": {
      "type": "boolean"
     },
     "charge": {
      "type": "number"
     },
     "applications": {
      "type": "object",
      "properties": {
       "sil": {
        "type": "integer"
       },
       "micro": {
        "type": "integer"
       },
       "anapath": {
        "type": "integer"
       },
       "genet": {
        "type": "integer"
       },
       "banque": {
        "type": "integer"
       }
      }
     }
    }
   },
   "SimulationCommande": {
    "type": "object",
    "properties": {
     "actif": {
      "type": "boolean"
     },
     "charge": {
      "type": "number"
     }
    }
   }
  }
 }
}
}

ClassMethod Racine() As %Status
{
	Set tObj={"api":"LABO — SIL (biologie générale)","version":"1.0.0","documentation":"/labo-sil/api/openapi","ressources":["supervision","demandes","resultats","validations","simulation","flux/messages-recents"]}
	Quit ..Reponse(tObj)
}

ClassMethod OpenAPI() As %Status
{
	Set tXData=##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME()_"||Spec")
	Set %response.ContentType="application/json"
	Do tXData.Data.OutputToDevice()
	Quit $$$OK
}

// ---------------------------------------------------------------- utilitaires

ClassMethod Param(pNom As %String, pDefaut As %String = "") As %String [ Private ]
{
	Quit $GET(%request.Data(pNom,1),pDefaut)
}

ClassMethod Limite() As %Integer [ Private ]
{
	Set tL=+..Param("limite",50) If tL<1 Set tL=50 If tL>500 Set tL=500
	Quit tL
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

/// Résultat d'une requête SQL en tableau JSON (colonnes nommées par leurs alias).
ClassMethod Lignes(pSQL As %String, pArgs...) As %DynamicArray [ Private ]
{
	Set tArr=[]
	Set tRS=##class(%SQL.Statement).%ExecDirect(,pSQL,pArgs...)
	If tRS.%SQLCODE<0 Throw ##class(%Exception.General).%New("SQL",tRS.%SQLCODE,,tRS.%Message)
	Set tMeta=tRS.%GetMetadata(),tN=tMeta.columns.Count()
	While tRS.%Next() {
		Set tO={}
		For i=1:1:tN Do tO.%Set(tMeta.columns.GetAt(i).colName,tRS.%GetData(i))
		Do tArr.%Push(tO)
	}
	Quit tArr
}

ClassMethod CorpsJSON() As %DynamicObject [ Private ]
{
	Try { Set tBody={}.%FromJSON(%request.Content) } Catch { Set tBody="" }
	Quit tBody
}

/// Appelle le service d'entrée de la production en synchrone depuis le process de la requête (hôte pyprod : nettoyage explicite, voir Pharma.API.REST:AppelerFlux).
ClassMethod AppelerFlux(pDemande As %DynamicObject) As %Status [ Private ]
{
	Set tSC=##class(Ens.Director).CreateBusinessService("LaboSilFlux.ApiBS",.tSvc)
	If $$$ISERR(tSC),$SYSTEM.Status.GetErrorText(tSC)["JobRegistryNotClean" {
		Kill $$$EnsJobStatus($$$SystemName,$JOB)
		Kill $$$EnsJobLocal("ConfigName")
		Set tSC=##class(Ens.Director).CreateBusinessService("LaboSilFlux.ApiBS",.tSvc)
	}
	If $$$ISERR(tSC) Quit tSC
	Set tSC=tSvc.ProcessInput(pDemande.%ToJSON(),.tOut)
	Do tSvc.OnTearDown()
	Kill tSvc
	Quit tSC
}

/// Soumet une écriture au flux et fabrique la réponse 202 : {statut, session, trace, ...résultat du flux}.
ClassMethod Soumettre(pDemande As %DynamicObject) As %Status [ Private ]
{
	Set tCorr=$SYSTEM.Util.CreateGUID()
	Do pDemande.%Set("correlation",tCorr)
	Set tSC=..AppelerFlux(pDemande)
	If $$$ISERR(tSC) Return ..Erreur("503 Service Unavailable","Flux indisponible : "_$SYSTEM.Status.GetErrorText(tSC))
	Set tRes=$GET(^Labo.SIL.Api("Resultat",tCorr)) Kill ^Labo.SIL.Api("Resultat",tCorr)
	If tRes="" Return ..Erreur(..#HTTP500INTERNALSERVERERROR,"Le flux n'a pas répondu")
	Set tObj={}.%FromJSON(tRes)
	If 'tObj.ok Return ..Erreur("422 Unprocessable Entity",tObj.erreur)
	Set tObj.statut=$SELECT(tObj.valide=0&&(tObj.%IsDefined("valide")):"EN_VALIDATION",1:"ACCEPTE")
	Set tObj.application="SIL"
	If tObj.session'="" Set tObj.trace="/csp/healthshare/labosil/EnsPortal.VisualTrace.zen?SESSIONID="_tObj.session
	Quit ..Reponse(tObj,"202 Accepted")
}

// ---------------------------------------------------------------- référentiels et patients

/// GET /referentiels/{type}?q=&limite= : examens, medecins, etablissements, laboratoires, marches, pays, regions, villes.
ClassMethod Referentiel(pType As %String) As %Status
{
	Set tL=..Limite(),tQ="%"_$ZCONVERT(..Param("q"),"U")_"%"
	Try {
		Set tSQL=$CASE(pType,
			"examens":"SELECT TOP "_tL_" Code AS code, Libelle AS libelle, Discipline AS discipline, Unite AS unite, ValeurMin AS valeurMin, ValeurMax AS valeurMax, Tube AS tube FROM Labo_Ref.Examen WHERE UPPER(Libelle) LIKE ? OR Code LIKE ? ORDER BY Libelle",
			"medecins":"SELECT TOP "_tL_" Identifiant AS id, Nom AS nom, Prenom AS prenom, Specialite AS specialite FROM Labo_Ref.Medecin WHERE UPPER(Nom) LIKE ? ORDER BY Nom",
			"etablissements":"SELECT TOP "_tL_" ID AS id, Nom AS nom, Adresse_Ville->Nom AS ville FROM Labo_Ref.Etablissement WHERE UPPER(Nom) LIKE ? ORDER BY Nom",
			"laboratoires":"SELECT TOP "_tL_" Code AS code, ID AS id FROM Labo_Ref.Laboratoire WHERE Code LIKE ? ORDER BY Code",
			"marches":"SELECT TOP "_tL_" ID AS id, Libelle AS libelle FROM Labo_Ref.Marche ORDER BY Libelle",
			"pays":"SELECT TOP "_tL_" ID AS id, Nom AS nom, Marche->Libelle AS marche FROM Labo_Ref.Pays WHERE UPPER(Nom) LIKE ? ORDER BY Nom",
			"regions":"SELECT TOP "_tL_" ID AS id, Nom AS nom, Pays->Nom AS pays FROM Labo_Ref.Region WHERE UPPER(Nom) LIKE ? ORDER BY Nom",
			"villes":"SELECT TOP "_tL_" ID AS id, Nom AS nom, Region->Nom AS region FROM Labo_Ref.Ville WHERE UPPER(Nom) LIKE ? ORDER BY Nom",
			:"")
		If tSQL="" Return ..Erreur(..#HTTP404NOTFOUND,"Référentiel inconnu : "_pType)
		Set tNb=$CASE(pType,"examens":2,"marches":0,:1)
		Set tArr=$CASE(tNb,0:..Lignes(tSQL),1:..Lignes(tSQL,tQ),:..Lignes(tSQL,tQ,tQ))
	} Catch ex {
		Return ..Erreur(..#HTTP500INTERNALSERVERERROR,ex.DisplayString())
	}
	Quit ..Reponse(tArr)
}

ClassMethod Patients() As %Status
{
	Set tQ="%"_$ZCONVERT(..Param("q"),"U")_"%"
	Try {
		Set tArr=..Lignes("SELECT TOP "_..Limite()_" ID AS id, IPP AS ipp, Nom AS nom, Prenom AS prenom, DateNaissance AS dateNaissance, Sexe AS sexe, NomVille AS ville FROM Labo_Ref.Patient WHERE UPPER(Nom) LIKE ? OR UPPER(Prenom) LIKE ? OR IPP LIKE ? ORDER BY Nom, Prenom",tQ,tQ,tQ)
	} Catch ex {
		Return ..Erreur(..#HTTP500INTERNALSERVERERROR,ex.DisplayString())
	}
	Quit ..Reponse(tArr)
}

ClassMethod Patient(pId As %String) As %Status
{
	Try {
		Set tArr=..Lignes("SELECT ID AS id, IPP AS ipp, Nom AS nom, Prenom AS prenom, DateNaissance AS dateNaissance, Sexe AS sexe, Adresse_Ligne AS ligne, Adresse_CodePostal AS codePostal, Adresse_Ville AS villeId, NomVille AS ville, Adresse_Ville->Region->Nom AS region, Adresse_Ville->Region->Pays->Nom AS pays, Adresse_Ville->Region->Pays->Marche->Libelle AS marche FROM Labo_Ref.Patient WHERE ID = ? OR IPP = ?",pId,pId)
	} Catch ex {
		Return ..Erreur(..#HTTP500INTERNALSERVERERROR,ex.DisplayString())
	}
	If 'tArr.%Size() Return ..Erreur(..#HTTP404NOTFOUND,"Patient inconnu")
	Quit ..Reponse(tArr.%Get(0))
}

// ---------------------------------------------------------------- demandes et résultats

ClassMethod Demandes() As %Status
{
	Set tWhere="1=1",tN=0
	If ..Param("patient")'="" Set tWhere=tWhere_" AND (d.Patient->IPP = ? OR d.Patient = ?)",tArgs($INCREMENT(tN))=..Param("patient"),tArgs($INCREMENT(tN))=+..Param("patient")
	If ..Param("statut")'="" Set tWhere=tWhere_" AND d.Statut = ?",tArgs($INCREMENT(tN))=$ZCONVERT(..Param("statut"),"U")
	If ..Param("urgence")="true" Set tWhere=tWhere_" AND d.Priorite IN ('URGENT','STAT')"
	Try {
		Set tSQL="SELECT TOP "_..Limite()_" d.ID AS id, d.Numero AS numero, d.Patient->IPP AS patient, d.Patient->Nom AS nomPatient, d.Patient->Prenom AS prenomPatient, d.Prescripteur->Nom AS prescripteur, d.Prescripteur->Prenom AS prenomPrescripteur, d.DateDemande AS ""date"", d.Statut AS statut, d.Priorite AS priorite, d.Origine AS origine, d.NbAnalyses AS nbAnalyses FROM Labo_SIL.Demande d WHERE "_tWhere_" ORDER BY d.ID DESC"
		Set tArgs=tN   // nombre d'arguments de la liste variadique tArgs...
		Set tArr=..Lignes(tSQL,tArgs...)
	} Catch ex {
		Return ..Erreur(..#HTTP500INTERNALSERVERERROR,ex.DisplayString())
	}
	Quit ..Reponse(tArr)
}

ClassMethod Demande(pId As %String) As %Status
{
	Try {
		Set tD=..Lignes("SELECT d.ID AS id, d.Numero AS numero, d.Patient->IPP AS patient, d.Patient->Nom AS nomPatient, d.Patient->Prenom AS prenomPatient, d.Prescripteur->Nom AS prescripteur, d.Prescripteur->Prenom AS prenomPrescripteur, d.DateDemande AS ""date"", d.Statut AS statut, d.Priorite AS priorite, d.Origine AS origine, d.NbAnalyses AS nbAnalyses, d.DateRendu AS dateRendu, d.DelaiRenduMinutes AS delaiMinutes FROM Labo_SIL.Demande d WHERE d.ID = ? OR d.Numero = ?",+pId,pId)
		If 'tD.%Size() Return ..Erreur(..#HTTP404NOTFOUND,"Demande inconnue")
		Set tObj=tD.%Get(0)
		Set tObj.resultats=..Lignes("SELECT r.ID AS id, r.Examen->Code AS code, r.Examen->Libelle AS examen, r.Valeur AS valeur, r.Examen->Unite AS unite, r.Interpretation AS interpretation, r.Valide AS valide FROM Labo_SIL.Resultat r WHERE r.Demande = ?",tObj.id)
		Set tObj.echantillons=..Lignes("SELECT ID AS id, Barcode AS barcode, Tube AS tube, DatePrelevement AS prelevement, DateReception AS reception FROM Labo_SIL.Echantillon WHERE Demande = ?",tObj.id)
		Set tObj.examensAttendus=[]
		Set tX=""
		For { Set tX=$ORDER(^Labo.SIL.Attente(tObj.id,tX)) Quit:tX=""  Do tObj.examensAttendus.%Push(##class(Labo.Ref.Examen).%OpenId(tX).Code) }
		If $DATA(^Labo.SIL.Trace(tObj.id)) Set tObj.session=$LIST(^Labo.SIL.Trace(tObj.id),1)
	} Catch ex {
		Return ..Erreur(..#HTTP500INTERNALSERVERERROR,ex.DisplayString())
	}
	Quit ..Reponse(tObj)
}

/// POST /demandes {"patient":"IPP","prescripteur":"identifiant","examens":["code",...],"origine":"..","priorite":".."}
ClassMethod NouvelleDemande() As %Status
{
	Set tB=..CorpsJSON()
	If tB="" Return ..Erreur(..#HTTP400BADREQUEST,"Corps JSON invalide")
	If tB.patient=""||(tB.prescripteur="")||('$ISOBJECT(tB.examens))||('tB.examens.%Size()) Return ..Erreur(..#HTTP400BADREQUEST,"patient, prescripteur et examens sont obligatoires")
	Set tD={"action":"demande","patient":(tB.patient),"prescripteur":(tB.prescripteur),"examens":(tB.examens),"origine":(tB.origine),"priorite":(tB.priorite)}
	Quit ..Soumettre(tD)
}

ClassMethod Resultats() As %Status
{
	Set tWhere="1=1",tN=0
	If ..Param("demande")'="" Set tWhere=tWhere_" AND (r.Demande = ? OR r.Demande->Numero = ?)",tArgs($INCREMENT(tN))=+..Param("demande"),tArgs($INCREMENT(tN))=..Param("demande")
	If ..Param("critique")="true" Set tWhere=tWhere_" AND r.Interpretation IN ('CB','CH')"
	Try {
		Set tSQL="SELECT TOP "_..Limite()_" r.ID AS id, r.Demande->Numero AS demande, r.Examen->Code AS examen, r.Examen->Libelle AS libelle, r.Valeur AS valeur, r.Examen->Unite AS unite, r.Interpretation AS interpretation, r.Valide AS valide, r.DateResultat AS ""date"" FROM Labo_SIL.Resultat r WHERE "_tWhere_" ORDER BY r.ID DESC"
		Set tArr=..Lignes(tSQL,tArgs...)
	} Catch ex {
		Return ..Erreur(..#HTTP500INTERNALSERVERERROR,ex.DisplayString())
	}
	Quit ..Reponse(tArr)
}

/// POST /resultats {"demande":"D00000001","examen":"code","valeur":n,"unite":"..","origine":"AUTOMATE|SOUS_TRAITANT|MANUEL","automate":"code"}
ClassMethod NouveauResultat() As %Status
{
	Set tB=..CorpsJSON()
	If tB="" Return ..Erreur(..#HTTP400BADREQUEST,"Corps JSON invalide")
	If tB.demande=""||(tB.examen="")||(tB.valeur="") Return ..Erreur(..#HTTP400BADREQUEST,"demande, examen et valeur sont obligatoires")
	Quit ..Soumettre({"action":"resultat","numero":(tB.demande),"examen":(tB.examen),"valeur":(tB.valeur),"unite":(tB.unite),"origine":(tB.origine),"automate":(tB.automate)})
}

/// POST /flux/messages {"message":"MSH|...\rPID|..."} : message HL7 v2 brut (ORM^O01 ou ORU^R01) soumis au flux.
ClassMethod MessageHL7() As %Status
{
	Set tB=..CorpsJSON()
	If tB=""||(tB.message="") Return ..Erreur(..#HTTP400BADREQUEST,"Corps {""message"": ""MSH|...""} attendu")
	Quit ..Soumettre({"action":"hl7","message":(tB.message)})
}

// ---------------------------------------------------------------- validation biologique (workflow)

Parameter COLONNES = "t.ID, t.""%Subject"" AS Resume, t.""%Message"" AS Detail, t.""%Actions"" AS Actions, t.""%Action"" AS Decision, t.""%UserName"" AS Valideur, t.""%Priority"" AS Priorite, t.""%RoleName"" AS RoleWf, t.TaskStatus_IsComplete AS Terminee, t.TaskStatus_AssignedTo AS Assignee, t.TaskStatus_SessionId AS Session, t.TaskStatus_TimeCreated AS Creee";

/// GET /validations?terminee=true|false : tâches du biologiste authentifié (membre du rôle de workflow).
ClassMethod Validations() As %Status
{
	Set tTerm=(..Param("terminee")="true")
	Set tFiltre=$SELECT(tTerm:"t.TaskStatus_IsComplete = 1",1:"(t.TaskStatus_IsComplete = 0 OR t.TaskStatus_IsComplete IS NULL) AND (t.TaskStatus_AssignedTo IS NULL OR t.TaskStatus_AssignedTo = '' OR t.TaskStatus_AssignedTo = ?)")
	Set tSQL="SELECT TOP "_..Limite()_" "_..#COLONNES_" FROM EnsLib_Workflow.TaskResponse t WHERE t.""%RoleName"" IN ("_..#ROLES_") AND t.""%RoleName"" IN (SELECT RoleName FROM EnsLib_Workflow.RoleMembership WHERE UserName = ?) AND "_tFiltre_" ORDER BY t.ID "_$SELECT(tTerm:"DESC",1:"")
	Set tArr=[]
	If tTerm { Set tRS=##class(%SQL.Statement).%ExecDirect(,tSQL,$USERNAME) } Else { Set tRS=##class(%SQL.Statement).%ExecDirect(,tSQL,$USERNAME,$USERNAME) }
	If tRS.%SQLCODE<0 Return ..Erreur(..#HTTP500INTERNALSERVERERROR,tRS.%Message)
	While tRS.%Next() { Do tArr.%Push(..TacheJSON(tRS)) }
	Quit ..Reponse(tArr)
}

ClassMethod Validation(pId As %Integer) As %Status
{
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT "_..#COLONNES_" FROM EnsLib_Workflow.TaskResponse t WHERE t.ID = ? AND t.""%RoleName"" IN ("_..#ROLES_")",pId)
	If 'tRS.%Next() Return ..Erreur(..#HTTP404NOTFOUND,"Tâche inconnue")
	Quit ..Reponse(..TacheJSON(tRS))
}

ClassMethod TacheJSON(pRS As %SQL.StatementResult) As %DynamicObject [ Private ]
{
	Set tEtat=$SELECT(pRS.%Get("Terminee"):"Terminée",pRS.%Get("Assignee")'="":"Assignée",1:"Non assignée")
	Set tObj={"id":(pRS.%Get("ID")),"resume":(pRS.%Get("Resume")),"role":(pRS.%Get("RoleWf")),"etat":(tEtat),"valideur":(pRS.%Get("Valideur")),"decision":(pRS.%Get("Decision")),"priorite":(pRS.%Get("Priorite")),"creee":(pRS.%Get("Creee"))}
	Do tObj.%Set("terminee",pRS.%Get("Terminee")=1,"boolean")
	Set tObj.actions=[]
	For i=1:1:$LENGTH(pRS.%Get("Actions"),",") { If $PIECE(pRS.%Get("Actions"),",",i)'="" Do tObj.actions.%Push($PIECE(pRS.%Get("Actions"),",",i)) }
	Try { Set tObj.resultat={}.%FromJSON(pRS.%Get("Detail")) } Catch { Set tObj.resultat={"texte":(pRS.%Get("Detail"))} }
	Set tSession=pRS.%Get("Session")
	If tSession'="" Set tObj.session=tSession,tObj.trace="/csp/healthshare/labosil/EnsPortal.VisualTrace.zen?SESSIONID="_tSession
	Quit tObj
}

/// POST /validations/{id} {"action":"Valider"|"Refaire"|"Rejeter","commentaire":".."} : décision ; ValidationBP reprend et ResultatStoreBO l'enregistre dans la même session.
ClassMethod Decider(pId As %Integer) As %Status
{
	Set tB=..CorpsJSON()
	If tB="" Return ..Erreur(..#HTTP400BADREQUEST,"Corps JSON invalide")
	Set tAction=tB.action
	If (tAction'="Valider")&&(tAction'="Refaire")&&(tAction'="Rejeter") Return ..Erreur(..#HTTP400BADREQUEST,"action : Valider, Refaire ou Rejeter")
	Set tTask=##class(EnsLib.Workflow.TaskResponse).%OpenId(pId)
	If '$ISOBJECT(tTask)||(..#ROLES'[("'"_tTask.%RoleName_"'")) Return ..Erreur(..#HTTP404NOTFOUND,"Tâche inconnue")
	If tTask.%TaskStatus.IsComplete Return ..Erreur("409 Conflict","Tâche déjà traitée")
	Set tUser=$USERNAME
	Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM EnsLib_Workflow.RoleMembership WHERE RoleName = ? AND UserName = ?",tTask.%RoleName,tUser)
	Do tRS.%Next()
	If 'tRS.%GetData(1) Return ..Erreur(..#HTTP403FORBIDDEN,"L'utilisateur "_tUser_" n'est pas valideur du rôle "_tTask.%RoleName)
	If tTask.%TaskStatus.AssignedTo'="",tTask.%TaskStatus.AssignedTo'=tUser Return ..Erreur("409 Conflict","Tâche déjà acceptée par "_tTask.%TaskStatus.AssignedTo)
	If tTask.%TaskStatus.AssignedTo="" {
		Set tSC=##class(EnsLib.Workflow.Engine).AssignTask(tTask,tUser)
		If $$$ISERR(tSC) Return ..Erreur(..#HTTP500INTERNALSERVERERROR,$SYSTEM.Status.GetErrorText(tSC))
		Set tTask=##class(EnsLib.Workflow.TaskResponse).%OpenId(pId)
	}
	If tB.commentaire'="" Do tTask.%FormValues.SetAt(tB.commentaire,"commentaire")
	Set tSC=##class(EnsLib.Workflow.Engine).CompleteTask(tTask,tAction)
	If $$$ISERR(tSC) Return ..Erreur(..#HTTP500INTERNALSERVERERROR,$SYSTEM.Status.GetErrorText(tSC))
	Quit ..Reponse({"statut":"ACCEPTE","id":(pId),"decision":(tAction),"valideur":(tUser),"application":"SIL"},"202 Accepted")
}

// ---------------------------------------------------------------- flux, simulation, supervision

/// GET /flux/trace/{session} : messages de la session (équivalent du Visual Trace).
ClassMethod Trace(pSession As %Integer) As %Status
{
	Try {
		Set tArr=..Lignes("SELECT ID AS id, SessionId AS session, SourceConfigName AS source, TargetConfigName AS cible, MessageBodyClassName AS classe, Status AS statut, TimeCreated AS ""date"", Description AS resume FROM Ens.MessageHeader WHERE SessionId = ? ORDER BY ID",pSession)
	} Catch ex {
		Return ..Erreur(..#HTTP500INTERNALSERVERERROR,ex.DisplayString())
	}
	Quit ..Reponse(tArr)
}

/// GET /flux/messages-recents?origine=SIMULATION|API|HL7 : derniers messages entrants de la production.
ClassMethod MessagesRecents() As %Status
{
	Try {
		Set tArr=..Lignes("SELECT TOP "_..Limite()_" ID AS id, SessionId AS session, SourceConfigName AS source, TargetConfigName AS cible, MessageBodyClassName AS classe, Status AS statut, TimeCreated AS ""date"", Description AS resume FROM Ens.MessageHeader WHERE MessageBodyClassName LIKE 'LaboSilFlux.%' AND Type = 1 ORDER BY ID DESC")
	} Catch ex {
		Return ..Erreur(..#HTTP500INTERNALSERVERERROR,ex.DisplayString())
	}
	Quit ..Reponse(tArr)
}

ClassMethod Simulation() As %Status
{
	Quit ..Reponse(##class(Labo.Common.Sim).Etat())
}

/// POST /simulation {"actif":true|false,"charge":n}
ClassMethod PiloterSimulation() As %Status
{
	Set tB=..CorpsJSON()
	If tB="" Return ..Erreur(..#HTTP400BADREQUEST,"Corps JSON invalide")
	If tB.%IsDefined("actif") { If tB.actif { Do ##class(Labo.Common.Sim).Demarrer() } Else { Do ##class(Labo.Common.Sim).Arreter() } }
	If tB.%IsDefined("charge") Set ^Labo.Sim("Charge")=+tB.charge
	Quit ..Reponse(##class(Labo.Common.Sim).Etat())
}

/// GET /supervision : état de la production et volumes.
ClassMethod Supervision() As %Status
{
	Do ##class(Ens.Director).GetProductionStatus(.tProd,.tEtat)
	Set tLib=$CASE(tEtat,1:"En cours",2:"Arrêtée",3:"Suspendue",4:"À corriger",:"Inconnu")
	Set tObj={"production":(tProd),"etat":(tLib),"simulation":(##class(Labo.Common.Sim).Etat())}
	Try {
		Set tObj.demandes=..Lignes("SELECT Statut AS statut, COUNT(*) AS n FROM Labo_SIL.Demande GROUP BY Statut")
		Set tObj.messages24h=..Lignes("SELECT TargetConfigName AS element, COUNT(*) AS n FROM Ens.MessageHeader WHERE TimeCreated > DATEADD('hh',-24,GETUTCDATE()) AND MessageBodyClassName LIKE 'LaboSilFlux.%' GROUP BY TargetConfigName")
	} Catch ex { Set tObj.erreur=ex.DisplayString() }
	Quit ..Reponse(tObj)
}

}
