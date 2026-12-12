#
# Setup GDBSERVER utility
#

# Dynamically query the host's GDB version, fallback to 14.2 if not found
HOST_GDB_DETECTED=$(gdb --version 2>/dev/null | head -n1 | awk '{print $NF}')
if [ -z "${HOST_GDB_DETECTED}" ]; then
    GDB_VERSION=14.2
else
    GDB_VERSION=${HOST_GDB_DETECTED}
fi

GDB_TAR_FILE="gdb-${GDB_VERSION}.tar.xz"
GDB_TAR_URL="https://ftp.gnu.org/gnu/gdb/${GDB_TAR_FILE}"
GDB_BASE_DIR=${EXTRADIR}/gdbserver
GDB_SRC_DIR=${GDB_BASE_DIR}/${GDB_VERSION}
# Keep the build artifacts separate to prevent source-tree clutter
GDB_BUILD_DIR=${GDB_BASE_DIR}/build_tmp
GDB_FORCE_UPDATE=no
GDB_FORCE_REBUILD=yes

SOURCE_NAME=$(basename ${BASH_SOURCE})

#
# ############ helper functions ##############
#
gdbserver_install()
{
    mkdir -p ${GDB_BASE_DIR}

    if [ ! -d ${GDB_SRC_DIR} ] || [ "${GDB_FORCE_UPDATE}" = yes ] ; then
        echo "${SOURCE_NAME}: Download GDB source (Version ${GDB_VERSION}) ..."

        rm -rf ${GDB_SRC_DIR}
        mkdir -p ${GDB_SRC_DIR}

        local tar_path="${GDB_BASE_DIR}/${GDB_TAR_FILE}"
        [ ! -f ${tar_path} ] && wget -O ${tar_path} ${GDB_TAR_URL}
        tar -xvf ${tar_path} --strip-components=1 -C ${GDB_SRC_DIR}
        rm -f ${tar_path}

        echo "Done."
    fi

    if [ "${GDB_FORCE_REBUILD}" = yes ] ; then
        rm -rf ${GDB_BUILD_DIR}
    fi

    # Prepare out-of-tree build working directory (recommended by GDB team)
    mkdir -p ${GDB_BUILD_DIR}
    cd ${GDB_BUILD_DIR}/

    echo "${SOURCE_NAME}: Configure gdbserver via top-level script ..."

    # 1. CC/CXX environment flags match your pipeline tool configurations
    # 2. --enable-gdbserver: Instructs the top-level script to flag gdbserver components
    # 3. LDFLAGS="-static": Keeps the binary self-contained
    CC=${BB_GCC} CXX=${BB_CXX} NM=${BB_NM} OBJDUMP=${BB_OBJDUMP} STRIP=${BB_STRIP} RANLIB=${BB_RANLIB} AR=${BB_AR} \
    MAKEINFO=/bin/true \
        ${GDB_SRC_DIR}/configure --host=${BB_PLATFORM} \
                --target=${BB_PLATFORM} \
                --prefix=/usr \
                --enable-gdbserver \
                --disable-gdb \
                --disable-libdecnumber \
                --disable-readline \
                --disable-sim \
                LDFLAGS="-static"

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Make gdbserver targets exclusively ..."

    # Target specific build blocks to skip compiling the full host-GDB application suite
    chrt -i 0 make all-gdbserver -s -j${HOST_CPU_CORES}
    [ $? -eq 0 ] || exit $?

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Deploy gdbserver to ${R} ..."

    # Run the isolated component installation step directly into target system directory R
    make install-gdbserver DESTDIR=${R}
    [ $? -eq 0 ] || exit $?

    # Strip debugging symbols from the generated target binary output location
    if [ -f "${R}/usr/bin/gdbserver" ]; then
        ${BB_STRIP} "${R}/usr/bin/gdbserver"
    fi

    echo "${SOURCE_NAME}: Done."
}

#
# ############ install packages ##############
#

if is_true "${ENABLE_GDBSERVER}"; then
    gdbserver_install
fi
