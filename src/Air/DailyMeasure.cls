/// Faits : concentration journalière d'un polluant à une station (agrégat des moyennes horaires validées Geod'air).
/// <example>SELECT Station->Department->Name, Pollutant->PollutantCode, MeasureDate, AvgValue FROM Air.DailyMeasure</example>
Class Air.DailyMeasure Extends %Persistent
{

Property Station As Air.Station [ Required ];

Property Pollutant As Air.Pollutant [ Required ];

Property MeasureDate As %Date [ Required ];

/// Lundi de la semaine de <property>MeasureDate</property> : même grain que les données épidémiologiques hebdomadaires.
Property WeekStart As %Date [ Required ];

/// Moyenne des moyennes horaires valides de la journée (unité du polluant).
Property AvgValue As %Numeric(SCALE = 2);

/// Maximum horaire de la journée.
Property MaxValue As %Numeric(SCALE = 2);

/// Nombre d'heures valides (0 à 24) : mesure la complétude de la journée.
Property HoursCount As %Integer;

Property Created As %TimeStamp [ InitialExpression = {$ZDATETIME($NOW(),3,1,3)} ];

Index UKDailyMeasure On (Station, Pollutant, MeasureDate) [ Unique ];

Index MeasureDateIdx On MeasureDate [ Type = bitmap ];

Index WeekStartIdx On WeekStart [ Type = bitmap ];

Index PollutantIdx On Pollutant [ Type = bitmap ];

Index StationIdx On Station [ Type = bitmap ];

/// Index bitmap d'étendue : accélère <code>COUNT(*)</code>.
Index ExtentIdx [ Extent, Type = bitmap ];

ForeignKey FKDailyMeasureStation(Station) References Air.Station();

ForeignKey FKDailyMeasurePollutant(Pollutant) References Air.Pollutant();

}
