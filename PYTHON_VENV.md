# Python Packaging and PEP 668

This image (`ghcr.io/fullaxx/ubdev`) installs a large set of Python packages from `requirements.txt` at build time (data-science/trading research, debugging tools like `pudb`/`gdbfrontend`, the web GUI stack, etc.). This document explains why that install goes into a virtual environment instead of the system Python, and the problem that avoids.

## The problem

Since Ubuntu 24.04 (Noble) / Debian 12, the system Python is marked as an **"externally managed environment"** per [PEP 668](https://peps.python.org/pep-0668/). A marker file at `/usr/lib/python3.*/EXTERNALLY-MANAGED` makes `pip install` refuse to run against the system interpreter:

```
error: externally-managed-environment

× This environment is externally managed
╰─> To install Python packages system-wide, try apt install
    python3-xyz, where xyz is the package you are trying to
    install.
```

This isn't a bug — it's intentional. On Debian/Ubuntu, `apt`/`dpkg` owns `/usr/lib/python3/dist-packages` and tracks exactly what's installed there as part of the OS package database. If `pip` is allowed to install or upgrade packages into that same location, it can silently overwrite files `dpkg` believes it owns, corrupt the package database's consistency, or break OS tools that depend on specific versions of those packages. PEP 668 exists specifically to stop `pip` from doing that by default.

## The anti-pattern this image used to use

The old approach simply deleted the marker file to get the old (dangerous) behavior back:

```dockerfile
rm /usr/lib/python3*/EXTERNALLY-MANAGED
pip3 install -r /install/requirements.txt
```

This "fixes" the error message, but it doesn't fix anything real — it just disables the safety check PEP 668 added and lets `pip` write into the system Python's `dist-packages` again, reintroducing exactly the risk the marker file exists to prevent. Note that unlike `ubrun`, this image also installs `build-essential`/`cmake`/`meson` and a full set of `-dev` headers for its own C/C++ development purposes — those are unrelated to this fix and stay as apt packages; only the Python package destination changes.

## The fix: a real virtual environment

`Dockerfile` now does this instead:

```dockerfile
ENV VIRTUAL_ENV=/opt/venv
ENV PATH="/opt/venv/bin:$PATH"
...
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      ... \
      python3-dev \
      python3-pip \
      python3-venv \
      ... && \
    python3 -m venv /opt/venv && \
    PIP_NO_CACHE_DIR=1 /opt/venv/bin/pip install -r /install/requirements.txt && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /var/tmp/* /tmp/*
```

- `python3-venv` provides the stdlib `venv` module; `python3-dev` provides the headers packages need to build C extensions (e.g. TA-Lib). This image already ships `build-essential`, so the toolchain itself was never the gap — just the missing Python headers and the venv.
- `python3 -m venv /opt/venv` (no `--system-site-packages`) creates an isolated interpreter and `site-packages` entirely under `/opt/venv` — it cannot write into `/usr/lib/python3/dist-packages` no matter what, so it's structurally incapable of touching anything `apt`/`dpkg` manages.
- `PIP_NO_CACHE_DIR=1` stops pip from keeping a copy of everything it downloads in `/root/.cache/pip`. Nothing would ever read that copy, since the packages are already installed in `/opt/venv`, but it would stay in the image layer: about 300 MB. It's an environment variable rather than `--no-cache-dir` because pip doesn't pass that flag on to the subprocess that fetches build tools for packages published only as source (e.g. `docopt`), and that subprocess still writes to the cache (about 1.2 MB). Set on this one command rather than as an `ENV`, it leaves pip's caching alone in running containers and in images built `FROM` this one.
- `ENV VIRTUAL_ENV` / `ENV PATH` make `/opt/venv/bin` the default `python3`/`pip3` everywhere: interactive shells, non-interactive `RUN`/`CMD` steps, and any downstream image built `FROM ghcr.io/fullaxx/ubdev` — no `source .../activate` required anywhere.
- The system Python's `EXTERNALLY-MANAGED` marker is left alone, exactly as PEP 668 intends.
- The separate `qlibc` build stage later in the Dockerfile is unrelated — it's a native C library installed via `./configure && make && make install`, not a Python package.

This mirrors the same convention used across the other `fullaxx` base images (`ubrun`, `brettdev`).

## Reference

[PEP 668 – Marking Python base environments as "externally managed"](https://peps.python.org/pep-0668/)
