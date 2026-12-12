#
# Install ffmpeg packages
#

MP3LAME_VERSION=3.100
MP3LAME_TAR_FILE="lame-${MP3LAME_VERSION}.tar.gz"
MP3LAME_TAR_URL="https://downloads.sourceforge.net/project/lame/lame/3.100/${MP3LAME_TAR_FILE}"
MP3LAME_BASE_DIR=${EXTRADIR}/libmp3lame
MP3LAME_SRC_DIR=${MP3LAME_BASE_DIR}/${MP3LAME_VERSION}
MP3LAME_BUILD_DIR=${MP3LAME_SRC_DIR}/${BB_BUILD_OUT}

X264_REPO_URL="https://code.videolan.org/videolan/x264.git"
X264_VERSION="0.165"
X264_BRANCH=master
X264_TAG=
X264_SRC_DIR=${EXTRADIR}/x264
X264_BUILD_DIR=${X264_SRC_DIR}/${BB_BUILD_OUT}

X265_REPO_URL="https://bitbucket.org/multicoreware/x265_git.git"
X265_VERSION="4.1"
X265_BRANCH=master
X265_TAG="${X265_VERSION}"
X265_SRC_DIR=${EXTRADIR}/x265
X265_BUILD_DIR=${X265_SRC_DIR}/${BB_BUILD_OUT}

FFMPEG_REPO_URL="https://git.ffmpeg.org/ffmpeg.git"
FFMPEG_VERSION=8.1
FFMPEG_BRANCH=master
FFMPEG_TAG="n${FFMPEG_VERSION}"
FFMPEG_SRC_DIR=${EXTRADIR}/ffmpeg
FFMPEG_BUILD_DIR=${FFMPEG_SRC_DIR}/${BB_BUILD_OUT}

FFMPEG_FORCE_REBUILD=y

SOURCE_NAME=$(basename ${BASH_SOURCE[0]})


#
# ############ helper functions ##############
#

x264_install()
{
    PKG_FORCE_CLEAN=${FFMPEG_FORCE_REBUILD} PKG_FORCE_UPDATE=${FFMPEG_FORCE_UPDATE} \
	update_src_pkg "x264" \
                    $X264_VERSION \
                    $X264_SRC_DIR \
                    $X264_REPO_URL \
                    $X264_BRANCH \
                    $X264_TAG

    if is_true "${FFMPEG_FORCE_REBUILD}"; then
        rm -rf ${X264_BUILD_DIR}
    fi

    mkdir -p ${X264_BUILD_DIR}
    cd ${X264_BUILD_DIR}/

    echo "${SOURCE_NAME}: Configure x264 ..."

    PKG_CONFIG=${BB_PKG_CONFIG} \
    CC=${BB_GCC} CXX=${BB_CXX} NM=${BB_NM} OBJDUMP=${BB_OBJDUMP} STRIP=${BB_STRIP} RANLIB=${BB_RANLIB} AR=${BB_AR} \
    MAKEINFO=/bin/true \
        ../configure --host=${BB_PLATFORM} \
                --prefix=/usr \
                --enable-shared

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Make x264 ..."

    chrt -i 0 make -s -j${HOST_CPU_CORES}
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Deploy x264 to ${R} ..."

    make  install DESTDIR=${R}
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."

}

x265_install()
{
    PKG_FORCE_CLEAN=${FFMPEG_FORCE_REBUILD} PKG_FORCE_UPDATE=${FFMPEG_FORCE_UPDATE} \
        update_src_pkg "x265" \
                    $X265_VERSION \
                    $X265_SRC_DIR \
                    $X265_REPO_URL \
                    $X265_BRANCH \
                    $X265_TAG

    if is_true "${FFMPEG_FORCE_REBUILD}"; then
        rm -rf ${X265_BUILD_DIR}
    fi

    mkdir -p ${X265_BUILD_DIR}
    cd ${X265_BUILD_DIR}/

    echo "${SOURCE_NAME}: Configure x265 ..."

    PKG_CONFIG=${BB_PKG_CONFIG} \
    QT_SYSTEM_CPU=${CMAKE_CPU} QT_CROSS_COMPILE=${BB_CROSS_COMPILE} QT_CROSS_SYSROOT=${R} \
        cmake \
        -DCMAKE_TOOLCHAIN_FILE=${CONFIGDIR}/cmake/generic/generic.toolchain.cmake \
	-DCMAKE_BUILD_TYPE=release \
        -DCMAKE_INSTALL_PREFIX=/usr \
	-DBUILD_SHARED_LIBS=ON \
        ../source

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Make x265 ..."

    chrt -i 0 make -s -j${HOST_CPU_CORES}
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Deploy x265 to ${R} ..."

    make  install DESTDIR=${R}
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."

}


