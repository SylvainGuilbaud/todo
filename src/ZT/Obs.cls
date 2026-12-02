Class ZT.Obs Extends %Persistent
{

Property Station As ZT.Stn [ Required ];

Property ObsDate As %Date [ Required ];

Property T As %Numeric(SCALE = 1);

Index UKObs On (Station, ObsDate) [ Unique ];

ForeignKey FKObsStation(Station) References ZT.Stn();

Storage Default
{
<Data name="ObsDefaultData">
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
<Value>T</Value>
</Value>
</Data>
<DataLocation>^ZT.ObsD</DataLocation>
<DefaultData>ObsDefaultData</DefaultData>
<IdLocation>^ZT.ObsD</IdLocation>
<IndexLocation>^ZT.ObsI</IndexLocation>
<SQLMap name="UKObs">
<BlockCount>-4</BlockCount>
</SQLMap>
<StreamLocation>^ZT.ObsS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
