# Amiga-GCC

A Makefile-based build system for the GNU C Compiler toolchain (with binutils and other utilities) for cross-compiling software for the Commodore Amiga. The goal is to reduce the build time of the amigaos-toolchain.

Maintained by Stefan "Bebbo" Franke.

## Tools Built

- binutils
- gcc with libs for C/C++/ObjC
- fd2sfd
- fd2pragma
- sfdc
- vbcc
- vlink
- libnix

## Branches

### Notable GCC Branches

- `amiga6` - default branch; gcc-6.5.0b with many hacks
- `amiga10.4` - gcc-10.4.0; supports register parameters
- `amiga13.4` - gcc-13.4.0; supports register parameters
- `amiga15.2` - gcc-15.2.0; supports register parameters
- `amiga16.2` - gcc-16.2.1b; supports register parameters
- `68080regs` - gcc-6.5.0b; supports the B0-B7/E0-E7 AMMX registers of the Apollo 68080 (experimental)

### Notable binutils Branches

- `amiga-2.38` - binutils 2.38 with AmigaOS support and stabs debugging
- `amiga-2.46` - binutils 2.38 with AmigaOS support and dwarf2 debugging

> **Note:** The `amiga-2.46` entry above says "binutils 2.38" - this looks like a typo in the original document and should probably read "binutils 2.46". It's worth verifying against the actual repository.

## Copyrights and Licenses

| Component | Author(s) / Owner | License |
|---|---|---|
| amiga-netinclude | Olaf Barthel ('Roadshow' headers, © 2001-2016) | Freely distributable (SDK headers only; stack is commercial) |
| aros-stuff (libpthread) | Szilard Biro (© 2014) | LGPL v2.1+ / AROS License |
| binutils | Free Software Foundation | GPL v3 |
| clib2 | Olaf Barthel (© 2002-2015) | Freeware / BSD-style open source |
| fd2pragma | Dirk Stoecker | Public Domain |
| fd2sfd | Martin Blom et al. | GPL v2 |
| gcc | Free Software Foundation | GPL v3 |
| ira | Tim Ruehsen, Ilkka Lehtoranta, Frank Wille, Nicolas Bastien | Freeware |
| ixemul | M. Wild, R. W. Luebbert, L. Norrgard, J. Shepherd, M. Fleischer, H. Verkuil | GPL v2 |
| libdebug | Georg Steger / BartmanAbyss | GPL v2 |
| libnix | Matthias Fleischer, Gunther Nikl, Stefan "Bebbo" Franke | Public Domain |
| NDK3.2 | Hyperion Entertainment CVBA | Proprietary; freely distributable for development |
| newlib | Red Hat / Cygnus Solutions and contributors | Permissive (BSD/MIT-style mix) |
| sfdc | Martin Blom | GPL v2 |
| vasm | Volker Barthelmann (© 2002-2022) | Free for non-commercial use |
| vbcc | Volker Barthelmann (© 1995-2022) | Free for non-commercial use |
| vlink | Frank Wille (© 1995-2022) | Free for non-commercial use |

Additional SDK libraries can be downloaded and installed; all can be built from source and are provided under their respective licenses.

Various AmigaOS-specific patches have been applied to this version of GCC. None of these changes modify the original copyright in any way. All other changes are published under the terms of the GNU GPL v2.

## Prerequisites

### CentOS
> CentOS Linux has reached end-of-life. Use AlmaLinux or Rocky Linux instead.
`sudo yum install wget gcc gcc-c++ python git perl-Pod-Simple gperf patch \
  autoconf automake make makedepend bison flex ncurses-devel gmp-devel \
  mpfr-devel libmpc-devel gettext-devel texinfo rsync readline-devel`

### AlmaLinux

`sudo dnf install wget gcc gcc-c++ python git perl-Pod-Simple gperf patch \
  autoconf automake make bison flex ncurses-devel gmp-devel mpfr-devel \
  libmpc-devel gettext-devel texinfo rsync readline-devel`

### Fedora

`sudo dnf install wget gcc gcc-c++ python git perl-Pod-Simple gperf patch \
  autoconf automake make makedepend bison flex ncurses-devel gmp-devel \
  mpfr-devel libmpc-devel gettext-devel texinfo rsync readline-devel which`

### Ubuntu / Debian

`sudo apt install make wget git gcc g++ lhasa libgmp-dev libmpfr-dev \
  libmpc-dev flex bison gettext texinfo ncurses-dev autoconf rsync \
  libreadline-dev`

If building as a normal user, the `PREFIX` directory must be writable (default: `/opt/amiga`). The easiest way is to make your user the owner:
```
    sudo chown $USER /opt/amiga
```
Alternatively, add the user to an appropriate group and make the directory
group-writable.
### macOS

