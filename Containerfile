# Images that run Amiga software headless in FS-UAE or WinUAE, see README.md

# renovate: datasource=endoflife-date depName=fedora
ARG FEDORA_VERSION=45
# <OS>_PRS are merged on top of <OS>_COMMIT, <OS>_SOURCE holds the built OS
# renovate: datasource=git-refs depName=https://github.com/aros-development-team/AROS currentValue=master
ARG AROS_COMMIT=be55283a8995086aedb984e3090a6930ab579727
ARG AROS_PRS=""
ARG AROS_SOURCE=aros-build
# ApolloTeam-dev/ApolloOS is frozen with pull requests disabled, so ApolloOS comes from our fork
# renovate: datasource=git-refs depName=https://github.com/pulchart/ApolloOS currentValue=master
ARG APOLLOOS_COMMIT=65504d59762b03e8317a734beddea4140d768a0c
ARG APOLLOOS_PRS=""
ARG APOLLOOS_SOURCE=apolloos-build
# AmigaOS of the amigaos stage: 3.2.3 or 3.1
ARG AMIGAOS_VERSION=3.2.3
# the emulator the OS images build on, fsuae or winuae, and its stage or an amiga-<emulator> image
ARG EMULATOR=fsuae
ARG EMULATOR_IMAGE=${EMULATOR}
# FS-UAE from the upstream fs-uae-3 branch
ARG FSUAE_REPO=https://github.com/FrodeSolheim/fs-uae.git
# renovate: datasource=git-refs depName=https://github.com/FrodeSolheim/fs-uae currentValue=fs-uae-3
ARG FSUAE_COMMIT=50bb364c5463a8d2a9d9577a6a2611381de4be9d
# WinUAE from the upstream master branch
ARG WINUAE_REPO=https://github.com/tonioni/WinUAE.git
# renovate: datasource=git-refs depName=https://github.com/tonioni/WinUAE currentValue=master
ARG WINUAE_COMMIT=5d777c86541eb586f67b38df561b73b70ac54706

# the FS-UAE source; podman build --build-context fs-uae-source=<dir> takes
# <dir>/src instead
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS fs-uae-source

ARG FSUAE_REPO
ARG FSUAE_COMMIT
# hadolint ignore=DL3041
RUN dnf install -y git-core \
    && dnf clean all \
    && git clone -q "$FSUAE_REPO" /src \
    && git -C /src checkout -q "$FSUAE_COMMIT"


# FS-UAE built as RPM Fusion builds it, without JIT
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS fs-uae-build

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# hadolint ignore=DL3041
RUN dnf install -y \
        "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" \
        dnf-plugins-core \
    && dnf builddep -y --enablerepo=rpmfusion-free-source fs-uae \
    && dnf install -y git-core autoconf automake libtool gettext-devel \
    && dnf clean all

COPY --from=fs-uae-source /src /src
WORKDIR /src
RUN ./bootstrap \
    && CXXFLAGS="-O2" ./configure --disable-jit \
    && make -j"$(nproc)" \
    && strip fs-uae

# Xvfb, X tools, amitools and disk tools of both emulator images
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS base

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# hadolint ignore=DL3013,DL3041
RUN dnf install -y \
        xorg-x11-server-Xvfb xauth xdotool \
        python3 python3-pip python3-pyyaml python3-pillow \
        mtools dosfstools exfatprogs lhasa \
        procps-ng findutils \
    && pip install --no-cache-dir --root-user-action=ignore amitools \
    && dnf clean all \
    && rm -rf /root/.cache

ENV SDL_VIDEODRIVER=x11 \
    SDL_AUDIODRIVER=dummy

LABEL org.opencontainers.image.source="https://github.com/pulchart/container-amiga-fsuae" \
      org.opencontainers.image.url="https://github.com/pulchart/container-amiga-fsuae" \
      org.opencontainers.image.vendor="Jaroslav Pulchart" \
      org.opencontainers.image.licenses="NOASSERTION"


FROM base AS fsuae

