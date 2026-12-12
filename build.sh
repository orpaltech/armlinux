#!/bin/bash

########################################################################
# build.sh
#
# Description:	Main script for Armlinux build framework.
#
# Author:	Sergey Suloev <ssuloev@orpaltech.com>
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# Copyright (C) 2013-2025 ORPAL Technology, Inc.
#
########################################################################


BASEDIR=$(cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd)
SRCDIR=${BASEDIR}/sources
LIBDIR=${BASEDIR}/lib
CONFIGDIR=${BASEDIR}/config
TOOLCHAINDIR=${BASEDIR}/toolchains
OUTPUTDIR=${BASEDIR}/output
LOGDIR=${BASEDIR}/logs
DEFAULT_CONFIG="armlinux"

. ${LIBDIR}/common.sh
. ${LIBDIR}/packages-update.sh

# ensure folder exists for debug logger
mkdir -p ${LOGDIR}/debug

# start background sudo monitor
display_alert "This script requires root privileges, entering sudo" "" "warn"

sudo_init

# ensure all required packages are installed
get_host_pkgs

#------------------------------------------------------------------------------

if [ -z "${CONFIG}" ] ; then
. ${LIBDIR}/ui/config-select.sh
fi
ARMLINUX_CONF=${CONFIGDIR}/product/${CONFIG}.conf
if [ ! -f ${ARMLINUX_CONF} ] ; then
  display_alert "No config file found. Cannot continue." "${ARMLINUX_CONF}" "err"
  exit 1
fi

set -x

. ${ARMLINUX_CONF}

. ${LIBDIR}/git-utils.sh

if [ -f ${BASEDIR}/wlan ] ; then
. ${BASEDIR}/wlan
fi

if [ -z "${PRODUCT_BUILD}" ] ; then
  PRODUCT_BUILD=$(date +"%Y%m")
#PRODUCT_BUILD=$(( $(date +%s) / 3600 - 474709 ))
fi
PRODUCT_FULL_VER=${PRODUCT_VERSION}-${PRODUCT_BUILD}
# aliases
VERSION=${PRODUCT_VERSION}


# directory for building extra-packages
EXTRADIR=${BUILD_EXTRA_DIR:="${BASEDIR}/extra"}

set +x
#------------------------------------------------------------------------------
# board configuration
if [ -z "${BOARD}" ] ; then
. ${LIBDIR}/ui/board-select.sh
elif [ -n "${BOARDS_SUPPORTED}" ] && [[ ! ${BOARDS_SUPPORTED} =~ (^|,)${BOARD}(,|$) ]] ; then
  echo "ERROR: board not supported by configuration!" >&2
  exit 1
fi
if [ -z "${BOARD}" ] ; then
  echo "ERROR: board must be specified!" >&2
  exit 1
fi
BOARD_CONF="${LIBDIR}/boards/${CONFIG}/${BOARD}.conf"
if [ ! -f ${BOARD_CONF} ] ; then
  BOARD_CONF="${LIBDIR}/boards/${BOARD}.conf"
fi
if [ -f ${BOARD_CONF} ] ; then
. ${BOARD_CONF}
else
  echo "ERROR: Board ${BOARD} is not supported!" >&2
  exit 1
fi

# select bootloader
if [ -z "${BOOTLOADER}" ] ; then
. $LIBDIR/ui/bootload-select.sh
fi
if [[ ! ${BOOTLOAD_OPTIONS[@]} =~ $BOOTLOADER ]] ; then
  echo "ERROR: unknown bootloader '${BOOTLOADER}'" >&2
  exit 1
fi

ROOTFS_OPTIONS="debian busybox"
# select rootfs
if [ -z "${ROOTFS}" ] ; then
. $LIBDIR/ui/rootfs-select.sh
fi
if [[ ! ${ROOTFS_OPTIONS[@]} =~ $ROOTFS ]] ; then
  echo "ERROR: unknown rootfs '${ROOTFS}'" >&2
  exit 1
fi

