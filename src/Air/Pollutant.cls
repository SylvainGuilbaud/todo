/// Référentiel : polluants atmosphériques réglementés mesurés par les stations Geod'air (NO2, O3, PM10, PM2.5, SO2, CO...).
/// Créé à la volée par le flux Geod'air quand un nouveau polluant apparaît dans un fichier.
Class Air.Pollutant Extends %Persistent
{

/// Code tel que publié par Geod'air (ex. <code>PM2.5</code>, <code>NOX as NO2</code>) ; c'est l'identifiant.
Property PollutantCode As %String(MAXLEN = 30) [ Required ];

Property Name As %String(MAXLEN = 100);

/// Unité des concentrations (<code>µg/m3</code>, <code>mg/m3</code> pour le CO).
Property Unit As %String(MAXLEN = 20);

Index PKPollutant On PollutantCode [ IdKey, PrimaryKey, Unique ];

}
