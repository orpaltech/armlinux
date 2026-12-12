LIBXCRYPT_REPO_URL="https://github.com/besser82/libxcrypt.git"
LIBXCRYPT_BRANCH=master
LIBXCRYPT_VERSION=4.5.2
LIBXCRYPT_TAG="v${LIBXCRYPT_VERSION}"
LIBXCRYPT_SRC_DIR=${EXTRADIR}/libxcrypt
LIBXCRYPT_BUILD_DIR=${LIBXCRYPT_SRC_DIR}/${BB_BUILD_OUT}
LIBXCRYPT_REBUILD=y


libxcrypt_install() {
    local PKG_NAME=${1:-"libxcrypt"}

    # build libxcrypt
    PKG_FORCE_CLEAN="${LIBXCRYPT_REBUILD}" \
        update_src_pkg "${PKG_NAME}" \
                    $LIBXCRYPT_VERSION \
                    $LIBXCRYPT_SRC_DIR \
                    $LIBXCRYPT_REPO_URL \
                    $LIBXCRYPT_BRANCH \
                    $LIBXCRYPT_TAG

    cd ${LIBXCRYPT_SRC_DIR}
    autoreconf --install

    mkdir -p ${LIBXCRYPT_BUILD_DIR}
    cd ${LIBXCRYPT_BUILD_DIR}/

    echo "${SOURCE_NAME}: Configure ${PKG_NAME} ..."

    CC=${BB_GCC} CXX=${BB_CXX} NM=${BB_NM} OBJDUMP=${BB_OBJDUMP} STRIP=${BB_STRIP} RANLIB=${BB_RANLIB} AR=${BB_AR} \
    MAKEINFO=/bin/true \
        ../configure --host=${BB_PLATFORM} \
                --srcdir=${LIBXCRYPT_SRC_DIR} \
		--prefix=/usr

    echo "${SOURCE_NAME}: Make ${PKG_NAME} ..."

    chrt -i 0 make -s -j${HOST_CPU_CORES}
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Deploy ${PKG_NAME} to ${R} ..."

    make  install DESTDIR=${R}
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."
}
