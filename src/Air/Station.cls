/// Référentiel : stations de mesure de la qualité de l'air (Geod'air / LCSQA). Le département est déduit des coordonnées
/// (geo.api.gouv.fr) : c'est la clé de croisement avec les données épidémiologiques (<class>Epi.WeeklyActivity</class>).
/// <example>SELECT Name, Department->Name, Department->Region->Name FROM Air.Station</example>
Class Air.Station Extends %Persistent
{

/// Code du site Geod'air (ex. <code>FR01011</code>) ; c'est l'identifiant.
Property SiteCode As %String(MAXLEN = 12) [ Required ];

Property Name As %String(MAXLEN = 150);

/// Association agréée de surveillance de la qualité de l'air (AASQA) qui exploite la station.
Property Organisation As %String(MAXLEN = 100);

Property ZoneCode As %String(MAXLEN = 20);

/// Zone administrative de surveillance (ZAS).
Property ZoneName As %String(MAXLEN = 100);

/// Type d'implantation : Urbaine, Périurbaine, Rurale...
Property AreaType As %String(MAXLEN = 40);

/// Type d'influence : Fond, Trafic, Industrielle.
Property InfluenceType As %String(MAXLEN = 40);

Property Municipality As %String(MAXLEN = 100);

Property Latitude As %Numeric(SCALE = 6);

Property Longitude As %Numeric(SCALE = 6);

/// Département de la station : <code>Department-&gt;Region-&gt;Name</code> en SQL (vide tant que les coordonnées sont inconnues).
Property Department As Meteo.Department;

Property Source As Meteo.DataSource;

Property Created As %TimeStamp [ InitialExpression = {$ZDATETIME($NOW(),3,1,3)} ];

Index PKStation On SiteCode [ IdKey, PrimaryKey, Unique ];

Index DepartmentIdx On Department;

ForeignKey FKStationDepartment(Department) References Meteo.Department();

ForeignKey FKStationSource(Source) References Meteo.DataSource();

}