# hadolint ignore=DL3041
RUN dnf install -y \
        "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" \
    && dnf install -y fs-uae \
    && dnf clean all

# the RPM Fusion package brings the libraries and data files, the build the program
COPY --from=fs-uae-build /src/fs-uae /usr/bin/fs-uae
ARG FSUAE_COMMIT
LABEL fsuae.commit="${FSUAE_COMMIT}"

ENV FSUAE_PCMCIA_HOTPLUG=1

LABEL org.opencontainers.image.title="amiga-fsuae" \
      org.opencontainers.image.description="FS-UAE, Xvfb, X tools, amitools and disk tools for headless Amiga tests"


# the WinUAE source; podman build --build-context winuae-source=<dir> takes
# <dir>/src instead
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS winuae-source

ARG WINUAE_REPO
ARG WINUAE_COMMIT
# hadolint ignore=DL3041
RUN dnf install -y git-core \
    && dnf clean all \
    && git clone -q "$WINUAE_REPO" /src \
    && git -C /src checkout -q "$WINUAE_COMMIT"


# the Unix port of WinUAE with SDL3, without the Qt UI and the PPC and FloppyBridge plugins
FROM registry.fedoraproject.org/fedora:${FEDORA_VERSION} AS winuae-build

# hadolint ignore=DL3041
RUN dnf install -y gcc-c++ cmake make pkgconf-pkg-config zlib-devel freetype-devel flac-devel \
        libpng-devel lua-devel SDL3-devel libpcap-devel alsa-lib-devel libmpeg2-devel mesa-libGL-devel \
    && dnf clean all

COPY --from=winuae-source /src /src
WORKDIR /build
RUN cmake -S /src -B . -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr \
        -DWINUAE_UNIX_WITH_QT_UI=OFF -DWINUAE_UNIX_WITH_PPC_QEMU=OFF -DWINUAE_UNIX_BUILD_QEMU_UAE_PLUGIN=OFF \
        -DWINUAE_UNIX_WITH_FLOPPYBRIDGE=OFF -DWINUAE_UNIX_BUILD_FLOPPYBRIDGE_PLUGIN=OFF \
        -DWINUAE_UNIX_BUNDLE_DRIVE_SOUNDS=OFF -DWINUAE_LUA_FETCH=OFF \
    && cmake --build . --target winuae_unix -j"$(nproc)" \
    && DESTDIR=/install cmake --install . --strip


FROM base AS winuae

# hadolint ignore=DL3041
RUN dnf install -y SDL3 alsa-lib flac-libs freetype libglvnd-glx libglvnd-opengl libmpeg2 libpcap libpng lua-libs \
    && dnf clean all

COPY --from=winuae-build /install /
ARG WINUAE_COMMIT
LABEL winuae.commit="${WINUAE_COMMIT}"

LABEL org.opencontainers.image.title="amiga-winuae" \
      org.opencontainers.image.description="WinUAE, Xvfb, X tools, amitools and disk tools for headless Amiga tests"


# host tools for the AROS and ApolloOS builds
FROM docker.io/library/ubuntu:22.04 AS os-build

