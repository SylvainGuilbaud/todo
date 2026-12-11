/// Faits : indice ATMO quotidien d'un département, agrégé à partir de l'indice de chaque commune (Atmo France).
/// Échelle : 1 bon, 2 moyen, 3 dégradé, 4 mauvais, 5 très mauvais, 6 extrêmement mauvais. Les sous-indices (NO2, O3, PM10, PM2.5, SO2)
/// sont des moyennes sur les communes du département ; la couverture (<property>CommuneCount</property>) dépend des AASQA.
/// <example>SELECT Department->Name, AtmoDate, IndexAvg, DegradedPct FROM Air.AtmoDaily</example>
Class Air.AtmoDaily Extends %Persistent
{

Property Department As Meteo.Department [ Required ];

Property AtmoDate As %Date [ Required ];

/// Lundi de la semaine de <property>AtmoDate</property> (grain des données épidémiologiques).
Property WeekStart As %Date [ Required ];

/// Nombre de communes ayant un indice ce jour-là.
Property CommuneCount As %Integer;

Property IndexAvg As %Numeric(SCALE = 2);

Property IndexMax As %Integer;

/// Communes dont l'indice est au moins « dégradé » (3), et leur part en %.
Property DegradedCommunes As %Integer;

Property DegradedPct As %Numeric(SCALE = 1);

Property NO2Index As %Numeric(SCALE = 2);

Property O3Index As %Numeric(SCALE = 2);

Property PM10Index As %Numeric(SCALE = 2);

Property PM25Index As %Numeric(SCALE = 2);

Property SO2Index As %Numeric(SCALE = 2);

Property Created As %TimeStamp [ InitialExpression = {$ZDATETIME($NOW(),3,1,3)} ];

Index UKAtmoDaily On (Department, AtmoDate) [ Unique ];

Index AtmoDateIdx On AtmoDate [ Type = bitmap ];

Index WeekStartIdx On WeekStart [ Type = bitmap ];

Index DepartmentIdx On Department [ Type = bitmap ];

Index ExtentIdx [ Extent, Type = bitmap ];

ForeignKey FKAtmoDailyDepartment(Department) References Meteo.Department();

}
