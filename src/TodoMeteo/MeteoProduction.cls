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
  <Item Name="TodoMeteo.MeteoFranceBS" Category="" ClassName="TodoMeteo.MeteoFranceBS" PoolSize="1" Enabled="true" Foreground="false" Comment="Observations quotidiennes Météo-France -&gt; Meteo.Observation (complète les fichiers chargés au départ)" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="TargetConfigNames">TodoMeteo.ObservationBP</Setting>
    <Setting Target="Adapter" Name="CallInterval">86400</Setting>
    <Setting Target="Adapter" Name="departments">75,13,69,33,59,67,06,44</Setting>
  </Item>
  <Item Name="TodoIndia.IndiaBS" Category="" ClassName="TodoIndia.IndiaBS" PoolSize="1" Enabled="true" Foreground="false" Comment="Observations quotidiennes de 12 grandes villes indiennes (NASA POWER) -&gt; Meteo.Observation" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="TargetConfigNames">TodoIndia.IndiaBP</Setting>
    <Setting Target="Adapter" Name="CallInterval">86400</Setting>
    <Setting Target="Adapter" Name="cities">DEL,BOM,CCU,BLR,MAA,HYD,AMD,PNQ,JAI,LKO,NAG,PAT</Setting>
  </Item>
  <Item Name="TodoBrazil.BrazilBS" Category="" ClassName="TodoBrazil.BrazilBS" PoolSize="1" Enabled="true" Foreground="false" Comment="Observations quotidiennes de 10 grandes villes brésiliennes (NASA POWER) -&gt; Meteo.Observation" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="TargetConfigNames">TodoBrazil.BrazilBP</Setting>
    <Setting Target="Adapter" Name="CallInterval">86400</Setting>
    <Setting Target="Adapter" Name="cities">SAO,RIO,BSB,SSA,FOR,BHZ,MAO,CWB,REC,POA</Setting>
  </Item>
  <Item Name="TodoJapan.JapanBS" Category="" ClassName="TodoJapan.JapanBS" PoolSize="1" Enabled="true" Foreground="false" Comment="Observations quotidiennes de 10 grandes villes japonaises (NASA POWER) -&gt; Meteo.Observation" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="TargetConfigNames">TodoJapan.JapanBP</Setting>
    <Setting Target="Adapter" Name="CallInterval">86400</Setting>
    <Setting Target="Adapter" Name="cities">TYO,OSA,NGO,SPK,FUK,KYO,HIJ,SDJ,OKA,KIJ</Setting>
  </Item>
  <Item Name="TodoAustralia.AustraliaBS" Category="" ClassName="TodoAustralia.AustraliaBS" PoolSize="1" Enabled="true" Foreground="false" Comment="Observations quotidiennes de 8 grandes villes australiennes (NASA POWER) -&gt; Meteo.Observation" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="TargetConfigNames">TodoAustralia.AustraliaBP</Setting>
    <Setting Target="Adapter" Name="CallInterval">86400</Setting>
    <Setting Target="Adapter" Name="cities">SYD,MEL,BNE,PER,ADL,CBR,DRW,HBA</Setting>
  </Item>
  <Item Name="TodoUsa.UsaBS" Category="" ClassName="TodoUsa.UsaBS" PoolSize="1" Enabled="true" Foreground="false" Comment="Observations quotidiennes de 10 grandes villes américaines (NASA POWER) -&gt; Meteo.Observation" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="TargetConfigNames">TodoUsa.UsaBP</Setting>
    <Setting Target="Adapter" Name="CallInterval">86400</Setting>
    <Setting Target="Adapter" Name="cities">NYC,LAX,CHI,HOU,PHX,SEA,DEN,MIA,ATL,ANC</Setting>
  </Item>
  <Item Name="TodoOecd.OecdBS" Category="" ClassName="TodoOecd.OecdBS" PoolSize="1" Enabled="true" Foreground="false" Comment="Météo quasi temps réel des capitales des 38 pays de l&apos;OCDE (Open-Meteo) -&gt; Meteo.Observation et Meteo.Temperature (Origin OBSERVATION)" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="TargetConfigNames">TodoOecd.OecdBP</Setting>
    <Setting Target="Adapter" Name="CallInterval">3600</Setting>
    <Setting Target="Adapter" Name="countries">AU,AT,BE,CA,CL,CO,CR,CZ,DK,EE,FI,FR,DE,GR,HU,IS,IE,IL,IT,JP,KR,LV,LT,LU,MX,NL,NZ,NO,PL,PT,SK,SI,ES,SE,CH,TR,GB,US</Setting>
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
  <Item Name="TodoIndia.IndiaBP" Category="" ClassName="TodoIndia.IndiaBP" PoolSize="0" Enabled="true" Foreground="false" Comment="" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="StoreTarget">TodoIndia.IndiaStoreBO</Setting>
    <Setting Target="Host" Name="TargetConfigNames">TodoIndia.IndiaStoreBO</Setting>
  </Item>
  <Item Name="TodoBrazil.BrazilBP" Category="" ClassName="TodoBrazil.BrazilBP" PoolSize="0" Enabled="true" Foreground="false" Comment="" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="StoreTarget">TodoBrazil.BrazilStoreBO</Setting>
    <Setting Target="Host" Name="TargetConfigNames">TodoBrazil.BrazilStoreBO</Setting>
  </Item>
  <Item Name="TodoJapan.JapanBP" Category="" ClassName="TodoJapan.JapanBP" PoolSize="0" Enabled="true" Foreground="false" Comment="" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="StoreTarget">TodoJapan.JapanStoreBO</Setting>
    <Setting Target="Host" Name="TargetConfigNames">TodoJapan.JapanStoreBO</Setting>
  </Item>
  <Item Name="TodoAustralia.AustraliaBP" Category="" ClassName="TodoAustralia.AustraliaBP" PoolSize="0" Enabled="true" Foreground="false" Comment="" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="StoreTarget">TodoAustralia.AustraliaStoreBO</Setting>
    <Setting Target="Host" Name="TargetConfigNames">TodoAustralia.AustraliaStoreBO</Setting>
  </Item>
  <Item Name="TodoUsa.UsaBP" Category="" ClassName="TodoUsa.UsaBP" PoolSize="0" Enabled="true" Foreground="false" Comment="" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="StoreTarget">TodoUsa.UsaStoreBO</Setting>
    <Setting Target="Host" Name="TargetConfigNames">TodoUsa.UsaStoreBO</Setting>
  </Item>
  <Item Name="TodoOecd.OecdBP" Category="" ClassName="TodoOecd.OecdBP" PoolSize="0" Enabled="true" Foreground="false" Comment="" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="StoreTarget">TodoOecd.OecdStoreBO</Setting>
    <Setting Target="Host" Name="TargetConfigNames">TodoOecd.OecdStoreBO</Setting>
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
  <Item Name="TodoIndia.IndiaStoreBO" Category="" ClassName="TodoIndia.IndiaStoreBO" PoolSize="1" Enabled="true" Foreground="false" Comment="Écrit les observations India dans Meteo.Observation et Meteo.Station" LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="TodoBrazil.BrazilStoreBO" Category="" ClassName="TodoBrazil.BrazilStoreBO" PoolSize="1" Enabled="true" Foreground="false" Comment="Écrit les observations Brazil dans Meteo.Observation et Meteo.Station" LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="TodoJapan.JapanStoreBO" Category="" ClassName="TodoJapan.JapanStoreBO" PoolSize="1" Enabled="true" Foreground="false" Comment="Écrit les observations Japan dans Meteo.Observation et Meteo.Station" LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="TodoAustralia.AustraliaStoreBO" Category="" ClassName="TodoAustralia.AustraliaStoreBO" PoolSize="1" Enabled="true" Foreground="false" Comment="Écrit les observations Australia dans Meteo.Observation et Meteo.Station" LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="TodoUsa.UsaStoreBO" Category="" ClassName="TodoUsa.UsaStoreBO" PoolSize="1" Enabled="true" Foreground="false" Comment="Écrit les observations United States dans Meteo.Observation et Meteo.Station" LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="TodoOecd.OecdStoreBO" Category="" ClassName="TodoOecd.OecdStoreBO" PoolSize="1" Enabled="true" Foreground="false" Comment="Écrit les capitales OCDE dans Meteo.Observation et Meteo.Temperature" LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="FailureTimeout">0</Setting>
  </Item>
</Production>
}

}