# hadolint ignore=DL3008,DL3015
RUN apt-get update \
    && apt-get install -y autoconf automake bison byacc bzip2 ca-certificates cmake curl file \
       flex g++ gawk gcc gcc-multilib genisoimage git libc6-dev liblzo2-dev libpng-dev \
       libsdl1.2-dev libx11-dev libxcursor-dev libxext-dev libxxf86vm-dev make netpbm \
       python3 python3-mako python3-yaml unzip wget \
    && rm -rf /var/lib/apt/lists/*

COPY os-source.sh /usr/local/bin/os-source


FROM os-build AS aros-build

ARG AROS_REPO=https://github.com/aros-development-team/AROS.git
ARG AROS_COMMIT
ARG AROS_PRS

WORKDIR /usr/src/aros
RUN os-source "$AROS_REPO" "$AROS_COMMIT" "$AROS_PRS" /opt/aros-rom/source

WORKDIR /usr/src/build
RUN /usr/src/aros/configure --target=amiga-m68k --with-cpu=68040 \
    && make -j"$(nproc)" \
    && cp -a bin/amiga-m68k/AROS /opt/aros \
    && rm -r /opt/aros/Developer \
    && cp /usr/src/aros/LICENSE /usr/src/aros/ACKNOWLEDGEMENTS /opt/aros/ \
    && find /opt/aros -iname 'pfs3*-handler' -delete \
    && cp bin/amiga-m68k/gen/boot/aros-amiga-m68k-rom.bin bin/amiga-m68k/gen/boot/aros-amiga-m68k-ext.bin \
       /opt/aros-rom/


# AROS alone, what CI passes to the emulator images as AROS_SOURCE
FROM scratch AS aros-os

COPY --from=aros-build /opt/aros /opt/aros
COPY --from=aros-build /opt/aros-rom /opt/aros-rom

LABEL org.opencontainers.image.source="https://github.com/pulchart/container-amiga-fsuae"


FROM ${AROS_SOURCE} AS aros-files


# hadolint ignore=DL3006
FROM ${EMULATOR_IMAGE} AS aros

ARG EMULATOR
ARG AROS_COMMIT
ARG AROS_PRS

COPY --from=aros-files /opt/aros /opt/aros
COPY --from=aros-files /opt/aros-rom /opt/aros-rom

ENV AMIGA_SYSTEM=/opt/aros \
    AMIGA_KICKSTART=/opt/aros-rom/aros-amiga-m68k-rom.bin \
    AMIGA_KICKSTART_EXT=/opt/aros-rom/aros-amiga-m68k-ext.bin

LABEL org.opencontainers.image.title="amiga-${EMULATOR}-aros" \
      org.opencontainers.image.description="AROS m68k on amiga-${EMULATOR} for headless Amiga tests" \
      aros.commit="${AROS_COMMIT}" \
      aros.prs="${AROS_PRS}"


FROM aros AS aros-test

COPY boot-test.sh /usr/local/bin/boot-test
RUN boot-test


# AmigaOS stages take the install media from build context amigaos-media, see README.md

FROM base AS amigaos-3.2.3-install

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# hadolint ignore=DL3022
COPY --from=amigaos-media AmigaOS3.2/adf /tmp/adf
# hadolint ignore=DL3022
COPY --from=amigaos-media Update3.2.3 /tmp/update

WORKDIR /tmp/disk

RUN s=/opt/amigaos3.2.3 \
    && for f in /tmp/adf/{install3.2,workbench3.2,locale,extras3.2,classes3.2,fonts,storage3.2}.adf \
                /tmp/update/ADFs/{Update3.2.3,Classes3.2.3,DiskDoctor3.2.3,Extras3.2.3}.adf; do \
           xdftool "$f" unpack "$(basename "$f" .adf)" >/dev/null; \
       done \
    && rm -r {workbench3.2,extras3.2,classes3.2,fonts}/Disk.info workbench3.2/S/Startup-sequence \
    && mkdir -p "$s"/{Tools,System,Libs,Locale,Storage,Devs/Kickstarts} \
    && cp -r workbench3.2/. extras3.2/. classes3.2/. "$s/" \
    && cp -r fonts "$s/Fonts" \
    && cp install3.2/HDTools/HDToolBox* "$s/Tools/" \
    && cp install3.2/Installer "$s/System/" \
    && cp install3.2/Libs/{workbench,icon}.library "$s/Libs/" \
    && cp -r locale/Countries "$s/Locale/" \
    && cp storage3.2/{DataTypes,DOSDrivers,Keymaps,Monitors,Printers}.info "$s/Storage/" \
    && cp -r storage3.2/{Monitors,DOSDrivers} "$s/Storage/" \
    && cp -r storage3.2/{Classes,C,WBStartup} "$s/" \
    && cp -r storage3.2/LIBS/. "$s/Libs/" \
    && cp -r storage3.2/{Printers,Keymaps} "$s/Devs/" \
    && cp storage3.2/DefIcons/*.info storage3.2/Env-Archive/Pointer.prefs "$s/Prefs/Env-Archive/Sys/" \
    && cp storage3.2/Env-Archive/deficons.prefs "$s/Prefs/Env-Archive/" \
    && mkdir -p "$s/Prefs/Presets" && cp -r storage3.2/Presets/Pointers "$s/Prefs/Presets/" \
    && mkdir -p "$s/Prefs/Env-Archive/Versions" \
    && cp Update3.2.3/Update/Release "$s/Prefs/Env-Archive/Versions/" \
    && gzip -dc Update3.2.3/Update/Startup-HardDrive.Z >"$s/S/Startup-Sequence" \
    && gzip -dc Update3.2.3/Update/Startup-HardDrive_NOMEMFKICK.Z >"$s/S/Startup-Sequence_NOMEMFKICK" \
    && cp Update3.2.3/T/ed-backup "$s/T/" \
    && rm -r Update3.2.3/Update \
    && cp DiskDoctor3.2.3/C/{DAControl,DiskDoctor,Eval,Execute,List,MakeDir,Protect,SetPatch,Type} "$s/C/" \
    && cp DiskDoctor3.2.3/Devs/trackfile.device "$s/Devs/" \
    && find Update3.2.3 Classes3.2.3 Extras3.2.3 -name '*.Z' | while read -r f; do \
           t=$(sed 's|^[^/]*/||; s|^DEVS/|Devs/|; s|^LIBS/|Libs/|; s|^Classes/Datatypes/|Classes/DataTypes/|; s|\.Z$||' <<<"$f"); \
           mkdir -p "$(dirname "$s/$t")" && gzip -dc "$f" >"$s/$t" || exit 1; \
       done \
    && cp /tmp/update/ROMs/A1200.47.115.rom "$s/Devs/Kickstarts/A1200.rom" \
    && cp /tmp/update/ROMs/CDTVA500A600A2000.47.115.rom "$s/Devs/Kickstarts/A600.rom" \
    && tr -d '\r' </tmp/update/InstallCheck/AOS_FILES_MD5 | sed "s|  SYS:|  $s/|" | md5sum -c --quiet \
    && d=$(find "$s" | tr '[:upper:]' '[:lower:]' | sort | uniq -d) \
    && { [ -z "$d" ] || { echo "names that differ in case only: $d" >&2; exit 1; }; } \
    && { [ -z "$(find "$s" -iname 'pfs3*')" ] || { echo "AmigaOS has a PFS3 handler" >&2; exit 1; }; }


