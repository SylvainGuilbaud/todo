/// Référentiel : pathologies suivies par la surveillance syndromique SurSaUD (Santé publique France) : passages aux urgences (OSCOUR)
/// et actes SOS Médecins. Un jeu de données Odissé par pathologie.
Class Epi.Pathology Extends %Persistent
{

/// Code court (ex. <code>ASTHME</code>, <code>BRONCHIOLITE</code>) ; c'est l'identifiant.
Property PathologyCode As %String(MAXLEN = 20) [ Required ];

Property Name As %String(MAXLEN = 100) [ Required ];

/// Jeu de données Odissé (odisse.santepubliquefrance.fr) de l'échelle départementale.
Property DatasetId As %String(MAXLEN = 150);

/// Pathologie à composante respiratoire (celles qu'on rapproche de la qualité de l'air).
Property Respiratory As %Boolean [ InitialExpression = 0 ];

Property Source As Meteo.DataSource;

Index PKPathology On PathologyCode [ IdKey, PrimaryKey, Unique ];

ForeignKey FKPathologySource(Source) References Meteo.DataSource();

}
