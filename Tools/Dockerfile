ARG BASE=alpine:latest
FROM ${BASE}
ARG PYTHON=true
ARG NODE=false
ARG NATIVE=false
RUN set -eu; \
    set -- ca-certificates git bash; \
    if [ "$PYTHON" = true ]; then set -- "$@" python3 py3-pip; fi; \
    if [ "$NODE" = true ]; then set -- "$@" nodejs npm; fi; \
    if [ "$NATIVE" = true ]; then set -- "$@" build-base clang lld; fi; \
    if [ -f /etc/alpine-release ]; then apk add --no-cache "$@"; apk info -v > /packages.txt; \
    else apt-get update; apt-get install -y --no-install-recommends $(echo "$@" | sed 's/py3-pip/python3-pip/g;s/build-base/build-essential/g'); dpkg-query -W > /packages.txt; rm -rf /var/lib/apt/lists/*; fi
WORKDIR /workspace
RUN chown 1000:1000 /workspace
USER 1000:1000
CMD ["/bin/bash"]
