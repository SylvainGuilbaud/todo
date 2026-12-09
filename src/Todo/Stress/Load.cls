/// Générateur de charge pour le notebook todo-stress-test : montre comment IRIS (un processus par job) exploite les cœurs.
/// Chaque worker est un processus IRIS lancé par JOB ; son résultat est écrit dans ^TodoStress(runId, worker).
Class Todo.Stress.Load Extends %RegisteredObject
{

/// Restreint le processus courant (et ses enfants lancés par $ZF(-100)) aux cœurs listés, ex. "0,1".
/// Simule une VM à N cœurs sur une machine qui en a davantage.
ClassMethod Pin(cpus As %String) [ Language = python ]
{
import os
if cpus:
    wanted = {int(c) for c in str(cpus).split(',')}
    # tous les threads du processus (pas seulement l'appelant), pour que l'affinité tienne après un $ZF(-100)
    for tid in os.listdir('/proc/self/task'):
        try:
            os.sched_setaffinity(int(tid), wanted)
        except OSError:
            pass
}

/// Unité de travail CPU : n itérations d'un calcul sans appel système.
ClassMethod Spin(n As %Integer) [ Private ]
{
    set x = 0
    for i = 1:1:n { set x = x + $zcrc("abc"_i, 7) }
}

/// Nombre d'itérations de Spin par milliseconde de CPU (mesuré sur un cœur libre).
ClassMethod Calibrate() As %Integer
{
    set n = 200000
    set t = $zh  do ..Spin(n)  set dt = ($zh - t) * 1000
    quit $select(dt > 0: n \ dt, 1: 1)
}

/// CPU consommé par ce processus, vu par IRIS (%SYS.ProcessQuery), en millisecondes.
ClassMethod CPUms() As %Integer [ Private ]
{
    set p = ##class(%SYS.ProcessQuery).%OpenId($job)
    quit $select($isobject(p): p.CPUTime, 1: 0)
}

/// Worker CPU pur : boucle pendant secs secondes (temps réel) et compte les itérations réalisées.
/// Plus il y a de processus que de cœurs, moins chaque worker en réalise.
ClassMethod Burn(runId As %String, worker As %Integer, secs As %Integer, cpus As %String = "")
{
    do ..Pin(cpus)
    set cpu0 = ..CPUms(), t0 = $zh, end = t0 + secs, iter = 0
    while $zh < end { do ..Spin(2000)  set iter = iter + 2000 }
    set ^TodoStress(runId, worker) = $lb(iter, $zh - t0, ..CPUms() - cpu0)
}

/// Worker « application réelle » : enchaîne des tâches (CPU IRIS + appel externe synchrone) pendant secs secondes.
///  ext = "sleep" : attente pure (FTP, SMTP, IMAP...), n'utilise pas de CPU
///  ext = "gzip"  : programme externe qui calcule (conversion PCL/ZPL, PDF...), consomme du CPU hors d'IRIS
///  ext = ""      : aucun appel externe
ClassMethod Mixed(runId As %String, worker As %Integer, secs As %Integer, cpuMs As %Integer, extMs As %Integer, ext As %String, perMs As %Integer, cpus As %String = "")
{
    do ..Pin(cpus)
    set cpu0 = ..CPUms(), t0 = $zh, end = t0 + secs, tasks = 0
    while $zh < end {
        do ..Spin(cpuMs * perMs)
        if ext = "sleep" {
            set rc = $zf(-100, "/SHELL", "sleep", extMs / 1000)
        } elseif ext = "gzip" {
            // ~ extMs de CPU hors d'IRIS : 1 Mo de zéros compressé environ en 5 ms sur ce type de cœur
            set rc = $zf(-100, "/SHELL", "sh", "-c", "head -c "_(extMs * 200000)_" /dev/zero | gzip -1 > /dev/null")
        }
        set tasks = tasks + 1
    }
    set ^TodoStress(runId, worker) = $lb(tasks, $zh - t0, ..CPUms() - cpu0)
}

/// Lance n workers Burn en parallèle (JOB) et rend la main immédiatement.
ClassMethod StartBurn(runId As %String, n As %Integer, secs As %Integer, cpus As %String = "")
{
    kill ^TodoStress(runId)
    for w = 1:1:n { job ..Burn(runId, w, secs, cpus) }
}

/// Lance n workers Mixed en parallèle (JOB) et rend la main immédiatement.
ClassMethod StartMixed(runId As %String, n As %Integer, secs As %Integer, cpuMs As %Integer, extMs As %Integer, ext As %String, perMs As %Integer, cpus As %String = "")
{
    kill ^TodoStress(runId)
    for w = 1:1:n { job ..Mixed(runId, w, secs, cpuMs, extMs, ext, perMs, cpus) }
}

/// Nombre de workers ayant terminé pour ce run.
ClassMethod Done(runId As %String) As %Integer
{
    set n = 0, w = ""
    for { set w = $order(^TodoStress(runId, w))  quit:w=""  set n = n + 1 }
    quit n
}

/// Résultats du run sous forme de liste JSON : [[itérations_ou_tâches, secondes, cpu_ms], ...]
ClassMethod Results(runId As %String) As %String
{
    set arr = []
    set w = ""
    for {
        set w = $order(^TodoStress(runId, w), 1, d)  quit:w=""
        do arr.%Push([($list(d, 1)), ($list(d, 2)), ($list(d, 3))])
    }
    quit arr.%ToJSON()
}

}
