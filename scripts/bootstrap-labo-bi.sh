#!/bin/sh
# Cubes DeepSee du laboratoire (espace de noms LABO) : classes Labo.BI.*, construction et activation DeepSee. Lancé DANS le container, après bootstrap-labo.sh.
os() { { printf 'set $roles=$roles_",LaboToutesDonnees"\n'; cat; printf 'halt\n'; } | iris session IRIS -U "$1" 2>&1 | grep -a -v -E '^(Node: |[%A-Za-z]*> ?)?$'; }
os LABO <<'OS'
set sc=$system.OBJ.ImportDir("/src/Labo/BI","*.cls","ck") write "Labo.BI : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
for c="LaboResultats","LaboDemandes","LaboEchantillons","LaboMicrobiologie","LaboAnapath","LaboGenetique","LaboBiobanque" { set sc=##class(%DeepSee.Utils).%BuildCube(c,1,0) write "cube ",c," : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),! }
OS
