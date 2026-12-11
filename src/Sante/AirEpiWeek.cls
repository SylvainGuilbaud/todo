/// Croisement qualité de l'air × épidémiologie : une ligne par département, semaine et pathologie (tous âges).
/// Les mesures de santé viennent de <class>Epi.WeeklyActivity</class>, celles de l'air de <class>Air.AtmoDaily</class> (indice ATMO) et de
/// <class>Air.DailyMeasure</class> (stations de fond), agrégées à la semaine. Table dérivée : ne pas l'alimenter à la main,
/// <class>Sante.Cross</class>:<method>RefreshWeeks</method> la reconstruit après chaque flux (production) ou chargement massif.
/// <example>SELECT Department->Name, WeekStart, Pathology->Name, ErRate, AtmoIndexAvg, PM10Avg FROM Sante.AirEpiWeek</example>
Class Sante.AirEpiWeek Extends %Persistent
{

/// Suivi des modifications pour la synchronisation incrémentale du cube SanteAirEpi (<code>%SynchronizeCube</code>).
Parameter DSTIME = "AUTO";

Property Department As Meteo.Department [ Required ];

Property WeekStart As %Date [ Required ];

Property IsoWeek As %String(MAXLEN = 8);

Property Pathology As Epi.Pathology [ Required ];

/// Santé (tous âges) : passages aux urgences et hospitalisations pour 100 000 passages, actes SOS Médecins pour 100 000 actes.
Property ErRate As %Numeric(SCALE = 2);

Property AdmissionRate As %Numeric(SCALE = 2);

Property SosRate As %Numeric(SCALE = 2);

/// Air : indice ATMO du département (moyenne des jours de la semaine ; 1 bon ... 6 extrêmement mauvais), maximum, part des communes dégradées (%).
Property AtmoIndexAvg As %Numeric(SCALE = 2);

Property AtmoIndexMax As %Integer;

Property AtmoDegradedPct As %Numeric(SCALE = 1);

/// Nombre de jours de la semaine pour lesquels l'indice ATMO du département est connu (0 à 7).
Property AtmoDays As %Integer;

/// Air : concentrations moyennes de la semaine (µg/m3) sur les stations de fond du département.
Property NO2Avg As %Numeric(SCALE = 2);

Property O3Avg As %Numeric(SCALE = 2);

Property PM10Avg As %Numeric(SCALE = 2);

Property PM25Avg As %Numeric(SCALE = 2);

Property SO2Avg As %Numeric(SCALE = 2);

Index UKAirEpiWeek On (Department, WeekStart, Pathology) [ Unique ];

Index WeekStartIdx On WeekStart [ Type = bitmap ];

Index DepartmentIdx On Department [ Type = bitmap ];

Index PathologyIdx On Pathology [ Type = bitmap ];

Index ExtentIdx [ Extent, Type = bitmap ];

ForeignKey FKAirEpiWeekDepartment(Department) References Meteo.Department();

ForeignKey FKAirEpiWeekPathology(Pathology) References Epi.Pathology();

}