# Workbench 3.1 without L/PPaint, which is damaged on the disk
FROM base AS amigaos-3.1-install

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# hadolint ignore=DL3022
COPY --from=amigaos-media AmigaOS3.1 /tmp/amigaos

WORKDIR /opt/amigaos3.1

RUN mkdir L \
    && for e in C Classes Devs Expansion Libs Prefs Rexxc S System T Utilities WBStartup \
                Devs.info Expansion.info Prefs.info System.info Utilities.info WBStartup.info \
                L/aux-handler L/port-handler L/queue-handler; do \
           xdftool /tmp/amigaos/ADFs/wbench31.adf read "$e" "$e"; \
       done \
    && xdftool /tmp/amigaos/ADFs/install31.adf read Libs/68040.library Libs/68040.library \
    && mkdir Devs/Kickstarts && cp /tmp/amigaos/ROMs/kick40068.A1200 Devs/Kickstarts/A1200.rom \
    && cp /tmp/amigaos/ROMs/kick40063.A600 Devs/Kickstarts/A600.rom \
    && d=$(find . | tr '[:upper:]' '[:lower:]' | sort | uniq -d) \
    && { [ -z "$d" ] || { echo "names that differ in case only: $d" >&2; exit 1; }; } \
    && { [ -z "$(find . -iname 'pfs3*')" ] || { echo "AmigaOS has a PFS3 handler" >&2; exit 1; }; }


# hadolint ignore=DL3006
FROM amigaos-${AMIGAOS_VERSION}-install AS amigaos-files


