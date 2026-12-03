/// Référentiel : station de mesure. Ses attributs sont statiques et ne sont donc pas répétés dans les observations.
Class Meteo.Station Extends %Persistent
{

Property StationId As %String(MAXLEN = 20) [ Required ];

Property Source As Meteo.DataSource [ Required ];

Property Name As %String(MAXLEN = 100);

Property Country As Meteo.Country [ Required ];

/// France seulement.
Property Department As Meteo.Department;

Property Latitude As %Numeric(SCALE = 5);

Property Longitude As %Numeric(SCALE = 5);

Property Elevation As %Numeric(SCALE = 1);

/// Ville de la station : pour un poste Météo-France, sa commune (code INSEE = 5 premiers chiffres de l'identifiant),
/// sinon la ville la plus proche de Meteo.City à moins de 100 km. Calculée par <code>meteo_model.assign_station_cities()</code>.
/// Permet de remonter d'une observation à une ville : <code>Observation-&gt;Station-&gt;City-&gt;Name</code>.
Property City As Meteo.City;

/// Distance à cette ville, en km (à vol d'oiseau).
Property CityDistanceKm As %Numeric(SCALE = 1);

Index PKStation On StationId [ IdKey, PrimaryKey, Unique ];

ForeignKey FKStationSource(Source) References Meteo.DataSource();

ForeignKey FKStationCountry(Country) References Meteo.Country();

Index CityIdx On City;

ForeignKey FKStationDepartment(Department) References Meteo.Department();

ForeignKey FKStationCity(City) References Meteo.City();

/// Audit applicatif des modifications (événements utilisateur TODO, voir <class>Meteo.Audit</class>).
Trigger AuditInsert [ Event = INSERT, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Insert("Meteo.Station",{ID})
}

Trigger AuditSnapshot [ Event = UPDATE, Foreach = row/object, Time = BEFORE ]
{
	Do ##class(Meteo.Audit).Snapshot("Meteo.Station",{ID})
}

Trigger AuditUpdate [ Event = UPDATE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Update("Meteo.Station",{ID})
}

Trigger AuditDelete [ Event = DELETE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Delete("Meteo.Station",{ID})
}

Storage Default
{
<Data name="StationDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Source</Value>
</Value>
<Value name="3">
<Value>Name</Value>
</Value>
<Value name="4">
<Value>Country</Value>
</Value>
<Value name="5">
<Value>Department</Value>
</Value>
<Value name="6">
<Value>Latitude</Value>
</Value>
<Value name="7">
<Value>Longitude</Value>
</Value>
<Value name="8">
<Value>Elevation</Value>
</Value>
<Value name="9">
<Value>City</Value>
</Value>
<Value name="10">
<Value>CityDistanceKm</Value>
</Value>
</Data>
<DataLocation>^Meteo.StationD</DataLocation>
<DefaultData>StationDefaultData</DefaultData>
<IdLocation>^Meteo.StationD</IdLocation>
<IndexLocation>^Meteo.StationI</IndexLocation>
<StreamLocation>^Meteo.StationS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