if [ "${ROOTFS}" = debian ] ; then
  FILESDIR=$LIBDIR/files/debian
  if [ -f ${FILESDIR}/${CONFIG}/common/debootstrap/debian_releases ] ; then
	debian_releases_file="${FILESDIR}/${CONFIG}/common/debootstrap/debian_releases"
  else
	debian_releases_file="${FILESDIR}/generic/common/debootstrap/debian_releases"
  fi

  DEBIAN_OPTIONS=$(sed '1!d' ${debian_releases_file})
  DEBIAN_STATES=$(sed '2!d' ${debian_releases_file})
  DEBIAN_SUPPORTS=$(sed '3!d' ${debian_releases_file})

  # select debian release
  if [ -z "${DEBIAN_RELEASE}" ] ; then
. $LIBDIR/ui/debian-select.sh
  fi

  if [[ ! ${DEBIAN_OPTIONS[@]} =~ $DEBIAN_RELEASE ]] ; then
    echo "ERROR: unknown debian release '${DEBIAN_RELEASE}'" >&2
    exit 1
  fi
else
  FILESDIR=$LIBDIR/files/busybox
fi

# git mirror server root
GIT_MIRROR_ROOT=${GIT_MIRROR_ROOT:=""}

# clean options
if [ "${BOOTLOADER}" = uboot ]; then CLEAN_OPTIONS="uboot ${CLEAN_OPTIONS}"; fi
if is_true "${ENABLE_MESA}"; then CLEAN_OPTIONS="${CLEAN_OPTIONS} mesa"; fi
if is_true "${ENABLE_QT}"; then CLEAN_OPTIONS="${CLEAN_OPTIONS} qt"; fi
if is_true "${ENABLE_BTH}"; then CLEAN_OPTIONS="${CLEAN_OPTIONS} bluetooth"; fi
if is_true "${ENABLE_SOUND}"; then CLEAN_OPTIONS="${CLEAN_OPTIONS} sound"; fi
if is_true "${ENABLE_VIDEO}"; then CLEAN_OPTIONS="${CLEAN_OPTIONS} video"; fi
if is_true "${ENABLE_SDR}"; then CLEAN_OPTIONS="${CLEAN_OPTIONS} sdr"; fi
if [ -z "${CLEAN}" ]; then
. $LIBDIR/ui/clean-options.sh
fi

#------------------------------------------------------------------------------

BUILD_IMAGE=${BUILD_IMAGE:="yes"}

# destination to write a image to, possible values are "dev" or "img"
DEST_MEDIA=${DEST_MEDIA:="img"}
DEST_DEV_TYPE=${DEST_DEV_TYPE:="mmc"}
# destination block device in form /dec/sdX, required
DEST_BLOCK_DEV=${DEST_BLOCK_DEV:="/dev/mmcblk0"}

# check image destination
if ! [[ ${DEST_MEDIA} =~ ^(img|dev)$ ]] ; then
  echo "ERROR: DEST_MEDIA has unsupported value '${DEST_MEDIA}'!" >&2
  exit 1
fi
if [ "${DEST_MEDIA}" = dev ] && [ -z "${DEST_BLOCK_DEV}" ] ; then
  echo "ERROR: DEST_BLOCK_DEV must be specified!" >&2
  exit 1
fi
if ! [[ ${DEST_DEV_TYPE} =~ ^(mmc|nvme)$ ]] ; then
  echo "ERROR: DEST_DEV_TYPE has unsupported value '${DEST_DEV_TYPE}'!" >&2
  exit 1
fi

#------------------------------------------------------------------------------

if [ ! -f ${LIBDIR}/toolchains.sh ] ; then
  echo "ERROR: configuration script not found for toolchains" >&2
  exit 1
fi
. ${LIBDIR}/toolchains.sh
TOOLCHAIN_FORCE_UPDATE=${TOOLCHAIN_FORCE_UPDATE:="no"}

get_toolchains

set_cross_compile

if [ ! -f "${CROSS_COMPILE}gcc" ] ; then
  echo "ERROR: toolchain not found [${CROSS_COMPILE}] !" >&2
  exit 1
fi

if [ ! -f ${LIBDIR}/meson-build.sh ] ; then
  echo "ERROR: configuration script not found for meson build" >&2
  exit 1
fi
. ${LIBDIR}/meson-build.sh

#------------------------------------------------------------------------------

