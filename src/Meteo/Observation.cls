/// Faits : une observation quotidienne par station (Météo-France et NOAA GHCN).
/// Seules la référence à la station et les mesures sont stockées ; le reste se lit par flèche :
/// <example>SELECT Station->Name, Station->Country->Name, Station->Department->Region->Name, TempMax FROM Meteo.Observation</example>
Class Meteo.Observation Extends %Persistent
{

Parameter USEEXTENTSET = 1;

Property Station As Meteo.Station [ Required ];

Property ObsDate As %Date [ Required ];

/// Précipitations, en mm.
Property PrecipMm As %Numeric(SCALE = 1);

Property TempMin As %Numeric(SCALE = 1);

Property TempMax As %Numeric(SCALE = 1);

Property TempAvg As %Numeric(SCALE = 1);

/// Vent moyen en m/s (Météo-France seulement).
Property WindAvg As %Numeric(SCALE = 1);

/// Création de la ligne, à la milliseconde, en heure locale du container (TZ) : renseignée par défaut à l'heure de l'insertion.
Property Created As %TimeStamp [ InitialExpression = {$ZDATETIME($NOW(),3,1,3)} ];

Index UKObservation On (Station, ObsDate) [ Unique ];

/// Index bitmap : filtres et regroupements rapides sur la station et la date, combinables entre eux (AND / OR).
Index StationBitmapIdx On Station [ Type = bitmap ];

Index ObsDateIdx On ObsDate [ Type = bitmap ];

/// Index bitmap d'étendue : accélère <code>COUNT(*)</code>.
Index ExtentIdx [ Extent, Type = bitmap ];

ForeignKey FKObservationStation(Station) References Meteo.Station();

/// Cube MeteoObservation tenu à jour en temps réel (voir <class>Meteo.CubeSync</class>).
Trigger CubeInsert [ Event = INSERT, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.CubeSync).Process("MeteoObservation",{ID})
}

Trigger CubeUpdate [ Event = UPDATE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.CubeSync).Process("MeteoObservation",{ID})
}

Trigger CubeDelete [ Event = DELETE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.CubeSync).Delete("MeteoObservation",{ID})
}

/// Audit applicatif des modifications (événements utilisateur TODO, voir <class>Meteo.Audit</class>).
Trigger AuditInsert [ Event = INSERT, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Insert("Meteo.Observation",{ID})
}

Trigger AuditSnapshot [ Event = UPDATE, Foreach = row/object ]
{
	Do ##class(Meteo.Audit).Snapshot("Meteo.Observation",{ID})
}

Trigger AuditUpdate [ Event = UPDATE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Update("Meteo.Observation",{ID})
}

Trigger AuditDelete [ Event = DELETE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Delete("Meteo.Observation",{ID})
}

Storage Default
{
<Data name="ObservationDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Station</Value>
</Value>
<Value name="3">
<Value>ObsDate</Value>
</Value>
<Value name="4">
<Value>PrecipMm</Value>
</Value>
<Value name="5">
<Value>TempMin</Value>
</Value>
<Value name="6">
<Value>TempMax</Value>
</Value>
<Value name="7">
<Value>TempAvg</Value>
</Value>
<Value name="8">
<Value>WindAvg</Value>
</Value>
<Value name="9">
<Value>Created</Value>
</Value>
</Data>
<DataLocation>^Ed0C.BF6v.1</DataLocation>
<DefaultData>ObservationDefaultData</DefaultData>
<ExtentLocation>^Ed0C.BF6v</ExtentLocation>
<IdLocation>^Ed0C.BF6v.1</IdLocation>
<Index name="ExtentIdx">
<Location>^Ed0C.BF6v.2</Location>
</Index>
<Index name="IDKEY">
<Location>^Ed0C.BF6v.1</Location>
</Index>
<Index name="ObsDateIdx">
<Location>^Ed0C.BF6v.3</Location>
</Index>
<Index name="StationBitmapIdx">
<Location>^Ed0C.BF6v.4</Location>
</Index>
<Index name="UKObservation">
<Location>^Ed0C.BF6v.5</Location>
</Index>
<IndexLocation>^Ed0C.BF6v.I</IndexLocation>
<StreamLocation>^Ed0C.BF6v.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
