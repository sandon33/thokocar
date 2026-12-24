"""Run from project root with Python 3. Supply the Godot console executable."""
import argparse
import heapq
import random
import select
import socket
import subprocess
import tempfile
import time
from pathlib import Path

PROFILES = {"contact": (50, 0, 0), "local": (0, 0, 0), "typical": (40, 5, .01), "degraded": (75, 15, .03)}


def run(exe, profile, drivers, battle, full=False):
    # Never route simulated clients into a running game on the default port.
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
        probe.bind(("127.0.0.1", 0))
        host_address = probe.getsockname()
    delay, jitter, loss = PROFILES[profile]
    rng = random.Random(7654)
    cmd = [exe, "--headless", "--max-fps", "60", "--quit-after", "15000" if full else "3900",
           "tests/rooms.tscn", "--"]
    if profile == "contact":
        if drivers != 2 or full or battle:
            raise ValueError("Use contact --drivers 2 without battle flags")
        cmd.append("contact")
    if drivers == 4:
        cmd.append("four")
    elif drivers == 6:
        cmd.append("six")
    if full:
        cmd.append("full")
    if battle or full:
        cmd.append("battle")
    clients, processes, pending = {}, [], []
    serial = dropped = 0
    up_bytes = down_bytes = 0
    start_active = None
    with tempfile.TemporaryDirectory() as folder:
        def launch(role, *args):
            with open(Path(folder) / str(len(processes)), "wb") as log:
                processes.append(subprocess.Popen(cmd + [role, *args], stdout=log,
                                                  stderr=subprocess.STDOUT))

        try:
            launch("host", f"host_port={host_address[1]}")
            time.sleep(1)
            for _ in range(drivers - 1):
                sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                sock.bind(("127.0.0.1", 0))
                clients[sock] = None
                launch("guest", f"port={sock.getsockname()[1]}")
            deadline = time.monotonic() + (250 if full else 65)
            while time.monotonic() < deadline and any(p.poll() is None for p in processes):
                if any(p.poll() not in (None, 0) for p in processes):
                    break
                now = time.monotonic()
                while pending and pending[0][0] <= now:
                    _, _, sock, data, target = heapq.heappop(pending)
                    sock.sendto(data, target)
                for sock in select.select(list(clients), [], [], .002)[0]:
                    try:
                        data, source = sock.recvfrom(65535)
                    except ConnectionResetError:
                        continue
                    if source == host_address:
                        target = clients[sock]
                        down_bytes += len(data)
                    else:
                        if clients[sock] is None:
                            clients[sock] = source
                        if source != clients[sock]:
                            continue
                        target = host_address
                        up_bytes += len(data)
                    if start_active is None:
                        start_active = time.monotonic()
                    serial += 1
                    if rng.random() < loss:
                        dropped += 1
                        continue
                    due = time.monotonic() + (delay + rng.uniform(-jitter, jitter)) / 1000
                    heapq.heappush(pending, (due, serial, sock, data, target))
        finally:
            for p in processes:
                if p.poll() is None:
                    p.terminate()
                p.wait()
            for sock in clients:
                sock.close()
        elapsed = max(0.001, time.monotonic() - (start_active or time.monotonic()))
        guests = max(1, drivers - 1)
        print(profile, "datagrams", serial, "dropped", dropped,
              f"up {up_bytes / 1024 / elapsed / guests:.2f} KiB/s/guest",
              f"down {down_bytes / 1024 / elapsed / guests:.2f} KiB/s/guest",
              f"host_out {down_bytes / 1024 / elapsed:.2f} KiB/s")
        success = True
        for index, p in enumerate(processes):
            log = (Path(folder) / str(index)).read_text(errors="replace")
            passed = p.returncode == 0 and "PASS" in log and "ERROR" not in log
            success &= passed
            print(index, [line for line in log.splitlines()
                          if line.startswith(("Landing", "Correction", "PASS", "Contact"))] if passed else log[-950:])
        return success


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("exe")
    parser.add_argument("profile", choices=PROFILES)
    parser.add_argument("--drivers", type=int, choices=[2, 4, 6], default=6)
    parser.add_argument("--battle", action="store_true")
    parser.add_argument("--full", action="store_true", help="Run a full battle followed by a short rematch")
    args = parser.parse_args()
    raise SystemExit(0 if run(args.exe, args.profile, args.drivers, args.battle, args.full) else 1)
