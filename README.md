# container-amiga-fsuae

Container images that run Amiga software headless in FS-UAE or WinUAE, for tests in CI and locally, such as those of fat95, pfs3aio and cfd. The image brings the emulator, the OS and the host tools to make and check disk images; the test brings the software it built and its steps.

## Images

On GHCR and Docker Hub, same tags and digests.

| image | tag | contents |
|---|---|---|
| `pulchart/amiga-fsuae` | `<fsuae version>`, e.g. `3.2.35` | Fedora, FS-UAE, Xvfb, xauth, xdotool, amitools, PyYAML, Pillow, mtools, dosfstools, exfatprogs, lhasa |
| | `<fsuae version>-<build date>`, e.g. `3.2.35-20261119` | one build |
| | `latest` | newest build |
| `pulchart/amiga-fsuae-aros` | `<AROS commit date>`, e.g. `20261121` | `amiga-fsuae` and AROS m68k in `/opt/aros`, ROM in `/opt/aros-rom` |
| | `<AROS commit date>-<build date>`, e.g. `20261121-20261121` | one build |
| | `latest` | newest build |
| `pulchart/amiga-fsuae-apolloos` | `<ApolloOS commit date>`, e.g. `20261010` | `amiga-fsuae` and ApolloOS for UAE in `/opt/apolloos`, ROM in `/opt/apolloos-rom` |
| | `<ApolloOS commit date>-<build date>`, e.g. `20261010-20261121` | one build |
| | `latest` | newest build |
| `pulchart/amiga-winuae` | `<WinUAE version>`, e.g. `6.1.0`, and as above | Fedora, the Unix port of WinUAE, and the tools of `amiga-fsuae` |
| `pulchart/amiga-winuae-aros` | as `amiga-fsuae-aros` | `amiga-winuae` and the AROS of `amiga-fsuae-aros` |
| `pulchart/amiga-winuae-apolloos` | as `amiga-fsuae-apolloos` | `amiga-winuae` and the ApolloOS of `amiga-fsuae-apolloos` |

```sh
podman pull ghcr.io/pulchart/amiga-fsuae-aros:20261121-20261121
podman pull docker.io/pulchart/amiga-fsuae-aros:20261121-20261121
```

Pin CI to a tag with a build date. GHCR keeps the newest 10 versions of each image, Docker Hub keeps every copied tag. The labels `fedora.version`, `fsuae.version` or `winuae.version`, `amitools.version`, `build.date` and `org.opencontainers.image.revision` show what an image holds. An OS image adds `<os>.commit`, `<os>.prs`, `<os>.version` with the commit date and `<os>.build`:

```sh
podman image inspect ghcr.io/pulchart/amiga-fsuae-aros:latest --format '{{json .Labels}}'
```

An OS image names its system directory in `AMIGA_SYSTEM` and its ROM in `AMIGA_KICKSTART`, plus `AMIGA_KICKSTART_EXT` when the ROM has a second half, so a test needs no OS specific paths. A test disk goes on the controller in `AMIGA_HD_CONTROLLER`, `ide0` when it is not set. ApolloOS finds IDE only on Apollo boards, so the ApolloOS images set `uae`. The OS images have no PFS3 handler, so a PFS3 handler under test is the only one.

## Versions

`FEDORA_VERSION`, `AROS_COMMIT`, `APOLLOOS_COMMIT`, `FSUAE_COMMIT` and `WINUAE_COMMIT` are pinned in the `Containerfile`. Renovate keeps one pull request with all updates and refreshes it daily between 4 and 8 UTC. The commits follow `master` of AROS, `master` of our ApolloOS fork, `fs-uae-3` of FS-UAE and `master` of WinUAE. Fedora releases come from endoflife.date, so no prerelease.

FS-UAE (RPM Fusion) and amitools (PyPI) take their newest release at every build. Tags and labels come from the versions found in the image.