Install Homebrew (https://brew.sh/) or another package manager first. The compiler is installed together with Xcode. Once Xcode and Homebrew are ready, install the required packages:

`brew install bash wget make lhasa gmp mpfr libmpc flex gettext gnu-sed \
  texinfo gcc@12 make autoconf bison`

By default, macOS ships an outdated bash. Therefore, on a macOS host **always** pass the `SHELL` parameter pointing to a valid bash, e.g.:

`make all SHELL=$(brew --prefix)/bin/bash`

It may also be necessary to point to the brew versions of gcc, make and autoconf:

`CC=gcc-12 CXX=g++-12 gmake all SHELL=$(brew --prefix)/bin/bash`

**Notes:**

- You may need to use the brew version of make (e.g. `gmake`). Link failures are known to occur with GNU Make 3.81 but succeed with GNU Make 4.4.1 on the same machine and project.
- `m68k-amigaos-gdb` builds with the default compiler (Apple clang): running `gmake gdb SHELL=$(brew --prefix)/bin/bash` without `CC`/`CXX` builds binutils and gdb. With `gcc-12`, gdb no longer links on current Xcode (`ld: ... invalid r_symbolnum`), and the old `-ld_classic` workaround has been removed from Xcode.
- If your Xcode SDK is newer than your macOS (for example the macOS 27 SDK on macOS 26), gdb finds `pipe2()` in the SDK but not at run time and crashes on start. Build it against the matching Command Line Tools SDK instead:

  `SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk gmake gdb SHELL=$(brew --prefix)/bin/bash`

- The `gdb` build also needs a more recent `bison` than the one installed on macOS. Use the Homebrew version; it is keg-only, so add it to `PATH` manually:

  `export PATH=$(brew --prefix bison)/bin:$PATH`

- This version of GCC supports building binaries optimized for the various Motorola 68K series CPUs from the 68000 to the 68060, and features some optimizations for the Vampire/Apollo 68080.

### macOS on M1

Native builds on M1 Macs are now directly supported.

### Windows with Cygwin

Install Cygwin via `setup.exe` and add `wget`. Then open a Cygwin shell and run:

`wget https://raw.githubusercontent.com/transcode-open/apt-cyg/master/apt-cyg
install apt-cyg /bin
apt-cyg install gcc-core gcc-g++ python git perl-Pod-Simple gperf patch \
  automake make makedepend bison flex libncurses-devel python-devel \
  gettext-devel libgmp-devel libmpc-devel libmpfr-devel rsync`

### Windows with MSYS2

A precompiled suite with installer is available at: http://franke.ms/download/setup-amiga-gcc.exe

`pacman -S git base-devel gcc flex gmp-devel mpc-devel mpfr-devel \
  ncurses-devel rsync autoconf automake`

> **Important:** You **must** `cd` into an **absolute path** (e.g. `cd /c/msys64/home/test/amiga-gcc/`) before running make, or builds may fail because some files aren't found correctly (an MSYS2 bug).

### Ubuntu on Windows 10 Linux Subsystem

Same as normal Ubuntu.

## How to Clone and Download Everything

`git clone https://franke.ms/git/bebbo/amiga-gcc
cd amiga-gcc
make update`

## Overview

`make help` yields:

```
make help              display this help
make all               build and install all
make <target>          build a target: binutils, gcc, fd2sfd, fd2pragma, ira,
                       sfdc, vbcc, vlink, libnix, ixemul, libgcc
make clean             remove the build folder
make clean-<target>    remove the target's build folder
make drop-prefix       remove all content from the prefix folder (beware!)
make update            perform git pull for all targets
make update-<target>   perform git pull for the given target
```

The most commonly used targets are:

- `make all`
- `make clean`
- `make drop-prefix`

To use NDK3.2, add `NDK=3.2` to the make parameters.

## Prefix

The default prefix is `/opt/amiga`. To select a different prefix, either:

- Export the `PREFIX` environment variable:

  `export PREFIX=<path>`

- Or put the path into the file `.prefix`:

  `echo <path> > .prefix`

The build performs installation automatically - there is no separate `make install` step. Therefore, the target `PREFIX` directory must be writable for the user running the build. If the `PREFIX` directory points to a location where the user already has appropriate permissions, the steps below can be skipped and the directory will be created by the build process.

`sudo mkdir /opt/amiga
sudo chgrp users /opt/amiga
sudo chmod 775 /opt/amiga
sudo usermod -a -G users username`

After adding the user to the group, you may need to log out and back in for the changes to take effect.

The `PREFIX` value may also be passed directly on the make command line, e.g.:

`make all PREFIX=/here/or/there`

## Building

In most cases, simply run `sudo make all`. Use `-j` to speed up the build, setting the value to the number of cores you wish to use:

`make clean
make drop-prefix
time make all -j4`

The above commands take roughly 10 minutes on a laptop running Ubuntu, but can take much longer under Cygwin on Windows.

## Kickstart 1.3

If you plan to develop for Kickstart 1.3, use `-mcrt=nix13` on the compiler command line:

`m68k-amigaos-gcc test.cpp -mcrt=nix13`

The include files for 1.3 - picked up by the compiler when `-mcrt=nix13` is used - can be found at `<PREFIX>/m68k-amigaos/ndk13-include`, e.g. `/opt/amiga/m68k-amigaos/ndk13-include`.

## Libraries / Runtimes

Several runtimes are available. The preferred one is `libnix`, selected by specifying `-noixemul` or `-mcrt=nix20`. Always specify this as the **last** parameter and only **once**. Available runtimes:

| Flag | Runtime |
|---|---|
| *(nothing specified)* | newlib-based libraries for Kickstart 2.0+ |
| `-noixemul` or `-mcrt=nix20` | libnix libraries for Kickstart 2.0+ |
| `-mcrt=nix13` | libnix libraries for Kickstart 1.3 |
| `-mcrt=clib2` | clib2 libraries |
| `-mcrt=ixemul` | ixemul libraries for Kickstart 2.0+ (requires an installed `ixemul.library`) |

## Checking GCC

To check the built version, consider running the GCC dejagnu tests. These don't cover everything but are a good starting point. The tests use an improved version of VAMOS (downstream of https://github.com/cnvogelg/amitools) to emulate the Amiga; not all improvements have been upstreamed yet.

### Debian / Ubuntu

`sudo apt install dejagnu
sudo cp baseboards/* /usr/share/dejagnu/baseboards
pip install -U git+https://franke.ms/git/bebbo/amitools.git
make check`

### macOS

`brew install dejagnu
cp baseboards/* $(brew --prefix)/opt/dejagnu/share/dejagnu/baseboards
pip install -U git+https://franke.ms/git/bebbo/amitools.git
make check`

### Available Boards

The board files in the `baseboards` folder select the emulator and CPU target. Each `amigaos*` board has a `volamos*` counterpart that runs the same tests under [volamos](https://github.com/sidick/volamos), a Rust reimplementation of the VAMOS idea.

| VAMOS / amitools board | volamos board |
|---|---|
| `amigaos.exp` | `volamos.exp` |
| `amigaos-020.exp` | `volamos-020.exp` |
| `amigaos-060.exp` | `volamos-060.exp` |
| `amigaos-baserel.exp` | `volamos-baserel.exp` |
| `amigaos-020-baserel.exp` | `volamos-020-baserel.exp` |
| `amigaos-020-baserel32.exp` | `volamos-020-baserel32.exp` |

### Using volamos

Install [volamos](https://github.com/sidick/volamos), put it on `PATH`, then select a board with `board=...`, e.g.:

`make -j$(nproc) check board=volamos`

Any of the `volamos-*` boards listed above can be selected the same way, e.g. `board=volamos-020`, `board=volamos-060` or `board=volamos-baserel`.

## Version Management

This project does not use git submodules because it is too inconvenient to work with develop and release branches in each module and the main module. Instead, the **Makefile** provides targets to switch all modules to an older state.

### Switching amiga-gcc to a Given Date

Use make to switch all modules to a given date (time may also be added):

`make v date=2021-04-01`

### Switching amiga-gcc Back to the Branches

`make v`

### Showing the Current Commit for All Submodules

Lists all modules with their last commit - useful after switching to a given date to see what's where:

`make l`

### Switching a Module to a Different Branch

`make branch mod=binutils branch=devel1`

Default branches and repositories are in **default-repos**; local state is managed in **.repos**.

Note that the GCC default branch is now `amiga6`, and there is also a recent `amiga16.2` branch. To switch GCC to a specific branch:

`make branch branch=amiga16.2 mod=gcc`

If starting from scratch, switch GCC as soon as possible, e.g.:

`sudo mkdir -p /opt/amiga16
sudo chown $USER /opt/amiga16
git clone https://franke.ms/git/bebbo/amiga-gcc
cd amiga-gcc
export PREFIX=/opt/amiga16
make branch branch=amiga16.2 mod=gcc
make all -j20`

## Fortran Support

`m68k-amigaos-gfortran` is now available. To build it, add `ADDLANG=fortran`:

`make all -j20 ADDLANG=fortran`

The example from https://gcc.gnu.org/wiki/GFortranGettingStarted works, but you must link using gcc:

`m68k-amigaos-gfortran -Os fprog.f90 -c
m68k-amigaos-gcc -Os -noixemul sub.c -c
m68k-amigaos-gcc fprog.o sub.o -o fprog -lgfortran -noixemul -lm
vamos fprog
### Output: 
`abcd 5 4711 4712.000000 13 14`

---

## Change Log

**This revision** documented the full set of board files found in the `baseboards` folder:

- Added an "Available Boards" table mapping each `amigaos*` board to its `volamos*` counterpart.
- The list now covers `volamos.exp`, `volamos-020.exp`, `volamos-060.exp`, `volamos-baserel.exp`, `volamos-020-baserel.exp` and `volamos-020-baserel32.exp` (and the matching `amigaos*` boards).
- The "Using volamos" section now explicitly references the table and shows selection via `board=volamos-020`, `board=volamos-060` and `board=volamos-baserel`.

**Earlier revisions** introduced the `volamos` alternative test path, updated GCC branch examples to `amiga16.2`, added the `PREFIX` selection details (default `/opt/amiga`; override via `export PREFIX=<path>` or the `.prefix` file), and included structural cleanup, license and runtime tables, typo fixes, flagged inconsistencies (the `amiga-2.46` binutils version note and the `-noixemul` misspelling), and preserved technical/legal accuracy throughout.