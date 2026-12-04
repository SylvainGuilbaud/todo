#!/bin/sh
# Crée (idempotent) la tâche planifiée quotidienne « Purge TODO » (Ens.Util.Tasks.Purge) :
# purge tous les messages d'interop de plus de 30 jours dans le namespace TODO.
# Le format CPF merge n'a pas d'action de création de tâche : appelé par jupyter/start.sh (--after).
iris session IRIS -U %SYS <<'EOS' >> /iris/purge-task.log 2>&1
 set name="Purge TODO"
 set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM %SYS.Task WHERE Name = ?",name)
 if rs.%Next() { write "Tache deja presente (ID="_rs.ID_")",! halt }
 set t=##class(%SYS.Task).%New()
 set t.Name=name
 set t.Description="Purge quotidienne des messages d'interoperabilite de plus de 30 jours"
 set t.NameSpace="TODO"
 set t.TaskClass="Ens.Util.Tasks.Purge"
 do t.Settings.SetAt(0,"AdditionalNamespaceBitmapMaintenance")
 do t.Settings.SetAt(600,"BitMapPurgeMaxDuration")
 do t.Settings.SetAt(1,"BodiesToo")
 do t.Settings.SetAt(1,"KeepIntegrity")
 do t.Settings.SetAt(30,"NumberOfDaysToKeep")
 do t.Settings.SetAt("All Types","TypesToPurge")
 do t.Settings.SetAt(1,"UseSystemMessagesLog")
 set t.TimePeriod=0
 set t.TimePeriodEvery=1
 set t.DailyFrequency=0
 set t.DailyStartTime=2*3600
 set t.StartDate=+$horolog+1
 set t.Priority=0
 set t.RunAsUser="_SYSTEM"
 set sc=t.%Save()
 write $select(sc:"Tache creee (ID="_t.%Id()_")",1:$system.Status.GetErrorText(sc)),!
 halt
EOS