The `fs-uae` program itself is built from [FrodeSolheim/fs-uae](https://github.com/FrodeSolheim/fs-uae) at `FSUAE_COMMIT`, branch `fs-uae-3`. It has uaelib function 120 ([#398](https://github.com/FrodeSolheim/fs-uae/pull/398)), which takes the PCMCIA card out of the slot and puts it back from the Amiga side, so a test can keep the slot empty, and the serial timer fix ([#399](https://github.com/FrodeSolheim/fs-uae/pull/399)). In cycle exact mode every character written to the serial port queued another timer event, so debug output filled the event queue and could drop an INTENA write, which hangs the emulated system. The images set `FSUAE_PCMCIA_HOTPLUG=1` and the label `fsuae.commit`. Locally, `podman build --build-context fs-uae-source=<dir>` builds `<dir>/src` instead of the commit.

WinUAE builds from [tonioni/WinUAE](https://github.com/tonioni/WinUAE) at `WINUAE_COMMIT`, branch `master`. It has uaelib function 120 as in FS-UAE ([#737](https://github.com/tonioni/WinUAE/pull/737)) and serial output to a file ([#738](https://github.com/tonioni/WinUAE/pull/738)). The Unix port is built with SDL3, without the Qt UI and the PPC and FloppyBridge plugins. The images set the label `winuae.commit`. Locally, `podman build --build-context winuae-source=<dir>` builds `<dir>/src` instead of the commit.

AROS and ApolloOS build from source at their commit, with the pull requests in `AROS_PRS` and `APOLLOOS_PRS` merged on top. Each pull request is pinned to a prefix of its head commit as `<number>:<head commit prefix>`, so a pull request that moved stops the build until its pin is updated. `os-source.sh` does the fetch and the merges.

[ApolloTeam-dev/ApolloOS](https://github.com/ApolloTeam-dev/ApolloOS) is frozen and has pull requests disabled until a new ApolloOS R10 repository replaces it. ApolloOS therefore builds from `master` of our fork [pulchart/ApolloOS](https://github.com/pulchart/ApolloOS), which is the frozen `master` with pull requests 163 to 167 merged.

A build takes the OS from an earlier image of the pull request or from the released `latest` when its `<os>.build` label matches the hash of the build stages, the commit, the pull requests and `os-source.sh`, so an OS builds only when one of them changes. Locally, `podman build --build-arg AROS_SOURCE=<image>` or `APOLLOOS_SOURCE=<image>` takes the OS from that image without the label check.

## Use

```sh
podman run --rm -v "$PWD:/work" -w /work ghcr.io/pulchart/amiga-fsuae-aros:20261121-20261121 \
    xvfb-run -a fs-uae run.fs-uae
```

```yaml
jobs:
  test:
    runs-on: ubuntu-24.04
    container: ghcr.io/pulchart/amiga-fsuae-aros:20261121-20261121
```

WinUAE takes a `.uae` configuration with `-f` and `use_gui=no`. Set `HOME` and `WINUAE_INI` to a new directory, so no `default.uae` or host settings get in. A PCMCIA IDE card is `pcmcia=true`, `pcmciaide_rom_file=:ENABLED`, `pcmciaide_rom_options=inserted=true` and a `hardfile2` on controller `ide0_pcmciaide`. Serial output to a file is `unix.serial_port=<file>`. `boot-test.sh` writes a whole configuration for either emulator.

FS-UAE names directory drives after their slot (`hard_drive_0` is `DH0:`), so partitions on test disks need other names. Stop the emulator with SIGTERM and wait for it to exit, or its last disk writes are lost.

A requester stops a headless run until it is answered. `xdotool key super+v` sends left Amiga V, which picks its left gadget. `python3 -c 'from PIL import ImageGrab; ImageGrab.grab(xdisplay="").save("screen.png")'` shows where a stalled run stopped.

## Build

```sh
podman build --target fsuae -t amiga-fsuae .
podman build --target aros -t amiga-fsuae-aros .
podman build --target aros-test .    # boots AROS, fills an RDB disk, answers a requester, takes a screenshot
podman build --target apolloos -t amiga-fsuae-apolloos .
podman build --target apolloos-test .
podman build --target winuae -t amiga-winuae .
podman build --target aros --build-arg EMULATOR=winuae -t amiga-winuae-aros .
podman build --target aros-test --build-arg EMULATOR=winuae .
```

The `<os>-test` stages run `boot-test.sh`, which takes the emulator the image has.

| workflow | when | does |
|---|---|---|
| `Images` | pull request | lint; when it changes the `Containerfile`, `os-source.sh`, `boot-test.sh` or `images.yml`, jobs `fsuae` and `winuae` build the emulator images while `os-aros` and `os-apolloos` take each OS from an earlier image or build it once, then `assemble` puts each OS on each emulator and runs its test stage, a fork builds the OS there itself; a pull request from this repository pushes the images to their `-pr` packages as `pr-<number>` and attests them; job `images` is the required check |
| | pull request from this repository merged into `master` | copies the tested `pr-<number>` images to the release tags when it changed the `Containerfile`, `os-source.sh` or `images.yml`, same digests, keeps 10 versions |
| | pull request closed | deletes its `pr-<number>` images |
| | manual or weekly on `master` | builds and tests as a pull request, pushes as `run-<id>`, copies those images to the release tags when all passed and deletes the `run-<id>` images, e.g. for a newer FS-UAE without a pull request; the weekly run takes in the Fedora package updates |
| `Copy to Docker Hub` | manual, owner, `master` | copies `latest` and the version tags with `skopeo sync`, lists each tag as copied, unchanged or differs in the job summary and fails on differs; the only user of the Docker Hub token |

Stage `base` holds the tools of both emulator images, `fsuae` and `winuae` add the emulators. The AROS and ApolloOS images build on the emulator in `EMULATOR`, `fsuae` or `winuae`, which also names them; CI sets `EMULATOR_IMAGE` to the emulator image of the run. `aros-os` and `apolloos-os` hold an OS alone; CI builds one only when no earlier image has a matching `<os>.build`, and both emulators take the same OS. `.github/scripts/publish.sh` copies tested images to the release tags and `.github/scripts/delete-pr-images.sh` deletes the tested images.

The release images are the ones the pull request tested, so a pull request must be up to date with `master` before it merges.

Check where an image was built:

```sh
gh attestation verify oci://ghcr.io/pulchart/amiga-fsuae-aros:20261121-20261121 -R pulchart/container-amiga-fsuae
```

## AmigaOS, local only

AmigaOS is not free, so the `amigaos` stage is built locally from own install media and never pushed. The `amigaos-media` build context holds `AmigaOS3.2/adf`, `Update3.2.3` and `AmigaOS3.1`:

```sh
podman build --build-context amigaos-media=/opt/AmigaOS --target amigaos -t localhost/amiga-fsuae-amigaos:3.2.3 .
podman build --build-context amigaos-media=/opt/AmigaOS --target amigaos --build-arg AMIGAOS_VERSION=3.1 -t localhost/amiga-fsuae-amigaos:3.1 .
podman build --build-context amigaos-media=/opt/AmigaOS --target amigaos-test --build-arg AMIGAOS_VERSION=3.1 .
podman build --build-context amigaos-media=/opt/AmigaOS --target amigaos --build-arg EMULATOR=winuae -t localhost/amiga-winuae-amigaos:3.2.3 .
```

`amigaos-3.2.3` installs 3.2 from its ADFs as its Installer does with the 3.2.3 ROM, then Update 3.2.3, and checks the result against the MD5 list of the update's InstallCheck. `amigaos-3.1` is the Workbench 3.1 disk without its damaged `L/PPaint` drawer, plus `68040.library`. Both hold the A1200 and the A600 ROM as `Devs/Kickstarts/A1200.rom` and `A600.rom`, as the installed system is the same for both models; `AMIGA_KICKSTART` names the A1200 one. `AMIGAOS_VERSION` picks which one the `amigaos` stage takes, 3.2.3 by default.

## Licenses

The build recipes are MPL-2.0 (`LICENSE`). The software in the images keeps its own license.

| component | license | source |
|---|---|---|
| FS-UAE | GPL-2.0-or-later | [fs-uae.net](https://fs-uae.net), RPM Fusion source package; the program from [FrodeSolheim/fs-uae](https://github.com/FrodeSolheim/fs-uae) at `fsuae.commit` |
| WinUAE | GPL-2.0 | [tonioni/WinUAE](https://github.com/tonioni/WinUAE) at `winuae.commit` |
| AROS | AROS Public License | [aros-development-team/AROS](https://github.com/aros-development-team/AROS) at `aros.commit` with `aros.prs` |
| ApolloOS | AROS Public License | [pulchart/ApolloOS](https://github.com/pulchart/ApolloOS), a fork of the frozen [ApolloTeam-dev/ApolloOS](https://github.com/ApolloTeam-dev/ApolloOS), at `apolloos.commit` |
| amitools | GPL-2.0-or-later | [cnvogelg/amitools](https://github.com/cnvogelg/amitools) |
| Fedora packages | per package | Fedora source packages |
