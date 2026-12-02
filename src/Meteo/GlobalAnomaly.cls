/// Série mondiale mensuelle (NASA GISTEMP) : écart à la moyenne 1951-1980, en °C. Sans référentiel.
Class Meteo.GlobalAnomaly Extends %Persistent
{

Property Year As %Integer [ Required ];

Property Month As %Integer(MAXVAL = 12, MINVAL = 1) [ Required ];

Property AnomalyC As %Numeric(SCALE = 2);

Index UKYearMonth On (Year, Month) [ Unique ];

Storage Default
{
<Data name="GlobalAnomalyDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>Year</Value>
</Value>
<Value name="3">
<Value>Month</Value>
</Value>
<Value name="4">
<Value>AnomalyC</Value>
</Value>
</Data>
<DataLocation>^Meteo.GlobalAnomalyD</DataLocation>
<DefaultData>GlobalAnomalyDefaultData</DefaultData>
<IdLocation>^Meteo.GlobalAnomalyD</IdLocation>
<IndexLocation>^Meteo.GlobalAnomalyI</IndexLocation>
<StreamLocation>^Meteo.GlobalAnomalyS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
