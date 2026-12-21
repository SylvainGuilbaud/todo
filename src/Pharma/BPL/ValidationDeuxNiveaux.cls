/// Processus BPL (éditable dans le Business Process Designer du Management Portal : Interoperability > Build > Business Processes) : validation à deux niveaux d'une commande sensible.
/// Il montre qu'un processus long et structuré (tâches humaines, décisions, enregistrement) se dessine aussi graphiquement, à côté du processus pyprod
/// <class>PharmaFlux.ValidationBP</class> qui fait la validation à un niveau.
///
///   1. tâche de workflow au rôle « Validation commandes » (pharmacien responsable), asynchrone puis attente de la décision ;
///   2. si refus : fin, commande non enregistrée ;
///   3. si la commande dépasse 10 000 € HT : seconde tâche au rôle « Direction commerciale », puis attente de sa décision ;
///   4. si tous les accords sont obtenus : appel synchrone de PharmaFlux.CommandeBP (processus pyprod), qui enregistre la commande dans la même session de trace.
///
/// Les deux rôles et leurs utilisateurs sont créés par <method>Pharma.Setup:Workflow</method> ; les deux opérations de workflow sont dans la production PharmaFlux.PharmaProduction.
Class Pharma.BPL.ValidationDeuxNiveaux Extends Ens.BusinessProcessBPL [ ClassType = persistent, ProcedureBlock ]
{

/// BPL Definition
XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='Pharma.BPL.Demande' response='Pharma.BPL.Reponse' height='2200' width='2000' >
<context>
<property name='Decision1' type='%String' />
<property name='Valideur1' type='%String' />
<property name='Decision2' type='%String' />
<property name='Valideur2' type='%String' />
<property name='AccordDirection' type='%Boolean' initialexpression='0' />
<property name='Commande' type='%Integer' initialexpression='0' />
<property name='Resultat' type='%String' initialexpression='"Refusée"' />
</context>
<sequence xend='200' yend='1900' >
<trace name='Réception' value='"Validation à deux niveaux : "_request.Resume' >
<annotation>Trace d'entrée, visible dans la trace visuelle de la session.</annotation>
</trace>
<call name='Niveau 1 - Pharmacien responsable' target='Validation commandes' async='1' xpos='200' ypos='250' >
<annotation>Première tâche de workflow : la liste de travail du rôle « Validation commandes ». Le pharmacien responsable accepte la tâche puis choisit Valider ou Refuser.</annotation>
<request type='EnsLib.Workflow.TaskRequest' >
<assign property='callrequest.%Actions' value='"Valider,Refuser"' action='set' />
<assign property='callrequest.%Subject' value='request.Resume_" - niveau 1"' action='set' />
<assign property='callrequest.%Message' value='request.Detail' action='set' />
<assign property='callrequest.%Priority' value='1' action='set' />
</request>
<response type='EnsLib.Workflow.TaskResponse' >
<assign property='context.Decision1' value='callresponse.%Action' action='set' />
<assign property='context.Valideur1' value='callresponse.%UserName' action='set' />
</response>
</call>
<sync name='Attente niveau 1' calls='Niveau 1 - Pharmacien responsable' type='all' xpos='200' ypos='350' />
<if name='Niveau 1 validé ?' condition='context.Decision1="Valider"' xpos='200' ypos='450' xend='200' yend='1700' >
<true>
<if name='Direction requise ?' condition='request.Montant&gt;10000' xpos='200' ypos='600' xend='200' yend='1150' >
<annotation>Au-delà du seuil, la direction commerciale doit aussi valider.</annotation>
<true>
<call name='Niveau 2 - Direction commerciale' target='Direction commerciale' async='1' xpos='335' ypos='750' >
<annotation>Seconde tâche de workflow, adressée au rôle « Direction commerciale ».</annotation>
<request type='EnsLib.Workflow.TaskRequest' >
<assign property='callrequest.%Actions' value='"Valider,Refuser"' action='set' />
<assign property='callrequest.%Subject' value='request.Resume_" - niveau 2 (direction)"' action='set' />
<assign property='callrequest.%Message' value='request.Detail' action='set' />
<assign property='callrequest.%Priority' value='1' action='set' />
</request>
<response type='EnsLib.Workflow.TaskResponse' >
<assign property='context.Decision2' value='callresponse.%Action' action='set' />
<assign property='context.Valideur2' value='callresponse.%UserName' action='set' />
</response>
</call>
<sync name='Attente niveau 2' calls='Niveau 2 - Direction commerciale' type='all' xpos='335' ypos='850' />
<if name='Niveau 2 validé ?' condition='context.Decision2="Valider"' xpos='335' ypos='950' xend='335' yend='1100' >
<true>
<assign name='Accord direction' property='context.AccordDirection' value='1' action='set' xpos='470' ypos='1100' />
</true>
<false>
<assign name='Refus direction' property='context.Resultat' value='"Refusée par la direction commerciale"' action='set' xpos='605' ypos='1100' />
</false>
</if>
</true>
<false>
<assign name='Sous le seuil' property='context.AccordDirection' value='1' action='set' xpos='200' ypos='750' >
<annotation>Montant sous le seuil : l'accord du pharmacien responsable suffit.</annotation>
</assign>
</false>
</if>
<if name='Tous les accords ?' condition='context.AccordDirection=1' xpos='200' ypos='1250' xend='200' yend='1600' >
<true>
<call name='Enregistrement de la commande' target='PharmaFlux.CommandeBP' async='0' xpos='335' ypos='1400' >
<annotation>Appel du processus pyprod CommandeBP : la commande est écrite dans Pharma.Commande et le cube PharmaVentes est mis à jour.</annotation>
<request type='PharmaFlux.CommandeMsg' >
<assign property='callrequest.pharmacie' value='request.Pharmacie' action='set' />
<assign property='callrequest.canal' value='request.Canal' action='set' />
<assign property='callrequest.panier' value='request.PanierJSON' action='set' />
</request>
<response type='PharmaFlux.CommandeResult' >
<assign property='context.Commande' value='callresponse.commande' action='set' />
</response>
</call>
<assign name='Validée' property='context.Resultat' value='"Validée et enregistrée"' action='set' xpos='335' ypos='1500' />
</true>
</if>
</true>
<false>
<assign name='Refus pharmacien' property='context.Resultat' value='"Refusée par le pharmacien responsable"' action='set' xpos='605' ypos='600' />
</false>
</if>
<assign name='Réponse' property='response.Decision' value='context.Resultat' action='set' xpos='200' ypos='1800' />
<assign name='Commande enregistrée' property='response.Commande' value='context.Commande' action='set' xpos='200' ypos='1900' />
<assign name='Valideur niveau 1' property='response.Valideur1' value='context.Valideur1' action='set' xpos='200' ypos='2000' />
<assign name='Valideur niveau 2' property='response.Valideur2' value='context.Valideur2' action='set' xpos='200' ypos='2100' />
</sequence>
</process>
}

Storage Default
{
<Type>%Storage.Persistent</Type>
}

}
