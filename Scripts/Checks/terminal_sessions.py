"""Exercise the app's generated shell commands against local PTYs on the Linux runner."""
import json
import os
import pty
import select
import signal
import subprocess
import sys
import tempfile
import time


def expect(fd, marker):
    deadline = time.monotonic() + 8
    output = b""
    while marker not in output:
        if not select.select([fd], [], [], max(0, deadline - time.monotonic()))[0]:
            raise TimeoutError(output)
        chunk = os.read(fd, 4096)
        if not chunk:
            raise EOFError(output)
        output += chunk


def connect(command):
    pid, fd = pty.fork()
    if pid == 0:
        os.execl("/bin/sh", "sh", "-c", command)
    os.set_inheritable(fd, False)
    return pid, fd


def check(fd, value, initialize=False):
    if initialize:
        expect(fd, b"fixture> ")
        os.write(fd, b"state=" + value + b"\r")
    os.write(fd, b'echo "state:$state:ok"\r')
    expect(fd, b"state:" + value + b":ok")


with tempfile.TemporaryDirectory() as home:
    os.environ.update(HOME=home, PS1="fixture> ", TERM="dumb")
    commands = json.loads(subprocess.check_output([sys.argv[1], "--shell-fixture"]))
    first, a = connect(commands["first"])
    check(a, b"one", True)
    second, b = connect(commands["second"])
    check(b, b"two", True)
    print("Simulating loss of the first client", flush=True)
    os.kill(first, signal.SIGKILL)
    os.close(a)
    os.waitpid(first, 0)
    names = subprocess.check_output(["/bin/sh", "-c", commands["list"]]).splitlines()
    assert sorted(names) == [b"first", b"second"]
    print("Reattaching to the first session", flush=True)
    resumed, a = connect(commands["resume"])
    check(a, b"one")
    check(b, b"two")
    for pid, fd in [(resumed, a), (second, b)]:
        print("Ending remote shell", pid, flush=True)
        os.write(fd, b"exit\r")
        os.waitpid(pid, 0)
        os.close(fd)
    print("Two independent terminals retained state after disconnect and reattach")
