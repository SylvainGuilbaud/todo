/// Faits : activité hebdomadaire d'une pathologie dans un département, par classe d'âge (urgences OSCOUR et SOS Médecins).
/// Les taux sont publiés par Santé publique France : passages et hospitalisations pour 100 000 passages aux urgences (tous diagnostics),
/// actes pour 100 000 actes SOS Médecins.
/// <example>SELECT Pathology->Name, Department->Name, WeekStart, ErRate FROM Epi.WeeklyActivity WHERE AgeClass = 'Tous âges'</example>
Class Epi.WeeklyActivity Extends %Persistent
{

Property Pathology As Epi.Pathology [ Required ];

Property Department As Meteo.Department [ Required ];

/// Premier jour (lundi) de la semaine.
Property WeekStart As %Date [ Required ];

/// Semaine telle que publiée (ex. <code>2025-S38</code>).
Property IsoWeek As %String(MAXLEN = 8);

/// Classe d'âge : <code>Tous âges</code>, <code>00-14 ans</code>, <code>15-64 ans</code>, <code>65 ans ou plus</code> (bronchiolite : <code>0 an</code>, <code>1 an</code>...).
Property AgeClass As %String(MAXLEN = 30) [ Required ];

/// Taux de passages aux urgences (pour 100 000 passages).
Property ErRate As %Numeric(SCALE = 2);

/// Taux d'hospitalisations après passage aux urgences (pour 100 000 passages).
Property AdmissionRate As %Numeric(SCALE = 2);

/// Taux d'actes SOS Médecins (pour 100 000 actes).
Property SosRate As %Numeric(SCALE = 2);

Property Created As %TimeStamp [ InitialExpression = {$ZDATETIME($NOW(),3,1,3)} ];

Index UKWeeklyActivity On (Pathology, Department, WeekStart, AgeClass) [ Unique ];

Index WeekStartIdx On WeekStart [ Type = bitmap ];

Index DepartmentIdx On Department [ Type = bitmap ];

Index PathologyIdx On Pathology [ Type = bitmap ];

Index AgeClassIdx On AgeClass [ Type = bitmap ];

Index ExtentIdx [ Extent, Type = bitmap ];

ForeignKey FKWeeklyActivityPathology(Pathology) References Epi.Pathology();

ForeignKey FKWeeklyActivityDepartment(Department) References Meteo.Department();

}
