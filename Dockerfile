# ------------------------------------------------------------------------------
# Pull base image
FROM ubuntu:noble
LABEL author="Brett Kuskie <fullaxx@gmail.com>"

# ------------------------------------------------------------------------------
# Set environment variables
ENV DEBIAN_FRONTEND=noninteractive
ENV QLIBCVERS="2.5.1"
ENV QLIBCURL="https://github.com/wolkykim/qlibc/archive/refs/tags/v${QLIBCVERS}.tar.gz"
ENV VIRTUAL_ENV=/opt/venv
ENV PATH="/opt/venv/bin:$PATH"
ENV GOPATH="/opt/go"
ENV GOBIN="/opt/go/bin"
ENV GOMODCACHE="/opt/go/pkg/mod"
ENV GOCACHE="/opt/go/cache"
ENV PATH="/opt/go/bin:/usr/local/go/bin:${PATH}"

# ------------------------------------------------------------------------------
# Prepare Python requirements.txt and scripts
COPY requirements.txt /install/requirements.txt
COPY scripts /install/scripts

# ------------------------------------------------------------------------------
# Create a docker image suitable for development
# libpcap0.8-dbg is not available in jammy
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      calc \
      bash-completion \
      build-essential \
      ca-certificates \
      cgdb \
      cmake \
      curl \
      doxygen \
      dtach \
      file \
      gdb \
      git \
      hping3 \
      iproute2 \
      iputils-ping \
      jq \
      less \
      libcurl4-openssl-dev \
      libevent-dev \
      libgcrypt20-dev \
      libhiredis-dev \
      libmicrohttpd-dev \
      libnet1-dev libnet1-dbg \
      libpcap-dev \
      libsqlite3-dev \
      libssl-dev \
      libwebsockets-dev \
      libxml2-dev \
      libzmq3-dev \
      lbzip2 \
      lrzip \
      lsof \
      meson \
      nano \
      net-tools \
      openssh-client \
      pbzip2 \
      pcaputils \
      pigz \
      pixz \
      plzip \
      pv \
      python3-dev \
      python3-pip \
      python3-venv \
      rsync \
      run-one \
      screen \
      silversearcher-ag \
      sqlite3 \
      sshfs \
      supervisor \
      tcpdump \
      tmux \
      tree \
      tshark \
      unzip \
      vim-tiny \
      wget \
      xxd \
      xxhash \
      zip \
      zlib1g-dev \
      zstd libzstd-dev && \
    python3 -m venv /opt/venv && \
    /opt/venv/bin/pip install -r /install/requirements.txt && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* /var/tmp/* /tmp/*

# ------------------------------------------------------------------------------
# Install qlibc
RUN cd /tmp && \
    curl -L ${QLIBCURL} -o qlibc-${QLIBCVERS}.tar.gz && \
    tar xf qlibc-${QLIBCVERS}.tar.gz && cd qlibc-${QLIBCVERS} && \
    ./configure --prefix=/usr --libdir=/usr/lib64 && make && make install && \
    cd src && doxygen doxygen.conf && mkdir /usr/share/doc/qlibc-${QLIBCVERS} && \
    cd /tmp && cp -r qlibc-${QLIBCVERS}/doc/html /usr/share/doc/qlibc-${QLIBCVERS}/ && \
    rm -rf qlibc-${QLIBCVERS} qlibc-${QLIBCVERS}.tar.gz && \
    ldconfig

# ------------------------------------------------------------------------------
# Install golang
RUN /install/scripts/add_golang.sh

# ------------------------------------------------------------------------------
# Install Go developer tools
RUN /install/scripts/add_golang_tools.sh

# ------------------------------------------------------------------------------
# Pre-stage the Go module cache (mirrors the pip pre-staging above)
COPY go.mod go.sum /install/
RUN cd /install && go mod download

# ------------------------------------------------------------------------------
# Lock Go to fully offline operation now that toolchain/tools/cache are staged.
# Deliberately NOT set earlier: GOPROXY=off would break the network-dependent
# RUN steps above if set that early.
ENV GOTOOLCHAIN="local"
ENV GOFLAGS="-mod=readonly"
ENV GOPROXY="off"

# ------------------------------------------------------------------------------
# Define default command
CMD ["/bin/bash"]
