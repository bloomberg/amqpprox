# buildfiles: vcpkg Edition

This provides a set of buildfiles using the [vcpkg](https://vcpkg.io) system in
order to build the dependencies of amqpprox. The primary dependencies are
boost, gtest, OpenSSL and protobuf. These are listed in the `vcpkg.json` at the
root of the repository, and are built during `make init`.

`make setup` clones and bootstraps vcpkg into the build directory. Set
`VCPKG_ROOT` beforehand to reuse an existing checkout instead, or
`VCPKG_REPOSITORY` to clone it from a mirror. A reused checkout is never
updated for you, so `git fetch` it yourself after the baseline below moves.

We default the Docker based build to a clang base image, but this is
configurable through the `BUILD_DOCKERFILE` environment variable.

## Pinned dependencies

To keep the supply chain reproducible (and to satisfy the OpenSSF Scorecard
`Pinned-Dependencies` check), the build tooling installed here is pinned:

- `builtin-baseline` in `vcpkg.json` pins the whole dependency graph to one
  commit of the vcpkg registry, so the same versions resolve every time.
- Base images in the `*.Dockerfile`s are pinned by digest.
- Python tooling is installed with `pip install --require-hashes` from
  `integration-requirements.txt`.
- The Rust performance tester is built in a separate `rust` stage of
  `integration.Dockerfile` using `cargo build --locked`.

Dependabot (`.github/dependabot.yml`) raises monthly PRs to bump these pins:
one grouped PR per ecosystem for minor/patch updates, and a separate PR for
each major update, which may need code changes. It has no vcpkg support, so
`builtin-baseline` is the one pin that has to be moved by hand:

```
git -C "$VCPKG_ROOT" fetch origin
git -C "$VCPKG_ROOT" rev-parse origin/master
```

To change a Python dependency by hand, edit the matching `.in` file and
regenerate the lock file with hashes:

```
uv pip compile --generate-hashes --universal --python-version 3.12 \
    integration-requirements.in -o integration-requirements.txt
```
