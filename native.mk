# =================================================
# native: gcc + binutils that run ON AmigaOS (m68k-amigaos hosted)
# =================================================
#
# A "crossed native" (Canadian cross) build: compiled here, runs on the
# Amiga, produces code for the Amiga.  It needs a cross toolchain of the SAME
# gcc version in $(PREFIX) first, because that compiler builds the native
# executables and its target libraries (libgcc, libstdc++, libnix, the NDK
# headers ...) are shipped unchanged: they do not depend on where the
# compiler runs.
#
#   make all            PREFIX=/opt/amiga/gcc6-m68k   1. the gcc 6 cross toolchain
#   make native         PREFIX=/opt/amiga/gcc6-m68k   2. gcc + binutils for m68k-amigaos
#   make native-package PREFIX=/opt/amiga/gcc6-m68k   3. lha with an Amiga Installer script
#
# The native compiler is configured with --prefix=/gcc.  On AmigaOS gcc's
# libiberty/make-relative-prefix.c replaces the common part of its configured
# paths with the GCC: assign, so /gcc/libexec/gcc/... is looked up as
# GCC:libexec/gcc/...: wherever the user installs the tree, GCC: must point
# at it.  The Installer script asks for the place and makes that assign
# permanent in S:User-Startup.

NATIVE_HOST          := m68k-amigaos
NATIVE_BUILD_TRIPLET ?= $(shell $(PROJECTS)/gcc/config.guess)
NATIVE_DIR           := $(BUILD)/native
NATIVE_HOSTLIBS      := $(NATIVE_DIR)/hostlibs
NATIVE_ROOT          := $(NATIVE_DIR)/root
NATIVE_IPREFIX       := /gcc

# 68020 or better, no FPU required: the compiler is integer code.
NATIVE_CPU           ?= -m68020-60
# stack every native executable switches to (see native/stack.c)
NATIVE_STACK         ?= 2097152
NATIVE_LANGS         ?= c,c++

NATIVE_STACK_O       := $(NATIVE_DIR)/stack.o
# stack.o is added to every link through a specs file rather than LDFLAGS:
# libtool refuses plain objects in LDFLAGS when it makes static libraries.
NATIVE_SPECS         := $(NATIVE_DIR)/native.specs
# -fbbb=... is the default set minus "e" (eliminate dead assignments and
# redundant loads): with the new m68k costs it miscompiles gcc's own
# ira-color.c at -O2 (cc1 then crashes in the register allocator).
NATIVE_BBB           ?= -fbbb=abcfhilmnprsz0
NATIVE_CFLAGS        ?= -O2 -fomit-frame-pointer $(NATIVE_CPU) $(NATIVE_BBB)
NATIVE_CXXFLAGS      ?= $(NATIVE_CFLAGS)
NATIVE_LDFLAGS       ?= $(NATIVE_CPU)

# compilers for programs that run on this machine during the build (gen*)
NATIVE_CC_FOR_BUILD  ?= $(CC)
NATIVE_CXX_FOR_BUILD ?= $(CXX)

# libnix: -mcrt=nix20 is the same as -noixemul
NATIVE_TOOLS = \
	CC="$(PREFIX)/bin/$(NATIVE_HOST)-gcc -specs=$(NATIVE_SPECS) -mcrt=nix20" \
	CXX="$(PREFIX)/bin/$(NATIVE_HOST)-g++ -specs=$(NATIVE_SPECS) -mcrt=nix20" \
	AR="$(PREFIX)/bin/$(NATIVE_HOST)-ar" \
	AS="$(PREFIX)/bin/$(NATIVE_HOST)-as" \
	LD="$(PREFIX)/bin/$(NATIVE_HOST)-ld" \
	NM="$(PREFIX)/bin/$(NATIVE_HOST)-nm" \
	RANLIB="$(PREFIX)/bin/$(NATIVE_HOST)-ranlib" \
	STRIP="$(PREFIX)/bin/$(NATIVE_HOST)-strip" \
	CFLAGS="$(NATIVE_CFLAGS)" CXXFLAGS="$(NATIVE_CXXFLAGS)" LDFLAGS="$(NATIVE_LDFLAGS)" \
	CC_FOR_BUILD="$(NATIVE_CC_FOR_BUILD)" CXX_FOR_BUILD="$(NATIVE_CXX_FOR_BUILD)" \
	CFLAGS_FOR_BUILD="-O2" CXXFLAGS_FOR_BUILD="-O2" LDFLAGS_FOR_BUILD=""