mp3lame_install()
{
    mkdir -p ${MP3LAME_BASE_DIR}

    if [ ! -d ${MP3LAME_SRC_DIR} ] || [ "${FFMPEG_FORCE_UPDATE}" = yes ] ; then
        echo "Download mp3lame ..."

        rm -rf ${MP3LAME_SRC_DIR}
        mkdir -p ${MP3LAME_SRC_DIR}

        local tar_path="${MP3LAME_BASE_DIR}/${MP3LAME_TAR_FILE}"
        [ ! -f ${tar_path} ] && wget -O ${tar_path} ${MP3LAME_TAR_URL}
        tar -xvf ${tar_path} --strip-components=1 -C ${MP3LAME_SRC_DIR}
        rm -f ${tar_path}

        echo "Done."
    fi

    if is_true "${FFMPEG_FORCE_REBUILD}"; then
        rm -rf ${MP3LAME_BUILD_DIR}
    fi

    mkdir -p ${MP3LAME_BUILD_DIR}
    cd ${MP3LAME_BUILD_DIR}/

    echo "${SOURCE_NAME}: Configure mp3lame ..."

    PKG_CONFIG=${BB_PKG_CONFIG} \
    CC=${BB_GCC} CXX=${BB_CXX} NM=${BB_NM} OBJDUMP=${BB_OBJDUMP} STRIP=${BB_STRIP} RANLIB=${BB_RANLIB} AR=${BB_AR} \
    MAKEINFO=/bin/true \
        ../configure --host=${BB_PLATFORM} \
                --srcdir=${MP3LAME_SRC_DIR} \
                --prefix=/usr \
		--enable-shared --disable-static \
		--disable-decoder --disable-frontend

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Make mp3lame ..."

    chrt -i 0 make -s -j${HOST_CPU_CORES}
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Deploy mp3lame to ${R} ..."

    make  install DESTDIR=${R}
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."

}