# hadolint ignore=DL3006
FROM ${EMULATOR_IMAGE} AS amigaos

ARG EMULATOR
ARG AMIGAOS_VERSION
COPY --from=amigaos-files /opt/amigaos${AMIGAOS_VERSION} /opt/amigaos${AMIGAOS_VERSION}

ENV AMIGA_SYSTEM=/opt/amigaos${AMIGAOS_VERSION} \
    AMIGA_KICKSTART=/opt/amigaos${AMIGAOS_VERSION}/Devs/Kickstarts/A1200.rom

LABEL org.opencontainers.image.title="amiga-${EMULATOR}-amigaos" \
      org.opencontainers.image.description="AmigaOS ${AMIGAOS_VERSION} on amiga-${EMULATOR} for headless Amiga tests, local only" \
      amigaos.version="${AMIGAOS_VERSION}"


FROM amigaos AS amigaos-test

COPY boot-test.sh /usr/local/bin/boot-test
RUN boot-test


# ApolloOS for UAE, configured as its BuildApolloOS_UAE workflow
FROM os-build AS apolloos-build

ARG APOLLOOS_REPO=https://github.com/pulchart/ApolloOS.git
ARG APOLLOOS_COMMIT
ARG APOLLOOS_PRS

WORKDIR /usr/src/apolloos
RUN os-source "$APOLLOOS_REPO" "$APOLLOOS_COMMIT" "$APOLLOOS_PRS" /opt/apolloos-rom/source \
    && . ./make_dist_config.sh \
    && ./configure "--enable-dist-name=${DISTRONAME}" "--enable-dist-version=${DISTROVERSION}" \
       --target=amiga-m68k --with-optimization=-O2 --with-aros-prefs=classic \
       --with-resolution=640x256x4 --with-cpu=68040 --disable-mmu --with-nonvampire-support \
    && make -j"$(nproc)" compiler \
    && make -j"$(nproc)" \
    && cp -a bin/amiga-m68k/AROS /opt/apolloos \
    && rm -r /opt/apolloos/Developer \
    && cp LICENSE ACKNOWLEDGEMENTS /opt/apolloos/ \
    && find /opt/apolloos -iname 'pfs3*-handler' -delete \
    && cp bin/amiga-m68k/gen/boot/aros-amiga-m68k-rom.bin bin/amiga-m68k/gen/boot/aros-amiga-m68k-ext.bin \
       /opt/apolloos-rom/


# ApolloOS alone, what CI passes to the emulator images as APOLLOOS_SOURCE
FROM scratch AS apolloos-os

COPY --from=apolloos-build /opt/apolloos /opt/apolloos
COPY --from=apolloos-build /opt/apolloos-rom /opt/apolloos-rom

LABEL org.opencontainers.image.source="https://github.com/pulchart/container-amiga-fsuae"


FROM ${APOLLOOS_SOURCE} AS apolloos-files


# hadolint ignore=DL3006
FROM ${EMULATOR_IMAGE} AS apolloos

ARG EMULATOR
ARG APOLLOOS_COMMIT
ARG APOLLOOS_PRS

COPY --from=apolloos-files /opt/apolloos /opt/apolloos
COPY --from=apolloos-files /opt/apolloos-rom /opt/apolloos-rom

ENV AMIGA_SYSTEM=/opt/apolloos \
    AMIGA_KICKSTART=/opt/apolloos-rom/aros-amiga-m68k-rom.bin \
    AMIGA_KICKSTART_EXT=/opt/apolloos-rom/aros-amiga-m68k-ext.bin \
    AMIGA_HD_CONTROLLER=uae

LABEL org.opencontainers.image.title="amiga-${EMULATOR}-apolloos" \
      org.opencontainers.image.description="ApolloOS on amiga-${EMULATOR} for headless Amiga tests" \
      apolloos.commit="${APOLLOOS_COMMIT}" \
      apolloos.prs="${APOLLOOS_PRS}"


FROM apolloos AS apolloos-test

COPY boot-test.sh /usr/local/bin/boot-test
RUN boot-test