# libnix declares these but the versions are no use to the compiler's host
# code (popen/pclose only serve a debugging helper; there are no rlimits).
NATIVE_HOST_CACHE := ac_cv_func_popen=no ac_cv_func_pclose=no \
	ac_cv_func_getrlimit=no ac_cv_func_setrlimit=no ac_cv_func_clock_gettime=no

NATIVE_CONFIG_COMMON := --build=$(NATIVE_BUILD_TRIPLET) --host=$(NATIVE_HOST) \
	--disable-nls --disable-werror --disable-shared --enable-static

.PHONY: native native-check-cross native-hostlibs native-binutils native-gcc native-package clean-native

native: native-binutils native-gcc

native-check-cross:
	@test -x "$(PREFIX)/bin/$(NATIVE_HOST)-gcc" || { echo "no $(NATIVE_HOST)-gcc in $(PREFIX)/bin: build the cross toolchain first (make all PREFIX=$(PREFIX))"; exit 1; }
	@v=$$($(PREFIX)/bin/$(NATIVE_HOST)-gcc -dumpversion); [ "$$v" = "$(GCC_VERSION)" ] || { echo "cross gcc in $(PREFIX) is $$v, projects/gcc is $(GCC_VERSION): they must match"; exit 1; }

clean-native:
	rm -rf $(NATIVE_DIR)

$(NATIVE_STACK_O): native/stack.c | native-check-cross
	@mkdir -p $(@D)
	$(PREFIX)/bin/$(NATIVE_HOST)-gcc -mcrt=nix20 $(NATIVE_CPU) -O2 -DNATIVE_STACK=$(NATIVE_STACK)UL -c $< -o $@

# "+" appends to a built-in spec: stack.o is linked after crt0, and libm
# follows libgcc because the soft-float multilibs of libgcc call its
# __subdf3, __gedf2, ...; those open mathieeedoubbas.library through the
# auto-open stubs, so -lstubs has to come after -lm once more.
$(NATIVE_SPECS): $(NATIVE_STACK_O)
	printf '*startfile:\n+ %s\n\n*lib:\n+ -lm -lstubs\n\n' "$(NATIVE_STACK_O)" >$@

# =================================================
# gmp, mpfr, mpc as static libraries for the Amiga
# =================================================
# ftp.gnu.org is the canonical source; some networks cut its TLS handshake,
# so try a few mirrors in turn.
GNU_MIRRORS ?= https://ftp.gnu.org/gnu https://mirrors.kernel.org/gnu https://mirror.aarnet.edu.au/pub/gnu

# 1=package dir on the mirror, 2=file
define native-fetch
	@cd $(DOWNLOAD) && for m in $(GNU_MIRRORS); do \
	  echo "fetching $$m/$(1)/$(2)"; \
	  curl -fsSL --max-time 300 -o "$(2).part" "$$m/$(1)/$(2)" && mv "$(2).part" "$(2)" && exit 0; \
	done; rm -f "$(2).part"; echo "could not download $(2)"; exit 1
endef

$(DOWNLOAD)/$(GMPFILE):
	$(call native-fetch,gmp,$(GMPFILE))
$(DOWNLOAD)/$(MPFRFILE):
	$(call native-fetch,mpfr,$(MPFRFILE))
$(DOWNLOAD)/$(MPCFILE):
	$(call native-fetch,mpc,$(MPCFILE))

native-hostlibs: $(NATIVE_DIR)/_mpc_done

