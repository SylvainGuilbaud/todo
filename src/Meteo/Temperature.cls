/// Faits : température d'une ville pour un jour. Deux origines :
/// <ul><li><b>FORECAST</b> : prévision relevée lors d'une collecte de la production TodoMeteo (Open-Meteo) ;</li>
/// <li><b>OBSERVATION</b> : historique déduit des fichiers Météo-France chargés dans Meteo.Observation
/// (moyenne des postes de la commune), chargé avant le flux live.</li></ul>
/// <example>SELECT City->Name, City->Department->Region->Name, ForecastDate, TempMax FROM Meteo.Temperature</example>
Class Meteo.Temperature Extends %Persistent
{

Parameter USEEXTENTSET = 1;

/// Collecte (heure locale du container, TZ) : identique pour toutes les villes d'un même cycle (FORECAST), ou instant du chargement (OBSERVATION).
Property RunAt As %TimeStamp [ Required ];

/// FORECAST (production Open-Meteo) ou OBSERVATION (fichiers historiques).
Property Origin As %String(VALUELIST = ",FORECAST,OBSERVATION") [ InitialExpression = "FORECAST", Required ];

Property City As Meteo.City [ Required ];

/// Jour de la prévision (FORECAST) ou jour observé (OBSERVATION).
Property ForecastDate As %Date [ Required ];

Property TempMax As %Numeric(SCALE = 1);

Property TempMin As %Numeric(SCALE = 1);

/// (max + min) / 2
Property TempMean As %Numeric(SCALE = 2);

/// Température à l'instant de la collecte (ligne du jour seulement).
Property CurrentTemp As %Numeric(SCALE = 1);

Property CurrentTime As %String(MAXLEN = 16);

/// Création de la ligne, à la milliseconde, en heure locale du container (TZ) : renseignée par défaut à l'heure de l'insertion.
Property Created As %TimeStamp [ InitialExpression = {$ZDATETIME($NOW(),3,1,3)} ];

Index UKTemperature On (RunAt, City, ForecastDate) [ Unique ];

Index CityDateIdx On (City, ForecastDate);

/// Index bitmap : filtres et regroupements rapides (origine, ville, jour, collecte), combinables entre eux (AND / OR).
Index OriginIdx On Origin [ Type = bitmap ];

Index CityBitmapIdx On City [ Type = bitmap ];

Index ForecastDateIdx On ForecastDate [ Type = bitmap ];

Index RunAtIdx On RunAt [ Type = bitmap ];

/// Index bitmap d'étendue : accélère <code>COUNT(*)</code>.
Index ExtentIdx [ Extent, Type = bitmap ];

ForeignKey FKTemperatureCity(City) References Meteo.City();

/// Cube MeteoTemperature tenu à jour en temps réel (voir <class>Meteo.CubeSync</class>).
Trigger CubeInsert [ Event = INSERT, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.CubeSync).Process("MeteoTemperature",{ID})
}

Trigger CubeUpdate [ Event = UPDATE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.CubeSync).Process("MeteoTemperature",{ID})
}

Trigger CubeDelete [ Event = DELETE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.CubeSync).Delete("MeteoTemperature",{ID})
}

/// Audit applicatif des modifications (événements utilisateur TODO, voir <class>Meteo.Audit</class>).
Trigger AuditInsert [ Event = INSERT, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Insert("Meteo.Temperature",{ID})
}

Trigger AuditSnapshot [ Event = UPDATE, Foreach = row/object ]
{
	Do ##class(Meteo.Audit).Snapshot("Meteo.Temperature",{ID})
}

Trigger AuditUpdate [ Event = UPDATE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Update("Meteo.Temperature",{ID})
}

Trigger AuditDelete [ Event = DELETE, Foreach = row/object, Time = AFTER ]
{
	Do ##class(Meteo.Audit).Delete("Meteo.Temperature",{ID})
}

Storage Default
{
<Data name="TemperatureDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>RunAt</Value>
</Value>
<Value name="3">
<Value>Origin</Value>
</Value>
<Value name="4">
<Value>City</Value>
</Value>
<Value name="5">
<Value>ForecastDate</Value>
</Value>
<Value name="6">
<Value>TempMax</Value>
</Value>
<Value name="7">
<Value>TempMin</Value>
</Value>
<Value name="8">
<Value>TempMean</Value>
</Value>
<Value name="9">
<Value>CurrentTemp</Value>
</Value>
<Value name="10">
<Value>CurrentTime</Value>
</Value>
<Value name="11">
<Value>Created</Value>
</Value>
</Data>
<DataLocation>^Ed0C.B2W4.1</DataLocation>
<DefaultData>TemperatureDefaultData</DefaultData>
<ExtentLocation>^Ed0C.B2W4</ExtentLocation>
<IdLocation>^Ed0C.B2W4.1</IdLocation>
<Index name="CityBitmapIdx">
<Location>^Ed0C.B2W4.2</Location>
</Index>
<Index name="CityDateIdx">
<Location>^Ed0C.B2W4.3</Location>
</Index>
<Index name="ExtentIdx">
<Location>^Ed0C.B2W4.4</Location>
</Index>
<Index name="ForecastDateIdx">
<Location>^Ed0C.B2W4.5</Location>
</Index>
<Index name="IDKEY">
<Location>^Ed0C.B2W4.1</Location>
</Index>
<Index name="OriginIdx">
<Location>^Ed0C.B2W4.6</Location>
</Index>
<Index name="RunAtIdx">
<Location>^Ed0C.B2W4.7</Location>
</Index>
<Index name="UKTemperature">
<Location>^Ed0C.B2W4.8</Location>
</Index>
<IndexLocation>^Ed0C.B2W4.I</IndexLocation>
<SQLMap name="CityDateIdx">
<BlockCount>-20963</BlockCount>
</SQLMap>
<SQLMap name="UKTemperature">
<BlockCount>-21287</BlockCount>
</SQLMap>
<StreamLocation>^Ed0C.B2W4.S</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
