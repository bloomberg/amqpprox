# Build the Rust performance tester in its own stage so the final image does
# not need a toolchain installed via `curl | sh`.
FROM rust:1.100-slim-bookworm@sha256:7c7d4eb4d05b7781187a327809466cfddf29753f6defdc3d19a0e291951b7a37 AS perf_tester_build
COPY tests/performance_tester /perf_tester
RUN cargo build --release --locked --manifest-path /perf_tester/Cargo.toml

FROM ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd AS amqpprox_build

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    cmake \
    curl \
    g++ \
    git \
    ninja-build \
    perl \
    pkg-config \
    tar \
    unzip \
    zip \
    && rm -rf /var/lib/apt/lists/*

ENV BUILDDIR=/build
ENV VCPKG_ROOT=/build/vcpkg

COPY . /source
WORKDIR /source
RUN make setup && make init && make

FROM rabbitmq:4.4.2@sha256:adbc4978c0a963c7318bae4ba862473c9ed50d0383c647d27ee22de5af5e13e8

ENV DEBIAN_FRONTEND=noninteractive

# Install dependencies for integration tests
RUN apt-get update && apt-get dist-upgrade -y && \
    apt-get install -y curl make npm python3 python3-pip python3-venv
COPY buildfiles/vcpkg/integration-requirements.txt /tmp/
# Use a venv so the hash-pinned versions don't clash with Debian-installed
# Python packages (e.g. python3-yaml) pulled in by the apt dependencies above.
RUN python3 -m venv /opt/venv && \
    /opt/venv/bin/pip install --require-hashes -r /tmp/integration-requirements.txt
ENV PATH="/opt/venv/bin:${PATH}"

# Configure RabbitMQ for tests: enable file logging, disable prometheus
# (prometheus plugin binds a fixed port, conflicts when running multiple nodes)
RUN mkdir -p /etc/rabbitmq /tmp/logs && \
    printf 'log.file.level = info\nprometheus.tcp.port = 0\n' > /etc/rabbitmq/rabbitmq.conf && \
    /opt/rabbitmq/sbin/rabbitmq-plugins disable --offline rabbitmq_prometheus

EXPOSE 15800
EXPOSE 15801

COPY . /source
WORKDIR /source/tests/acceptance/integration
RUN npm ci
WORKDIR /source

COPY --from=amqpprox_build /build/bin /build/bin
COPY --from=perf_tester_build /perf_tester/target/release/amqpprox_perf_tester /usr/local/bin/
ENV PERF_TESTER_BIN=/usr/local/bin/amqpprox_perf_tester
ENV ROBOT_SOURCE_DIR=/source/tests/acceptance ROBOT_BINARY_DIR=/opt/rabbitmq/sbin
ENV AMQPPROX_BIN_DIR=/build/bin
ENV NODE_OPTIONS=--dns-result-order=ipv4first
