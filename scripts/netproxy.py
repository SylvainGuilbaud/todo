#!/usr/bin/env python3
"""Proxy TCP de test : simule un lien réseau à débit limité (et latence) devant le superserveur IRIS.

    python3 scripts/netproxy.py --rate 100 --latency 5

écoute sur localhost:41973 et relaie vers localhost:41972 (port du superserveur publié par docker compose).
Il suffit de pointer le client (iris.connect, SQLAlchemy...) sur le port d'écoute au lieu de 41972 :
les octets lus par le client traversent alors un « lien » de 100 Mbit/s avec 5 ms ajoutées dans chaque sens.

Paramètres
  --rate MBIT      débit du lien en Mbit/s, dans chaque sens (lien full duplex) ; 0 = illimité
  --latency MS     délai ajouté dans chaque sens, en ms (un aller-retour coûte donc 2 x MS)
  --listen-port    port d'écoute            (défaut 41973)
  --target-host / --target-port   serveur IRIS (défaut localhost:41972)

Modèle : chaque bloc d'octets occupe le lien pendant taille x 8 / débit secondes (les blocs se suivent, sans se
chevaucher), puis arrive à destination après la latence. Des files bornées (~1 Mo) jouent le rôle de la fenêtre
TCP : l'émetteur est ralenti quand le lien est saturé. À l'arrêt (Ctrl-C ou SIGTERM), le proxy affiche le volume
total qui a transité dans chaque sens, c'est-à-dire le volume réellement échangé sur le « réseau ».
Uniquement de la bibliothèque standard.
"""
import argparse
import asyncio
import signal
import sys
import time

CHUNK = 16384          # taille de lecture : granularité du modèle de débit
QUEUE_CHUNKS = 64      # ~1 Mo en vol par sens (équivalent d'une fenêtre TCP)

totals = {"client->serveur": 0, "serveur->client": 0}


async def pipe(reader, writer, rate_mbit, latency_s, key):
    """Relaie reader -> writer en appliquant débit et latence."""
    q = asyncio.Queue(maxsize=QUEUE_CHUNKS)

    async def rx():
        try:
            while True:
                data = await reader.read(CHUNK)
                if not data:
                    break
                await q.put((time.monotonic(), data))
        except (ConnectionError, asyncio.CancelledError):
            pass
        finally:
            await q.put(None)

    async def tx():
        link_free = 0.0                      # instant où le lien a fini d'émettre le bloc précédent
        try:
            while True:
                item = await q.get()
                if item is None:
                    break
                arrived, data = item
                if rate_mbit > 0:
                    link_free = max(arrived, link_free) + len(data) * 8 / (rate_mbit * 1e6)
                else:
                    link_free = arrived
                deliver = link_free + latency_s
                wait = deliver - time.monotonic()
                if wait > 0:
                    await asyncio.sleep(wait)
                writer.write(data)
                await writer.drain()
                totals[key] += len(data)
        except ConnectionError:
            pass
        finally:
            try:
                writer.close()
            except Exception:
                pass

    await asyncio.gather(rx(), tx())


def make_handler(args):
    async def handle(c_reader, c_writer):
        try:
            s_reader, s_writer = await asyncio.open_connection(args.target_host, args.target_port)
        except OSError as e:
            print(f"connexion à {args.target_host}:{args.target_port} impossible : {e}", file=sys.stderr, flush=True)
            c_writer.close()
            return
        latency = args.latency / 1000
        await asyncio.gather(
            pipe(c_reader, s_writer, args.rate, latency, "client->serveur"),
            pipe(s_reader, c_writer, args.rate, latency, "serveur->client"),
        )
    return handle


async def main(args):
    server = await asyncio.start_server(make_handler(args), "127.0.0.1", args.listen_port)
    stop = asyncio.Event()
    loop = asyncio.get_running_loop()
    for sig in (signal.SIGINT, signal.SIGTERM):
        loop.add_signal_handler(sig, stop.set)
    debit = f"{args.rate:g} Mbit/s" if args.rate > 0 else "illimité"
    print(f"netproxy : localhost:{args.listen_port} -> {args.target_host}:{args.target_port} | débit {debit} | "
          f"latence {args.latency:g} ms par sens", flush=True)
    await stop.wait()
    server.close()      # pas de wait_closed() : il attendrait la fermeture des connexions clientes encore ouvertes
    print("netproxy : octets transmis — " + ", ".join(f"{k} : {v / 1e6:.2f} Mo" for k, v in totals.items()), flush=True)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--rate", type=float, default=100.0, help="débit en Mbit/s par sens (0 = illimité)")
    ap.add_argument("--latency", type=float, default=0.0, help="latence ajoutée dans chaque sens, en ms")
    ap.add_argument("--listen-port", type=int, default=41973)
    ap.add_argument("--target-host", default="localhost")
    ap.add_argument("--target-port", type=int, default=41972)
    asyncio.run(main(ap.parse_args()))
