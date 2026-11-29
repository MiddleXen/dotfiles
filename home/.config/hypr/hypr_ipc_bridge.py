#!/usr/bin/env python3
import asyncio
import glob
import os
import re
import signal
import sys

def get_socket_paths():
    r = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    dirs = glob.glob(f"{r}/hypr/*")
    if not dirs:
        sys.exit(1)
    sock_dir = dirs[0]
    return f"{sock_dir}/.socket.sock", f"{sock_dir}/.socket.orig.sock"

REAL_SOCK, ORIG_SOCK = get_socket_paths()

def translate(data: bytes) -> bytes:
    try:
        text = data.decode("utf-8", errors="ignore")
        # Replace workspace dispatcher
        text = re.sub(
            r"dispatch (?:workspace|focusworkspaceoncurrentmonitor) (\d+)",
            r"dispatch hl.dsp.focus({ workspace = \1 })",
            text
        )
        return text.encode("utf-8")
    except Exception:
        return data

async def handle_client(client_reader, client_writer):
    try:
        remote_reader, remote_writer = await asyncio.open_unix_connection(ORIG_SOCK)
    except Exception:
        client_writer.close()
        await client_writer.wait_closed()
        return

    async def forward_client_to_remote():
        try:
            while True:
                data = await client_reader.read(4096)
                if not data:
                    break
                data = translate(data)
                remote_writer.write(data)
                await remote_writer.drain()
        except Exception:
            pass
        finally:
            remote_writer.close()

    async def forward_remote_to_client():
        try:
            while True:
                data = await remote_reader.read(4096)
                if not data:
                    break
                client_writer.write(data)
                await client_writer.drain()
        except Exception:
            pass
        finally:
            client_writer.close()

    await asyncio.gather(forward_client_to_remote(), forward_remote_to_client())

def cleanup():
    if os.path.exists(ORIG_SOCK):
        if os.path.exists(REAL_SOCK):
            os.remove(REAL_SOCK)
        os.rename(ORIG_SOCK, REAL_SOCK)

async def main():
    if not os.path.exists(ORIG_SOCK):
        if os.path.exists(REAL_SOCK):
            os.rename(REAL_SOCK, ORIG_SOCK)

    server = await asyncio.start_unix_server(handle_client, path=REAL_SOCK)

    loop = asyncio.get_running_loop()
    for sig in (signal.SIGINT, signal.SIGTERM):
        loop.add_signal_handler(sig, lambda: sys.exit(0))

    try:
        async with server:
            await server.serve_forever()
    finally:
        cleanup()

if __name__ == "__main__":
    try:
        asyncio.run(main())
    finally:
        cleanup()
