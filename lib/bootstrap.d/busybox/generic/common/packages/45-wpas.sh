WPAS_VERSION=2.12
WPAS_TAR_FILE="wpa_supplicant-${WPAS_VERSION}.tar.gz"
#WPAS_TAR_URL="https://sources.voidlinux.org/wpa_supplicant-${WPAS_VERSION}/${WPAS_TAR_FILE}"
WPAS_TAR_URL="https://w1.fi/releases/${WPAS_TAR_FILE}"
WPAS_BASE_DIR=${EXTRADIR}/wpa_supplicant
WPAS_SRC_DIR=${WPAS_BASE_DIR}/${WPAS_VERSION}
WPAS_BUILD_DIR=${WPAS_SRC_DIR}/${BB_BUILD_OUT}
WPAS_REBUILD=yes
WPAS_FORCE_UPDATE=


wpas_install() {
    local PKG_NAME=${1:-"wpa_supplicant"}

    # build wpa_supplicant

    if [ ! -d ${WPAS_SRC_DIR} ] || is_true "${WPAS_FORCE_UPDATE}" ; then
	echo "Download ${PKG_NAME} ..."

	rm -rf ${WPAS_SRC_DIR}
	mkdir -p ${WPAS_SRC_DIR}

	local tar_path="${WPAS_BASE_DIR}/${WPAS_TAR_FILE}"
	[ ! -f ${tar_path} ] && wget -O ${tar_path} ${WPAS_TAR_URL}
	tar -xvf ${tar_path} --strip-components=1 -C ${WPAS_SRC_DIR}
	rm -f ${tar_path}

        echo "Done."
    fi

    cd ${WPAS_SRC_DIR}/wpa_supplicant/

    cp defconfig .config

    local make_cmd=$(cat <<EOF
export PKG_CONFIG=${BB_PKG_CONFIG}
export CFLAGS="-I${R}/usr/include -I${R}/usr/include/libnl3 -I${R}/usr/lib/dbus-1.0/include"
export LDFLAGS="-L${R}/usr/lib"
export CC=${BB_GCC}
export INCDIR=/usr/include
export LIBDIR=/usr/lib
export BINDIR=/usr/sbin

echo "${SOURCE_NAME}: Making ${PKG_NAME} ..."

chrt -i 0  make -j${HOST_CPU_CORES}
[ $? -eq 0 ] || exit $?;

echo "${SOURCE_NAME}: Done."
echo "${SOURCE_NAME}: Install ${PKG_NAME} to ${R} ..."

make  install DESTDIR=${R}
[ $? -eq 0 ] || exit $?;

echo "${SOURCE_NAME}: Done."
EOF
)

    bash -c "$make_cmd"
    wait
}
