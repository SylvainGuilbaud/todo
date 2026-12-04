set sc=$system.OBJ.Load("/tmp/mdx2json_src/MDX2JSON/MDX2JSON.inc","ck") write "include : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/tmp/mdx2json_src","ck/recursive") write "MDX2JSON : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
zn "%SYS"
kill p set p("NameSpace")="TODO",p("Path")="/iris/dsw/",p("ServeFiles")=1,p("Recurse")=1,p("AutheEnabled")=64,p("CookiePath")="/dsw",p("Enabled")=1,p("Description")="DeepSeeWeb (interface des tableaux de bord)"
if ##class(Security.Applications).Exists("/dsw") { set sc=##class(Security.Applications).Modify("/dsw",.p) } else { set sc=##class(Security.Applications).Create("/dsw",.p) }
write "/dsw : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
kill p set p("NameSpace")="TODO",p("DispatchClass")="MDX2JSON.REST",p("AutheEnabled")=32,p("CookiePath")="/MDX2JSON/",p("Enabled")=1,p("Description")="API REST MDX2JSON (DSW)"
if ##class(Security.Applications).Exists("/MDX2JSON") { set sc=##class(Security.Applications).Modify("/MDX2JSON",.p) } else { set sc=##class(Security.Applications).Create("/MDX2JSON",.p) }
write "/MDX2JSON : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
zn "TODO"
set list=##class(%ListOfDataTypes).%New()
set rs=##class(%File).FileSetFunc("/iris/dsw/addons/","*.js") while rs.%Next() { do list.Insert("/dsw/addons/"_rs.ItemName) }
set sc=##class(MDX2JSON.Utils).CreateAddons(list) write "addons (",list.Count(),") : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
halt
