#!/usr/bin/env python3
"""Drive a command through a PTY, typing lines from stdin with short pauses.

Used by the asciinema recording scripts so sqlite3 runs as an interactive
session (with its real prompt and echoed input) while remaining reproducible.
"""
import argparse
import fcntl
import os
import pty
import select
import struct
import sys
import termios
import time


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--delay", type=float, default=0.45, help="delay after each line")
    parser.add_argument("--startup", type=float, default=0.6, help="delay before the first line")
    parser.add_argument("--cols", type=int, default=110)
    parser.add_argument("--rows", type=int, default=30)
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    command = args.command
    if command and command[0] == "--":
        command = command[1:]
    if not command:
        parser.error("a command is required after --")

    lines = [line.rstrip("\n") for line in sys.stdin if line.strip()]

    master, slave = pty.openpty()
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", args.rows, args.cols, 0, 0))

    pid = os.fork()
    if pid == 0:
        try:
            os.close(master)
            os.setsid()
            fcntl.ioctl(slave, termios.TIOCSCTTY, 0)
            os.dup2(slave, 0)
            os.dup2(slave, 1)
            os.dup2(slave, 2)
            if slave > 2:
                os.close(slave)
            os.environ["COLUMNS"] = str(args.cols)
            os.environ["LINES"] = str(args.rows)
            os.environ["TERM"] = os.environ.get("TERM", "xterm-256color")
            os.execvp(command[0], command)
        finally:
            os._exit(127)

    os.close(slave)

    out = sys.stdout.buffer
    pending = list(lines)
    next_send = time.time() + args.startup
    done_at = None

    while True:
        now = time.time()
        if pending and now >= next_send:
            line = pending.pop(0)
            os.write(master, (line + "\n").encode())
            next_send = time.time() + args.delay
        timeout = max(0.0, min(0.05, next_send - time.time())) if pending else 0.05
        ready, _, _ = select.select([master], [], [], timeout)
        if ready:
            try:
                data = os.read(master, 65536)
            except OSError:
                data = b""
            if data:
                out.write(data)
                out.flush()
            else:
                break
        if not pending:
            if done_at is None:
                done_at = time.time() + 0.3
            if time.time() >= done_at:
                try:
                    pid_done, _ = os.waitpid(pid, os.WNOHANG)
                except ChildProcessError:
                    break
                if pid_done == pid:
                    # Drain any remaining output before exiting
                    while True:
                        ready, _, _ = select.select([master], [], [], 0.05)
                        if not ready:
                            break
                        try:
                            data = os.read(master, 65536)
                        except OSError:
                            data = b""
                        if not data:
                            break
                        out.write(data)
                        out.flush()
                    break

    try:
        os.waitpid(pid, 0)
    except ChildProcessError:
        pass
    os.close(master)


if __name__ == "__main__":
    main()
