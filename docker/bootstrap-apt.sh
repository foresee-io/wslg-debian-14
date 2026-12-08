#!/bin/sh
# Configure Debian sources and bootstrap CA trust from the selected repository.
set -eu
rm -f /etc/apt/apt.conf.d/docker-*
sh /usr/local/bin/configure-apt-sources

needs_https_bootstrap=false
if [ ! -s /etc/ssl/certs/ca-certificates.crt ]; then
    case "${DEBIAN_MIRROR:-} ${DEBIAN_SECURITY_MIRROR:-}" in
        *https://*) needs_https_bootstrap=true ;;
    esac
fi

if [ "$needs_https_bootstrap" = true ]; then
    # Debian's signed Release files still authenticate this first APT pass.
    # The temporary TLS exception ends as soon as ca-certificates is installed.
    apt-get -o APT::Update::Error-Mode=any \
        -o Acquire::https::Verify-Peer=false \
        -o Acquire::https::Verify-Host=false update
    apt-get -o Acquire::https::Verify-Peer=false \
        -o Acquire::https::Verify-Host=false \
        install -y --no-install-recommends ca-certificates
    apt-get -o APT::Update::Error-Mode=any update
else
    apt-get -o APT::Update::Error-Mode=any update
    apt-get install -y -q --no-install-recommends ca-certificates
fi
