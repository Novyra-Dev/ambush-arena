"""Room-code relay for Ambush Arena.  pip install websockets ; python relay.py
The host's phone still runs the match; this only forwards packets."""
import asyncio, json, os, secrets, struct, time
from collections import defaultdict, deque
import websockets

PORT = int(os.environ.get("PORT", 8765))
MAX_PLAYERS = 12
MAX_ROOMS = 200
CODE_LENGTH = 6
MAX_PER_IP = 30         # open connections from one address
MAX_BAD_CODES = 10      # wrong codes per address per minute
# Flood limits, in messages per second averaged over RATE_WINDOW seconds.
# A full room is about 700 per player and 8000 for the host.
HOST_RATE = 20000
PLAYER_RATE = 2000
RATE_WINDOW = 5
QUEUE_SIZE = 8192       # packets waiting for one slow connection
CHARS = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"  # no look-alikes
rooms = {}  # code -> {peer_id: queue}
open_per_ip = defaultdict(int)
bad_codes = defaultdict(deque)  # ip -> times of wrong codes


def blocked(ip):
    times = bad_codes.get(ip)
    while times and time.monotonic() - times[0] > 60:
        times.popleft()
    if not times:
        bad_codes.pop(ip, None)  # do not remember addresses forever
        return False
    return len(times) >= MAX_BAD_CODES


def new_code():
    return "".join(secrets.choice(CHARS) for _ in range(CODE_LENGTH))


def push(queue, item):
    try:
        queue.put_nowait(item)
    except asyncio.QueueFull:  # too slow: drop the player, never lose packets silently
        while not queue.empty():
            queue.get_nowait()
        queue.put_nowait(None)


async def writer(ws, queue):
    try:
        while (item := await queue.get()) is not None:
            await ws.send(item)
    except websockets.ConnectionClosed:
        pass
    await ws.close()


async def refuse(ws, reason):
    await ws.send(json.dumps({"error": reason}))
    try:  # the game closes first, so it gets to read the reason
        await asyncio.wait_for(ws.wait_closed(), 5)
    except asyncio.TimeoutError:
        pass


async def handle(ws):
    ip = ws.remote_address[0]
    if open_per_ip[ip] >= MAX_PER_IP:
        return
    open_per_ip[ip] += 1
    try:
        await serve_player(ws, ip)
    finally:
        open_per_ip[ip] -= 1
        if not open_per_ip[ip]:
            del open_per_ip[ip]


async def serve_player(ws, ip):
    queue = asyncio.Queue(QUEUE_SIZE)
    task = asyncio.create_task(writer(ws, queue))
    code, me = None, None
    try:
        hello = json.loads(await asyncio.wait_for(ws.recv(), 10))
        if hello.get("host"):
            if len(rooms) >= MAX_ROOMS:
                return await refuse(ws, "Server is full")
            code = new_code()
            while code in rooms:
                code = new_code()
            me = 1
            rooms[code] = {1: queue}
            push(queue, json.dumps({"code": code}))
        else:
            wanted = str(hello.get("join", "")).upper()
            room = rooms.get(wanted)
            new_id = int(hello.get("id", 0))
            if blocked(ip):
                return await refuse(ws, "Too many tries, wait a minute")
            if room is None:
                bad_codes[ip].append(time.monotonic())
                return await refuse(ws, "Room not found")
            if len(room) >= MAX_PLAYERS:
                return await refuse(ws, "Room is full")
            if not 1 < new_id < 2**31 or new_id in room:
                return await refuse(ws, "Try again")
            code, me = wanted, new_id
            room[me] = queue
            push(queue, json.dumps({"code": code}))
            push(room[1], json.dumps({"joined": me}))

        limit = (HOST_RATE if me == 1 else PLAYER_RATE) * RATE_WINDOW
        window, count = time.monotonic(), 0
        async for data in ws:
            if time.monotonic() - window >= RATE_WINDOW:
                window, count = time.monotonic(), 0
            count += 1
            if count > limit:
                break  # flooding
            room = rooms.get(code)
            if room is None or me not in room:
                break
            if isinstance(data, str):
                kick = json.loads(data).get("kick")
                if me == 1 and kick != 1 and kick in room:
                    push(room[kick], None)
                continue
            if len(data) < 4:
                continue
            target = struct.unpack_from("<i", data)[0]
            packet = struct.pack("<i", me) + data[4:]
            if me != 1:  # players only talk to the host
                push(room[1], packet)
                continue
            for peer, q in list(room.items()):
                if peer != 1 and (target == 0 or target == peer or (target < 0 and peer != -target)):
                    push(q, packet)
    except (ValueError, TypeError, AttributeError, asyncio.TimeoutError, websockets.ConnectionClosed):
        pass
    finally:
        room = rooms.get(code)
        if room is not None and me in room:
            if me == 1:  # host left: the room is over
                del rooms[code]
                for peer, q in room.items():
                    if peer != 1:
                        push(q, None)
            else:
                del room[me]
                push(room[1], json.dumps({"left": me}))
        push(queue, None)
        await task


async def main():
    async with websockets.serve(handle, "0.0.0.0", PORT, max_size=16384):
        print(f"Relay listening on port {PORT}", flush=True)
        await asyncio.Future()


if __name__ == "__main__":
    asyncio.run(main())
