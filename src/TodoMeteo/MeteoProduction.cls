/// DO NOT EDIT this class. Generated using MeteoProduction python class
Class TodoMeteo.MeteoProduction Extends Ens.Production
{

XData ProductionDefinition
{
<Production Name="TodoMeteo.MeteoProduction" TestingEnabled="false" LogGeneralTraceEvents="false">
  <Description><![CDATA[ DO NOT EDIT this production from the UI. Températures des 100 plus grandes villes de France (Open-Meteo) -> tables IRIS Meteo.City / Meteo.Temperature]]></Description>
  <ActorPoolSize>2</ActorPoolSize>
  <Item Name="TodoMeteo.CityBS" Category="" ClassName="TodoMeteo.CityBS" PoolSize="1" Enabled="true" Foreground="false" Comment="Émet les 100 plus grandes villes (par population) à chaque collecte" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="TargetConfigNames">TodoMeteo.CityWeatherBP</Setting>
    <Setting Target="Adapter" Name="CallInterval">3600</Setting>
    <Setting Target="Adapter" Name="TopN">100</Setting>
  </Item>
  <Item Name="TodoMeteo.MeteoFranceBS" Category="" ClassName="TodoMeteo.MeteoFranceBS" PoolSize="1" Enabled="true" Foreground="false" Comment="Observations quotidiennes Météo-France -&gt; Meteo.Observation (complète les fichiers chargés au départ)" LogTraceEvents="false" Schedule="START:*-*-*T18:00:00,STOP:*-*-*T18:30:00">
    <Setting Target="Host" Name="TargetConfigNames">TodoMeteo.ObservationBP</Setting>
    <Setting Target="Adapter" Name="CallInterval">3600</Setting>
    <Setting Target="Adapter" Name="Departments">75,13,69,33,59,67</Setting>
    <Setting Target="Adapter" Name="departments">75,13,69,33,59,67,06,44</Setting>
  </Item>
  <Item Name="TodoMeteo.CityWeatherBP" Category="" ClassName="TodoMeteo.CityWeatherBP" PoolSize="0" Enabled="true" Foreground="false" Comment="" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="GeocodingTarget">TodoMeteo.GeocodingBO</Setting>
    <Setting Target="Host" Name="ForecastTarget">TodoMeteo.ForecastBO</Setting>
    <Setting Target="Host" Name="StoreTarget">TodoMeteo.TemperatureStoreBO</Setting>
    <Setting Target="Host" Name="TargetConfigNames">TodoMeteo.GeocodingBO,TodoMeteo.ForecastBO,TodoMeteo.TemperatureStoreBO</Setting>
    <Setting Target="Host" Name="ForecastDays">7</Setting>
  </Item>
  <Item Name="TodoMeteo.ObservationBP" Category="" ClassName="TodoMeteo.ObservationBP" PoolSize="0" Enabled="true" Foreground="false" Comment="" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="StoreTarget">TodoMeteo.ObservationStoreBO</Setting>
    <Setting Target="Host" Name="TargetConfigNames">TodoMeteo.ObservationStoreBO</Setting>
  </Item>
  <Item Name="TodoMeteo.GeocodingBO" Category="" ClassName="TodoMeteo.GeocodingBO" PoolSize="1" Enabled="true" Foreground="false" Comment="" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="FailureTimeout">0</Setting>
  </Item>
  <Item Name="TodoMeteo.ForecastBO" Category="" ClassName="TodoMeteo.ForecastBO" PoolSize="1" Enabled="true" Foreground="false" Comment="" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="FailureTimeout">0</Setting>
  </Item>
  <Item Name="TodoMeteo.TemperatureStoreBO" Category="" ClassName="TodoMeteo.TemperatureStoreBO" PoolSize="1" Enabled="true" Foreground="false" Comment="Écrit dans les tables SQL Meteo.City et Meteo.Temperature" LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="TodoMeteo.ObservationStoreBO" Category="" ClassName="TodoMeteo.ObservationStoreBO" PoolSize="1" Enabled="true" Foreground="false" Comment="Écrit dans les tables SQL Meteo.Observation et Meteo.Station" LogTraceEvents="false" Schedule="">
  </Item>
</Production>
}

}
