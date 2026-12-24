#!/usr/bin/env python3
"""Drive a full-screen TUI through a PTY, sending timed key presses.

Reads a simple script from stdin: one step per line as "<delay> <keys>".
`<keys>` uses Python unicode_escape syntax, so arrows are written as
`\\x1b[B` / `\\x1b[A` / `\\x1b[C` / `\\x1b[D`, enter as `\\r`, escape as
`\\x1b`. The child's output is relayed to stdout for asciinema to record.
"""
import argparse
import codecs
import fcntl
import os
import pty
import select
import signal
import struct
import sys
import termios
import time


def read_steps():
    steps = []
    for raw in sys.stdin:
        line = raw.rstrip("\n")
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        delay, _, keys = line.partition(" ")
        delay = float(delay)
        data = codecs.decode(keys, "unicode_escape").encode("latin1") if keys else b""
        steps.append((delay, data))
    return steps


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--cols", type=int, default=110)
    parser.add_argument("--rows", type=int, default=30)
    parser.add_argument("--startup", type=float, default=1.2)
    parser.add_argument("--tail", type=float, default=2.0)
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    command = args.command
    if command and command[0] == "--":
        command = command[1:]
    if not command:
        parser.error("a command is required after --")

    steps = read_steps()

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
            os.environ["TERM"] = "xterm-256color"
            os.environ["COLUMNS"] = str(args.cols)
            os.environ["LINES"] = str(args.rows)
            os.execvp(command[0], command)
        finally:
            os._exit(127)

    os.close(slave)
    out = sys.stdout.buffer
    next_at = time.time() + args.startup
    step_index = 0
    done_at = None

    def terminate_child():
        try:
            os.kill(pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        try:
            os.waitpid(pid, 0)
        except ChildProcessError:
            pass

    try:
        while True:
            now = time.time()
            if step_index < len(steps) and now >= next_at:
                _delay, data = steps[step_index]
                step_index += 1
                if data:
                    try:
                        os.write(master, data)
                    except OSError:
                        break
                if step_index < len(steps):
                    next_at = now + steps[step_index][0]
                else:
                    done_at = now + args.tail
                continue

            timeout = 0.05
            if step_index < len(steps):
                timeout = max(0.0, min(0.05, next_at - time.time()))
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

            if done_at is not None and time.time() >= done_at:
                break
    finally:
        terminate_child()
        try:
            os.close(master)
        except OSError:
            pass


if __name__ == "__main__":
    main()
