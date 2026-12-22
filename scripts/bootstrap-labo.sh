#!/bin/sh
# Déploie la démonstration LABO (laboratoire de biologie médicale, générique) : code, référentiels communs et jeux de données de chaque application.
# Lancé DANS le container. Prérequis : iris-merge.cpf appliqué (bases, espaces de noms, mappings de packages et de globales, ressources, rôle et utilisateurs).
#   LABO_RESEED=1 : efface les données et les régénère
set -u
# La session prend le rôle LaboToutesDonnees : les lectures SQL (ROWLEVELSECURITY) voient toutes les lignes pendant le chargement.
os() { { printf 'set $roles=$roles_",LaboToutesDonnees"\n'; cat; printf 'halt\n'; } | iris session IRIS -U "$1" 2>&1 | grep -a -v -E '^(Node: |[%A-Za-z]*> ?)?$'; }
echo "== LABO 1. classes communes (Labo.Common, Labo.Ref) : chargées depuis LABOSIL, rangées par mapping dans LABO_COMMON_CODE"
os LABOSIL <<'OS'
set sc=$system.OBJ.Load("/src/Labo/Common/Securite.cls","ck") write "Securite : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Load("/src/Labo/Common/Sexe.cls","ck") write "Sexe : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Load("/src/Labo/Common/Util.cls","ck") write "Util : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Load("/src/Labo/Common/Sim.cls","ck") write "Sim : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.ImportDir("/src/Labo/Ref","*.cls","ck") write "Ref : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Load("/src/Labo/Common/Catalogue.cls","ck") write "Catalogue : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
OS
for app in SIL:LABOSIL Micro:LABOMICRO Anapath:LABOANAPATH Genet:LABOGENET Banque:LABOBANK; do
  pkg="${app%%:*}"; ns="${app##*:}"
  echo "== LABO 2. classes $pkg dans $ns"
  os "$ns" <<OS
set sc=\$system.OBJ.ImportDir("/src/Labo/$pkg","*.cls","ck") write "$pkg : ",\$select(sc:"OK",1:\$system.Status.GetErrorText(sc)),!
OS
done
if [ "${LABO_RESEED:-0}" = 1 ]; then
  for ns in LABOSIL LABOMICRO LABOANAPATH LABOGENET LABOBANK; do os "$ns" <<'OS'
kill ^Labo.Ref.Info,^Labo.SIL.Info,^Labo.Micro.Info,^Labo.Anapath.Info,^Labo.Genet.Info,^Labo.Banque.Info
OS
  done
fi
echo "== LABO 2b. dictionnaire de messages (libellés traduits fr/en/es), après compilation des classes"
for ns in LABOSIL LABOMICRO LABOANAPATH LABOGENET LABOBANK LABO; do os "$ns" <<'OS'
for f="Labo-messages.xml","Labo-messages-en.xml","Labo-messages-es.xml" { set sc=##class(%MessageDictionary).Import("/src/Labo/Common/"_f) write "messages ",f," : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),! }
OS
done
echo "== LABO 2c. privilèges SQL par rôle (en plus des ressources de bases : sans eux, un profil ne peut pas faire de SELECT)"
for ns in LABOSIL LABOMICRO LABOANAPATH LABOGENET LABOBANK LABO; do os "$ns" <<'OS'
set g=$lb("SELECT ON SCHEMA Labo_Ref TO LaboLectureRef","SELECT,INSERT,UPDATE,DELETE ON SCHEMA Labo_Ref TO LaboReferentiel","SELECT ON SCHEMA Labo_SIL TO LaboSIL","SELECT ON SCHEMA Labo_Micro TO LaboMicro","SELECT ON SCHEMA Labo_Anapath TO LaboAnapath","SELECT ON SCHEMA Labo_Genet TO LaboGenet","SELECT ON SCHEMA Labo_Banque TO LaboBanque")
for p="Ref","SIL","Micro","Anapath","Genet","Banque" { set g=g_$lb("SELECT ON SCHEMA Labo_"_p_" TO LaboAnalytics","SELECT ON SCHEMA Labo_"_p_" TO LaboAdmin") }
set ptr=0 while $listnext(g,ptr,x) { set rs=##class(%SQL.Statement).%ExecDirect(,"GRANT "_x) }
OS
done
echo "== LABO 3. jeux de données"
os LABOSIL <<'OS'
if '$data(^Labo.Ref.Info("Patient"))||($get(^Labo.Ref.Info("Patient"))=0) { set sc=##class(Labo.Ref.Seed).Run() write "Ref.Seed : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),! }
OS
echo "SIL";     os LABOSIL    <<'OS'
if '$data(^Labo.SIL.Info) { set sc=##class(Labo.SIL.Seed).Run() write "SIL.Seed : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),! }
OS
echo "Micro";   os LABOMICRO  <<'OS'
if '$data(^Labo.Micro.Info) { set sc=##class(Labo.Micro.Seed).Run() write "Micro.Seed : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),! set ^Labo.Micro.Info=1 }
OS
echo "Anapath"; os LABOANAPATH <<'OS'
if '$data(^Labo.Anapath.Info) { set sc=##class(Labo.Anapath.Seed).Run() write "Anapath.Seed : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),! set ^Labo.Anapath.Info=1 }
OS
echo "Genet";   os LABOGENET  <<'OS'
if '$data(^Labo.Genet.Info) { set sc=##class(Labo.Genet.Seed).Run() write "Genet.Seed : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),! set ^Labo.Genet.Info=1 }
OS
echo "Banque";  os LABOBANK   <<'OS'
if '$data(^Labo.Banque.Info) { set sc=##class(Labo.Banque.Seed).Run() write "Banque.Seed : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),! set ^Labo.Banque.Info=1 }
OS
echo "== LABO terminé"