# unpack into the native build dir so the cross build's projects/gcc stays untouched
$(NATIVE_DIR)/src/$(GMP)/configure: $(DOWNLOAD)/$(GMPFILE)
	@mkdir -p $(NATIVE_DIR)/src && cd $(NATIVE_DIR)/src && tar xf $< && touch $@
$(NATIVE_DIR)/src/$(MPFR)/configure: $(DOWNLOAD)/$(MPFRFILE)
	@mkdir -p $(NATIVE_DIR)/src && cd $(NATIVE_DIR)/src && tar xf $< && touch $@
$(NATIVE_DIR)/src/$(MPC)/configure: $(DOWNLOAD)/$(MPCFILE)
	@mkdir -p $(NATIVE_DIR)/src && cd $(NATIVE_DIR)/src && tar xf $< && touch $@

$(NATIVE_DIR)/_gmp_done: $(NATIVE_DIR)/src/$(GMP)/configure $(NATIVE_SPECS)
	@rm -rf $(NATIVE_DIR)/gmp && mkdir -p $(NATIVE_DIR)/gmp
	$(L0)"native configure gmp"$(L1) cd $(NATIVE_DIR)/gmp && $(NATIVE_TOOLS) $(NATIVE_DIR)/src/$(GMP)/configure \
		$(NATIVE_CONFIG_COMMON) --prefix=$(NATIVE_HOSTLIBS) --disable-assembly $(L2)
	$(L0)"native make gmp"$(L1) $(MAKE) -C $(NATIVE_DIR)/gmp install $(L2)
	@echo done >$@

$(NATIVE_DIR)/_mpfr_done: $(NATIVE_DIR)/src/$(MPFR)/configure $(NATIVE_DIR)/_gmp_done
	@rm -rf $(NATIVE_DIR)/mpfr && mkdir -p $(NATIVE_DIR)/mpfr
	$(L0)"native configure mpfr"$(L1) cd $(NATIVE_DIR)/mpfr && $(NATIVE_TOOLS) $(NATIVE_DIR)/src/$(MPFR)/configure \
		$(NATIVE_CONFIG_COMMON) --prefix=$(NATIVE_HOSTLIBS) --with-gmp=$(NATIVE_HOSTLIBS) $(L2)
	$(L0)"native make mpfr"$(L1) $(MAKE) -C $(NATIVE_DIR)/mpfr install $(L2)
	@echo done >$@

$(NATIVE_DIR)/_mpc_done: $(NATIVE_DIR)/src/$(MPC)/configure $(NATIVE_DIR)/_mpfr_done
	@rm -rf $(NATIVE_DIR)/mpc && mkdir -p $(NATIVE_DIR)/mpc
	$(L0)"native configure mpc"$(L1) cd $(NATIVE_DIR)/mpc && $(NATIVE_TOOLS) $(NATIVE_DIR)/src/$(MPC)/configure \
		$(NATIVE_CONFIG_COMMON) --prefix=$(NATIVE_HOSTLIBS) --with-gmp=$(NATIVE_HOSTLIBS) --with-mpfr=$(NATIVE_HOSTLIBS) $(L2)
	$(L0)"native make mpc"$(L1) $(MAKE) -C $(NATIVE_DIR)/mpc install $(L2)
	@echo done >$@

# =================================================
# binutils
# =================================================
CONFIG_NATIVE_BINUTILS := $(NATIVE_CONFIG_COMMON) --target=$(TARGET) --prefix=$(NATIVE_IPREFIX) \
	--disable-plugins --disable-gdb --disable-gdbserver --disable-sim --disable-gprof --disable-gprofng \
	--disable-libctf --disable-readline --disable-libdecnumber --without-zstd --without-msgpack \
	--without-debuginfod --with-system-zlib=no

native-binutils: $(NATIVE_DIR)/_binutils_done