ffmpeg_install()
{
    PKG_FORCE_CLEAN=${FFMPEG_FORCE_REBUILD} PKG_FORCE_UPDATE=${FFMPEG_FORCE_UPDATE} \
	update_src_pkg "ffmpeg" \
                    $FFMPEG_VERSION \
                    $FFMPEG_SRC_DIR \
                    $FFMPEG_REPO_URL \
                    $FFMPEG_BRANCH \
                    $FFMPEG_TAG

    if is_true "${FFMPEG_FORCE_REBUILD}"; then
	rm -rf ${FFMPEG_BUILD_DIR}
    fi

    mkdir -p ${FFMPEG_BUILD_DIR}
    cd ${FFMPEG_BUILD_DIR}/

    echo "${SOURCE_NAME}: Configure ffmpeg ..."

#    local decoders=(aac ac3_fixed ac3 alac flac mp3 pcm_s16le pcm_s24le pcm_s32le sbc vorbis wmalossless wmav1 wmav2)
#    local encoders=(aac ac3_fixed ac3 alac flac pcm_s16le pcm_s24le pcm_s32le sbc vorbis wmav1 wmav2)
#    local filters=(aresample)
#    local muxers=(ac3 adts amr asf asf_stream flac mp3 fifo null ogg pcm_s16le pcm_s24le pcm_s32le pcm_s8 rtp rtsp sbc wav)
#    local demuxers=(aac amr ac3 flac mp3 ogg pcm_s16le pcm_s24le pcm_s32le pcm_s8 rtp rtsp sbc wav)
#    local parsers=(aac aac_latm ac3 amr flac mpegaudio sbc vorbis)

#    if is_true "${ENABLE_VIDEO}"; then
#	demuxers+=("mov" "m4v" "matroska")
#	muxers+=("mp4")
#    fi

    local ffmpeg_args="--disable-bsfs --enable-nonfree"

    # TODO: do we need hwaccels for audio ??
    if is_false "${ENABLE_VIDEO}"; then
	ffmpeg_args="${ffmpeg_args} --disable-hwaccels"
    fi

#    if is_false "${ENABLE_VIDEO}"; then
#	ffmpeg_args="${ffmpeg_args} --disable-filters"
#    fi
#    for i in "${filters[@]}"; do
#	ffmpeg_args="${ffmpeg_args} --enable-filter=${i}"
#    done

#    if is_false "${ENABLE_VIDEO}"; then
#	ffmpeg_args="${ffmpeg_args} --disable-parsers"
#    fi
#    for i in "${parsers[@]}"; do
#        ffmpeg_args="${ffmpeg_args} --enable-parser=${i}"
#    done

#    if is_false "${ENABLE_VIDEO}"; then
#	ffmpeg_args="${ffmpeg_args} --disable-muxers"
#    fi
#    for i in "${muxers[@]}"; do
#        ffmpeg_args="${ffmpeg_args} --enable-muxer=${i}"
#    done

#    if is_false "${ENABLE_VIDEO}"; then
#	ffmpeg_args="${ffmpeg_args} --disable-demuxers"
#    fi
#    for i in "${demuxers[@]}"; do
#        ffmpeg_args="${ffmpeg_args} --enable-demuxer=${i}"
#    done

#    if is_false "${ENABLE_VIDEO}"; then
#	ffmpeg_args="${ffmpeg_args} --disable-decoders"
#    fi
#    for i in "${decoders[@]}"; do
#        ffmpeg_args="${ffmpeg_args} --enable-decoder=${i}"
#    done

#    if is_false "${ENABLE_VIDEO}"; then
#	ffmpeg_args="${ffmpeg_args} --disable-encoders"
#    fi
#    for i in "${encoders[@]}"; do
#        ffmpeg_args="${ffmpeg_args} --enable-encoder=${i}"
#    done

    if is_true "${ENABLE_SOUND}"; then
#	ffmpeg_args="${ffmpeg_args} --enable-encoder=libmp3lame"
	ffmpeg_args="${ffmpeg_args} --enable-libmp3lame"
    fi

    if is_true "${ENABLE_VIDEO}"; then
	ffmpeg_args="${ffmpeg_args} --enable-libx264 --enable-libx265"
    fi

    MAKEINFO=/bin/true \
	../configure \
		--pkg-config=${BB_PKG_CONFIG} \
		--arch=${SOC_ARCH} \
		--target-os=linux \
		--cross-prefix=${BB_CROSS_COMPILE} \
		--enable-cross-compile \
		--prefix=/usr \
		--extra-cflags="-I${R}/usr/include" \
		--extra-ldflags="-lmp3lame -lm -L${R}/usr/lib" \
		--enable-shared	--enable-gpl --disable-doc --disable-static \
		${ffmpeg_args}

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Make ffmpeg ..."

    chrt -i 0 make -s -j${HOST_CPU_CORES}
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."
    echo "${SOURCE_NAME}: Deploy ffmpeg to ${R} ..."

    make  install DESTDIR=${R}
    [ $? -eq 0 ] || exit $?;

    echo "${SOURCE_NAME}: Done."
}


#
# ############ install packages ##############
#

if is_true "${ENABLE_SOUND}" || is_true "${ENABLE_VIDEO}"; then

    if [[ ${CLEAN} =~ (^|,)(sound|video)(,|$) ]]; then
	FFMPEG_FORCE_UPDATE=yes
	FFMPEG_FORCE_REBUILD=yes
    fi
    set -x
    FFMPEG_FORCE_REBUILD=${FFMPEG_FORCE_REBUILD:="no"}
    FFMPEG_FORCE_UPDATE=${FFMPEG_FORCE_UPDATE:="no"}
    set +x

    if is_true "${ENABLE_VIDEO}"; then

	x264_install

	x265_install
    fi

    if is_true "${ENABLE_SOUND}"; then

	mp3lame_install
    fi

    ffmpeg_install

    echo "${SOURCE_NAME}: ffmpeg packages installed."
fi