if [ -z "${UBOOT_REPO_TAG}" ] ; then
  UBOOT_REPO_TAG="v${UBOOT_RELEASE}"
elif is_false "${UBOOT_REPO_TAG}" ; then
  UBOOT_REPO_TAG=
fi
[ -z "${UBOOT_REPO_BRANCH}" ] && UBOOT_REPO_BRANCH="master"

KERNEL_RELEASE="v${KERNEL_VER_MAJOR}.${KERNEL_VER_MINOR}"
if [ -z "${KERNEL_REPO_TAG}" ] ; then
  KERNEL_REPO_TAG="${KERNEL_RELEASE}${KERNEL_VER_BUILD}"
elif is_false "${KERNEL_REPO_TAG}" ; then
  KERNEL_REPO_TAG=
fi
[ -z "${KERNEL_REPO_BRANCH}" ] && KERNEL_REPO_BRANCH="master"

# declare firmware directories
[ -z "${FIRMWARE_NAME}" ] && FIRMWARE_NAME="${SOC_FAMILY}"
FIRMWARE_BASE_DIR=${SRCDIR}/firmware

# declare directories for u-boot & kernel
UBOOT_BASE_DIR=${SRCDIR}/u-boot/${UBOOT_REPO_NAME}
KERNEL_ROOT_DIR=${SRCDIR}/linux

if [ -z "${KERNEL_BUILD_BOARD_CONFIG}" ] ; then
  KERNEL_BUILD_BOARD_CONFIG="linux-${SOC_FAMILY}-${SOC_ARCH}-${BOARD}.config"
fi

#------------------------------------------------------------------------------

# source library scripts
. ${LIBDIR}/compile.sh

display_alert "Build configuration:" "${CONFIG}" "info"
display_alert "Selected platform:" "${BOARD_NAME} (SoC: ${SOC_NAME} [${KERNEL_ARCH}])" "info"

# prepare build environment
TICKS_BEGIN=$(date '+%s')
DATETIME_BEGIN=$(date '+%d/%m/%Y %H:%M:%S')

# start build sequence
update_firmware
[ $? -eq 0 ] || exit 1

update_bootloader
[ $? -eq 0 ] || exit 1
patch_bootloader
[ $? -eq 0 ] || exit 1

update_kernel
[ $? -eq 0 ] || exit 1
patch_kernel
[ $? -eq 0 ] || exit 1

# build u-boot, kernel, firmware
compile_firmware
[ $? -eq 0 ] || exit 1
compile_bootloader
[ $? -eq 0 ] || exit 1
compile_kernel
[ $? -eq 0 ] || exit 1

if is_true "${STOP_ON_KERNEL}"; then
  echo "=================================================================================="
  read -p "Kernel has been built. Press any key to continue or Ctrl+C to exit... " -n1 -s
  echo ""
fi

# prepare meson build tool
meson_install


DEST_IMG_PREFIX=${DEST_IMG_PREFIX:="${CONFIG}"}
DEST_IMG_VERSION=${DEST_IMG_VERSION:="${PRODUCT_FULL_VER}"}

# Override image name if U-Boot is used as bootloader
if [ "${BOOTLOADER}" = uboot ] ; then
  DEST_UBOOT_SPEC="-uboot_${UBOOT_RELEASE}"
fi
DEST_KERNEL_SPEC="${KERNEL_REPO_NAME}_${KERNEL_VERSION}"

if [ -f ${LIBDIR}/create-image-${ROOTFS}.sh ] ; then
. ${LIBDIR}/create-image-${ROOTFS}.sh
else
  echo "ERROR: image creation script not found for ${ROOTFS} rootfs!" >&2
  exit 1
fi
. ${LIBDIR}/write-image.sh

if is_true "${BUILD_IMAGE}"; then
  # create disk image
  create_image

  # write image to media
  write_image
fi

# build finished
DATETIME_END=$(date '+%d/%m/%Y %H:%M:%S')
TICKS_END=$(date '+%s')
DURATION=$((TICKS_END - TICKS_BEGIN))

display_alert "Build finished" "${DATETIME_BEGIN} - ${DATETIME_END} | $(($DURATION / 60))m $(($DURATION % 60))s elapsed" "info"
