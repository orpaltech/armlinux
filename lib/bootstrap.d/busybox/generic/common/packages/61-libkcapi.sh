LIBKCAPI_REPO_URL="https://github.com/smuellerDD/libkcapi.git"
LIBKCAPI_VERSION=1.5.1
LIBKCAPI_BRANCH=master
LIBKCAPI_TAG="v${LIBKCAPI_VERSION}"
LIBKCAPI_SRC_DIR=${EXTRADIR}/libkcapi
LIBKCAPI_BUILD_DIR=${LIBKCAPI_SRC_DIR}/${BB_BUILD_OUT}
LIBKCAPI_REBUILD=y


#
# ############ helper functions ##############
#

libkcapi_install()
{
    local PKG_NAME=${1:-"libkcapi"}

    PKG_FORCE_CLEAN=${LIBKCAPI_REBUILD} \
	update_src_pkg "${PKG_NAME}" \
                    $LIBKCAPI_VERSION \
                    $LIBKCAPI_SRC_DIR \
                    $LIBKCAPI_REPO_URL \
                    $LIBKCAPI_BRANCH \
                    $LIBKCAPI_TAG

    if is_true "${LIBKCAPI_REBUILD}"; then
	rm -rf ${LIBKCAPI_BUILD_DIR}
    fi

    cd ${LIBKCAPI_SRC_DIR}/
    autoreconf -i

    mkdir -p ${LIBKCAPI_BUILD_DIR}
    cd ${LIBKCAPI_BUILD_DIR}/

    echo "${SOURCE_NAME}: Configure ${PKG_NAME} ..."


    CC=${BB_GCC} CXX=${BB_CXX} LD=${BB_LD} NM=${BB_NM} OBJDUMP=${BB_OBJDUMP} STRIP=${BB_STRIP} RANLIB=${BB_RANLIB} AR=${BB_AR} \
    MAKEINFO=/bin/true \
	../configure \
		--host=${BB_PLATFORM} \
		--srcdir=${LIBKCAPI_SRC_DIR} \
		--prefix=/usr \
		--enable-kcapi-hasher --enable-kcapi-rngapp --enable-kcapi-encapp --enable-kcapi-dgstapp

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Make ${PKG_NAME} ..."

    chrt -i 0 make -s -j${HOST_CPU_CORES}
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Deploy ${PKG_NAME} to ${R} ..."

    make  install DESTDIR=${R}
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."
}
