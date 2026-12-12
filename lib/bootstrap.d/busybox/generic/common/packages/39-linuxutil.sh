LINUXUTIL_REPO_URL="https://kernel.googlesource.com/pub/scm/utils/util-linux/util-linux"
#https://git.kernel.org/pub/scm/utils/util-linux/util-linux.git"
LINUXUTIL_VERSION=2.42.4
LINUXUTIL_BRANCH=master
LINUXUTIL_TAG="v${LINUXUTIL_VERSION}"
LINUXUTIL_SRC_DIR=${EXTRADIR}/util-linux
LINUXUTIL_BUILD_DIR=${LINUXUTIL_SRC_DIR}/${BB_BUILD_OUT}
LINUXUTIL_FORCE_REBUILD=y


#
# ############ helper functions ##############
#

linuxutil_install() {
    local PKG_NAME=${1:-"util-linux"}

    PKG_FORCE_CLEAN="${LINUXUTIL_FORCE_REBUILD}" \
	update_src_pkg "util-linux" \
                    $LINUXUTIL_VERSION \
                    $LINUXUTIL_SRC_DIR \
                    $LINUXUTIL_REPO_URL \
                    $LINUXUTIL_BRANCH \
                    $LINUXUTIL_TAG

    if is_true "${LINUXUTIL_FORCE_REBUILD}"; then
        rm -rf ${LINUXUTIL_BUILD_DIR}
    fi

    cd ${LINUXUTIL_SRC_DIR}/
    ./autogen.sh

    mkdir -p ${LINUXUTIL_BUILD_DIR}
    cd ${LINUXUTIL_BUILD_DIR}/


    echo "${SOURCE_NAME}: Configure ${PKG_NAME} ..."


    CC=${BB_GCC} CXX=${BB_CXX} NM=${BB_NM} OBJDUMP=${BB_OBJDUMP} STRIP=${BB_STRIP} RANLIB=${BB_RANLIB} AR=${BB_AR} \
    CFLAGS="-I${R}/usr/include" \
    LDFLAGS="-L${R}/usr/lib" \
    MAKEINFO=/bin/true \
        ../configure \
                --srcdir=${LINUXUTIL_SRC_DIR} \
                --host=${BB_PLATFORM} \
                --prefix=/usr \
		--with-sysroot=${R} \
		--disable-widechar	--without-ncursesw \
		--disable-all-programs \
		--enable-fdisks	--enable-libfdisk	--enable-libuuid \
		--enable-lsblk	--enable-blkid		--enable-partx	--enable-libblkid \
		--enable-libmount	--enable-libsmartcols

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Make ${PKG_NAME} ..."

    chrt -i 0 make -s -j${HOST_CPU_CORES}
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Install ${PKG_NAME} to ${R} ..."

    make  install DESTDIR="${R}"
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."
}