$(NATIVE_DIR)/_binutils_done: $(NATIVE_SPECS) | $(BUILD)/binutils/_done
	@rm -rf $(NATIVE_DIR)/binutils && mkdir -p $(NATIVE_DIR)/binutils
	$(L0)"native configure binutils"$(L1) cd $(NATIVE_DIR)/binutils && $(NATIVE_TOOLS) host_configargs="$(NATIVE_HOST_CACHE)" \
		$(NATIVE_HOST_CACHE) $(PROJECTS)/binutils/configure $(CONFIG_NATIVE_BINUTILS) $(L2)
	$(L0)"native make binutils"$(L1) $(NATIVE_HOST_CACHE) $(MAKE) -C $(NATIVE_DIR)/binutils all-gas all-binutils all-ld $(L2)
	@rm -rf $(NATIVE_ROOT)/binutils
	$(L0)"native install binutils"$(L1) $(MAKE) -C $(NATIVE_DIR)/binutils install-gas install-binutils install-ld DESTDIR=$(NATIVE_ROOT)/binutils $(L2)
	@echo done >$@

# =================================================
# gcc (the compiler proper; target libraries come from $(PREFIX))
# =================================================
CONFIG_NATIVE_GCC := $(NATIVE_CONFIG_COMMON) --target=$(TARGET) --prefix=$(NATIVE_IPREFIX) \
	--enable-languages=$(NATIVE_LANGS) --enable-version-specific-runtime-libs --disable-libssp \
	--enable-threads=$(THREADS) --disable-lto --disable-plugin --disable-libcc1 --without-isl \
	--with-gmp=$(NATIVE_HOSTLIBS) --with-mpfr=$(NATIVE_HOSTLIBS) --with-mpc=$(NATIVE_HOSTLIBS)

native-gcc: $(NATIVE_DIR)/_gcc_done

$(NATIVE_DIR)/_gcc_done: $(NATIVE_DIR)/_mpc_done $(NATIVE_DIR)/_binutils_done | $(BUILD)/gcc/_libgcc_done
	@rm -rf $(NATIVE_DIR)/gcc && mkdir -p $(NATIVE_DIR)/gcc
	$(L0)"native configure gcc"$(L1) cd $(NATIVE_DIR)/gcc && $(NATIVE_TOOLS) host_configargs="$(NATIVE_HOST_CACHE)" \
		$(NATIVE_HOST_CACHE) $(PROJECTS)/gcc/configure $(CONFIG_NATIVE_GCC) $(L2)
	$(L0)"native make gcc"$(L1) $(NATIVE_HOST_CACHE) $(MAKE) -C $(NATIVE_DIR)/gcc all-gcc TARGET-gcc="all STMP_FIXINC=" $(L2)
	@rm -rf $(NATIVE_ROOT)/gcc
	$(L0)"native install gcc"$(L1) $(MAKE) -C $(NATIVE_DIR)/gcc/gcc install STMP_FIXINC= DESTDIR=$(NATIVE_ROOT)/gcc $(L2)
	@echo done >$@

# =================================================
# package: lha with an Amiga Installer script
# =================================================
NATIVE_PKG_VERSION ?= $(shell date +%Y%m%d)
NATIVE_PKG_NAME    ?= GCC$(GCC_VERSION)-Native
NATIVE_PKG_DIR     := $(NATIVE_DIR)/pkg
NATIVE_LHA         ?= $(firstword $(wildcard $(PREFIX)/bin/lha) lha)

native-package: $(NATIVE_DIR)/_gcc_done $(NATIVE_DIR)/_binutils_done
	$(L0)"native package"$(L1) bash native/package.sh \
		--prefix "$(PREFIX)" --target "$(TARGET)" --gcc-version "$(GCC_VERSION)" \
		--root "$(NATIVE_ROOT)" --iprefix "$(NATIVE_IPREFIX)" --out "$(NATIVE_PKG_DIR)" \
		--name "$(NATIVE_PKG_NAME)" --version "$(NATIVE_PKG_VERSION)" --cpu "$(NATIVE_CPU)" \
		--lha "$(NATIVE_LHA)" $(L2)
